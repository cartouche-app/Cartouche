"""Checks that each action of the built-in SideStore waits for minimuxer
while SideStore starts it (app/patches/sidestore/0030), and for WireGuard's
tunnel until it answers through its relay (sidestore/0032).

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

That new SideStore has a new relay, and WireGuard goes on with the session it
had with the one before: it asks for another only once nothing has answered
for 15 seconds, or once that session is two minutes old, and SideStore waits
ten seconds. Minimuxer then looks for this iPhone through the tunnel only when
the network changes, and keeps what it found: the action failed,
OperationError.noDevice (reason `noPeer`), and so did each one after it in
that SideStore, even once the tunnel answered. From 10 to 23 December 2026, 54
of the 223 sign-ins and 26 of the 133 renewals tried with the relay ended so.

- every pipeline's readiness check waits, as the sign-in's does, while
  minimuxer only says that it is still starting, for a time that outlasts
  the relay's start and leaves the renewal within SideStore's own limit;
- with WireGuard's tunnel up, a check that does not find this iPhone has
  minimuxer look for it again, for a time that outlasts WireGuard's own wait,
  and that the renewal's limit leaves it;
- the race itself, built and run with Swift where there is one: SideStore's
  relay start (CartoucheWireGuard), its readiness check (isMinimuxerReady,
  ensureMinimuxerReady), its boot's start of minimuxer, relay first
  (AppBootManager.startMinimuxer), and the check PipelineRunner makes, as
  the patches leave them, with stand-ins for minimuxer, its relay and the
  tunnel: an action that comes while the relay starts, or before minimuxer has
  read the pairing file, no longer fails; one whose pairing file minimuxer
  never reads ends at the limit; any other error ends the check at once;
- in the same program, an action whose tunnel answers only after the relay's
  start gave up waiting for it, one whose tunnel came up after SideStore
  launched, and one that comes after an action that failed, once the tunnel
  answers, no longer fail; a tunnel that never answers ends the check at its
  limit, sooner without a relay, and at once when it is LocalDevVPN's.

SideStore's sources are read as app/scripts/prepare.sh leaves them, every
patch applied. Needs the SideStore submodule, with minimuxer.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from test_sidestore_outcome import block, minimuxer_sources, patched

CHECK = "SideStore/Intents/CartoucheDeviceCheck.swift"
RUNNER = "SideStore/Core/Operations/PipelineRunner.swift"
WRAPPER = "SideStore/Core/DeviceApi/MinimuxerWrapper.swift"
WIREGUARD = "SideStore/Core/DeviceApi/CartoucheWireGuard.swift"
BOOT = "SideStore/AppBootManager.swift"
REFRESH = "AltStore/Intents/App Intents/RefreshAllAppsIntent.swift"
CONSTANTS = "SideStore/AppConstants.swift"

# What each run of the race plays; the Swift program says what each expects.
SCENARIOS = ("relay", "localDevVPN", "neverLoads", "other",
             "answersLate", "answersAfter", "tunnelAfter", "relayFails", "localDevVPNSilent")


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
        # Refresh All Apps asks to go on in the foreground after this long,
        # and after what WireGuard's tunnel may take to answer when it is up.
        refresh = seconds(patched(REFRESH), r"let deadline: ContinuousClock\.Instant = \.now \+ \.seconds\((\d+) \+ "
                          r"\(CartoucheWireGuard\.tunnelIsUp \? CartoucheWireGuard\.answerTimeout : 0\)\)",
                          "Refresh All Apps' deadline")
        self.assertLess(limit, refresh)

    def test_the_check_outlasts_wireguards_wait_for_a_new_session(self):
        # WireGuard asks for a new session once nothing has answered it for
        # its KEEPALIVE_TIMEOUT and its REKEY_TIMEOUT, and up to a third of a
        # second more, which it draws (wireguard-go's RekeyTimeoutJitterMaxMs).
        session = 10 + 5 + 0.334
        # SideStore then finds this iPhone at the next look: the pause between
        # two, a probe, the service's port looked for again, and another probe.
        sources = minimuxer_sources()
        probe = seconds(sources["Common/MinimuxerConstants.swift"], r"defaultTCPProbeTimeoutMs: Int = (\d+)",
                        "MinimuxerConstants.defaultTCPProbeTimeoutMs") / 1000
        lookup = seconds(patched(CONSTANTS), r"defaultDiscoveryTimeout: TimeInterval = ([\d.]+)", "AppConstants.Bonjour.defaultDiscoveryTimeout")
        look = block(self.check, "private static func lookAgain() async throws", "CartoucheDeviceCheck.lookAgain")
        pause = seconds(look, r"Task\.sleep\(nanoseconds: ([\d_]+)\)", "the pause between two looks") / 1_000_000_000
        answer = seconds(patched(WIREGUARD), r"static let answerTimeout: TimeInterval = ([\d.]+)", "CartoucheWireGuard.answerTimeout")
        self.assertGreater(answer, session + pause + probe + lookup + probe)
        # Once the tunnel answers, one whole look is enough.
        least = seconds(self.check, r"static let lookTimeout: TimeInterval = ([\d.]+)", "CartoucheDeviceCheck.lookTimeout")
        self.assertGreater(least, probe + lookup + probe)

    def test_minimuxer_looks_for_this_iphone_only_when_it_is_asked_to(self):
        # Whether it is ready goes by the address it found the last time it
        # looked: the check has it look, as its own network monitor does.
        sources = minimuxer_sources()
        ready = block(sources["Sources/MinimuxerImpl.swift"], "func isReady(withNetworkCheck: Bool, withDDIMountCheck: Bool)",
                      "MinimuxerImpl.isReady")
        self.assertIn("deviceIp = try await self.endpoint.ip()", ready)
        self.assertNotIn("refreshEndpoint", ready)
        network = block(sources["Sources/MinimuxerApi.swift"], "public protocol NetworkObserverAPI", "NetworkObserverAPI")
        self.assertIn("func refreshEndpoint() async", network)
        look = block(self.check, "private static func lookAgain() async throws", "CartoucheDeviceCheck.lookAgain")
        self.assertIn("await minimuxer.network.refreshEndpoint()", look)

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_an_action_waits_for_minimuxer_to_start_and_for_the_tunnel_to_answer(self):
        wrapper = patched(WRAPPER)
        # Public in SideStore, where minimuxer's types are; internal here.
        functions = "\n\n".join([
            declaration(wrapper, "public func isMinimuxerReady()", "isMinimuxerReady"),
            declaration(wrapper, "public func ensureMinimuxerReady()", "ensureMinimuxerReady"),
            declaration(wrapper, "extension MinimuxerError", "MinimuxerError.asOperationError"),
        ]).replace("public func ", "func ")
        wireguard = patched(WIREGUARD)
        relay = wireguard.replace("self.tunnelIsUp(self.interfaces())", "Tunnel.shared.isWireGuards")
        self.assertNotEqual(relay, wireguard, "CartoucheWireGuard.tunnelIsUp not found")
        # Seconds here, for the runs in which minimuxer never reads the
        # pairing file or never finds this iPhone; the limits themselves are
        # checked above.
        check = self.check.replace("import Minimuxer\n", "")
        for name, limit in (("startTimeout", 2), ("lookTimeout", 0.6)):
            check, found = re.subn(rf"static let {name}: TimeInterval = [\d.]+", f"static let {name}: TimeInterval = {limit}", check)
            self.assertEqual(found, 1, f"CartoucheDeviceCheck.{name} not found")
        relay, found = re.subn(r"static let answerTimeout: TimeInterval = [\d.]+", "static let answerTimeout: TimeInterval = 4", relay)
        self.assertEqual(found, 1, "CartoucheWireGuard.answerTimeout not found")
        boot = block(patched(BOOT), "func startMinimuxer(pairingFile: String) async throws", "AppBootManager.startMinimuxer")
        stand_ins = r'''
import Foundation

func debugLog(_ message: @autoclosure () -> String) {}

/// What this run plays, as SideStore launches for an action:
/// - "relay": WireGuard's tunnel, whose relay is slow to start;
/// - "localDevVPN": LocalDevVPN's tunnel, no relay;
/// - "neverLoads": a pairing file minimuxer never reads;
/// - "other": an error that is neither a start's nor the tunnel's;
/// - "answersLate": WireGuard's tunnel, which answers once the relay's start
///   has given up waiting for it;
/// - "answersAfter": the same, which answers once the action has too;
/// - "tunnelAfter": WireGuard's tunnel, which comes up only then;
/// - "relayFails": WireGuard's tunnel, whose relay does not start;
/// - "localDevVPNSilent": LocalDevVPN's tunnel, which does not answer.
let scenario = CommandLine.arguments.dropFirst().first ?? "relay"

/// The tunnel this iPhone answers through.
final class Tunnel: @unchecked Sendable {
    static let shared = Tunnel()
    private let lock = NSLock()
    private var up = scenario != "tunnelAfter"
    /// When this iPhone answers through it: nil, never.
    private var answersAt: Date? = scenario == "localDevVPN" ? .distantPast : nil

    var isUp: Bool { lock.lock(); defer { lock.unlock() }; return up }
    var isWireGuards: Bool { isUp && !["localDevVPN", "localDevVPNSilent", "other"].contains(scenario) }
    var answers: Bool { lock.lock(); defer { lock.unlock() }; return up && Date() >= answersAt ?? .distantFuture }
    func comesUp() { lock.lock(); up = true; lock.unlock() }
    func answers(in seconds: TimeInterval) { lock.lock(); answersAt = Date().addingTimeInterval(seconds); lock.unlock() }
}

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
/// file until the boot starts it, and knows this iPhone's address only from
/// the last time it looked for it.
final class Core: @unchecked Sendable {
    private let lock = NSLock()
    private var loaded = false
    private var found = false
    private var count = 0
    func load() { lock.lock(); loaded = true; lock.unlock() }
    var isLoaded: Bool { lock.lock(); defer { lock.unlock() }; return loaded }
    var isFound: Bool { lock.lock(); defer { lock.unlock() }; return found }
    var looks: Int { lock.lock(); defer { lock.unlock() }; return count }
    func look() async {
        try? await Task.sleep(nanoseconds: 20_000_000)
        let answers = Tunnel.shared.answers
        lock.lock()
        found = answers
        count += 1
        lock.unlock()
    }
    func isReady(withNetworkCheck: Bool) async -> Result<Bool, MinimuxerError> {
        guard isLoaded else { return .failure(.pairingNotLoaded("No valid pairing file has been loaded")) }
        if scenario == "other" || !Tunnel.shared.isUp { return .failure(.noVPN("No utun interface detected")) }
        guard isFound else { return .failure(.noDevice("tunnel peer IP is not yet reachable")) }
        return .success(true)
    }
}

/// Minimuxer's look for this iPhone, as SideStore starts, when the network
/// changes, or as it is asked to.
struct Network: Sendable { func refreshEndpoint() async { await minimuxer.core.look() } }

struct Minimuxer: Sendable { let core = Core(); let network = Network() }
let minimuxer = Minimuxer()

/// SideStore's retry on another RemotePairing port, which none of these
/// errors asks for.
func withRemotePairingRetry<T>(_ operation: () async throws -> T) async throws -> T {
    try await operation()
}

/// WireGuard's relay, whose start waits for the tunnel to answer, a second
/// at most here.
func startEMProxy() async throws {
    await minimuxer.core.look()
    switch scenario {
    case "relay": Tunnel.shared.answers(in: 0.6)
    case "answersLate": Tunnel.shared.answers(in: 2)
    case "tunnelAfter": Tunnel.shared.answers(in: 0)
    case "relayFails": throw CocoaError(.featureUnsupported)
    default: break
    }
    let deadline = Date().addingTimeInterval(1)
    while !Tunnel.shared.answers && Date() < deadline { try await Task.sleep(nanoseconds: 50_000_000) }
}

/// The boot's start of minimuxer: it looks for this iPhone, then its steps
/// before the gateway reads the pairing file.
func minimuxerStart(_ pairingFile: String, preferred: PairingProtocol?) async throws {
    await minimuxer.core.look()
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

func expectNoDevice(_ failure: Error?, _ what: String) {
    if case .noDevice? = failure as? OperationError { return }
    expect(false, "\(what) ends the check with noDevice, not \(String(describing: failure))")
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
case "answersLate":
    let (failure, _) = await runCheck()
    expect(failure == nil, "the action whose tunnel answered after the relay's start failed: \(String(describing: failure))")
case "answersAfter":
    let (failure, waited) = await runCheck()
    expectNoDevice(failure, "a tunnel that does not answer")
    expect(waited >= 3.5, "the check gave up after \(waited) s, while WireGuard's tunnel might still answer")
    expect(waited < 8, "the check went on \(waited) s, past its limit")
    // The same SideStore's next action, once the tunnel answers.
    Tunnel.shared.answers(in: 0)
    let (next, _) = await runCheck()
    expect(next == nil, "the action that came once the tunnel answered failed: \(String(describing: next))")
case "tunnelAfter":
    _ = await boot.value
    let (failure, waited) = await runCheck()
    if case .noVPN? = failure as? OperationError {} else {
        expect(false, "without a tunnel the check ends with noVPN, not \(String(describing: failure))")
    }
    expect(waited < 0.4, "without a tunnel the check waited \(waited) s")
    // The network changes as the tunnel comes up: minimuxer looks, before
    // the relay, which the next action starts, runs.
    Tunnel.shared.comesUp()
    await minimuxer.network.refreshEndpoint()
    let (next, _) = await runCheck()
    expect(next == nil, "the action that came once the tunnel was up failed: \(String(describing: next))")
case "relayFails", "localDevVPNSilent":
    _ = await boot.value
    let looks = minimuxer.core.looks
    let (failure, waited) = await runCheck()
    expectNoDevice(failure, "a tunnel that does not answer")
    if scenario == "relayFails" {
        expect(minimuxer.core.looks > looks, "the check did not look for this iPhone again")
        expect(waited < 3, "without a relay the check went on \(waited) s")
    } else {
        expect(minimuxer.core.looks == looks, "the check looked for this iPhone again with LocalDevVPN's tunnel")
        expect(waited < 0.4, "with LocalDevVPN's tunnel the check waited \(waited) s")
    }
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
            # All at once: each mostly waits.
            with ThreadPoolExecutor(len(SCENARIOS)) as pool:
                runs = list(pool.map(lambda scenario: subprocess.run(
                    [str(folder / "checks"), scenario], capture_output=True, text=True, timeout=60), SCENARIOS))
            for scenario, ran in zip(SCENARIOS, runs):
                with self.subTest(scenario=scenario):
                    self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
                    self.assertIn(f"Start checks passed: {scenario}", ran.stdout)


if __name__ == "__main__":
    unittest.main()
