"""Checks that a game started in Cartouche's place pauses as its last
controller disconnects, with Cartouche's screen over it, and only there
(docs/decisions/207.md):

- Cartouche's code in the game's process (launcher/Guest), which
  app/scripts/prepare.sh copies into LiveContainerShared, reads the file
  Play writes in the game's data folder, and writes the record Cartouche
  reads as it opens again (launcher/Sources/
  CartoucheControllerPauseInPlace.swift), under the same names, after the
  same 3 seconds as behind the console (CartoucheControllerLoss);
- it acts in nxnative's games in Cartouche's place only: never behind the
  console, where the console pauses the game (decision 166), nor in
  Cartouche's own screens or the built-in SideStore; and only once the game
  has finished launching, before its first scene;
- the game pauses as nxnative pauses it, through its scene delegate's four
  calls, and links neither UIKit nor GameController, which LiveContainerShared
  would load in every process of Cartouche's;
- the part that pauses and shows the screen, shared with the game's Home
  button there (docs/decisions/247.md, test_home_in_place.py), needs no
  LiveContainer, so that the launcher's harness runs it in a scene of its
  own and the gallery shows its screen, and both run as it changes;
- the player's switch, System › While a game runs, shows whatever runs
  behind the console, and the pauses reach the journal and the
  measurements as game.controllerPause; the Mac, which has no such place,
  says why it has none of it.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUEST = ROOT / "launcher" / "Guest"
# What follows the game and starts the pause, the part that pauses it for
# its controller, and the one that pauses it whatever for and shows
# Cartouche's screen over it.
START = GUEST / "CartoucheGameInPlace.m"
RULE = GUEST / "CartoucheControllerPauseScreen.m"
HEADER = GUEST / "CartoucheControllerPauseScreen.h"
SCREEN = GUEST / "CartoucheInPlaceScreen.m"
SCREEN_HEADER = GUEST / "CartoucheInPlaceScreen.h"
UIKIT = GUEST / "CartoucheInPlaceUIKit.h"
SOURCES = ROOT / "launcher" / "Sources"
LAUNCHER = SOURCES / "CartoucheControllerPauseInPlace.swift"
LOSS = SOURCES / "CartoucheControllerLoss.swift"
# What Play puts in the game's data folder before it starts (CartoucheGameActions.prepareStart).
ACTIONS = SOURCES / "CartoucheGameStart.swift"
SYSTEM = SOURCES / "CartoucheSystemView.swift"
TELEMETRY = SOURCES / "CartoucheTelemetry.swift"
HARNESS = ROOT / "launcher" / "Harness"
GALLERY = ROOT / "launcher" / "Gallery"
WORKFLOWS = ROOT / ".github" / "workflows"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def c_function(source: str, name: str) -> str:
    """The body of the C function NAME in SOURCE, up to its closing brace at
    the start of a line."""
    match = re.search(rf"\n(?:static )?[\w *]+\b{name}\([^)]*\) \{{\n(.*?)\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no function {name}")
    return match.group(1)


class ControllerPauseInPlaceTest(unittest.TestCase):
    def test_the_game_reads_the_file_play_writes_and_writes_the_record_cartouche_reads(self):
        rule, screen, launcher = read(RULE), read(SCREEN), read(LAUNCHER)
        written = re.search(r'static let file = "([^"]+)"', launcher).group(1)
        self.assertEqual(written, "Library/Cartouche/ControllerPause.plist")
        self.assertEqual(re.search(r'CartoucheControllerPauseFile = @"([^"]+)"', rule).group(1), written)
        record = re.search(r'static let recordFile = "([^"]+)"', launcher).group(1)
        self.assertEqual(record, "Library/Cartouche/ControllerPauses.plist")
        self.assertEqual(re.search(r'CartoucheControllerPauseRecordFile = @"([^"]+)"', rule).group(1), record)
        # The keys of each.
        for key in ("pauses", "game", "message", "resume"):
            self.assertIn(f'"{key}": {key}', launcher)
        for key in ("pauses", "game", "message", "resume"):
            self.assertIn(f'@"{key}"', rule)
        for key in ("paused", "seconds", "ending"):
            self.assertIn(f'entry["{key}"]', launcher)
            self.assertIn(f'@"{key}"', screen)
        for ending in ("controller", "resume"):
            self.assertIn(f'case "{ending}"', launcher)
            self.assertIn(f'@"{ending}"', rule)
        # The same 3 seconds as behind the console.
        self.assertIn("const NSTimeInterval CartoucheControllerPauseDelay = 3;", rule)
        self.assertIn("static let delay: TimeInterval = 3", read(LOSS))
        # Play writes it for nxnative's games, behind the console and in
        # Cartouche's place alike, from the player's switch.
        prepare = re.search(r"static func prepareStart\(.*?\n    \}\n", read(ACTIONS), re.S).group(0)
        self.assertIn("pauseForController(of: app, container: container)", prepare)
        self.assertIn("CartoucheControllerPauseInPlace.write(pauses: CartoucheControllerLoss.isOn(), game: app.displayName,",
                      read(ACTIONS))

    def test_it_acts_in_nxnatives_games_in_cartouches_place_alone_once_they_have_launched(self):
        start = read(START)
        begins = c_function(start, "CartoucheGameInPlaceStart")
        self.assertIn("if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isLiveProcess || NSUserDefaults.isSideStore) return;",
                      begins)
        self.assertIn('getenv("HOME")', begins)
        is_game = c_function(start, "CartoucheGameInPlaceIsGame")
        self.assertIn('stringByAppendingPathComponent:@"dm"]', is_game)
        self.assertIn('infoDictionary[@"DMLanguage"]', is_game)
        # As UIKit says the game has finished launching, before the game's
        # first scene.
        self.assertIn('addObserverForName:@"UIApplicationDidFinishLaunchingNotification"', start)
        self.assertRegex(start, r"queue:nil\n")
        # The game's own scene, the first of the application's role.
        self.assertIn('CartoucheUIKitName("UIWindowSceneSessionRoleApplication")', begins)
        # Its controllers, as GameController says they connect and go, the
        # one that goes left out.
        for name in ("GCControllerDidConnectNotification", "GCControllerDidDisconnectNotification",
                     "UISceneDidActivateNotification", "UISceneWillDeactivateNotification",
                     "UISceneWillConnectNotification"):
            self.assertIn(f'CartoucheUIKitName("{name}")', begins)
        self.assertIn("CartoucheControllerPauseControllersChanged(CartoucheGameInPlaceControllers(note.object).count)", begins)
        follows = c_function(start, "CartoucheGameInPlaceFollow")
        self.assertIn("CartoucheControllerPauseFollow(scene, delegate, dataFolder, controllers.count)", follows)

    def test_the_game_pauses_as_nxnative_pauses_it_through_its_scene_delegate(self):
        rule, screen = read(RULE), read(SCREEN)
        hook = c_function(screen, "CartoucheInPlaceHook")
        for selector in ("sceneWillResignActive:", "sceneDidEnterBackground:", "sceneWillEnterForeground:",
                         "sceneDidBecomeActive:"):
            self.assertIn(f"@selector({selector})", hook)
        self.assertEqual(len(re.findall(r"method_setImplementation\(", rule + screen)), 1)
        # Paused, the game's scene goes to the background, and what iOS says
        # of it waits until the game comes back.
        self.assertIn("CartoucheInPlaceTell(1);", c_function(screen, "CartoucheInPlacePause"))
        self.assertIn("held = YES;", c_function(screen, "CartoucheInPlacePause"))
        for name in ("CartoucheInPlaceResignActive", "CartoucheInPlaceEnterBackground", "CartoucheInPlaceEnterForeground",
                     "CartoucheInPlaceBecomeActive"):
            self.assertIn("if (held) return;", c_function(screen, name))
        self.assertIn("CartoucheInPlaceTell(CartoucheInPlaceSceneLevel());", c_function(screen, "CartoucheInPlaceComeBack"))
        self.assertIn("CartoucheInPlacePause(view, recordPath, nil)", c_function(rule, "CartouchePausePause"))
        self.assertIn("CartoucheInPlaceComeBack(ending)", c_function(rule, "CartouchePauseEndPause"))
        # Off, nothing is followed; on unless the player turned it off.
        follow = c_function(rule, "CartoucheControllerPauseFollow")
        self.assertIn("if ([pauses isKindOfClass:NSNumber.class] && ![pauses boolValue]) return NO;", follow)

    def test_it_links_neither_uikit_nor_gamecontroller(self):
        for path in (START, RULE, HEADER, SCREEN, SCREEN_HEADER, UIKIT):
            with self.subTest(file=path.name):
                source = read(path)
                self.assertIsNone(re.search(r"@import (?:UIKit|GameController)|#(?:import|include) <(?:UIKit|GameController)",
                                            source))
                # Found at run time, never referenced at link time.
                code = re.sub(r"//.*", "", source)
                self.assertIsNone(re.search(r"\[(?:UIApplication|UIWindow|UIView|UIColor|UILabel|UIButton|GCController) ",
                                            code))
                self.assertIsNone(re.search(r"\b(?:UIWindowLevelAlert|UIAccessibilityPostNotification)\b(?!\")", code))
        # The part that pauses and shows the screen needs no LiveContainer.
        shared = "".join(map(read, (RULE, HEADER, SCREEN, SCREEN_HEADER, UIKIT)))
        self.assertNotIn("utils.h", shared)
        self.assertNotIn("NSUserDefaults", shared)

    def test_the_harness_runs_the_part_that_pauses(self):
        project = read(HARNESS / "project.yml")
        for path in (RULE, SCREEN):
            self.assertIn(f"- path: ../Guest/{path.name}", project)
        self.assertNotIn(START.name, project, "what starts it needs LiveContainer")
        self.assertIn('#import "../../Guest/CartoucheControllerPauseScreen.h"',
                      read(HARNESS / "Sources" / "Harness-Bridging-Header.h"))
        self.assertTrue((HARNESS / "Tests" / "InPlacePauseTests.swift").exists())
        workflow = read(WORKFLOWS / "harness.yml")
        for files in ("CartoucheControllerPauseScreen.*", "CartoucheInPlace*"):
            self.assertEqual(workflow.count(f'"launcher/Guest/{files}"'), 1, "on main")
            self.assertIn(f"'launcher/Guest/{files}'", workflow, "on pull requests, and in what a run is remembered by")

    def test_the_gallery_shows_the_screen(self):
        project = read(GALLERY / "project.yml")
        for path in (RULE, SCREEN):
            self.assertIn(f"- path: ../Guest/{path.name}", project)
        self.assertIn('#import "../../Guest/CartoucheControllerPauseScreen.h"',
                      read(GALLERY / "Sources" / "Gallery-Bridging-Header.h"))
        scenarios = json.loads(read(GALLERY / "scenarios.json"))["scenarios"]
        shown = [s["name"] for s in scenarios if s.get("screen") == "controller-pause"]
        self.assertTrue([name for name in shown if name.startswith("iphone-")], "on an iPhone")
        self.assertTrue([name for name in shown if name.startswith("ipad-")], "on an iPad")
        self.assertIn('case "controller-pause":', read(GALLERY / "Sources" / "GalleryApp.swift"))
        for files in ("CartoucheControllerPauseScreen.*", "CartoucheInPlace*"):
            self.assertIn(f"'launcher/Guest/{files}'", read(WORKFLOWS / "screens.yml"))

    def test_the_switch_shows_whatever_runs_behind_the_console(self):
        system = read(SYSTEM)
        playing = re.search(r"    private var playingSection: some View \{\n(.*?)\n    \}\n", system, re.S).group(1)
        self.assertRegex(playing, r"\n            \}\n            Toggle\(CartoucheText.keepOtherAudio, isOn: \$otherAudio.keeps\)\n"
                                  r"(?:            //.*\n)*            controllerPauseToggle\n",
                         "the switch is outside the part that needs games behind the console")
        self.assertEqual(playing.count("controllerPauseToggle"), 1)

    def test_the_pauses_reach_the_journal_and_the_measurements(self):
        telemetry = read(TELEMETRY)
        collect = re.search(r"    func collect\(reporting: Bool = true\) \{\n(.*?)\n    \}\n", telemetry, re.S).group(1)
        self.assertTrue(collect.lstrip().startswith("notePausesInPlace()"),
                        "whether the measurements are on or not, each pause leaves the data folder, told once")
        notes = re.search(r"    private func notePausesInPlace\(\) \{\n(.*?)\n    \}\n", telemetry, re.S).group(1)
        self.assertIn("CartoucheControllerPauseInPlace.take(home: container.containerURL)", notes)
        self.assertIn("CartoucheReports.note(CartoucheControllerPauseInPlace.note(pause, game: name))", notes)
        self.assertIn('event("game.controllerPause", game: title, fields: CartoucheControllerLoss.fields(of: pause.pause))',
                      notes)

    def test_the_mac_says_why_it_has_none_of_it(self):
        unshared = json.loads(read(ROOT / "builder" / "mac" / "console" / "unshared.json"))["files"]
        entry = unshared["CartoucheControllerPauseInPlace.swift"]
        self.assertEqual(entry["kind"], "iphone")
        self.assertIn("decision 207", entry["why"])
        # The rule, the texts and the switch are the Mac's too.
        for shared in ("CartoucheControllerLoss.swift", "CartoucheText.swift", "CartoucheSystemView.swift"):
            self.assertNotIn(shared, unshared)


if __name__ == "__main__":
    unittest.main()
