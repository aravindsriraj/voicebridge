import { describe, expect, it } from "vitest";
import { tileImageFrom } from "./tile-art";

const png = { mimeType: "image/png", data: "iVBOR" };

describe("tileImageFrom", () => {
  it("finds the image part after a text part", () =>
    expect(tileImageFrom({ candidates: [{ content: { parts: [{ text: "Here" }, { inlineData: png }] } }] })).toEqual(png));
  it("is null for a text-only answer", () =>
    expect(tileImageFrom({ candidates: [{ content: { parts: [{ text: "I can't draw that." }] } }] })).toBeNull());
  it("is null with no candidates (blocked)", () => expect(tileImageFrom({ candidates: [] })).toBeNull());
  it("is null with no content", () => expect(tileImageFrom({ candidates: [{}] })).toBeNull());
  it("ignores non-image inline data", () =>
    expect(tileImageFrom({ candidates: [{ content: { parts: [{ inlineData: { mimeType: "text/plain", data: "x" } }] } }] })).toBeNull());
});
