"""Checks every catalog of Cartouche's words: the one format they are kept in,
whichever program shows them (docs/decisions/196.md).

A catalog is Apple's String Catalog, a file NAME.xcstrings, as Xcode writes it
and opens it: each text under its key, in every language Cartouche speaks.
Each program reads its own and fills in its values its own way:

- every catalog of the repository is listed in CATALOGS, with the kind of
  values its program fills in: a new one says it here;
- each is written as Xcode writes it, English its source language, and each
  of its texts was added by hand (extractionState manual, which Xcode leaves
  alone), with a comment for its translators or none, translated in every
  language of LANGUAGES and never empty;
- each language's text has the values its English has, as its program fills
  them in: printf's (%@, %lld, %1$@) for Swift, {name} for Python and the
  site's script, {{name}} for i18next, ${name} for App Intents, and none
  in the questions of an Info.plist, which the system shows as they are;
- the French says vous to the player, whichever program speaks.

What each program says of its own words stays in its own tests: that its code
uses the keys its catalog has, with the same English
(test_launcher_strings.py, test_mac_console.py, test_mac_words.py), and its
rules of spacing.

A language more is a line of LANGUAGES, and its texts in every catalog.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import string
import subprocess
import unittest
from pathlib import Path

from test_launcher_strings import placeholders as printf_values

ROOT = Path(__file__).resolve().parents[2]
LANGUAGES = ("en", "fr", "es", "de")

# Each catalog, from the repository's root, and the values its program
# fills in.
CATALOGS = {
    # The app on the iPhone and the iPad, and the console's screens on the
    # Mac (CartoucheText.s and f).
    "launcher/Sources/Cartouche.xcstrings": "printf",
    # What iOS asks for it, the questions of its Info.plist
    # (app/scripts/info_plist_words.py).
    "app/InfoPlist.xcstrings": "none",
    # The words of its App Intents, which Siri and the Shortcuts app show:
    # their titles, and Siri's phrases (app/scripts/app_intents.py).
    "launcher/AppIntents/Localizable.xcstrings": "intents",
    "launcher/AppIntents/AppShortcuts.xcstrings": "intents",
    # The Mac's words over the launcher's in the console, and the console's
    # own (builder/mac/console/strings.py).
    "builder/mac/console/Console.xcstrings": "printf",
    # The windows of Cartouche for Mac, its menu bar and its messages
    # (builder/mac/Sources/BuilderKit/L10n.swift).
    "builder/mac/Resources/Mac.xcstrings": "printf",
    # What macOS asks for Cartouche for Mac, the questions of its Info.plist
    # (builder/mac/info_plist.py).
    "builder/mac/Resources/InfoPlist.xcstrings": "none",
    # The builder's engine, whose messages the Mac shows
    # (builder/cartouche_builder/i18n.py).
    "builder/cartouche_builder/Engine.xcstrings": "python",
    # The Cartouche Installer's window (installer/src/catalog.ts).
    "installer/src/Installer.xcstrings": "i18next",
    # The showcase site's pages, as HTML (site/tools/words.py).
    "site/Site.xcstrings": "site",
}

# The phrases the player says to Siri, who say them as they like.
SAID_BY_THE_PLAYER = "launcher/AppIntents/AppShortcuts.xcstrings"

# What French says to one it calls tu: the words that go with it, and what it
# tells them to do, by the English it translates. "Installe" is also what a
# button does ("Installe les outils gratuits"), which English tells from an
# order: "Installs", not "Install".
TU = re.compile(r"\b(?:tu|toi|ton|ta|tes)\b|\bt['’]", re.IGNORECASE)
TU_ORDERS = {
    "add": "ajoute", "allow": "autorise", "ask": "demande", "check": "vérifie", "choose": "choisis", "close": "ferme",
    "connect": "connecte|branche|relie", "delete": "supprime|efface", "download": "télécharge", "enter": "entre|saisis|tape",
    "give": "donne", "go": "va", "install": "installe", "keep": "garde", "look": "regarde", "make": "fais|libère",
    "move": "déplace|mets", "open": "ouvre", "paste": "colle", "plug": "branche", "press": "appuie", "put": "mets",
    "quit": "quitte", "remove": "retire|enlève", "restart": "redémarre", "run": "lance", "select": "sélectionne|choisis",
    "send": "envoie", "sign": "connecte|signe", "start": "lance|démarre", "take": "prends", "tap": "touche", "try": "réessaie|essaie",
    "turn": "active|allume|éteins", "type": "tape|saisis", "unlock": "déverrouille", "update": "mets", "use": "utilise",
    "wait": "attends|patiente",
}
ORDER = r"(?:^|[.!?:;]\s+)(?:%s)\b"


def python_values(text: str) -> list[str]:
    """The fields of a text str.format fills in, {name}, by name."""
    return sorted(field for _, field, _, _ in string.Formatter().parse(text) if field is not None)


def site_values(text: str) -> list[str]:
    """The values the site's script fills in, {name}, by name."""
    return sorted(re.findall(r"\{(\w+)\}", text))


