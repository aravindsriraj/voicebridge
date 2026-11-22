import { describe, expect, it } from "vitest";
import vectors from "../../shared/vectors.json";
import defaults from "../../shared/defaults.json";
import {
  buildInstructions,
  buildPrompt,
  candidateOptions,
  fillTemplate,
  hitAtK,
  keystrokeSavings,
  summarizeEval,
  toneProsody,
  topPhrases,
  trimTurns,
  ttsPrompt,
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

describe("ttsPrompt", () => {
  vectors.ttsPrompt.forEach((v) => it(v.tone, () => expect(ttsPrompt(v.text, v.tone as Tone)).toBe(v.expected)));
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
      const p = buildInstructions(cfg);
      v.contains.forEach((s) => expect(p).toContain(s));
      v.notContains.forEach((s) => expect(p).not.toContain(s));
    }),
  );
});
