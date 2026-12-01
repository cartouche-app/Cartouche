"""The question iOS and macOS ask before Cartouche first adds the pictures of
a game's album to Photos (decision 186): NSPhotoLibraryAddUsageDescription,
in Cartouche's words in place of LiveContainer's on the iPhone
(app/scripts/package.sh), and in the console's app on the Mac (its String
Catalog builder/mac/Resources/InfoPlist.xcstrings, which bundle.sh writes in
the app), in English, French, Spanish and German alike; and
Cartouche asks only to add to the library, never to read it
(launcher/Sources/CartoucheAlbumView.swift)."""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
BUNDLE = ROOT / "builder" / "mac" / "bundle.sh"
MAC_CATALOG = ROOT / "builder" / "mac" / "Resources" / "InfoPlist.xcstrings"
ALBUM_VIEW = ROOT / "launcher" / "Sources" / "CartoucheAlbumView.swift"
KEY = "NSPhotoLibraryAddUsageDescription"
LANGUAGES = ["en", "fr", "es", "de"]
# The word for Photos, the app, in each language.
PHOTOS = {"en": "Photos", "fr": "Photos", "es": "Fotos", "de": "Fotos"}


def package_texts():
    """The text package.sh gives each language: PHOTOS_ADD_EN, _FR..."""
    text = PACKAGE.read_text(encoding="utf-8")
    found = dict(re.findall(r'^PHOTOS_ADD_([A-Z]{2})="([^"]+)"$', text, re.MULTILINE))
    return {language.lower(): value for language, value in found.items()}


def bundle_texts():
    """The text the Mac's catalog gives each language, which bundle.sh writes
    in the Info.plist and each lproj's InfoPlist.strings."""
    catalog = json.loads(MAC_CATALOG.read_text(encoding="utf-8"))
    localizations = catalog["strings"][KEY]["localizations"]
    return {language: unit["stringUnit"]["value"] for language, unit in localizations.items()}


class AlbumPhotosTests(unittest.TestCase):
    def test_the_iphone_asks_in_cartouches_words_in_every_language(self):
        texts = package_texts()
        self.assertEqual(sorted(texts), sorted(LANGUAGES))
        for language, value in texts.items():
            with self.subTest(language=language):
                self.assertIn(PHOTOS[language], value)
                self.assertNotIn("guest app", value.lower())
        self.assertEqual(len(set(texts.values())), len(LANGUAGES), "each language its own words")
        script = PACKAGE.read_text(encoding="utf-8")
        # LiveContainer's own question, "The guest app is requesting...", is
        # replaced in the Info.plist and in every localization of it.
        self.assertIn(f'plutil -replace {KEY} -string "$PHOTOS_ADD_EN" "$APP/Info.plist"', script)
        self.assertIn(f'plutil -replace {KEY} -string "$PHOTOS_ADD" "$STRINGS"', script)
        for language in ["fr", "es", "de"]:
            with self.subTest(lproj=language):
                self.assertRegex(script, rf'{language}\.lproj\) [^\n]*PHOTOS_ADD="\$PHOTOS_ADD_{language.upper()}"')
        self.assertRegex(script, r'\*\) [^\n]*PHOTOS_ADD="\$PHOTOS_ADD_EN"')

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
        for path in [PACKAGE, BUNDLE, MAC_CATALOG]:
            with self.subTest(path=path.name):
                self.assertNotIn("NSPhotoLibraryUsageDescription", path.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
