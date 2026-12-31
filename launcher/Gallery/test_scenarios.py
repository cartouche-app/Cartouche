"""The gallery's scenarios against the catalogue. A scenario whose name ends
in -no-sheet shows the sheet of a game that has none in catalog/games: its
screenshot is there for what Cartouche says of such a game. Metroid Dread
stood in iphone-sheet-gpu-no-bc-converted-no-sheet until the game sheets of
10 December gave it one, and the screenshot showed its sheet; the next game
that gets a sheet fails this test in the pull request that brings it. A scenario
with a text size names one of iOS's: iOS shows its default for a name it
does not know, and the screenshot would pass for the size asked for.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'
"""

import json
import re
import unittest

from test_heartbeat import HERE, ROOT

# The ends of iOS's names for its text sizes (UIContentSizeCategory), but for
# its default, L, which a scenario has without naming it.
TEXT_SIZES = {"XS", "S", "M", "XL", "XXL", "XXXL",
              "AccessibilityM", "AccessibilityL", "AccessibilityXL", "AccessibilityXXL", "AccessibilityXXXL"}


class Scenarios(unittest.TestCase):
    def test_a_text_size_is_one_of_ioss(self):
        sized = {scenario["name"]: scenario["textSize"] for scenario in json.loads((HERE / "scenarios.json").read_text())["scenarios"]
                 if "textSize" in scenario}
        self.assertTrue(sized)
        self.assertEqual({name: size for name, size in sized.items() if size not in TEXT_SIZES}, {})

    def test_a_scenario_without_a_sheet_shows_a_game_that_has_none(self):
        scenarios = json.loads((HERE / "scenarios.json").read_text())["scenarios"]
        catalog = json.loads((ROOT / "catalog/nxnative.json").read_text())
        known = {game["titleId"] for game in catalog["games"]}
        without = [scenario for scenario in scenarios if scenario["name"].endswith("-no-sheet")]
        self.assertTrue(without)
        for scenario in without:
            with self.subTest(scenario["name"]):
                title = scenario["sheet"]
                self.assertIn(title, known)
                self.assertFalse((ROOT / "catalog/games" / f"{title}.json").exists(),
                                 f"{title} has a sheet now: show a game without one")

    def test_capture_sh_opens_each_scenario(self):
        # With capture.sh's own arguments(): a scenario without a key it reads
        # of every one stops it there, on the CI's Mac, and the screens after
        # that one are not taken.
        python = (HERE / "capture.sh").read_text().split("<<'PY'\n", 1)[1].split("\nPY\n", 1)[0]
        script = {"document": json.loads((HERE / "scenarios.json").read_text())}
        exec(re.search(r"(?ms)^def arguments\(scenario\):\n.*?(?=^def )", python).group(0), script)
        for scenario in script["document"]["scenarios"]:
            with self.subTest(scenario["name"]):
                self.assertIn(scenario["name"], script["arguments"](scenario))


if __name__ == "__main__":
    unittest.main()
