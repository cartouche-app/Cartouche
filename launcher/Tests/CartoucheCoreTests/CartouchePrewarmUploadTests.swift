//
//  CartouchePrewarmUploadTests.swift
//  CartoucheCoreTests
//
//  nxnative's own sending of a game's shader list follows the measurements
//  switch (Sources/CartouchePrewarmUpload.swift, docs/decisions/185.md):
//  off, the game sends nothing; on again, Cartouche takes back only its own
//  turning off, the player's choice in the gear menu staying.
//

import Foundation
import XCTest
@testable import CartoucheCore

/// A game's preferences in memory.
private final class Choices: CartouchePrewarmChoices {
    var values: [String: Bool] = [:]
    var writes = 0

    func flag(forKey key: String) -> Bool? { values[key] }

    func setFlag(_ value: Bool?, forKey key: String) {
        values[key] = value
        writes += 1
    }
}

/// A game's preferences in a defaults domain, read as nxnative reads them.
private final class Defaults: CartouchePrewarmChoices {
    let defaults: UserDefaults

    init(_ defaults: UserDefaults) { self.defaults = defaults }

    func flag(forKey key: String) -> Bool? { defaults.object(forKey: key) as? Bool }

    func setFlag(_ value: Bool?, forKey key: String) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    /// nxnative's PrewarmUpload.enabled.
    var nxnativeSends: Bool { defaults.object(forKey: "prewarm.upload") as? Bool ?? true }
}

final class CartouchePrewarmUploadTests: XCTestCase {
    /// nxnative's names, as dm/ios/Sources/PrewarmUpload.swift has them.
    func testTheKeyIsNxnatives() {
        XCTAssertEqual(CartouchePrewarmUpload.key, "prewarm.upload")
        XCTAssertNotEqual(CartouchePrewarmUpload.mark, CartouchePrewarmUpload.key)
    }

    /// Measurements on, a game nobody touched sends, as nxnative's default
    /// says: Cartouche writes nothing.
    func testOnLeavesAnUntouchedGameAlone() {
        let choices = Choices()
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: true, in: choices), .none)
        XCTAssertEqual(choices.writes, 0)
        XCTAssertTrue(choices.values.isEmpty)
    }

    /// Measurements off, the game sends nothing, even one the player turned
    /// on in its gear menu; Cartouche marks that it did it.
    func testOffTurnsTheGamesSendingOff() {
        for before: Bool? in [nil, true] {
            let choices = Choices()
            choices.values[CartouchePrewarmUpload.key] = before
            XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: false, in: choices), .turnedOff, "\(String(describing: before))")
            XCTAssertEqual(choices.values[CartouchePrewarmUpload.key], false)
            XCTAssertEqual(choices.values[CartouchePrewarmUpload.mark], true)
        }
    }

    /// Off again at the next start: nothing more to write.
    func testOffTwiceWritesOnce() {
        let choices = Choices()
        CartouchePrewarmUpload.follow(allowed: false, in: choices)
        let writes = choices.writes
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: false, in: choices), .none)
        XCTAssertEqual(choices.writes, writes)
    }

    /// On again, what Cartouche turned off is given back: nxnative's
    /// default, on, holds, and the mark goes.
    func testOnAgainGivesBackWhatCartoucheTurnedOff() {
        let choices = Choices()
        CartouchePrewarmUpload.follow(allowed: false, in: choices)
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: true, in: choices), .givenBack)
        XCTAssertNil(choices.values[CartouchePrewarmUpload.key])
        XCTAssertNil(choices.values[CartouchePrewarmUpload.mark])
    }

    /// A game the player turned off in its gear menu stays off, whether
    /// the measurements go off and on again or not: Cartouche never marks
    /// the player's own choice.
    func testThePlayersOwnOffStays() {
        let choices = Choices()
        choices.values[CartouchePrewarmUpload.key] = false
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: true, in: choices), .none)
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: false, in: choices), .none)
        XCTAssertNil(choices.values[CartouchePrewarmUpload.mark])
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: true, in: choices), .none)
        XCTAssertEqual(choices.values[CartouchePrewarmUpload.key], false)
    }

    /// Turned on in the gear menu while the measurements were off: the next
    /// start turns it off again, the switch winning while it is off.
    func testTheSwitchWinsWhileOff() {
        let choices = Choices()
        CartouchePrewarmUpload.follow(allowed: false, in: choices)
        choices.values[CartouchePrewarmUpload.key] = true
        XCTAssertEqual(CartouchePrewarmUpload.follow(allowed: false, in: choices), .turnedOff)
        XCTAssertEqual(choices.values[CartouchePrewarmUpload.key], false)
    }

    /// In a defaults domain, a Bool, which nxnative reads as one: off
    /// stops its sending, given back it sends again.
    func testNxnativeReadsWhatCartoucheWrites() throws {
        let suite = "CartouchePrewarmUploadTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let game = Defaults(defaults)
        XCTAssertTrue(game.nxnativeSends)
        CartouchePrewarmUpload.follow(allowed: false, in: game)
        XCTAssertFalse(game.nxnativeSends)
        CartouchePrewarmUpload.follow(allowed: true, in: game)
        XCTAssertTrue(game.nxnativeSends)
    }
}
