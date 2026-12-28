//
//  GalleryHomeInPlace.swift
//  CartoucheGallery
//
//  The Home button of a game started in Cartouche's place
//  (launcher/Guest/CartoucheInPlaceHome.m, docs/decisions/247.md): over the
//  game, with the line that says, the first time it fades away, how to
//  bring it back (screen home-in-place), the screen it pauses the game
//  under (screen home-in-place-paused), and that screen once the player
//  goes back to Cartouche from a game that saves before it ends, which has
//  not yet after five seconds (screen home-in-place-saving,
//  docs/decisions/262.md). The game's process shows them, the button in the
//  game's own window and the screen in a window of its own; the gallery
//  shows the same views, made and laid out by the same code, over a
//  stand-in in the colours of the game's tile, never a picture of a game.
//

import SwiftUI
import UIKit

struct GalleryHomeInPlace: View {
    /// The game's name, as Play writes it for the game's process.
    let name: String
    let tileKey: String
    /// Paused, under the button's screen, rather than played, the button
    /// over it.
    let paused: Bool
    /// The screen says that the game saves before it ends.
    let saves: Bool

    var body: some View {
        let colors = CartoucheTheme.colors(for: tileKey)
        ZStack {
            LinearGradient(colors: [colors.light, colors.dark], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            if paused {
                // The view's own stage, over the whole screen.
                CartoucheTheme.stage.opacity(0.86)
                    .ignoresSafeArea()
                GalleryHomeInPlaceScreen(name: name, saves: saves)
            } else {
                GalleryHomeInPlaceButton()
            }
        }
    }
}

/// The button and its line, where the game's process puts them, in the
/// words Play writes for them, in Cartouche's language.
private struct GalleryHomeInPlaceButton: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        guard let button = CartoucheInPlaceHomeMakeButton(CartoucheText.backToCartouche),
              let hint = CartoucheInPlaceHomeMakeHint(CartoucheText.homeFadesHint) else { return view }
        CartoucheInPlaceHomeAddButton(button, view)
        CartoucheInPlaceHomeAddHint(hint, button, view)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// The content of the button's screen, as the game's process makes it.
private struct GalleryHomeInPlaceScreen: UIViewRepresentable {
    let name: String
    let saves: Bool

    func makeUIView(context: Context) -> UIView {
        let content = CartoucheInPlaceHomeView(name, CartoucheText.pausedInPlace, CartoucheText.resume,
                                               CartoucheText.backToCartouche, {}, {}) as? UIView ?? UIView()
        if saves {
            CartoucheInPlaceViewWait(content, CartoucheText.gameSaves)
            CartoucheInPlaceViewOffer(content, CartoucheInPlaceChoice(title: CartoucheText.backToCartouche, action: {}))
        }
        // Its stage is drawn behind it, over the whole screen.
        content.backgroundColor = .clear
        return GalleryHomeInPlaceFit(content: content)
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// The screen's content, fitted to its width as it is laid out, as the
/// view controller of the screen's window does in the game's process.
private final class GalleryHomeInPlaceFit: UIView {
    private let content: UIView

    init(content: UIView) {
        self.content = content
        super.init(frame: .zero)
        content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("made in code")
    }

    override func layoutSubviews() {
        CartoucheInPlaceViewFit(content, bounds.width)
        super.layoutSubviews()
    }
}
