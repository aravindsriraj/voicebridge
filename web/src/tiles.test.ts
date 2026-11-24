import { describe, expect, it } from "vitest";
import { builtInTiles, tilesKey } from "./tiles";

describe("builtInTiles", () => {
  it("has the 30 built-in tiles with their pictures", () => {
    const t = builtInTiles();
    expect(t).toHaveLength(30);
    t.forEach((x) => expect(x.src).toBe(`/tiles/tile-${x.id}.png`));
  });
});

describe("tilesKey", () => {
  const [a, b] = builtInTiles();
  it("is equal for equal input", () => expect(tilesKey("pictures", [a, b])).toBe(tilesKey("pictures", [a, b])));
  it("changes with the order", () => expect(tilesKey("pictures", [a, b])).not.toBe(tilesKey("pictures", [b, a])));
  it("changes with the count", () => expect(tilesKey("pictures", [a])).not.toBe(tilesKey("pictures", [a, a])));
  it("changes with the mode", () => expect(tilesKey("pictures", [a])).not.toBe(tilesKey("letters", [a])));
});
