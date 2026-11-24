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
