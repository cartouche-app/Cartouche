//
//  CartoucheUpdateWaitTests.swift
//  CartoucheCoreTests
//
//  What an update of Cartouche that failed waits for, to start again by
//  itself, once (Sources/CartoucheUpdateWait.swift, decision 240).
//

import XCTest
@testable import CartoucheCore

final class CartoucheUpdateWaitTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Why an update failed, as Cartouche reads what the built-in SideStore
    /// left (CartoucheSideStoreOutcome), the tunnel up or down as it failed
    /// (VPN).
    private func updateFailure(_ fields: [String: Any], vpn: Bool?) throws -> CartoucheFailure {
        var written: [String: Any] = ["version": 1, "action": "update", "ok": false, "percent": 5,
                                      "date": Int(now.timeIntervalSince1970) - 30]
        written.merge(fields) { _, new in new }
        let data = try JSONSerialization.data(withJSONObject: written)
        let outcome = try XCTUnwrap(CartoucheSideStoreOutcome(data: data, expecting: .update, now: now))
        return CartoucheFailure.sideStore(outcome: outcome, message: "Failed to update Cartouche", fraction: 0.05,
                                          seconds: 2, vpn: vpn, pairing: true)
    }

    /// The tunnel down as SideStore looked for this iPhone, as the updates
    /// of 14 copies failed from December 10 to 19: noVPN, SideStore finding
    /// no tunnel; noDevice, this iPhone not answering; a transfer that
    /// broke as the tunnel went down, at 75 %.
    func testAnUpdateThatFailedWithTheTunnelDownWaitsForIt() throws {
        let noTunnel = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noVPN",
                                          "reason": "noTunnel", "codes": "SideStore.OperationError 19"], vpn: false)
        XCTAssertEqual(CartoucheUpdateWait.of(noTunnel, automatic: false), .tunnel)
        let noPeer = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noDevice",
                                        "reason": "noPeer", "codes": "SideStore.OperationError 18"], vpn: false)
        XCTAssertEqual(CartoucheUpdateWait.of(noPeer, automatic: false), .tunnel)
        let dropped = try updateFailure(["stage": "SendApp", "family": "minimuxer", "kind": "rwAfc", "percent": 75,
                                         "codes": "Minimuxer.MinimuxerError 35"], vpn: false)
        XCTAssertEqual(CartoucheUpdateWait.of(dropped, automatic: false), .tunnel)
    }

    /// Once: the update Cartouche started again by itself, failing the same
    /// way, leaves the card as before, so that it never starts over and over.
    func testAnUpdateStartedAgainByItselfWaitsNoMore() throws {
        let noTunnel = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noVPN",
                                          "reason": "noTunnel"], vpn: false)
        XCTAssertNil(CartoucheUpdateWait.of(noTunnel, automatic: true))
    }

    /// Nothing that Cartouche can see come back: this iPhone not answering
    /// through a tunnel that was up, Wi-Fi, the pairing file, which only the
    /// computer puts back, and an error of Apple's.
    func testOtherFailuresWaitForNothing() throws {
        let silent = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noDevice",
                                        "reason": "noPeer"], vpn: true)
        XCTAssertNil(CartoucheUpdateWait.of(silent, automatic: false))
        let noWiFi = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noConnection",
                                        "reason": "noWiFi"], vpn: false)
        XCTAssertNil(CartoucheUpdateWait.of(noWiFi, automatic: false))
        let pairing = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "invalidPairingFile",
                                         "reason": "handshake"], vpn: false)
        XCTAssertNil(CartoucheUpdateWait.of(pairing, automatic: false))
        let olderPairing = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noVPN",
                                              "reason": "noIPsec"], vpn: false)
        XCTAssertNil(CartoucheUpdateWait.of(olderPairing, automatic: false))
        let apple = try updateFailure(["stage": "VerifyCertificate", "family": "server", "apple": -1], vpn: false)
        XCTAssertNil(CartoucheUpdateWait.of(apple, automatic: false))
        // A failure that does not say whether the tunnel was up, as the
        // update left unfinished when Cartouche opens again.
        let unknown = try updateFailure(["stage": "FetchSource", "family": "operation", "kind": "noVPN"], vpn: nil)
        XCTAssertNil(CartoucheUpdateWait.of(unknown, automatic: false))
        // Before SideStore: the source, or LiveContainer's bridge.
        XCTAssertNil(CartoucheUpdateWait.of(CartoucheFailure(.bridgeMissing, stage: "start"), automatic: false))
        XCTAssertNil(CartoucheUpdateWait.of(CartoucheFailure(.offline, stage: "source"), automatic: false))
    }

    /// Back up, with Cartouche in front: iOS installs the new version once
    /// Cartouche has left the screen, which it does itself, from the front.
    func testItStartsAgainOnceTheTunnelIsUpWithCartoucheInFront() {
        XCTAssertTrue(CartoucheUpdateWait.tunnel.startsAgain(tunnelUp: true, inFront: true))
        XCTAssertFalse(CartoucheUpdateWait.tunnel.startsAgain(tunnelUp: false, inFront: true))
        XCTAssertFalse(CartoucheUpdateWait.tunnel.startsAgain(tunnelUp: true, inFront: false))
    }

    /// The names the game measurements send, which telemetry/README.md
    /// gives.
    func testTheFieldsKeepTheirNames() {
        XCTAssertEqual(CartoucheUpdateWait.field, "waits")
        XCTAssertEqual(CartoucheUpdateWait.automaticField, "automatic")
        XCTAssertEqual(CartoucheUpdateWait.tunnel.rawValue, "tunnel")
    }
}
