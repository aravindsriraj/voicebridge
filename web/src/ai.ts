import { getGenerativeModel, InferenceMode, InferenceSource } from "firebase/ai";
import type { Config } from "./core";
import { ai } from "./firebase";

export type Source = "on-device" | "cloud";
export type Generate = (prompt: string) => Promise<{ text: string; source: Source }>;

const english = [{ type: "text" as const, languages: ["en"] }];

function model(cloudAllowed: boolean, cfg: Config) {
  return getGenerativeModel(ai, {
    // Cloud only when the user switched it on; otherwise on-device or nothing.
    mode: cloudAllowed ? InferenceMode.PREFER_ON_DEVICE : InferenceMode.ONLY_ON_DEVICE,
    inCloudParams: { model: cfg.cloud_model },
    onDeviceParams: { createOptions: { expectedInputs: english, expectedOutputs: english } },
  });
}

export function makeGenerate(cloudAllowed: boolean, cfg: Config): Generate {
  const m = model(cloudAllowed, cfg);
  return async (prompt) => {
    const { response } = await m.generateContent(prompt);
    return {
      text: response.text(),
      source: response.inferenceSource === InferenceSource.ON_DEVICE ? "on-device" : "cloud",
    };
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
