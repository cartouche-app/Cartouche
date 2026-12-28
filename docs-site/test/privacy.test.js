// The page Privacy tells players, each in their language, what docs/privacy.md
// tells in full: each part of the full text has its words there. A part it
// gains is told on the page in the same change, and named here.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

// Each part of the full text, by its heading there, with words that only what
// the page says of it has, in each language.
const TOLD = {
  'Your games, saves and accounts': { en: 'keychain', fr: 'trousseau', es: 'llavero', de: 'Schlüsselbund' },
  'Game measurements': { en: 'nxnative measured', fr: 'nxnative a mesuré', es: 'nxnative midió', de: 'gemessen hat' },
  'Cartouche for Mac': { en: 'each game it builds', fr: "chaque jeu qu'il construit", es: 'cada juego que compila', de: 'jedes Spiel, das er erstellt' },
  'Reporting a problem': { en: 'private repository', fr: 'dépôt privé', es: 'repositorio privado', de: 'privaten Repository' },
  'Games Cartouche does not know': { en: "the game's name", fr: 'le nom du jeu', es: 'el nombre del juego', de: 'den Namen des Spiels' },
  'Other connections': { en: 'Homebrew', fr: 'Homebrew', es: 'Homebrew', de: 'Homebrew' },
};

// The page, in each of its languages.
const PAGES = ['en', 'fr', 'es', 'de'].map((language) => [
  language,
  readFileSync(join(root, 'src/content/docs', language === 'en' ? '' : language, 'about/privacy.md'), 'utf8'),
]);

const full = readFileSync(join(root, '..', 'docs', 'privacy.md'), 'utf8');

test('the page Privacy tells each part of the full text, in every language', () => {
  const parts = [...full.matchAll(/^## (.+)$/gm)].map((heading) => heading[1].trim());
  assert.deepEqual(parts.toSorted(), Object.keys(TOLD).toSorted(), 'the parts of docs/privacy.md');
  const missing = PAGES.flatMap(([language, page]) =>
    parts.filter((part) => !page.includes(TOLD[part][language])).map((part) => `${language}: ${part}`));
  assert.deepEqual(missing, [], 'the page does not tell');
});

// The servers a sign-in to Apple asks for what a Mac shows Apple of itself,
// which volunteers run: those of the Installer and Cartouche for Mac, and of
// the iPhone, which app/tests/test_sidestore_anisette.py keeps the same.
test('the full text names each server a sign-in to Apple asks, and the page tells of them in every language', () => {
  const code = readFileSync(join(root, '..', 'installer/src-tauri/src/anisette.rs'), 'utf8');
  const [, count, list] = code.match(/^pub const SERVERS: \[&str; (\d+)\] = \[\n(.*?)^\];/ms) ?? [];
  const servers = [...(list ?? '').matchAll(/"https:\/\/([^"]+)"/g)].map((server) => server[1]);
  assert.ok(servers.length > 0 && servers.length === Number(count), 'the servers of anisette.rs');
  assert.deepEqual(servers.filter((server) => !full.includes(`\`${server}\``)), [], 'docs/privacy.md does not name');
  const told = { en: 'volunteers', fr: 'bénévoles', es: 'voluntarios', de: 'Freiwillige' };
  const missing = PAGES.filter(([language, page]) => !page.includes(told[language])).map(([language]) => language);
  assert.deepEqual(missing, [], 'the page does not tell of them in');
});

// Two that no code of this repository names: the list of such servers that the
// SideStore built into Cartouche reads as it starts, and where pip takes the
// Python packages of the Mac's builds.
test('the full text names the servers SideStore and pip reach by themselves', () => {
  const missing = ['`servers.sidestore.io`', 'Python Package Index (PyPI)'].filter((name) => !full.includes(name));
  assert.deepEqual(missing, [], 'docs/privacy.md does not name');
});
