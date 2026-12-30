"""Checks that a game started in Cartouche's place has a Home button, which
pauses it, then closes it to go back to Cartouche, and only there
(docs/decisions/247.md):

- Cartouche's code in the game's process (launcher/Guest), which
  app/scripts/prepare.sh copies into LiveContainerShared, reads the words
  Play writes in the game's data folder, and writes the record Cartouche
  reads as it opens again (launcher/Sources/CartoucheHomeInPlace.swift),
  under the same names; without those words, it speaks the launcher's
  English;
- its button is the console's own (CartoucheGameScreen.swift), number for
  number, and both sticks are held in as long as over a game behind the
  console (CartoucheHomeHold.swift);
- it leaves the gamepad's handler to nxnative, and hears the Home button
  and the two sticks' through handlers of their own;
- going back, the game hears that it ends before Cartouche opens, as
  LiveContainer opens itself;
- it needs no LiveContainer, and links neither UIKit nor GameController, so
  that the launcher's harness runs it in a scene of its own and the gallery
  shows it, and both run as it changes;
- its pauses reach the journal and the measurements as game.homeInPlace,
  which the privacy page and the dashboard say; the players' documentation
  names its two buttons as the screen does; the Mac, which has no such
  place, says why it has none of it.

What the two pauses of a game in Cartouche's place share, and where the
code that starts them runs, is in test_controller_pause_in_place.py.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUEST = ROOT / "launcher" / "Guest"
# What follows the game and its controllers, starts the button and ends the
# game for it; the button and its screen; and the pause and the screen it
# shares with the pause for the controller.
START = GUEST / "CartoucheGameInPlace.m"
HOME = GUEST / "CartoucheInPlaceHome.m"
HOME_HEADER = GUEST / "CartoucheInPlaceHome.h"
SCREEN = GUEST / "CartoucheInPlaceScreen.m"
PLAY_TIME = GUEST / "CartouchePlayTimeCounter.m"
SOURCES = ROOT / "launcher" / "Sources"
LAUNCHER = SOURCES / "CartoucheHomeInPlace.swift"
CONSOLE_BUTTON = SOURCES / "CartoucheGameScreen.swift"
HOLD = SOURCES / "CartoucheHomeHold.swift"
ACTIONS = SOURCES / "CartoucheGameActions.swift"
GAME_START = SOURCES / "CartoucheGameStart.swift"
TELEMETRY = SOURCES / "CartoucheTelemetry.swift"
CATALOG = SOURCES / "Cartouche.xcstrings"
HARNESS = ROOT / "launcher" / "Harness"
GALLERY = ROOT / "launcher" / "Gallery"
WORKFLOWS = ROOT / ".github" / "workflows"
DOCS = ROOT / "docs-site" / "src" / "content" / "docs"
LIVECONTAINER = ROOT / "app" / "LiveContainer" / "LiveContainer" / "LCSharedUtils.h"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def c_function(source: str, name: str) -> str:
    """The body of the C function NAME in SOURCE, blocks among its parameters
    or not, up to its closing brace at the start of a line."""
    match = re.search(rf"\n(?:static )?[\w *]+\b{name}\([^{{;]*\) \{{\n(.*?)\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no function {name}")
    return match.group(1)


def text(key: str, language: str = "en") -> str:
    """The launcher's text KEY in LANGUAGE."""
    strings = json.loads(read(CATALOG))["strings"]
    return strings[key]["localizations"][language]["stringUnit"]["value"]


