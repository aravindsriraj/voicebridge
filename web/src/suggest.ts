import {
  buildPrompt,
  candidateOptions,
  parseSuggestions,
  partialSentences,
  suggestionOptions,
  type Config,
  type Option,
  type PromptInput,
} from "./core";
import type { Generate, Source } from "./ai";

export type SuggestResult = { options: Option[]; source: Source | "error"; ms: number; urgent: boolean; error?: string };

/** Sentences from a response: JSON when structured (falling back to lines if it isn't valid JSON), else lines. */
export function sentencesFrom(raw: string, structured: boolean): { sentences: string[]; urgent: boolean } {
  if (!structured) return { sentences: raw.split("\n"), urgent: false };
  const parsed = parseSuggestions(raw);
  if (parsed) return parsed;
  // Cut-off or malformed JSON: keep its finished sentences; raw JSON must never become a speakable tile.
  const done = partialSentences(raw);
  return { sentences: done.length || raw.trimStart().startsWith("{") ? done : raw.split("\n"), urgent: false };
}

/** Never throws: on any failure the literal typed text is still offered. */
export async function suggest(
  generate: Generate,
  input: PromptInput,
  cfg: Config,
  onPartial?: (options: Option[]) => void,
  prompt = buildPrompt(input, cfg),
): Promise<SuggestResult> {
  const t0 = performance.now();
  const ms = () => Math.round(performance.now() - t0);
  const n = cfg.candidate_count;
  try {
    const r = await generate(prompt, (soFar) => {
      // Only finished sentences: complete JSON strings, or complete lines on the plain path.
      const done = cfg.structured_output ? partialSentences(soFar) : soFar.split("\n").slice(0, -1);
      if (done.length) onPartial?.(suggestionOptions(done, input.typed, n));
    });
    const { sentences, urgent } = sentencesFrom(r.text, cfg.structured_output);
    return { options: suggestionOptions(sentences, input.typed, n), source: r.source, ms: ms(), urgent };
  } catch (e) {
    return {
      options: candidateOptions("", input.typed, n),
      source: "error",
      ms: ms(),
      urgent: false,
      error: e instanceof Error ? e.message : String(e),
    };
  }
}
