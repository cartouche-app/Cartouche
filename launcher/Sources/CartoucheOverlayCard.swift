//
//  CartoucheOverlayCard.swift
//  Cartouche
//
//  The card over the console that says what Cartouche does with a game
//  (CartoucheGameWorkView) or offers its own update (CartoucheUpdateView):
//  a symbol, a title and lines, then its progress or its buttons.
//
//  Nothing but its buttons closes it, so they are on the screen whatever it
//  says. An iPhone held sideways is not as tall as many of these cards, and
//  the larger text sizes of the iPhone's settings make some of them taller
//  than an upright one: the words then stand beside the buttons, or scroll
//  over them.
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheOverlayCard<Lines: View, Controls: View>: View {
    private let symbol: String
    /// The symbol pulses while there is nothing to measure.
    private let pulses: Bool
    private let title: String
    /// Whether VoiceOver reads its words as one element, for a step whose
    /// words change as it goes.
    private let readsAsOne: Bool
    /// What it says under its title.
    private let lines: () -> Lines
    /// Its progress and its buttons.
    private let controls: () -> Controls
    @Environment(\.verticalSizeClass) private var heightClass

    /// The least room the words are left before the buttons scroll too: a
    /// few lines of them.
    private static var leastWords: CGFloat { 120 }

    init(symbol: String, pulses: Bool, title: String, readsAsOne: Bool = false,
         @ViewBuilder lines: @escaping () -> Lines, @ViewBuilder controls: @escaping () -> Controls) {
        self.symbol = symbol
        self.pulses = pulses
        self.title = title
        self.readsAsOne = readsAsOne
        self.lines = lines
        self.controls = controls
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            card { stacked { words(.center) } }
            if heightClass == .compact {
                sideways
            } else {
                card { stacked { fittedWords(.center) } }
            }
            // The largest text sizes, with three buttons.
            ScrollView {
                card { stacked { words(.center) } }
                    .frame(maxWidth: .infinity)
            }
            .scrollIndicatorsFlash(onAppear: true)
        }
    }

    private func card<Content: View>(width: CGFloat = 380, padding: CGFloat = 28, margin: CGFloat = 24,
                                     @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(padding)
            .frame(maxWidth: width)
            .cartoucheGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .padding(margin)
    }

    private func stacked<Words: View>(@ViewBuilder _ words: () -> Words) -> some View {
        VStack(spacing: 18) {
            words()
            controls()
        }
    }

    /// The words on the left, the buttons on the right, on a card as wide as
    /// What's new's (CartoucheWhatsNewView).
    private var sideways: some View {
        card(width: 780, padding: 22, margin: 12) {
            HStack(spacing: 24) {
                fittedWords(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 18) {
                    controls()
                }
                .frame(width: 260)
            }
        }
    }

    /// The words in the room the buttons leave: without their symbol when it
    /// takes too much of it, then scrolled.
    private func fittedWords(_ side: HorizontalAlignment) -> some View {
        ViewThatFits(in: .vertical) {
            words(side)
            text(side)
            ScrollView {
                text(side)
                    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: side, vertical: .center))
            }
            .scrollIndicatorsFlash(onAppear: true)
        }
        .frame(idealHeight: Self.leastWords)
    }

    private func words(_ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 18) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 72, height: 72)
                .background(
                    LinearGradient(colors: [CartoucheTheme.indigo, CartoucheTheme.pink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle())
                .symbolEffect(.pulse, options: .repeating, isActive: pulses)
            text(side)
        }
        .modifier(CartoucheReadAsOne(isOn: readsAsOne))
    }

    private func text(_ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 6) {
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .foregroundStyle(Color.white)
                .cartoucheLineLimit(3)
                .minimumScaleFactor(0.8)
            lines()
        }
        .multilineTextAlignment(side == .center ? .center : .leading)
        .modifier(CartoucheReadAsOne(isOn: readsAsOne))
    }
}

@available(iOS 17.0, *)
private struct CartoucheReadAsOne: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.updatesFrequently)
        } else {
            content
        }
    }
}
