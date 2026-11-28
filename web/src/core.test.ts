import { describe, expect, it } from "vitest";
import vectors from "../../shared/vectors.json";
import defaults from "../../shared/defaults.json";
import {
  buildInstructions,
  buildUnderstandPrompt,
  canDraw,
  cleanKeyWords,
  groundedKeyWords,
  understandHit,
  matchTile,
  parseUnderstand,
  wordTileId,
  buildPrompt,
  buildReplyPrompt,
  buildTilesPrompt,
  examplesAsJSON,
  pickExamples,
  recordLearned,
  type Learned,
  candidateOptions,
  carerCue,
  fillTemplate,
  hitAtK,
  keystrokeSavings,
  parseSuggestions,
  partialSentences,
  suggestionOptions,
  summarizeEval,
  syncAction,
  toneProsody,
  topPhrases,
  trimTurns,
  voicePath,
  type Config,
  type PromptInput,
  type Tone,
  type Turn,
} from "./core";

const cfg = defaults as Config;
const cp = (s: string) => [...s].length;

describe("fillTemplate", () => {
  vectors.fillTemplate.forEach((v, i) =>
    it(`case ${i}`, () => expect(fillTemplate(v.template, v.vars as unknown as Record<string, string>)).toBe(v.expected)),
  );
});

describe("trimTurns", () => {
  vectors.trimTurns.forEach((v, i) =>
    it(`case ${i}`, () => expect(trimTurns(v.turns as Turn[], v.maxTurns, v.maxChars)).toEqual(v.expected)),
  );
});

describe("candidateOptions", () => {
  vectors.candidateOptions.forEach((v, i) =>
    it(`case ${i}`, () => expect(candidateOptions(v.raw, v.typed, v.n)).toEqual(v.expected)),
  );
});

describe("hitAtK", () => {
  vectors.hitAtK.forEach((v, i) => it(`case ${i}`, () => expect(hitAtK(v.texts, v.expected, v.k)).toBe(v.result)));
});

describe("keystrokeSavings", () => {
  vectors.keystrokeSavings.forEach((v, i) =>
    it(`case ${i}`, () => expect(keystrokeSavings(v.keysTyped, v.spoken)).toEqual({ saved: v.saved, total: v.total })),
  );
});

describe("voicePath", () => {
  vectors.voicePath.forEach((v, i) =>
    it(`case ${i}`, () => expect(voicePath({ ...v, tone: v.tone as Tone })).toBe(v.expected)),
  );
});

describe("toneProsody", () => {
  vectors.toneProsody.forEach((v) =>
    it(v.tone, () => expect(toneProsody(v.tone as Tone)).toEqual({ rate: v.rate, pitch: v.pitch })),
  );
});

describe("topPhrases", () => {
  vectors.topPhrases.forEach((v, i) =>
    it(`case ${i}`, () =>
      expect(topPhrases(v.saved, v.counts as Record<string, number>, v.limit)).toEqual(v.expected)),
  );
});

describe("summarizeEval", () => {
  vectors.summarizeEval.forEach((v, i) => it(`case ${i}`, () => expect(summarizeEval(v.results)).toEqual(v.expected)));
});

describe("buildPrompt", () => {
  vectors.buildPrompt.forEach((v, i) =>
    it(`case ${i}`, () => {
      const p = buildPrompt(v.input as PromptInput, cfg);
      v.contains.forEach((s) => expect(p).toContain(s));
      v.notContains.forEach((s) => expect(p).not.toContain(s));
      if (v.maxLength !== null) expect(cp(p)).toBeLessThan(v.maxLength);
    }),
  );
});

describe("buildInstructions", () => {
  vectors.buildInstructions.forEach((v, i) =>
    it(`case ${i}`, () => {
      const p = buildInstructions(cfg, v.structured);
      v.contains.forEach((s) => expect(p).toContain(s));
      v.notContains.forEach((s) => expect(p).not.toContain(s));
    }),
  );
});

describe("syncAction", () => {
  vectors.syncAction.forEach((v, i) => it(`case ${i}`, () => expect(syncAction(v)).toBe(v.expected)));
});

