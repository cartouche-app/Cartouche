"""Checks WireGuard in LocalDevVPN's place (decision 224). LocalDevVPN left
the App Store on 9 December 2026: a player who does not have it reaches this
iPhone through WireGuard, from the App Store, with the built-in SideStore's
own tunnel, SideStore.conf, which Cartouche hands to WireGuard, and the
relay minimuxer carries, EMProxy, which the built-in SideStore now starts
whenever that tunnel is up (app/patches/sidestore/0028):

- SideStore.conf gives this iPhone the address Cartouche and the patch tell
  WireGuard's tunnel by (CartoucheTunnelApp.wireGuardAddress,
  CartoucheWireGuard.address), in 10.7.0.0/16, which Cartouche
  (CartoucheVPN.hasTunnel) and Refresh All Apps (CartoucheTunnelWait) count
  as a tunnel up; its peer is the address SideStore reaches this iPhone at,
  and its endpoint the address the relay answers at;
- the built-in SideStore carries SideStore.conf where Cartouche reads it,
  in Frameworks/SideStoreApp.framework (app/scripts/package.sh);
- SideStore starts the relay as it launches when the tunnel is up, its
  setting on or not, without stopping its launch when the relay does not
  start, and before the readiness check every action makes, for a tunnel
  that came up after;
- the outcome Cartouche reads says what became of the relay, in the words
  Cartouche reads (launcher/Sources/CartoucheFailure.swift);
- the start itself, built and run with Swift where there is one: once a
  process, a caller that comes while it starts waits for that start, and a
  relay that did not start is tried again after its spacing, not before; the
  tunnel may still be about to answer for a time after a start, not after a
  relay that did not start (sidestore/0032).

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

from test_sidestore_outcome import ROOT, SIDESTORE, block, minimuxer_sources, patched

WIREGUARD = "SideStore/Core/DeviceApi/CartoucheWireGuard.swift"
BOOT = "SideStore/AppBootManager.swift"
WRAPPER = "SideStore/Core/DeviceApi/MinimuxerWrapper.swift"
OUTCOME = "SideStore/Intents/CartoucheOutcome.swift"
CONSTANTS = "SideStore/AppConstants.swift"
CONNECTION = "SideStore/Views/Settings/Advanced/Connection/ConnectionConfig.swift"
LAUNCHER = ROOT / "launcher"


def configuration() -> dict:
    """SideStore.conf's settings, by their section and name, but its keys,
    which nothing here reads."""
    path = SIDESTORE / "SideStore.conf"
    if not path.exists():
        raise AssertionError("app/SideStore/SideStore.conf is missing: run git submodule update --init --recursive")
    found, section = {}, None
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
        elif section and "=" in line:
            name, value = (part.strip() for part in line.split("=", 1))
            if not name.endswith("Key"):
                found[(section, name)] = value
    return found


def constant(text: str, pattern: str, what: str) -> str:
    found = re.search(pattern, text)
    if not found:
        raise AssertionError(f"{what} not found")
    return found.group(1)


class SideStoreWireGuardTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.wireguard = patched(WIREGUARD)
        cls.configuration = configuration()
        cls.minimuxer = minimuxer_sources()

    def test_the_tunnel_is_the_one_cartouche_tells_apart(self):
        address, prefix = self.configuration[("Interface", "Address")].split("/")
        self.assertEqual(prefix, "24")
        vpn = (LAUNCHER / "Sources" / "CartoucheVPN.swift").read_text(encoding="utf-8")
        self.assertEqual(address, constant(vpn, r'static let wireGuardAddress = "([^"]+)"', "CartoucheTunnelApp.wireGuardAddress"))
        self.assertEqual(address, constant(self.wireguard, r'static let address = "([^"]+)"', "CartoucheWireGuard.address"))
        # In 10.7.0.0/16, where Cartouche and Refresh All Apps look for a
        # tunnel, LocalDevVPN's as WireGuard's.
        self.assertTrue(address.startswith("10.7."), address)
        self.assertIn('$0.address.hasPrefix("10.7.")', vpn)
        wait = (LAUNCHER / "SideStoreSupport" / "CartoucheTunnelWait.swift").read_text(encoding="utf-8")
        self.assertIn('text.hasPrefix("10.7.")', wait)
        # Both tell it by a tunnel's interface, as LocalDevVPN's.
        self.assertIn('$0.name.lowercased().hasPrefix("utun") && $0.address == wireGuardAddress', vpn)
        self.assertIn('$0.name.lowercased().hasPrefix("utun") && $0.address == self.address', self.wireguard)

    def test_its_peer_is_this_iphone_and_its_endpoint_the_relay(self):
        constants = patched(CONSTANTS)
        peer = constant(constants, r'defaultRemoteServerIP\s*=\s*"([^"]+)"', "AppConstants.Connection.defaultRemoteServerIP")
        self.assertEqual(self.configuration[("Peer", "AllowedIPs")], f"{peer}/32")
        address = self.configuration[("Interface", "Address")].split("/")[0]
        self.assertEqual(address.rsplit(".", 1)[0], peer.rsplit(".", 1)[0], "this iPhone and its peer in one /24")
        # The relay answers where WireGuard sends: SideStore's connection
        # settings, which Cartouche's player never changes, default to
        # AppConstants.Proxy, minimuxer's EMProxy address.
        connection = patched(CONNECTION)
        self.assertIn("defaultWireGuardServerHost: String { AppConstants.Proxy.address }", connection)
        self.assertIn("defaultWireGuardServerPort: UInt16 { AppConstants.Proxy.defaultPort }", connection)
        self.assertIn("address             = MinimuxerConstants.empServerHost", constants)
        self.assertIn("defaultPort: UInt16 = MinimuxerConstants.empServerPort", constants)
        common = self.minimuxer["Common/MinimuxerConstants.swift"]
        host = constant(common, r'empServerHost = "([^"]+)"', "MinimuxerConstants.empServerHost")
        port = constant(common, r"empServerPort: UInt16 = (\d+)", "MinimuxerConstants.empServerPort")
        self.assertEqual(self.configuration[("Peer", "Endpoint")], f"{host}:{port}")

    def test_the_app_carries_the_tunnel_where_cartouche_reads_it(self):
        project = (SIDESTORE / "AltStore.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        phases = re.findall(r"(\w{24}) /\* Resources \*/ = \{\s*isa = PBXResourcesBuildPhase;(.*?)\};", project, re.S)
        carrying = [phase for phase, body in phases if "SideStore.conf in Resources" in body]
        self.assertEqual(len(carrying), 1, "SideStore.conf is not among one target's resources")
        target = re.search(r"/\* (\w+) \*/ = \{\s*isa = PBXNativeTarget;[^}]*?buildPhases = \([^)]*" + carrying[0], project)
        self.assertIsNotNone(target)
        self.assertEqual(target.group(1), "SideStore", "SideStore.conf is not among the SideStore app's resources")
        package = (ROOT / "app" / "scripts" / "package.sh").read_text(encoding="utf-8")
        self.assertIn('mv "$STAGE/sidestore/Payload/SideStore.app" "$FW/SideStoreApp.framework"', package)
        self.assertNotRegex(package, r"rm [^\n]*\$SS/[^\n]*\.conf")
        launcher = (LAUNCHER / "Sources" / "CartoucheWireGuard.swift").read_text(encoding="utf-8")
        self.assertIn('appendingPathComponent("SideStoreApp.framework/SideStore.conf")', launcher)
        # Cartouche hands that file over as it is: its keys stay in
        # SideStore's, never in Cartouche's own sources.
        for path in sorted((LAUNCHER / "Sources").glob("*.swift")):
            with self.subTest(path=path.name):
                self.assertNotRegex(path.read_text(encoding="utf-8"), r"\bPrivateKey\s*=")

    def test_sidestore_starts_the_relay_whenever_the_tunnel_is_up(self):
        start = block(patched(BOOT), "func startMinimuxer(", "AppBootManager.startMinimuxer")
        self.assertIn("if UserDefaults.standard.enableEMPforWireguard || CartoucheWireGuard.tunnelIsUp {", start)
        self.assertIn("await CartoucheWireGuard.startRelay()", start)
        # A relay that does not start no longer stops SideStore's launch.
        self.assertNotIn("startEMProxy(", start)
        ready = block(patched(WRAPPER), "public func isMinimuxerReady()", "isMinimuxerReady")
        relay = ready.find("await CartoucheWireGuard.startRelay()")
        self.assertGreaterEqual(relay, 0, "the readiness check does not start the relay")
        self.assertLess(relay, ready.find("minimuxer.core.isReady("), "the relay starts after the check")
        self.assertIn("if CartoucheWireGuard.tunnelIsUp {", ready)
        # Every action's check goes through it.
        ensure = block(patched(WRAPPER), "public func ensureMinimuxerReady()", "ensureMinimuxerReady")
        self.assertIn("await isMinimuxerReady()", ensure)
        # The relay is SideStore's own, as its setting starts it.
        self.assertIn("= { try await startEMProxy() }", self.wireguard)

    def test_the_outcome_says_what_became_of_the_relay(self):
        outcome = patched(OUTCOME)
        save = block(outcome, "func save(", "CartoucheOutcome.save")
        self.assertIn('outcome["relay"] = relay.rawValue', save)
        self.assertIn("if let relay = CartoucheWireGuard.state", save)
        states = re.findall(r"^\s*case (\w+)$", block(self.wireguard, "enum State: String", "CartoucheWireGuard.State"), re.M)
        self.assertEqual(states, ["on", "failed"])
        # Cartouche reads it as a name, which it keeps for its measurements.
        failure = (LAUNCHER / "Sources" / "CartoucheFailure.swift").read_text(encoding="utf-8")
        self.assertRegex(failure, r"for key in \[Written\.Key\.codeMode,[^\]]*\.relay\]")

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_relay_starts_once_and_again_after_its_spacing(self):
        source = self.wireguard
        for name, limit in (("retrySpacing", 0.5), ("answerTimeout", 1)):
            source, found = re.subn(rf"static let {name}: TimeInterval = [\d.]+", f"static let {name}: TimeInterval = {limit}", source)
            self.assertEqual(found, 1, f"CartoucheWireGuard.{name} not found")
        stand_ins = r'''
import Foundation

func debugLog(_ message: @autoclosure () -> String) {}

/// SideStore's own start, which the checks never reach: each passes its own.
func startEMProxy() async throws { fatalError("startEMProxy") }
'''
        checks = r'''
import Foundation

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what)")
        exit(1)
    }
}

final class Starts: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var failing = false
    var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    func start() async throws {
        lock.lock()
        count += 1
        let failing = self.failing
        lock.unlock()
        try await Task.sleep(nanoseconds: 100_000_000)
        if failing { throw CocoaError(.featureUnsupported) }
    }
}

// The tunnel, by its interface and address.
expect(CartoucheWireGuard.tunnelIsUp([(name: "utun5", address: "10.7.0.10")]), "WireGuard's tunnel")
expect(!CartoucheWireGuard.tunnelIsUp([(name: "utun4", address: "10.7.1.1")]), "LocalDevVPN's tunnel is not WireGuard's")
expect(!CartoucheWireGuard.tunnelIsUp([(name: "utun4", address: "10.7.0.0")]), "LocalDevVPN's before its 1.2")
expect(!CartoucheWireGuard.tunnelIsUp([(name: "en0", address: "10.7.0.10")]), "the address on another interface")
expect(!CartoucheWireGuard.tunnelIsUp([]), "no interface")
_ = CartoucheWireGuard.interfaces()

let starts = Starts()
let failing = CommandLine.arguments.contains("failing")
starts.failing = failing
expect(CartoucheWireGuard.state == nil, "nothing before it is asked for")
expect(!CartoucheWireGuard.mayStillAnswer, "no answer to wait for without a relay")

// Five callers at once: one start, which each waits for.
await withTaskGroup(of: Void.self) { group in
    for _ in 0..<5 {
        group.addTask { await CartoucheWireGuard.startRelay { try await starts.start() } }
    }
}
expect(starts.value == 1, "one start for five callers, not \(starts.value)")

if !failing {
    expect(CartoucheWireGuard.state == .on, "the relay is on")
    expect(CartoucheWireGuard.mayStillAnswer, "the tunnel may still answer a relay that has just started")
    await CartoucheWireGuard.startRelay { try await starts.start() }
    expect(starts.value == 1, "a relay that runs is not started again")
    try await Task.sleep(nanoseconds: 1_000_000_000)
    expect(!CartoucheWireGuard.mayStillAnswer, "the tunnel has had its time to answer")
} else {
    expect(CartoucheWireGuard.state == .failed, "the relay failed")
    expect(!CartoucheWireGuard.mayStillAnswer, "no answer to wait for from a relay that did not start")
    // At once: not again.
    await CartoucheWireGuard.startRelay { try await starts.start() }
    expect(starts.value == 1, "a relay that failed is not tried again before its spacing")
    // After its spacing: again, and on.
    try await Task.sleep(nanoseconds: 700_000_000)
    starts.failing = false
    await CartoucheWireGuard.startRelay { try await starts.start() }
    expect(starts.value == 2, "a relay that failed is tried again after its spacing")
    expect(CartoucheWireGuard.state == .on, "the relay is on once it starts")
    expect(CartoucheWireGuard.mayStillAnswer, "the time the tunnel has to answer counts from the start that worked")
}
print("Relay checks passed")
'''
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            (folder / "CartoucheWireGuard.swift").write_text(source, encoding="utf-8")
            (folder / "StandIns.swift").write_text(stand_ins, encoding="utf-8")
            (folder / "main.swift").write_text(checks, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "RelayChecks", str(folder / "CartoucheWireGuard.swift"), str(folder / "StandIns.swift"),
                str(folder / "main.swift"), "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            for run in ([], ["failing"]):
                with self.subTest(run=run or "starts"):
                    ran = subprocess.run([str(folder / "checks"), *run], capture_output=True, text=True, timeout=60)
                    self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
                    self.assertIn("Relay checks passed", ran.stdout)


if __name__ == "__main__":
    unittest.main()