class HomeInPlaceTest(unittest.TestCase):
    def test_the_game_reads_the_words_play_writes_and_writes_the_record_cartouche_reads(self):
        home, screen, launcher = read(HOME), read(SCREEN), read(LAUNCHER)
        written = re.search(r'static let file = "([^"]+)"', launcher).group(1)
        self.assertEqual(written, "Library/Cartouche/HomeInPlace.plist")
        self.assertEqual(re.search(r'CartoucheInPlaceHomeFile = @"([^"]+)"', home).group(1), written)
        record = re.search(r'static let recordFile = "([^"]+)"', launcher).group(1)
        self.assertEqual(record, "Library/Cartouche/HomesInPlace.plist")
        self.assertEqual(re.search(r'CartoucheInPlaceHomeRecordFile = @"([^"]+)"', home).group(1), record)
        # The words, by the same keys.
        writes = re.search(r"    static func write\(.*?\n    \}\n", launcher, re.S).group(0)
        words = set(re.findall(r'"(\w+)": (?:words\.)?\w+', writes)) | set(re.findall(r'plist\["(\w+)"\]', writes))
        self.assertEqual(words - {"version"}, {"game", "back", "message", "resume", "leaving", "saving", "sticks", "fades"})
        self.assertEqual(set(re.findall(r'text\(@"(\w+)"\)', c_function(home, "CartoucheInPlaceHomeFollow"))),
                         words - {"version"})
        # The record, by the same keys and values.
        for key in ("paused", "seconds", "ending"):
            self.assertIn(f'entry["{key}"]', launcher)
            self.assertIn(f'@"{key}"', screen)
        self.assertIn('entry["by"]', launcher)
        asks = c_function(home, "CartoucheInPlaceHomeAsk")
        self.assertIn('@{@"by": by}', asks)
        ways = re.search(r"enum Way: String \{(.*?)\n    \}\n", launcher, re.S).group(1)
        self.assertEqual(set(re.findall(r"\n        case (\w+)", ways)), {"button", "controller", "sticks"})
        for way in ("button", "controller", "sticks"):
            self.assertIn(f'@"{way}"', asks)
        self.assertIn('CartoucheInPlaceComeBack(@"resume")', c_function(home, "CartoucheInPlaceHomeResume"))
        self.assertIn('CartoucheInPlaceEndGame(@"left")', c_function(home, "CartoucheInPlaceHomeEndGame"))
        endings = re.search(r"enum Ending: String \{(.*?)\n    \}\n", launcher, re.S).group(1)
        self.assertEqual(set(re.findall(r"\n        case (\w+)", endings)), {"resume", "left", "ended"})

    def test_without_plays_words_it_speaks_the_launchers_english(self):
        follow = c_function(read(HOME), "CartoucheInPlaceHomeFollow")
        for key, english in (("back", "running.back"), ("message", "running.inPlace.paused"), ("resume", "action.resume"),
                             ("leaving", "running.inPlace.leaving"), ("saving", "running.quit.saving")):
            self.assertIn(f'text(@"{key}") ?: @"{text(english)}"', follow)

    def test_play_writes_its_words_and_says_once_how_to_bring_it_back(self):
        start = read(GAME_START)
        prepare = re.search(r"static func prepareStart\(.*?\n    \}\n", start, re.S).group(0)
        self.assertIn("giveHomeButton(of: app, container: container)", prepare)
        gives = re.search(r"    private static func giveHomeButton\(.*?\n    \}\n", start, re.S).group(0)
        for given in ("back: CartoucheText.backToCartouche", "message: CartoucheText.pausedInPlace",
                      "resume: CartoucheText.resume", "leaving: CartoucheText.openingCartouche",
                      "saving: CartoucheText.gameSaves",
                      "sticks: CartoucheText.sticksHoldHint", "fades: told ? nil : CartoucheText.homeFadesHint"):
            self.assertIn(given, gives)
        self.assertIn("forKey: CartoucheHomeInPlace.fadesToldKey", gives)
        # Told by the button over a game behind the console or by this one,
        # whichever fades away first.
        self.assertIn("static let homeHintKey = CartoucheHomeInPlace.fadesToldKey", read(CONSOLE_BUTTON))
        in_place = read(ACTIONS).split('"behind": false,')
        self.assertEqual(len(in_place), 2)
        self.assertIn("if isGame { UserDefaults.standard.set(true, forKey: CartoucheHomeInPlace.fadesToldKey) }",
                      in_place[1].split("runApp(")[0], "before the game takes Cartouche's place")

    def test_its_button_is_the_consoles_own(self):
        home, console = read(HOME), read(CONSOLE_BUTTON)
        makes = c_function(home, "CartoucheInPlaceHomeMakeButton")
        self.assertIn('systemImageNamed:@"house.fill"', makes)
        self.assertIn('UIImage(systemName: "house.fill"', console)
        self.assertIn("configurationWithPointSize:13 weight:CartoucheUIKitSymbolBold", makes)
        self.assertIn("SymbolConfiguration(pointSize: 13, weight: .bold)", console)
        for ours, theirs in (
            ("setBackgroundColor:CartoucheInPlaceHomeColor(0, 0.4)", "backgroundColor = UIColor.black.withAlphaComponent(0.4)"),
            ("setStrokeColor:CartoucheInPlaceHomeColor(1, 0.3)", "strokeColor = UIColor.white.withAlphaComponent(0.3)"),
            ("setStrokeWidth:1]", "strokeWidth = 1\n"),
            ("setCornerStyle:CartoucheUIKitCapsule", "cornerStyle = .capsule"),
            (".top = 6, .leading = 18, .bottom = 6, .trailing = 18", "(top: 6, leading: 18, bottom: 6, trailing: 18)"),
            ('setAccessibilityIdentifier:@"game.home"', 'accessibilityIdentifier = "game.home"'),
        ):
            self.assertIn(ours, makes)
            self.assertIn(theirs, console)
        adds = c_function(home, "CartoucheInPlaceHomeAddButton")
        self.assertIn("[[(id<CartoucheUIKit>)view safeAreaLayoutGuide] bottomAnchor] constant:-2]", adds)
        self.assertIn("equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -2)", console)
        self.assertIn("constraintGreaterThanOrEqualToConstant:30", adds)
        self.assertIn("greaterThanOrEqualToConstant: 30)", console)
        # It fades away as late, as much and as slowly, and a touch still
        # reaches it.
        for ours, theirs in (
            (r"CartoucheInPlaceHomeStays = ([\d.]+);", r"homeStays: Duration = \.seconds\(([\d.]+)\)"),
            (r"CartoucheInPlaceHomeOpacity = ([\d.]+);", r"static let homeOpacity: CGFloat = ([\d.]+)"),
            (r"CartoucheInPlaceHomeFadedOpacity = ([\d.]+);", r"static let fadedHomeOpacity: CGFloat = ([\d.]+)"),
            (r"show \? ([\d.]+ : [\d.]+), nil\)", r"withDuration: shows \? ([\d.]+ : [\d.]+),"),
        ):
            self.assertEqual(re.search(ours, home).group(1), re.search(theirs, console).group(1))
        self.assertIn("CartoucheUIKitFromCurrentState | CartoucheUIKitAllowInteraction", c_function(home, "CartoucheInPlaceHomeFade"))
        # It stays for VoiceOver and Switch Control.
        for asks in ("UIAccessibilityIsVoiceOverRunning", "UIAccessibilityIsSwitchControlRunning"):
            self.assertIn(f'"{asks}"', c_function(home, "CartoucheInPlaceHomeIsKept"))
        self.assertIn("CartoucheInPlaceHomeIsKept()", c_function(home, "CartoucheInPlaceHomeShow"))
        # Both sticks are held in as long.
        self.assertEqual(re.search(r"CartoucheInPlaceHomeHoldDelay = ([\d.]+);", home).group(1),
                         re.search(r"static let delay: TimeInterval = ([\d.]+)", read(HOLD)).group(1))

    def test_a_controller_asks_for_it_and_the_gamepad_stays_nxnatives(self):
        start = read(START)
        follows = c_function(start, "CartoucheGameInPlaceFollow")
        self.assertIn("CartoucheInPlaceHomeFollow(scene, delegate, dataFolder,", follows)
        self.assertIn("for (id controller in controllers) CartoucheGameInPlaceWatch(controller);", follows)
        begins = c_function(start, "CartoucheGameInPlaceStart")
        self.assertIn("CartoucheGameInPlaceWatch(note.object);", begins, "one that connects while the game runs")
        self.assertIn("CartoucheInPlaceHomeCameToFront();", begins)
        # The Home button, and both sticks' as they are pressed in: nxnative
        # reads the whole gamepad with one handler, which stays its own.
        watches = c_function(start, "CartoucheGameInPlaceWatch")
        self.assertEqual(len(re.findall(r"setPressedChangedHandler:", watches)), 3)
        for button in ("buttonHome", "leftThumbstickButton", "rightThumbstickButton"):
            self.assertIn(f"pad {button}]", watches)
        self.assertIn("CartoucheInPlaceHomeAsk(CartoucheInPlaceHomeWayController);", watches)
        self.assertIn("CartoucheInPlaceHomeSticks(both);", watches)
        self.assertIsNone(re.search(r"[vV]alueChangedHandler:", re.sub(r"//.*", "", start + read(HOME))))
        # A stick held in as the game goes to the background, or as its
        # controller goes, asks for nothing.
        self.assertEqual(begins.count("CartoucheInPlaceHomeSticks(NO);"), 2)
        # The screen, which the paused game cannot hear the controllers for:
        # read while it shows alone.
        reads = c_function(start, "CartoucheGameInPlacePaused")
        self.assertLess(reads.index("if (!paused) return;"), reads.index("dispatch_source_create("))

    def test_going_back_the_game_hears_that_it_ends_then_cartouche_opens(self):
        start = read(START)
        leaves = c_function(start, "CartoucheGameInPlaceLeave")
        steps = [
            # nxnative writes the session's end as the player's quit.
            "applicationWillTerminate:application]",
            # The play time's last seconds.
            'CartoucheUIKitName("UIApplicationWillTerminateNotification")',
            "postNotificationName:ending object:application]",
            "[NSUserDefaults.standardUserDefaults synchronize];",
            "launchToGuestAppWithClassicMode:0]",
            "_exit(0);",
        ]
        places = [leaves.index(step) for step in steps]
        self.assertEqual(places, sorted(places))
        self.assertIn('@"UIApplicationWillTerminateNotification"', read(PLAY_TIME))
        self.assertIn("CartoucheGameInPlaceLeave();", c_function(start, "CartoucheGameInPlaceFollow"))
        # The record says so before the game ends.
        going = c_function(read(HOME), "CartoucheInPlaceHomeEndGame")
        self.assertLess(going.index('CartoucheInPlaceEndGame(@"left")'), going.index("leaveGame()"))
        if not LIVECONTAINER.exists():
            self.skipTest("without the LiveContainer submodule")
        self.assertIn("+ (BOOL)launchToGuestAppWithClassicMode:(NSUInteger)classicMode;", read(LIVECONTAINER))

    def test_it_links_neither_uikit_nor_gamecontroller_and_needs_no_livecontainer(self):
        for path in (HOME, HOME_HEADER):
            with self.subTest(file=path.name):
                source = read(path)
                self.assertIsNone(re.search(r"@import (?:UIKit|GameController)|#(?:import|include) <(?:UIKit|GameController)",
                                            source))
                code = re.sub(r"//.*", "", source)
                self.assertIsNone(re.search(r"\[(?:UIApplication|UIWindow|UIView|UIColor|UIFont|UIImage|UILabel|UIButton|GCController) ",
                                            code))
                self.assertIsNone(re.search(r"(?<!\")\bUIAccessibility\w+\b(?!\")", code), "asked for at run time")
                self.assertNotIn("utils.h", source)
                self.assertNotIn("NSUserDefaults", source)

    def test_a_name_of_uikits_is_looked_for_once(self):
        # dlsym goes through all that the process has loaded.
        looks = [(path.name, line.strip()) for path in sorted(GUEST.glob("*InPlace*")) + sorted(GUEST.glob("CartoucheControllerPause*"))
                 for line in re.sub(r"//.*", "", read(path)).splitlines() if "dlsym(" in line]
        self.assertEqual(looks, [(SCREEN.name, "void *place = dlsym(RTLD_DEFAULT, symbol);")])
        symbol = c_function(read(SCREEN), "CartoucheUIKitSymbol")
        self.assertLess(symbol.index("NSValue *known = found[name];"), symbol.index("if (!known) {"))
        self.assertLess(symbol.index("if (!known) {"), symbol.index("dlsym("))
        # A name that is not there yet is not kept as missing.
        self.assertLess(symbol.index("if (!place) return NULL;"), symbol.index("found[name] = known;"))

    def test_the_harness_runs_it(self):
        project = read(HARNESS / "project.yml")
        self.assertIn(f"- path: ../Guest/{HOME.name}", project)
        self.assertIn(f'#import "../../Guest/{HOME_HEADER.name}"', read(HARNESS / "Sources" / "Harness-Bridging-Header.h"))
        self.assertTrue((HARNESS / "Tests" / "InPlaceHomeTests.swift").exists())
        workflow = read(WORKFLOWS / "harness.yml")
        self.assertEqual(workflow.count('"launcher/Guest/CartoucheInPlace*"'), 1, "on main")
        self.assertIn("'launcher/Guest/CartoucheInPlace*'", workflow, "on pull requests, and in what a run is remembered by")

    def test_the_gallery_shows_the_button_and_its_screen(self):
        project = read(GALLERY / "project.yml")
        self.assertIn(f"- path: ../Guest/{HOME.name}", project)
        self.assertIn(f'#import "../../Guest/{HOME_HEADER.name}"', read(GALLERY / "Sources" / "Gallery-Bridging-Header.h"))
        self.assertIn('case "home-in-place", "home-in-place-paused", "home-in-place-saving":',
                      read(GALLERY / "Sources" / "GalleryApp.swift"))
        scenarios = json.loads(read(GALLERY / "scenarios.json"))["scenarios"]
        self.assertTrue([s for s in scenarios if s.get("screen") == "home-in-place"], "the button")
        paused = [s for s in scenarios if s.get("screen") == "home-in-place-paused"]
        phones = [s for s in paused if s["name"].startswith("iphone-")]
        self.assertTrue([s for s in phones if s["width"] > s["height"]], "on an iPhone held sideways")
        self.assertTrue([s for s in phones if s["width"] < s["height"]], "and upright")
        self.assertTrue([s for s in paused if s["name"].startswith("ipad-")], "on an iPad")
        self.assertTrue([s for s in scenarios if s.get("screen") == "home-in-place-saving"], "as the game saves")
        self.assertIn("'launcher/Guest/CartoucheInPlace*'", read(WORKFLOWS / "screens.yml"))

    def test_its_pauses_reach_the_journal_and_the_measurements(self):
        notes = re.search(r"    private func notePausesInPlace\(\) \{\n(.*?)\n    \}\n", read(TELEMETRY), re.S).group(1)
        self.assertIn("CartoucheHomeInPlace.take(home: container.containerURL)", notes)
        self.assertIn("CartoucheReports.note(CartoucheHomeInPlace.note(pause, game: name, now: now))", notes)
        self.assertIn('event("game.homeInPlace", game: title, fields: CartoucheHomeInPlace.fields(of: pause, now: now))',
                      notes)
        rows = [line for line in read(ROOT / "telemetry" / "README.md").splitlines() if line.startswith("| `game.homeInPlace` |")]
        self.assertEqual(len(rows), 1)
        fields = re.search(r"    static func fields\(of pause: Recorded.*?\n    \}\n", read(LAUNCHER), re.S).group(0)
        for field in set(re.findall(r'"(\w+)":', fields)) | set(re.findall(r'fields\["(\w+)"\]', fields)):
            self.assertIn(f"`{field}`", rows[0])
        self.assertIn('"game.homeInPlace": "', read(ROOT / "telemetry" / "dashboard" / "blocks.page.js"))
        self.assertIn("each game paused as its last controller went, or by its Home button in Cartouche's place",
                      read(ROOT / "docs" / "privacy.md"))

    def test_the_documentation_names_its_buttons_as_the_screen_does(self):
        for language in ("en", "fr", "es", "de"):
            with self.subTest(language=language):
                playing = read(DOCS / ("" if language == "en" else language) / "iphone" / "playing.md")
                self.assertIn(f"- **{text('running.back', language)}** ", playing)
                self.assertIn(f"- **{text('action.resume', language)}**", playing)

    def test_the_mac_says_why_it_has_none_of_it(self):
        unshared = json.loads(read(ROOT / "builder" / "mac" / "console" / "unshared.json"))["files"]
        entry = unshared["CartoucheHomeInPlace.swift"]
        self.assertEqual(entry["kind"], "iphone")
        self.assertIn("decision 247", entry["why"])


if __name__ == "__main__":
    unittest.main()
