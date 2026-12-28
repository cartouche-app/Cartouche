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

test('the page Privacy tells each part of the full text, in every language', () => {
  const full = readFileSync(join(root, '..', 'docs', 'privacy.md'), 'utf8');
  const parts = [...full.matchAll(/^## (.+)$/gm)].map((heading) => heading[1].trim());
  assert.deepEqual(parts.toSorted(), Object.keys(TOLD).toSorted(), 'the parts of docs/privacy.md');
  const missing = ['en', 'fr', 'es', 'de'].flatMap((language) => {
    const page = readFileSync(join(root, 'src/content/docs', language === 'en' ? '' : language, 'about/privacy.md'), 'utf8');
    return parts.filter((part) => !page.includes(TOLD[part][language])).map((part) => `${language}: ${part}`);
  });
  assert.deepEqual(missing, [], 'the page does not tell');
});
