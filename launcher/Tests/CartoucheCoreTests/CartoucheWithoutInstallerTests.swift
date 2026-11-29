//
//  CartoucheWithoutInstallerTests.swift
//  CartoucheCoreTests
//
//  A copy of Cartouche that a signing app signed, without the Cartouche
//  Installer, and what its first step asks of the player (decision 183):
//  the .p12 the signing app signed the IPA for the player's own
//  certificate with, or the IPA for the player's own certificate in the
//  place of the IPA for an Apple ID; and, for either, the Cartouche
//  Installer without a .p12. Up to 0.17.0, neither said what to do without
//  a .p12, and nothing measured where the player stopped: on 28 November
//  2026, 51 of the 58 copies new since 17 November that had neither a
//  pairing file nor a certificate that worked were seen on one day only.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheWithoutInstallerTests: XCTestCase {
    /// The IPA for the player's own certificate, signed on the iPhone: its
    /// first step asks for that certificate until it is in, whether or not
    /// it carries an app group, which it never uses.
    func testTheIPAForTheOwnCertificateAsksForItsCertificateUntilItIsIn() {
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: false), .ownCertificate)
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: true, hasCertificate: false), .ownCertificate)
        XCTAssertNil(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: true))
    }

    /// The IPA for an Apple ID, or for the player's own SideStore, signed
    /// without its app group, which no sign-in can mend: the IPA for the
    /// player's own certificate, whatever LiveContainer holds.
    func testAnIPAForAnAppleIDWithoutItsAppGroupLeadsToTheIPAForTheOwnCertificate() {
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .account, hasAppGroup: false, hasCertificate: false), .otherIPA)
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .account, hasAppGroup: false, hasCertificate: true), .otherIPA)
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .sideStore, hasAppGroup: false, hasCertificate: false), .otherIPA)
    }

    /// The copies the Cartouche Installer installed, those the built-in
    /// SideStore signs, with their app group, and the IPA for the player's
    /// own SideStore with its own, which asks that SideStore for the
    /// pairing file: none of them has this step.
    func testTheCopiesTheInstallerOrASideStoreInstalledHaveNoSuchStep() {
        for hasCertificate in [false, true] {
            XCTAssertNil(CartoucheWithoutInstaller(mode: .account, hasAppGroup: true, hasCertificate: hasCertificate))
            XCTAssertNil(CartoucheWithoutInstaller(mode: .sideStore, hasAppGroup: true, hasCertificate: hasCertificate))
            for hasAppGroup in [false, true] {
                XCTAssertNil(CartoucheWithoutInstaller(mode: .installer, hasAppGroup: hasAppGroup, hasCertificate: hasCertificate))
            }
        }
    }

    /// Each step leads with its own button, whose `offer.shown` says the
    /// step came on screen, once for each copy, under a key of its own.
    func testEachStepLeadsWithItsOwnOfferShownOnce() {
        XCTAssertEqual(CartoucheWithoutInstaller.ownCertificate.offer, .importCertificate)
        XCTAssertEqual(CartoucheWithoutInstaller.otherIPA.offer, .ownCertificateIPA)
        let keys = CartoucheWithoutInstaller.allCases.map { CartoucheWithoutInstaller.shownKey($0.offer) }
        XCTAssertEqual(Set(keys).count, CartoucheWithoutInstaller.allCases.count)
        for key in keys {
            XCTAssertTrue(key.hasPrefix("Cartouche."), key)
        }
    }

    /// Without a .p12, the Cartouche Installer: the Install section of
    /// Cartouche's site, which gives it for the Mac and for Windows.
    func testWithoutAP12TheInstallerIsOnTheSitesInstallSection() {
        let page = CartoucheWithoutInstaller.installerPage
        XCTAssertEqual(page.scheme, "https")
        XCTAssertEqual(page.host, "cartouche.cloud")
        XCTAssertEqual(page.fragment, "install")
    }
}
