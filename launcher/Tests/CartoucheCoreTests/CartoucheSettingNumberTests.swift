//
//  CartoucheSettingNumberTests.swift
//  CartoucheCoreTests
//
//  The options of a game's settings list that are a number alone
//  (Sources/CartoucheSettingNumber.swift), in the reader's digits and
//  signs: a stick's dead zone, a share, and the startup shader limit, a
//  count, as nxnative lists them at its commit 5b42b6d3 (4 December 2026);
//  any other option has words. Where a language puts a space, its ICU
//  puts a no-break space, narrow or not: the tests take either.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheSettingNumberTests: XCTestCase {
    private let english = Locale(identifier: "en_US")
    private let french = Locale(identifier: "fr_FR")
    private let spanish = Locale(identifier: "es_ES")
    private let german = Locale(identifier: "de_DE")

    /// TEXT with a plain space for each no-break one.
    private func spaced(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    func testAStickDeadZoneIsAShareInTheReadersSigns() {
        XCTAssertEqual(CartoucheSettingNumber.text("15%", locale: english), "15%")
        XCTAssertEqual(spaced(CartoucheSettingNumber.text("15%", locale: french)), "15 %")
        XCTAssertEqual(spaced(CartoucheSettingNumber.text("15%", locale: spanish)), "15 %")
        XCTAssertEqual(spaced(CartoucheSettingNumber.text("15%", locale: german)), "15 %")
        // Never apart from its sign: a no-break space where there is one.
        XCTAssertFalse(CartoucheSettingNumber.text("5%", locale: french)?.contains(" ") ?? true)
    }

    func testAShaderCountIsInTheReadersDigits() {
        XCTAssertEqual(CartoucheSettingNumber.text("12000", locale: english), "12,000")
        XCTAssertEqual(spaced(CartoucheSettingNumber.text("12000", locale: french)), "12 000")
        XCTAssertEqual(CartoucheSettingNumber.text("12000", locale: spanish), "12.000")
        XCTAssertEqual(CartoucheSettingNumber.text("30000", locale: german), "30.000")
        XCTAssertEqual(spaced(CartoucheSettingNumber.text("3000", locale: french)), "3 000")
    }

    /// Every option of nxnative's list at 5b42b6d3 that is a number: the
    /// dead zones of both sticks and the startup shader limit's counts.
    func testEveryNumberOfNxnativesListIsWrittenInFrench() {
        let shares = ["5%", "10%", "15%", "20%", "25%", "30%", "40%", "50%"]
        XCTAssertEqual(shares.map { spaced(CartoucheSettingNumber.text($0, locale: french)) },
                       ["5 %", "10 %", "15 %", "20 %", "25 %", "30 %", "40 %", "50 %"])
        let counts = ["3000", "6000", "12000", "20000", "30000"]
        XCTAssertEqual(counts.map { spaced(CartoucheSettingNumber.text($0, locale: french)) },
                       ["3 000", "6 000", "12 000", "20 000", "30 000"])
    }

    /// An option with words, or a number with a unit or a sign of its
    /// own, is the words' to say (CartoucheText.gameSettingText).
    func testAnyOtherOptionHasWords() {
        for name in ["Default", "Off", "No limit", "60 fps", "720p", "4K", "16x", "16:9 (Switch)", "MacBook (16:10)",
                     "BT.2446", "1.5", "-5", "5 %", "%", "", "５%", "½"] {
            XCTAssertNil(CartoucheSettingNumber.text(name, locale: french), name)
        }
    }
}
