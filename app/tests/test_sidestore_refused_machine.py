"""Checks that a sign-in of the built-in SideStore goes on by itself with
other anisette machines when Apple refuses the one it comes from
(app/patches/sidestore/0031, 0034, 0035 and 0036, decisions 245, 248 and
249):

- since 22 December 2026, Apple refuses many new machines at a sign-in's
  first request, before the password, whichever server made them (-29004,
  "This action could not be completed due to possible environment
  mismatch."), and the same machine each time: one in two at first, thirteen
  in fourteen on the 25th, thirty-one in thirty-two on the 26th. The sign-in
  tries others, which every server makes at the same time, as many as the
  Cartouche Installer does (installer/src-tauri/src/anisette.rs);
- the sign-in itself, built and run with Swift where there is one:
  SignInOperation's request to Apple, CartoucheAnisette, the identity and
  the servers it goes by, the count its outcome leaves, and SideSign's
  errors, as the patches leave them, with stand-ins for Apple, the anisette
  servers, the keychain and the player. Machines refused, then one taken;
  all of them refused, which leaves the machine there was; a wrong password,
  another refusal, Apple's limit, a code typed, a cancel and servers that do
  not answer, none of which makes another machine; Apple's own server when
  it cannot answer for now, which ends no sign-in unless it lasts; and the
  keychain, where a machine goes only once Apple took it;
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
    /// Which sign-in asks: a server may still make a machine for one that is
    /// over.
    @TaskLocal public static var signIn = 0
    private let lock = NSLock()
    /// The servers that answer nothing.
    public var down: Set<String> = []
    /// Apple's answer to the making of a machine, when it is an error.
    public var appleAnswers: Error?
    /// How many servers must be making a machine at the same time before one
    /// gives its own.
    public var together = 0
    private var making = 0
    /// Apple's answer when its server cannot answer for now: to a machine
    /// that starts in the same instant as another when INSTANT is not 0, in
    /// seconds, and to as many of a server's next ones as BUSY says.
    public var cannotForNow: Error?
    public var instant = 0.0 { didSet { lastStart = .distantPast } }
    public var busy: [String: Int] = [:]
    private var lastStart = Date.distantPast
    /// The servers it was asked with then.
    public private(set) var unanswered: [String] = []
    /// The machines made for the last sign-in, and the servers it asked.
    public private(set) var made: [AnisetteData] = []
    public private(set) var asked: [String] = []
    private var last = 0

    public func startAgain() {
        locked { (down, appleAnswers, together, instant, busy) = ([], nil, 0, 0, [:]) }
    }

    /// The next sign-in's number.
    public func next() -> Int {
        locked {
            (made, asked, unanswered) = ([], [], [])
            last += 1
            return last
        }
    }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    public func fetchStrictRemoteAnisetteData(server: URL, identifier: UUID, existingAdiBlob: Data?, clientInfo: String,
                                              userAgent: String, localUserID: String) async throws -> (data: AnisetteData, newAdiBlob: Data?) {
        let name = server.absoluteString, data = AnisetteData(machine: identifier, server: name)
        guard existingAdiBlob == nil else {
            guard !locked({ down.contains(name) }) else { throw AnisetteError.badServerResponse(statusCode: 503, payload: "") }
            return (data, nil)
        }
        try locked {
            let isOver = AnisetteDataManager.signIn != last
            if !isOver { asked.append(name) }
            guard !down.contains(name) else { throw AnisetteError.badServerResponse(statusCode: 503, payload: "") }
            if let appleAnswers { throw appleAnswers }
            if let cannotForNow, !isOver {
                let sinceLast = Date().timeIntervalSince(lastStart)
                lastStart = Date()
                if sinceLast < instant || busy[name, default: 0] > 0 {
                    busy[name, default: 1] -= 1
                    unanswered.append(name)
                    throw cannotForNow
                }
            }
            making += 1
            if making >= together { together = 0 }
        }
        defer { locked { making -= 1 } }
        while locked({ together > 0 }) { try await Task.sleep(nanoseconds: 1_000_000) }
        locked { if AnisetteDataManager.signIn == last { made.append(data) } }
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
    private var signingIn = false

    static let mismatch = ServerError.underlyingError(
        code: -29004, message: "This action could not be completed due to possible environment mismatch.")

    func signIn(from machine: UUID, code: () async throws -> TwoFactorResponse) async throws -> (ALTAccount, ALTAppleAPISession) {
        precondition(!signingIn, "two sign-ins at once")
        signingIn = true
        defer { signingIn = false }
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
        if asksForACode {
            _ = try await code()
            // What the sign-in sends for it, from the machine Apple took.
            let fresh = try await AnisetteRefresh.fetch?()
            precondition(fresh?.machine == machine, "the code goes with another machine's anisette")
        }
        // As long as another sign-in would take to start.
        await Task.yield()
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

/// The player, who types the code Apple sends, unless they give up.
final class Player: @unchecked Sendable {
    static var givesUp = false
    /// The machine in the keychain while they look for the code.
    static var machineMeanwhile: String?

    func verificationCode(for request: Int) async throws -> TwoFactorResponse {
        Player.machineMeanwhile = Keychain.shared.identifier
        guard !Player.givesUp else { throw DeveloperPortalError.userCancelled }
        return .verificationCode("123456")
    }
    func accountRepair(url: URL, message: String) async -> AccountRepairDecision { .cancel }
}
'''

CHECKS = r'''
import AnisetteKit
import Foundation
import SideSign

func expect(_ condition: Bool, _ what: @autoclosure () -> String) {
    guard !condition else { return }
    print("FAILED: \(what())")
    exit(1)
}

struct Offline: Error {}

/// The end of a sign-in, as Cartouche's outcome tells it: "signed in",
/// Apple's code, or the error's name.
func signIn(_ operation: SignInOperation = SignInOperation()) async -> String {
    CartoucheOutcome.started()
    Apple.shared.asked = []
    do {
        _ = try await AnisetteDataManager.$signIn.withValue(AnisetteDataManager.shared.next()) {
            try await operation.signIn(appleID: "player@example.com", password: "not-a-password")
        }
        return "signed in"
    } catch ServerError.underlyingError(let code, _) {
        return String(code)
    } catch DeveloperPortalError.incorrectCredentials {
        return "wrong password"
    } catch ServerError.httpStatus(let status, _, _) {
        return "Apple's \(status)"
    } catch SideSign.AnisetteError.badServerResponse {
        return "servers down"
    } catch AnisetteKit.AnisetteError.httpError(let status, _) {
        return "Apple's \(status) to a new machine"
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
    (Player.givesUp, Player.machineMeanwhile) = (false, nil)
    AnisetteDataManager.shared.startAgain()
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

let servers = AppConstants.Anisette.Cartouche.servers

/// The servers the last sign-in made its machines with.
var madeWith: [Int] {
    AnisetteDataManager.shared.made.map { servers.firstIndex(of: $0.server)! }
}

@main
struct Checks {
    static func main() async {
        let apple = Apple.shared, anisette = AnisetteDataManager.shared
        let machines = AppConstants.Anisette.Cartouche.machines
        anisette.cannotForNow = AnisetteKit.AnisetteError.httpError(statusCode: 503, message: "Apple SPIM endpoint returned HTTP 503")

        // A first sign-in whose machine Apple takes: the only one made.
        startAgain()
        var end = await signIn()
        expect(end == "signed in" && madeWith == [0], "a first sign-in: \(end), machines made with \(madeWith)")
        expect(CartoucheOutcome.count == 0, "a machine Apple took counts as refused")
        let first = kept
        expect(first == apple.asked.last && !nextIsNew, "the machine Apple took is not kept")
        end = await signIn()
        expect(end == "signed in" && madeWith.isEmpty && apple.asked == [first], "the next sign-in made another machine")

        // Machines refused, then one taken: the sign-in goes through,
        // without the player, and nothing Apple refused reaches the keychain.
        startAgain()
        apple.refusesNext = 20
        apple.onRefusal = { expect(Keychain.shared.identifier == nil, "a machine Apple refused is in the keychain") }
        end = await signIn()
        expect(end == "signed in", "Apple refused twenty machines: \(end)")
        expect(apple.asked.count == 21 && Set(apple.asked).count == 21, "not a new machine each time: \(apple.asked.count) asked for")
        expect(apple.asked.allSatisfy { machine in anisette.made.contains { $0.machine == machine } }, "a machine no server made")
        expect(madeWith.count <= 24, "\(madeWith.count) machines made for the 21 it asked for")
        expect(CartoucheOutcome.count == 20, "the outcome counts \(CartoucheOutcome.count) machines refused, not 20")
        expect(kept == apple.asked.last && !nextIsNew, "the machine Apple took is not kept")
        let followed = try? await CartoucheAnisette.fetch()
        expect(followed?.machine == kept, "what follows the sign-in does not come from its machine")

        // Once Apple refuses one, and not before, every server makes a
        // machine at the same time: here, none gives its own before all of
        // them are making one. Apple's server cannot answer for several that
        // start in the same instant.
        startAgain()
        apple.refusesNext = 1
        apple.onRefusal = {
            expect(madeWith == [0], "more than one machine made while Apple refused none: \(madeWith)")
            anisette.together = servers.count
            anisette.instant = 0.02
        }
        end = await signIn()
        expect(end == "signed in" && CartoucheOutcome.count == 1, "every server at once: \(end)")
        expect(anisette.unanswered.isEmpty, "\(anisette.unanswered.count) machines started in the same instant as another")

        // The machine of an earlier sign-in, which Apple refuses since: the
        // first asked for, and in the keychain until Apple takes another.
        startAgain()
        _ = await signIn()
        let earlier = kept!
        apple.refused.insert(earlier)
        apple.refusesNext = 5
        apple.onRefusal = { expect(kept == earlier, "a machine Apple refused took the place of the earlier session's") }
        end = await signIn()
        expect(end == "signed in" && apple.asked.first == earlier && apple.asked.count == 7, "the machine kept: \(end), \(apple.asked.count) asked for")
        expect(CartoucheOutcome.count == 6 && kept == apple.asked.last && kept != earlier, "the machine refused stays")

        // All of them refused: the sign-in ends with Apple's answer, and the
        // machine there was stays, for its session, until the next one.
        let before = kept!
        apple.refused.insert(before)
        apple.refusesNext = 1000
        apple.onRefusal = {}
        end = await signIn()
        expect(end == "-29004", "every machine refused: \(end)")
        expect(apple.asked.count == machines && Set(apple.asked).count == machines, "\(apple.asked.count) machines asked for")
        expect(madeWith.count == machines - 1, "\(madeWith.count) machines made for a sign-in that tries \(machines)")
        expect(CartoucheOutcome.count == machines, "the outcome counts \(CartoucheOutcome.count) machines refused")
        expect(kept == before && nextIsNew, "a machine Apple refused replaced the one there was")
        let session = try? await CartoucheAnisette.fetch()
        expect(session?.machine == before && nextIsNew, "the earlier session lost its machine")
        apple.refusesNext = 0
        end = await signIn()
        expect(end == "signed in" && madeWith.count == 1 && apple.asked.count == 1 && kept != before, "the sign-in after it: \(end), \(madeWith)")

        // The same on a copy that never signed in: nothing is kept.
        startAgain()
        apple.refusesNext = 1000
        end = await signIn()
        expect(end == "-29004" && anisette.made.count == machines, "a first sign-in, every machine refused: \(end)")
        expect(Keychain.shared.identifier == nil && Keychain.shared.adiPb == nil && !CartoucheAnisette.isBound,
               "a machine Apple refused stays in the keychain")

        // A wrong password, once Apple took the third machine: no other
        // one, and the next sign-in comes from that one. An address Apple
        // knows no account by, or its limit, tells the same: Apple looks at
        // the account once it took the machine.
        for (ending, name) in [(DeveloperPortalError.incorrectCredentials() as Error, "wrong password"),
                               (ServerError.underlyingError(code: -20970, message: ""), "-20970"),
                               (ServerError.underlyingError(code: -22411, message: ""), "-22411")] {
            startAgain()
            apple.refusesNext = 2
            apple.ending = ending
            end = await signIn()
            expect(end == name && apple.asked.count == 3, "\(name): \(end), \(apple.asked.count) machines asked for")
            let taken = apple.asked.last
            expect(kept == taken && !nextIsNew, "\(name): the machine Apple took is not kept")
            apple.ending = nil
            end = await signIn()
            expect(end == "signed in" && anisette.made.isEmpty && apple.asked == [taken], "\(name): the machine Apple took was made again")
        }

        // Another refusal, whose sign-in ends: the next one makes a machine.
        startAgain()
        _ = await signIn()
        let another = kept!
        apple.ending = ServerError.underlyingError(code: -80046, message: "")
        end = await signIn()
        expect(end == "-80046" && anisette.made.isEmpty && kept == another && nextIsNew, "another refusal: \(end)")
        expect(CartoucheOutcome.count == 0, "another refusal counts as the machine's")
        end = await signIn()
        expect(end == "-80046" && madeWith == [1] && kept == another, "after another refusal: \(end), \(madeWith)")

        // Apple out of reach once it refused the machine there was: nothing
        // says that it takes the new one, and the one there was stays.
        startAgain()
        _ = await signIn()
        let reached = kept!
        apple.refused.insert(reached)
        apple.ending = Offline()
        end = await signIn()
        expect(end == "Offline()" && apple.asked.count == 2 && kept == reached, "Apple out of reach: \(end)")

        // A code: the machine is in the keychain while the player looks for
        // it, should iOS end Cartouche meanwhile. Refused once it is typed:
        // Apple trusts the machine by then, and another would only cost one
        // more code.
        startAgain()
        apple.refusesNext = 1
        apple.asksForACode = true
        apple.ending = Apple.mismatch
        end = await signIn()
        expect(end == "-29004" && apple.asked.count == 2 && !nextIsNew, "after a code: \(end), \(apple.asked.count) machines asked for")
        expect(Player.machineMeanwhile == apple.asked.last?.uuidString && kept == apple.asked.last, "the machine is lost while the player looks for the code")
        // The player gives up: the next sign-in comes from it all the same.
        Player.givesUp = true
        end = await signIn()
        expect(end == "userCancelled" && anisette.made.isEmpty && !nextIsNew, "the player gives up: \(end)")

        // Cancelled while Apple refuses.
        startAgain()
        apple.refusesNext = 1000
        let operation = SignInOperation()
        apple.onRefusal = { operation.isCancelled = apple.asked.count == 2 }
        end = await signIn(operation)
        expect(end == "-29004" && apple.asked.count == 2 && kept == nil, "cancelled: \(end), \(apple.asked.count) machines asked for")

        // One server is down: the others go on, and it is asked twice at
        // most.
        startAgain()
        anisette.down = [servers[1]]
        apple.refusesNext = 20
        end = await signIn()
        expect(end == "signed in", "a server is down: \(end)")
        expect(anisette.asked.filter { $0 == servers[1] }.count <= 2, "the server that is down was asked again: \(anisette.asked)")

        // The servers stop answering once Apple refused the machine there
        // was: their error, and the machine there was.
        startAgain()
        _ = await signIn()
        let last = kept!
        apple.refused.insert(last)
        apple.onRefusal = { anisette.down = Set(servers) }
        end = await signIn()
        expect(end == "servers down" && anisette.made.isEmpty, "no server answers: \(end), \(anisette.made.count) machines")
        expect(servers.allSatisfy { server in anisette.asked.filter { $0 == server }.count == 2 }, "not twice each: \(anisette.asked)")
        expect(kept == last && nextIsNew && CartoucheOutcome.count == 1, "the machine there was is lost once no server answers")

        // Apple answers the making of a machine with an error: it ends the
        // sign-in, whichever server the machine was made with.
        startAgain()
        apple.refusesNext = 1000
        apple.onRefusal = {
            if apple.asked.count == 6 {
                anisette.appleAnswers = AnisetteKit.AnisetteError.httpError(statusCode: 401, message: "Apple PTM/TK endpoint returned HTTP 401")
            }
        }
        end = await signIn()
        expect(end == "Apple's 401 to a new machine" && (6...9).contains(apple.asked.count), "\(end), after \(apple.asked.count) machines")
        expect(anisette.asked.count - madeWith.count <= servers.count, "asked again after Apple's answer: \(anisette.asked.count) times for \(madeWith.count) machines")

        // Apple's server cannot answer for now, which it says to any
        // request: the machine is started again, four times at most. Then
        // its answer ends the sign-in, while Apple refused no machine.
        for (times, expected) in [(4, "signed in"), (5, "Apple's 503 to a new machine")] {
            startAgain()
            anisette.busy = [servers[0]: times]
            end = await signIn()
            expect(end == expected && anisette.asked == Array(repeating: servers[0], count: 5), "no answer \(times) times: \(end), \(anisette.asked)")
        }
        // Once Apple refused one, it may answer for another server's.
        startAgain()
        apple.refusesNext = 5
        anisette.busy = [servers[1]: 5]
        end = await signIn()
        expect(end == "signed in" && apple.asked.count == 6, "no answer for a server's machine: \(end), \(apple.asked.count) machines asked for")

        // No answer to the sign-in itself: the machine Apple took before is
        // not at fault, and the next sign-in comes from it.
        startAgain()
        _ = await signIn()
        let answered = kept
        apple.ending = ServerError.httpStatus(code: 503, retryAfter: nil, service: "grandSlam")
        end = await signIn()
        expect(end == "Apple's 503" && kept == answered && !nextIsNew, "no answer to the sign-in: \(end)")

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
        # Nowhere else does a sign-in get anisette.
        self.assertNotIn("AnisetteProvider.fetch(", self.operation)
        # The outcome of each action starts without the last one's count.
        self.assertIn("Self.refusedMachines = 0", block(self.outcome, "init(action: Action)", "CartoucheOutcome.init"))

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_a_sign_in_goes_on_until_apple_takes_a_machine(self):
        errors = patched(SIDESIGN + "Models/Errors.swift")
        codes = patched(SIDESIGN + "Constants.swift")
        # A hundred times shorter pauses.
        resend, pauses = re.subn(r"(static let pauses: \[UInt64\] = )\[.*\]", r"\1[5_000_000, 10_000_000, 20_000_000, 40_000_000]",
                                 patched(SIDESIGN + "DeveloperPortal/GrandSlamResend.swift"))
        self.assertEqual(pauses, 1, "GrandSlamResend's pauses not found")
        sidesign = "\n\n".join([
            "import Foundation",
            "#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif",
            declaration(errors, "public enum DeveloperPortalError", "DeveloperPortalError"),
            declaration(errors, "public enum ServerError", "ServerError"),
            declaration(codes, "public enum GrandSlamAuthErrorCodes", "GrandSlamAuthErrorCodes"),
            declaration(codes, "public enum HTTPStatusCodes", "HTTPStatusCodes"),
            declaration(resend, "public enum GrandSlamResend", "GrandSlamResend"),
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
        operation = declaration(self.operation, "private func signIn(appleID: String, password: String)", "SignInOperation.signIn")
        operation = operation.replace("private func signIn", "func signIn")
        sources = {
            "CartoucheAnisette.swift": anisette,
            "StandIns.swift": STAND_INS + "\nenum AppConstants {\nenum Anisette {\n" + self.constants + "\n}\n}\n"
            + "\nenum CartoucheOutcome {\n    private static let trailLock = NSLock()\n" + counted.group(1)
            + "\n    static func started() { refusedMachines = 0 }\n    static var count: Int { takeRefusedMachines() }\n}\n"
            + "\nfinal class SignInOperation: @unchecked Sendable {\n    var appleIDEmailAddress: String?\n    var isCancelled = false\n"
            + "    let signInHandler = Player()\n\n" + operation + "\n}\n",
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
            # Without an end when the servers do not make machines together.
            run = subprocess.run([str(folder / "checks")], capture_output=True, text=True, timeout=30)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn("refused machine checks passed", run.stdout)


if __name__ == "__main__":
    unittest.main()
