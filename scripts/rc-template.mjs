// Generates remoteconfig.template.json from shared/defaults.json (single source of truth).
import { readFileSync, writeFileSync } from "node:fs";

const defaults = JSON.parse(readFileSync(new URL("../shared/defaults.json", import.meta.url)));
const parameters = Object.fromEntries(
  Object.entries(defaults).map(([key, v]) => [
    key,
    { defaultValue: { value: String(v) }, valueType: typeof v === "number" ? "NUMBER" : typeof v === "boolean" ? "BOOLEAN" : "STRING" },
  ]),
);
writeFileSync(new URL("../remoteconfig.template.json", import.meta.url), JSON.stringify({ parameters }, null, 2) + "\n");
console.log(`remoteconfig.template.json: ${Object.keys(parameters).length} parameters`);
