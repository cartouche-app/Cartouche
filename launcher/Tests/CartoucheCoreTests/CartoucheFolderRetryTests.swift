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

    /// A folder read again starts over: the next time it goes, Cartouche
    /// reports it and waits a minute.
    func testAFolderReadAgainStartsOver() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Games", at: start)
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        XCTAssertFalse(retry.isRead("Games"))
        retry.noteRead("Games")
        XCTAssertTrue(retry.isRead("Games"))
        XCTAssertFalse(retry.waits("Games", at: start.addingTimeInterval(61)))
        XCTAssertNil(retry.toAsk(among: ["Games"]))
        XCTAssertTrue(retry.noteGone("Games", at: start.addingTimeInterval(120)))
        XCTAssertFalse(retry.isRead("Games"))
        XCTAssertEqual(retry.nextTry("Games"), start.addingTimeInterval(180))
    }

    /// Never read since Cartouche was installed, as after it was installed
    /// again: only the player can have iOS open it, and Cartouche asks at
    /// once.
    func testAFolderNeverReadIsAskedAboutAtOnce() {
        var retry = CartoucheFolderRetry<String>()
        XCTAssertNil(retry.toAsk(among: ["Games"]))
        retry.noteGone("Games", at: start)
        XCTAssertEqual(retry.toAsk(among: ["Games"]), "Games")
    }

    /// Read before: its drive may be back in a moment, and Cartouche asks
    /// the second time in a row only.
    func testAFolderReadBeforeIsAskedAboutTheSecondTime() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteRead("Games")
        retry.noteGone("Games", at: start)
        XCTAssertNil(retry.toAsk(among: ["Games"]))
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        XCTAssertEqual(retry.toAsk(among: ["Games"]), "Games")
    }

    /// It came back by itself, as on a drive plugged in to play: Cartouche
    /// never asks about it again, however often it goes.
    func testAFolderThatCameBackIsNotAskedAboutAgain() {
        var retry = CartoucheFolderRetry<String>()
        retry.noteRead("Games")
        for day in 0..<5 {
            let gone = start.addingTimeInterval(TimeInterval(day) * 86_400)
            XCTAssertTrue(retry.noteGone("Games", at: gone), "reported each time it goes")
            if day > 0 {
                retry.noteGone("Games", at: gone.addingTimeInterval(60))
                XCTAssertNil(retry.toAsk(among: ["Games"]), "day \(day)")
            }
            retry.noteRead("Games")
        }
        // Another folder beside it is asked about as ever.
        retry.noteGone("Games", at: start.addingTimeInterval(9 * 86_400))
        retry.noteGone("Other", at: start.addingTimeInterval(9 * 86_400))
        XCTAssertEqual(retry.toAsk(among: ["Games", "Other"]), "Other")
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
        retry.noteRead("Games")
        retry.noteRead("Third")
        retry.keep(only: ["Other"])
        XCTAssertNil(retry.gone["Games"])
        XCTAssertNotNil(retry.gone["Other"])
        XCTAssertNil(retry.toAsk(among: ["Games"]))
        XCTAssertTrue(retry.read.isEmpty)
        XCTAssertTrue(retry.back.isEmpty)
    }

    /// Kept between starts of Cartouche, as JSON.
    func testItIsKeptAsCartoucheClosesAndOpens() throws {
        var retry = CartoucheFolderRetry<String>()
        retry.noteGone("Games", at: start)
        retry.noteGone("Games", at: start.addingTimeInterval(60))
        retry.noteAsked("Games")
        retry.noteGone("Drive", at: start)
        retry.noteRead("Drive")
        let read = try JSONDecoder().decode(CartoucheFolderRetry<String>.self, from: JSONEncoder().encode(retry))
        XCTAssertEqual(read, retry)
        XCTAssertTrue(read.waits("Games", at: start.addingTimeInterval(600)))
        XCTAssertNil(read.toAsk(among: ["Games"]))
        XCTAssertEqual(read.read, ["Drive"])
        XCTAssertEqual(read.back, ["Drive"])
    }

    /// What an older Cartouche kept, which counted the folders gone alone:
    /// each keeps its count, and what Cartouche asked is not asked again.
    func testWhatAnOlderCartoucheKeptIsRead() throws {
        let kept = #"{"gone":{"Games":{"times":3,"last":0,"asked":true},"Other":{"times":1,"last":0,"asked":false}}}"#
        let read = try JSONDecoder().decode(CartoucheFolderRetry<String>.self, from: Data(kept.utf8))
        XCTAssertEqual(read.gone["Games"]?.times, 3)
        XCTAssertTrue(read.read.isEmpty)
        XCTAssertTrue(read.back.isEmpty)
        XCTAssertEqual(read.toAsk(among: ["Games", "Other"]), "Other")
    }
}
