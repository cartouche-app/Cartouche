//
//  BatchOutcomeTests.swift
//  BuilderKitTests
//
//  How a batch that ended went, as its card on the Builds page and the
//  notification of its end say it (BatchOutcome.swift): the engine's
//  status.json of each (cartouche_builder/status.py).
//

import Foundation
import XCTest
@testable import BuilderKit

final class BatchOutcomeTests: XCTestCase {
    private static let gone = "The games folder /Volumes/Games is not there (is the share connected?)."

    override func setUp() {
        L10n.use("en")
    }

    override func tearDown() {
        L10n.use("")
    }

    /// A batch that ended: STATE, ERROR, and its GAMES, each "name:state",
    /// or "name:state:why".
    private func batch(_ state: String, error: String = "", started: String = "2026-12-27T02:00:00+01:00", running: Bool = false, _ games: String...) throws -> BatchStatus {
        let games: [[String: Any]] = games.map { game in
            let parts = game.split(separator: ":", maxSplits: 2).map(String.init)
            return ["title_id": parts[0], "name": parts[0], "state": parts[1], "error": parts.count > 2 ? parts[2] : ""]
        }
        let json: [String: Any] = ["state": state, "error": error, "started": started, "running": running, "games": games, "lines": [String]()]
        return try JSONDecoder().decode(BatchStatus.self, from: JSONSerialization.data(withJSONObject: json))
    }

    /// The NAS went away as the second game was copied to it: the batch
    /// said "Nothing was due", or how many failed, under a green tick when
    /// none had.
    func testABatchWhoseNASWentAwayEndedThere() throws {
        let status = try batch("failed", error: Self.gone, "Kirby:built", "Metroid:skipped:\(Self.gone)", "Zelda:stopped")
        XCTAssertEqual(status.outcome, .trouble)
        XCTAssertEqual(status.headline, "Stopped after 1 game")
        let notice = try XCTUnwrap(status.notice(after: nil))
        XCTAssertEqual(notice.title, "Stopped after 1 game")
        XCTAssertEqual(notice.body, "\(Self.gone)\nBuilt: Kirby\nSkipped: Metroid")
        // Before it built one.
        let first = try batch("failed", error: Self.gone, "Metroid:skipped:\(Self.gone)", "Zelda:stopped")
        XCTAssertEqual(first.headline, "Stopped")
        L10n.use("fr")
        XCTAssertEqual(status.headline, "Arrêtée après 1 jeu")
    }

    func testABatchThatCouldNotRunIsToldOnce() throws {
        let night = try batch("failed", error: Self.gone, "Kirby:stopped", "Zelda:stopped")
        XCTAssertEqual(night.outcome, .trouble)
        XCTAssertEqual(night.headline, "The batch could not run")
        XCTAssertEqual(night.notice(after: nil)?.title, "The batch could not run")
        XCTAssertEqual(night.notice(after: nil)?.body, Self.gone)
        // The next night, the NAS is still away.
        let next = try batch("failed", error: Self.gone, started: "2026-12-28T02:00:00+01:00", "Kirby:stopped", "Zelda:stopped")
        XCTAssertNil(next.notice(after: night))
        // Another reason, or the same after a batch that ran, is news.
        XCTAssertNotNil(next.notice(after: try batch("failed", error: "Missing on this Mac: Xcode.")))
        XCTAssertNotNil(next.notice(after: try batch("done", "Kirby:built")))
        // As are the games it built before the NAS went away again.
        XCTAssertNotNil(try batch("failed", error: Self.gone, "Kirby:built", "Zelda:stopped").notice(after: night))
    }

    func testAGameLeftAsideIsNoSuccess() throws {
        let words = "The disk “Games” stopped answering. Check that it is connected, then try again."
        let alone = try batch("done", "Kirby:skipped:\(words)")
        XCTAssertEqual(alone.outcome, .trouble)
        XCTAssertEqual(alone.headline, "1 skipped")
        XCTAssertEqual(alone.notice(after: nil)?.title, "1 skipped")
        XCTAssertEqual(alone.notice(after: nil)?.body, "Skipped: Kirby")
        let several = try batch("done", "Metroid:built", "Kirby:skipped:\(words)", "Zelda:skipped:\(words)")
        XCTAssertEqual(several.headline, "1 built, 2 skipped")
        XCTAssertEqual(several.notice(after: nil)?.body, "Built: Metroid\nSkipped: Kirby, Zelda")
        for (language, said) in [("fr", "1 construit, 2 laissés de côté"), ("de", "1 erstellt, 2 übersprungen"), ("es", "1 compilado, 2 omitidos")] {
            L10n.use(language)
            XCTAssertEqual(several.headline, said)
        }
    }

    func testTheOtherEndsAreSaidAsBefore() throws {
        let built = try batch("done", "Kirby:built", "Zelda:built")
        XCTAssertEqual(built.outcome, .done)
        XCTAssertEqual(built.headline, "2 built")
        XCTAssertEqual(built.notice(after: nil)?.title, "Your games are ready")
        let failed = try batch("done", "Kirby:built", "Zelda:failed:its log says why")
        XCTAssertEqual(failed.outcome, .trouble)
        XCTAssertEqual(failed.headline, "1 built, 1 failed")
        XCTAssertEqual(failed.notice(after: nil)?.title, "Builds ended, with failures")
        XCTAssertEqual(failed.notice(after: nil)?.body, "Built: Kirby\nFailed: Zelda")
        // None due: nothing to tell. A game the batch ended before says no
        // why, and is none of those left aside.
        for status in [try batch("done"), try batch("done", "Kirby:skipped")] {
            XCTAssertEqual(status.outcome, .done)
            XCTAssertEqual(status.headline, "Nothing was due")
            XCTAssertNil(status.notice(after: nil))
        }
        // Stopped by the player, whole or one game after the other.
        for status in [try batch("stopped", "Kirby:stopped", "Zelda:stopped"), try batch("done", "Kirby:stopped")] {
            XCTAssertEqual(status.outcome, .stopped)
            XCTAssertEqual(status.headline, "Stopped")
            XCTAssertNil(status.notice(after: nil))
        }
        XCTAssertEqual(try batch("stopped", "Kirby:built", "Metroid:built", "Zelda:stopped").headline, "Stopped after 2 games")
    }

    /// The app looks every few seconds: a nightly batch whose drive is
    /// unplugged begins and ends between two looks.
    func testABatchOverBetweenTwoLooksEnded() throws {
        let last = try batch("done", "Kirby:built")
        let night = try batch("failed", error: Self.gone, started: "2026-12-28T02:00:00+01:00", "Kirby:stopped")
        XCTAssertTrue(night.ended(since: last))
        XCTAssertFalse(last.ended(since: last))
        let runs = try batch("building", started: "2026-12-28T02:00:00+01:00", running: true, "Kirby:building")
        XCTAssertFalse(runs.ended(since: last))
        XCTAssertTrue(night.ended(since: runs))
    }
}
