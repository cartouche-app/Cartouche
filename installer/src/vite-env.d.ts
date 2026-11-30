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
