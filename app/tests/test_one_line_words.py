"""Checks the length of the words shown on one line that nothing wraps or
shrinks, as a choice in a menu's button or the placeholder of a field. Longer
than its place, a text is cut with an ellipsis in its own language alone,
which only the gallery's pictures in that language would show.

Each key of PLACES has the most characters its place shows whole, counted on
the gallery's pictures; and so has what the home says of a game, on two lines.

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

# What the home says of the game in focus, under its name: two lines, each of
# some 50 characters where they are the shortest, beside the bars of an iPhone
# Duo folded. A server's long name shrinks them a little.
UNDER_A_GAME = 100
SAID_OF_A_GAME = (
    "status.update.long", "status.update.offline", "status.update.signedOut", "status.stored.long",
    "status.stored.offline", "status.stored.signedOut", "status.cloud.long", "status.mac.long",
    "status.bringup.long", "status.unknown.long", "running.paused", "running.paused.controller",
)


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

    def test_what_the_home_says_of_a_game_takes_two_lines(self):
        texts = json.loads((ROOT / "launcher/Sources/Cartouche.xcstrings").read_text(encoding="utf-8"))["strings"]
        for key in SAID_OF_A_GAME:
            for language, found in texts[key]["localizations"].items():
                words = found["stringUnit"]["value"]
                with self.subTest(key=key, language=language, words=words):
                    self.assertLessEqual(len(words), UNDER_A_GAME, "cut under the game's name")


if __name__ == "__main__":
    unittest.main()
