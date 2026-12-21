//
//  CartoucheVPNTests.swift
//  CartoucheCoreTests
//
//  How Cartouche tells that LocalDevVPN is connected
//  (Sources/CartoucheVPN.swift): its tunnel, utun<n> with an address in
//  10.7.0.0/16, as SideStore's onboarding reads it. When Cartouche has it
//  connect by itself, and how long it waits for it (CartoucheVPNConnect).
//  What Cartouche asks of WireGuard's tunnel until it has worked once, and
//  where the share sheet sent it (CartoucheTunnelRule,
//  CartoucheTunnelShare, decision 239).
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheVPNTests: XCTestCase {
    func testLocalDevVPNsTunnelIsSeen() {
        let interfaces: [CartoucheVPN.Interface] = [
            .init(name: "lo0", address: "127.0.0.1"),
            .init(name: "en0", address: "192.168.1.20"),
            .init(name: "utun4", address: "10.7.0.10"),
        ]
        XCTAssertTrue(CartoucheVPN.hasTunnel(interfaces))
    }

    func testAnotherVPNOrNetworkIsNotLocalDevVPN() {
        let interfaces: [CartoucheVPN.Interface] = [
            .init(name: "utun0", address: "10.8.0.2"),
            .init(name: "en0", address: "10.7.0.5"),
            .init(name: "ipsec0", address: "10.7.0.9"),
        ]
        XCTAssertFalse(CartoucheVPN.hasTunnel(interfaces))
        XCTAssertFalse(CartoucheVPN.hasTunnel([]))
    }

    // MARK: LocalDevVPN or WireGuard

    /// LocalDevVPN left the App Store on December 9, 2026: WireGuard takes
    /// its place with SideStore's tunnel, whose address tells it apart, and
    /// which counts as connected as LocalDevVPN's does.
    func testWireGuardsTunnelIsToldApart() {
        let wireGuard: [CartoucheVPN.Interface] = [
            .init(name: "en0", address: "192.168.1.20"),
            .init(name: "utun5", address: "10.7.0.10"),
        ]
        XCTAssertTrue(CartoucheTunnelApp.hasWireGuardTunnel(wireGuard))
        XCTAssertTrue(CartoucheVPN.hasTunnel(wireGuard), "SideStore goes through it as through LocalDevVPN's")
        // LocalDevVPN's own addresses, since its 1.2 and before.
        XCTAssertFalse(CartoucheTunnelApp.hasWireGuardTunnel([.init(name: "utun4", address: "10.7.1.1")]))
        XCTAssertFalse(CartoucheTunnelApp.hasWireGuardTunnel([.init(name: "utun4", address: "10.7.0.0")]))
        // The address on another interface than a tunnel's.
        XCTAssertFalse(CartoucheTunnelApp.hasWireGuardTunnel([.init(name: "en0", address: "10.7.0.10")]))
        XCTAssertEqual(CartoucheTunnelApp.wireGuardAddress, "10.7.0.10")
    }

    func testTheAppThisIPhoneGoesThrough() {
        let wireGuard: [CartoucheVPN.Interface] = [.init(name: "utun5", address: "10.7.0.10")]
        let localDevVPN: [CartoucheVPN.Interface] = [.init(name: "utun4", address: "10.7.1.1")]
        // WireGuard's tunnel up: WireGuard, LocalDevVPN on this iPhone or not.
        XCTAssertEqual(CartoucheTunnelApp.current(interfaces: wireGuard, localDevVPNInstalled: true), .wireGuard)
        XCTAssertEqual(CartoucheTunnelApp.current(interfaces: wireGuard, localDevVPNInstalled: false), .wireGuard)
        // Otherwise LocalDevVPN, which Cartouche connects by itself, as long
        // as the player has it.
        XCTAssertEqual(CartoucheTunnelApp.current(interfaces: localDevVPN, localDevVPNInstalled: true), .localDevVPN)
        XCTAssertEqual(CartoucheTunnelApp.current(interfaces: [], localDevVPNInstalled: true), .localDevVPN)
        // Without LocalDevVPN, which can no longer be had: WireGuard.
        XCTAssertEqual(CartoucheTunnelApp.current(interfaces: [], localDevVPNInstalled: false), .wireGuard)
        XCTAssertEqual(CartoucheTunnelApp.localDevVPN.name, "LocalDevVPN")
        XCTAssertEqual(CartoucheTunnelApp.wireGuard.name, "WireGuard")
    }

    // MARK: WireGuard's tunnel, until it has worked

    /// The guide's first step: from December 10 to 19, 2026, new copies
    /// that went through WireGuard signed in without its tunnel, as the
    /// Cartouche Installer had registered the iPhone, and the step said it
    /// was done; they could not renew themselves a week later. Through
    /// WireGuard, the step waits for the tunnel to have worked once
    /// (decision 239); through LocalDevVPN, which Cartouche connects by
    /// itself, nothing changes.
    func testWireGuardsStepWaitsForItsTunnelToHaveWorked() {
        func done(_ app: CartoucheTunnelApp, connected: Bool = false, worked: Bool = false, signedIn: Bool = true,
                  deviceLeft: Bool = false, signInUnfinished: Bool = false) -> Bool {
            CartoucheTunnelRule.stepIsDone(app: app, connected: connected, worked: worked, signedIn: signedIn,
                                           deviceLeft: deviceLeft, signInUnfinished: signInUnfinished)
        }
        XCTAssertFalse(done(.wireGuard), "signed in, the tunnel never up")
        XCTAssertTrue(done(.wireGuard, worked: true))
        XCTAssertTrue(done(.wireGuard, connected: true))
        XCTAssertTrue(done(.localDevVPN), "LocalDevVPN was on when the sign-in counted")
        // Up now, whatever else.
        XCTAssertTrue(done(.wireGuard, connected: true, signedIn: false))
        XCTAssertTrue(done(.localDevVPN, connected: true, deviceLeft: true))
        // Not signed in yet, this iPhone left to register, or a sign-in
        // that stopped before the certificate: the tunnel is needed again.
        for app in CartoucheTunnelApp.allCases {
            XCTAssertFalse(done(app, worked: true, signedIn: false), "\(app)")
            XCTAssertFalse(done(app, worked: true, deviceLeft: true), "\(app)")
            XCTAssertFalse(done(app, worked: true, signInUnfinished: true), "\(app)")
        }
    }

    /// The home brings the player back to the tunnel while WireGuard's has
    /// never worked on a copy that renews itself with an Apple ID; not for
    /// LocalDevVPN, nor a certificate of the player's own, nor a copy that
    /// Cartouche for Mac renews without it (decision 239).
    func testTheHomeAsksForWireGuardsTunnelUntilItWorks() {
        XCTAssertTrue(CartoucheTunnelRule.isLeft(app: .wireGuard, worked: false, appleID: true, byMac: false))
        XCTAssertFalse(CartoucheTunnelRule.isLeft(app: .wireGuard, worked: true, appleID: true, byMac: false))
        XCTAssertFalse(CartoucheTunnelRule.isLeft(app: .localDevVPN, worked: false, appleID: true, byMac: false))
        XCTAssertFalse(CartoucheTunnelRule.isLeft(app: .wireGuard, worked: false, appleID: false, byMac: false))
        XCTAssertFalse(CartoucheTunnelRule.isLeft(app: .wireGuard, worked: false, appleID: true, byMac: true))
    }

    /// Where the share sheet of Add Cartouche's tunnel sent it, as iOS
    /// names the activity the player chose: an app, WireGuard among them,
    /// which takes a copy of the file; Files or iCloud Drive; anything
    /// else. Never the app's name, nor an extension's identifier
    /// (decision 239).
    func testTheShareSheetSaysWhereTheTunnelWent() {
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.UIKit.activity.RemoteOpenInApplication-ByCopy"), "app")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.UIKit.activity.RemoteOpenInApplication"), "app")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.DocumentManagerUICore.SaveToFiles"), "files")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.CloudDocsUI.AddToiCloudDrive"), "files")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.UIKit.activity.AirDrop"), "other")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.apple.UIKit.activity.Mail"), "other")
        XCTAssertEqual(CartoucheTunnelShare.kind("com.example.notes.share"), "other")
        // Cancelled, or nothing chosen.
        XCTAssertNil(CartoucheTunnelShare.kind(nil))
        XCTAssertNil(CartoucheTunnelShare.kind(""))
        XCTAssertEqual(CartoucheTunnelShare.kinds, ["app", "files", "other"])
    }

    func testThisMachinesInterfacesAreRead() {
        // Every Mac has its loopback up, with its IPv4 address.
        XCTAssertTrue(CartoucheVPN.interfaces().contains { $0.name == "lo0" && $0.address == "127.0.0.1" })
    }

    // MARK: Having LocalDevVPN connect

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func situation(connected: Bool = false, installed: Bool = true, inFront: Bool = true,
                           playerAsked: Bool = true, gameRunning: Bool = false,
                           lastAutomaticOpen: Date? = nil) -> CartoucheVPNConnect.Situation {
        CartoucheVPNConnect.Situation(connected: connected, installed: installed, inFront: inFront,
                                      playerAsked: playerAsked, gameRunning: gameRunning,
                                      lastAutomaticOpen: lastAutomaticOpen)
    }

    func testWhatNeedsLocalDevVPNHasItConnect() {
        // Up to 0.12.1, the sign-in, Renew now and an update waited for
        // the player to connect it in its own app.
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(), at: now), .open)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: false), at: now), .open)
    }

    func testConnectedGoesOnAtOnce() {
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(connected: true), at: now), .goOn)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(connected: true, installed: false, inFront: false), at: now), .goOn)
    }

    func testNothingOpensWithoutLocalDevVPNOrFromTheBackground() {
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(installed: false), at: now), .leave)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(inFront: false), at: now), .leave)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(inFront: false, playerAsked: false), at: now), .leave)
    }

    func testCartoucheOpensItByItselfOnceInAWhile() {
        let lately = now.addingTimeInterval(-CartoucheVPNConnect.automaticSpacing + 60)
        let long = now.addingTimeInterval(-CartoucheVPNConnect.automaticSpacing - 60)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: false, lastAutomaticOpen: lately), at: now), .leave)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: false, lastAutomaticOpen: long), at: now), .open)
        // The player's tap opens it whenever Cartouche last did.
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: true, lastAutomaticOpen: lately), at: now), .open)
        // A clock that went back holds nothing back.
        let ahead = now.addingTimeInterval(3_600)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: false, lastAutomaticOpen: ahead), at: now), .open)
    }

    func testNeverByItselfOverAGameBehindTheConsole() {
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: false, gameRunning: true), at: now), .leave)
        XCTAssertEqual(CartoucheVPNConnect.decide(situation(playerAsked: true, gameRunning: true), at: now), .open)
    }

    func testTheURLBringsCartoucheBack() throws {
        // LocalDevVPN opens "<scheme>://" a second after it starts connecting.
        let url = try XCTUnwrap(CartoucheVPNConnect.enableURL(returningTo: "cartouche"))
        XCTAssertEqual(url.absoluteString, "localdevvpn://enable?scheme=cartouche")
        // A second copy of Cartouche, as LiveContainer numbers its scheme.
        XCTAssertEqual(CartoucheVPNConnect.enableURL(returningTo: "cartouche2")?.absoluteString,
                       "localdevvpn://enable?scheme=cartouche2")
        // LocalDevVPN builds "<scheme>://" with no check: never a scheme it
        // could not open, nor one that would carry more than a scheme.
        XCTAssertNil(CartoucheVPNConnect.enableURL(returningTo: ""))
        XCTAssertNil(CartoucheVPNConnect.enableURL(returningTo: "2cartouche"))
        XCTAssertNil(CartoucheVPNConnect.enableURL(returningTo: "cartouche://x"))
        XCTAssertNil(CartoucheVPNConnect.enableURL(returningTo: "car touche"))
        XCTAssertNil(CartoucheVPNConnect.enableURL(returningTo: "cartouche&scheme=other"))
    }

    func testTheWaitGoesOnOnceConnected() {
        var wait = CartoucheVPNConnect.Wait(started: now)
        XCTAssertEqual(wait.next(connected: false, inFront: true, at: now.addingTimeInterval(0.5)), .keepWaiting)
        XCTAssertEqual(wait.next(connected: true, inFront: true, at: now.addingTimeInterval(1)), .goOn)
    }

    func testTheWaitStopsAfterItsTimeInFront() {
        var wait = CartoucheVPNConnect.Wait(started: now)
        var time = now
        var next = CartoucheVPNConnect.Wait.Next.keepWaiting
        var looks = 0
        while next == .keepWaiting && looks < 1_000 {
            time = time.addingTimeInterval(0.5)
            next = wait.next(connected: false, inFront: true, at: time)
            looks += 1
        }
        XCTAssertEqual(next, .stop)
        XCTAssertEqual(time.timeIntervalSince(now), CartoucheVPNConnect.timeout, accuracy: 0.5)
        XCTAssertEqual(wait.seconds, CartoucheVPNConnect.timeout)
    }

    func testAShorterLimit() {
        var wait = CartoucheVPNConnect.Wait(started: now, limit: 1)
        XCTAssertEqual(wait.next(connected: false, inFront: true, at: now.addingTimeInterval(0.5)), .keepWaiting)
        XCTAssertEqual(wait.next(connected: false, inFront: true, at: now.addingTimeInterval(1)), .stop)
    }

    func testTheTimeInLocalDevVPNDoesNotCount() {
        // The player allows LocalDevVPN's configuration, the first time, for
        // as long as they take: Cartouche, suspended, looks again once back.
        var wait = CartoucheVPNConnect.Wait(started: now)
        XCTAssertEqual(wait.next(connected: false, inFront: false, at: now.addingTimeInterval(0.5)), .keepWaiting)
        XCTAssertEqual(wait.next(connected: false, inFront: false, at: now.addingTimeInterval(90)), .keepWaiting)
        XCTAssertEqual(wait.next(connected: false, inFront: true, at: now.addingTimeInterval(300)), .keepWaiting)
        XCTAssertLessThanOrEqual(wait.waited, CartoucheVPNConnect.tick)
        XCTAssertEqual(wait.next(connected: true, inFront: true, at: now.addingTimeInterval(301)), .goOn)
    }

    func testAClockThatGoesBackStillEndsTheWait() {
        var wait = CartoucheVPNConnect.Wait(started: now)
        XCTAssertEqual(wait.next(connected: false, inFront: true, at: now.addingTimeInterval(-3_600)), .keepWaiting)
        var time = now.addingTimeInterval(-3_600)
        var next = CartoucheVPNConnect.Wait.Next.keepWaiting
        var looks = 0
        while next == .keepWaiting && looks < 1_000 {
            time = time.addingTimeInterval(0.5)
            next = wait.next(connected: false, inFront: true, at: time)
            looks += 1
        }
        // It stops after its time in front all the same.
        XCTAssertEqual(next, .stop)
        XCTAssertLessThan(looks, 100)
    }
}
