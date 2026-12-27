"""A game's sheet shows before the sections under its first screen are made.

On an iPhone, the sheet opens over the console on its header, the game's
description and the time played, which fill the screen. The rest, from the
Mac's builds to the technical details, joins its list once it shows, by the
next turn of the main thread (CartoucheGameSheetView.below): made with the
first screen, as up to Cartouche 0.25.0, it kept the main thread held longer
the first time a sheet opened, which the UI tests, whose watch allows 2 s,
went over in 23 openings of 527 from 19 to 26 December 2026.

The time itself changes with the Mac, so these read the source; the UI tests
open the sheet, scroll to each of these sections, and fail when the main
thread is held (expectMainThreadAnswered).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "launcher" / "Sources" / "CartoucheGameSheetView.swift"

# The sections under the first screen, in the order the sheet shows them.
UNDER = ["CartoucheMacBuildsSection", "CartoucheSavesSection", "CartoucheModsSection", "CartoucheCheatsSection",
         "CartoucheAmiiboSection", "CartoucheAlbumSection", "infoSection", "shortcutsSection", "manageSection",
         "CartoucheGameResultsSection", "detailsSection"]


def braces(code: str, opening: str) -> str:
    """What is between the braces that OPENING, a regular expression whose
    match ends with "{", opens in CODE."""
    found = re.search(opening, code)
    if not found:
        raise AssertionError(f"{SHEET.name} has no {opening}")
    depth, start = 1, found.end()
    for at in range(start, len(code)):
        depth += {"{": 1, "}": -1}.get(code[at], 0)
        if depth == 0:
            return code[start:at]
    raise AssertionError(f"{SHEET.name}: {opening} is never closed")


class GameSheetOpeningTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Without its comments, nor its strings, which could hold a brace.
        code = re.sub(r"//[^\n]*", "", SHEET.read_text(encoding="utf-8"))
        code = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', code)
        cls.list = braces(code, r"var body: some View \{\s*ScrollViewReader \{ reader in\s*List \{")
        cls.code = code

    def test_the_first_screen_does_not_make_the_sections_under_it(self):
        made = [name for name in UNDER if re.search(rf"\b{name}\b", self.list)]
        self.assertEqual(made, [], "Sections under the sheet's first screen, made with it: "
                                   "move them to CartoucheGameSheetView.below")

    def test_they_end_the_list_in_a_view_of_their_own_once_the_sheet_shows(self):
        self.assertRegex(self.list, r"if showsBelow \|\| !belowWaits \{\s*Below\(sheet: self\)\s*\}\s*$")
        self.assertRegex(self.code, r"private struct Below: View \{\s*let sheet: CartoucheGameSheetView\s*"
                                    r"var body: some View \{ sheet\.below \}\s*\}")
        self.assertRegex(self.code, r"\.onAppear \{[^{}]*DispatchQueue\.main\.async \{ showsBelow = true \}\s*\}")

    def test_the_sheet_still_has_each_of_them_in_order(self):
        below = braces(self.code, r"private var below: some View \{")
        self.assertEqual(re.findall(rf"\b(?:{'|'.join(UNDER)})\b(?=\(|\s*$)", below, re.MULTILINE), UNDER)


if __name__ == "__main__":
    unittest.main()
