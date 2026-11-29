//
//  CartoucheHomeHoldTests.swift
//  CartoucheCoreTests
//
//  Both sticks of a controller pressed in together for a second bring back
//  the console over a game behind it (Sources/CartoucheHomeHold.swift,
//  decision 180): iOS 27 keeps the controller's Home button of a game
//  behind the console for Apple's Games.
//
//  Without it, a player with a controller alone had no way back to the
//  console from a game: its Home button opened Apple's Games overlay.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheHomeHoldTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_795_000_000)

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    func testBothHeldASecondBringBackTheConsole() {
        var hold = CartoucheHomeHold()
        hold.changed(held: true, now: at(0))
        XCTAssertFalse(hold.check(now: at(0.5)), "not before a second")
        XCTAssertTrue(hold.check(now: at(1)))
    }

    func testOnceForEachHold() {
        var hold = CartoucheHomeHold()
        hold.changed(held: true, now: at(0))
        XCTAssertTrue(hold.check(now: at(1)))
        XCTAssertFalse(hold.check(now: at(2.5)), "held on, it brings nothing more")
        // Both came down again, as the player held them anew.
        hold.changed(held: true, now: at(3))
        XCTAssertFalse(hold.check(now: at(4.5)), "still the same hold")
        hold.changed(held: false, now: at(5))
        hold.changed(held: true, now: at(6))
        XCTAssertFalse(hold.check(now: at(6.4)))
        XCTAssertTrue(hold.check(now: at(7)), "a new hold, after one came up")
    }

    func testAPressOfBothForAMomentBringsNothing() {
        var hold = CartoucheHomeHold()
        hold.changed(held: true, now: at(0))
        hold.changed(held: false, now: at(0.3))
        XCTAssertFalse(hold.check(now: at(1)))
        XCTAssertNil(hold.heldSince)
    }

    func testTheSecondCountsFromWhenBothCameDown() {
        var hold = CartoucheHomeHold()
        hold.changed(held: true, now: at(0))
        // The game's process says it again, as a second controller's
        // sticks come down too: the hold keeps its start.
        hold.changed(held: true, now: at(0.8))
        XCTAssertTrue(hold.check(now: at(1)))
    }
}
