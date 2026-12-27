"""Checks that a process Cartouche starts by opening itself again keeps its
window on an Apple Vision Pro: an app in Cartouche's place, or Cartouche as the
player comes back from one (launcher/Guest/CartoucheVisionWindow.m,
app/patches/livecontainer/0026, Cartouche#555).

To go from one to the other, LiveContainer opens Cartouche again and ends the
process it runs in. visionOS takes that opening while the old process is still
ending, starts the new one as one nobody asked to see, and puts its window in
the background half a second after it showed: a game's sound is heard, and
nothing is seen. Measured in the Apple Vision Pro simulator of visionOS 27.2,
as on a headset.

- LiveContainer notes in Cartouche's defaults that it opens Cartouche again,
  before it does, on an Apple Vision Pro alone. The process that starts reads
  it once: one the player or visionOS started does nothing.
- Where visionOS has the process's window in the background in its first
  seconds, the process asks for it, and looks again a little later, a few
  times at most; later on, or once the window came back and stayed, the player
  closed it, and it stays closed. Never for a new window, which nxnative's
  games would take their picture to. UIKit asks, told for that call that the
  app allows several scenes, as Cartouche's Info.plist does and a game's does
  not; where it refuses all the same, Cartouche opens itself, as a tap on its
  icon does.
- Only on an Apple Vision Pro, and never behind the console.
- It links neither UIKit nor Launch Services, which LiveContainerShared would
  load in every process of Cartouche's.
- On macOS, the file as it is, built with stand-ins for UIKit, Launch
  Services, Cartouche's defaults and the clock, runs through each of these,
  and the calls it makes are the iPhone's SDK's. The CI's Macs run these
  (app.yml, App tests on macOS).

The patch's tests need the LiveContainer submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import ROOT, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
REOPENS = "LiveContainer/LCSharedUtils.m"
WINDOW = ROOT / "launcher" / "Guest" / "CartoucheVisionWindow.m"
PREPARE = ROOT / "app" / "scripts" / "prepare.sh"
APP_WORKFLOW = ROOT / ".github" / "workflows" / "app.yml"
UTILS = LIVECONTAINER / "LiveContainer" / "utils.h"
# When LiveContainer opened Cartouche again, in Cartouche's defaults.
KEY = '@"cartoucheReopened"'

# A process of Cartouche's, on the device and in the part its first argument
# says, that lives through the events of the others: the system gives it its
# window ("given"), shows it ("shows"), puts it in the background ("goes"), or
# leaves it there from the start ("hidden"); "another" is a second window that
# goes there; and "+N" is N seconds going by. It says what the process asks
# for.
PROBE = r'''
#include "utils.h"
#include <stdio.h>
#include <string.h>

// UIKit's names, which the file finds with dlsym.
__attribute__((visibility("default"), used)) NSString *const UISceneWillConnectNotification = @"UISceneWillConnectNotification";
__attribute__((visibility("default"), used)) NSString *const UISceneDidActivateNotification = @"UISceneDidActivateNotification";
__attribute__((visibility("default"), used)) NSString *const UISceneDidEnterBackgroundNotification = @"UISceneDidEnterBackgroundNotification";

static const char *part = "game";
static BOOL is(const char *name) { return !strcmp(part, name); }

// The clock: the file's own calls come here, and "+N" moves it.
static NSTimeInterval uptime = 1000;
static NSMutableArray<NSArray *> *waiting;
dispatch_time_t dispatch_time(dispatch_time_t when, int64_t delta) { return (dispatch_time_t)delta; }
void dispatch_after(dispatch_time_t when, dispatch_queue_t queue, dispatch_block_t block) {
    if (!waiting) waiting = [NSMutableArray array];
    [waiting addObject:@[@(uptime + (double)when / NSEC_PER_SEC), [block copy]]];
}
static void goBy(double seconds) {
    NSTimeInterval end = uptime + seconds;
    while (1) {
        NSArray *next = nil;
        for (NSArray *one in waiting) {
            if ([one[0] doubleValue] <= end && (!next || [one[0] doubleValue] < [next[0] doubleValue])) next = one;
        }
        if (!next) break;
        [waiting removeObjectIdenticalTo:next];
        uptime = [next[0] doubleValue];
        ((dispatch_block_t)next[1])();
    }
    uptime = end;
}

@interface CartoucheProbeBundle : NSBundle
@end
@implementation CartoucheProbeBundle
- (NSString *)bundleIdentifier { return @"cartouche"; }
@end

// Cartouche's defaults, where LiveContainer left when it opened Cartouche
// again: a second ago, or hours ago, or never.
@interface CartoucheProbeDefaults : NSUserDefaults
@end
@implementation CartoucheProbeDefaults {
    BOOL _read;
}
- (double)doubleForKey:(NSString *)key {
    if (_read || is("opened") || ![key isEqualToString:@"cartoucheReopened"]) return 0;
    return NSDate.date.timeIntervalSince1970 - (is("later") ? 7200 : 1);
}
- (void)removeObjectForKey:(NSString *)key {
    if ([key isEqualToString:@"cartoucheReopened"]) _read = YES;
}
@end

// LiveContainer's bootstrap's answers, of those its utils.h declares.
@implementation NSUserDefaults (CartoucheProbe)
+ (instancetype)lcUserDefaults {
    static CartoucheProbeDefaults *defaults;
    if (!defaults) defaults = [CartoucheProbeDefaults new];
    return defaults;
}
+ (bool)isLiveProcess { return is("console"); }
+ (NSBundle *)lcMainBundle {
    static NSBundle *bundle;
    if (!bundle) bundle = [[CartoucheProbeBundle alloc] initWithPath:@"/System"];
    return bundle;
}
@end

@interface UIApplication : NSObject
@end
@implementation UIApplication
+ (id)sharedApplication {
    static id application;
    if (!application) application = [self new];
    return application;
}
// A game's Info.plist allows one scene alone, Cartouche's several.
- (BOOL)supportsMultipleScenes { return is("cartouche"); }
- (void)requestSceneSessionActivation:(id)session userActivity:(id)activity options:(id)options
                         errorHandler:(void (^)(NSError *))handler {
    if (self.supportsMultipleScenes && !is("refused")) {
        printf("asks for %s\n", [session UTF8String] ?: "a new window");
    } else {
        printf("refused\n");
        handler([NSError errorWithDomain:@"UISceneErrorDomain" code:0 userInfo:nil]);
    }
}
@end

@interface CartoucheProbeScene : NSObject
@property (nonatomic) NSInteger activationState;
@property (nonatomic, copy) NSString *session;
@end
@implementation CartoucheProbeScene
@end

@interface _LSOpenConfiguration : NSObject
@end
@implementation _LSOpenConfiguration
@end
@interface LSApplicationWorkspace : NSObject
@end
@implementation LSApplicationWorkspace
+ (id)defaultWorkspace { return [self new]; }
- (void)openApplicationWithBundleIdentifier:(NSString *)identifier configuration:(id)configuration
                          completionHandler:(void (^)(BOOL, NSError *))handler {
    printf("opens %s%s\n", identifier.UTF8String, configuration ? "" : " with no configuration");
    handler(YES, nil);
}
@end

static BOOL onHeadset(id self, SEL _cmd) { return !is("ipad"); }
static NSTimeInterval now(id self, SEL _cmd) { return uptime; }

static void turn(CartoucheProbeScene *scene, NSInteger state, NSString *name) {
    scene.activationState = state;
    if (name) [NSNotificationCenter.defaultCenter postNotificationName:name object:scene];
}

int main(int argc, char **argv) { @autoreleasepool {
    part = argv[1];
    Class process = object_getClass(NSProcessInfo.processInfo);
    class_replaceMethod(process, NSSelectorFromString(@"isiOSAppOnVision"), (IMP)onHeadset, "B@:");
    class_replaceMethod(process, @selector(systemUptime), (IMP)now, "d@:");
    [NSNotificationCenter.defaultCenter postNotificationName:@"UIApplicationDidFinishLaunchingNotification" object:nil];
    CartoucheProbeScene *scene = [CartoucheProbeScene new], *another = [CartoucheProbeScene new];
    scene.session = @"its window";
    another.session = @"another window";
    for (int i = 2; i < argc; i++) {
        if (argv[i][0] == '+') goBy(atof(argv[i] + 1));
        else if (!strcmp(argv[i], "given")) turn(scene, -1, UISceneWillConnectNotification);
        else if (!strcmp(argv[i], "shows")) turn(scene, 0, UISceneDidActivateNotification);
        else if (!strcmp(argv[i], "goes")) turn(scene, 2, UISceneDidEnterBackgroundNotification);
        else if (!strcmp(argv[i], "hidden")) turn(scene, 2, nil);
        else if (!strcmp(argv[i], "another")) {
            turn(another, -1, UISceneWillConnectNotification);
            turn(another, 0, UISceneDidActivateNotification);
            turn(another, 2, UISceneDidEnterBackgroundNotification);
        } else return 10;
    }
    if ([[UIApplication sharedApplication] supportsMultipleScenes] != is("cartouche")) printf("allows several scenes\n");
    if (is("game") && [NSUserDefaults.lcUserDefaults doubleForKey:@"cartoucheReopened"]) printf("reads it again\n");
    return 0;
}}
'''

# What the file calls, as the iPhone's SDK declares it.
SDK_CALLS = """\
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

