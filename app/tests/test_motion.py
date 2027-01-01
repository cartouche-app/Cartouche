"""Checks what no other test sees of Motion, among a game's settings
(docs/decisions/276.md):

- the game measurements say the motion the player chose among the game's
  settings, on the iPhone as on the Mac, whose own tests read a session's;
- the documentation says each choice, in each language's words.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
MOTION = SOURCES / "CartoucheMotion.swift"
WORDS = SOURCES / "Cartouche.xcstrings"
DOCS = ROOT / "docs-site" / "src" / "content" / "docs"
# What makes each session's report, on the iPhone and on the Mac.
TELEMETRY = [SOURCES / "CartoucheTelemetry.swift",
             ROOT / "builder" / "mac" / "Sources" / "CartoucheConsole" / "Mac" / "ConsoleTelemetry.swift"]


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


class MotionTest(unittest.TestCase):
    def test_the_measurements_say_the_motion_the_player_chose(self):
        for path in TELEMETRY:
            with self.subTest(path.name):
                said = re.findall(r"settings\(for: app, tileKey: \"\"\)\.(\w+)", read(path))
                self.assertEqual(said, ["measured"], "the settings of the game's list alone leave the motion out")

    def test_the_documentation_says_each_choice(self):
        entries = json.loads(read(WORDS))["strings"]
        # The choices, in their order on the page: those of the Mac have no
        # iPhone among them.
        cases = re.findall(r"^    case (\w+)$", read(MOTION), re.M)
        self.assertEqual(cases, ["automatic", "iPhone", "controller", "rightStick", "off"])
        for folder in ("", "fr", "es", "de"):
            for page, choices in (("iphone/game-settings.md", cases), ("mac/console.md", ["automatic", "rightStick", "off"])):
                with self.subTest(f"{folder}/{page}"):
                    text = read(DOCS / folder / page).replace("’", "'")
                    for key in ["settings.motion"] + ["settings.motion." + choice for choice in choices]:
                        word = entries[key]["localizations"][folder or "en"]["stringUnit"]["value"].replace("’", "'")
                        self.assertRegex(text, r"\*\*" + re.escape(word) + r"( ?:)?\*\*")


if __name__ == "__main__":
    unittest.main()
