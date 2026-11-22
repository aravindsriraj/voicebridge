import { defineConfig } from "vite";

// shared/ lives outside web/, so let the dev server read it.
export default defineConfig({ server: { fs: { allow: [".."] } } });
