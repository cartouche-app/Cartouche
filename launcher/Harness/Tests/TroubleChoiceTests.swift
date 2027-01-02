//
//  TroubleChoiceTests.swift
//  CartoucheHarnessTests
//
//  The answers to What went wrong? on the page of a game's log
//  (CartoucheGameTroubleChoice, decision 280), laid out in the width a list
//  gives them: two beside each other on an iPhone, and each under the last
//  where two would cut their words, on a narrow screen, as iOS makes one
//  with its larger display, or at a large size of text. The gallery's
//  pictures have one width and one size.
//

import SwiftUI
import XCTest
@testable import CartoucheHarness

@available(iOS 17.0, *)
final class TroubleChoiceTests: HarnessCase {
    /// What a list leaves the answers of the width of an iPhone 17 Pro, of
    /// an iPhone SE, and of a screen of 320 points, the larger display's.
    private static let wide: CGFloat = 346, small: CGFloat = 319, narrow: CGFloat = 264

    override func setUp() async throws {
        // Once before the watchdog of HarnessCase looks after the main
        // thread, where SwiftUI looks up every type of a view the first
        // time it lays it out (SettingRowTests.swift).
        _ = height(in: Self.wide)
        try await super.setUp()
    }

    /// Each answer is 48 points high or more, and 8 from the next.
    func testTwoAnswersAreBesideEachOtherOnlyWhereTheirWordsFit() {
        let threeRows: CGFloat = 3 * 48 + 2 * 8, sixRows: CGFloat = 6 * 48 + 5 * 8
        XCTAssertEqual(height(in: Self.wide), threeRows, accuracy: 1)
        XCTAssertEqual(height(in: Self.small), threeRows, accuracy: 1)
        XCTAssertEqual(height(in: Self.narrow), sixRows, accuracy: 1)
        XCTAssertGreaterThan(height(in: Self.wide, text: .accessibility2), sixRows, "at a size of Accessibility's")
    }

    /// How high the answers are in WIDTH, with the player's text at SIZE.
    private func height(in width: CGFloat, text size: DynamicTypeSize = .large) -> CGFloat {
        let answers = CartoucheGameTroubleChoice(trouble: .constant(.crash)).environment(\.dynamicTypeSize, size)
        return UIHostingController(rootView: answers)
            .sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}
