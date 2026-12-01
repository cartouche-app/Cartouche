"""Checks the words of Cartouche for Mac's own windows, its menu bar and its
messages: builder/mac/Resources/Mac.xcstrings against the keys and English
the code names (builder/mac/Sources/BuilderKit/L10n.swift, decision 196):

- tr("key", "English") and trf("key", "English %@", "\\(value)"), in the app's
  sources and its tests, name keys the catalog has, with the same English,
  and the catalog has no key the code does not name; only the tests name
  keys under "missing.", which it never has, to show their English;
- trf passes as many values as its text fills in, and tr none
  (test_catalogs.py checks that each language fills in the same), each a
  value of the app's, never words it would not translate;
- no text is written in its four languages where it is used, as the former
  tr(english, french, spanish, german) did;
- the app carries the catalog (bundle.sh);
- the questions macOS asks for the app, the keys of its Info.plist that
  macOS shows, are in their own catalog, Resources/InfoPlist.xcstrings,
  which info_plist.py writes in the app's Info.plist, in English, and in
  each language's InfoPlist.strings, as bundle.sh makes it.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import importlib.util
import json
import plistlib
import re
import tempfile
import unittest
from pathlib import Path

from test_launcher_strings import placeholders, swift_unescape

ROOT = Path(__file__).resolve().parents[2]
MAC = ROOT / "builder" / "mac"
CATALOG = MAC / "Resources" / "Mac.xcstrings"
INFO_PLIST_CATALOG = MAC / "Resources" / "InfoPlist.xcstrings"
CALL = re.compile(r"(?<![\w.])(trf?)\(")
# The keys the tests name to show a text the catalog lacks is in English.
MISSING = "missing."


def literal_end(text: str, start: int) -> int:
    """Where the string literal that opens at START ends, past its quote,
    interpolations and the literals inside them included."""
    i = start + 1
    while text[i] != '"':
        if text[i] == "\n":
            raise ValueError(f"a string that does not end on its line: {text[start:start + 60]!r}")
        if text.startswith("\\(", i):
            depth, i = 1, i + 2
            while depth:
                if text[i] == '"':
                    i = literal_end(text, i)
                    continue
                depth += {"(": 1, ")": -1}.get(text[i], 0)
                i += 1
            continue
        i += 2 if text[i] == "\\" else 1
    return i + 1


def calls(text: str) -> list[tuple[str, list[str]]]:
    """The tr and trf calls of a Swift file, outside its comments, its
    strings and the functions' own declarations: each function's name and
    its arguments' source."""
    found, i = [], 0
    while i < len(text):
        if text.startswith("//", i):
            i = text.find("\n", i) + 1 or len(text)
        elif text.startswith("/*", i):
            i = text.index("*/", i) + 2
        elif text.startswith('"""', i):
            i = text.index('"""', i + 3) + 3
        elif text.startswith('#"', i):
            i = text.index('"#', i + 2) + 2
        elif text[i] == '"':
            i = literal_end(text, i)
        elif (match := CALL.match(text, i)) and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] in "_.")) \
                and not text[:i].endswith("func "):
            arguments, i = [], match.end()
            while True:
                while text[i].isspace():
                    i += 1
                if text[i] == ")":
                    break
                if text[i] != '"':
                    raise ValueError(f"{match.group(1)}( takes string literals: {text[match.start():i + 40]!r}")
                end = literal_end(text, i)
                arguments.append(text[i:end])
                i = end
                while text[i].isspace():
                    i += 1
                if text[i] == ",":
                    i += 1
            found.append((match.group(1), arguments))
            i += 1
        else:
            i += 1
    return found


