"""Checks that iOS does not end a game Cartouche runs behind its console for
a file the game holds locked as it goes to the background
(app/patches/livecontainer/0022, Cartouche#548).

iOS suspends a game a few seconds after it leaves the screen. RunningBoard
first looks at the files the game's process holds open, and ends it
(0xdead10cc, "suspended with locked system files") for one it holds a
record lock on, unless the file is in a directory RunningBoard allows the
process, which it allows LiveProcess none of, or is marked
com.apple.runningboard.can-suspend-locked. Metal holds one as soon as a game
built with Metal 4 archives opens its pipeline cache: the lock file of an
LMDB environment, Library/Caches/<bundle identifier>/com.apple.metal/
archiveUsage.db/lock.mdb.

LiveContainer's Dead10ccFix runs in the app's process as it goes to the
background, and leaves no such file: it marks each locked file it finds, and
opens each file it checks and closes it again, which lets go the process's
own record locks on that file. In LiveProcess it waited for
NSExtensionHostDidEnterBackgroundNotification alone, which LiveProcess no
longer gets from iOS 18 on, since LiveContainer hosts the app's scene with
_UISceneHostingController: patch 0022, LiveContainer's own e98699a, has it
wait for UIApplicationDidEnterBackgroundNotification too, which the app's
scene posts.

- With every patch applied, Dead10ccFix waits for both notifications,
  whichever way the app runs, and LiveContainer starts it for every app but
  the built-in SideStore.
- On macOS, Dead10ccFix as prepare.sh leaves it, built with stand-ins for
  UIKit's UIApplication and SQLite's _sqlite3_lockstate, runs in a process
  that holds lock.mdb locked as LMDB does. The test looks at the file from
  outside that process, as RunningBoard does, before and after it hears
  that it went to the background. LiveContainer's own Dead10ccFix, without
  0022, still keeps the lock with the notification a scene hosted the new
  way posts: once LiveContainer's main has e98699a and the submodule moves
  past it, 0022 and that test go. The CI's Macs run these (app.yml, App
  tests on macOS).

Needs the LiveContainer submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import fcntl
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

from test_sidestore_outcome import ROOT, block, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
FIX = "-keep-ios-from-ending-a-game-for-the-files-it-holds-locked-in-the-background.patch"

DEAD10CC = "LiveContainer/Tweaks/Dead10ccFix.m"
BOOTSTRAP = "LiveContainer/LCBootstrap.m"
UTILS = "LiveContainer/utils.h"
APP_WORKFLOW = ROOT / ".github" / "workflows" / "app.yml"

# What LiveProcess hears when the app goes to the background: from its host,
# through NSExtension, before iOS 18, and from the app's own scene since.
HOST_NOTIFICATION = "NSExtensionHostDidEnterBackgroundNotification"
SCENE_NOTIFICATION = "UIApplicationDidEnterBackgroundNotification"

# The file RunningBoard named in Cartouche#548, under the game's home.
LOCK_FILE = Path("Library/Caches/game.bundle.identifier/com.apple.metal/archiveUsage.db/lock.mdb")

# A game in LiveProcess, as LiveContainer's bootstrap tells it to
# Dead10ccFix (NSUserDefaults.isLiveProcess), with stand-ins for what
# Dead10ccFix finds of UIKit's and SQLite's in a game's process. It holds
# LOCK_FILE as LMDB holds an environment's lock file, says so, waits for a
# line, posts the notification it is given, says whether the file is marked
# com.apple.runningboard.can-suspend-locked, and waits for a line again.
PROBE = r'''
#include "utils.h"
#include <stdbool.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/xattr.h>
#include <unistd.h>

void initDead10ccFix(void);

static bool runsInLiveProcess;

// LiveContainer's bootstrap's answers, of those its utils.h declares.
@implementation NSUserDefaults (CartoucheProbe)
+ (bool)isLiveProcess { return runsInLiveProcess; }
+ (bool)isSharedApp { return false; }
@end

// SQLite's, which Dead10ccFix finds with dlsym, as RunningBoard asks it:
// 2, SQLITE_LOCKSTATE_NOTADB, for a file that is no SQLite database, as
// lock.mdb is.
__attribute__((visibility("default"), used))
int _sqlite3_lockstate(const char *path, pid_t pid) { return 2; }

@interface NSObject (CartoucheProbe)
- (void)_terminateWithStatus:(int)status;
@end

// UIKit's, whose _handleTaskCompletionAndTerminate: Dead10ccFix borrows: it
// calls _terminateWithStatus: once the app has no background task left,
// which Dead10ccFix answers. The app has none here, and has left the screen.
@interface UIApplication : NSObject
+ (instancetype)sharedApplication;
- (int)applicationState;
- (void)_handleTaskCompletionAndTerminate:(id)context;
@end

@implementation UIApplication
+ (instancetype)sharedApplication {
    static UIApplication *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [self new]; });
    return shared;
}
- (int)applicationState { return 2; }
- (void)_handleTaskCompletionAndTerminate:(id)context { [self _terminateWithStatus:0]; }
@end

static int marked(const char *path) {
    unsigned char value = 0;
    ssize_t size = getxattr(path, "com.apple.runningboard.can-suspend-locked", &value, sizeof(value), 0, 0);
    return size == 1 ? value : -1;
}

int main(int argc, char **argv) { @autoreleasepool {
    if (argc != 4) return 10;
    const char *path = argv[1];
    runsInLiveProcess = strcmp(argv[2], "liveprocess") == 0;
    NSString *notification = @(argv[3]);
    if (!dlsym(RTLD_DEFAULT, "_sqlite3_lockstate")) return 11;

    int fd = open(path, O_RDWR);
    if (fd < 0) return 12;
    // LMDB's: a shared lock on the first byte while the environment is open
    // (mdb_env_share_locks), and one on the byte of its pid once it reads
    // (mdb_reader_pid).
    struct flock inUse = { .l_start = 0, .l_len = 1, .l_type = F_RDLCK, .l_whence = SEEK_SET };
    struct flock reader = { .l_start = getpid(), .l_len = 1, .l_type = F_WRLCK, .l_whence = SEEK_SET };
    if (fcntl(fd, F_SETLK, &inUse) != 0 || fcntl(fd, F_SETLK, &reader) != 0) return 13;

    initDead10ccFix();
    printf("locked %d\n", marked(path));
    fflush(stdout);
    char line[16];
    if (!fgets(line, sizeof(line), stdin)) return 14;

    [NSNotificationCenter.defaultCenter postNotificationName:notification object:nil];
    printf("background %d\n", marked(path));
    fflush(stdout);
    if (!fgets(line, sizeof(line), stdin)) return 15;
    close(fd);
    return 0;
}}
'''


def fix_patch() -> Path:
    found = sorted(LIVECONTAINER_PATCHES.glob(f"*{FIX}"))
    if len(found) != 1:
        raise AssertionError(f"expected one patch *{FIX} in {LIVECONTAINER_PATCHES.relative_to(ROOT)}, found {len(found)}")
    return found[0]


def livecontainer(path: str, without: Path | None = None) -> str:
    """PATH of LiveContainer's sources as app/scripts/prepare.sh leaves it,
    every patch applied, or every one but WITHOUT."""
    if without is None:
        return patched(path, LIVECONTAINER, LIVECONTAINER_PATCHES)
    with tempfile.TemporaryDirectory() as temporary:
        for patch in LIVECONTAINER_PATCHES.glob("*.patch"):
            if patch.name != without.name:
                shutil.copy(patch, temporary)
        return patched(path, LIVECONTAINER, Path(temporary))


def observers(source: str) -> tuple:
    """The body of initDead10ccFix, and the notifications it has Dead10ccFix
    wait for."""
    body = block(source, "void initDead10ccFix(void)", "initDead10ccFix")
    names = re.findall(r"addObserver:\s*fix\s+selector:\s*@selector\(handleAppDidEnterBackground:\)\s+"
                       r"name:\s*@?\"?(\w+)\"?", body)
    return body, names


def held_by(path: Path) -> int:
    """The pid of the process that holds a record lock on PATH, as
    RunningBoard asks it of a process it suspends (a lock of the whole file
    for writing, F_GETLKPID), or 0 when none does. macOS's struct flock."""
    fd = os.open(path, os.O_RDWR)
    try:
        query = struct.pack("qqihh", 0, 0, 0, fcntl.F_WRLCK, os.SEEK_SET)
        _start, _length, pid, kind, _whence = struct.unpack("qqihh", fcntl.fcntl(fd, fcntl.F_GETLK, query))
        return 0 if kind == fcntl.F_UNLCK else pid
    finally:
        os.close(fd)


