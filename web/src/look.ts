import { describeImage, type Source } from "./ai";
import type { Config } from "./core";

export type Scene = { text: string; via: Source; at: number; thumb: string };

/** Photos older than this stop shaping suggestions. */
export const SCENE_TTL_MS = 10 * 60_000;

/** Downscales to ≤1024 px JPEG (fewer image tokens, less memory). Returns base64 + a thumbnail data URL. */
async function shrink(file: File): Promise<{ data: string; thumb: string }> {
  const bmp = await createImageBitmap(file);
  const draw = (max: number, q: number) => {
    const k = Math.min(1, max / Math.max(bmp.width, bmp.height));
    const c = document.createElement("canvas");
    c.width = Math.round(bmp.width * k);
    c.height = Math.round(bmp.height * k);
    c.getContext("2d")!.drawImage(bmp, 0, 0, c.width, c.height);
    return c.toDataURL("image/jpeg", q);
  };
  const full = draw(1024, 0.85);
  const thumb = draw(96, 0.7);
  bmp.close();
  return { data: full.slice(full.indexOf(",") + 1), thumb };
}

/** Reads a photo once into short text. Kept in memory only: never stored or synced. */
export async function readScene(file: File, cloudAllowed: boolean, cfg: Config): Promise<Scene | null> {
  const { data, thumb } = await shrink(file);
  const r = await describeImage({ data, mimeType: "image/jpeg" }, cloudAllowed, cfg);
  return r.text ? { text: r.text, via: r.source, at: Date.now(), thumb } : null;
}
