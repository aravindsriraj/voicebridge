import { getGenerativeModel, InferenceMode, InferenceSource } from "firebase/ai";
import { buildInstructions, buildUnderstandPrompt, groundedKeyWords, parseUnderstand, type Config } from "./core";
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

function model(cloudAllowed: boolean, cfg: Config, cloudFirst = false) {
  // Fixed rules + examples go in as system instructions; each request carries only the dynamic part.
  const structured = cfg.structured_output;
  const instructions = buildInstructions(cfg, structured);
  const json = structured
    ? { responseMimeType: "application/json", responseJsonSchema: suggestionsSchema(cfg.candidate_count) }
    : {};
  return getGenerativeModel(ai, {
    // Cloud only when the user switched it on; otherwise on-device or nothing. "Best quality" puts the
    // cloud first, with Gemini Nano as the backup (offline, or the cloud fails).
    mode: !cloudAllowed
      ? InferenceMode.ONLY_ON_DEVICE
      : cloudFirst
        ? InferenceMode.PREFER_IN_CLOUD
        : InferenceMode.PREFER_ON_DEVICE,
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

export function makeGenerate(cloudAllowed: boolean, cfg: Config, cloudFirst = false): Generate {
  const m = model(cloudAllowed, cfg, cloudFirst);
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

// ---------- Understand: the other person's line as key words and one plain sentence ----------

const understandSchema = {
  type: "object",
  properties: {
    simple: { type: "string" },
    words: { type: "array", items: { type: "string" }, minItems: 1, maxItems: 4 },
  },
  required: ["simple", "words"],
};

export type Understood = { simple: string; words: string[]; source: Source };

/** Same routing as suggestions (Private / Balanced / Best quality); its own prompt, so replies stay unchanged. */
export function makeUnderstand(cloudAllowed: boolean, cfg: Config, cloudFirst = false) {
  const m = getGenerativeModel(ai, {
    mode: !cloudAllowed ? InferenceMode.ONLY_ON_DEVICE : cloudFirst ? InferenceMode.PREFER_IN_CLOUD : InferenceMode.PREFER_ON_DEVICE,
    inCloudParams: {
      model: cfg.cloud_model,
      generationConfig: { temperature: 0.2, responseMimeType: "application/json", responseJsonSchema: understandSchema },
    },
    onDeviceParams: {
      createOptions: { expectedInputs: english, expectedOutputs: english },
      promptOptions: { responseConstraint: understandSchema },
    },
  });
  return async (partner: string): Promise<Understood | null> => {
    const { response } = await m.generateContent(buildUnderstandPrompt(partner, cfg));
    const parsed = parseUnderstand(response.text());
    return parsed && { ...parsed, words: groundedKeyWords(parsed.words, partner), source: response.inferenceSource === InferenceSource.ON_DEVICE ? "on-device" : "cloud" };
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

// ---------- Look: read a photo once into text ----------

const withImage = [{ type: "text" as const, languages: ["en"] }, { type: "image" as const }];
const DESCRIBE =
  "List what's here that someone might want to talk about: written text (menu items, labels, signs) and key objects. Under 60 words. Plain text, no preamble.";

/** Can Gemini Nano take an image in this browser (needs Chrome's multimodal input)? */
export async function onDeviceImageAvailability(): Promise<Availability> {
  const LM = (globalThis as { LanguageModel?: { availability(o: object): Promise<Availability> } }).LanguageModel;
  if (!LM) return "unavailable";
  try {
    return await LM.availability({ expectedInputs: withImage, expectedOutputs: english });
  } catch {
    return "unavailable";
  }
}

/** One hybrid request with the photo: Nano reads it on-device; the cloud only if the user allowed it. */
export async function describeImage(
  image: { data: string; mimeType: string },
  cloudAllowed: boolean,
  cfg: Config,
): Promise<{ text: string; source: Source }> {
  const m = getGenerativeModel(ai, {
    mode: cloudAllowed ? InferenceMode.PREFER_ON_DEVICE : InferenceMode.ONLY_ON_DEVICE,
    inCloudParams: { model: cfg.cloud_model, generationConfig: { temperature: 0.2 } },
    onDeviceParams: { createOptions: { expectedInputs: withImage, expectedOutputs: english } },
  });
  const { response } = await m.generateContent([DESCRIBE, { type: "inlineData", inlineData: image }]);
  return {
    text: response.text().trim(),
    source: response.inferenceSource === InferenceSource.ON_DEVICE ? "on-device" : "cloud",
  };
}
