"""The pages Cartouche opens from a state, by a button that does more than
open them or by a link, are opened by an item
(navigationDestination(item:)), never by a flag
(navigationDestination(isPresented:)).

With a flag, iOS 27.2 could loop as the page opened: SwiftUI wrote the
stack's pages again each time the stack changed, which changed it again, and
evaluated the page's body hundreds of times while the main thread answered
nothing. In the UI tests of 10 to 22 December 2026, the guide's four pages,
a flag each, held it for 3 seconds to 5 minutes in 39 openings of 239, and
the setup's one in 2 of 42; the home's two, opened by an item, in none of
256. Apple knows of the same on watchOS 26:
https://developer.apple.com/forums/thread/816059

The loop comes one time in five at most, so these read the sources; the UI
tests open the pages (GuideUITests, OwnCertificateUITests, CloudUITests),
and fail when the main thread is held (expectMainThreadAnswered).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"


def openings(path: Path, by: str) -> list[str]:
    """Where PATH opens a page BY a flag (isPresented) or an item, as
    file:line, its comments left out."""
    code = re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))
    return [f"{path.name}:{code.count(chr(10), 0, found.start()) + 1}"
            for found in re.finditer(rf"\.navigationDestination\(\s*{by}\s*:", code)]


class PagesOpenedTest(unittest.TestCase):
    def test_no_page_is_opened_by_a_flag(self):
        flags = [where for path in sorted(SOURCES.glob("*.swift")) for where in openings(path, "isPresented")]
        self.assertEqual(flags, [], "Pages opened by a flag, with which iOS can loop: "
                                    "give navigationDestination(item:) the page to open instead")

    def test_the_guide_opens_its_pages_by_one_item(self):
        self.assertEqual(len(openings(SOURCES / "CartoucheGuideView.swift", "item")), 1)


if __name__ == "__main__":
    unittest.main()
