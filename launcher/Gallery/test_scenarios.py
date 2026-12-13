"""The gallery's scenarios against the catalogue. A scenario whose name ends
in -no-sheet shows the sheet of a game that has none in catalog/games: its
screenshot is there for what Cartouche says of such a game. Metroid Dread
stood in iphone-sheet-gpu-no-bc-converted-no-sheet until the game sheets of
10 December gave it one, and the screenshot showed its sheet; the next game
that gets a sheet fails this test in the pull request that brings it.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'
"""

import json
import unittest

from test_heartbeat import HERE, ROOT


class Scenarios(unittest.TestCase):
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


if __name__ == "__main__":
    unittest.main()
