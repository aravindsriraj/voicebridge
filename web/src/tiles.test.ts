import { describe, expect, it } from "vitest";
import { matchTile } from "./core";
import { builtInTiles, tilesKey, wordPictures } from "./tiles";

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

describe("wordPictures", () => {
  const find = (label: string) => wordPictures().find((w) => w.label === label);
  it("has the pre-drawn common words and their other names", () => {
    expect(find("soup")?.src).toBe("/tiles/tile-soup.png");
    expect(find("coat")?.src).toBe("/tiles/tile-jacket.png");
  });
  it("points other names of built-in tiles at those tiles", () => {
    expect(find("tablets")?.src).toBe("/tiles/tile-medicine.png");
    expect(find("television")?.src).toBe("/tiles/tile-tv.png");
  });
  it("matches a key word through matchTile", () => {
    const id = matchTile("pills", wordPictures());
    expect(id).toBe("medicine");
  });
  it("every pre-drawn word has its picture file", () => {
    const files = Object.keys(import.meta.glob("../public/tiles/*.png")).map((f) => f.replace("../public", ""));
    for (const w of wordPictures()) expect(files, w.src).toContain(w.src);
  });
});
