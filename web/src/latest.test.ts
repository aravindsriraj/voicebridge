import { expect, it } from "vitest";
import { createLatest } from "./latest";

function deferred<T>() {
  let resolve!: (v: T) => void;
  const promise = new Promise<T>((r) => (resolve = r));
  return { promise, resolve };
}

it("only the newest run yields a value; an older one that finishes later yields undefined", async () => {
  const latest = createLatest();
  const slow = deferred<string>();
  const fast = deferred<string>();
  const a = latest.run(slow.promise);
  const b = latest.run(fast.promise);
  fast.resolve("fast");
  slow.resolve("slow");
  expect(await b).toBe("fast");
  expect(await a).toBeUndefined();
});
