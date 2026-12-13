"""nxnative_games.py on a small tree laid out as nxnative's dm/games."""

import tempfile
import unittest
from pathlib import Path

import nxnative_games

README = """# Game profiles

| Who | Picks the profile with | Reads |
|---|---|---|
| Host | `GAME=<id>` | tables |

## Games

| Game | Title ID | Build | SDK | Engine | Graphics | Frame rate |
|---|---|---|---|---|---|---|
| [13 Sentinels: Aegis Rim](01003FC01670C000/README.md) | `01003FC01670C000` | 1.10 | 11.4.3 | Vanillaware's engine | NVN | — |
| [13 Sentinels: Aegis Rim, Asian release](01008D7016438000/README.md) | `01008D7016438000` | 1.00 (base) | 11.4.3 | Vanillaware's engine | NVN | — |
| [Mario Kart World](0400C3F00006E000/README.md) | `0400C3F00006E000` | 1.0.0 (base) | 19.3.3 | Nintendo EPD | NVN2 | 60 |
| [Super Mario 3D All-Stars](010049900F546000/README.md) | `010049900F546000` | 1.1.4 | 10.8.1 | sead | NVN, Vulkan | — |
| [Celeste](01002B30028F6000/README.md) | `01002B30028F6000` | 1.4.1.1 | 7.3.2 | Monocle | NVN | 60 |
"""

# The table as it was before nxnative added its Frame rate column (up to
# November 2026), with its columns in another order.
OLDER_TABLE = """| Game | Title ID | Graphics | Build | SDK | Engine |
|---|---|---|---|---|---|
| [Celeste](01002B30028F6000/README.md) | `01002B30028F6000` | NVN | 1.4.1.1 | 7.3.2 | Monocle |
"""

PROFILES = {
    "01003FC01670C000": "# In bring-up: on the Mac a new game gets through the prologue\n"
                        "# ---- Identity ----\ntitle_id\t01003FC01670C000\nname\t13 Sentinels: Aegis Rim\n"
                        "app_category\tpublic.app-category.adventure-games\n",
    "01008D7016438000": "# Game profile of the Asian release\ntitle_id\t01008D7016438000\n"
                        "name\t13 Sentinels: Aegis Rim\napp_category\tpublic.app-category.adventure-games\n",
    "0400C3F00006E000": "# Mario Kart World (Switch 2). In bring-up: the base game\n# second line\n\n"
                        "# ---- Identity ----\ntitle_id\t0400C3F00006E000\nname\tMario Kart World\n"
                        "app_category\tpublic.app-category.racing-games\tsecond value\n",
    "010049900F546000": "# Plays on the Mac\ntitle_id\t010049900F546000\nname\tSuper Mario 3D All-Stars\n"
                        "app_category\tpublic.app-category.games\n",
    "010049900F546001": "# Super Mario 64, program 1\ntitle_id\t010049900F546001\nname\tSuper Mario 64\n"
                        "program_of\t010049900F546000\napp_category\tpublic.app-category.games\n",
    "01002B30028F6000": "# Plays on the Mac (title, file select) and on the iPhone\ntitle_id\t01002B30028F6000\n"
                        "name\tCeleste\napp_category\tpublic.app-category.action-games\n",
}

# The notes of some games (README.md), whose opening paragraphs are newer than
# the profile's comment.
NOTES = {
    "01003FC01670C000": "# 13 Sentinels: Aegis Rim\n\nVanillaware's engine. Playable on the iPhone; on the Mac\n"
                        "a new game gets through the prologue.\n\n## What it needs\n\nPlays on the Mac only.\n",
    "0400C3F00006E000": "# Mario Kart World\n\nPlays on the Mac from a dump; the iPhone is untested.\n\n"
                        "## Open\n\nPlays on the iPhone? Not tried.\n",
}


class NxnativeGamesTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        games = root / "dm" / "games"
        games.mkdir(parents=True)
        (games / "README.md").write_text(README, encoding="utf-8")
        for title_id, text in PROFILES.items():
            (games / title_id).mkdir()
            (games / title_id / "game.tsv").write_text(text, encoding="utf-8")
        for title_id, text in NOTES.items():
            (games / title_id / "README.md").write_text(text, encoding="utf-8")
        self.games = nxnative_games.games(root)

    def tearDown(self):
        self.tmp.cleanup()

    def game(self, title_id):
        return next(g for g in self.games if g["titleId"] == title_id)

    def test_one_entry_per_application_sorted_by_name(self):
        self.assertEqual([g["name"] for g in self.games],
                         ["13 Sentinels: Aegis Rim", "Celeste", "Mario Kart World", "Super Mario 3D All-Stars"])

    def test_a_regional_release_is_a_variant(self):
        self.assertEqual(self.game("01003FC01670C000")["variants"],
                         [{"titleId": "01008D7016438000", "region": "asia", "build": "1.00 (base)"}])

    def test_a_program_of_another_title_is_left_out(self):
        self.assertNotIn("010049900F546001", [g["titleId"] for g in self.games])

    def test_facts_from_the_profile_and_the_table(self):
        self.assertEqual(self.game("0400C3F00006E000"), {
            "titleId": "0400C3F00006E000",
            "name": "Mario Kart World",
            "platform": "switch2",
            "genre": "racing",
            "status": "mac",
            "engine": "Nintendo EPD",
            "build": "1.0.0 (base)",
            "sdk": "19.3.3",
            "graphics": "NVN2",
        })

    def test_the_graphics_api_from_the_table(self):
        # What a fork's conversion of BC textures covers: NVN's games alone
        # (launcher/Sources/CartoucheBCConversion.swift).
        self.assertEqual(self.game("01003FC01670C000")["graphics"], "NVN")
        self.assertEqual(self.game("010049900F546000")["graphics"], "NVN, Vulkan")

    def test_status_from_the_opening_comment(self):
        self.assertEqual(self.game("01002B30028F6000")["status"], "iphone")
        self.assertEqual(self.game("010049900F546000")["status"], "mac")
        self.assertEqual(nxnative_games.status("Game profile of Portal 2, SDK 13.3.0"), "unknown")

    def test_the_notes_say_it_before_the_comment(self):
        # The comment says bring-up, the notes' opening paragraphs say it plays on the iPhone.
        self.assertEqual(self.game("01003FC01670C000")["status"], "iphone")
        # The notes say the iPhone is untested, and only a later section asks: the Mac.
        self.assertEqual(self.game("0400C3F00006E000")["status"], "mac")
        self.assertEqual(nxnative_games.status("Game profile", "Plays on the Mac. The iPhone are not tested here."), "mac")
        self.assertEqual(nxnative_games.status("Game profile", "Brought up on the Mac and plays on the iPhone."), "iphone")
        self.assertEqual(nxnative_games.status("In bring-up", "Nothing said."), "bringup")

    def test_the_table_s_build_says_what_was_checked_on_the_mac(self):
        # nxnative's games of December 2026: the notes say nothing of where
        # the game plays, the table's build says what was checked on the Mac.
        games = Path(self.tmp.name) / "dm" / "games"
        readme = games / "README.md"
        rows = {
            "0100C2500FC20000": ("Splatoon 3", "12.0.0 (provisional Mac profile)"),
            "01004890117B2000": ("A Short Hike", "1.9.21.1 (Mac opening verified)"),
            "01001270012B6000": ("SONIC FORCES", "1.1.0 (Mac boot only)"),
            "0100A3900C3E2000": ("Paper Mario: The Origami King", "1.0.1"),
        }
        readme.write_text(readme.read_text(encoding="utf-8") + "".join(
            f"| [{name}]({title_id}/README.md) | `{title_id}` | {build} | 13.3.0 | Unity | NVN | — |\n"
            for title_id, (name, build) in rows.items()), encoding="utf-8")
        for title_id, (name, _) in rows.items():
            (games / title_id).mkdir()
            (games / title_id / "game.tsv").write_text(f"# {name}, SDK 13.3.0, NVN.\ntitle_id\t{title_id}\nname\t{name}\n")
            (games / title_id / "README.md").write_text(f"# {name}\n\nUnity, NVN. 60 fps.\n\n## Mac verification\n\n"
                                                        "Plays on the Mac to the end of its opening.\n")
        found = {game["titleId"]: game["status"] for game in nxnative_games.games(Path(self.tmp.name))}
        self.assertEqual(found["0100C2500FC20000"], "mac")
        self.assertEqual(found["01004890117B2000"], "mac")
        self.assertEqual(found["01001270012B6000"], "bringup")
        self.assertEqual(found["0100A3900C3E2000"], "unknown")
        # Each mark of the table's builds that names the Mac, as nxnative writes them.
        for build in ("1.0.3 (Mac tested)", "1.0.3, 1.0.5 (Mac tested)", "2.0.0 (Switch 2) (Mac)",
                      "4.0.1 (Switch 2, Mac Mario Kart Stadium tested)", "1.5.0.1 (Mac; iOS address space open)",
                      "1.0.0 (first song tested on Mac)", "1.0.4 (Mac, first-run screens)"):
            self.assertEqual(nxnative_games.status("Game profile", "", build), "mac", build)
        for build in ("1.1.0 (Mac boot only)", "1.0.0 (Mac bring-up)"):
            self.assertEqual(nxnative_games.status("Game profile", "", build), "bringup", build)
        for build in ("1.00 (base)", "2.0.0 (Switch 2)", "2.1.1 (Offline)", "1.0.0 (MacroSoft edition)"):
            self.assertEqual(nxnative_games.status("Game profile", "", build), "unknown", build)
        # The notes and the comment come first: the table only says what was checked on the Mac.
        self.assertEqual(nxnative_games.status("Game profile", "Plays on the iPhone.", "1.0 (Mac tested)"), "iphone")
        self.assertEqual(nxnative_games.status("In bring-up", "", "1.0 (Mac tested)"), "bringup")
        self.assertEqual(nxnative_games.status("Plays on the Mac", "", "1.2.0 (Mac boot only)"), "mac")

    def test_the_columns_by_their_headings_wherever_they_are(self):
        readme = Path(self.tmp.name) / "older.md"
        readme.write_text(OLDER_TABLE, encoding="utf-8")
        self.assertEqual(nxnative_games.read_table(readme), {"01002B30028F6000": {
            "name": "Celeste", "build": "1.4.1.1", "sdk": "7.3.2", "engine": "Monocle", "graphics": "NVN"}})

    def test_a_table_without_a_column_the_list_needs_stops(self):
        readme = Path(self.tmp.name) / "older.md"
        readme.write_text(OLDER_TABLE.replace("| SDK |", "| Version |"), encoding="utf-8")
        with self.assertRaisesRegex(SystemExit, "no column SDK"):
            nxnative_games.read_table(readme)

    def test_a_game_whose_row_misses_a_cell_is_left_out(self):
        games = Path(self.tmp.name) / "dm" / "games"
        readme = games / "README.md"
        readme.write_text(readme.read_text(encoding="utf-8")
                          + "| [Romancing SaGa 3](0100D0400D27A000/README.md) | `0100D0400D27A000` | 1.0.2 | 7.3.0 "
                            "| Unity | [60 fps option](0100D0400D27A000/README.md#frame-rate) |\n", encoding="utf-8")
        (games / "0100D0400D27A000").mkdir()
        (games / "0100D0400D27A000" / "game.tsv").write_text("title_id\t0100D0400D27A000\nname\tRomancing SaGa 3\n")
        found = [game["titleId"] for game in nxnative_games.games(Path(self.tmp.name))]
        self.assertNotIn("0100D0400D27A000", found)
        self.assertEqual(len(found), len(self.games))

    def test_a_profile_missing_from_the_table_stops(self):
        games = Path(self.tmp.name) / "dm" / "games"
        (games / "0100000000010000").mkdir()
        (games / "0100000000010000" / "game.tsv").write_text("title_id\t0100000000010000\nname\tX\n")
        with self.assertRaises(SystemExit):
            nxnative_games.games(Path(self.tmp.name))


if __name__ == "__main__":
    unittest.main()
