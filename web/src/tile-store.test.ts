import { describe, expect, it } from "vitest";
import { tileStore } from "./tile-store";

describe("tileStore without IndexedDB (private window, blocked storage)", () => {
  it("falls back to memory and says so", async () => {
    const st = await tileStore();
    expect(st.persistent).toBe(false);
  });
  it("keeps pictures for the session", async () => {
    const st = await tileStore();
    const blob = new Blob(["png"], { type: "image/png" });
    await st.put("bruno", blob);
    expect(await st.get("bruno")).toBe(blob);
    await st.remove("bruno");
    expect(await st.get("bruno")).toBeUndefined();
  });
});
