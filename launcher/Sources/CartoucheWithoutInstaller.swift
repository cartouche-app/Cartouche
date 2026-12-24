//
//  CartoucheWithoutInstaller.swift
//  Cartouche
//
//  A copy of Cartouche that a signing app signed on the iPhone, without
//  the Cartouche Installer, as it reads itself at its first launch, and
//  what its first step asks of the player (decision 183): the guide opens
//  on it by itself, and the setup has it at its top.
//
//  The IPA for the player's own certificate needs the certificate the
//  signing app signed it with, its .p12 and its password. The IPA for an
//  Apple ID, which a signing app signs without the app group its sign-in
//  needs, cannot sign in: the IPA for the player's own certificate, signed
//  with the same certificate, takes its place. Both say what to do without
//  a .p12, which a signing app with a certificate of its own never gives:
//  the Cartouche Installer, on a computer, with an Apple ID.
//
//  The IPA for the player's own certificate, installed without the profile
//  it was signed with (embedded.mobileprovision), or with one Cartouche
//  does not read, takes no certificate: Cartouche signs the games with that
//  profile, and the import refuses every certificate for want of it. Its
//  first step says so at once, and to sign it again with its profile, in
//  the place of an import that cannot work (decision 236): from 11 November
//  to 20 December 2026, 20 copies opened without their profile, 10 of them
//  tried 127 imports, one 80 times, and one alone got through, once signed
//  again.
//
//  The IPA for an Apple ID, or for SideStore, that a signing app or
//  AltStore signed without its app group leads with the Cartouche
//  Installer, on a computer, and keeps the IPA for the player's own
//  certificate for a player without a computer (decision 241). Of the new
//  copies of 3 to 19 December 2026, the 64 such IPAs a signing app signed, 48
//  for SideStore and 16 for an Apple ID, never had a certificate that
//  worked; of those that then went to the IPA for the player's own
//  certificate, 3 of 23 played, and of the copies the Cartouche Installer
//  set up with their app group, 123 of 213. The player's own SideStore,
//  which gives its IPA its app group, keeps the IPA for the player's own
//  certificate: the Installer could revoke the certificate that SideStore
//  signs the player's other apps with.
//
//  The game measurements hear where the player stops on the way, never a
//  file, a certificate nor a password (telemetry/README.md): the step came
//  on screen (`offer.shown`, once for each copy), then each of its buttons
//  (`offer.tapped`), before the Files picker of the certificate
//  (`import.picker`), the import (`signing.imported`) and the certificate
//  that works (`app.opened`). On 28 November 2026, 58 of the 186 copies new
//  since 17 November had neither a pairing file nor a certificate that
//  worked, 51 of them seen on one day only. Of the copies new in that
//  time, 37 were the IPA for the player's own certificate, 10 of them set
//  up; 20 the IPA for an Apple ID signed for a year without a pairing file,
//  as a signing app signs it, 3 of them set up. Nothing measured where the
//  others stopped.
//

import Foundation

enum CartoucheWithoutInstaller: String, CaseIterable, Sendable {
    /// The IPA for the player's own certificate, signed on the iPhone by a
    /// signing app, its certificate not imported yet: that certificate's
    /// .p12 and its password.
    case ownCertificate
    /// The IPA for an Apple ID, or for the player's own SideStore, signed
    /// by a signing app without its app group: the IPA for the player's own
    /// certificate, signed with the same certificate, then that certificate
    /// imported.
    case otherIPA
    /// The IPA for the player's own certificate, signed on the iPhone by a
    /// signing app without its profile, or with one Cartouche does not
    /// read: the same IPA signed again with its profile, then the
    /// certificate imported (decision 236).
    case noOwnProfile

    /// What a copy of MODE reads of itself: whether it HASAPPGROUP, the
    /// built-in SideStore's, whether LiveContainer HASCERTIFICATE to sign
    /// games with, and whether it READSOWNPROFILE, the profile it was signed
    /// with. nil for a copy the Cartouche Installer installed, the built-in
    /// SideStore signed, or the player's own SideStore with its app group,
    /// and for the IPA for the player's own certificate once its certificate
    /// is in.
    init?(mode: CartoucheSigningMode, hasAppGroup: Bool, hasCertificate: Bool, readsOwnProfile: Bool) {
        if mode.isSignedElsewhere(hasAppGroup: hasAppGroup) {
            self = .otherIPA
        } else if mode == .iPhone && !hasCertificate {
            self = readsOwnProfile ? .ownCertificate : .noOwnProfile
        } else {
            return nil
        }
    }

    /// The button the step leads with: Import signing certificate, or
    /// Download Cartouche <version>, the IPA for the player's own
    /// certificate, to sign with the same certificate, or to sign again
    /// with its profile. Its `offer.shown` says the step came on screen.
    var offer: CartoucheOffer {
        switch self {
        case .ownCertificate: return .importCertificate
        case .otherIPA: return .ownCertificateIPA
        case .noOwnProfile: return .signWithProfile
        }
    }

    /// Whether the step leads with the Cartouche Installer, on a computer,
    /// before the IPA for the player's own certificate (decision 241): the
    /// IPA for an Apple ID, or for SideStore, signed without its app group,
    /// installed by anything but the player's own SideStore (INSTALLEDBY).
    func leadsWithInstaller(installedBy: CartoucheAppGroupFacts.Installer) -> Bool {
        self == .otherIPA && installedBy != .sideStore
    }

    /// Where the Cartouche Installer is, for a player with no .p12 of their
    /// own: the Install section of Cartouche's site, which gives it for the
    /// Mac and for Windows, in the language of the iPhone's browser.
    static let installerPage = URL(string: "https://cartouche.cloud/#install")!

    /// The key that keeps that OFFER came on screen once, so that its
    /// `offer.shown` is told once for each copy of Cartouche: the offer's
    /// own, as for the offers of decision 231.
    static func shownKey(_ offer: CartoucheOffer) -> String {
        offer.shownKey
    }
}
