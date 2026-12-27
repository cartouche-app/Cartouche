"""Checks that a controller's buttons and sticks reach one of nxnative's
games on an Apple Vision Pro (launcher/Guest/CartoucheVisionControllers.m,
Cartouche#555).

visionOS turns a controller's presses into pinches and moves for the view
the player looks at, unless a view takes them through GameController with a
GCEventInteraction for the gamepad's events: nxnative's games, built for the
iPhone, have none, and on a headset Circle, Select, Start and the sticks
never reached the game.

- Cartouche's code in the game's process gives each window of the game one,
  once, as the window shows and for those shown already, once the game has
  finished launching;
- only on an Apple Vision Pro, as NSProcessInfo's isiOSAppOnVision says from
  iOS 26.1 on, and only in nxnative's games, in Cartouche's place and behind
  the console alike: never in Cartouche's own screens or the built-in
  SideStore;
- it links neither UIKit nor GameController, which LiveContainerShared would
  load in every process of Cartouche's;
- on macOS, the value it gives handledEventTypes is GameController's
  GCUIEventTypeGamepad, and the calls it makes are the iPhone's SDK's, with
  the availability it checks. The CI's Macs run it (app.yml, App tests on
  macOS).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUEST = ROOT / "launcher" / "Guest"
VISION = GUEST / "CartoucheVisionControllers.m"
PREPARE = ROOT / "app" / "scripts" / "prepare.sh"
APP_WORKFLOW = ROOT / ".github" / "workflows" / "app.yml"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def c_function(source: str, name: str) -> str:
    """The body of the C function NAME in SOURCE, up to its closing brace at
    the start of a line."""
    match = re.search(rf"\n(?:static )?[\w *]+\b{name}\([^)]*\) \{{\n(.*?)\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no function {name}")
    return match.group(1)


def gamepad_events(source: str) -> str:
    """The value the file gives handledEventTypes, as it writes it."""
    match = re.search(r"\nstatic const NSUInteger CartoucheVisionGamepadEvents = ([^;\n]+);\n", source)
    if not match:
        raise AssertionError("no CartoucheVisionGamepadEvents")
    return match.group(1)


class VisionControllersTest(unittest.TestCase):
    def test_each_window_of_the_game_takes_the_gamepads_events_once(self):
        source = read(VISION)
        take = c_function(source, "CartoucheVisionTakeGamepad")
        # A window that has one already keeps it alone.
        self.assertRegex(take, r"for \(id interaction in \[\(id<CartoucheVisionUIKit>\)window interactions\]\) \{\n"
                               r"\s+if \(\[interaction isKindOfClass:interactionClass\]\n"
                               r"\s+&& \(\[\(id<CartoucheVisionUIKit>\)interaction handledEventTypes\] "
                               r"& CartoucheVisionGamepadEvents\)\) return;")
        self.assertIn("[(id<CartoucheVisionUIKit>)interaction setHandledEventTypes:CartoucheVisionGamepadEvents];", take)
        self.assertIn("[(id<CartoucheVisionUIKit>)window addInteraction:interaction];", take)
        self.assertLess(take.index("interactions]"), take.index("addInteraction:interaction]"))
        self.assertEqual(source.count("addInteraction:interaction"), 1)
        start = c_function(source, "CartoucheVisionControllersStart")
        self.assertIn('interactionClass = NSClassFromString(@"GCEventInteraction");', start)
        self.assertIn("[interactionClass instancesRespondToSelector:@selector(setHandledEventTypes:)]", start)
        # As each window shows, and those shown already.
        self.assertIn('CartoucheVisionName("UIWindowDidBecomeVisibleNotification")', start)
        self.assertRegex(start, r"addObserverForName:windowShown object:nil queue:NSOperationQueue\.mainQueue\n"
                                r"\s+usingBlock:\^\(NSNotification \*note\) \{\n"
                                r"\s+CartoucheVisionTakeGamepad\(note\.object\);")
        self.assertIn("for (id scene in [(id<CartoucheVisionUIKit>)application connectedScenes]) {", start)
        self.assertIn("CartoucheVisionTakeGamepad(window);", start)
        # Once the game has finished launching, as UIKit says so.
        self.assertIn('addObserverForName:@"UIApplicationDidFinishLaunchingNotification"', source)
        self.assertIn("CartoucheVisionControllersStart();", c_function(source, "CartoucheVisionControllersInit"))
        self.assertEqual(source.count("__attribute__((constructor))"), 1)

    def test_only_on_an_apple_vision_pro_in_nxnatives_games(self):
        source = read(VISION)
        start = c_function(source, "CartoucheVisionControllersStart")
        # A game, in Cartouche's place and behind the console alike, never
        # Cartouche's own screens or the built-in SideStore.
        self.assertIn("if (!NSUserDefaults.lcGuestAppId || NSUserDefaults.isSideStore) return;", start)
        self.assertNotIn("isLiveProcess", source)
        self.assertIn("if (!CartoucheVisionIsHeadset() || !CartoucheVisionIsGame()) return;", start)
        # Each guard comes before anything it does.
        first = min(start.index(call) for call in ("NSClassFromString", "addObserverForName", "CartoucheVisionTakeGamepad"))
        self.assertLess(start.index("CartoucheVisionIsHeadset()"), first)
        self.assertLess(start.index("NSUserDefaults.lcGuestAppId"), first)
        headset = c_function(source, "CartoucheVisionIsHeadset")
        self.assertRegex(headset, r"if \(@available\(iOS 26\.1, \*\)\) \{\n"
                                  r"\s+return \[NSProcessInfo\.processInfo isiOSAppOnVision\];\n\s+\}\n\s+return NO;")
        game = c_function(source, "CartoucheVisionIsGame")
        self.assertIn('stringByAppendingPathComponent:@"dm"]', game)
        self.assertIn('infoDictionary[@"DMLanguage"]', game)
        # The only place this file asks which device it runs on.
        self.assertEqual(source.count("isiOSAppOnVision]"), 1)

    def test_it_links_neither_uikit_nor_gamecontroller(self):
        source = read(VISION)
        self.assertIsNone(re.search(r"@import (?:UIKit|GameController)|#(?:import|include) <(?:UIKit|GameController)",
                                    source))
        code = re.sub(r"//.*", "", source)
        self.assertIsNone(re.search(r"\[(?:UIApplication|UIWindow|UIView|GCEventInteraction|GCController) ", code))
        self.assertIsNone(re.search(r"\bGCUIEventType\w*\b|\bUIWindowDidBecomeVisibleNotification\b(?!\")", code))

    def test_prepare_builds_it_into_livecontainershared(self):
        self.assertIn('rsync -a --delete "$ROOT/launcher/Guest/" "$SRC/LiveContainer/LiveContainer/Tweaks/Cartouche/"',
                      read(PREPARE))

    def test_the_cis_macs_run_these_tests(self):
        workflow = read(APP_WORKFLOW)
        start = workflow.index("- name: App tests on macOS")
        step = workflow[start:workflow.index("- name:", start + 1)]
        self.assertIn(Path(__file__).name, step,
                      "the test that reads GameController's header needs macOS: app.yml's App tests on macOS runs it")


# What the file calls, as the iPhone's SDK declares it, with the value it
# gives handledEventTypes; built for the oldest iOS that has
# GCEventInteraction, so that any call newer than its check fails.
PROBE = """\
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <GameController/GameController.h>

