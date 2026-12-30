/// <reference types="vite/client" />

/// A String Catalog, as vite.config.ts gives it: each text under its key,
/// in each language.
declare module "*.xcstrings" {
  const catalog: {
    strings: Record<
      string,
      { localizations: Record<string, { stringUnit: { value: string } }> }
    >;
  };
  export default catalog;
}

/// The licences of what the installer is built with, as ../licences.js
/// gathers them: the installer itself and each work, whose texts are numbers
/// in the list of them all.
declare module "virtual:licences" {
  export type Work = {
    name: string;
    version: string;
    licence: string;
    url: string;
    texts: number[];
  };
  const licences: { app: Work; works: Work[]; texts: string[] };
  export default licences;
}
