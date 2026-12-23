//
//  GalleryUpdates.swift
//  CartoucheGallery
//
//  Cartouche's own updates as the gallery shows them (works installed,
//  update and update-*): a higher version than the gallery's own
//  (project.yml) on offer, installed, or stopped on its way, as
//  CartoucheUpdates shows them, without a source read or SideStore started.
//

import Foundation
import UIKit

enum GalleryUpdates {
    /// The version the gallery's updates go to.
    static let version = "0.4.0"

    /// Shows WORK over SCREEN: a new version on offer, over the console, or
    /// on the System page (screen system), which opens on its updates
    /// (update); the update installed (installed); the update of Cartouche
    /// to 0.4.0 failed as Apple had revoked the certificate of its
    /// signature (update-revoked), as LiveProcess is missing from the app
    /// (update-no-liveprocess), as Apple said that the session SideStore
    /// asks it with had expired (update-session-expired), or stopped before
    /// SideStore as the version in the source does not carry the project's
    /// signature (update-signature); or failed with the tunnel down, which
    /// it waits for to start again by itself (update-tunnel, decision 240).
    @MainActor
    static func show(screen: String, work: String?) {
        let updates = CartoucheUpdates.shared
        switch work {
        case "update":
            let release = CartoucheRelease(
                version: version, notes: "", size: 36_802_806,
                ownCertificateURL: CartoucheRelease.ownCertificateIPA(version: version))
            if screen == "system" {
                updates.showOnSystemPageForGallery(release)
            } else {
                updates.offerForGallery(release)
            }
        case "installed":
            updates.showInstalledForGallery()
        case "update-revoked":
            updates.showRevokedForGallery(version)
        case "update-no-liveprocess":
            updates.showNoLiveProcessForGallery(version)
        case "update-session-expired":
            updates.showSessionExpiredForGallery(version)
        case "update-signature":
            updates.showSignatureRefusedForGallery(version)
        case "update-tunnel":
            updates.showTunnelDownForGallery(version)
            if GalleryTest.isOn { tunnelComesUpInBackground() }
        default:
            break
        }
    }

    @MainActor private static var tunnelWatch: NSObjectProtocol?

    /// The player turns the tunnel on in WireGuard while Cartouche is in the
    /// background: the UI test of the update that waits for it goes to the
    /// home screen and back (SystemUITests). The gallery's tunnel is
    /// otherwise as its scenario has it (GalleryState.vpnConnected).
    @MainActor
    private static func tunnelComesUpInBackground() {
        tunnelWatch = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
            GalleryState.vpnConnected = true
        }
    }
}