class MacWords(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        catalog = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
        cls.english = {key: entry["localizations"]["en"]["stringUnit"]["value"] for key, entry in catalog.items()}
        cls.calls = []
        for path in sorted(MAC.glob("Sources/**/*.swift")) + sorted(MAC.glob("Tests/**/*.swift")):
            for function, arguments in calls(path.read_text(encoding="utf-8")):
                cls.calls.append((path.relative_to(ROOT), function, arguments))

    def test_the_code_names_its_words_by_key(self):
        self.assertGreater(len(self.calls), 900)
        for path, function, arguments in self.calls:
            with self.subTest(path=str(path), call=arguments[:2]):
                self.assertGreaterEqual(len(arguments), 2)
                key, english = (swift_unescape(argument[1:-1]) for argument in arguments[:2])
                self.assertNotIn("\\(", arguments[0] + arguments[1], "a key and an English without values")
                if key.startswith(MISSING):
                    self.assertEqual(path.parts[:3], ("builder", "mac", "Tests"), "a key the catalog never has")
                    self.assertNotIn(key, self.english)
                else:
                    self.assertIn(key, self.english, "a key Mac.xcstrings does not have")
                    self.assertEqual(english, self.english[key])
                values = arguments[2:]
                if function == "tr":
                    self.assertEqual(values, [], "tr takes a key and its English: trf, for a text with values")
                    self.assertEqual(placeholders(english), [])
                else:
                    self.assertTrue(values, "trf for a text with values, tr otherwise")
                    self.assertEqual(len({value.split(":")[0] for value in placeholders(english)}), len(values))
                    for value in values if path.parts[2] == "Sources" else ():
                        self.assertRegex(value, r'^"\\\(.*\)"$', "the app passes a value as \"\\(value)\": "
                                         "a word written there would not be translated")

    def test_the_catalog_has_only_the_words_the_code_names(self):
        named = {swift_unescape(arguments[0][1:-1]) for _, _, arguments in self.calls}
        self.assertEqual(sorted(set(self.english) - named), [])

    def test_the_app_carries_the_catalog(self):
        bundle = (MAC / "bundle.sh").read_text(encoding="utf-8")
        self.assertIn('cp "$here/Resources/Mac.xcstrings" "$app/Contents/Resources/Mac.xcstrings"', bundle)
        l10n = (MAC / "Sources" / "BuilderKit" / "L10n.swift").read_text(encoding="utf-8")
        self.assertIn('Bundle.main.url(forResource: "Mac", withExtension: "xcstrings")', l10n)


def info_plist_module():
    spec = importlib.util.spec_from_file_location("info_plist", MAC / "info_plist.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read_strings(text: str) -> dict[str, str]:
    """A .strings file's "key" = "value"; lines."""
    found = {}
    for line in text.splitlines():
        match = re.fullmatch(r'"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";', line)
        if not match:
            raise ValueError(f"not a line of a .strings file: {line!r}")
        found[match.group(1)] = re.sub(r"\\(.)", lambda m: "\n" if m.group(1) == "n" else m.group(1), match.group(2))
    return found


class InfoPlistQuestionsTests(unittest.TestCase):
    """What macOS asks for Cartouche for Mac, in the words of its catalog."""

    def setUp(self):
        self.catalog = json.loads(INFO_PLIST_CATALOG.read_text(encoding="utf-8"))
        self.words = {language: {key: entry["localizations"][language]["stringUnit"]["value"]
                                 for key, entry in self.catalog["strings"].items()}
                      for language in ("en", "fr", "es", "de")}

    def test_the_app_holds_each_languages_words(self):
        with tempfile.TemporaryDirectory() as folder:
            app = Path(folder) / "Cartouche.app"
            (app / "Contents").mkdir(parents=True)
            with (app / "Contents" / "Info.plist").open("wb") as file:
                plistlib.dump({"CFBundleName": "Cartouche", "CFBundleDevelopmentRegion": "en"}, file)
            written = info_plist_module().write(INFO_PLIST_CATALOG, app)
            self.assertEqual(len(written), 5)
            with (app / "Contents" / "Info.plist").open("rb") as file:
                plist = plistlib.load(file)
            # The English, and the keys bundle.sh wrote kept.
            self.assertEqual(plist, {"CFBundleName": "Cartouche", "CFBundleDevelopmentRegion": "en", **self.words["en"]})
            for language, words in self.words.items():
                with self.subTest(language=language):
                    text = (app / "Contents" / "Resources" / f"{language}.lproj" / "InfoPlist.strings").read_text(encoding="utf-8")
                    self.assertEqual(read_strings(text), words)

    def test_a_quote_or_a_new_line_is_escaped(self):
        text = info_plist_module().strings({"Key": 'Say "yes"\nthen \\ go'})
        self.assertEqual(text, '"Key" = "Say \\"yes\\"\\nthen \\\\ go";\n')
        self.assertEqual(read_strings(text), {"Key": 'Say "yes"\nthen \\ go'})

    def test_the_words_are_only_in_the_catalog(self):
        bundle = (MAC / "bundle.sh").read_text(encoding="utf-8")
        self.assertIn('python3 "$here/info_plist.py" "$here/Resources/InfoPlist.xcstrings" "$app"', bundle)
        # After the Info.plist is written, before it is checked.
        self.assertLess(bundle.index("\nPLIST\n"), bundle.index("info_plist.py\" "))
        self.assertLess(bundle.index("info_plist.py\" "), bundle.index('plutil -lint "$app/Contents/Info.plist"'))
        self.assertNotIn("InfoPlist.strings\" <<", bundle)
        for key in self.catalog["strings"]:
            with self.subTest(key=key):
                self.assertTrue(key.startswith("NS") and key.endswith("UsageDescription"))
                self.assertNotIn(key, bundle)


if __name__ == "__main__":
    unittest.main()
