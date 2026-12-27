//
//  CartoucheWireGuard.swift
//  Cartouche
//
//  WireGuard, from the App Store, in LocalDevVPN's place: LocalDevVPN left
//  the App Store on December 9, 2026, and a new player can no longer get it
//  (decision 224). The built-in SideStore reaches this iPhone through
//  WireGuard's tunnel and the relay it starts for it
//  (app/patches/sidestore/0028). The tunnel is SideStore's own
//  configuration, SideStore.conf, which the built-in SideStore carries
//  (Frameworks/SideStoreApp.framework): Cartouche hands a copy of it, named
//  Cartouche.conf, to WireGuard through the share sheet, and WireGuard adds
//  a tunnel named Cartouche once the player allows its VPN configuration.
//  WireGuard has no URL that connects it, as LocalDevVPN's does: the player
//  turns the tunnel on in WireGuard, and its On-Demand keeps it on, on
//  Wi-Fi, which SideStore needs anyway.
//
//  A player who has LocalDevVPN goes on with it, which Cartouche connects
//  by itself (CartoucheLocalDevVPN): which app this iPhone goes through
//  comes from CartoucheTunnelApp (CartoucheVPN.swift), and the texts that
//  name it say its name (CartoucheText.vpnName).
//
//  Add Cartouche's tunnel shows UIKit's share sheet (CartoucheShareSheet),
//  rather than SwiftUI's ShareLink up to decision 239: UIKit's says where
//  it sent the tunnel, an app, Files or anything else, which the game
//  measurements hear, never which app (CartoucheTunnelShare).
//

import Foundation
import SwiftUI
import UIKit

@available(iOS 17.0, *)
@MainActor
enum CartoucheWireGuard {
    static let appStore = URL(string: "https://apps.apple.com/app/wireguard/id1441195209")!

    /// The file WireGuard is given: it names the tunnel after it.
    static let tunnelFileName = "Cartouche.conf"

    /// The app this iPhone goes through now. The texts that name it say its
    /// name from then on, and those that say Cartouche connects
    /// LocalDevVPN say WireGuard's own words.
    @discardableResult
    static func refresh() -> CartoucheTunnelApp {
        let app = current
        CartoucheText.vpnName = app.name
        CartoucheText.vpnIsWireGuard = app == .wireGuard
        return app
    }

    /// The app this iPhone goes through: WireGuard in the gallery, unless
    /// its scenario says LocalDevVPN, as the simulator has neither.
    static var current: CartoucheTunnelApp {
        #if CARTOUCHE_GALLERY
        return GalleryState.tunnelApp
        #else
        return CartoucheTunnelApp.current(interfaces: CartoucheVPN.interfaces(),
                                          localDevVPNInstalled: CartoucheLocalDevVPN.shared.isInstalled)
        #endif
    }

    /// Whether WireGuard's tunnel is up now, whatever else is on this
    /// iPhone: in the gallery, as its scenario says. Its step's
    /// `offer.taken` (CartoucheGuide.noteWireGuardShown).
    static var tunnelIsUp: Bool {
        #if CARTOUCHE_GALLERY
        return GalleryState.tunnelApp == .wireGuard && GalleryState.vpnConnected
        #else
        return CartoucheTunnelApp.hasWireGuardTunnel(CartoucheVPN.interfaces())
        #endif
    }

    /// SideStore's configuration, as the built-in SideStore carries it
    /// (app/scripts/package.sh).
    static var bundledConfiguration: URL? {
        Bundle.main.privateFrameworksURL?.appendingPathComponent("SideStoreApp.framework/SideStore.conf")
    }

    /// The copy WireGuard is given, named Cartouche.conf, made once a
    /// launch: nil when the app does not carry the configuration.
    static let tunnelFile: URL? = {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(tunnelFileName)
        #if CARTOUCHE_GALLERY
        // The gallery has no built-in SideStore: a stand-in, for the button.
        let data = Data("[Interface]\nAddress = 10.7.0.10/24\n".utf8)
        #else
        guard let source = bundledConfiguration, let data = try? Data(contentsOf: source), !data.isEmpty else {
            return nil
        }
        #endif
        do {
            try data.write(to: copy, options: .atomic)
        } catch {
            return nil
        }
        return copy
    }()
}

// MARK: Add Cartouche's tunnel

/// Add Cartouche's tunnel, wherever WireGuard's step is: the guide, the
/// setup, the sign-in and the tunnel's page. Each tap is measured at PLACE,
/// and where the share sheet sent the tunnel, an app, Files or anything
/// else, the first time for each (decision 239, CartoucheShareSheet.swift).
@available(iOS 17.0, *)
struct CartoucheTunnelShareButton<Content: View>: View {
    let place: CartoucheOffer.Place
    @ViewBuilder let label: () -> Content

    var body: some View {
        CartoucheShareButton(offer: .wireGuardAdd, place: place,
                             items: { CartoucheWireGuard.tunnelFile.map { [$0] } ?? [] },
                             kind: CartoucheTunnelShare.kind, label: label)
    }
}
