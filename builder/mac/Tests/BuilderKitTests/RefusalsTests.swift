//
//  RefusalsTests.swift
//  BuilderKitTests
//
//  A build nxnative refused for the player's prod.keys or the game's files
//  (Refusals.swift, decision 254): when the app offers to choose other
//  keys, when it says the game is tried again, and what the end of a batch
//  counts. From 18 November to 27 December 2026, 279 batches on 75 Macs
//  left every game of theirs aside, for want of room or of prod.keys most
//  of the time, and the page of the builds said "Nothing was due".
//

import Foundation
import XCTest
@testable import BuilderKit

final class RefusalsTests: XCTestCase {
    private func attempt(_ cause: String?, _ result: String = "failed") -> GameAttempt {
        GameAttempt(commit: "6c3aeb3d70a1", at: "2026-12-27T07:00:00+00:00", result: result, error: "Why", cause: cause)
    }

    /// A game built for the iPhone and this Mac, STATE, ATTEMPT its last.
    private func game(_ state: GameState, _ attempt: GameAttempt? = nil, mac: GameMac? = GameMac(), ios: Bool = true) -> Game {
        Game(titleID: "010093801237C000", name: "Metroid Dread", kind: "packages", state: state, attempt: attempt,
             platforms: GamePlatforms(ios: ios, mac: mac != nil), mac: mac)
    }

