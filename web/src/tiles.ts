import catalog from "../../shared/tiles.json";

/** A picture tile. Built-ins are served from /tiles/; personal tiles get a blob: URL (see tile-store.ts). */
export type Tile = { id: string; label: string; group: string; builtIn: boolean; src: string };
export type InputMode = "letters" | "pictures";

export const TILE_STYLE = catalog.style;
export const TILE_GROUPS = catalog.groups;
export const MY_GROUP = "My tiles";

export const builtInTiles = (): Tile[] =>
  catalog.tiles.map((t) => ({ ...t, builtIn: true, src: `/tiles/tile-${t.id}.png` }));

/** What a suggestion request was for: an answer for any other key is stale. */
export const tilesKey = (mode: InputMode, tapped: Tile[]) => `${mode}|${tapped.map((t) => t.id).join(",")}`;

/** Pictures for Help me understand's key words: the pre-drawn common words (not on the board), their other
 *  names ("coat" → jacket), and other names of built-in tiles ("tablets" → medicine). Matched after the board tiles. */
export const wordPictures = (): { id: string; label: string; src: string }[] => [
  ...catalog.words.flatMap((w) =>
    [w.label, ...(("also" in w ? w.also : undefined) ?? [])].map((label) => ({ id: w.id, label, src: `/tiles/tile-${w.id}.png` })),
  ),
  ...Object.entries(catalog.aliases).flatMap(([id, labels]) => labels.map((label) => ({ id, label, src: `/tiles/tile-${id}.png` }))),
];
