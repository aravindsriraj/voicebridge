import { getGenerativeModel, InferenceMode, InferenceSource } from "firebase/ai";
import { buildInstructions, type Config } from "./core";
import { ai } from "./firebase";

export type Source = "on-device" | "cloud";
/** onPartial gets the raw text streamed so far. */
export type Generate = (prompt: string, onPartial?: (soFar: string) => void) => Promise<{ text: string; source: Source }>;

/** `{sentences, urgent}` — the same JSON Schema for Gemini Nano (responseConstraint) and the cloud (responseJsonSchema). */
// Exactly n sentences: with "1 to 3", Gemini Nano often stopped at one (fewer choices for the user).
const suggestionsSchema = (n: number) => ({
  type: "object",
  properties: {
    sentences: { type: "array", items: { type: "string" }, minItems: n, maxItems: n },
    urgent: { type: "boolean" },
  },
  required: ["sentences", "urgent"],
});

const english = [{ type: "text" as const, languages: ["en"] }];

function model(cloudAllowed: boolean, cfg: Config) {
  // Fixed rules + examples go in as system instructions; each request carries only the dynamic part.
  const structured = cfg.structured_output;
  const instructions = buildInstructions(cfg, structured);
  const json = structured
    ? { responseMimeType: "application/json", responseJsonSchema: suggestionsSchema(cfg.candidate_count) }
    : {};
  return getGenerativeModel(ai, {
    // Cloud only when the user switched it on; otherwise on-device or nothing.
    mode: cloudAllowed ? InferenceMode.PREFER_ON_DEVICE : InferenceMode.ONLY_ON_DEVICE,
    // Low temperature: steadier, more literal expansions (matches iOS).
    inCloudParams: { model: cfg.cloud_model, systemInstruction: instructions, generationConfig: { temperature: 0.4, ...json } },
    onDeviceParams: {
      createOptions: {
        expectedInputs: english,
        expectedOutputs: english,
        initialPrompts: [{ role: "system", content: [{ type: "text", value: instructions }] }],
      },
      ...(structured ? { promptOptions: { responseConstraint: suggestionsSchema(cfg.candidate_count) } } : {}),
    },
  });
}

export function makeGenerate(cloudAllowed: boolean, cfg: Config): Generate {
  const m = model(cloudAllowed, cfg);
  return async (prompt, onPartial) => {
    // Streamed: the first sentence can show before the rest is written.
    const { stream, response } = await m.generateContentStream(prompt);
    let soFar = "";
    for await (const chunk of stream) {
      soFar += chunk.text();
      onPartial?.(soFar);
    }
    const r = await response;
    return { text: r.text(), source: r.inferenceSource === InferenceSource.ON_DEVICE ? "on-device" : "cloud" };
  };
}

/** Must be called from a click/keypress handler (Chrome user-activation rule). */
export async function initOnDevice(cfg: Config, onProgress: (pct: number) => void): Promise<void> {
  await model(false, cfg).initializeDeviceModel((p) => onProgress(Math.round(p * 100)));
}

type Availability = "available" | "downloadable" | "downloading" | "unavailable";

export async function onDeviceAvailability(): Promise<Availability> {
  const LM = (globalThis as { LanguageModel?: { availability(o: object): Promise<Availability> } }).LanguageModel;
  if (!LM) return "unavailable";
  try {
    return await LM.availability({ expectedInputs: english, expectedOutputs: english });
  } catch {
    return "unavailable";
  }
}