class Dead10ccFixSourcesTest(unittest.TestCase):
    def test_dead10ccfix_waits_for_both_notifications_whichever_way_the_app_runs(self):
        body, names = observers(livecontainer(DEAD10CC))
        self.assertIn(SCENE_NOTIFICATION, names,
                      "an app's scene hosted with _UISceneHostingController, from iOS 18 on, posts "
                      "UIApplicationDidEnterBackgroundNotification in LiveProcess (Cartouche#548)")
        self.assertIn(HOST_NOTIFICATION, names, "LiveContainer's former way of hosting a scene sends this one")
        self.assertNotRegex(body, r"\bif\s*\(",
                            "Dead10ccFix waits for both notifications however the app runs: LiveProcess gets "
                            "either, depending on how LiveContainer hosts its scene")

    def test_livecontainer_starts_dead10ccfix_for_every_app_but_the_built_in_sidestore(self):
        source = livecontainer(BOOTSTRAP)
        self.assertEqual(source.count("initDead10ccFix();"), 1)
        call = source.index("initDead10ccFix();")
        guard = source.rfind("if(!isSideStore)", 0, call)
        self.assertGreaterEqual(guard, 0, "initDead10ccFix() is no longer in the block of the apps but SideStore")
        self.assertIn("initDead10ccFix();", block(source[guard:], "if(!isSideStore)", "the apps but SideStore"))

    def test_the_cis_macs_run_these_tests(self):
        workflow = APP_WORKFLOW.read_text(encoding="utf-8")
        start = workflow.index("- name: App tests on macOS")
        step = workflow[start:workflow.index("- name:", start + 1)]
        self.assertIn(Path(__file__).name, step,
                      "the tests that build Dead10ccFix need macOS: app.yml's App tests on macOS runs them")


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("xcrun"), "Needs Foundation and libproc")
class Dead10ccFixOnMacTest(unittest.TestCase):
    """Dead10ccFix built and run on macOS, which has the same kernel's record
    locks, extended attributes and libproc as iOS."""

    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        folder = Path(cls.temporary.name)
        shim = folder / "include"
        shim.mkdir()
        # The declarations of LiveContainer's utils.h that Dead10ccFix reads,
        # with Foundation and the runtime it uses.
        utils = (LIVECONTAINER / UTILS).read_text(encoding="utf-8")
        category = re.search(r"@interface NSUserDefaults\(LiveContainer\).*?@end", utils, re.S)
        if category is None:
            raise AssertionError(f"{UTILS} no longer declares NSUserDefaults(LiveContainer)")
        (shim / "utils.h").write_text("#import <Foundation/Foundation.h>\n#include <objc/runtime.h>\n\n"
                                      + category.group() + "\n", encoding="utf-8")
        (folder / "probe.m").write_text(PROBE, encoding="utf-8")
        cls.probes = {}
        for name, without in (("every patch", None), ("without 0022", fix_patch())):
            build = folder / name.replace(" ", "-")
            tweaks = build / "Tweaks"
            tweaks.mkdir(parents=True)
            for header in ("libproc.h", "proc_info.h"):
                shutil.copy(LIVECONTAINER / "LiveContainer" / "Tweaks" / header, tweaks)
            # macOS declares the notifications of NSExtension's host as
            # unavailable: a string of the same name, as the probe posts it.
            source = re.sub(rf'(?<![@"\w]){HOST_NOTIFICATION}\b', f'@"{HOST_NOTIFICATION}"',
                            livecontainer(DEAD10CC, without))
            (tweaks / "Dead10ccFix.m").write_text(source, encoding="utf-8")
            binary = build / "probe"
            result = subprocess.run(["xcrun", "clang", "-fobjc-arc", "-fmodules", "-framework", "Foundation",
                                     "-I", str(shim), str(tweaks / "Dead10ccFix.m"), str(folder / "probe.m"),
                                     "-o", str(binary)], capture_output=True, text=True)
            if result.returncode != 0:
                cls.temporary.cleanup()
                raise AssertionError(f"Dead10ccFix ({name}) does not build:\n{result.stderr}")
            cls.probes[name] = binary

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def suspend(self, probe: str, notification: str) -> dict:
        """Whether RunningBoard would end the game for its lock file, were it
        suspended before it hears it went to the background, and after: its
        process holds a record lock on the file, which is not marked."""
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryFile("w+") as errors:
            lock = Path(home) / LOCK_FILE
            lock.parent.mkdir(parents=True)
            lock.write_bytes(bytes(8192))
            ended = {}
            # As it leaves this block, Popen closes the game's pipes and waits
            # for it to end.
            with subprocess.Popen([str(self.probes[probe]), str(lock), "liveprocess", notification],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=errors, text=True) as process:
                watchdog = threading.Timer(60, process.kill)
                watchdog.start()
                try:
                    for phase, answer in (("locked", "background\n"), ("background", "done\n")):
                        line = process.stdout.readline().split()
                        if len(line) != 2 or line[0] != phase:
                            process.kill()
                            process.wait()
                            errors.seek(0)
                            self.fail(f"the game ({probe}) stopped before saying {phase!r}, "
                                      f"exit {process.returncode}: {errors.read()}")
                        marked = int(line[1]) > 0
                        ended[phase] = held_by(lock) == process.pid and not marked
                        process.stdin.write(answer)
                        process.stdin.flush()
                    process.wait(timeout=30)
                finally:
                    watchdog.cancel()
                    if process.poll() is None:
                        process.kill()
            errors.seek(0)
            self.assertEqual(process.returncode, 0, errors.read())
            return ended

    def test_a_game_lets_go_of_metals_lock_when_its_scene_goes_to_the_background(self):
        ended = self.suspend("every patch", SCENE_NOTIFICATION)
        self.assertTrue(ended["locked"], "the game holds lock.mdb as Metal does, which RunningBoard sees")
        self.assertFalse(ended["background"], "RunningBoard would still end the game for lock.mdb (Cartouche#548)")

    def test_a_game_lets_go_of_metals_lock_when_its_host_goes_to_the_background(self):
        ended = self.suspend("every patch", HOST_NOTIFICATION)
        self.assertTrue(ended["locked"], "the game holds lock.mdb as Metal does, which RunningBoard sees")
        self.assertFalse(ended["background"], "RunningBoard would still end the game for lock.mdb")

    def test_livecontainers_own_dead10ccfix_keeps_metals_lock_with_the_scene_api_of_ios_18(self):
        """What Cartouche#548 saw. Once LiveContainer's main has e98699a, this
        fails: move the submodule past it, and drop 0022 and this test."""
        ended = self.suspend("without 0022", SCENE_NOTIFICATION)
        self.assertTrue(ended["locked"])
        self.assertTrue(ended["background"], "LiveContainer's own Dead10ccFix now hears the scene: drop 0022")


if __name__ == "__main__":
    unittest.main()
