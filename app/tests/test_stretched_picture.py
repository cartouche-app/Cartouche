"""Checks that Stretch the picture, among a game's settings, reaches the
game's process, and only there (docs/decisions/229.md):

- Cartouche's code in the game's process (launcher/Guest), which
  app/scripts/prepare.sh copies into LiveContainerShared, reads the file
  Play writes in the game's data folder (launcher/Sources/
  CartoucheStretchedPicture.swift), under the same name and key, from the
  player's choice in the game's preferences;
- it acts in nxnative's games only, never in Cartouche's own screens or the
  built-in SideStore, and only as the game has finished launching, before
  the scene where nxnative lays out its views;
- it takes nxnative's layout as nxnative's gamepad declares it, the one
  with Custom viewport and the one before, by the type of its arrange:,
  and leaves any other alone; and links neither UIKit nor QuartzCore nor
  CoreGraphics, which LiveContainerShared would load in every process of
  Cartouche's;
- the part that stretches needs no LiveContainer, so that the launcher's
  harness runs it on views of its own, and the harness runs as it changes;
- off until the player turns it on, so that nothing changes from before,
  and Reset turns it off; the measurements say each session's;
- the page shows it on the iPhone and the iPad only: the Mac, whose game is
  nxnative's own app, says why it has none of it.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUEST = ROOT / "launcher" / "Guest"
START = GUEST / "CartoucheStretchedPicture.m"
VIEW = GUEST / "CartoucheStretchedPictureView.m"
HEADER = GUEST / "CartoucheStretchedPictureView.h"
SOURCES = ROOT / "launcher" / "Sources"
LAUNCHER = SOURCES / "CartoucheStretchedPicture.swift"
SETTINGS = SOURCES / "CartoucheGameSettings.swift"
# What Play puts in the game's data folder before it starts (CartoucheGameActions.prepareStart).
ACTIONS = SOURCES / "CartoucheGameStart.swift"
TELEMETRY = SOURCES / "CartoucheTelemetry.swift"
HARNESS = ROOT / "launcher" / "Harness"
GALLERY = ROOT / "launcher" / "Gallery"
WORKFLOW = ROOT / ".github" / "workflows" / "harness.yml"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def c_function(source: str, name: str) -> str:
    """The body of the C function NAME in SOURCE, up to its closing brace at
    the start of a line."""
    match = re.search(rf"\n(?:static )?[\w *]+\b{name}\([^)]*\) \{{\n(.*?)\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no function {name}")
    return match.group(1)


class StretchedPictureTest(unittest.TestCase):
    def test_the_game_reads_the_file_play_writes(self):
        view, launcher = read(VIEW), read(LAUNCHER)
        written = re.search(r'static let file = "([^"]+)"', launcher).group(1)
        self.assertEqual(re.search(r'CartoucheStretchedPictureFile = @"([^"]+)"', view).group(1), written)
        self.assertEqual(written, "Library/Cartouche/StretchedPicture.plist")
        self.assertEqual(re.search(r'CartoucheStretchedPictureKey = @"([^"]+)"', view).group(1),
                         re.search(r'static let key = "([^"]+)"', launcher).group(1))
        # Play writes it for nxnative's games, behind the console and in
        # Cartouche's place alike, from the choice in the game's preferences.
        actions = read(ACTIONS)
        prepare = re.search(r"static func prepareStart\(.*?\n    \}\n", actions, re.S).group(0)
        self.assertIn("stretchPicture(of: app, container: container)", prepare)
        stretch = re.search(r"private static func stretchPicture\(of app: LCAppModel, container: LCContainer\) \{\n(.*?)\n    \}\n",
                            actions, re.S).group(1)
        self.assertIn("CartoucheGamePreferences(domain: $0, home: guestHome(of: container))", stretch)
        self.assertIn("CartoucheStretchedPicture.isChosen(in: $0)", stretch)
        self.assertIn("CartoucheStretchedPicture.write(stretching: stretching, home: container.containerURL)", stretch)

    def test_it_acts_in_nxnatives_games_alone_once_they_have_launched(self):
        start = read(START)
        is_game = c_function(start, "CartoucheStretchedPictureIsGame")
        self.assertIn("if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore) return NO;", is_game)
        self.assertIn('stringByAppendingPathComponent:@"dm"]', is_game)
        self.assertIn('infoDictionary[@"DMLanguage"]', is_game)
        begins = c_function(start, "CartoucheStretchedPictureStart")
        self.assertIn('getenv("HOME")', begins)
        self.assertIn("!CartoucheStretchedPictureIsGame() || !CartoucheStretchedPictureIsOn(@(home))) return;", begins)
        self.assertIn('CartoucheStretchedPictureStretch(NSClassFromString(@"DmGamepad"))', begins)
        # As UIKit says the game has finished launching, on its own thread,
        # before the game's first scene, where nxnative lays out its views.
        self.assertIn('addObserverForName:@"UIApplicationDidFinishLaunchingNotification"', start)
        self.assertRegex(start, r"queue:nil\n")

    def test_it_takes_nxnatives_layouts_by_their_type(self):
        view = read(VIEW)
        # nxnative's DmLayout since its 6e416dc7, and before it: two
        # rectangles and three flags, or two.
        self.assertRegex(view, r"typedef struct \{\n    CartoucheStretchRect game, controls;\n"
                               r"    BOOL separated, topSafeOnly, customPicture;\n\} CartoucheStretchLayout;")
        self.assertRegex(view, r"typedef struct \{\n    CartoucheStretchRect game, controls;\n"
                               r"    BOOL separated, topSafeOnly;\n\} CartoucheStretchOlderLayout;")
        flags = c_function(view, "CartoucheStretchedPictureFlags")
        self.assertIn("method_copyArgumentType(method, 2)", flags)
        self.assertIn('@"{CGRect={CGPoint=%1$@%1$@}{CGSize=%1$@%1$@}}"', flags)
        self.assertIn("for (int flags = 2; flags <= 3; flags++)", flags)
        stretch = c_function(view, "CartoucheStretchedPictureStretch")
        self.assertIn('NSSelectorFromString(@"arrange:")', stretch)
        self.assertEqual(stretch.count("method_setImplementation("), 2, "one for each layout")
        self.assertIn("default:\n            return NO;", stretch, "any other layout left alone")
        # Landscape only, over the controls, not placed by the player, with
        # bands on two sides.
        fits = c_function(view, "CartoucheStretchedPictureFits")
        self.assertIn("if (separated || placed || !(screen.width > screen.height) || !(screen.height > 0)) return NO;", fits)
        self.assertIn("return wide != tall;", fits)
        # A finger on the game follows the picture: the gamepad is given the
        # whole screen as the picture's, once stretched.
        self.assertIn("layout.game = CartoucheStretchedPictureLayOut(pad, layout.game, layout.separated, layout.customPicture);",
                      view)
        self.assertIn("layout.game = CartoucheStretchedPictureLayOut(pad, layout.game, layout.separated, NO);", view)

    def test_it_links_neither_uikit_nor_quartzcore_nor_livecontainer(self):
        for path in (START, VIEW, HEADER):
            with self.subTest(file=path.name):
                source = read(path)
                self.assertIsNone(re.search(r"@import (?:UIKit|QuartzCore|CoreGraphics|Metal)|"
                                            r"#(?:import|include) <(?:UIKit|QuartzCore|CoreGraphics|Metal)/", source))
                # Found at run time, never referenced at link time.
                code = re.sub(r"//.*", "", source)
                self.assertIsNone(re.search(r"\[(?:UIView|UIScreen|UIApplication|CAMetalLayer|CALayer) ", code))
                self.assertIsNone(re.search(r"\bCG(?:Rect|Point|Size|AffineTransform)\w*\(", code))
        self.assertIn('NSClassFromString(@"CAMetalLayer")', read(VIEW))
        # The harness builds the part that stretches without LiveContainer.
        self.assertNotIn("utils.h", read(VIEW) + read(HEADER))
        self.assertNotIn("NSUserDefaults", read(VIEW))

    def test_the_harness_runs_the_part_that_stretches(self):
        project = read(HARNESS / "project.yml")
        self.assertIn("- path: ../Guest/CartoucheStretchedPictureView.m", project)
        self.assertNotIn("../Guest/CartoucheStretchedPicture.m", project)
        bridging = read(HARNESS / "Sources" / "Harness-Bridging-Header.h")
        self.assertIn('#import "../../Guest/CartoucheStretchedPictureView.h"', bridging)
        self.assertIn('#import "HarnessGameViews.h"', bridging)
        self.assertTrue((HARNESS / "Tests" / "StretchedPictureTests.swift").exists())
        self.assertIn("func testPlayTellsTheGameWhetherItsPictureIsStretched()", read(HARNESS / "Tests" / "PlayTests.swift"))
        workflow = read(WORKFLOW)
        self.assertEqual(workflow.count('"launcher/Guest/CartoucheStretchedPictureView.*"'), 1, "on main")
        # On every pull request, the first job says whether it changes it,
        # and remembers a run by it.
        self.assertIn("'launcher/Guest/CartoucheStretchedPictureView.*'", workflow,
                      "on pull requests, and in what a run is remembered by")
        # The harness's layouts are nxnative's: the same fields as the guest
        # code's, in the same order.
        views = read(HARNESS / "Sources" / "HarnessGameViews.h")
        self.assertIn("typedef struct {\n    CGRect game, controls;\n    BOOL separated, topSafeOnly, customPicture;\n} HarnessPadLayout;",
                      views)
        self.assertIn("typedef struct {\n    CGRect game, controls;\n    BOOL separated, topSafeOnly;\n} HarnessOlderPadLayout;",
                      views)

    def test_off_until_the_player_turns_it_on(self):
        launcher = read(LAUNCHER)
        self.assertIn('static let choiceKey = "cartouche.stretchPicture"', launcher)
        self.assertNotIn('"launcher.', re.sub(r"//.*", "", launcher), "never a key nxnative reads as one of its own")
        self.assertIn('choices.string(forKey: choiceKey) == "1"', launcher)
        # Off, the key goes, and Play leaves no file.
        self.assertIn('choices.set(stretching ? "1" : nil, forKey: choiceKey)', launcher)
        write = re.search(r"static func write\(stretching: Bool, home: URL\) throws \{(.*?)\n    \}\n", launcher, re.S).group(1)
        self.assertIn("guard stretching else {", write)
        self.assertIn("removeItem(at: url)", write)
        settings = read(SETTINGS)
        self.assertIn("@Published private(set) var stretchesPicture = false", settings)
        # Reset to tested defaults turns it off with nxnative's settings.
        reset = re.search(r"    func reset\(\) \{\n(.*?)\n    \}\n", settings, re.S).group(1)
        self.assertTrue(reset.rstrip().endswith("stretchPicture(false)"))
        changed = re.search(r"    var changed: Bool \{\n(.*?)\n    \}\n", settings, re.S).group(1)
        self.assertIn("if stretchesPicture { return true }", changed)

    def test_the_page_shows_it_in_game_before_custom_viewport(self):
        launcher = read(LAUNCHER)
        self.assertIn('static let section = "Game"', launcher)
        self.assertIn('static let before = "DM_VIEWPORT_CUSTOM"', launcher)
        # nxnative's own row of the picture's place (the gallery's list
        # holds it as nxnative's settings.tsv does).
        gallery = read(GALLERY / "Sources" / "GalleryStubs.swift")
        self.assertIn('{"env": "DM_VIEWPORT_CUSTOM", "kind": "toggle", "section": "Game", "label": "Custom viewport",', gallery)
        scenarios = json.loads(read(GALLERY / "scenarios.json"))["scenarios"]
        shown = [s for s in scenarios if s.get("work") == "stretch"]
        self.assertEqual([s["name"] for s in shown], ["iphone-game-settings-stretch"])
        self.assertEqual(shown[0]["screen"], "settings")
        self.assertTrue((GALLERY / "UITests" / "StretchedPictureUITests.swift").exists())

    def test_each_session_says_whether_the_picture_was_stretched(self):
        self.assertIn("stretched: CartoucheStretchedPicture.isStretched(home: container.containerURL)", read(TELEMETRY))
        self.assertIn("stretched: flag,", read(ROOT / "telemetry" / "worker.js"))
        self.assertIn('"stretched",', read(ROOT / "telemetry" / "dashboard" / "worker.js"))
        self.assertIn("| `stretched` |", read(ROOT / "telemetry" / "README.md"))

    def test_the_mac_says_why_it_has_none_of_it(self):
        unshared = json.loads(read(ROOT / "builder" / "mac" / "console" / "unshared.json"))["files"]
        entry = unshared["CartoucheStretchedPicture.swift"]
        self.assertEqual(entry["kind"], "iphone")
        self.assertIn("decision 229", entry["why"])
        # The settings page is the Mac's too: there, the row never shows.
        settings = read(SETTINGS)
        section = re.search(r"    var stretchSection: String\? \{\n(.*?)\n    \}\n", settings, re.S).group(1)
        self.assertEqual([line.strip() for line in section.strip().splitlines()],
                         ["#if os(iOS)", "return CartoucheStretchedPicture.section(among: sections)", "#else", "return nil",
                          "#endif"])
        code = re.sub(r"//.*", "", settings)
        outside = re.sub(r"#if os\(iOS\)\n.*?#(?:else|endif)\n", "", code, flags=re.S)
        self.assertIn("CartoucheStretchedPicture.", code)
        self.assertNotIn("CartoucheStretchedPicture.", outside, "the Mac builds no CartoucheStretchedPicture.swift")


if __name__ == "__main__":
    unittest.main()
