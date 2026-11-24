// Pictures for personal tiles, in IndexedDB (localStorage is too small). This browser only: never synced.
// Without IndexedDB (private window, blocked storage) they live in memory for this session.

export type TileStore = {
  put(id: string, blob: Blob): Promise<void>;
  get(id: string): Promise<Blob | undefined>;
  remove(id: string): Promise<void>;
  persistent: boolean;
};

const DB = "voicebridge-tiles";
const STORE = "pictures";

function memory(): TileStore {
  const m = new Map<string, Blob>();
  return {
    persistent: false,
    put: async (id, blob) => void m.set(id, blob),
    get: async (id) => m.get(id),
    remove: async (id) => void m.delete(id),
  };
}

const request = <T>(r: IDBRequest<T>) =>
  new Promise<T>((resolve, reject) => {
    r.onsuccess = () => resolve(r.result);
    r.onerror = () => reject(r.error);
  });

export async function tileStore(): Promise<TileStore> {
  try {
    if (typeof indexedDB === "undefined") return memory();
    const open = indexedDB.open(DB, 1);
    open.onupgradeneeded = () => open.result.createObjectStore(STORE);
    const db = await request(open);
    const tx = (mode: IDBTransactionMode) => db.transaction(STORE, mode).objectStore(STORE);
    return {
      persistent: true,
      put: async (id, blob) => void (await request(tx("readwrite").put(blob, id))),
      get: async (id) => (await request(tx("readonly").get(id))) as Blob | undefined,
      remove: async (id) => void (await request(tx("readwrite").delete(id))),
    };
  } catch {
    return memory();
  }
}

/** Centre-cropped square JPEG, for sending a photo and for the no-cloud photo tile. Browser only. */
export async function squareJpeg(file: Blob, size: number): Promise<Blob> {
  const bmp = await createImageBitmap(file);
  const s = Math.min(bmp.width, bmp.height);
  const canvas = new OffscreenCanvas(size, size);
  canvas.getContext("2d")!.drawImage(bmp, (bmp.width - s) / 2, (bmp.height - s) / 2, s, s, 0, 0, size, size);
  bmp.close();
  return canvas.convertToBlob({ type: "image/jpeg", quality: 0.85 });
}
