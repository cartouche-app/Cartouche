//
//  ConsoleScreenTests.swift
//  CartoucheConsoleTests
//
//  How tall a window and its sheets are on a low screen (ConsoleScreen.swift):
//  cut to the room between the menu bar and the Dock, and as they ask where
//  it holds them.
//

import XCTest
@testable import CartoucheConsole

final class ConsoleScreenTests: XCTestCase {
    /// A MacBook Air of 13 inches set to its largest text, 1024 × 640 points,
    /// leaves a window about 540 of them.
    func testALowScreenCutsTheWindowAndItsSheets() {
        XCTAssertEqual(CartoucheMacScreen.height(620, under: CartoucheMacScreen.toolbar, in: 540), 488)
        XCTAssertEqual(CartoucheMacScreen.height(580, under: CartoucheMacScreen.overSheet, in: 540), 476)
        XCTAssertEqual(CartoucheMacScreen.height(620, under: CartoucheMacScreen.overForm, in: 540), 411)
    }

    /// The same laptop as it comes, 1440 × 900 points.
    func testAScreenThatHoldsThemChangesNothing() {
        XCTAssertEqual(CartoucheMacScreen.height(620, under: CartoucheMacScreen.toolbar, in: 806), 620)
        XCTAssertEqual(CartoucheMacScreen.height(580, under: CartoucheMacScreen.overSheet, in: 806), 580)
        XCTAssertEqual(CartoucheMacScreen.height(620, under: CartoucheMacScreen.overForm, in: 806), 620)
        // A MacBook Pro of 14 inches as it comes, for a game's info at its tallest.
        XCTAssertEqual(CartoucheMacScreen.height(700, under: CartoucheMacScreen.overForm, in: 874), 700)
    }

    /// A display that says it has no room, as one going to sleep may.
    func testAWindowKeepsALeastHeight() {
        XCTAssertEqual(CartoucheMacScreen.height(620, under: CartoucheMacScreen.toolbar, in: 0), CartoucheMacScreen.least)
    }

    @MainActor
    func testTheRoomPretendedStandsForThisMacs() {
        CartoucheMacScreen.pretended = 540
        defer { CartoucheMacScreen.pretended = nil }
        XCTAssertEqual(CartoucheMacScreen.height(580, under: CartoucheMacScreen.overSheet), 476)
    }
}
