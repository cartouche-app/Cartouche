//
//  CartoucheHomeButtonTests.swift
//  CartoucheCoreTests
//
//  Where a controller's Home button goes while Cartouche is in front, as
//  iOS 27's Home button settings say (Sources/CartoucheHomeButton.swift,
//  decision 180): to Cartouche once the player has put it in Home Button
//  Overrides, to Apple's Games otherwise, whatever Cartouche asks.
//
//  Without it, Cartouche said that the controller's Home button brings
//  back the console on an iPhone where iOS opened Apple's Games overlay
//  instead, and the player had no way to know why.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheHomeButtonTests: XCTestCase {
    func testAnAppInHomeButtonOverridesGetsTheHomeButton() {
        // GCControllerHomeButtonSettingInAppActionDefer.
        XCTAssertEqual(CartoucheHomeButton(inAppAction: 1), .cartouche)
        // ...Disabled, the Mac's: the system does nothing with it.
        XCTAssertEqual(CartoucheHomeButton(inAppAction: Int.max), .cartouche)
    }

    func testOtherwiseIOSKeepsItForApplesGames() {
        // GCControllerHomeButtonSettingInAppActionDefault: the system's own
        // action, whatever the app asks.
        XCTAssertEqual(CartoucheHomeButton(inAppAction: 0), .apple)
    }

    func testWhatIOSDoesNotSayIsNotKnown() {
        // ...Unavailable, and a value iOS may add later.
        XCTAssertEqual(CartoucheHomeButton(inAppAction: -1), .unknown)
        XCTAssertEqual(CartoucheHomeButton(inAppAction: 2), .unknown)
    }

    func testTheJournalSaysWhereItGoes() {
        XCTAssertEqual(CartoucheHomeButton.apple.journal(of: "Donkey Kong Bananza"),
                       "Donkey Kong Bananza: iOS keeps the controller's Home button for Apple's Games: Cartouche is not in Home Button Overrides")
        XCTAssertEqual(CartoucheHomeButton.cartouche.journal(of: "Donkey Kong Bananza"),
                       "Donkey Kong Bananza: the controller's Home button comes to Cartouche, which is in Home Button Overrides")
        XCTAssertNil(CartoucheHomeButton.unknown.journal(of: "Donkey Kong Bananza"))
    }
}
