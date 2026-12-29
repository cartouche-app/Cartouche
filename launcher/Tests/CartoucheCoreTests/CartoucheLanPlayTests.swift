//
//  CartoucheLanPlayTests.swift
//  CartoucheCoreTests
//
//  Whether a game starts looking for other players on the Wi-Fi: with
//  nxnative's LAN play, as the player chose it or as the game's env files
//  set it.
//

import XCTest
@testable import CartoucheCore

final class CartoucheLanPlayTests: XCTestCase {
    /// A game's choices, as its preferences keep them.
    private final class Choices: CartoucheGameChoices {
        private var values: [String: String]
        init(_ values: [String: String] = [:]) { self.values = values }
        func string(forKey key: String) -> String? { values[key] }
        func data(forKey key: String) -> Data? { nil }
        func set(_ value: Any?, forKey key: String) { values[key] = value as? String }
    }

    private let on = Choices(["launcher.DM_NETWORK": "lan"])

    func testOffUntilThePlayerTurnsItOn() {
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: nil, fixed: [:]), "a game that never started")
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: Choices(), fixed: [:]))
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: Choices(["launcher.DM_NETWORK": "off"]), fixed: [:]))
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: Choices(["launcher.DM_LAN_PEERS": "lan"]), fixed: [:]))
        XCTAssertTrue(CartoucheLanPlay.isOn(choices: on, fixed: [:]))
    }

    func testAnEnvFileWinsOverTheChoice() {
        XCTAssertTrue(CartoucheLanPlay.isOn(choices: nil, fixed: ["DM_NETWORK": "lan"]))
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: on, fixed: ["DM_NETWORK": "off"]))
        // nxnative's other value, an env file's alone, looks for nobody.
        XCTAssertFalse(CartoucheLanPlay.isOn(choices: on, fixed: ["DM_NETWORK": "online"]))
        XCTAssertTrue(CartoucheLanPlay.isOn(choices: on, fixed: ["DM_MIC": "1"]))
    }
}
