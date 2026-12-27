//
//  BuilderProblemTests.swift
//  BuilderKitTests
//
//  What the report of an error of the builder's says (BuilderProblem.swift):
//  what the player read, and the facts the measurements take of the same
//  error; the line of the last steps it is; and what of the player's own the
//  reports leave out.
//

import Foundation
import XCTest
@testable import BuilderKit

final class BuilderProblemTests: XCTestCase {
    private static let disk = "The disk “Games” stopped answering. Check that it is connected, then try again."

    override func setUp() {
        L10n.use("en")
    }

    override func tearDown() {
        L10n.use("")
    }

    /// A batch as the engine's status.json gives it (cartouche_builder/status.py).
    private func batch(_ games: [String: Any]..., state: String = "done", error: String = "", details: [String: Any]? = nil) throws -> BatchStatus {
        var json: [String: Any] = ["state": state, "error": error, "running": false, "head": String(repeating: "3", count: 40), "games": games, "lines": [String]()]
        json["failure"] = details
        return try JSONDecoder().decode(BatchStatus.self, from: JSONSerialization.data(withJSONObject: json))
    }

    private func facts(_ problem: BuilderProblem?) -> [String: String] {
        Dictionary(uniqueKeysWithValues: (problem?.facts ?? []).map { ($0.name, $0.value) })
    }

    func testAGameThatFailedSaysWhy() throws {
        let status = try batch(["title_id": "01002B30028F6000", "name": "Celeste", "state": "failed", "stage": "app", "duration": 312.4, "cause": "app_build",
                                "exit": 2, "error": "nxnative could not build its app: its log says why.", "makes": ["ios", "mac"], "commit": "39162f35c998"])
        let problem = try XCTUnwrap(status.problem(of: status.games[0], library: nil))
        XCTAssertEqual(problem.title, "Celeste · Failed for the iPhone")
        XCTAssertEqual(problem.message, "nxnative could not build its app: its log says why.")
        XCTAssertEqual(problem.step, "build")
        XCTAssertEqual(facts(problem), ["cause": "app_build", "exit": "2", "game": "01002B30028F6000", "nxnative": "39162f35c998", "seconds": "312", "stage": "app"])
        XCTAssertEqual(problem.line, "Problem (builder, build): Celeste · Failed for the iPhone: nxnative could not build its app: its log says why. "
                       + "{cause app_build, exit 2, game 01002B30028F6000, nxnative 39162f35c998, seconds 312, stage app}")
        L10n.use("fr")
        XCTAssertEqual(status.problem(of: status.games[0], library: nil)?.title, "Celeste · Échec pour l’iPhone")
    }

    /// Its IPA built, then its app for this Mac failed; and a game built for
    /// this Mac alone, whose error is its own.
    func testAGamesMacAppIsAProblemOfItsOwn() throws {
        let after = try batch(["title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "built", "stage": "mac app", "mac": "failed",
                               "mac_error": "Its Mac app stopped.", "mac_cause": "app_build", "mac_exit": 65, "mac_only": false])
        XCTAssertNil(after.problem(of: after.games[0], library: nil))
        let mac = try XCTUnwrap(after.problem(of: after.games[0], mac: true, library: nil))
        XCTAssertEqual(mac.title, "Super Mario Odyssey · Failed for this Mac")
        XCTAssertEqual(mac.message, "Its Mac app stopped.")
        XCTAssertEqual(facts(mac)["exit"], "65")
        XCTAssertEqual(facts(mac)["alone"], "no")
        XCTAssertEqual(after.problems(library: nil), [mac])

        let alone = try batch(["title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "failed", "mac": "failed", "error": "Its Mac app stopped.",
                               "mac_error": "Its Mac app stopped.", "mac_cause": "app_build", "mac_exit": 65, "mac_only": true])
        let own = try XCTUnwrap(alone.problem(of: alone.games[0], library: nil))
        XCTAssertEqual(own.title, "Super Mario Odyssey · Failed for this Mac")
        XCTAssertEqual(facts(own)["exit"], "65")
        XCTAssertEqual(alone.problems(library: nil), [own])
    }

