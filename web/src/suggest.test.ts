import { expect, it } from "vitest";
import defaults from "../../shared/defaults.json";
import type { Config, PromptInput } from "./core";
import { suggest } from "./suggest";

const cfg = defaults as Config;
const input = (typed: string): PromptInput => ({
  typed,
  partner: "",
  turns: [],
  profile: { name: "", people: "", places: "", style: "" },
  phrases: [],
});

it("parses model output and keeps the literal option", async () => {
  const r = await suggest(async () => ({ text: "Fine thanks\nAll good", source: "on-device" }), input("ok"), cfg);
  expect(r.options).toEqual([
    { text: "Fine thanks", literal: false },
    { text: "All good", literal: false },
    { text: "ok", literal: true },
  ]);
  expect(r.source).toBe("on-device");
  expect(r.ms).toBeGreaterThanOrEqual(0);
});

it("never throws: a failing model still offers the literal text", async () => {
  const r = await suggest(
    async () => {
      throw new Error("offline");
    },
    input("ok"),
    cfg,
  );
  expect(r.options).toEqual([{ text: "ok", literal: true }]);
  expect(r.source).toBe("error");
  expect(r.error).toBe("offline");
});
