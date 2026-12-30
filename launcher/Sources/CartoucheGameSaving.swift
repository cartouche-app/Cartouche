//
//  CartoucheGameSaving.swift
//  Cartouche
//
//  Some games keep the player's progress in memory and write it only as the
//  player closes them (docs/decisions/262.md). Quit, on the console, asks
//  the game's process whether the game is one of them
//  (launcher/Guest/CartoucheGameQuit.m). Most are not, and end at once. One
//  that is has to run to save, for a second or two: its screen comes back
//  over the console (CartoucheGameHost.quit), under this, which says so,
//  and which nobody can play through. Horizon gives a game 15 seconds, and
//  so does this; a player who does not want to wait quits it all the same
//  after 5, as on the Mac.
//

import SwiftUI

/// The times of a quit that the game saves before.
enum CartoucheGameSaving {
    /// How long Cartouche waits for the game's process to say whether the
    /// game saves: it answers in some hundredths of a second, unless it is
    /// stuck.
    static let answer: TimeInterval = 2
    /// How many seconds the game has to save, on screen: Horizon's 15, and
    /// one more, so that a game that takes them all has them all.
    #if CARTOUCHE_HARNESS
    /// In the launcher's harness, as a test sets it.
    static var patience: Int { HarnessLC.savePatience }
    #else
    static let patience = 16
    #endif
    /// How long before the player may end it without waiting.
    static let offersToQuit: TimeInterval = 5
}

/// Over a game that saves before it ends: its name, what it does and for
/// how long at most, then, after a few seconds, the way to end it at once.
@available(iOS 17.0, *)
struct CartoucheGameSavingView: View {
    let name: String
    let quitNow: () -> Void
    /// The way to end the game at once shows.
    @State private var offers: Bool

    /// OFFERS the way to end the game from the start, as the gallery shows
    /// it.
    init(name: String, offers: Bool = false, quitNow: @escaping () -> Void) {
        self.name = name
        self.quitNow = quitNow
        _offers = State(initialValue: offers)
    }

    var body: some View {
        ZStack {
            // The game's picture shows through, so that iOS goes on drawing
            // it: a game that is not drawn waits for its screen.
            CartoucheTheme.stage.opacity(0.86)
                .ignoresSafeArea()
            // A card taller than the screen, in the largest text sizes or
            // on an iPhone held sideways, scrolls.
            ViewThatFits(in: .vertical) {
                card
                ScrollView { card }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: offers)
        .task {
            guard (try? await CartoucheMoment.wait(CartoucheGameSaving.offersToQuit)) != nil else { return }
            offers = true
        }
    }

    private var card: some View {
        VStack(spacing: 18) {
            Image(systemName: "power")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 72, height: 72)
                .background(
                    LinearGradient(colors: [CartoucheTheme.indigo, CartoucheTheme.pink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(name)
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Text(CartoucheText.gameSaves)
                    .font(.subheadline)
                    .foregroundStyle(CartoucheTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            ProgressView()
                .tint(Color.white)
            if offers {
                Button(action: quitNow) {
                    Text(CartoucheText.quitNow)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .cartoucheSecondaryButton()
                .accessibilityIdentifier("game.saving.quitNow")
            }
        }
        .padding(28)
        .frame(maxWidth: 380)
        .cartoucheGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .padding(24)
    }
}