    /// A batch whose games folder went: the games it left aside, not those
    /// it never came to, then why it ended.
    func testABatchSaysAllItDidNotDo() throws {
        let gone = "The games folder is not there (is the share connected?)."
        let status = try batch(["title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "built"],
                               ["title_id": "01002B30028F6000", "name": "Celeste", "state": "skipped", "cause": "no_disk", "error": Self.disk],
                               ["title_id": "010093801237C000", "name": "Metroid Dread", "state": "stopped"],
                               state: "failed", error: gone, details: ["exception": "OSError", "where": "batch.build", "errno": 5])
        let problems = status.problems(library: nil)
        XCTAssertEqual(problems.map(\.title), ["Celeste · Skipped", "Stopped after 1 game"])
        XCTAssertEqual(problems.map(\.message), [Self.disk, gone])
        XCTAssertEqual(facts(problems.last), ["errno": "5", "exception": "OSError", "where": "batch.build"])
        XCTAssertEqual(problems.last, status.problem)
        XCTAssertTrue(try batch(["title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "built"]).problems(library: nil).isEmpty)
    }

    /// A game's sheet: all its batch says while it is the last one, else
    /// what the game keeps of the try.
    func testAGamesSheetReportsItsLastTry() throws {
        let json: [String: Any] = ["title_id": "01002B30028F6000", "name": "Celeste", "kind": "packages", "state": "failed", "due": false, "reasons": [String](),
                                   "followed": true, "profile": true,
                                   "attempt": ["commit": "39162f35c998", "at": "2026-12-27T03:12:00+01:00", "result": "failed", "error": "Its app did not build.",
                                               "cause": "app_build"]]
        let game = try JSONDecoder().decode(Game.self, from: JSONSerialization.data(withJSONObject: json))
        let attempt = try XCTUnwrap(game.attempt)
        let status = try batch(["title_id": "01002B30028F6000", "name": "Celeste", "state": "failed", "cause": "app_build", "exit": 2, "error": "Its app did not build."])
        XCTAssertEqual(game.problem(after: attempt, in: status, library: nil), status.problem(of: status.games[0], library: nil))

        // The batch after it, without the game or on another error.
        for later in [try batch(), try batch(["title_id": "01002B30028F6000", "name": "Celeste", "state": "skipped", "cause": "no_disk", "error": Self.disk])] {
            let problem = game.problem(after: attempt, in: later, library: nil)
            XCTAssertEqual(problem.title, "Celeste · Failed for the iPhone")
            XCTAssertEqual(problem.message, "Its app did not build.")
            XCTAssertEqual(facts(problem), ["cause": "app_build", "game": "01002B30028F6000", "nxnative": "39162f35c998", "tried": "2026-12-27T03:12:00+01:00"])
        }
        XCTAssertEqual(game.problem(after: attempt, mac: true, in: nil, library: nil).title, "Celeste · Failed for this Mac")
    }

    /// An error of the engine's has its codes, and one of the system's.
    func testAnErrorAboveThePageSaysItsCodes() {
        let details = FailureDetails(exception: "PermissionError", place: "schedule.install", errorNumber: 13)
        let refused = BuilderProblem(EngineFailure(kind: "error", message: "macOS does not let it.", details: details), message: "macOS does not let it.", step: "settings")
        XCTAssertEqual(refused.title, "Builder")
        XCTAssertEqual(facts(refused), ["errno": "13", "exception": "PermissionError", "kind": "error", "where": "schedule.install"])
        let full = BuilderProblem(CocoaError(.fileWriteOutOfSpace), message: "The disk is full.", step: "library")
        XCTAssertEqual(facts(full), ["error": BuilderTelemetry.codes(of: CocoaError(.fileWriteOutOfSpace))])
    }

    /// What stopped a sign-in or a renewal: never the helper's own message,
    /// which can name the account.
    func testASigningsReportLeavesItsMessageOut() {
        let failure = SignerFailure(kind: "too-many-requests", stage: "apple", code: 429, message: "lou@example.com: Too many requests")
        let problem = BuilderProblem(failure, step: "sign-in", fields: SignerMeasures.signIn(failure, seconds: 4.2))
        XCTAssertEqual(problem.title, "Renewing Cartouche")
        XCTAssertEqual(problem.message, SignerWords.failure(kind: "too-many-requests"))
        XCTAssertEqual(facts(problem), ["code": "429", "kind": "too-many-requests", "result": "too-many-requests", "seconds": "4", "stage": "apple"])
        XCTAssertFalse(problem.line.contains("lou@"), problem.line)
    }

    /// The folders the player chose, and the disks and shares they are on,
    /// which the builder's messages name; not the Mac's own.
    func testTheReportsLeaveThePlayersFoldersOut() {
        let config = BuilderConfig(sources: "/Volumes/Lou’s Drive/Dumps/Switch", games: "/Volumes/Jeux", keys: "/Users/lou/prod.keys", macApps: "/")
        XCTAssertEqual(config.namesForReports, ["/Volumes/Lou’s Drive/Dumps/Switch", "Lou’s Drive", "/Volumes/Jeux", "Jeux", "/Users/lou/prod.keys"])
    }
}
