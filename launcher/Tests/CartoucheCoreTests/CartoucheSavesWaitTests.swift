//
//  CartoucheSavesWaitTests.swift
//  CartoucheCoreTests
//
//  Since when saves have waited for their saves folder, and when the home
//  says so (decision 267). In December 2026, more than one in five of the
//  copies that keep their saves in a folder had some wait for three days or
//  more, nearly always for the player's Mac, and one in eight for a week or
//  more: only the Storage page and the game's sheet said so.
//

import XCTest
@testable import CartoucheCore

final class CartoucheSavesWaitTests: XCTestCase {
    private let mac = "11111111-2222-3333-4444-555555555555|Saves"
    private let nas = "66666666-7777-8888-9999-000000000000|Cartouche/Saves"
    private let start = Date(timeIntervalSince1970: 1_798_500_000)

    private func after(_ days: Double) -> Date {
        start.addingTimeInterval(days * 86_400)
    }

    func testTheHomeSaysSoOnceSavesHaveWaitedForThreeDays() {
        var wait = CartoucheSavesWait()
        XCTAssertNil(wait.days(at: start), "nothing waits")
        wait.note(left: ["zelda"], went: ["kart"], at: mac, now: start)
        XCTAssertNil(wait.days(at: start))
        XCTAssertNil(wait.days(at: after(2.9)), "a weekend away from home")
        XCTAssertEqual(wait.days(at: after(3)), 3)
        XCTAssertEqual(wait.days(at: after(5.9)), 5, "whole days")
    }

    /// Each time Cartouche opens, a round finds the server away again: the
    /// saves have waited since the first one, not the last.
    func testAWaitIsCountedFromItsFirstRound() {
        var wait = CartoucheSavesWait()
        for day in 0 ..< 5 {
            wait.note(left: ["zelda"], went: [], at: mac, now: after(Double(day)))
        }
        XCTAssertEqual(wait.days(at: after(4)), 4)
        // Another game's saves wait since: the longest wait is told.
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: after(4.5))
        XCTAssertEqual(wait.days(at: after(6)), 6)
        // The first one's went: the other's has not waited three days yet.
        wait.note(left: [], went: ["zelda"], at: mac, now: after(6))
        XCTAssertNil(wait.days(at: after(6)))
        XCTAssertEqual(wait.days(at: after(7.5)), 3)
    }

    func testOnceTheSavesWentNothingWaits() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: start)
        wait.note(left: [], went: ["zelda", "kart"], at: mac, now: after(8))
        XCTAssertNil(wait.days(at: after(8)))
        // They change again, the server away: the wait begins then.
        wait.note(left: ["zelda"], went: [], at: mac, now: after(9))
        XCTAssertNil(wait.days(at: after(11)))
        XCTAssertEqual(wait.days(at: after(12)), 3)
    }

    /// A round of one game alone, as once its mods changed, says nothing of
    /// the others.
    func testARoundOfOneGameLeavesTheOthers() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: start)
        wait.note(left: [], went: ["kart"], at: mac, now: after(1))
        XCTAssertEqual(wait.days(at: after(4)), 4)
        XCTAssertEqual(wait.since, ["zelda": start])
        // A game named in both did not go.
        wait.note(left: ["zelda"], went: ["zelda"], at: mac, now: after(4))
        XCTAssertEqual(wait.since, ["zelda": start])
    }

    /// The player chose another saves folder: the saves have not waited for
    /// that one.
    func testAnotherSavesFolderBeginsAnew() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda"], went: [], at: mac, now: start)
        wait.hide()
        wait.note(left: ["zelda"], went: [], at: nas, now: after(6))
        XCTAssertNil(wait.days(at: after(6)))
        XCTAssertEqual(wait.days(at: after(9)), 3, "and it is told of the new one, though the first was taken off the home")
    }

    func testAGameNoLongerInstalledWaitsForNothing() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: start)
        wait.keep(["kart", "mario"])
        XCTAssertEqual(wait.since, ["kart": start])
        XCTAssertEqual(wait.days(at: after(4)), 4)
        wait.keep(["mario"])
        XCTAssertNil(wait.days(at: after(4)))
    }

    /// Taken off the home, it comes back with the next wait alone.
    func testTakenOffTheHomeItStaysOffUntilTheSavesWent() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda"], went: [], at: mac, now: start)
        wait.hide()
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: after(5))
        XCTAssertNil(wait.days(at: after(20)), "the same wait, however long")
        wait.note(left: [], went: ["zelda", "kart"], at: mac, now: after(21))
        wait.note(left: ["kart"], went: [], at: mac, now: after(22))
        XCTAssertEqual(wait.days(at: after(26)), 4, "another wait")

        // With nothing that waits, there is nothing to take off.
        var none = CartoucheSavesWait()
        none.hide()
        none.note(left: ["zelda"], went: [], at: mac, now: start)
        XCTAssertEqual(none.days(at: after(3)), 3)
    }

    /// The iPhone's clock set forward by hand, then back: the wait does not
    /// begin in days to come.
    func testAClockSetBackBeginsTheWaitAnew() {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda"], went: [], at: mac, now: after(300))
        XCTAssertNil(wait.days(at: start))
        wait.note(left: ["zelda"], went: [], at: mac, now: start)
        XCTAssertEqual(wait.days(at: after(3)), 3)
    }

    /// Kept between Cartouche's starts, as it was.
    func testItIsKeptAsItIs() throws {
        var wait = CartoucheSavesWait()
        wait.note(left: ["zelda", "kart"], went: [], at: mac, now: start)
        wait.hide()
        let kept = try JSONDecoder().decode(CartoucheSavesWait.self, from: JSONEncoder().encode(wait))
        XCTAssertEqual(kept, wait)
        XCTAssertNil(kept.days(at: after(10)))
    }
}
