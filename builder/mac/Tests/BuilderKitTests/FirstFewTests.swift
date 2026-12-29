//
//  FirstFewTests.swift
//  BuilderKitTests
//
//  How much of a long list shows at first (FirstFew.swift).
//

import XCTest
@testable import BuilderKit

final class FirstFewTests: XCTestCase {
    func testAShortListShowsWhole() {
        XCTAssertEqual([0, 1, 4].map { FirstFew.shown(of: $0, most: 4) }, [0, 1, 4])
    }

    /// "Show the 1 others" stood in the place of the one it hid.
    func testALineNeverStandsForASingleOne() {
        XCTAssertEqual(FirstFew.shown(of: 5, most: 4), 5)
        for count in 0...30 {
            XCTAssertNotEqual(count - FirstFew.shown(of: count, most: 4), 1, "\(count)")
        }
    }

    func testALongOneShowsItsFirstFew() {
        XCTAssertEqual([6, 7, 30].map { FirstFew.shown(of: $0, most: 4) }, [4, 4, 4])
        XCTAssertEqual(FirstFew.shown(of: 5, most: 3), 3)
    }
}
