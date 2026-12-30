//
//  GalleryGameSaving.swift
//  CartoucheGallery
//
//  A game quit on the console that saves before it ends
//  (docs/decisions/262.md): its screen comes back over the console, under
//  the card that says so (launcher/Sources/CartoucheGameSaving.swift), here
//  over a stand-in in the colours of the game's tile, never a picture of a
//  game. On its own (screen game-saving), as it is once five seconds have
//  passed; and over the whole console, as Quit leaves it for a game paused
//  that saves (work: paused-saves), which this one does until the player no
//  longer waits for it.
//

import SwiftUI

struct GalleryGameSaving: View {
    let name: String
    let tileKey: String
    var offers = false
    var quitNow: () -> Void = {}

    var body: some View {
        let colors = CartoucheTheme.colors(for: tileKey)
        ZStack {
            LinearGradient(colors: [colors.light, colors.dark], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            CartoucheGameSavingView(name: name, offers: offers, quitNow: quitNow)
        }
    }
}

/// Over the console, the game the player quit, for as long as it saves.
struct GalleryGameSavingOverConsole: View {
    @ObservedObject private var actions = CartoucheGameActions.shared

    var body: some View {
        if let game = actions.saving {
            GalleryGameSaving(name: game.app.displayName, tileKey: game.app.displayName) {
                actions.saving = nil
                actions.running = nil
            }
        }
    }
}
