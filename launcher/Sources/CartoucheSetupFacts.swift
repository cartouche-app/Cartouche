//
//  CartoucheSetupFacts.swift
//  CartoucheCore
//
//  What Cartouche's measurements say of its installation when it starts
//  (app.opened, telemetry/README.md), and where the sign-in with the
//  player's Apple ID stands, apart from the setup that reads them
//  (CartoucheSetup.swift), so that they can be tested.
//

import Foundation

/// The parts of the installation, as the measurements send them: whether
/// LiveContainer's certificate works, whether the pairing file is in place,
/// whether the built-in SideStore is signed in with an Apple ID, never which.
struct CartoucheSetupFacts: Equatable {
    var hasCertificate: Bool
    /// Whether the certificate works: nil while Cartouche checks it, which
    /// ends a few seconds after the launch.
    var certificateWorks: Bool?
    var hasPairingFile: Bool
    /// Whether the built-in SideStore is signed in on this copy
    /// (CartoucheSignInHere).
    var signedIn: Bool
    /// Whether its keychain keeps an Apple ID, whether it is signed in on
    /// this copy or not.
    var keepsAppleID = false

    /// Whether the check of the certificate has ended, or there is none to
    /// check. Before it, no installation is ready yet: up to 0.11.2,
    /// Cartouche often measured it then.
    static func isChecked(hasCertificate: Bool, certificateWorks: Bool?) -> Bool {
        !hasCertificate || certificateWorks != nil
    }

    var isChecked: Bool { Self.isChecked(hasCertificate: hasCertificate, certificateWorks: certificateWorks) }

    /// Where the certificate stands: "none", "checking", "works" or
    /// "refused".
    var certificate: String {
        guard hasCertificate else { return "none" }
        switch certificateWorks {
        case nil: return "checking"
        case true?: return "works"
        case false?: return "refused"
        }
    }

    /// The fields app.opened sends of them.
    var fields: [String: CartoucheTelemetryValue] {
        ["certificate": .text(certificate), "pairing": .flag(hasPairingFile), "signedIn": .flag(signedIn)]
    }

    /// Where the sign-in stands: an Apple ID without a certificate is a
    /// sign-in that stopped before it.
    var signInStep: CartoucheSignInStep {
        guard signedIn else { return keepsAppleID ? .notHere : .notSignedIn }
        return hasCertificate ? .done : .unfinished
    }
}

/// Where the sign-in with the player's Apple ID stands, as the setup, the
/// guide and the banners show it.
enum CartoucheSignInStep: Equatable, Sendable {
    /// The built-in SideStore keeps no Apple ID.
    case notSignedIn
    /// SideStore's keychain keeps an Apple ID, and SideStore is not signed
    /// in on this copy (CartoucheSignInHere): a sign-in, which Cartouche
    /// makes by itself once, is all it takes. Up to 0.25.0, the setup showed
    /// it as signed in, and offered no sign-in, while SideStore refused each
    /// renewal and each update.
    case notHere
    /// SideStore keeps the Apple ID, and LiveContainer has no certificate:
    /// the sign-in stopped once Apple had accepted the account, before
    /// SideStore took the certificate, at the team's step or the
    /// certificate's. SideStore keeps the Apple ID and its password in its
    /// keychain, which an install of Cartouche over this copy, or after
    /// deleting it, leaves in place: only signing in again brings the
    /// certificate. Up to 0.11.2, the setup showed it as signed in.
    case unfinished
    /// Signed in, and LiveContainer has the certificate, whether iOS still
    /// accepts it or not (the certificate's own step).
    case done
}

/// Whether the built-in SideStore is signed in on this copy of Cartouche,
/// when its keychain keeps an Apple ID. That keychain outlives a copy that
/// is deleted, and reaches the player's other devices through iCloud
/// Keychain, with the Apple ID, its password and the certificate, but not
/// the sign-in: from November 15 to December 27, one new copy in ten opened
/// so for the first time, one new iPad in five, and none renewed or updated
/// itself before a sign-in of its own. A copy that signed in can lose its
/// sign-in too, and SideStore then says so at each renewal and each update
/// (CartoucheRenewalTrouble.notSignedIn).
enum CartoucheSignInHere {
    /// Where Cartouche notes it, the last thing that showed it: a sign-in
    /// that went through on this copy, an update SideStore installed on it,
    /// or a night on which Shortcuts had SideStore renew it
    /// (CartoucheShortcutRun writes that one, app/tests/test_renewal.py);
    /// SideStore's answer that it is not signed in, the other way.
    static let key = "CartoucheSignedInHere"

    /// Whether SideStore is signed in on this copy: as Cartouche NOTED it
    /// or, before it noted anything, as up to 0.25.0, when a sign-in has
    /// started on this copy, LAST. An Apple ID without a certificate stays a
    /// sign-in that stopped before it, on this copy or on the one before it
    /// (CartoucheSignInStep.unfinished).
    static func holds(keepsAppleID: Bool, hasCertificate: Bool, noted: Bool?, last: CartoucheLastSignIn?) -> Bool {
        guard keepsAppleID else { return false }
        guard hasCertificate else { return true }
        return noted ?? (last != nil)
    }
}

/// The last sign-in Cartouche started, by the player or by itself, kept
/// across launches: in which installation of Cartouche, and when.
struct CartoucheLastSignIn: Codable, Equatable, Sendable {
    /// Where it is kept.
    static let key = "CartoucheLastSignIn"

    /// The installation it started in (installation(of:)).
    var installation: String
    var started: Date

    /// The one DEFAULTS keep.
    static func kept(in defaults: UserDefaults) -> CartoucheLastSignIn? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(CartoucheLastSignIn.self, from: $0) }
    }

    /// An installation of Cartouche, from where its BUNDLE is: iOS puts each
    /// install in a folder of its own, over a copy or after deleting it, and
    /// keeps it there until the next one.
    static func installation(of bundle: URL) -> String {
        bundle.standardizedFileURL.deletingLastPathComponent().lastPathComponent
    }

    /// Whether Cartouche signs in again by itself, in INSTALLATION, after
    /// LAST, while the sign-in stands at STEP: once per installation, when
    /// the last sign-in stopped before the certificate in an earlier one,
    /// as when the player installed Cartouche again, as they were told to,
    /// and had no sign-in of their own to make then; or when SideStore keeps
    /// an Apple ID and its password, and is not signed in on this copy
    /// (CartoucheSignInHere). With the pairing file and LocalDevVPN
    /// connected only, which the sign-in needs: Cartouche tries again each
    /// time it comes back to the front until then. Once tried, the player
    /// signs in again from the setup, which says why the last one stopped.
    static func signsInAgain(after last: CartoucheLastSignIn?, at step: CartoucheSignInStep, installation: String,
                             hasPairingFile: Bool, vpnConnected: Bool) -> Bool {
        (step == .unfinished || step == .notHere) && hasPairingFile && vpnConnected && last?.installation != installation
    }

    /// The report on why the sign-in stopped, among REPORTS, the newest
    /// first, as Cartouche keeps them: the newest on a sign-in, unless LAST
    /// started after it, which ended without one.
    static func report(after last: CartoucheLastSignIn?, among reports: [CartoucheReport]) -> CartoucheReport? {
        guard let report = reports.first(where: { $0.origin == .signIn }) else { return nil }
        if let last, report.date < last.started { return nil }
        return report
    }
}
