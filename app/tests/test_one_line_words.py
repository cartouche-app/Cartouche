"""Checks the length of the words shown on one line that nothing wraps or
shrinks, as a choice in a menu's button or the placeholder of a field. Longer
than its place, a text is cut with an ellipsis in its own language alone,
which only the gallery's pictures in that language would show.

Each key of PLACES has the most characters its place shows whole, counted on
the gallery's pictures.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

PLACES = {
    "launcher/Sources/Cartouche.xcstrings": {
        # The sign-in's first field, on the narrowest iPhone.
        "signIn.appleID": 34,
        # The code's field on Cartouche Cloud's page, in wide letters.
        "cloud.code.placeholder": 22,
        # A tab of the game's settings, one of four across the screen.
        "settings.category.saves": 12,
        # The titles of the forms that add a storage, between two buttons.
        "storage.title.smb": 18,
        "storage.title.s3": 18,
        "storage.title.server": 18,
        "storage.drive.title": 18,
    },
    "builder/mac/Resources/Mac.xcstrings": {
        # Settings, when to build again: the menu beside its title.
        "settings.rebuildAtMostEveryFew": 37,
    },
}


class OneLineWordsTest(unittest.TestCase):
    def test_no_language_is_cut(self):
        for catalog, places in PLACES.items():
            texts = json.loads((ROOT / catalog).read_text(encoding="utf-8"))["strings"]
            for key, most in places.items():
                self.assertIn(key, texts, catalog)
                for language, found in texts[key]["localizations"].items():
                    words = found["stringUnit"]["value"]
                    with self.subTest(key=key, language=language, words=words):
                        self.assertLessEqual(len(words), most, "too long for its place")


if __name__ == "__main__":
    unittest.main()
