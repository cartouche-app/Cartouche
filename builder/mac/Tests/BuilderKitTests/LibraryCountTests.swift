//
//  LibraryCountTests.swift
//  BuilderKitTests
//
//  What the library's page says under its name (LibraryCount.swift).
//

import XCTest
@testable import BuilderKit

final class LibraryCountTests: XCTestCase {
    override func setUp() {
        L10n.use("en")
    }

    override func tearDown() {
        L10n.use("")
    }

    func testTheGamesAndWhatTheyWaitFor() {
        XCTAssertEqual(LibraryCount.words(games: 1), "1 game, all up to date")
        XCTAssertEqual(LibraryCount.words(games: 10), "10 games, all up to date")
        XCTAssertEqual(LibraryCount.words(games: 10, toRebuild: 2), "10 games · 2 to rebuild")
        XCTAssertEqual(LibraryCount.words(games: 10, building: 1, waiting: 3, toRebuild: 2), "10 games · 1 building · 3 waiting · 2 to rebuild")
    }

    /// A player's first look at the library: it said "0 games, all up to
    /// date" above "No game yet".
    func testAnEmptyLibraryLeavesItToThePage() {
        XCTAssertEqual(LibraryCount.words(games: 0), "")
    }
}
