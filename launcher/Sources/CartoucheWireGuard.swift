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
//  Add Cartouche's tunnel shows UIKit's share sheet, rather than SwiftUI's
//  ShareLink up to decision 239: UIKit's says where it sent the tunnel, an
//  app, Files or anything else, which the game measurements hear, never
//  which app (CartoucheTunnelShare).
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

@available(iOS 17.0, *)
extension CartoucheWireGuard {
    /// Shows the share sheet with Cartouche's tunnel over what is on
    /// screen, out of ANCHOR on an iPad, the button the player tapped.
    /// Where the sheet sent it, the game measurements hear the first time
    /// on this copy, for each kind of place (noteTunnelShared).
    static func shareTunnel(from anchor: UIView?) {
        guard let tunnelFile else { return }
        let sheet = UIActivityViewController(activityItems: [tunnelFile], applicationActivities: nil)
        sheet.completionWithItemsHandler = { activity, completed, _, _ in
            guard completed, let kind = CartoucheTunnelShare.kind(activity?.rawValue) else { return }
            Task { @MainActor in noteTunnelShared(kind) }
        }
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard var presenter = (anchor?.window ?? windows.first { $0.isKeyWindow })?.rootViewController else { return }
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed {
            presenter = presented
        }
        if let popover = sheet.popoverPresentationController {
            if let anchor, anchor.window != nil {
                popover.sourceView = anchor
                popover.sourceRect = anchor.bounds
            } else {
                let view = presenter.view!
                popover.sourceView = view
                popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
        }
        presenter.present(sheet, animated: true)
    }

    /// The share sheet sent Cartouche's tunnel to KIND, an app, Files or
    /// anything else (CartoucheTunnelShare): `offer.taken`, the
    /// first time on this copy for each kind (decision 239).
    static func noteTunnelShared(_ kind: String, defaults: UserDefaults = .standard) {
        let offer = CartoucheOffer.wireGuardAdd
        let key = offer.takenKey(kind: kind)
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        CartoucheReports.note("Cartouche's tunnel shared, the first time to: \(kind)")
        CartoucheTelemetry.shared.event(CartoucheOffer.takenEvent, fields: offer.takenFields(kind: kind))
    }
}

/// Add Cartouche's tunnel, wherever WireGuard's step is: the guide, the
/// setup, the sign-in and the tunnel's page. Each tap is measured at PLACE
/// (decision 239), and the share sheet comes out of the button on an iPad.
@available(iOS 17.0, *)
struct CartoucheTunnelShareButton<Content: View>: View {
    let place: CartoucheOffer.Place
    @ViewBuilder let label: () -> Content
    /// The button's own view, which the sheet comes out of on an iPad.
    @State private var anchor = CartoucheShareAnchor()

    var body: some View {
        Button {
            CartoucheOffer.wireGuardAdd.tapped(at: place)
            CartoucheWireGuard.shareTunnel(from: anchor.view)
        } label: {
            label()
                .background(CartoucheShareAnchorView(anchor: anchor))
        }
    }
}

/// Where a share sheet comes out of, on an iPad: the view under a button's
/// label.
final class CartoucheShareAnchor {
    weak var view: UIView?
}

private struct CartoucheShareAnchorView: UIViewRepresentable {
    let anchor: CartoucheShareAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        anchor.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        anchor.view = view
    }
}
