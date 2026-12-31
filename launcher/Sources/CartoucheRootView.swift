//
//  CartoucheRootView.swift
//  Cartouche
//
//  Cartouche's screens, in place of LiveContainer's tab bar
//  (app/patches/livecontainer/0006): the console, and the System page over
//  it, which the dock or the controller's Menu button opens. Cartouche
//  drives LiveContainer and the built-in SideStore without ever showing a
//  page of theirs (docs/decisions.md, 24). Cartouche puts no badge on its
//  icon: one left there is cleared each time it comes to the screen.
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheRootView: View {
    @EnvironmentObject private var sharedModel: SharedModel

    var body: some View {
        CartoucheGamesView()
            .fullScreenCover(isPresented: showsSystem) {
                CartoucheSystemView()
                    .environmentObject(sharedModel)
            }
            .onAppear {
                CartoucheReports.noteStart()
                CartoucheRenewal.clearBadge()
                CartoucheTelemetry.shared.start()
                // A Files picker open when Cartouche last ended.
                CartoucheImportPicker.noteLeftOpen()
                // The files Cartouche makes room for a game with, left by a
                // Cartouche that ended meanwhile (CartoucheGameRoom).
                CartoucheGameRoom.RoomFiles.removeLeftover(in: FileManager.default.temporaryDirectory)
                // And what an install it did not end left, which it tells.
                _ = CartoucheGameActions.leftoverGone
                CartoucheGameActions.tellUnfinished()
                // How the game that took its place ended, if it says.
                CartoucheGameActions.tellEndInPlace(among: sharedModel.apps)
                // The player's connections, the same on the paired Mac.
                CartoucheConnectionsExchange.shared.cameForward()
                // The player's Mac through the cable, once plugged into it.
                CartoucheCableListener.shared.startWithApp()
                // The games out of the iPhone's backups, those installed
                // before Cartouche marked them too.
                let model = sharedModel
                Task { await CartoucheGameActions.leaveGamesOutOfBackups(of: model) }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                CartoucheRenewal.clearBadge()
                // Back from Files, where a game may have been deleted.
                CartoucheGameActions.shared.forgetGamesGone()
                CartoucheConnectionsExchange.shared.cameForward()
                // iOS may have closed it while Cartouche was away.
                CartoucheCableListener.shared.startWithApp()
            }
    }

    /// The System page is on screen while it is the selected tab; closing it
    /// goes back to the console.
    private var showsSystem: Binding<Bool> {
        Binding(
            get: { sharedModel.selectedTab == .system },
            set: { shown in
                if !shown && sharedModel.selectedTab == .system {
                    sharedModel.selectedTab = .games
                }
            })
    }
}

/// What an iOS older than 17 shows in place of Cartouche's screens, which
/// need it.
struct CartoucheNeedsNewerIOSView: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundColor(.orange)
            Text(CartoucheText.needsNewerIOS)
                .font(.headline)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
