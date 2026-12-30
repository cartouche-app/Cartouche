//
//  CartoucheFolderReadingTests.swift
//  CartoucheCoreTests
//
//  What a reading of a games folder says of the games it did not find
//  (launcher/Sources/CartoucheFolderReading.swift): gone from a folder that
//  listed, kept in the library from one that did not, and never said of
//  another games folder's.
//

import XCTest
@testable import CartoucheCore

final class CartoucheFolderReadingTests: XCTestCase {
    func testAGameNotFoundInAFolderThatListedIsGone() {
        let reading = CartoucheFolderReading(of: "Games/Switch")
        XCTAssertTrue(reading.isWhole)
        XCTAssertTrue(reading.isGone("Games/Switch/Celeste.ipa"))
        XCTAssertTrue(reading.isGone("Games/Switch/Platformers/Celeste.ipa"), "one level down, the folder gone or not")
        XCTAssertFalse(reading.keeps("Games/Switch/Celeste.ipa"))
    }

    func testAGameOfAFolderThatDidNotListStays() {
        var reading = CartoucheFolderReading(of: "/Games/")
        reading.noteMissed("Games/Platformers")
        XCTAssertFalse(reading.isWhole)
        XCTAssertTrue(reading.keeps("Games/Platformers/Celeste.ipa"))
        XCTAssertFalse(reading.isGone("Games/Platformers/Celeste.ipa"))
        // The others as ever.
        XCTAssertFalse(reading.keeps("Games/Celeste.ipa"))
        XCTAssertTrue(reading.isGone("Games/Celeste.ipa"))
        XCTAssertTrue(reading.isGone("Games/Platformers 2/Celeste.ipa"))
    }

    func testAnotherGamesFolderOfTheServerIsLeftAlone() {
        let reading = CartoucheFolderReading(of: "Games")
        // Beside it, above it, or further down in it than Cartouche looks.
        XCTAssertFalse(reading.isGone("Games 2/Celeste.ipa"))
        XCTAssertFalse(reading.isGone("Celeste.ipa"))
        XCTAssertFalse(reading.isGone("Games/Switch/Platformers/Celeste.ipa"))
    }

    func testTheWholeServerAsGamesFolder() {
        var reading = CartoucheFolderReading(of: "")
        reading.noteMissed("Switch")
        XCTAssertTrue(reading.isGone("Celeste.ipa"))
        XCTAssertTrue(reading.isGone("Wii U/Celeste.ipa"))
        XCTAssertTrue(reading.keeps("Switch/Celeste.ipa"))
        XCTAssertFalse(reading.isGone("Switch/Celeste.ipa"))
    }

    func testAnEmptyListMakesNothingGone() {
        var reading = CartoucheFolderReading(of: "Games")
        reading.isEmpty = true
        XCTAssertFalse(reading.isGone("Games/Celeste.ipa"))
        XCTAssertFalse(reading.keeps("Games/Celeste.ipa"), "nor is anything kept: the folder listed")
    }
}
