import { buildPrompt, candidateOptions, type Config, type Option, type PromptInput } from "./core";
import type { Generate, Source } from "./ai";

export type SuggestResult = { options: Option[]; source: Source | "error"; ms: number; error?: string };

/** Never throws: on any failure the literal typed text is still offered. */
export async function suggest(generate: Generate, input: PromptInput, cfg: Config): Promise<SuggestResult> {
  const t0 = performance.now();
  const ms = () => Math.round(performance.now() - t0);
  try {
    const r = await generate(buildPrompt(input, cfg));
    return { options: candidateOptions(r.text, input.typed, cfg.candidate_count), source: r.source, ms: ms() };
  } catch (e) {
    return {
      options: candidateOptions("", input.typed, cfg.candidate_count),
      source: "error",
      ms: ms(),
      error: e instanceof Error ? e.message : String(e),
    };
  }
}