    /// The engine names why (state.py), and an older one does not.
    func testTheCauseOfTheLastAttemptIsRead() throws {
        let library = try JSONDecoder().decode(Library.self, from: Fixture.answer("library"))
        XCTAssertEqual(library.games.compactMap(\.attempt?.cause), ["nxnative"])
        let older = Data(#"{"commit": "6c3aeb3d70a1", "at": "2026-12-27T07:00:00+00:00", "result": "failed", "error": "Why", "log": ""}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(GameAttempt.self, from: older).cause)
        XCTAssertFalse(attempt(nil).stoppedOnKeys)
        XCTAssertFalse(attempt(nil).stoppedOnKeysOrFiles)
    }

    func testWhenAGameIsTriedAgain() {
        // Held at nxnative's commit, for what would change its build.
        XCTAssertEqual(game(.failed).triedAgain(after: attempt("nxnative")), .changes)
        XCTAssertEqual(game(.failed).triedAgain(after: attempt(nil)), .changes)
        let mended: [String: TriedAgain] = [
            "old_keys": .otherKeys, "wrong_keys": .otherKeys,
            "damaged": .otherFiles, "no_ticket": .otherFiles, "no_base": .otherFiles, "needs_update": .otherFiles, "bits": .otherFiles,
            "several_games": .otherFiles, "no_game": .otherFiles,
        ]
        for (cause, mend) in mended {
            // The player's to mend: never said to wait for nxnative.
            XCTAssertEqual(game(.failed).triedAgain(after: attempt(cause)), mend, cause)
            // Mended since, or its turn come in a batch.
            for state in [GameState.due, .queued, .building] {
                XCTAssertEqual(game(state).triedAgain(after: attempt(cause)), .nextBuild, "\(cause), \(state)")
            }
            // Asked for again though up to date: that makes it no more due.
            XCTAssertEqual(game(.upToDate).triedAgain(after: attempt(cause)), .changes, cause)
        }
        // Left aside: no failure, the next build tries it.
        for cause in ["keys", "no_space", "metal"] {
            XCTAssertEqual(game(.due).triedAgain(after: attempt(cause, "skipped")), .nextBuild, cause)
        }
        // Its app for this Mac, by its own plan, whatever its IPA's.
        XCTAssertEqual(game(.upToDate, mac: GameMac(reason: "failed_here")).triedAgain(after: attempt("old_keys"), mac: true), .otherKeys)
        XCTAssertEqual(game(.upToDate, mac: GameMac(reason: "failed_here")).triedAgain(after: attempt("damaged"), mac: true), .otherFiles)
        XCTAssertEqual(game(.upToDate, mac: GameMac(due: true)).triedAgain(after: attempt("old_keys"), mac: true), .nextBuild)
        XCTAssertEqual(game(.due, mac: GameMac(reason: "after_ipa")).triedAgain(after: attempt("nxnative"), mac: true), .changes)
    }

    func testWhenOtherKeysAreOffered() {
        // Refused: until they change, whatever the file chosen.
        for cause in ["old_keys", "wrong_keys"] {
            XCTAssertTrue(game(.failed).wantsKeys(after: attempt(cause), haveKeys: true), cause)
            XCTAssertFalse(game(.due).wantsKeys(after: attempt(cause), haveKeys: true), cause)
        }
        // None chosen, or its file gone: until there is one.
        XCTAssertTrue(game(.due).wantsKeys(after: attempt("keys", "skipped"), haveKeys: false))
        XCTAssertFalse(game(.due).wantsKeys(after: attempt("keys", "skipped"), haveKeys: true))
        // Never for what no keys mend.
        for cause in ["nxnative", "damaged", "no_ticket", "no_base", "needs_update", "bits", "no_space", nil] {
            XCTAssertFalse(game(.failed).wantsKeys(after: attempt(cause), haveKeys: false), cause ?? "none")
        }
    }

    /// The end of a batch offers them for its games that still want them,
    /// by what each is built for.
    func testAGameWantsOtherKeysForWhatItIsBuiltFor() {
        XCTAssertTrue(game(.failed, attempt("old_keys")).wantsKeys(haveKeys: true))
        XCTAssertFalse(game(.due, attempt("old_keys")).wantsKeys(haveKeys: true))
        XCTAssertFalse(game(.failed, attempt("no_base")).wantsKeys(haveKeys: true))
        XCTAssertFalse(game(.upToDate).wantsKeys(haveKeys: true))
        // For this Mac alone, its last attempt is its app's (planner.py).
        let mac = GameMac(attempt: attempt("wrong_keys"), reason: "failed_here")
        XCTAssertTrue(game(.failed, mac: mac, ios: false).wantsKeys(haveKeys: true))
        XCTAssertTrue(game(.due, mac: GameMac(attempt: attempt("keys", "skipped"), due: true), ios: false).wantsKeys(haveKeys: false))
        // Its IPA's, from when it was built for the iPhone too, no longer counts.
        XCTAssertFalse(game(.failed, attempt("old_keys"), mac: GameMac(reason: "failed_here"), ios: false).wantsKeys(haveKeys: true))
        XCTAssertFalse(game(.failed, attempt("nxnative"), mac: nil).wantsKeys(haveKeys: true))
    }

    /// Its sheet says "failed at this commit of nxnative" for nxnative's
    /// failures alone.
    func testAGameRefusedForItsKeysOrFiles() {
        for cause in ["old_keys", "wrong_keys", "no_ticket", "no_base", "needs_update", "bits", "several_games", "no_game", "damaged"] {
            XCTAssertTrue(game(.failed, attempt(cause)).refused, cause)
            XCTAssertFalse(game(.due, attempt(cause)).refused, cause)
            XCTAssertTrue(game(.failed, mac: GameMac(attempt: attempt(cause), reason: "failed_here"), ios: false).refused, cause)
        }
        for cause in ["nxnative", "app_build", "tables", "builder", nil] {
            XCTAssertFalse(game(.failed, attempt(cause)).refused, cause ?? "none")
        }
        XCTAssertFalse(game(.failed).refused)
    }

    /// A batch that left every game aside did something, and says why.
    func testTheGamesABatchLeftAside() {
        let games = [GameProgress(titleID: "A", name: "A", state: "skipped", error: "No prod.keys"), GameProgress(titleID: "B", name: "B", state: "built"),
                     GameProgress(titleID: "C", name: "C", state: "failed", error: "Why"), GameProgress(titleID: "D", name: "D", state: "skipped"),
                     GameProgress(titleID: "E", name: "E", state: "stopped", error: "Stopped")]
        XCTAssertEqual(BatchStatus(state: "done", games: games).leftAside.map(\.titleID), ["A"])
    }

    /// No green tick over a batch that could not run, or left a game out.
    func testABatchThatWentWrong() {
        func ended(_ states: [String], error: String? = "Why", batch: String = "done") -> BatchStatus {
            BatchStatus(state: batch, games: states.map { GameProgress(titleID: $0, name: $0, state: $0, error: error) })
        }
        XCTAssertTrue(ended(["built", "failed"]).wentWrong)
        XCTAssertTrue(ended(["skipped"]).wentWrong)
        XCTAssertTrue(ended([], batch: "failed").wentWrong)
        XCTAssertFalse(ended(["built"]).wentWrong)
        XCTAssertFalse(ended([]).wentWrong)
        // Its turn never came, and nothing says why.
        XCTAssertFalse(ended(["skipped"], error: nil).wentWrong)
        XCTAssertFalse(ended(["stopped"], batch: "stopped").wentWrong)
    }

    func testWhatTheSheetSays() {
        defer { L10n.use("") }
        L10n.use("en")
        XCTAssertEqual([TriedAgain.nextBuild, .otherKeys, .changes].map(\.words),
                       ["It is tried again at the next build.", "It is tried again once your prod.keys change.",
                        "It is tried again once nxnative or its files change."])
        L10n.use("fr")
        XCTAssertEqual(TriedAgain.otherKeys.words, "Il sera réessayé dès que vos prod.keys changeront.")
        L10n.use("es")
        XCTAssertEqual(TriedAgain.otherKeys.words, "Se vuelve a intentar cuando cambien tus prod.keys.")
        L10n.use("de")
        XCTAssertEqual(TriedAgain.otherKeys.words, "Es wird erneut versucht, sobald sich deine prod.keys ändern.")
    }
}
