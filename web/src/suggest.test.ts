import { describe, expect, it } from "vitest";
import { sentencesFrom } from "./suggest";

describe("sentencesFrom", () => {
  it("reads JSON on the structured path", () =>
    expect(sentencesFrom('{"sentences":["Yes."],"urgent":true}', true)).toEqual({ sentences: ["Yes."], urgent: true }));
  it("falls back to lines when structured output isn't valid JSON", () =>
    expect(sentencesFrom("Yes.\nNo.", true)).toEqual({ sentences: ["Yes.", "No."], urgent: false }));
  it("a cut-off JSON response keeps only its finished sentences, never raw JSON", () =>
    expect(sentencesFrom('{"sentences":["It was okay.","Okay, b', true)).toEqual({ sentences: ["It was okay."], urgent: false }));
  it("never parses JSON on the plain path", () =>
    expect(sentencesFrom('{"sentences":["Yes."]}', false).sentences).toEqual(['{"sentences":["Yes."]}']));
});
