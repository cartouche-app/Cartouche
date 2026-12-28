"""Checks that a game the player quits from Cartouche on the iPhone or the
iPad has the time to save what it keeps in memory (docs/decisions/262.md):

- the console and Cartouche's code in the game's process (launcher/Guest),
  which app/scripts/prepare.sh copies into LiveContainerShared, speak by
  the same names; that code listens in the games behind the console alone,
  and never in the built-in SideStore;
- the Home button of a game in Cartouche's place asks the same;
- it finds nxnative's function in the game's program itself, which
  LiveContainer gives, by the name that nxnative gives it, never by dlsym,
  which does not find the functions of a game's program;
- a game has as long to save behind the console, in Cartouche's place and
  on the Mac;
- the part that asks needs neither LiveContainer nor a game, so that the
  launcher's harness runs it, and the harness runs as it changes;
- the gallery shows the card over a game that saves, and a UI test quits
  one.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUEST = ROOT / "launcher" / "Guest"
# What starts it behind the console, what asks the game, and the Home button
# of a game in Cartouche's place with what starts it.
START = GUEST / "CartoucheGameQuit.m"
REQUEST = GUEST / "CartoucheGameQuitRequest.m"
REQUEST_HEADER = GUEST / "CartoucheGameQuitRequest.h"
IN_PLACE = GUEST / "CartoucheGameInPlace.m"
IN_PLACE_HOME = GUEST / "CartoucheInPlaceHome.m"
SOURCES = ROOT / "launcher" / "Sources"
HOST = SOURCES / "CartoucheGameHost.swift"
SAVING = SOURCES / "CartoucheGameSaving.swift"
MAC_GAMES = ROOT / "builder" / "mac" / "Sources" / "BuilderKit" / "MacGames.swift"
HARNESS = ROOT / "launcher" / "Harness"
GALLERY = ROOT / "launcher" / "Gallery"
WORKFLOW = ROOT / ".github" / "workflows" / "harness.yml"
LIVECONTAINER = ROOT / "app" / "LiveContainer" / "LiveContainer" / "Tweaks" / "Tweaks.h"

FUNCTION = "dm_oe_request_exit"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def code(source: str) -> str:
    """SOURCE without its comments."""
    return re.sub(r"//.*", "", source)


class GameQuitTest(unittest.TestCase):
    def test_the_console_and_the_games_process_speak_by_the_same_names(self):
        host, request = read(HOST), read(REQUEST)
        names = {name: re.search(rf'static let {name}Notification = "([^"]+)"', host).group(1)
                 for name in ("quit", "saves", "ends")}
        self.assertEqual(names, {"quit": "CartoucheGameQuit.", "saves": "CartoucheGameSaves.", "ends": "CartoucheGameEnds."})
        for variable, name in (("asks", "quit"), ("saves", "saves"), ("ends", "ends")):
            self.assertIn(f'asprintf(&{variable}, "{names[name]}%s", dataFolder)', request)
        # The console asks, and hears the two answers, for the game it runs.
        self.assertIn("CFNotificationName((Self.quitNotification + dataFolder) as CFString)", host)
        for answer, heard in (("saves", "gameSaves"), ("ends", "gameMayEnd")):
            self.assertRegex(host, rf"CartoucheGameHost\.shared\.{heard}\(\) \}}\n +\}},\n"
                                   rf" +\(Self\.{answer}Notification \+ dataFolder\) as CFString,")

    def test_it_listens_in_the_games_behind_the_console_alone(self):
        start = code(read(START))
        self.assertIn('addObserverForName:@"UIApplicationDidFinishLaunchingNotification"', start)
        guard = "if (!NSUserDefaults.isLiveProcess || !NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore || !home) return;"
        self.assertIn(guard, start)
        self.assertLess(start.index(guard), start.index("CartoucheGameQuitListen("))
        # By the data folder's name, as the console knows it.
        self.assertIn("CartoucheGameQuitListen(@(home).lastPathComponent.UTF8String, ^{", start)
        # Never on the main thread, which the game may keep busy.
        self.assertIn("notify_register_dispatch(asks, &token, CartoucheGameQuitQueue(),", read(REQUEST))

    def test_the_home_button_of_a_game_in_cartouches_place_asks_the_same(self):
        self.assertIn("CartoucheGameQuitAsk(getGuestAppHeader(), saves, ends);", read(IN_PLACE))
        self.assertRegex(read(IN_PLACE_HOME), r"\n    askGame\(\^\{")

    def test_the_function_is_nxnatives_found_in_the_games_program(self):
        request = code(read(REQUEST))
        self.assertIn(f'CartoucheGameQuitFunction(image, "{FUNCTION}")', request)
        self.assertNotIn("dlsym", request)
        for start in (START, IN_PLACE):
            self.assertIn("getGuestAppHeader()", read(start))
            # Its header needs the other before it.
            source = read(start)
            self.assertLess(source.index('#include "../../utils.h"'), source.index('#include "../Tweaks.h"'))
        # The harness's stand-in has the same name, and is called as a
        # game's is.
        self.assertIn(f"int {FUNCTION}(void (*done)(void)) {{", read(HARNESS / "Sources" / "HarnessGameExit.m"))
        self.assertIn("typedef int (*CartoucheGameQuitRequest)(void (*done)(void));", request)
        if not LIVECONTAINER.exists():
            self.skipTest("without the LiveContainer submodule")
        self.assertRegex(read(LIVECONTAINER), r"void ?\* ?getGuestAppHeader\(void\);")

    def test_a_game_has_as_long_to_save_everywhere(self):
        saving, home, mac = read(SAVING), read(IN_PLACE_HOME), read(MAC_GAMES)
        patience = re.search(r"\n    static let patience = (\d+)\n", saving).group(1)
        self.assertEqual(patience, "16", "Horizon's 15 seconds, and one more")
        self.assertEqual(re.search(r"\nint CartoucheInPlaceHomePatience = (\d+);", home).group(1), patience)
        self.assertEqual(re.search(r"static let quitPatience: TimeInterval = (\d+)\n", mac).group(1), patience)
        offers = re.search(r"static let offersToQuit: TimeInterval = (\d+)\n", saving).group(1)
        self.assertEqual(re.search(r"\nconst int CartoucheInPlaceHomeOffersToLeave = (\d+);", home).group(1), offers)
        self.assertEqual(re.search(r"static let quitAgain: TimeInterval = (\d+)\n", mac).group(1), offers)
        self.assertEqual(re.search(r"static let answer: TimeInterval = (\d+)\n", saving).group(1),
                         re.search(r"\nconst int CartoucheInPlaceHomeAnswer = (\d+);", home).group(1))

    def test_the_harness_runs_the_part_that_asks(self):
        for path in (REQUEST, REQUEST_HEADER):
            source = read(path)
            self.assertNotIn("utils.h", source)
            self.assertNotIn("Tweaks.h", source)
            self.assertNotIn("NSUserDefaults", source)
        project = read(HARNESS / "project.yml")
        self.assertIn(f"- path: ../Guest/{REQUEST.name}", project)
        self.assertNotIn(f"../Guest/{START.name}", project)
        bridging = read(HARNESS / "Sources" / "Harness-Bridging-Header.h")
        self.assertIn(f'#import "../../Guest/{REQUEST_HEADER.name}"', bridging)
        self.assertIn('#import "HarnessGameExit.h"', bridging)
        self.assertIn("CartoucheGameQuitListen(dataUUID", read(HARNESS / "Sources" / "HarnessScenes.swift"))
        self.assertTrue((HARNESS / "Tests" / "GameQuitTests.swift").exists())
        workflow = read(WORKFLOW)
        self.assertEqual(workflow.count('"launcher/Guest/CartoucheGameQuitRequest.*"'), 1, "on main")
        self.assertIn("'launcher/Guest/CartoucheGameQuitRequest.*'", workflow,
                      "on pull requests, and in what a run is remembered by")

    def test_the_gallery_shows_the_card(self):
        # Excluded by name from it: what needs LiveContainer.
        self.assertNotIn(SAVING.name, read(GALLERY / "project.yml"))
        app = read(GALLERY / "Sources" / "GalleryApp.swift")
        self.assertIn('case "game-saving":', app)
        scenarios = [s for s in json.loads(read(GALLERY / "scenarios.json"))["scenarios"] if s.get("screen") == "game-saving"]
        self.assertTrue([s for s in scenarios if s.get("height", 0) > s.get("width", 0)], "on an iPhone held upright")
        self.assertTrue([s for s in scenarios if s.get("orientation") == "landscape"], "and sideways")
        # A UI test quits a game that saves on the whole console.
        self.assertIn('savesAsItEnds = work == "paused-saves"', app)
        self.assertIn('Launch(work: "paused-saves")', read(GALLERY / "UITests" / "GameSavingUITests.swift"))

    def test_the_mac_says_why_it_has_no_such_card(self):
        unshared = json.loads(read(ROOT / "builder" / "mac" / "console" / "unshared.json"))["files"]
        self.assertEqual(unshared[SAVING.name]["kind"], "iphone")
        self.assertIn("decision 262", unshared[SAVING.name]["why"])


if __name__ == "__main__":
    unittest.main()
