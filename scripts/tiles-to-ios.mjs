// Copies web/public/tiles/tile-*.png into the iOS asset catalog, one image set per tile.
import { copyFileSync, mkdirSync, readdirSync, writeFileSync } from "node:fs";

const src = new URL("../web/public/tiles/", import.meta.url);
const dest = new URL("../ios/Voicebridge/Assets.xcassets/", import.meta.url);
const files = readdirSync(src).filter((f) => /^tile-[a-z0-9-]+\.png$/.test(f));
for (const f of files) {
  const set = new URL(`${f.replace(/\.png$/, "")}.imageset/`, dest);
  mkdirSync(set, { recursive: true });
  copyFileSync(new URL(f, src), new URL(f, set));
  const contents = { images: [{ filename: f, idiom: "universal" }], info: { author: "xcode", version: 1 } };
  writeFileSync(new URL("Contents.json", set), JSON.stringify(contents, null, 2) + "\n");
}
console.log(`${files.length} image sets`);