describe("buildReplyPrompt", () => {
  vectors.buildReplyPrompt.forEach((v, i) =>
    it(`case ${i}`, () => {
      const p = buildReplyPrompt(v.input as PromptInput, cfg);
      v.contains.forEach((s) => expect(p).toContain(s));
      v.notContains.forEach((s) => expect(p).not.toContain(s));
    }),
  );
});

describe("parseSuggestions", () => {
  vectors.parseSuggestions.forEach((v, i) => it(`case ${i}`, () => expect(parseSuggestions(v.raw)).toEqual(v.expected)));
});

describe("partialSentences", () => {
  vectors.partialSentences.forEach((v, i) => it(`case ${i}`, () => expect(partialSentences(v.raw)).toEqual(v.expected)));
});

describe("carerCue", () => {
  vectors.carerCue.forEach((v, i) => it(`case ${i}`, () => expect(carerCue(v.typed, v.names)).toBe(v.expected)));
});

describe("suggestionOptions", () => {
  vectors.suggestionOptions.forEach((v, i) =>
    it(`case ${i}`, () => expect(suggestionOptions(v.sentences, v.typed, v.n)).toEqual(v.expected)),
  );
});

describe("pickExamples", () => {
  vectors.pickExamples.forEach((v, i) =>
    it(`case ${i}`, () => expect(pickExamples(v.learned as Learned[], v.typed, v.k)).toEqual(v.expected)),
  );
});

describe("recordLearned", () => {
  vectors.recordLearned.forEach((v, i) =>
    it(`case ${i}`, () => expect(recordLearned(v.learned as Learned[], v.typed, v.chosen, v.max)).toEqual(v.expected)),
  );
});

describe("buildTilesPrompt", () => {
  vectors.buildTilesPrompt.forEach((v, i) =>
    it(`case ${i}`, () => {
      const p = buildTilesPrompt(v.input as PromptInput, v.labels, cfg);
      v.contains.forEach((s) => expect(p).toContain(s));
      v.notContains.forEach((s) => expect(p).not.toContain(s));
    }),
  );
});

describe("examplesAsJSON", () => {
  vectors.examplesAsJSON.forEach((v, i) => it(`case ${i}`, () => expect(examplesAsJSON(v.text)).toBe(v.expected)));
});

describe("understand", () => {
  vectors.groundedKeyWords.forEach((v, i) => it(`groundedKeyWords ${i}`, () => expect(groundedKeyWords(v.words, v.said)).toEqual(v.expected)));
  vectors.understandHit.forEach((v, i) => it(`understandHit ${i}`, () => expect(understandHit(v.words, v.expected)).toBe(v.result)));
  vectors.cleanKeyWords.forEach((v, i) => it(`cleanKeyWords ${i}`, () => expect(cleanKeyWords(v.words)).toEqual(v.expected)));
  vectors.matchTile.forEach((v, i) => it(`matchTile ${i}`, () => expect(matchTile(v.word, v.tiles)).toBe(v.expected)));
  vectors.wordTileId.forEach((v, i) => it(`wordTileId ${i}`, () => expect(wordTileId(v.word)).toBe(v.expected)));
  vectors.canDraw.forEach((v, i) => it(`canDraw ${i}`, () => expect(canDraw(v.word)).toBe(v.expected)));
  vectors.buildUnderstandPrompt.forEach((v, i) =>
    it(`buildUnderstandPrompt ${i}`, () =>
      expect(buildUnderstandPrompt(v.partner, { ...cfg, understand_template: v.template })).toBe(v.expected)),
  );
  it("parseUnderstand: JSON, cleaned", () =>
    expect(parseUnderstand('{"simple":" Doctor moved to Thursday. ","words":["Thursday.","doctor","Doctor"]}')).toEqual({
      simple: "Doctor moved to Thursday.",
      words: ["Thursday", "doctor"],
    }));
  it("parseUnderstand: not JSON or empty", () => {
    expect(parseUnderstand("Doctor moved.")).toBeNull();
    expect(parseUnderstand('{"simple":"","words":[]}')).toBeNull();
  });
  it("defaults have an understand template with the partner slot", () =>
    expect(defaults.understand_template).toContain("{{partner}}"));
});
