//
//  CartoucheSideStoreReinstallButton.swift
//  Cartouche
//
//  Install again from SideStore: the player's own SideStore installs
//  Cartouche again over this copy, as it installs an app from an address
//  (CartoucheSideStoreInstall.reinstall), with the app's extensions when its
//  player keeps them. For a copy that SideStore installed without
//  LiveProcess, which the built-in SideStore runs in, or with a certificate
//  the built-in SideStore does not find in the app: in the setup, the
//  sign-in and the System page. SideStore 0.6.4 has no Reinstall of its
//  own (docs/decisions/219.md). The iPhone's alone.
//

import SwiftUI

struct CartoucheSideStoreReinstallButton: View {
    /// How the button looks where it shows: the first one of a step or of
    /// a card, filled; or a row of the System page's list, as Renew now is.
    enum Look { case prominent, row }

    var look: Look = .prominent
    /// Where it shows, for its `offer.tapped` event.
    let place: CartoucheOffer.Place
    /// Whether the extensions are what the install is for: what to do when
    /// SideStore does not ask about them.
    var forExtensions = true

    @State private var notOpened = false

    /// The button, then what to do when SideStore does not open or does not
    /// ask, each laid out by what holds them: a step's or a card's column,
    /// or the rows of a list.
    var body: some View {
        switch look {
        case .prominent: button.buttonStyle(.borderedProminent)
        case .row: button
        }
        if notOpened {
            Label(CartoucheText.sideStoreReinstallNoAnswer, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        } else if forExtensions {
            // A SideStore whose settings answer for the player removes them
            // without asking (Customize Extensions, since 0.7).
            Text(CartoucheText.sideStoreReinstallNoQuestion)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var button: some View {
        Button {
            notOpened = false
            CartoucheOffer.sideStoreReinstall.tapped(at: place)
            CartoucheSideStoreInstall.reinstall { opened in notOpened = !opened }
        } label: {
            Label(CartoucheText.sideStoreReinstallButton, systemImage: "arrow.down.app")
        }
    }
}
