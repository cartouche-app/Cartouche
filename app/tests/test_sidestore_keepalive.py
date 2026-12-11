"""Checks that the built-in SideStore keeps its process awake for Cartouche's
action alone (app/patches/sidestore/0029, app/patches/livecontainer/0021).

SideStore's background service, on unless its settings turn it off, plays a
silent sound in a loop so that iOS never suspends its process, and
LiveProcess, where Cartouche runs SideStore for each of its actions,
declares the audio background mode. SideStore started the sound as it
launched and never stopped it: LiveContainer leaves SideStore's process
running once its action is over, and the sound kept it awake in the
background until iOS ended it, which drained the battery.

- SideStore starts its background service only while CartoucheKeepalive
  wants it, and stops it otherwise:
  BackgroundServiceManager.ensureBackgroundServicesStarted(), which SideStore
  calls as it launches, enters the background and comes back, says so, and
  nothing else of SideStore's that Cartouche runs starts the service;
- SideStore's launch counts as the start of the action it launched for:
  CartoucheKeepalive hears of it before SideStore first asks for its service;
- LiveContainer's bridge, in SideStore's process, tells SideStore that each
  action it hands it starts, and that it ended, done or failed, through
  CartoucheSideStoreKeepalive (launcher/SideStoreSupport), which finds
  SideStore's class by the name SideStore gives it, and calls what it
  answers;
- Cartouche's side of the bridge hands no action to a SideStore that has
  waited longer than its idle limit, which may have slept and lost its
  connections: it ends it, its interruption block emptied first, and starts
  a new one;
- the service's timeline itself, built and run with Swift where there is
  one, with SideStore's own BackgroundServiceManager and stand-ins for its
  services: awake as SideStore launches and while an action runs, asleep
  once none runs, whatever SideStore's own calls ask, and once a launch went
  without its action; never with the setting off; and the idle limit.

SideStore's and LiveContainer's sources are read as app/scripts/prepare.sh
leaves them, every patch applied. Needs the SideStore and LiveContainer
submodules.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import PATCHES, ROOT, SIDESTORE, block, hunks, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
CARTOUCHE_SIDE = ROOT / "launcher" / "SideStoreSupport" / "CartoucheSideStoreKeepalive.swift"

KEEPALIVE = "SideStore/Core/BackgroundServices/CartoucheKeepalive.swift"
KEEPALIVE_BRIDGE = "SideStore/Core/BackgroundServices/CartoucheKeepaliveBridge.swift"
SERVICE = "SideStore/Core/BackgroundServices/BackgroundService.swift"
APP_DELEGATE = "AltStore/AppDelegate.swift"
CLIENT = "SideStoreSupport/SideStoreClient.swift"
BRIDGE = "SideStoreSupport/SideStore.swift"

# Where SideStore may start its service otherwise than through
# ensureBackgroundServicesStarted(): the services themselves, and SideStore's
# settings screens, which Cartouche never shows (docs/decisions.md, 24).
STARTS_ALLOWED = ("SideStore/Core/BackgroundServices/", "SideStore/Views/Settings/")
START = re.compile(r"(?:BackgroundAudioService|BackgroundLocationService)\.shared\.start\(|"
                   r"BackgroundServiceManager\.(?:switchTo|setEnabled)\(|service\(for: [^)]*\)\.start\(")


def sidestore_swift_sources() -> dict:
    """Every Swift file of SideStore's own, not its dependencies', by its path,
    every patch applied."""
    changed = set()
    for patch in PATCHES.glob("*.patch"):
        changed.update(hunks(patch))
    paths = {str(path.relative_to(SIDESTORE)) for path in SIDESTORE.rglob("*.swift")
             if "Dependencies" not in path.relative_to(SIDESTORE).parts}
    paths.update(path for path in changed if path.endswith(".swift") and not path.startswith("Dependencies/"))
    return {path: patched(path) if path in changed else (SIDESTORE / path).read_text(encoding="utf-8")
            for path in sorted(paths)}


class SideStoreKeepaliveTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.keepalive = patched(KEEPALIVE)
        cls.keepalive_bridge = patched(KEEPALIVE_BRIDGE)
        cls.service = patched(SERVICE)
        cls.delegate = patched(APP_DELEGATE)
        cls.client = patched(CLIENT, LIVECONTAINER, LIVECONTAINER_PATCHES)
        cls.bridge = patched(BRIDGE, LIVECONTAINER, LIVECONTAINER_PATCHES)
        cls.cartouche_side = CARTOUCHE_SIDE.read_text(encoding="utf-8")

    def test_sidestore_starts_its_service_only_when_cartouche_wants_it(self):
        self.assertTrue(self.keepalive, f"{KEEPALIVE} is missing")
        ensure = block(self.service, "public static func ensureBackgroundServicesStarted() -> Bool",
                       "BackgroundServiceManager.ensureBackgroundServicesStarted")
        self.assertRegex(ensure, r"^\s*(?://[^\n]*\n\s*)*guard UserDefaults\.standard\.isBackgroundServiceEnabled, "
                         r"CartoucheKeepalive\.isWanted else \{\s*stop\(\)\s*return false\s*\}")

    def test_nothing_else_cartouche_runs_starts_the_service(self):
        starts = {path for path, text in sidestore_swift_sources().items()
                  if START.search(text) and not path.startswith(STARTS_ALLOWED)}
        self.assertEqual(starts, set())

    def test_sidestores_launch_counts_as_its_actions_start(self):
        launching = block(self.delegate, "didFinishLaunchingWithOptions launchOptions",
                          "AppDelegate's application(_:didFinishLaunchingWithOptions:)")
        self.assertLess(launching.index("CartoucheKeepalive.launched()"),
                        launching.index("BackgroundServiceManager.ensureBackgroundServicesStarted()"))

    def test_the_bridge_tells_sidestore_of_each_action(self):
        perform = block(self.client, "func performRefreshForReal(", "SideStoreClient.performRefreshForReal")
        # Before the action's task, and its end whichever way the task ends.
        self.assertLess(perform.index("CartoucheSideStoreKeepalive.actionStarted()"), perform.index("Task {"))
        task = block(perform, "Task", "the action's task")
        self.assertTrue(task.strip().startswith("defer { CartoucheSideStoreKeepalive.actionEnded() }"), task)

    def test_the_bridge_finds_sidestores_class_and_its_calls(self):
        name = re.search(r'static let className = "(\w+)"', self.cartouche_side)
        declared = re.search(r"@objc\((\w+)\)\s*final class (\w+): NSObject", self.keepalive_bridge)
        self.assertIsNotNone(name, "CartoucheSideStoreKeepalive.className not found")
        self.assertIsNotNone(declared, "SideStore's @objc class not found")
        self.assertEqual(name.group(1), declared.group(1))
        for call in ("actionStarted", "actionEnded"):
            with self.subTest(call=call):
                self.assertIn(f'tell("{call}")', self.cartouche_side)
                self.assertRegex(self.keepalive_bridge, r"@objc static func " + call
                                 + r"\(\)\s*\{\s*CartoucheKeepalive\." + call + r"\(\)\s*\}")

    def test_an_idle_sidestore_takes_no_action(self):
        handler = block(self.bridge, "class RefreshHandler", "RefreshHandler")
        start = block(handler, "func startRefresh(", "RefreshHandler.startRefresh")
        idle = re.search(r"if sideStorePid > 0 && getpgid\(sideStorePid\) > 0 && !launch\.isWaiting,\s*"
                         r"CartoucheSideStoreKeepalive\.isIdle\(since: lastActionEnded\), let idle = ext \{(.*?)\n        \}",
                         start, re.S)
        self.assertIsNotNone(idle, "the end of an idle SideStore not found")
        ending = idle.group(1)
        # Its end leaves the next action alone, and a new SideStore starts.
        self.assertLess(ending.index("idle.setRequestInterruptionBlock { _ in }"), ending.index("idle._kill(9)"))
        self.assertIn("sideStorePid = 0", ending)
        self.assertLess(start.index("CartoucheSideStoreKeepalive.isIdle"),
                        start.index("// launch SideStore if it's not running"))
        # Idle from the end of its last action, not while one runs.
        self.assertLess(start.index("lastActionEnded = nil"), start.index("self.client?.refreshAllApps("))
        finish = block(handler, "func finish(", "RefreshHandler.finish")
        self.assertLess(finish.index("lastActionEnded = Date()"), finish.index("c?.resume"))

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_keepalives_timeline(self):
        keepalive = self.keepalive.replace("static let launchWait: TimeInterval = 60",
                                           "static let launchWait: TimeInterval = 0.3")
        self.assertNotEqual(keepalive, self.keepalive, "CartoucheKeepalive.launchWait not found")
        stand_ins = r'''
import Foundation

/// What the services did, in order.
final class Events: @unchecked Sendable {
    private let lock = NSLock()
    private var list: [String] = []
    func add(_ event: String) { lock.lock(); list.append(event); lock.unlock() }
    var all: [String] { lock.lock(); defer { lock.unlock() }; return list }
}
let events = Events()

/// SideStore's setting, on as SideStore registers it, and its mode, audio.
final class Settings: @unchecked Sendable {
    var enabled = true
    var mode = BackgroundServiceMode.audio
}
let settings = Settings()

extension UserDefaults {
    var isBackgroundServiceEnabled: Bool {
        get { settings.enabled }
        set { settings.enabled = newValue }
    }
    var backgroundServiceMode: BackgroundServiceMode {
        get { settings.mode }
        set { settings.mode = newValue }
    }
}

/// A service that keeps the process awake, as SideStore's silent sound or
/// its location do.
final class StandInService: BackgroundService, @unchecked Sendable {
    private let lock = NSLock()
    private var running = false
    let name: String
    init(_ name: String) { self.name = name }
    var isRunning: Bool { lock.lock(); defer { lock.unlock() }; return running }
    @discardableResult
    func start() -> Bool {
        lock.lock(); running = true; lock.unlock()
        events.add(name + " started")
        return true
    }
    func stop() {
        lock.lock(); let was = running; running = false; lock.unlock()
        if was { events.add(name + " stopped") }
    }
}

enum BackgroundAudioService { static let shared = StandInService("audio") }
enum BackgroundLocationService { static let shared = StandInService("location") }
'''
        checks = r'''
import Foundation

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what); \(events.all)")
        exit(1)
    }
}

/// Lets the main queue run what CartoucheKeepalive put on it.
func settle() async {
    try? await Task.sleep(nanoseconds: 50_000_000)
}

let awake = BackgroundAudioService.shared
let scenario = CommandLine.arguments.dropFirst().first ?? "action"

// SideStore launches for an action, as AppDelegate does.
CartoucheKeepalive.launched()
BackgroundServiceManager.ensureBackgroundServicesStarted()
expect(awake.isRunning, "awake as SideStore launches")

if scenario == "action" {
    CartoucheKeepalive.actionStarted(); await settle()
    expect(awake.isRunning, "awake while the action runs")
    CartoucheKeepalive.actionEnded(); await settle()
    expect(!awake.isRunning, "asleep once the action ended")
    expect(!CartoucheKeepalive.isWanted, "not wanted once the action ended")

    // SideStore's own calls, as it enters the background or comes back.
    BackgroundServiceManager.ensureBackgroundServicesStarted()
    expect(!awake.isRunning, "SideStore's own call does not wake it once the action ended")

    // Two actions at once: awake until both ended.
    CartoucheKeepalive.actionStarted(); await settle()
    expect(awake.isRunning, "awake again for the next action")
    CartoucheKeepalive.actionStarted(); await settle()
    CartoucheKeepalive.actionEnded(); await settle()
    expect(awake.isRunning, "awake while one of two actions runs")
    CartoucheKeepalive.actionEnded(); await settle()
    expect(!awake.isRunning, "asleep once both ended")

    // The launch's wait passes: nothing wakes.
    try? await Task.sleep(nanoseconds: 500_000_000)
    expect(!awake.isRunning, "the launch's wait wakes nothing")

    // An end without its start counts no action below none.
    CartoucheKeepalive.actionEnded(); await settle()
    CartoucheKeepalive.actionStarted(); await settle()
    expect(awake.isRunning, "awake for an action after an end without its start")
    CartoucheKeepalive.actionEnded(); await settle()
    expect(!awake.isRunning, "asleep once it ended")

    // SideStore's setting off: never, an action or not.
    settings.enabled = false
    CartoucheKeepalive.actionStarted(); await settle()
    expect(!awake.isRunning, "never with the setting off")
    CartoucheKeepalive.actionEnded(); await settle()
    expect(events.all == ["audio started", "audio stopped", "audio started", "audio stopped",
                          "audio started", "audio stopped"], "the service's starts and stops: \(events.all)")
} else {
    // No action comes: asleep once the launch's wait is over.
    try? await Task.sleep(nanoseconds: 500_000_000)
    expect(!awake.isRunning, "asleep once the launch went without its action")
    BackgroundServiceManager.ensureBackgroundServicesStarted()
    expect(!awake.isRunning, "SideStore's own call does not wake it after its launch")
    // The action comes late: awake for it all the same.
    CartoucheKeepalive.actionStarted(); await settle()
    expect(awake.isRunning, "awake for an action that came late")
    CartoucheKeepalive.actionEnded(); await settle()
    expect(!awake.isRunning, "asleep once it ended")
}
print("Keepalive checks passed")
'''
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            (folder / "BackgroundService.swift").write_text(self.service, encoding="utf-8")
            (folder / "CartoucheKeepalive.swift").write_text(keepalive, encoding="utf-8")
            (folder / "StandIns.swift").write_text(stand_ins, encoding="utf-8")
            (folder / "main.swift").write_text(checks, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "KeepaliveChecks", str(folder / "BackgroundService.swift"),
                str(folder / "CartoucheKeepalive.swift"), str(folder / "StandIns.swift"), str(folder / "main.swift"),
                "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            for scenario in ("action", "no-action"):
                with self.subTest(scenario=scenario):
                    ran = subprocess.run([str(folder / "checks"), scenario], capture_output=True, text=True, timeout=60)
                    self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
                    self.assertIn("Keepalive checks passed", ran.stdout)

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_idle_limit(self):
        checks = r'''
import Foundation

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what)")
        exit(1)
    }
}

let now = Date()
let limit = CartoucheSideStoreKeepalive.idleLimit
expect(!CartoucheSideStoreKeepalive.isIdle(since: nil, now: now), "while an action runs, or before the first ended")
expect(!CartoucheSideStoreKeepalive.isIdle(since: now.addingTimeInterval(-1), now: now), "an action that just ended")
expect(!CartoucheSideStoreKeepalive.isIdle(since: now.addingTimeInterval(-limit), now: now), "at the limit")
expect(CartoucheSideStoreKeepalive.isIdle(since: now.addingTimeInterval(-limit - 1), now: now), "past the limit")
expect(CartoucheSideStoreKeepalive.isIdle(since: now.addingTimeInterval(-6 * 3600), now: now), "hours later")
print("Idle checks passed")
'''
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            (folder / "main.swift").write_text(checks, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "IdleChecks", str(CARTOUCHE_SIDE), str(folder / "main.swift"),
                "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            ran = subprocess.run([str(folder / "checks")], capture_output=True, text=True, timeout=60)
            self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
            self.assertIn("Idle checks passed", ran.stdout)


if __name__ == "__main__":
    unittest.main()
