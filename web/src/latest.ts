/** Wraps async work so only the most recently started run delivers its result; older runs resolve undefined. */
export function createLatest() {
  let current = 0;
  return {
    async run<T>(p: Promise<T>): Promise<T | undefined> {
      const id = ++current;
      const value = await p;
      return id === current ? value : undefined;
    },
  };
}