_Static_assert(GCUIEventTypeGamepad == (%(gamepad)s), "CartoucheVisionGamepadEvents is GCUIEventTypeGamepad");
_Static_assert(sizeof(GCUIEventTypes) == sizeof(NSUInteger), "handledEventTypes takes an NSUInteger");

void probe(UIWindow *window) {
    GCEventInteraction *interaction = [GCEventInteraction new];
    interaction.handledEventTypes = (GCUIEventTypes)(%(gamepad)s);
    [window addInteraction:interaction];
    NSNotificationName shown = UIWindowDidBecomeVisibleNotification;
    (void)shown;
    if (@available(iOS 26.1, *)) {
        BOOL headset = [NSProcessInfo.processInfo isiOSAppOnVision];
        (void)headset;
    }
}
"""


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("xcrun"), "needs the iPhone's SDK")
class VisionControllersOnMacTest(unittest.TestCase):
    def test_the_file_gives_gamecontrollers_value_and_makes_the_sdks_calls(self):
        sdk = subprocess.run(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], capture_output=True, text=True)
        self.assertEqual(sdk.returncode, 0, sdk.stderr)
        with tempfile.TemporaryDirectory() as folder:
            probe = Path(folder) / "probe.m"
            probe.write_text(PROBE % {"gamepad": gamepad_events(read(VISION))}, encoding="utf-8")
            result = subprocess.run(["xcrun", "--sdk", "iphoneos", "clang", "-target", "arm64-apple-ios18.0",
                                     "-isysroot", sdk.stdout.strip(), "-fobjc-arc", "-fmodules", "-fsyntax-only",
                                     "-Werror=unguarded-availability-new", "-Werror=unguarded-availability",
                                     str(probe)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
