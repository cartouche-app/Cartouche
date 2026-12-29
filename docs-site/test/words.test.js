// The names the documentation gives in bold are those on the reader's screen:
// where a page names a button, a page or a choice of one of the apps, it does
// so in the words that app has in that language (README.md, Working on it).
// The apps' own words are read from their catalogs, which a player's language
// is taken from: an app that renames a button has its page renamed with it.
//
// A name counts as an app's once two languages of a page give it that app's
// words, for the same one: a word in bold may be another app's, Tailscale's
// or Shortcuts', or a heading of the page's own.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const content = join(root, 'src', 'content', 'docs');
const LANGUAGES = ['en', 'fr', 'es', 'de'];

const CATALOGS = [
  'launcher/Sources/Cartouche.xcstrings',
  'launcher/AppIntents/Localizable.xcstrings',
  'builder/mac/Resources/Mac.xcstrings',
  'builder/mac/console/Console.xcstrings',
  'installer/src/Installer.xcstrings',
];

// A name as a sentence of its language bends it.
const BENT = { de: { 'erhöhtes speicherlimit': 'erhöhte speicherlimit' } };

const plain = (words) =>
  words
    .replace(/[\s\u00a0\u202f]+/g, ' ')
    .replaceAll('’', "'")
    .trim()
    .replace(/[.…:\s]+$/, '')
    .toLowerCase();

// Each word of the apps, in each language: words[language] gives the entries
// that say it, and entry[language] what an entry says.
const words = Object.fromEntries(LANGUAGES.map((language) => [language, new Map()]));
for (const catalog of CATALOGS) {
  for (const { localizations = {} } of Object.values(JSON.parse(readFileSync(join(root, '..', catalog), 'utf8')).strings)) {
    const entry = {};
    for (const language of LANGUAGES) {
      const value = localizations[language]?.stringUnit?.value;
      if (value) entry[language] = plain(value);
    }
    for (const [language, value] of Object.entries(entry)) {
      if (!words[language].has(value)) words[language].set(value, []);
      words[language].get(value).push(entry);
    }
  }
}

function walk(dir) {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? walk(path) : [path];
  });
}

// The names in bold of a page: a path of them, System › Storage, is each of
// its steps, and a link in one is its text.
const names = (page) =>
  [...page.matchAll(/\*\*(.+?)\*\*/gs)]
    .flatMap((bold) => bold[1].replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').split('›'))
    .map(plain)
    .filter(Boolean);

// What PAGES, a page's text in each language, call otherwise than the app: a
// line for each.
function otherwise(pages) {
  const said = Object.fromEntries(LANGUAGES.map((language) => [language, names(pages[language])]));
  const found = new Set();
  for (const from of LANGUAGES) {
    for (const name of new Set(said[from])) {
      const entries = words[from].get(name) ?? [];
      const asked = (language) => [...new Set(entries.map((entry) => entry[language]).filter(Boolean))];
      const sure = LANGUAGES.filter((language) => asked(language).some((word) => said[language].includes(word))).length > 1;
      for (const language of sure ? LANGUAGES : []) {
        // With an article before it, a page says the name still.
        const says = (word) => said[language].some((other) => other.includes(word) || other.includes(BENT[language]?.[word] ?? word));
        if (asked(language).length && !asked(language).some(says)) found.add(`${language}: ${asked(language).join(' or ')}`);
      }
    }
  }
  return [...found];
}

test('each page names the apps’ buttons and pages as the apps do, in its language', () => {
  const english = walk(content)
    .map((path) => relative(content, path))
    .filter((name) => /\.mdx?$/.test(name) && !LANGUAGES.some((language) => name.startsWith(`${language}/`)));
  assert.ok(english.length >= 25, `only ${english.length} pages in English`);
  let checked = 0;
  const wrong = english.flatMap((name) => {
    const pages = Object.fromEntries(
      LANGUAGES.map((language) => [language, readFileSync(join(content, language === 'en' ? '' : language, name), 'utf8')]),
    );
    checked += names(pages.en).filter((word) => words.en.has(word)).length;
    return otherwise(pages).map((line) => `${name}, ${line}`);
  });
  assert.ok(checked > 300, `only ${checked} names of the apps in the English pages`);
  assert.deepEqual(wrong, [], 'the apps say');
});

// How to remove Cartouche from a Mac (help/faq.md): the folder it leaves,
// with the games' build folders, the storage's passwords and, for a player
// who chose no saves folder, their saves, as the engine and the app name it.
test('the questions name what Cartouche leaves on a Mac, in every language', () => {
  const read = (file, words) => readFileSync(join(root, '..', 'builder', file), 'utf8').match(words)?.[1];
  const folder = read('cartouche_builder/paths.py', /^FOLDER_NAME = "(.+)"$/m);
  const saves = read('mac/Sources/BuilderKit/Engine.swift', /var saves: URL \{ root\.appendingPathComponent\("(.+?)"/);
  assert.ok(folder && saves, `${folder}, ${saves}`);
  for (const language of LANGUAGES) {
    const page = readFileSync(join(content, language === 'en' ? '' : language, 'help', 'faq.md'), 'utf8');
    assert.ok(page.includes(`\`~/Library/Application Support/${folder}\``), `${language}: the folder ${folder}`);
    assert.ok(page.includes(`\`${saves}\``), `${language}: its folder ${saves}`);
  }
});
