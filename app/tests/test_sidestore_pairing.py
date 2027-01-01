"""Checks that a pairing file put in place in Cartouche after the first one is
the one the built-in SideStore reads (app/patches/sidestore/0023):

- the Cartouche Installer and Cartouche's setup put a pairing file where
  SideStore reads it, under its legacy name, and Cartouche counts the files
  SideStore keeps under its own names;
- SideStore takes a file put in place under the legacy name before it reads
  any pairing file, for the boot of minimuxer, the sign-in's check of this
  iPhone and every other read, and as it starts;
- PairingFileManager itself, built and run with Swift where there is one:
  the first pairing file, a pairing file put in place again after SideStore
  moved the first one to its own names, one of the other kind, none, a file
  that is no pairing file, and one SideStore finds as it starts.

SideStore moves a file it finds under the legacy name to its own names at its
first launch (MaintenanceManager.migratePairingFiles), and since December
2026 as it starts (migratePairingFilesIfNeeded), but keeps a file of the kind
the new one does not hold; and a pairing file put in place again while it
runs was never read.

SideStore's sources are read as app/scripts/prepare.sh leaves them, every
patch applied. Needs the SideStore submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import block, patched

ROOT = Path(__file__).resolve().parents[2]
MANAGER = "SideStore/Core/Pairing/PairingFileManager.swift"
CONSTANTS = "SideStore/AppConstants.swift"
MAINTENANCE = "SideStore/MaintenanceManager.swift"
INSTALLER = ROOT / "installer" / "src-tauri" / "src" / "cartouche.rs"
SETUP = ROOT / "launcher" / "Sources" / "CartoucheSetup.swift"

# The methods of PairingFileManager the checks build, by how each one opens.
METHODS = (
    "nonisolated func pairingFileURL(for mode: PairingProtocol)",
    "nonisolated func fetchPairingFile(for mode: PairingProtocol)",
    "nonisolated func adoptPlacedPairingFile()",
    "nonisolated func fetchPairingFile(preferred: PairingProtocol? = nil)",
    "nonisolated func migratePairingFilesIfNeeded()",
    "nonisolated func parse(content: String, preferred: PairingProtocol? = nil)",
    "func savePairingFile(contents: String, preferred: PairingProtocol? = nil)",
)


def method(text: str, opening: str) -> str:
    """The declaration that starts with OPENING, with its whole body."""
    start = text.find(opening)
    if start < 0:
        raise AssertionError(f"PairingFileManager.{opening.split('func ')[1]} not found")
    body = block(text, opening, opening)
    end = text.index(body, start) + len(body)
    return text[start:end] + "}"


def pairing_names() -> dict:
    """SideStore's names of its pairing files, by their constant."""
    names = dict(re.findall(r'static let (\w+PairingFileName)\s*=\s*"([^"]+)"', patched(CONSTANTS)))
    if set(names) != {"lockdownPairingFileName", "remotePairingFileName", "legacyPairingFileName"}:
        raise AssertionError(f"AppConstants.Pairing names other pairing files: {sorted(names)}")
    return names


class SideStorePairingTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manager = patched(MANAGER)
        cls.names = pairing_names()

    def test_cartouche_and_the_installer_put_it_where_sidestore_reads_it(self):
        legacy = self.names["legacyPairingFileName"]
        placed = re.search(r'const PAIRING_PATH: &str = "([^"]+)";', INSTALLER.read_text(encoding="utf-8"))
        self.assertIsNotNone(placed, "the Installer no longer says where it puts the pairing file")
        self.assertEqual(placed.group(1), "SideStore/Documents/" + legacy)
        setup = SETUP.read_text(encoding="utf-8")
        self.assertIn(f'static let importName = "{legacy}"', setup)
        # Cartouche counts every name SideStore reads one under.
        listed = re.search(r"static let fileNames = \[([^\]]+)\]", setup)
        self.assertIsNotNone(listed)
        self.assertEqual(set(re.findall(r'"([^"]+)"', listed.group(1))), set(self.names.values()))

    def test_sidestore_moves_the_first_one_to_its_own_names_once(self):
        # What 0023 answers: should SideStore move the file again at each
        # launch, or read the legacy name first, it is no longer needed.
        maintenance = patched(MAINTENANCE)
        self.assertIn("await migratePairingFiles()", maintenance)
        moving = block(maintenance, "func migratePairingFiles()", "MaintenanceManager.migratePairingFiles")
        self.assertIn("!fileManager.fileExists(atPath: remoteURL.path)", moving)
        self.assertIn("try? fileManager.removeItem(at: legacyURL)", moving)

    def test_sidestore_takes_it_as_it_starts_as_every_read_does(self):
        # Since December 2026 SideStore also moves the file as it starts, but
        # keeps SideStore's file of the kind the new one does not hold.
        boot = patched("SideStore/AppBootManager.swift")
        self.assertLess(boot.index("PairingFileManager.shared.migratePairingFilesIfNeeded()"),
                        boot.index("guard let pf = PairingFileManager.shared.fetchPairingFile()"))
        moving = block(self.manager, "nonisolated func migratePairingFilesIfNeeded()",
                       "PairingFileManager.migratePairingFilesIfNeeded")
        first = [line.strip() for line in moving.splitlines() if line.strip() and not line.strip().startswith("//")][0]
        self.assertEqual(first, "adoptPlacedPairingFile()",
                         "migratePairingFilesIfNeeded must take a file put in place as fetchPairingFile does")

    def test_every_read_takes_a_file_put_in_place_first(self):
        reading = block(self.manager, "nonisolated func fetchPairingFile(preferred: PairingProtocol? = nil)",
                        "PairingFileManager.fetchPairingFile(preferred:)")
        self.assertTrue(reading.strip().startswith("adoptPlacedPairingFile()"),
                        "fetchPairingFile(preferred:) must take a file put in place before it reads one")
        # The boot, the sign-in's check (0019) and hasPairingFile (0005) read
        # through it.
        for name in ("SideStore/AppBootManager.swift", "SideStore/Intents/CartoucheDeviceCheck.swift"):
            self.assertIn("PairingFileManager.shared.fetchPairingFile()", patched(name), name)
        self.assertIn("if fetchPairingFile() != nil", block(self.manager, "nonisolated func hasPairingFile() -> Bool",
                                                            "PairingFileManager.hasPairingFile"))

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_a_pairing_file_put_in_place_again_is_the_one_read(self):
        methods = "\n\n".join("    " + method(self.manager, opening) for opening in METHODS)
        constants = "\n".join(f'        static let {name} = "{value}"' for name, value in sorted(self.names.items()))
        stubs = '''
import Foundation

public enum PairingProtocol: String, Sendable { case rppairing, lockdown, unknown }

public protocol PairingFile {
    var mode: PairingProtocol { get }
    var rawContent: String { get }
}
struct ParsedPairingFile: PairingFile {
    let mode: PairingProtocol
    let rawContent: String
}

enum PairingError: Error { case incomplete, ambiguous, invalid }

/// minimuxer's PairingFileParser (Common/PairingFile.swift), by the keys of
/// each kind: what it gives as the file's content holds those of its kind
/// alone, and it refuses a file with both without a preferred kind.
enum PairingFileParser {
    static let remoteKeys = ["private_key", "public_key", "identifier"]
    static let lockdownKeys = ["WiFiMACAddress", "SystemBUID", "RootPrivateKey", "HostPrivateKey", "HostID",
                               "RootCertificate", "UDID", "EscrowBag", "HostCertificate", "DeviceCertificate"]

    static func parse(content: String, preferred: PairingProtocol? = nil) throws -> any PairingFile {
        guard let data = content.data(using: .utf8),
              let plist = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
        else { throw PairingError.invalid }
        let remote = remoteKeys.allSatisfy { plist[$0] != nil }
        let lockdown = lockdownKeys.allSatisfy { plist[$0] != nil }
        func file(_ mode: PairingProtocol, _ keys: [String]) -> ParsedPairingFile {
            let kept = plist.filter { keys.contains($0.key) }
            let data = try! PropertyListSerialization.data(fromPropertyList: kept, format: .xml, options: 0)
            return ParsedPairingFile(mode: mode, rawContent: String(data: data, encoding: .utf8)!)
        }
        switch preferred {
        case .rppairing?:
            guard remote else { throw PairingError.incomplete }
            return file(.rppairing, remoteKeys)
        case .lockdown?:
            guard lockdown else { throw PairingError.incomplete }
            return file(.lockdown, lockdownKeys)
        case .unknown?:
            throw PairingError.invalid
        case nil:
            if remote && lockdown { throw PairingError.ambiguous }
            if remote { return file(.rppairing, remoteKeys) }
            if lockdown { return file(.lockdown, lockdownKeys) }
            throw PairingError.invalid
        }
    }
}

enum AppConstants {
    enum Pairing {
''' + constants + '''
    }
}

extension FileManager {
    var documentsDirectory: URL {
        URL(fileURLWithPath: ProcessInfo.processInfo.environment["PAIRING_DOCUMENTS"]!, isDirectory: true)
    }
}

func debugLog(_ message: @autoclosure () -> String) {}

extension UserDefaults {
    /// SideStore's, true from the first launch until a pairing file is saved.
    var isPairingReset: Bool {
        get { bool(forKey: "isPairingReset") }
        set { set(newValue, forKey: "isPairingReset") }
    }
}

final class PairingFileManager: NSObject {
    static let shared = PairingFileManager()
    nonisolated(unsafe) static var preferred: PairingProtocol?
    nonisolated(unsafe) static var persisted: PairingProtocol?

    var preferredProtocol: PairingProtocol? {
        get { Self.preferred }
        set { Self.preferred = newValue }
    }

    var persistedActiveProtocol: PairingProtocol? {
        get { Self.persisted }
        set { Self.persisted = newValue }
    }

''' + methods + '''
}
'''
        checks = r'''
import Foundation

func plist(_ values: [String: String]) -> String {
    String(data: try! PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0), encoding: .utf8)!
}

func remote(_ by: String) -> [String: String] {
    ["private_key": by, "public_key": by, "identifier": by]
}

func lockdown(_ by: String) -> [String: String] {
    Dictionary(uniqueKeysWithValues: PairingFileParser.lockdownKeys.map { ($0, by) })
}

func both(_ by: String) -> [String: String] {
    remote(by).merging(lockdown(by)) { first, _ in first }
}

let documents = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PAIRING_DOCUMENTS"]!, isDirectory: true)
let manager = PairingFileManager.shared

func url(_ mode: PairingProtocol) -> URL {
    // .unknown: the legacy name, where Cartouche and the Installer put it.
    mode == .unknown ? documents.appendingPathComponent(AppConstants.Pairing.legacyPairingFileName) : manager.pairingFileURL(for: mode)
}

func put(_ mode: PairingProtocol, _ values: [String: String]?) {
    try? FileManager.default.removeItem(at: url(mode))
    if let values { try! plist(values).write(to: url(mode), atomically: true, encoding: .utf8) }
}

func put(_ mode: PairingProtocol, text: String) {
    try! text.write(to: url(mode), atomically: true, encoding: .utf8)
}

func held(_ mode: PairingProtocol) -> String? {
    try? String(contentsOf: url(mode), encoding: .utf8)
}

/// The values of a pairing file as read, by key.
func values(_ read: String?) -> [String: String] {
    guard let data = read?.data(using: .utf8),
          let plist = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: String]
    else { return [:] }
    return plist
}

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what)")
        exit(1)
    }
}

/// What minimuxer starts with: it takes a pairing file without a preferred
/// kind, and refuses one that holds both.
func minimuxerReads(_ read: String?) -> Bool {
    guard let read else { return false }
    return (try? PairingFileParser.parse(content: read, preferred: nil)) != nil
}

func start(_ rp: [String: String]?, _ ld: [String: String]?, placed: [String: String]?, reset: Bool = false) {
    put(.rppairing, rp)
    put(.lockdown, ld)
    put(.unknown, placed)
    PairingFileManager.persisted = rp != nil ? .rppairing : (ld != nil ? .lockdown : nil)
    PairingFileManager.preferred = nil
    UserDefaults.standard.isPairingReset = reset
}

// The first pairing file, as the Installer puts it, before SideStore moved it:
// SideStore has none of its own yet.
start(nil, nil, placed: both("new"), reset: true)
expect(values(manager.fetchPairingFile()) == remote("new"), "the first pairing file is read, as Remote Pairing")
expect(minimuxerReads(manager.fetchPairingFile()), "minimuxer reads the first pairing file")
expect(values(held(.rppairing)) == remote("new") && values(held(.lockdown)) == lockdown("new"),
       "the first pairing file is kept under both of SideStore's names, each kind alone")
expect(held(.unknown) == nil, "the first pairing file leaves the legacy name")
expect(PairingFileManager.persisted == .rppairing, "the first pairing file is recorded as Remote Pairing")
expect(!UserDefaults.standard.isPairingReset, "the first pairing file is one SideStore has")

// One put in place again, once SideStore had moved the first one: what 0023
// is for.
start(remote("old"), lockdown("old"), placed: both("new"))
expect(values(manager.fetchPairingFile()) == remote("new"), "a pairing file put in place again is the one read")
expect(values(held(.rppairing)) == remote("new") && values(held(.lockdown)) == lockdown("new"),
       "a pairing file put in place again replaces both of SideStore's")
expect(held(.unknown) == nil, "a pairing file put in place again leaves the legacy name")
expect(values(manager.fetchPairingFile()) == remote("new"), "the next read reads it again")
expect(minimuxerReads(manager.fetchPairingFile()), "minimuxer reads it")

// One put in place after the player reset SideStore's pairing files.
start(nil, nil, placed: remote("new"), reset: true)
expect(values(manager.fetchPairingFile()) == remote("new"), "a pairing file put in place after a reset is read")

// A Lockdown pairing file over a Remote Pairing one.
start(remote("old"), lockdown("old"), placed: lockdown("new"))
expect(values(manager.fetchPairingFile()) == lockdown("new"), "a Lockdown pairing file put in place is read")
expect(held(.rppairing) == nil, "the Remote Pairing file it replaces goes")
expect(PairingFileManager.persisted == .lockdown, "it is recorded as Lockdown")

// A Remote Pairing file over a Lockdown one.
start(nil, lockdown("old"), placed: remote("new"))
expect(values(manager.fetchPairingFile()) == remote("new"), "a Remote Pairing file put in place is read")
expect(held(.lockdown) == nil, "the Lockdown file it replaces goes")

// None put in place: SideStore's own, untouched.
start(remote("old"), nil, placed: nil)
expect(values(manager.fetchPairingFile()) == remote("old"), "SideStore's own pairing file is read")
expect(values(held(.rppairing)) == remote("old") && held(.lockdown) == nil && held(.unknown) == nil,
       "nothing changes when no pairing file was put in place")

// A file that is no pairing file: left where it is, SideStore's own read.
start(remote("old"), nil, placed: nil)
put(.unknown, text: "not a pairing file")
expect(values(manager.fetchPairingFile()) == remote("old"), "a file that is no pairing file changes nothing")
expect(held(.unknown) == "not a pairing file", "a file that is no pairing file stays")

// A preferred kind the new file does not hold: the new file all the same.
start(remote("old"), lockdown("old"), placed: lockdown("new"))
PairingFileManager.preferred = .rppairing
expect(values(manager.fetchPairingFile()) == lockdown("new"), "a preferred kind the new file lacks reads the new file")

// One SideStore finds as it starts: taken the same way, the other kind gone.
start(remote("old"), lockdown("old"), placed: lockdown("new"))
PairingFileManager.preferred = .rppairing
manager.migratePairingFilesIfNeeded()
expect(held(.unknown) == nil && held(.rppairing) == nil, "as it starts, SideStore drops the kind the new file lacks")
expect(values(manager.fetchPairingFile()) == lockdown("new"), "as it starts, SideStore takes the new file")

// One the player imports, holding both kinds as iloader's does (0009): kept
// as Remote Pairing, with its credentials alone, which minimuxer reads.
start(nil, nil, placed: nil, reset: true)
let imported = try! manager.savePairingFile(contents: plist(both("imported")))
expect(imported.mode == .rppairing, "a pairing file with both kinds is imported as Remote Pairing")
expect(values(held(.rppairing)) == remote("imported"), "an imported pairing file keeps the credentials of its kind alone")
PairingFileManager.persisted = imported.mode
expect(minimuxerReads(manager.fetchPairingFile()), "minimuxer reads an imported pairing file that held both kinds")

print("Pairing file checks passed")
'''
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            documents = folder / "Documents"
            documents.mkdir()
            (folder / "PairingFileManager.swift").write_text(stubs, encoding="utf-8")
            (folder / "main.swift").write_text(checks, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "PairingChecks", str(folder / "PairingFileManager.swift"),
                str(folder / "main.swift"), "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            run = subprocess.run([str(folder / "checks")], capture_output=True, text=True, timeout=60,
                                 env={**os.environ, "PAIRING_DOCUMENTS": str(documents)})
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn("Pairing file checks passed", run.stdout)


if __name__ == "__main__":
    unittest.main()
