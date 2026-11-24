import { writeFileSync } from "node:fs";
import { defineConfig, type Plugin } from "vite";

// Dev only: make-tiles.html POSTs each generated built-in tile here and it's written to public/tiles/.
const saveTiles: Plugin = {
  name: "save-tiles",
  apply: "serve",
  configureServer(server) {
    server.middlewares.use("/__save-tile", (req, res) => {
      const id = new URL(req.url ?? "", "http://x").searchParams.get("id") ?? "";
      if (req.method !== "POST" || !/^[a-z0-9-]+$/.test(id)) return void res.writeHead(400).end();
      let body = "";
      req.on("data", (c) => (body += c));
      req.on("end", () => {
        writeFileSync(new URL(`./public/tiles/tile-${id}.png`, import.meta.url), Buffer.from(body, "base64"));
        res.writeHead(204).end();
      });
    });
  },
};

// shared/ lives outside web/, so let the dev server read it.
export default defineConfig({ server: { fs: { allow: [".."] } }, plugins: [saveTiles] });
