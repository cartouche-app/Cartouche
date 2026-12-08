"""The question iOS and macOS ask before a picture first goes to Photos
(decision 186): NSPhotoLibraryAddUsageDescription, in Cartouche's words in
place of LiveContainer's on the iPhone (its String Catalog
app/InfoPlist.xcstrings, which app/scripts/game_questions.py writes, as
package.sh runs it, in the app and in LiveProcess, where a game runs behind
the console and asks it when the player takes a screenshot: nxnative's Take
Screenshot and a controller's Capture button, since its commit dc9d8284),
and in the console's app on the Mac (its String
Catalog builder/mac/Resources/InfoPlist.xcstrings, which bundle.sh writes in
the app), in English, French, Spanish and German alike; and
Cartouche asks only to add to the library, never to read it
(launcher/Sources/CartoucheAlbumView.swift). Cartouche 0.20.0 still had
LiveContainer's words in LiveProcess, in English whatever the iPhone's
language."""

import json
import plistlib
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
SCRIPTS = ROOT / "app" / "scripts"
IPHONE_CATALOG = ROOT / "app" / "InfoPlist.xcstrings"
GAME_QUESTIONS = SCRIPTS / "game_questions.py"
BUNDLE = ROOT / "builder" / "mac" / "bundle.sh"
MAC_CATALOG = ROOT / "builder" / "mac" / "Resources" / "InfoPlist.xcstrings"
ALBUM_VIEW = ROOT / "launcher" / "Sources" / "CartoucheAlbumView.swift"
KEY = "NSPhotoLibraryAddUsageDescription"
LANGUAGES = ["en", "fr", "es", "de"]
# The word for Photos, the app, in each language.
PHOTOS = {"en": "Photos", "fr": "Photos", "es": "Fotos", "de": "Fotos"}
# LiveContainer's words for every question, as Xcode writes them in its
# app's Info.plist and LiveProcess's.
GUEST = "The guest app is requesting for this permission."


def catalog_texts(path):
    """The text the catalog at PATH gives each language."""
    localizations = json.loads(path.read_text(encoding="utf-8"))["strings"][KEY]["localizations"]
    return {language: unit["stringUnit"]["value"] for language, unit in localizations.items()}


def package_texts():
    """The text the iPhone's catalog gives each language, which
    game_questions.py writes in the app and in LiveProcess."""
    return catalog_texts(IPHONE_CATALOG)


def bundle_texts():
    """The text the Mac's catalog gives each language, which bundle.sh writes
    in the Info.plist and each lproj's InfoPlist.strings."""
    return catalog_texts(MAC_CATALOG)


def scripts_package_runs_on_the_app():
    """The Python scripts package.sh runs on the app alone, in its order:
    python3 "$HERE/<script>.py" "$APP"."""
    names = re.findall(r'^python3 "\$HERE/([\w.]+\.py)" "\$APP"$', PACKAGE.read_text(encoding="utf-8"), re.MULTILINE)
    return [SCRIPTS / name for name in names]


def read(path):
    return plistlib.loads(path.read_bytes())


