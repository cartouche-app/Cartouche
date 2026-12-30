"""Checks that nothing of the Mac app asks for more height than the lowest
screen of a Mac gives it. A laptop set to its largest text leaves a window
540 points between the menu bar and the Dock (Heights.lowest); macOS makes no
window shorter than its content asks, and hangs a sheet under the toolbar
whatever is left there. So a page or a sheet with a height of its own asks
the screen first (CartoucheMacScreen.height, ConsoleScreen.swift), as those
of Heights.swift do, or its last buttons are under the Dock there.

Whether they are whole in the lowest window is the layout check's to say, on
a Mac (LayoutCheck.swift).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "builder" / "mac" / "Sources"
HEIGHTS = SOURCES / "CartoucheBuilder" / "Heights.swift"
SCREEN = SOURCES / "CartoucheConsole" / "Mac" / "ConsoleScreen.swift"
# The pictures and the layout check choose their own sizes.
OWN_SIZES = {"Gallery.swift", "ConsoleGallery.swift", "LayoutCheck.swift"}
# The two sheets of the console's Storage page, the iPhone's file, which do
# not ask the screen yet.
WAITING = ["CartoucheStorageView.swift"] * 2

# A height given as a number, or as the one of a type's size
# (SettingsTab.size.height).
HEIGHT = re.compile(r"\b(?:minHeight|idealHeight|height): (\d+|[A-Z]\w*\.\w+\.height)\b")


def constant(name, path):
    """The number the constant NAME has in the file at PATH."""
    return int(re.search(rf"static let {name}: CGFloat = (\d+)", path.read_text("utf-8")).group(1))


def frames(text):
    """What each .frame(...) of TEXT is given."""
    for found in re.finditer(r"\.frame\(", text):
        depth, end = 1, found.end()
        while depth:
            depth += {"(": 1, ")": -1}.get(text[end], 0)
            end += 1
        yield text[found.end():end - 1]


class MacHeights(unittest.TestCase):

    def test_a_tall_page_asks_the_screen_for_its_height(self):
        room = constant("lowest", HEIGHTS) - constant("overForm", SCREEN)
        # The launcher's own files are links in the console's folder.
        files = [path for folder in ("CartoucheBuilder", "CartoucheConsole/Mac", "CartoucheConsole/Shared")
                 for path in sorted((SOURCES / folder).glob("*.swift")) if path.name not in OWN_SIZES]
        self.assertGreater(len(files), 100)
        tall = [path.name for path in files for frame in frames(path.read_text("utf-8"))
                if any(not height.isdigit() or int(height) > room for height in HEIGHT.findall(frame))]
        self.assertEqual(tall, WAITING, "a height that does not go through CartoucheMacScreen.height")


if __name__ == "__main__":
    unittest.main()
