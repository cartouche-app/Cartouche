//
//  ComebackReadsTests.swift
//  BuilderKitTests
//
//  When the app reads the dumps and the games folder again as the player
//  comes back to it (ComebackReads.swift): a game put there from the Finder
//  showed only at the next look, up to six hours later. And when it checks
//  nxnative again then.
//

import Foundation
import XCTest
@testable import BuilderKit

final class ComebackReadsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_794_486_000)

    func testReadsAgainAtMostOnceInTenSeconds() {
        var reads = ComebackReads()
        reads.read(at: start)
        XCTAssertFalse(reads.comeBack(at: start + 3), "the read as the app opens counts")
        XCTAssertTrue(reads.comeBack(at: start + 10))
        XCTAssertFalse(reads.comeBack(at: start + 19.9))
        XCTAssertTrue(reads.comeBack(at: start + 20))
        XCTAssertTrue(reads.comeBack(at: start + 3_600))
    }

    func testTheFirstComingBackReads() {
        var reads = ComebackReads()
        XCTAssertTrue(reads.comeBack(at: start))
        XCTAssertFalse(reads.comeBack(at: start + 1))
    }

    /// A Mac opened without a network, or that slept for days with the app
    /// open, is behind nxnative until the player comes back.
    func testNxnativeIsCheckedAgainWhenItWasNotReachedForLong() {
        let six: TimeInterval = 6 * 3_600
        let library = Library(checked: "2026-11-12T06:20:00+00:00")
        let checked = Date(timeIntervalSince1970: 1_794_464_400)
        XCTAssertEqual(library.checked.flatMap(ISODate.parse), checked)
        XCTAssertFalse(library.isDueForACheck(after: six, at: checked))
        XCTAssertFalse(library.isDueForACheck(after: six, at: checked + six))
        XCTAssertTrue(library.isDueForACheck(after: six, at: checked + six + 1))
        // Never reached; and a clock put back since.
        XCTAssertTrue(Library().isDueForACheck(after: six, at: checked))
        XCTAssertTrue(Library(checked: "yesterday").isDueForACheck(after: six, at: checked))
        XCTAssertTrue(library.isDueForACheck(after: six, at: checked - 86_400))
    }

    func testAnotherInterval() {
        var reads = ComebackReads(interval: 60)
        reads.read(at: start)
        XCTAssertFalse(reads.comeBack(at: start + 59))
        XCTAssertTrue(reads.comeBack(at: start + 60))
    }
}
