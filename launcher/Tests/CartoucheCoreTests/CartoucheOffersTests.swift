//
//  CartoucheOffersTests.swift
//  CartoucheCoreTests
//
//  The buttons of the way to a first game the player tapped, and the
//  question to warn before Cartouche expires: their `offer.tapped` and
//  `alerts.asked` events, which the server takes, and which the telemetry's
//  README tells, each offer and each place. The home's offer of a saves
//  folder once the first game ended (decision 178): when it shows, and its
//  `offer.shown` and `offer.taken` events. The steps where new players
//  stop (decision 231): WireGuard's step taken once its tunnel is up, and
//  the first link to Cartouche Cloud. Add Cartouche's tunnel, where the
//  share sheet sent it, and the home's banner on a tunnel that never worked
//  (decision 239).
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheOffersTests: XCTestCase {
    private let context = CartoucheTelemetryContext(install: "8c1f6c2e-7a2f-4e19-8c3d-2f6a9b0e1d7c", cartouche: "0.16.1",
                                                    device: "iPhone19,4", ios: "27.2", language: "en")

    private func report(_ name: String, _ fields: [String: CartoucheTelemetryValue]) -> CartoucheEventReport? {
        CartoucheEventReport(id: "3d9b2f5e-0000-4000-8000-000000000001", seq: 1, context: context, name: name, fields: fields)
    }

    private func assertWords(_ fields: [String: CartoucheTelemetryValue], file: StaticString = #filePath, line: UInt = #line) {
        for (key, value) in fields {
            XCTAssertNotNil(key.range(of: "^[a-zA-Z][a-zA-Z0-9]{0,31}$", options: .regularExpression), key, file: file, line: line)
            if case .text(let text) = value {
                XCTAssertNotNil(text.range(of: "^[a-zA-Z][a-zA-Z0-9]{0,31}$", options: .regularExpression), text, file: file, line: line)
            }
        }
    }

    func testEachTapSaysWhichButtonAndWhere() {
        XCTAssertEqual(CartoucheOffer.howToGetGame.fields(at: .sheet), ["offer": .text("howToGetGame"), "place": .text("sheet")])
        XCTAssertEqual(CartoucheOffer.nightlyHidden.fields(at: .home), ["offer": .text("nightlyHidden"), "place": .text("home")])
        XCTAssertEqual(CartoucheOffer.buildCloud.fields(at: .guide), ["offer": .text("buildCloud"), "place": .text("guide")])
        // The first step of a copy a signing app signed (decision 183), in
        // the guide and in the setup.
        XCTAssertEqual(CartoucheOffer.importCertificate.fields(at: .setup),
                       ["offer": .text("importCertificate"), "place": .text("setup")])
        XCTAssertEqual(CartoucheOffer.ownCertificateIPA.fields(at: .guide),
                       ["offer": .text("ownCertificateIPA"), "place": .text("guide")])
        // The IPA for the player's own certificate, installed without its
        // profile: the same IPA, to sign again with it (decision 236).
        XCTAssertEqual(CartoucheOffer.signWithProfile.fields(at: .setup),
                       ["offer": .text("signWithProfile"), "place": .text("setup")])
        XCTAssertEqual(CartoucheOffer.noP12.fields(at: .guide), ["offer": .text("noP12"), "place": .text("guide")])
        XCTAssertEqual(CartoucheOffer.getInstaller.fields(at: .setup), ["offer": .text("getInstaller"), "place": .text("setup")])
        // Installed by the player's own SideStore without LiveProcess: that
        // SideStore installs Cartouche again (decision 219), from the
        // setup, the sign-in or the System page.
        XCTAssertEqual(CartoucheOffer.sideStoreReinstall.fields(at: .signIn),
                       ["offer": .text("sideStoreReinstall"), "place": .text("signIn")])
        XCTAssertEqual(CartoucheOffer.sideStoreReinstall.fields(at: .system),
                       ["offer": .text("sideStoreReinstall"), "place": .text("system")])
        // The steps where new players stop (decision 231): WireGuard's,
        // the page of Cartouche Cloud, and the pairing file asked of the
        // player's own SideStore.
        XCTAssertEqual(CartoucheOffer.wireGuardGet.fields(at: .signIn), ["offer": .text("wireGuardGet"), "place": .text("signIn")])
        XCTAssertEqual(CartoucheOffer.cloudSignUp.fields(at: .cloud), ["offer": .text("cloudSignUp"), "place": .text("cloud")])
        XCTAssertEqual(CartoucheOffer.cloudGetCode.fields(at: .cloud), ["offer": .text("cloudGetCode"), "place": .text("cloud")])
        XCTAssertEqual(CartoucheOffer.cloudLink.fields(at: .cloud), ["offer": .text("cloudLink"), "place": .text("cloud")])
        XCTAssertEqual(CartoucheOffer.sideStorePairing.fields(at: .guide),
                       ["offer": .text("sideStorePairing"), "place": .text("guide")])
        // Add Cartouche's tunnel, and the home's banner on a tunnel that
        // never worked, whose page offers WireGuard too (decision 239).
        XCTAssertEqual(CartoucheOffer.wireGuardAdd.fields(at: .guide), ["offer": .text("wireGuardAdd"), "place": .text("guide")])
        XCTAssertEqual(CartoucheOffer.tunnelBanner.fields(at: .home), ["offer": .text("tunnelBanner"), "place": .text("home")])
        XCTAssertEqual(CartoucheOffer.wireGuardGet.fields(at: .tunnel), ["offer": .text("wireGuardGet"), "place": .text("tunnel")])
        for offer in CartoucheOffer.allCases {
            for place in CartoucheOffer.Place.allCases {
                let fields = offer.fields(at: place)
                assertWords(fields)
                let made = report(CartoucheOffer.event, fields)
                XCTAssertNotNil(made, "\(offer) at \(place)")
                XCTAssertEqual(made?.fields, fields)
            }
        }
    }

    /// Once the first game is over, back on the console, with the saves on
    /// this device alone: never before a minute of play, nor while a game
    /// plays, nor once the player took it off. Up to 0.16.2, nothing
    /// offered a saves folder: 57 of the 135 copies that had a game on
    /// November 26 had none.
    func testTheSavesFolderIsOfferedOnceTheFirstGameIsOver() {
        XCTAssertTrue(CartoucheSavesOfferRule.shows(played: 60, playing: false, needsFolder: true, hidden: false))
        XCTAssertTrue(CartoucheSavesOfferRule.shows(played: 45_240, playing: false, needsFolder: true, hidden: false))
        // A game that stopped as it started, or none played yet.
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: 0, playing: false, needsFolder: true, hidden: false))
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: 59, playing: false, needsFolder: true, hidden: false))
        // The first game still plays, paused behind the console.
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: 2_820, playing: true, needsFolder: true, hidden: false))
        // A saves folder already, or the offer taken off for good.
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: 2_820, playing: false, needsFolder: false, hidden: false))
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: 2_820, playing: false, needsFolder: true, hidden: true))
    }

    /// On the iPhone, the saves need a folder while they have none and the
    /// player never chose one: a folder chosen, then stopped, was the
    /// player's own choice, and the offer stays away.
    func testTheIPhonesSavesNeedAFolderTheyNeverHad() {
        XCTAssertTrue(CartoucheSavesOfferRule.needsFolder(hasFolder: false, choseOnce: false))
        XCTAssertFalse(CartoucheSavesOfferRule.needsFolder(hasFolder: true, choseOnce: false))
        XCTAssertFalse(CartoucheSavesOfferRule.needsFolder(hasFolder: true, choseOnce: true))
        XCTAssertFalse(CartoucheSavesOfferRule.needsFolder(hasFolder: false, choseOnce: true))
    }

    /// The play time that makes the first game over: every game's, every
    /// data folder's, together.
    func testThePlayTimeOfEveryGameAddsUp() {
        var record = CartouchePlayTimeRecord()
        XCTAssertEqual(record.seconds, 0)
        record.note(CartouchePlayTime(seconds: 40, sessions: 1), bundleId: "org.nxnative.0400c3f00006e000",
                    titleId: "0400C3F00006E000", folder: "A")
        XCTAssertFalse(CartoucheSavesOfferRule.shows(played: record.seconds, playing: false, needsFolder: true, hidden: false))
        record.note(CartouchePlayTime(seconds: 15, sessions: 1), bundleId: "org.nxnative.0400c3f00006e000",
                    titleId: "0400C3F00006E000", folder: "B")
        record.note(CartouchePlayTime(seconds: 5, sessions: 1), bundleId: "org.nxnative.040074a01bf12000",
                    titleId: "040074A01BF12000", folder: "A")
        XCTAssertEqual(record.seconds, 60)
        XCTAssertTrue(CartoucheSavesOfferRule.shows(played: record.seconds, playing: false, needsFolder: true, hidden: false))
    }

    /// The banner says it showed, once, and the kind of storage the player
    /// then chose, never its name nor its address.
    func testTheSavesOfferSaysItShowedAndWhatThePlayerChose() {
        XCTAssertEqual(CartoucheOffer.savesBanner.fields(at: .home), ["offer": .text("savesBanner"), "place": .text("home")])
        XCTAssertEqual(CartoucheOffer.savesHidden.fields(at: .home), ["offer": .text("savesHidden"), "place": .text("home")])
        for kind in ["smb", "folder", "s3", "ftp", "sftp", "mac", "drive"] {
            let fields = CartoucheOffer.savesBanner.takenFields(kind: kind)
            XCTAssertEqual(fields, ["offer": .text("savesBanner"), "kind": .text(kind)])
            assertWords(fields)
            XCTAssertEqual(report(CartoucheOffer.takenEvent, fields)?.fields, fields)
        }
        let shown = CartoucheOffer.savesBanner.fields(at: .home)
        XCTAssertEqual(report(CartoucheOffer.shownEvent, shown)?.name, "offer.shown")
        XCTAssertEqual(report(CartoucheOffer.takenEvent, shown)?.name, "offer.taken")
    }

    /// WireGuard's step is taken once its tunnel is first seen up after
    /// it showed, with the whole minutes in between (decision 231): never
    /// before it showed, nor twice, nor while the tunnel is down. Of the
    /// new copies of December 10 to 19 that went through WireGuard, 32
    /// never had its tunnel up as Cartouche started, and nothing told how
    /// far they had got.
    func testWireGuardsStepIsTakenOnceItsTunnelIsUp() throws {
        let shown = Date(timeIntervalSince1970: 1_797_000_000)
        let offer = CartoucheOffer.wireGuardGet
        let fields = try XCTUnwrap(offer.takenFields(shown: shown, taken: false, done: true, at: shown.addingTimeInterval(754)))
        XCTAssertEqual(fields, ["offer": .text("wireGuardGet"), "minutes": .number(12)])
        assertWords(fields)
        XCTAssertEqual(report(CartoucheOffer.takenEvent, fields)?.fields, fields)
        // The tunnel up as the step shows: no minute.
        XCTAssertEqual(offer.takenFields(shown: shown, taken: false, done: true, at: shown)?["minutes"], .number(0))
        // A day and a half later.
        XCTAssertEqual(offer.takenFields(shown: shown, taken: false, done: true, at: shown.addingTimeInterval(129_600))?["minutes"],
                       .number(2_160))
        // The iPhone's clock went back meanwhile.
        XCTAssertEqual(offer.takenFields(shown: shown, taken: false, done: true, at: shown.addingTimeInterval(-3_600))?["minutes"],
                       .number(0))
        // Never shown: a player who set WireGuard up without the step.
        XCTAssertNil(offer.takenFields(shown: nil, taken: false, done: true, at: shown))
        // Taken already, or the tunnel still down.
        XCTAssertNil(offer.takenFields(shown: shown, taken: true, done: true, at: shown.addingTimeInterval(60)))
        XCTAssertNil(offer.takenFields(shown: shown, taken: false, done: false, at: shown.addingTimeInterval(60)))
    }

    /// Add Cartouche's tunnel says where the share sheet sent it, an app,
    /// Files or anything else, once for each, never which (decision 239).
    func testAddCartouchesTunnelSaysWhereItWentOnceForEach() {
        let offer = CartoucheOffer.wireGuardAdd
        for kind in CartoucheTunnelShare.kinds {
            let fields = offer.takenFields(kind: kind)
            XCTAssertEqual(fields, ["offer": .text("wireGuardAdd"), "kind": .text(kind)])
            assertWords(fields)
            XCTAssertEqual(report(CartoucheOffer.takenEvent, fields)?.fields, fields)
        }
        let keys = CartoucheTunnelShare.kinds.map(offer.takenKey(kind:))
        XCTAssertEqual(keys, ["Cartouche.offer.taken.wireGuardAdd.app", "Cartouche.offer.taken.wireGuardAdd.files",
                              "Cartouche.offer.taken.wireGuardAdd.other"])
        XCTAssertFalse(keys.contains(offer.takenKey))
    }

    /// The home's banner on a tunnel that never worked is taken once the
    /// tunnel first works after it showed, with the minutes in between.
    func testTheTunnelsBannerIsTakenOnceTheTunnelWorks() throws {
        let shown = Date(timeIntervalSince1970: 1_797_800_000)
        let offer = CartoucheOffer.tunnelBanner
        let fields = try XCTUnwrap(offer.takenFields(shown: shown, taken: false, done: true, at: shown.addingTimeInterval(1_500)))
        XCTAssertEqual(fields, ["offer": .text("tunnelBanner"), "minutes": .number(25)])
        XCTAssertEqual(report(CartoucheOffer.takenEvent, fields)?.fields, fields)
        // A tunnel that worked before the banner ever showed.
        XCTAssertNil(offer.takenFields(shown: nil, taken: false, done: true, at: shown))
    }

    /// The first link to Cartouche Cloud says how it came, never the code.
    func testTheFirstLinkToCartoucheCloudSaysHowItCame() {
        for kind in ["code", "link"] {
            let fields = CartoucheOffer.cloudSignUp.takenFields(kind: kind)
            XCTAssertEqual(fields, ["offer": .text("cloudSignUp"), "kind": .text(kind)])
            assertWords(fields)
            XCTAssertEqual(report(CartoucheOffer.takenEvent, fields)?.fields, fields)
        }
    }

    /// Each offer keeps that it showed, and that it was taken, under keys
    /// of its own: those of the first step without the Cartouche
    /// Installer (decision 183) among them, as they were.
    func testEachOfferKeepsItsOwnKeys() {
        let shown = CartoucheOffer.allCases.map(\.shownKey)
        let taken = CartoucheOffer.allCases.map(\.takenKey)
        XCTAssertEqual(Set(shown + taken).count, 2 * CartoucheOffer.allCases.count)
        XCTAssertEqual(CartoucheOffer.importCertificate.shownKey, "Cartouche.offer.shown.importCertificate")
        XCTAssertEqual(CartoucheOffer.wireGuardGet.takenKey, "Cartouche.offer.taken.wireGuardGet")
        for situation in CartoucheWithoutInstaller.allCases {
            XCTAssertEqual(CartoucheWithoutInstaller.shownKey(situation.offer), situation.offer.shownKey)
        }
    }

    func testTheQuestionToWarnSaysWhereAndWhatThePlayerAnswered() {
        XCTAssertEqual(CartoucheAlertsAsk.firstGame.fields(granted: true), ["place": .text("firstGame"), "granted": .flag(true)])
        XCTAssertEqual(CartoucheAlertsAsk.system.fields(granted: false), ["place": .text("system"), "granted": .flag(false)])
        for ask in CartoucheAlertsAsk.allCases {
            for granted in [true, false] {
                let fields = ask.fields(granted: granted)
                assertWords(fields)
                XCTAssertEqual(report(CartoucheAlertsAsk.event, fields)?.fields, fields)
            }
        }
    }

    /// telemetry/README.md tells each name either event sends.
    func testTheTelemetrysReadmeTellsEveryName() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../telemetry/README.md").standardizedFileURL
        let readme = try String(contentsOf: url, encoding: .utf8)
        func row(_ event: String) throws -> String {
            try XCTUnwrap(readme.components(separatedBy: "\n").first { $0.hasPrefix("| `\(event)` |") }, "no row for \(event)")
        }
        let offers = try row(CartoucheOffer.event)
        for name in CartoucheOffer.allCases.map(\.rawValue) + CartoucheOffer.Place.allCases.map(\.rawValue) {
            XCTAssertTrue(offers.contains("`\(name)`"), "offer.tapped's row should tell \(name)")
        }
        let shown = try row(CartoucheOffer.shownEvent)
        XCTAssertTrue(shown.contains("`savesBanner`") && shown.contains("`home`"), "offer.shown's row should tell savesBanner at home")
        for name in ["wireGuardGet", "guide", "setup", "signIn", "buildCloud", "cloudSignUp", "cloud", "tunnelBanner", "tunnel"] {
            XCTAssertTrue(shown.contains("`\(name)`"), "offer.shown's row should tell \(name)")
        }
        let taken = try row(CartoucheOffer.takenEvent)
        for name in ["savesBanner", "kind", "smb", "folder", "s3", "ftp", "sftp", "mac", "drive",
                     "wireGuardGet", "minutes", "cloudSignUp", "code", "link", "wireGuardAdd", "app", "files", "other",
                     "tunnelBanner"] {
            XCTAssertTrue(taken.contains("`\(name)`"), "offer.taken's row should tell \(name)")
        }
        let alerts = try row(CartoucheAlertsAsk.event)
        for name in CartoucheAlertsAsk.allCases.map(\.rawValue) + ["place", "granted"] {
            XCTAssertTrue(alerts.contains("`\(name)`"), "alerts.asked's row should tell \(name)")
        }
    }
}
