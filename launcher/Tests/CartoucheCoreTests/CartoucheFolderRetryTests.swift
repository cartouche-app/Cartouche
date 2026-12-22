//
//  CartoucheFolderRetryTests.swift
//  CartoucheCoreTests
//
//  The games folders Cartouche found gone (Sources/CartoucheFolderRetry.swift):
//  it read one again each time it came back and reported each time, 55
//  to 66 times a day on one copy (the project's audit of 19 December 2026,
//  B2). The places are names here; Cartouche's are its storage places.
//

import XCTest
@testable import CartoucheCore

final class CartoucheFolderRetryTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    /// A minute after the first time, ten after the second, then an hour
    /// after each other.
    func testCartoucheWaitsLongerEachTime() {
        var retry = CartoucheFolderRetry<String>()
        XCTAssertFalse(retry.waits("Games", at: start))
        XCTAssertNil(retry.nextTry("Games"))
        XCTAssertTrue(retry.noteGone("Games", at: start))
        XCTAssertTrue(retry.waits("Games", at: start.addingTimeInterval(59)))
        XCTAssertFalse(retry.waits("Games", at: start.addingTimeInterval(60)))
        let second = start.addingTimeInterval(60)
        XCTAssertFalse(retry.noteGone("Games", at: second))
        XCTAssertEqual(retry.nextTry("Games"), second.addingTimeInterval(600))
        var last = second.addingTimeInterval(600)
        for _ in 0..<5 {
            XCTAssertFalse(retry.noteGone("Games", at: last))
            XCTAssertEqual(retry.nextTry("Games"), last.addingTimeInterval(3_600))
            last = last.addingTimeInterval(3_600)
        }
        XCTAssertEqual(retry.gone["Games"]?.times, 7)
    }

    /// Found gone again a day long: 27 tries, not one each time Cartouche
    /// came back, and one report.
    func testADayOfComingBack() {
        var retry = CartoucheFolderRetry<String>()
        var tries = 0
        var reports = 0
        // Cartouche comes back every two minutes.
        for minute in stride(from: 0, to: 24 * 60, by: 2) {
            let now = start.addingTimeInterval(TimeInterval(minute * 60))
            guard !retry.waits("Games", at: now) else { continue }
            tries += 1
            if retry.noteGone("Games", at: now) { reports += 1 }
        }
        XCTAssertEqual(reports, 1)
        XCTAssertLessThanOrEqual(tries, 26)
        XCTAssertGreaterThanOrEqual(tries, 24)
    }

    /// A folder read again is as if it had never gone: the next time it
    /// goes, Cartouche reports it, waits a minute, and asks again.
    func testAFolderReadAgainStartsOver() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Games", at: start)
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        retry.noteAsked("Games")
        retry.noteRead("Games")
        XCTAssertFalse(retry.waits("Games", at: start.addingTimeInterval(61)))
        XCTAssertNil(retry.toAsk(among: ["Games"]))
        XCTAssertTrue(retry.noteGone("Games", at: start.addingTimeInterval(120)))
        XCTAssertEqual(retry.nextTry("Games"), start.addingTimeInterval(180))
        XCTAssertEqual(retry.toAsk(among: ["Games"]), "Games")
    }

    /// Cartouche asks once about each folder found gone, the first of the
    /// player's folders first.
    func testCartoucheAsksOnceAboutEachFolder() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Other", at: start)
        retry.noteGone("Games", at: start)
        XCTAssertEqual(retry.toAsk(among: ["Games", "Other", "Third"]), "Games")
        retry.noteAsked("Games")
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        XCTAssertEqual(retry.toAsk(among: ["Games", "Other", "Third"]), "Other")
        retry.noteAsked("Other")
        XCTAssertNil(retry.toAsk(among: ["Games", "Other", "Third"]))
        retry.noteAsked("Third")
        XCTAssertNil(retry.gone["Third"])
    }

    /// A folder the player stopped using is forgotten.
    func testAFolderNoLongerUsedIsForgotten() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Games", at: start)
        retry.noteGone("Other", at: start)
        retry.keep(only: ["Other"])
        XCTAssertNil(retry.gone["Games"])
        XCTAssertNotNil(retry.gone["Other"])
        XCTAssertNil(retry.toAsk(among: ["Games"]))
    }

    /// Kept between starts of Cartouche, as JSON.
    func testItIsKeptAsCartoucheClosesAndOpens() throws {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Games", at: start)
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        retry.noteAsked("Games")
        let read = try JSONDecoder().decode(CartoucheFolderRetry<String>.self, from: JSONEncoder().encode(retry))
        XCTAssertEqual(read, retry)
        XCTAssertTrue(read.waits("Games", at: start.addingTimeInterval(600)))
        XCTAssertNil(read.toAsk(among: ["Games"]))
    }
}
