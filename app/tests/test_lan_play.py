"""Checks what lets the players of a game on the same Wi-Fi find each other
from Cartouche, once they turn on nxnative's LAN play (its DM_NETWORK): iOS
shows the player a question before anything looks around the local network,
with the words of NSLocalNetworkUsageDescription (app/InfoPlist.xcstrings,
which app/scripts/package.sh writes in the app), and lets an app look only
for the Bonjour types its Info.plist names (NSBonjourServices). Cartouche
has it ask, on its own screen (launcher/Sources/CartoucheLanPlay.swift): up
to 0.26.0 it left that to the game, whose process iOS may refuse behind the
console without asking.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import plistlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
QUESTIONS = ROOT / "app" / "InfoPlist.xcstrings"
APP_WORDS = ROOT / "launcher" / "Sources" / "Cartouche.xcstrings"
LAN_PLAY = ROOT / "launcher" / "Sources" / "CartoucheLanPlay.swift"
LIVECONTAINER = ROOT / "app" / "LiveContainer"
LANGUAGES = ("en", "fr", "es", "de")
# The name's quotes in each language; French ones hold no-break spaces.
QUOTED = {"en": "“{}”", "fr": "«\u00a0{}\u00a0»", "es": "«{}»", "de": "„{}“"}


def words(catalog: Path, key: str) -> dict[str, str]:
    """What CATALOG says for KEY, by language."""
    localizations = json.loads(catalog.read_text(encoding="utf-8"))["strings"][key]["localizations"]
    return {language: said["stringUnit"]["value"] for language, said in localizations.items()}


class LanPlayTests(unittest.TestCase):
    def test_the_question_names_the_setting_as_its_page_does(self):
        question = words(QUESTIONS, "NSLocalNetworkUsageDescription")
        setting = words(APP_WORDS, "setting.lanPlay")
        for language in LANGUAGES:
            with self.subTest(language=language):
                self.assertIn(QUOTED[language].format(setting[language]), question[language])

    def test_ios_lets_cartouche_look_for_what_the_games_announce(self):
        service = re.search(r'static let service = "([^"]+)"', LAN_PLAY.read_text(encoding="utf-8"))
        self.assertIsNotNone(service, "CartoucheLanPlay names no Bonjour type")
        info = LIVECONTAINER / "LiveContainer" / "Info.plist"
        if not info.is_file():
            self.skipTest("needs the LiveContainer submodule")
        # The app's list, which iOS reads for the extension a game runs in
        # behind the console too.
        self.assertIn(service.group(1), plistlib.loads(info.read_bytes())["NSBonjourServices"])


if __name__ == "__main__":
    unittest.main()
