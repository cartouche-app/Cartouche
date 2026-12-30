import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { licences } from "./licences.js";

// @ts-expect-error process is a nodejs global
const host = process.env.TAURI_DEV_HOST;

type Catalog = {
  strings: Record<
    string,
    { localizations: Record<string, { stringUnit: { value: string } }> }
  >;
};

// The window's words, src/Installer.xcstrings, a String Catalog: imported as
// its texts alone, each under its key in each language, as src/catalog.ts
// reads them, without what Xcode keeps beside them.
const catalogs = {
  name: "cartouche-catalogs",
  enforce: "pre" as const,
  transform(code: string, id: string) {
    if (!id.endsWith(".xcstrings")) return null;
    const { strings } = JSON.parse(code) as Catalog;
    const texts = Object.fromEntries(
      Object.entries(strings).map(([key, { localizations }]) => [
        key,
        {
          localizations: Object.fromEntries(
            Object.entries(localizations).map(([language, unit]) => [
              language,
              { stringUnit: { value: unit.stringUnit.value } },
            ]),
          ),
        },
      ]),
    );
    return {
      code: `export default ${JSON.stringify({ strings: texts })};`,
      map: null,
    };
  },
};

// https://vite.dev/config/
export default defineConfig(async () => ({
  plugins: [catalogs, licences, react()],

  build: {
    target: "es2018",
  },

  // Vite options tailored for Tauri development and only applied in `tauri dev` or `tauri build`
  //
  // 1. prevent Vite from obscuring rust errors
  clearScreen: false,
  // 2. tauri expects a fixed port, fail if that port is not available
  server: {
    port: 1420,
    strictPort: true,
    host: host || false,
    hmr: host
      ? {
          protocol: "ws",
          host,
          port: 1421,
        }
      : undefined,
    watch: {
      // 3. tell Vite to ignore watching `src-tauri`
      ignored: ["**/src-tauri/**"],
    },
  },
}));
