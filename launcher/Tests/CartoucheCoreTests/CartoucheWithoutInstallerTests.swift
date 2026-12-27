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
//  The IPA for the player's own certificate, installed without its profile,
//  says to sign it again with that profile rather than ask for a
//  certificate it cannot take (decision 236): up to 0.23.0, 10 copies
//  tried 127 imports that could not work, and one alone got through. The
//  IPA for an Apple ID, or for SideStore, signed without its app group
//  leads with the Cartouche Installer (decision 241): from 3 to 19
//  December 2026, none of the 64 new copies a signing app signed so had a
//  certificate that worked.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheWithoutInstallerTests: XCTestCase {
    /// The IPA for the player's own certificate, signed on the iPhone: its
    /// first step asks for that certificate until it is in, whether or not
    /// it carries an app group, which it never uses.
    func testTheIPAForTheOwnCertificateAsksForItsCertificateUntilItIsIn() {
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: false, readsOwnProfile: true),
                       .ownCertificate)
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: true, hasCertificate: false, readsOwnProfile: true),
                       .ownCertificate)
        XCTAssertNil(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: true, readsOwnProfile: true))
    }

    /// The same IPA, installed without the profile it was signed with, or
    /// with one Cartouche does not read: its first step says to sign it
    /// again with its profile, as no certificate can go in without it;
    /// with a certificate in already, from a copy signed before with its
    /// profile, it has no such step.
    func testTheIPAForTheOwnCertificateWithoutItsProfileSaysToSignItAgain() {
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: false, readsOwnProfile: false),
                       .noOwnProfile)
        XCTAssertEqual(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: true, hasCertificate: false, readsOwnProfile: false),
                       .noOwnProfile)
        XCTAssertNil(CartoucheWithoutInstaller(mode: .iPhone, hasAppGroup: false, hasCertificate: true, readsOwnProfile: false))
        // The Cartouche Installer and the built-in SideStore put the profile
        // in themselves: the profile never says this step to them.
        for mode in [CartoucheSigningMode.installer, .account, .sideStore] {
            XCTAssertNotEqual(CartoucheWithoutInstaller(mode: mode, hasAppGroup: true, hasCertificate: false, readsOwnProfile: false),
                              .noOwnProfile, "\(mode)")
        }
    }

    /// The IPA for an Apple ID, or for the player's own SideStore, signed
    /// without its app group, which no sign-in can mend: the IPA for the
    /// player's own certificate, whatever LiveContainer holds.
    func testAnIPAForAnAppleIDWithoutItsAppGroupLeadsToTheIPAForTheOwnCertificate() {
        for readsOwnProfile in [false, true] {
            XCTAssertEqual(CartoucheWithoutInstaller(mode: .account, hasAppGroup: false, hasCertificate: false,
                                                     readsOwnProfile: readsOwnProfile), .otherIPA)
            XCTAssertEqual(CartoucheWithoutInstaller(mode: .account, hasAppGroup: false, hasCertificate: true,
                                                     readsOwnProfile: readsOwnProfile), .otherIPA)
            XCTAssertEqual(CartoucheWithoutInstaller(mode: .sideStore, hasAppGroup: false, hasCertificate: false,
                                                     readsOwnProfile: readsOwnProfile), .otherIPA)
        }
    }

    /// The IPA for an Apple ID, or for SideStore, signed without its app
    /// group leads with the Cartouche Installer, on a computer, whatever
    /// signed it but the player's own SideStore, which the Installer could
    /// revoke the certificate of (decision 241); no other step does.
    func testWithoutItsAppGroupTheIPALeadsWithTheInstallerUnlessTheOwnSideStoreInstalledIt() {
        let otherIPA = CartoucheWithoutInstaller.otherIPA
        XCTAssertTrue(otherIPA.leadsWithInstaller(installedBy: .other))
        XCTAssertTrue(otherIPA.leadsWithInstaller(installedBy: .altStore))
        XCTAssertFalse(otherIPA.leadsWithInstaller(installedBy: .sideStore))
        for step in [CartoucheWithoutInstaller.ownCertificate, .noOwnProfile] {
            for installer in CartoucheAppGroupFacts.Installer.allCases {
                XCTAssertFalse(step.leadsWithInstaller(installedBy: installer), "\(step), \(installer)")
            }
        }
        // Its button is measured apart from I have no .p12 file's.
        XCTAssertNotEqual(CartoucheOffer.installerFirst, CartoucheOffer.getInstaller)
        XCTAssertEqual(CartoucheOffer.installerFirst.fields(at: .guide),
                       ["offer": .text("installerFirst"), "place": .text("guide")])
    }

    /// The copies the Cartouche Installer installed, those the built-in
    /// SideStore signs, with their app group, and the IPA for the player's
    /// own SideStore with its own, which asks that SideStore for the
    /// pairing file: none of them has this step.
    func testTheCopiesTheInstallerOrASideStoreInstalledHaveNoSuchStep() {
        for hasCertificate in [false, true] {
            for readsOwnProfile in [false, true] {
                XCTAssertNil(CartoucheWithoutInstaller(mode: .account, hasAppGroup: true, hasCertificate: hasCertificate,
                                                       readsOwnProfile: readsOwnProfile))
                XCTAssertNil(CartoucheWithoutInstaller(mode: .sideStore, hasAppGroup: true, hasCertificate: hasCertificate,
                                                       readsOwnProfile: readsOwnProfile))
                for hasAppGroup in [false, true] {
                    XCTAssertNil(CartoucheWithoutInstaller(mode: .installer, hasAppGroup: hasAppGroup, hasCertificate: hasCertificate,
                                                           readsOwnProfile: readsOwnProfile))
                }
            }
        }
    }

    /// Each step leads with its own button, whose `offer.shown` says the
    /// step came on screen, once for each copy, under a key of its own.
    func testEachStepLeadsWithItsOwnOfferShownOnce() {
        XCTAssertEqual(CartoucheWithoutInstaller.ownCertificate.offer, .importCertificate)
        XCTAssertEqual(CartoucheWithoutInstaller.otherIPA.offer, .ownCertificateIPA)
        XCTAssertEqual(CartoucheWithoutInstaller.noOwnProfile.offer, .signWithProfile)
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