_Static_assert(UISceneActivationStateBackground == %s, "a scene in the background");

void probe(UIScene *scene) {
    void (^refused)(NSError *) = ^(NSError *error) { (void)error; };
    if (scene.activationState != UISceneActivationStateBackground) return;
    BOOL several = UIApplication.sharedApplication.supportsMultipleScenes;
    (void)several;
    [UIApplication.sharedApplication requestSceneSessionActivation:scene.session userActivity:nil options:nil
                                                      errorHandler:refused];
    NSNotificationName given = UISceneWillConnectNotification, shows = UISceneDidActivateNotification,
        goes = UISceneDidEnterBackgroundNotification;
    (void)given; (void)shows; (void)goes;
    if (@available(iOS 26.1, *)) {
        BOOL headset = [NSProcessInfo.processInfo isiOSAppOnVision];
        (void)headset;
    }
}
"""


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def objc_method(source: str, name: str) -> str:
    """The method of SOURCE whose name begins with NAME, up to its closing
    brace at the start of a line."""
    match = re.search(rf"\n[-+] \([\w *]+\){name}\b.*?\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no method {name}")
    return match.group(0)


def c_function(source: str, name: str) -> str:
    """The body of the C function NAME in SOURCE, up to its closing brace at
    the start of a line."""
    match = re.search(rf"\n(?:static )?[\w *]+\b{name}\([^)]*\) \{{\n(.*?)\n\}}\n", source, re.S)
    if not match:
        raise AssertionError(f"no function {name}")
    return match.group(1)


class VisionWindowTest(unittest.TestCase):
    def test_only_on_an_apple_vision_pro_where_cartouche_opened_itself(self):
        source = read(WINDOW)
        start = c_function(source, "CartoucheVisionWindowStart")
        # Each guard comes before anything it does.
        self.assertTrue(start.startswith("    if (NSUserDefaults.isLiveProcess) return;\n"
                                         "    if (!CartoucheVisionWindowOnHeadset()) return;\n"
                                         "    if (!CartoucheVisionWindowReopened()) return;\n"), start)
        headset = c_function(source, "CartoucheVisionWindowOnHeadset")
        self.assertRegex(headset, r"if \(@available\(iOS 26\.1, \*\)\) \{\n"
                                  r"\s+return \[NSProcessInfo\.processInfo isiOSAppOnVision\];\n\s+\}\n\s+return NO;")
        self.assertEqual(source.count("isiOSAppOnVision]"), 1)

    def test_livecontainer_notes_that_it_opens_cartouche_again_on_visionos_alone(self):
        opens = objc_method(patched(REOPENS, LIVECONTAINER, LIVECONTAINER_PATCHES), "launchToGuestAppWithClassicMode")
        note = f'[lcUserDefaults setDouble:NSDate.date.timeIntervalSince1970 forKey:{KEY}];'
        self.assertRegex(opens, r"if \(@available\(iOS 26\.1, \*\)\) \{\s*"
                                r"if \(\[NSProcessInfo\.processInfo isiOSAppOnVision\]\) \{\s*" + re.escape(note)
                         + r"\s*\}\s*\}")
        self.assertEqual(opens.count(KEY), 1)
        # Before it opens it: the first answer ends the process.
        self.assertLess(opens.index(note), opens.index("openApplicationWithBundleIdentifier:"))

    def test_the_process_reads_livecontainers_note_once(self):
        reopened = c_function(read(WINDOW), "CartoucheVisionWindowReopened")
        self.assertIn(f"[defaults doubleForKey:{KEY}]", reopened)
        self.assertIn(f"[defaults removeObjectForKey:{KEY}];", reopened)
        self.assertIn("NSUserDefaults *defaults = NSUserDefaults.lcUserDefaults;", reopened)

    def test_it_links_neither_uikit_nor_launch_services(self):
        source = read(WINDOW)
        self.assertIsNone(re.search(r"@import (?:UIKit|CoreServices|MobileCoreServices)|#(?:import|include) <(?!dlfcn)",
                                    source))
        code = re.sub(r"//.*", "", source)
        self.assertIsNone(re.search(r"\[(?:UIApplication|UIScene|UIWindow|LSApplicationWorkspace|_LSOpenConfiguration) ",
                                    code))

    def test_prepare_builds_it_into_livecontainershared(self):
        self.assertIn('rsync -a --delete "$ROOT/launcher/Guest/" "$SRC/LiveContainer/LiveContainer/Tweaks/Cartouche/"',
                      read(PREPARE))

    def test_the_cis_macs_run_these_tests(self):
        workflow = read(APP_WORKFLOW)
        start = workflow.index("- name: App tests on macOS")
        step = workflow[start:workflow.index("- name:", start + 1)]
        self.assertIn(Path(__file__).name, step,
                      "the tests that build the file need macOS: app.yml's App tests on macOS runs them")


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("xcrun"), "needs Foundation and the iPhone's SDK")
class VisionWindowOnMacTest(unittest.TestCase):
    """The file built and run on macOS."""

    ASKS, OPENS, REFUSED = "asks for its window", "opens cartouche", "refused"

    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.temporary.cleanup)
        # As prepare.sh lays it out: LiveContainer/Tweaks/Cartouche, two
        # folders under LiveContainer's utils.h.
        folder = Path(cls.temporary.name) / "LiveContainer"
        tweaks = folder / "Tweaks" / "Cartouche"
        tweaks.mkdir(parents=True)
        category = re.search(r"@interface NSUserDefaults\(LiveContainer\).*?@end", read(UTILS), re.S)
        if category is None:
            raise AssertionError("LiveContainer's utils.h no longer declares NSUserDefaults(LiveContainer)")
        (folder / "utils.h").write_text("#import <Foundation/Foundation.h>\n#include <objc/runtime.h>\n\n"
                                        + category.group() + "\n", encoding="utf-8")
        shutil.copy(WINDOW, tweaks)
        (folder / "probe.m").write_text(PROBE, encoding="utf-8")
        cls.probe = folder / "probe"
        result = subprocess.run(["xcrun", "clang", "-fobjc-arc", "-fmodules", "-framework", "Foundation",
                                 str(tweaks / WINDOW.name), str(folder / "probe.m"), "-o", str(cls.probe)],
                                capture_output=True, text=True)
        if result.returncode != 0:
            raise AssertionError(f"{WINDOW.name} does not build:\n{result.stderr}")

    def lives(self, part: str, *events: str) -> list:
        """What the process asks for as it lives through EVENTS, with what it
        says in its log in SAYS."""
        result = subprocess.run([str(self.probe), part, *events], capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.says = re.findall(r"\[Cartouche\] the app's window: (.*)", result.stderr)
        return result.stdout.splitlines()

    def test_a_window_that_shows_asks_for_nothing(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+60"), [])

    def test_a_game_asks_for_a_window_visionos_takes_away(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+0.4", "goes"), [self.ASKS])
        # It shows again: that was all.
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+0.4", "goes", "+0.2", "shows", "+60"), [self.ASKS])

    def test_so_does_cartouche_as_the_player_comes_back(self):
        self.assertEqual(self.lives("cartouche", "given", "+0.1", "shows", "+0.4", "goes", "+0.2", "shows", "+60"),
                         [self.ASKS])

    def test_so_does_a_window_that_never_showed(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "hidden", "+2", "shows", "+60"), [self.ASKS])

    def test_a_window_the_system_gave_before(self):
        self.assertEqual(self.lives("game", "shows", "+0.4", "goes", "+0.2", "shows", "+60"), [self.ASKS])

    def test_it_asks_again_both_ways_a_few_times_at_most(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+0.4", "goes", "+60"),
                         [self.ASKS, self.OPENS] * 2)
        self.assertEqual(self.lives("game", "given", *["shows", "+0.5", "goes", "+0.5"] * 8, "+60"),
                         [self.ASKS, self.OPENS] * 2)

    def test_where_uikit_refuses_cartouche_opens_itself(self):
        self.assertEqual(self.lives("refused", "given", "+0.1", "shows", "+0.4", "goes", "+0.2", "shows", "+60"),
                         [self.REFUSED, self.OPENS])

    def test_a_window_the_player_closes_stays_closed(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+11", "goes", "+60"), [])
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+600", "goes", "+5", "shows", "+5", "goes"), [])
        # Once it is back, too.
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "+0.4", "goes", "+0.2", "shows", "+3", "goes", "+60"),
                         [self.ASKS])

    def test_the_first_window_alone(self):
        self.assertEqual(self.lives("game", "given", "+0.1", "shows", "another", "+60"), [])

    def test_the_games_log_says_where_its_window_ends_up(self):
        starts = "Cartouche opened itself to start this app, and keeps its window on show"
        self.lives("game", "given", "+0.1", "shows", "+60")
        self.assertEqual(self.says, [starts, "it shows after 0.1 s, asked for 0 times", "on show after 10 s, asked for 0 times"])
        self.lives("game", "given", "+0.1", "shows", "+0.4", "goes", "+60")
        self.assertEqual((self.says[0], self.says[-1]), (starts, "in the background after 10 s, asked for 4 times"))
        # visionOS gave the process no window at all.
        self.lives("game", "+60")
        self.assertEqual(self.says, [starts])

    def test_nothing_changes_elsewhere(self):
        # An iPad; a game behind the console; Cartouche opened by the player
        # or by visionOS, long after it last opened itself or without.
        for part in ("ipad", "console", "opened", "later"):
            with self.subTest(part):
                self.assertEqual(self.lives(part, "given", "+0.1", "shows", "+0.4", "goes", "+60"), [])
                self.assertEqual(self.says, [])

    def test_its_calls_are_the_iphones_sdks(self):
        background = re.search(r"CartoucheVisionWindowBackground = (\d+);", read(WINDOW))
        self.assertIsNotNone(background)
        sdk = subprocess.run(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], capture_output=True, text=True)
        self.assertEqual(sdk.returncode, 0, sdk.stderr)
        with tempfile.TemporaryDirectory() as folder:
            probe = Path(folder) / "probe.m"
            probe.write_text(SDK_CALLS % background.group(1), encoding="utf-8")
            result = subprocess.run(["xcrun", "--sdk", "iphoneos", "clang", "-target", "arm64-apple-ios18.0",
                                     "-isysroot", sdk.stdout.strip(), "-fobjc-arc", "-fmodules", "-fsyntax-only",
                                     "-Werror=unguarded-availability-new", "-Werror=unguarded-availability",
                                     str(probe)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
