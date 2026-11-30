/// The window's words: Installer.xcstrings, a String Catalog as every
/// program of Cartouche keeps its words (docs/decisions/196.md), each text
/// under its key in English, French, Spanish and German, with its values to
/// fill in as {{name}}. A key's parts, between its dots, are where i18next
/// finds it, "common.confirm" under "common"; a part that is a number is a
/// place in a list, as an error's suggestions are.

export type Catalog = {
  strings: Record<
    string,
    { localizations: Record<string, { stringUnit: { value: string } }> }
  >;
};

type Texts = { [part: string]: Texts | string } | (Texts | string)[];

/// A node whose parts are 0, 1, 2… is a list, in that order.
const listed = (node: Texts | string): Texts | string => {
  if (typeof node === "string" || Array.isArray(node)) return node;
  const parts = Object.keys(node);
  const children = Object.fromEntries(
    parts.map((part) => [part, listed(node[part])]),
  );
  const isList =
    parts.length > 0 && parts.every((part, at) => part === String(at));
  return isList ? parts.map((part) => children[part]) : children;
};

/// LANGUAGE's texts in CATALOG, as i18next takes them.
export const textsOf = (catalog: Catalog, language: string): Texts => {
  const root: { [part: string]: Texts | string } = {};
  for (const [key, entry] of Object.entries(catalog.strings)) {
    const value = entry.localizations[language]?.stringUnit.value;
    if (value === undefined) continue;
    const parts = key.split(".");
    let node = root;
    for (const part of parts.slice(0, -1)) {
      node = (node[part] ??= {}) as { [part: string]: Texts | string };
    }
    node[parts[parts.length - 1]] = value;
  }
  return listed(root) as Texts;
};
