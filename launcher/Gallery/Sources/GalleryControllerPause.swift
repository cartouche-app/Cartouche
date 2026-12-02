//
//  GalleryControllerPause.swift
//  CartoucheGallery
//
//  Cartouche's screen over a game started in its place whose last
//  controller disconnected (screen controller-pause,
//  launcher/Guest/CartoucheControllerPauseScreen.m, docs/decisions/207.md):
//  the game's process shows it in a window of its own over the game's last
//  picture, centred in the safe area, its stage dimmed over the whole
//  screen. The gallery shows the same view, made by the same code, over a
//  stand-in in the colours of the game's tile, never a picture of a game.
//

import SwiftUI
import UIKit

struct GalleryControllerPause: View {
    /// The game's name, as Play writes it for the game's process.
    let name: String
    let tileKey: String

    var body: some View {
        let colors = CartoucheTheme.colors(for: tileKey)
        ZStack {
            LinearGradient(colors: [colors.light, colors.dark], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            // The view's own stage, over the whole screen.
            CartoucheTheme.stage.opacity(0.86)
                .ignoresSafeArea()
            GalleryControllerPauseView(name: name)
        }
    }
}

/// The screen's content, as the game's process makes it, in the words Play
/// writes for it, in Cartouche's language.
private struct GalleryControllerPauseView: UIViewRepresentable {
    let name: String

    func makeUIView(context: Context) -> UIView {
        let view = CartoucheControllerPauseView(name, CartoucheText.pausedForController, CartoucheText.resume, {}) as? UIView
            ?? UIView()
        // Its stage is drawn behind it, over the whole screen.
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}
