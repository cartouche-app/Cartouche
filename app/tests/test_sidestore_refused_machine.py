"""Checks that a sign-in of the built-in SideStore goes on by itself with
another anisette machine when Apple refuses the one it comes from
(app/patches/sidestore/0031, decision 245):

- since 22 December 2026, Apple refuses about one new machine in two at a
  sign-in's first request, before the password, whichever server made it
  (-29004, "This action could not be completed due to possible environment
  mismatch."), and the same machine each time: the sign-in makes another,
  with the next server, as many as the Cartouche Installer does
  (installer/src-tauri/src/anisette.rs);
- the sign-in itself, built and run with Swift where there is one:
  SignInOperation's request to Apple, CartoucheAnisette, the identity and
  the servers it goes by, the count its outcome leaves, and SideSign's
  errors, as the patches leave them, with stand-ins for Apple, the anisette
  servers, the keychain and the player. Machines refused, then one taken;
  all of them refused, which leaves the machine there was; a wrong password,
  another refusal, Apple's limit, a code typed, a cancel and servers that do
  not answer, none of which makes another machine;
- Cartouche knows Apple's code for it, which its words go by
  (launcher/Sources/CartoucheSignInMessage.swift).

SideStore's sources are read as app/scripts/prepare.sh leaves them, every
patch applied. Needs the SideStore submodule, with SideSign.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import LAUNCHER, ROOT, block, patched
from test_sidestore_provisioning import ANISETTE_ERROR
from test_sidestore_start_wait import declaration

ANISETTE = "SideStore/Core/Anisette/CartoucheAnisette.swift"
CONSTANTS = "SideStore/AppConstants.swift"
OPERATION = "SideStore/Core/Operations/StandaloneOperations/SignInOperation.swift"
OUTCOME = "SideStore/Intents/CartoucheOutcome.swift"
SIDESIGN = "Dependencies/SideSign/Sources/"
INSTALLER = ROOT / "installer" / "src-tauri" / "src" / "anisette.rs"

# SideSign's module, under its own errors and codes: the anisette servers,
# which make a machine or answer for the one they are asked with, unless they
# are down.
SIDESIGN_STAND_INS = r'''
enum Constants { static let defaultAccountRepairMessage = "" }

public struct AnisetteData: Sendable {
    public let machine: UUID
    public let server: String
}
public typealias ALTAnisetteData = AnisetteData

public final class AnisetteDataManager: @unchecked Sendable {
    public static let shared = AnisetteDataManager()
    public var down = false
    public var made: [AnisetteData] = []

    public func fetchStrictRemoteAnisetteData(server: URL, identifier: UUID, existingAdiBlob: Data?, clientInfo: String,
                                              userAgent: String, localUserID: String) async throws -> (data: AnisetteData, newAdiBlob: Data?) {
        guard !down else { throw AnisetteError.badServerResponse(statusCode: 503, payload: "") }
        let data = AnisetteData(machine: identifier, server: server.absoluteString)
        guard existingAdiBlob == nil else { return (data, nil) }
        made.append(data)
        return (data, Data(identifier.uuidString.utf8))
    }
}
'''

# SideStore's module, under its own CartoucheAnisette: the keychain, the
# player, Apple, and what SignInOperation goes through to ask it.
STAND_INS = r'''
import Foundation
import SideSign

func debugLog(_ message: @autoclosure () -> String) {}

/// CryptoKit's, which Linux does not have: the servers here take any user.
enum SHA256 { static func hash(data: Data) -> [UInt8] { Array(data) } }

final class Keychain: @unchecked Sendable {
    static let shared = Keychain()
    var identifier: String?
    var adiPb: String?
    var cartoucheAnisette: String?
}

struct ALTAccount {}
struct ALTAppleAPISession { let dsid = "", authToken = "" }

enum TwoFactorResponse { case verificationCode(String), cancel }
enum AccountRepairDecision { case cancel }

/// Apple: it answers a sign-in by the machine it comes from, the same each
/// time, and asks the player for a code once it took the machine.
final class Apple: @unchecked Sendable {
    static let shared = Apple()
    /// How many of the machines it has not seen yet it refuses.
    var refusesNext = 0
    var refused: Set<UUID> = []
    var taken: Set<UUID> = []
    /// The machine each sign-in came from.
    var asked: [UUID] = []
    /// What ends a sign-in whose machine it took.
    var ending: Error?
    var asksForACode = false
    /// Runs as it refuses a machine.
    var onRefusal: () -> Void = {}

    static let mismatch = ServerError.underlyingError(
        code: -29004, message: "This action could not be completed due to possible environment mismatch.")

    func signIn(from machine: UUID, code: () async throws -> TwoFactorResponse) async throws -> (ALTAccount, ALTAppleAPISession) {
        asked.append(machine)
        if !refused.contains(machine), !taken.contains(machine) {
            if refusesNext > 0 {
                refusesNext -= 1
                refused.insert(machine)
            } else {
                taken.insert(machine)
            }
        }
        if refused.contains(machine) {
            onRefusal()
            throw Apple.mismatch
        }
        if asksForACode { _ = try await code() }
        if let ending { throw ending }
        return (ALTAccount(), ALTAppleAPISession())
    }
}

final class AuthManager: @unchecked Sendable {
    static let shared = AuthManager()
    var adsid: String?, xcodeToken: String?, currentAppleID: String?, password: String?

    func signIn(appleID: String, password: String, anisetteData: ALTAnisetteData, xcodeVersion: String,
                accountRepairHandler: @escaping @Sendable (URL, String) async -> AccountRepairDecision,
                verificationHandler: @escaping @Sendable (Int) async throws -> TwoFactorResponse) async throws -> (ALTAccount, ALTAppleAPISession) {
        try await Apple.shared.signIn(from: anisetteData.machine) { try await verificationHandler(1) }
    }
}

final class AnisetteConfigManager: Sendable {
    static let shared = AnisetteConfigManager()
    func resolvedXcodeVersion() async -> String { "" }
}

enum AnisetteProvider {
    static func fetch(handler: Player? = nil, signingIn: Bool = false) async throws -> ALTAnisetteData {
        try await CartoucheAnisette.fetch(signingIn: signingIn)
    }
}

final class Player: Sendable {
    func verificationCode(for request: Int) async throws -> TwoFactorResponse { .verificationCode("123456") }
    func accountRepair(url: URL, message: String) async -> AccountRepairDecision { .cancel }
}
'''

CHECKS = r'''
import Foundation
import SideSign

func expect(_ condition: Bool, _ what: String) {
    guard !condition else { return }
    print("FAILED: \(what)")
    exit(1)
}

/// The end of a sign-in, as Cartouche's outcome tells it: "signed in",
/// Apple's code, or the error's name.
func signIn(_ operation: SignInOperation = SignInOperation()) async -> String {
    CartoucheOutcome.started()
    Apple.shared.asked = []
    AnisetteDataManager.shared.made = []
    do {
        _ = try await operation.signIn(appleID: "player@example.com", password: "not-a-password")
        return "signed in"
    } catch ServerError.underlyingError(let code, _) {
        return String(code)
    } catch DeveloperPortalError.incorrectCredentials {
        return "wrong password"
    } catch SideSign.AnisetteError.badServerResponse {
        return "servers down"
    } catch {
        return "\(error)"
    }
}

/// A copy never signed in, and an Apple that takes any machine.
func startAgain() {
    let keychain = Keychain.shared, apple = Apple.shared
    (keychain.identifier, keychain.adiPb, keychain.cartoucheAnisette) = (nil, nil, nil)
    (apple.refusesNext, apple.refused, apple.taken) = (0, [], [])
    (apple.ending, apple.asksForACode, apple.onRefusal) = (nil, false, {})
    AnisetteDataManager.shared.down = false
}

/// The machine in the keychain, with its adi.pb.
var kept: UUID? {
    guard let identifier = Keychain.shared.identifier.flatMap(UUID.init(uuidString:)),
          Keychain.shared.adiPb == Data(identifier.uuidString.utf8).base64EncodedString() else { return nil }
    return identifier
}

/// Whether the next sign-in makes a new machine.
var nextIsNew: Bool {
    guard let text = Keychain.shared.cartoucheAnisette,
          let binding = try? JSONDecoder().decode(CartoucheAnisette.Binding.self, from: Data(text.utf8)) else { return true }
    return binding.refused
}

/// The servers the last sign-in made its machines with.
var madeWith: [Int] {
    AnisetteDataManager.shared.made.map { AppConstants.Anisette.Cartouche.servers.firstIndex(of: $0.server)! }
}

@main
struct Checks {
    static func main() async {
        let apple = Apple.shared, servers = AnisetteDataManager.shared
        let machines = AppConstants.Anisette.Cartouche.machines

        // A first sign-in whose machine Apple takes.
        startAgain()
        var end = await signIn()
        expect(end == "signed in" && madeWith == [0], "a first sign-in: \(end), machines made with \(madeWith)")
        expect(CartoucheOutcome.count == 0, "a machine Apple took counts as refused")
        let first = kept
        expect(first == apple.asked.last && !nextIsNew, "the machine Apple took is not kept")
        end = await signIn()
        expect(end == "signed in" && madeWith.isEmpty && apple.asked == [first], "the next sign-in made another machine")

        // Machines refused, then one taken: a machine with each server in
        // turn, and the sign-in goes through, without the player.
        startAgain()
        apple.refusesNext = 5
        end = await signIn()
        expect(end == "signed in", "Apple refused five machines: \(end)")
        expect(madeWith == [0, 1, 2, 3, 0, 1], "not a new machine with the next server each time: \(madeWith)")
        expect(apple.asked == servers.made.map(\.machine), "a machine was asked for twice, or not at all")
        expect(CartoucheOutcome.count == 5, "the outcome counts \(CartoucheOutcome.count) machines refused, not 5")
        expect(kept == apple.asked.last && !nextIsNew, "the machine Apple took is not kept")
        let followed = try? await CartoucheAnisette.fetch(signingIn: false)
        expect(followed?.machine == kept, "what follows the sign-in does not come from its machine")

        // The machine of an earlier sign-in, which Apple refuses since: made
        // again with the next server.
        let earlier = kept!
        apple.refused.insert(earlier)
        end = await signIn()
        expect(end == "signed in" && apple.asked.first == earlier && madeWith == [2], "the machine kept: \(end), \(madeWith)")
        expect(CartoucheOutcome.count == 1 && kept == apple.asked.last && kept != earlier, "the machine refused stays")

        // All of them refused: the sign-in ends with Apple's answer, and the
        // machine there was stays, for its session, until the next one.
        let before = kept!
        apple.refused.insert(before)
        apple.refusesNext = 100
        end = await signIn()
        expect(end == "-29004", "every machine refused: \(end)")
        expect(apple.asked.count == machines && Set(apple.asked).count == machines, "\(apple.asked.count) machines asked for")
        expect(CartoucheOutcome.count == machines, "the outcome counts \(CartoucheOutcome.count) machines refused")
        expect(kept == before && nextIsNew, "a machine Apple refused replaced the one there was")
        let session = try? await CartoucheAnisette.fetch(signingIn: false)
        expect(session?.machine == before, "the earlier session lost its machine")
        apple.refusesNext = 0
        end = await signIn()
        expect(end == "signed in" && madeWith == [3], "the sign-in after it: \(end), \(madeWith)")

        // The same on a copy that never signed in: nothing is kept.
        startAgain()
        apple.refusesNext = 100
        end = await signIn()
        expect(end == "-29004" && servers.made.count == machines, "a first sign-in, every machine refused: \(end)")
        expect(Keychain.shared.identifier == nil && Keychain.shared.adiPb == nil && !CartoucheAnisette.isBound,
               "a machine Apple refused stays in the keychain")

        // A wrong password, once Apple took the third machine: no other
        // one, and the next sign-in comes from that one.
        startAgain()
        apple.refusesNext = 2
        apple.ending = DeveloperPortalError.incorrectCredentials()
        end = await signIn()
        expect(end == "wrong password" && servers.made.count == 3, "a wrong password: \(end), \(servers.made.count) machines")
        let taken = apple.asked.last
        apple.ending = nil
        end = await signIn()
        expect(end == "signed in" && servers.made.isEmpty && apple.asked == [taken], "the machine Apple took was made again")

        // Another refusal, whose sign-in ends: the next one makes a machine.
        startAgain()
        apple.ending = ServerError.underlyingError(code: -80046, message: "")
        end = await signIn()
        expect(end == "-80046" && servers.made.count == 1 && nextIsNew, "another refusal: \(end), \(servers.made.count) machines")
        expect(CartoucheOutcome.count == 0, "another refusal counts as the machine's")

        // Apple's limit: no new machine, now or at the next sign-in.
        startAgain()
        apple.ending = ServerError.underlyingError(code: -22411, message: "")
        end = await signIn()
        expect(end == "-22411" && servers.made.count == 1 && !nextIsNew, "Apple's limit: \(end), \(servers.made.count) machines")

        // Refused once a code was typed: Apple trusts the machine by then,
        // and another would only cost one more code.
        startAgain()
        apple.asksForACode = true
        apple.ending = Apple.mismatch
        end = await signIn()
        expect(end == "-29004" && servers.made.count == 1 && !nextIsNew, "after a code: \(end), \(servers.made.count) machines")

        // Cancelled while Apple refuses.
        startAgain()
        apple.refusesNext = 100
        let operation = SignInOperation()
        apple.onRefusal = { operation.isCancelled = apple.asked.count == 2 }
        end = await signIn(operation)
        expect(end == "-29004" && servers.made.count == 2 && kept == nil, "cancelled: \(end), \(servers.made.count) machines")

        // The servers stop answering once Apple refused the machine there was
        // and a new one: their error, and the machine there was.
        startAgain()
        _ = await signIn()
        let last = kept!
        apple.refused.insert(last)
        apple.refusesNext = 1
        apple.onRefusal = { servers.down = apple.asked.count == 2 }
        end = await signIn()
        expect(end == "servers down" && servers.made.count == 1, "no server answers: \(end), \(servers.made.count) machines")
        expect(kept == last && nextIsNew, "a machine Apple refused stays in the keychain once no server answers")
        expect(CartoucheOutcome.count == 2, "the machines refused before that do not count")

        print("refused machine checks passed")
    }
}
'''


def constants(text: str) -> str:
    """AppConstants.Anisette.Cartouche: the identity, the servers and how
    many machines a sign-in asks with."""
    return declaration(text, "public enum Cartouche", "AppConstants.Anisette.Cartouche")


class SideStoreRefusedMachineTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.anisette = patched(ANISETTE)
        cls.constants = constants(patched(CONSTANTS))
        cls.operation = patched(OPERATION)
        cls.outcome = patched(OUTCOME)

    def number(self, text: str, pattern: str, what: str) -> int:
        found = re.search(pattern, text)
        self.assertIsNotNone(found, f"{what} not found")
        return int(found.group(1))

    def test_as_many_machines_as_the_installer_for_the_same_refusal(self):
        installer = INSTALLER.read_text(encoding="utf-8")
        self.assertEqual(self.number(self.constants, r"static let machines\s*= (\d+)", "SideStore's count of machines"),
                         self.number(installer, r"const MACHINES: u32 = (\d+);", "the Installer's count of machines"))
        refused = self.number(self.anisette, r"static let machineRefused = (-\d+)", "SideStore's code")
        self.assertEqual(refused, self.number(installer, r"const MACHINE_REFUSED: i64 = (-\d+);", "the Installer's code"))
        message = (LAUNCHER / "CartoucheSignInMessage.swift").read_text(encoding="utf-8")
        self.assertEqual(refused, self.number(message, r"static let machineRefusedCode = (-\d+)", "Cartouche's code"))

    def test_every_request_of_the_sign_in_goes_through_it(self):
        self.assertEqual(self.operation.count("AuthManager.shared.signIn("), 1)
        request = block(self.operation, "private func signIn(appleID: String, password: String)", "SignInOperation.signIn")
        self.assertLess(request.index("CartoucheAnisette.signIn("), request.index("AuthManager.shared.signIn("))
        self.assertIn("fetch: { try await self.getAnisetteData() }", request)
        self.assertIn("signingIn: true", block(self.operation, "private func getAnisetteData()", "SignInOperation.getAnisetteData"))
        # The outcome of each action starts without the last one's count.
        self.assertIn("Self.refusedMachines = 0", block(self.outcome, "init(action: Action)", "CartoucheOutcome.init"))

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_a_sign_in_goes_on_until_apple_takes_a_machine(self):
        errors = patched(SIDESIGN + "Models/Errors.swift")
        codes = patched(SIDESIGN + "Constants.swift")
        sidesign = "\n\n".join([
            "import Foundation",
            declaration(errors, "public enum DeveloperPortalError", "DeveloperPortalError"),
            declaration(errors, "public enum ServerError", "ServerError"),
            declaration(codes, "public enum GrandSlamAuthErrorCodes", "GrandSlamAuthErrorCodes"),
            declaration(codes, "public enum HTTPStatusCodes", "HTTPStatusCodes"),
            declaration(patched(SIDESIGN + "Anisette/AnisetteDataManager.swift"), "public enum AnisetteError", "AnisetteError"),
            declaration(patched(SIDESIGN + "DeveloperPortal/Authentication.swift"), "public enum AnisetteRefresh", "AnisetteRefresh"),
            SIDESIGN_STAND_INS,
        ])
        # Linux has no CryptoKit; the outcome's count and the operation's own
        # functions go in stand-ins of their types.
        anisette = self.anisette.replace("import CryptoKit\n", "")
        self.assertNotEqual(anisette, self.anisette, "CartoucheAnisette no longer takes SHA256 from CryptoKit")
        counted = re.search(r"\n    // MARK: - Machines Apple refused\n(.*?)\n    // MARK: - ", self.outcome, re.S)
        self.assertIsNotNone(counted, "the outcome's count of the machines Apple refused not found")
        operation = "\n\n".join([
            declaration(self.operation, "private func getAnisetteData()", "SignInOperation.getAnisetteData"),
            declaration(self.operation, "private func signIn(appleID: String, password: String)", "SignInOperation.signIn"),
        ]).replace("private func signIn", "func signIn")
        sources = {
            "CartoucheAnisette.swift": anisette,
            "StandIns.swift": STAND_INS + "\nenum AppConstants {\nenum Anisette {\n" + self.constants + "\n}\n}\n"
            + "\nenum CartoucheOutcome {\n    private static let trailLock = NSLock()\n" + counted.group(1)
            + "\n    static func started() { refusedMachines = 0 }\n    static var count: Int { takeRefusedMachines() }\n}\n"
            + "\nfinal class SignInOperation: @unchecked Sendable {\n    var appleIDEmailAddress: String?\n    var isCancelled = false\n"
            + "    let signInHandler = Player()\n    let anisetteServerHandler = Player()\n\n" + operation + "\n}\n",
            "Checks.swift": CHECKS,
        }
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)

            def build(*arguments: str) -> None:
                built = subprocess.run(["swiftc", "-parse-as-library", "-I", str(folder), "-module-cache-path", str(folder / "cache"),
                                        *arguments], capture_output=True, text=True)
                self.assertEqual(built.returncode, 0, built.stderr)

            # AnisetteKit's errors and SideSign's have the same name, each in
            # its own module, as in SideStore.
            for module, text in (("AnisetteKit", ANISETTE_ERROR), ("SideSign", sidesign)):
                (folder / f"{module}.swift").write_text(text, encoding="utf-8")
                build("-module-name", module, "-emit-object", "-o", str(folder / f"{module}.o"), "-emit-module",
                      "-emit-module-path", str(folder / f"{module}.swiftmodule"), str(folder / f"{module}.swift"))
            for name, text in sources.items():
                (folder / name).write_text(text, encoding="utf-8")
            build("-module-name", "SideStore", *(str(folder / name) for name in sources),
                  str(folder / "AnisetteKit.o"), str(folder / "SideSign.o"), "-o", str(folder / "checks"))
            run = subprocess.run([str(folder / "checks")], capture_output=True, text=True, timeout=60)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn("refused machine checks passed", run.stdout)


if __name__ == "__main__":
    unittest.main()
