//
//  CartoucheHomeMetrics.swift
//  Cartouche
//
//  The sizes of the home (CartoucheHomeView) for the space the screen gives
//  it, on the iPhone, on the iPad and in the Mac's console: the shelf's
//  covers take what the top bar, a banner, the game in focus and the dock
//  leave them, so that the home holds on the screen without scrolling. Apart
//  from the view, so that its tests need no screen.
//

import Foundation

/// The sizes of the home for the space the screen gives it.
struct CartoucheHomeMetrics {
    let size: CGSize
    /// The setup banner, or the guide's card, is over the shelf.
    var hasBanner = false
    /// The game in focus is under the shelf, or beside it.
    var hasHero = true
    /// The banner's height as the home laid it out; bannerHeight until
    /// it has.
    var measuredBanner: CGFloat? = nil
    /// The filter beside the shelf's title, taller than the title.
    var hasFilter = false
    /// A game of the shelf has a sentence under its badges: what stops it,
    /// or what the player can do with it. While all of them are ready to
    /// play, none has.
    var hasDetail = true

    static let topBarHeight: CGFloat = 44
    static let bannerHeight: CGFloat = 72
    /// The shelf's title and the space under it.
    static let shelfTitleHeight: CGFloat = 26
    /// The filter beside it, and what it adds to the title's height.
    static let filterHeight: CGFloat = 28
    static let filterExtraHeight: CGFloat = 12
    /// The dock's bar (dockLabel, 50, and 5 around it) and the space
    /// around it at the bottom of the screen.
    static let dockHeight: CGFloat = 60
    static let dockTopPadding: CGFloat = 10
    static let dockBottomPadding: CGFloat = 6
    /// A cover's width over its height (CartoucheTheme.labelAspect).
    static let coverAspect: CGFloat = 0.68
    /// A cover's height for its width, with the room above and below it
    /// for the focused one's ring (shelf(title:width:)).
    static let tileHeight: CGFloat = 1 / coverAspect + 0.2

    /// Wider than tall: the shelf beside the game in focus, the dock in
    /// the top bar.
    var isWide: Bool { size.width > size.height * 1.15 }
    /// Too short for the roomy layout: the iPhone Duo folded, an iPhone
    /// sideways.
    var isShort: Bool { size.height < 720 }
    var margin: CGFloat { size.width >= 600 ? 28 : 18 }
    var spacing: CGFloat { isShort ? 12 : 20 }
    var verticalPadding: CGFloat { isShort ? 8 : 12 }
    /// The narrowest the game in focus gets beside the shelf: its name,
    /// its badges, and Play with its other buttons round beside it.
    static let heroMinWidth: CGFloat = 250
    /// Beside the game in focus, 0.6 of the width, or less where the game
    /// would get under heroMinWidth, as on the Duo folded and sideways,
    /// but never under half of it.
    var shelfWidth: CGFloat {
        let width = size.width - 2 * margin
        guard hasHero else { return width }
        return max(min(width * 0.6, width - columnGap - Self.heroMinWidth), width * 0.5)
    }
    /// Beside the game in focus, the space between it and the shelf.
    var columnGap: CGFloat { spacing * 1.5 }
    /// Where the shelf starts to fade, from the screen's margin to the
    /// end of the gap: at the end of its column.
    var shelfFadeStart: CGFloat {
        (margin + shelfWidth) / (margin + shelfWidth + columnGap)
    }
    var titleSize: CGFloat { isWide || isShort ? 26 : (size.width >= 600 ? 34 : 30) }
    /// The lines of what the game in focus says. Under the shelf, whose
    /// room counts them (heroHeight): two, as a line of the iPhone Duo
    /// folded holds half of what most of them say. Beside the shelf, which
    /// leaves room below it: three.
    var detailLines: Int { isWide ? 3 : 2 }
    /// The lines of what Import a game and All games say. They have neither
    /// badges nor play time, whose room takes a third line; beside the
    /// shelf, three hold the whole of what Import a game says on an iPhone
    /// Duo unfolded sideways before the player's first game.
    static let textLines = 3
    /// A line's height, in the type of what they say.
    static let lineHeight: CGFloat = 20

    /// The height of the game in focus, upright: its name, its badges,
    /// its play time and size (CartoucheGameStatsLine), two lines about
    /// it and its buttons. On a short screen where no game has anything to
    /// say, the second line's room is the covers'.
    var heroHeight: CGFloat {
        let detail = Self.lineHeight * (isShort && !hasDetail ? 1 : 2)
        return titleSize * 1.2 + 6 + 22 + 6 + 16 + 6 + detail + 12 + 52
    }

    /// The height left to the shelf's covers once the top bar, the
    /// banner, the shelf's title, the game in focus and the dock have
    /// theirs.
    private var shelfSpace: CGFloat {
        // The shelf under the top bar.
        var fixed = 2 * verticalPadding + Self.topBarHeight + spacing + Self.shelfTitleHeight
        if hasFilter { fixed += Self.filterExtraHeight }
        if hasBanner { fixed += (measuredBanner ?? Self.bannerHeight) + spacing }
        if !isWide {
            // The game in focus under the shelf, the dock under them.
            fixed += Self.dockTopPadding + Self.dockHeight + Self.dockBottomPadding
            if hasHero { fixed += spacing + heroHeight }
        }
        return max(size.height - fixed, 0)
    }

    /// A cover's width: as tall as the room allows, up to about two
    /// covers and a third across the shelf.
    var tile: CGFloat {
        let byHeight = shelfSpace / Self.tileHeight
        let byWidth = isWide ? shelfWidth * 0.4 : size.width * 0.36
        let smallest: CGFloat = isWide ? 60 : 78
        return min(max(min(byHeight, byWidth), smallest), 200)
    }

    /// The height the shelf leaves of the room the screen gives it, half
    /// of which goes over it, so that the shelf and the game in focus
    /// stand in the middle.
    var slack: CGFloat { max(shelfSpace - tile * Self.tileHeight, 0) }
}
