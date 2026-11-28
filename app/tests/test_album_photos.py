"""The question iOS and macOS ask before Cartouche first adds the pictures of
a game's album to Photos (decision 186): NSPhotoLibraryAddUsageDescription,
in Cartouche's words in place of LiveContainer's on the iPhone
(app/scripts/package.sh), and in the console's app on the Mac
(builder/mac/bundle.sh), in English, French, Spanish and German alike; and
Cartouche asks only to add to the library, never to read it
(launcher/Sources/CartoucheAlbumView.swift)."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
BUNDLE = ROOT / "builder" / "mac" / "bundle.sh"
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
    """The text bundle.sh writes in each lproj's InfoPlist.strings."""
    text = BUNDLE.read_text(encoding="utf-8")
    texts = {}
    for language, body in re.findall(r'Resources/([a-z]{2})\.lproj/InfoPlist\.strings" <<\'STRINGS\'\n(.*?)\nSTRINGS', text, re.DOTALL):
        found = re.search(r'^"' + KEY + r'" = "([^"]+)";$', body, re.MULTILINE)
        if found:
            texts[language] = found.group(1)
    return texts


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
        self.assertIn(f"<key>{KEY}</key>\n  <string>{package_texts()['en']}</string>", script)

    def test_cartouche_only_adds_to_photos(self):
        # The question says Cartouche adds pictures and never reads them:
        # only the add-only access is ever asked for.
        swift = ALBUM_VIEW.read_text(encoding="utf-8")
        self.assertIn("requestAuthorization(for: .addOnly)", swift)
        self.assertNotIn(".readWrite", swift)
        self.assertNotIn("PHAsset.fetch", swift)
        for path in [PACKAGE, BUNDLE]:
            with self.subTest(path=path.name):
                self.assertNotIn("NSPhotoLibraryUsageDescription", path.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