class AlbumPhotosTests(unittest.TestCase):
    def setUp(self):
        # Cartouche's app as package.sh has it when it comes to these
        # scripts, from LiveContainer's as Xcode builds it: LiveContainer's
        # words in its Info.plist and in LiveProcess's (from LiveProcess's
        # build settings), Cartouche's name in each localization of the app,
        # the localizations LiveContainer has among them, none in LiveProcess.
        self.folder = tempfile.TemporaryDirectory()
        self.app = Path(self.folder.name) / "LiveContainer.app"
        self.app.mkdir()
        (self.app / "Info.plist").write_bytes(plistlib.dumps(
            {"CFBundleDisplayName": "LiveContainer", KEY: GUEST, "NSPhotoLibraryUsageDescription": GUEST}))
        for name in ("en", "fr", "fr_CA", "es", "es_419", "de", "it", "ja"):
            (self.app / f"{name}.lproj").mkdir()
            (self.app / f"{name}.lproj" / "InfoPlist.strings").write_bytes(plistlib.dumps(
                {"CFBundleDisplayName": "Cartouche", "CFBundleName": "Cartouche"}))
        self.live_process = self.app / "PlugIns" / "LiveProcess.appex"
        self.live_process.mkdir(parents=True)
        (self.live_process / "Info.plist").write_bytes(plistlib.dumps(
            {"CFBundleDisplayName": "LiveProcess", KEY: GUEST, "NSPhotoLibraryUsageDescription": GUEST}))

    def tearDown(self):
        self.folder.cleanup()

    def package(self):
        """Runs on the app what package.sh runs on it, as it runs it."""
        scripts = scripts_package_runs_on_the_app()
        self.assertTrue(scripts, "package.sh runs no Python script on the app alone")
        for script in scripts:
            subprocess.run([sys.executable, str(script), str(self.app)], check=True, capture_output=True, text=True)

    def test_the_iphone_asks_in_cartouches_words_in_every_language(self):
        texts = package_texts()
        self.assertEqual(sorted(texts), sorted(LANGUAGES))
        for language, value in texts.items():
            with self.subTest(language=language):
                self.assertIn(PHOTOS[language], value)
                self.assertNotIn("guest app", value.lower())
        self.assertEqual(len(set(texts.values())), len(LANGUAGES), "each language its own words")
        # The catalog's words only, written by one script: never a copy of
        # them in package.sh, nor a word of its own about this question.
        script = PACKAGE.read_text(encoding="utf-8")
        self.assertIn('words() { python3 "$HERE/info_plist_words.py" "$1" "$2"; }', script)
        self.assertNotIn("PHOTOS_ADD", script)
        self.assertNotRegex(script, rf"(plutil|\$PB)[^\n]*{KEY}")
        self.assertIn(GAME_QUESTIONS, scripts_package_runs_on_the_app())

    def test_cartouche_and_a_game_in_its_place_ask_in_cartouches_words(self):
        # The question of the app, which Cartouche's Save to Photos asks,
        # and a game that runs in Cartouche's place as it takes a screenshot.
        texts = package_texts()
        self.package()
        self.assertEqual(read(self.app / "Info.plist")[KEY], texts["en"])
        said = {lproj.name[: -len(".lproj")]: read(lproj / "InfoPlist.strings")[KEY] for lproj in self.app.glob("*.lproj")}
        self.assertEqual(said, {"en": texts["en"], "fr": texts["fr"], "fr_CA": texts["fr"], "es": texts["es"],
                                "es_419": texts["es"], "de": texts["de"], "it": texts["en"], "ja": texts["en"]})

    def test_a_game_behind_the_console_asks_in_cartouches_words(self):
        # LiveProcess, where a game runs behind the console, the way an
        # iPhone starts a game since iOS 18: in Cartouche 0.20.0 its question
        # was still LiveContainer's, in English in every language, the first
        # time the player took a screenshot in a game.
        texts = package_texts()
        self.package()
        self.assertEqual(read(self.live_process / "Info.plist")[KEY], texts["en"])
        made = sorted(lproj.name[: -len(".lproj")] for lproj in self.live_process.glob("*.lproj"))
        self.assertEqual(made, sorted(LANGUAGES))
        for language in made:
            with self.subTest(language=language):
                self.assertEqual(read(self.live_process / f"{language}.lproj" / "InfoPlist.strings")[KEY], texts[language])
        for path in [self.app / "Info.plist", self.live_process / "Info.plist", *self.app.rglob("InfoPlist.strings")]:
            with self.subTest(path=str(path.relative_to(self.app))):
                self.assertNotEqual(read(path).get(KEY), GUEST)

    def test_the_mac_asks_the_same_in_every_language(self):
        texts = bundle_texts()
        self.assertEqual(texts, package_texts())
        script = BUNDLE.read_text(encoding="utf-8")
        self.assertIn('python3 "$here/info_plist.py" "$here/Resources/InfoPlist.xcstrings" "$app"', script)
        # The catalog's words only, never a copy of them in the script.
        self.assertNotIn(KEY, script)

    def test_cartouche_only_adds_to_photos(self):
        # The question says Cartouche adds pictures and never reads them:
        # only the add-only access is ever asked for.
        swift = ALBUM_VIEW.read_text(encoding="utf-8")
        self.assertIn("requestAuthorization(for: .addOnly)", swift)
        self.assertNotIn(".readWrite", swift)
        self.assertNotIn("PHAsset.fetch", swift)
        for path in [PACKAGE, IPHONE_CATALOG, GAME_QUESTIONS, BUNDLE, MAC_CATALOG]:
            with self.subTest(path=path.name):
                self.assertNotIn("NSPhotoLibraryUsageDescription", path.read_text(encoding="utf-8"))
        # The question to read it stays LiveContainer's, which nothing asks.
        self.package()
        for path in [self.app / "Info.plist", self.live_process / "Info.plist"]:
            with self.subTest(path=str(path.relative_to(self.app))):
                self.assertEqual(read(path)["NSPhotoLibraryUsageDescription"], GUEST)


if __name__ == "__main__":
    unittest.main()
