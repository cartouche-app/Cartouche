"""Checks that each action of the built-in SideStore waits for minimuxer
while SideStore starts it (app/patches/sidestore/0030).

SideStore starts minimuxer as it launches (AppBootManager), after WireGuard's
relay when that tunnel is up (sidestore/0028), a start that waits up to ten
seconds for the tunnel to answer. The readiness check every pipeline makes
before it starts (PipelineRunner) waits for that same start, then went on at
once, before the boot had started minimuxer: minimuxer had not read the
pairing file yet, and the renewal or the update SideStore had launched for
failed, OperationError.pairingNotComplete (22; reason `notLoaded` in
Cartouche's measurements). Cartouche launches a new SideStore for each action
more than 30 seconds after its last one (livecontainer/0021): from 13 to 17
December 2026, in Cartouche 0.22.0, 32 of the 49 renewals Cartouche's players
asked for with WireGuard's relay failed so, none of the 31 without it.

- every pipeline's readiness check waits, as the sign-in's does, while
  minimuxer only says that it is still starting, for a time that outlasts
  the relay's start and leaves the renewal within SideStore's own limit;
- the race itself, built and run with Swift where there is one: SideStore's
  relay start (CartoucheWireGuard), its readiness check (isMinimuxerReady,
  ensureMinimuxerReady), its boot's start of minimuxer, relay first
  (AppBootManager.startMinimuxer), and the check PipelineRunner makes, as
  the patches leave them, with stand-ins for minimuxer and its relay: an
  action that comes while the relay starts, or before minimuxer has read the
  pairing file, no longer fails; one whose pairing file minimuxer never
  reads ends at the limit; any other error ends the check at once.

SideStore's sources are read as app/scripts/prepare.sh leaves them, every
patch applied. Needs the SideStore submodule, with minimuxer.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import block, minimuxer_sources, patched

CHECK = "SideStore/Intents/CartoucheDeviceCheck.swift"
RUNNER = "SideStore/Core/Operations/PipelineRunner.swift"
WRAPPER = "SideStore/Core/DeviceApi/MinimuxerWrapper.swift"
WIREGUARD = "SideStore/Core/DeviceApi/CartoucheWireGuard.swift"
BOOT = "SideStore/AppBootManager.swift"
REFRESH = "AltStore/Intents/App Intents/RefreshAllAppsIntent.swift"


def declaration(text: str, opening: str, what: str) -> str:
    """The declaration that starts with OPENING, with its whole body."""
    start = text.find(opening)
    if start < 0:
        raise AssertionError(f"{what} not found")
    body = block(text, opening, what)
    end = text.index(body, start) + len(body)
    return text[start:end] + "}"


def readiness_check(runner: str) -> str:
    """What PipelineRunner.perform runs as its readiness check, before any
    pipeline starts: the body of the do block under its comment."""
    perform = block(runner, "func perform(_ operations: [AppOperation]", "PipelineRunner.perform")
    start = perform.find("/* Minimuxer Readiness Check */")
    if start < 0:
        raise AssertionError("PipelineRunner.perform's readiness check not found")
    found = re.compile(r"\bdo\s*\{").search(perform, start)
    if not found:
        raise AssertionError("the readiness check's do block not found")
    return block(perform[found.start():], "do", "the readiness check's do block")


def seconds(text: str, pattern: str, what: str) -> float:
    found = re.search(pattern, text)
    if not found:
        raise AssertionError(f"{what} not found")
    return float(found.group(1))


class SideStoreStartWaitTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.check = patched(CHECK)
        cls.runner = patched(RUNNER)

    def test_every_pipeline_waits_for_minimuxer_as_the_sign_in_does(self):
        check = readiness_check(self.runner)
        self.assertIn("try await CartoucheDeviceCheck.waitForStart()", check)
        self.assertNotRegex(check, r"(?<![\w.])ensureMinimuxerReady\(\)",
                            "the pipeline's check goes on at once, minimuxer started or not")
        # The sign-in's check, once it has a pairing file, is the same wait.
        run = block(self.check, "static func run() async throws", "CartoucheDeviceCheck.run")
        self.assertLess(run.index("PairingFileManager.shared.fetchPairingFile()"), run.index("try await self.waitForStart()"))
        wait = block(self.check, "static func waitForStart() async throws", "CartoucheDeviceCheck.waitForStart")
        self.assertIn("let deadline = Date().addingTimeInterval(self.startTimeout)", wait)
        self.assertIn("try await ensureMinimuxerReady()", wait)
        self.assertIn("catch let error where self.isStarting(error) && Date() < deadline", wait)
        starting = block(self.check, "private static func isStarting(_ error: Error) -> Bool", "CartoucheDeviceCheck.isStarting")
        self.assertEqual(set(re.findall(r"\.(\w+)", starting.split("case ", 1)[1].split(":", 1)[0])),
                         {"minimuxerNotStarted", "pairingNotComplete"})

    def test_the_wait_outlasts_the_relays_start_and_leaves_the_renewal_its_time(self):
        limit = seconds(self.check, r"static let startTimeout: TimeInterval = ([\d.]+)", "CartoucheDeviceCheck.startTimeout")
        # The relay's start waits this long for WireGuard's tunnel to answer
        # (minimuxer's EMProxyImpl), and the check with it.
        handshake = seconds(minimuxer_sources()["Common/MinimuxerConstants.swift"],
                            r"vpnHandshakeTimeoutNs: UInt64 = ([\d_]+)", "MinimuxerConstants.vpnHandshakeTimeoutNs")
        self.assertGreater(limit, handshake / 1_000_000_000)
        # Refresh All Apps asks to go on in the foreground after this long.
        refresh = seconds(patched(REFRESH), r"let deadline: ContinuousClock\.Instant = \.now \+ \.seconds\((\d+)\)",
                          "Refresh All Apps' deadline")
        self.assertLess(limit, refresh)

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_an_action_that_comes_as_sidestore_starts_waits_for_minimuxer(self):
        wrapper = patched(WRAPPER)
        # Public in SideStore, where minimuxer's types are; internal here.
        functions = "\n\n".join([
            declaration(wrapper, "public func isMinimuxerReady()", "isMinimuxerReady"),
            declaration(wrapper, "public func ensureMinimuxerReady()", "ensureMinimuxerReady"),
            declaration(wrapper, "extension MinimuxerError", "MinimuxerError.asOperationError"),
        ]).replace("public func ", "func ")
        wireguard = patched(WIREGUARD)
        relay = wireguard.replace("self.tunnelIsUp(self.interfaces())", "tunnelUp")
        self.assertNotEqual(relay, wireguard, "CartoucheWireGuard.tunnelIsUp not found")
        # Two seconds here, for the run in which minimuxer never reads the
        # pairing file; the limit itself is checked above.
        check, found = re.subn(r"static let startTimeout: TimeInterval = [\d.]+",
                               "static let startTimeout: TimeInterval = 2", self.check.replace("import Minimuxer\n", ""))
        self.assertEqual(found, 1, "CartoucheDeviceCheck.startTimeout not found")
        boot = block(patched(BOOT), "func startMinimuxer(pairingFile: String) async throws", "AppBootManager.startMinimuxer")
        stand_ins = r'''
import Foundation

func debugLog(_ message: @autoclosure () -> String) {}

/// What this run plays: "relay", WireGuard's tunnel up and its relay slow to
/// start; "localDevVPN", no relay; "neverLoads", a pairing file minimuxer
/// never reads; "other", an error that is not a start's.
let scenario = CommandLine.arguments.dropFirst().first ?? "relay"
let tunnelUp = scenario == "relay" || scenario == "neverLoads"

enum PairingProtocol { case rppairing, lockdown, unknown }

enum MinimuxerError: Error, CustomStringConvertible {
    case noDevice(String), noConnection(String), notReachable(String), noVPN(String), invalidVPN(String)
    case invalidPairing(protocol: PairingProtocol, reason: String)
    case notStarted(String), pairingNotLoaded(String), connectionModeNotConfigured(String), muxerNotListening(String)
    var description: String { "one of minimuxer's errors" }
}

enum OperationError: Error {
    case noDevice(reason: String), noConnection(reason: String), notReachable(reason: String)
    case noVPN(reason: String), invalidVPN(reason: String), invalidPairingFile(reason: String)
    case minimuxerNotStarted(reason: String), pairingNotComplete(reason: String), invalidParameters(String)
}

extension UserDefaults {
    var enableEMPforWireguard: Bool { false }
}

final class CellularRefreshManager: Sendable {
    static let shared = CellularRefreshManager()
    var isEnabled: Bool { false }
}

/// Minimuxer as SideStore asks whether it is ready: it has read no pairing
/// file until the boot starts it.
final class Core: @unchecked Sendable {
    private let lock = NSLock()
    private var loaded = false
    func load() { lock.lock(); loaded = true; lock.unlock() }
    var isLoaded: Bool { lock.lock(); defer { lock.unlock() }; return loaded }
    func isReady(withNetworkCheck: Bool) async -> Result<Bool, MinimuxerError> {
        guard isLoaded else { return .failure(.pairingNotLoaded("No valid pairing file has been loaded")) }
        if scenario == "other" { return .failure(.noVPN("No utun interface detected")) }
        return .success(true)
    }
}

struct Minimuxer: Sendable { let core = Core() }
let minimuxer = Minimuxer()

/// SideStore's retry on another RemotePairing port, which none of these
/// errors asks for.
func withRemotePairingRetry<T>(_ operation: () async throws -> T) async throws -> T {
    try await operation()
}

/// WireGuard's relay, whose start waits for the tunnel to answer.
func startEMProxy() async throws {
    try await Task.sleep(nanoseconds: 600_000_000)
}

/// The boot's start of minimuxer: its steps before the gateway reads the
/// pairing file.
func minimuxerStart(_ pairingFile: String, preferred: PairingProtocol?) async throws {
    try await Task.sleep(nanoseconds: 150_000_000)
    if scenario != "neverLoads" { minimuxer.core.load() }
}

func fetchUDID(forceLive: Bool = false) async throws -> String { "00008150-000000000000001E" }

final class PairingFileManager: Sendable {
    static let shared = PairingFileManager()
    var preferredProtocol: PairingProtocol? { nil }
    func fetchPairingFile() -> String? { "pairing" }
}

final class AppBootManager: @unchecked Sendable {
    static let shared = AppBootManager()
    var needsPairingPrompt = false

    func startMinimuxer(pairingFile: String) async throws {
''' + boot + r'''
    }
}

/// The readiness check PipelineRunner.perform makes before any pipeline.
func pipelineCheck() async throws {
''' + readiness_check(self.runner) + r'''
}
'''
        checks = r'''
import Foundation

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what)")
        exit(1)
    }
}

/// How the pipeline's check ended, and how long it took.
func runCheck() async -> (failure: Error?, seconds: TimeInterval) {
    let started = Date()
    do {
        try await pipelineCheck()
        return (nil, Date().timeIntervalSince(started))
    } catch {
        return (error, Date().timeIntervalSince(started))
    }
}

// SideStore launches for an action: its boot starts minimuxer, after
// WireGuard's relay when that tunnel is up.
let boot = Task { try? await AppBootManager.shared.startMinimuxer(pairingFile: "pairing") }

switch scenario {
case "relay", "localDevVPN":
    // The action comes as the boot starts minimuxer, before it has.
    try await Task.sleep(nanoseconds: 100_000_000)
    let (failure, _) = await runCheck()
    expect(failure == nil, "the action that came as SideStore started (\(scenario)) failed: \(String(describing: failure))")
    expect(minimuxer.core.isLoaded, "the check went on before minimuxer had read the pairing file")
case "neverLoads":
    let (failure, waited) = await runCheck()
    if case .pairingNotComplete? = failure as? OperationError {} else {
        expect(false, "a pairing file minimuxer never reads ends the check with pairingNotComplete, not \(String(describing: failure))")
    }
    expect(waited >= 1.5, "the check gave up after \(waited) s, before its limit")
    expect(waited < 4, "the check went on \(waited) s, past its limit")
case "other":
    // Minimuxer has started; it answers an error that is not a start's.
    try await Task.sleep(nanoseconds: 400_000_000)
    let (failure, waited) = await runCheck()
    if case .noVPN? = failure as? OperationError {} else {
        expect(false, "the check ends with minimuxer's error, not \(String(describing: failure))")
    }
    expect(waited < 0.4, "an error that is not a start's waited \(waited) s")
default:
    expect(false, "no scenario \(scenario)")
}
_ = await boot.value
print("Start checks passed: \(scenario)")
'''
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            files = {
                "CartoucheWireGuard.swift": relay,
                "CartoucheDeviceCheck.swift": check,
                "Readiness.swift": "import Foundation\n\n" + functions + "\n",
                "StandIns.swift": stand_ins,
                "main.swift": checks,
            }
            for name, text in files.items():
                (folder / name).write_text(text, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "StartChecks", *(str(folder / name) for name in files),
                "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            for scenario in ("relay", "localDevVPN", "neverLoads", "other"):
                with self.subTest(scenario=scenario):
                    ran = subprocess.run([str(folder / "checks"), scenario], capture_output=True, text=True, timeout=60)
                    self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
                    self.assertIn(f"Start checks passed: {scenario}", ran.stdout)


if __name__ == "__main__":
    unittest.main()