def i18next_values(text: str) -> list[str]:
    """The values i18next fills in, {{name}}, by name."""
    return sorted(re.findall(r"\{\{\s*([^{}]+?)\s*\}\}", text))


def intents_values(text: str) -> list[str]:
    """The parameters of an App Intent's words, ${name}, by name."""
    return sorted(re.findall(r"\$\{(\w+)\}", text))


def no_values(text: str) -> list[str]:
    """The signs a value would begin with, in a text nothing fills in."""
    return re.findall(r"[%{}]", text)


VALUES = {
    "printf": printf_values,
    "python": python_values,
    "i18next": i18next_values,
    "site": site_values,
    "intents": intents_values,
    "none": no_values,
}


def tracked_catalogs() -> list[str]:
    """The catalogs of the repository, not those of its submodules."""
    listed = subprocess.run(["git", "ls-files", "-z", "--", "*.xcstrings"], cwd=ROOT, capture_output=True,
                            check=True).stdout.decode()
    return sorted(path for path in listed.split("\0") if path)


def written_as_xcode_writes(catalog: dict) -> str:
    return json.dumps(catalog, indent=2, separators=(",", " : "), ensure_ascii=False, sort_keys=True) + "\n"


class Catalogs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.texts = {path: (ROOT / path).read_text(encoding="utf-8") for path in CATALOGS}
        cls.catalogs = {path: json.loads(text) for path, text in cls.texts.items()}

    def test_every_catalog_is_listed(self):
        self.assertEqual(tracked_catalogs(), sorted(CATALOGS))
        self.assertTrue(set(CATALOGS.values()) <= set(VALUES))

    def test_each_is_written_as_xcode_writes_it(self):
        for path, catalog in self.catalogs.items():
            with self.subTest(catalog=path):
                self.assertEqual(sorted(catalog), ["sourceLanguage", "strings", "version"])
                self.assertEqual(catalog["sourceLanguage"], "en")
                self.assertEqual(catalog["version"], "1.0")
                self.assertTrue(catalog["strings"])
                self.assertEqual(self.texts[path], written_as_xcode_writes(catalog))

    def test_every_text_is_in_every_language(self):
        for path, catalog in self.catalogs.items():
            for key, entry in catalog["strings"].items():
                with self.subTest(catalog=path, key=key):
                    self.assertEqual(sorted(set(entry) - {"comment"}), ["extractionState", "localizations"])
                    self.assertEqual(entry["extractionState"], "manual")
                    self.assertTrue(entry.get("comment", "-").strip())
                    self.assertEqual(sorted(entry["localizations"]), sorted(LANGUAGES))
                    for language in LANGUAGES:
                        localization = entry["localizations"][language]
                        self.assertEqual(sorted(localization), ["stringUnit"], language)
                        unit = localization["stringUnit"]
                        self.assertEqual(unit["state"], "translated", language)
                        self.assertTrue(unit["value"].strip(), language)

    def test_the_french_says_vous(self):
        for path, catalog in self.catalogs.items():
            if path == SAID_BY_THE_PLAYER:
                continue
            for key, entry in catalog["strings"].items():
                french = " ".join(entry["localizations"]["fr"]["stringUnit"]["value"].split())
                english = " ".join(entry["localizations"]["en"]["stringUnit"]["value"].split())
                said = TU.findall(french)
                for order, tu in TU_ORDERS.items():
                    if re.search(ORDER % order, english, re.IGNORECASE):
                        said += re.findall(ORDER % tu, french, re.IGNORECASE)
                with self.subTest(catalog=path, key=key):
                    self.assertEqual(said, [], french)

    def test_each_language_fills_in_the_values_of_the_english(self):
        for path, catalog in self.catalogs.items():
            values = VALUES[CATALOGS[path]]
            for key, entry in catalog["strings"].items():
                english = values(entry["localizations"]["en"]["stringUnit"]["value"])
                for language in LANGUAGES:
                    with self.subTest(catalog=path, key=key, language=language):
                        self.assertEqual(values(entry["localizations"][language]["stringUnit"]["value"]), english)


if __name__ == "__main__":
    unittest.main()
