// What the pages tell the player of the app, compared with its code: two
// gestures, and the words under a game's cover.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const LANGUAGES = ['en', 'fr', 'es', 'de'];

const page = (language, name) =>
  readFileSync(join(root, 'src', 'content', 'docs', language === 'en' ? '' : language, name), 'utf8');
const source = (name) => readFileSync(join(root, '..', 'launcher', 'Sources', name), 'utf8');

// The Home button over a game fades away where it is, and a touch on that
// place brings it back. The app's own line says to touch just below: it shows
// just above the button, which a page does not.
test('the pages say to touch the hidden Home button where it was', () => {
  const opacity = source('CartoucheGameScreen.swift').match(/static let fadedHomeOpacity: CGFloat = ([\d.]+)/)?.[1];
  assert.ok(Number(opacity) > 0.01, `the faded button, at ${opacity}, takes no touch`);
  const place = { en: 'where it was', fr: 'là où il était', es: 'donde estaba', de: 'an der sie war' };
  const beside = { en: /\bbelow\b/, fr: /dessous/, es: /debajo/, de: /\bunter\b/ };
  for (const language of LANGUAGES) {
    for (const name of ['iphone/playing.md', 'help/troubleshooting.md']) {
      const line = page(language, name).split('\n').find((one) => one.includes(place[language]));
      assert.ok(line, `${language}, ${name}: nothing says "${place[language]}"`);
      assert.doesNotMatch(line, beside[language], `${language}, ${name}`);
    }
  }
});

// nxnative lays its games out upright too since one commit, whose day the app
// notes: a game built since turns on an iPad as on an iPhone.
test('the pages say from which build a game turns with the iPhone and the iPad', () => {
  const day = source('CartoucheGameOrientation.swift').match(/e2fadf2 \((\d+ \w+ \d{4})\)/)?.[1];
  assert.ok(day, 'the app no longer says since when');
  for (const language of LANGUAGES) {
    const said = new Intl.DateTimeFormat(language === 'en' ? 'en-GB' : language, { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(`${day} UTC`));
    for (const name of ['iphone/playing.md', 'iphone/ipad.md']) {
      const line = page(language, name).split('\n').find((one) => one.includes(said));
      assert.match(line ?? '', /iPad/, `${language}, ${name}: ${said}`);
    }
  }
});

// Under a game's cover, the app says one of nine things.
test('the pages say what each word under a cover means', () => {
  const { strings } = JSON.parse(source('Cartouche.xcstrings'));
  const shown = Object.keys(strings).filter((key) => key === 'status.ready' || /^status\.\w+\.short$/.test(key));
  assert.ok(shown.length > 8, `the app has no more than ${shown.length} words under a cover`);
  for (const language of LANGUAGES) {
    for (const key of shown) {
      const word = strings[key].localizations[language].stringUnit.value;
      assert.ok(page(language, 'iphone/console.md').includes(`\n| **${word}** | `), `${language}: ${word}`);
    }
  }
});
