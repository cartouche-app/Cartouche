"""The UI tests (launcher/Gallery/UITests) wait for what they wait for, an
element, a notification of the gallery's, a frame that stays put, not for
a time: a time long enough on one Mac is too short on a slower one, and
too long on every other. A pause is left only where a test asks again
until something comes, or where it watches for something that must not
come, which no event can tell.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'
"""

import re
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
UITESTS = HERE / "UITests"

SLEEP = re.compile(r"\b(?:Thread\.sleep|usleep|sleep)\s*\(")
FUNC = re.compile(r"\bfunc\s+(\w+)")

# The functions that may pause, and why.
PAUSES = {
    # Asks CONDITION again twice a second, until it holds or time is up.
    "waitUntil": "asks again",
    # No second install, no second start: something that must not come.
    "expectInstall": "watches",
    "expectPlay": "watches",
    # An install under way, watched as a player would, the main thread's
    # watch running.
    "testAnInstallUnderWayShowsOverTheConsole": "watches",
}


def pauses(text: str) -> list[tuple[str, int]]:
    """Each pause of TEXT, with the function it is in and its line."""
    found = []
    for match in SLEEP.finditer(text):
        line = text.count("\n", 0, match.start()) + 1
        if text[text.rfind("\n", 0, match.start()) + 1:match.start()].lstrip().startswith("//"):
            continue
        functions = FUNC.findall(text, 0, match.start())
        found.append((functions[-1] if functions else "", line))
    return found


class Waits(unittest.TestCase):
    def test_finds_each_pause_with_its_function(self):
        text = ("func waitUntil() {\n    Thread.sleep(forTimeInterval: 0.5)\n}\n"
                "func testSomething() {\n    // Thread.sleep(forTimeInterval: 1)\n    usleep(1000)\n}\n")
        self.assertEqual(pauses(text), [("waitUntil", 2), ("testSomething", 6)])

    def test_the_ui_tests_wait_for_events_not_for_time(self):
        files = sorted(UITESTS.glob("*.swift"))
        self.assertTrue(files)
        seen = set()
        for path in files:
            for function, line in pauses(path.read_text()):
                seen.add(function)
                self.assertIn(function, PAUSES, f"{path.name}:{line} waits for a time in {function}: "
                              "wait for what it waits for (waitUntil, waitForExistence, staysPut, "
                              "XCTDarwinNotificationExpectation)")
        # A pause gone from the tests goes from the list too.
        self.assertEqual(seen, set(PAUSES))


if __name__ == "__main__":
    unittest.main()
