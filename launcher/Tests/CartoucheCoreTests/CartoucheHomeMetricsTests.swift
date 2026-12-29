//
//  CartoucheHomeMetricsTests.swift
//  CartoucheCoreTests
//
//  The home's sizes (Sources/CartoucheHomeMetrics.swift): what the game in
//  focus says has two lines and their room on every iPhone upright, what
//  Import a game and All games say fits in a game's room, the covers of a
//  library ready to play keep theirs, and the home holds on the screen of
//  an iPhone Duo folded.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheHomeMetricsTests: XCTestCase {
    /// The room iOS leaves the home on iPhones upright, between the bars.
    /// The iPhone Duo folded keeps its bars on the side.
    private let duoFolded = CGSize(width: 381, height: 640)
    private var upright: [String: CGSize] {
        ["iPhone Duo folded": duoFolded,
         "iPhone 17 Pro": CGSize(width: 402, height: 778),
         "iPhone 14": CGSize(width: 390, height: 763),
         "iPhone 14, larger text": CGSize(width: 320, height: 612)]
    }

    /// The room under a game's title: its badges, its play time and LINES
    /// of what it says, then its buttons.
    private func height(of metrics: CartoucheHomeMetrics, lines: Int) -> CGFloat {
        metrics.titleSize * 1.2 + 6 + 22 + 6 + 16 + 6 + CGFloat(lines) * CartoucheHomeMetrics.lineHeight + 12 + 52
    }

    func testWhatAGameSaysHasTwoLinesAndTheirRoom() {
        for (screen, size) in upright {
            let metrics = CartoucheHomeMetrics(size: size, hasBanner: true)
            XCTAssertFalse(metrics.isWide, screen)
            XCTAssertEqual(metrics.detailLines, 2, screen)
            XCTAssertGreaterThanOrEqual(metrics.heroHeight, height(of: metrics, lines: 2), screen)
        }
        // Beside the shelf, the room below is free.
        XCTAssertEqual(CartoucheHomeMetrics(size: CGSize(width: 750, height: 370)).detailLines, 3)
    }

    func testWhatImportAndAllGamesSayFitsInAGamesRoom() {
        for (screen, size) in upright {
            for hasDetail in [true, false] {
                let metrics = CartoucheHomeMetrics(size: size, hasDetail: hasDetail)
                let height = metrics.titleSize * 1.2 + 6
                    + CGFloat(CartoucheHomeMetrics.textLines) * CartoucheHomeMetrics.lineHeight + 12 + 52
                XCTAssertLessThanOrEqual(height, metrics.heroHeight, "\(screen), \(hasDetail)")
            }
        }
    }

    /// Under a banner of three lines, as the one that offers to renew every
    /// night takes there, the covers stay over their smallest width: nothing
    /// goes under the dock.
    func testTheHomeHoldsOnAnIPhoneDuoFolded() {
        let metrics = CartoucheHomeMetrics(size: duoFolded, hasBanner: true, measuredBanner: 108)
        XCTAssertGreaterThan(metrics.tile, 78)
        XCTAssertEqual(metrics.slack, 0, accuracy: 0.001)
    }

    func testALibraryReadyToPlayKeepsItsCovers() {
        let says = CartoucheHomeMetrics(size: duoFolded, hasBanner: true, measuredBanner: 108)
        let ready = CartoucheHomeMetrics(size: duoFolded, hasBanner: true, measuredBanner: 108, hasDetail: false)
        XCTAssertEqual((ready.tile - says.tile) * CartoucheHomeMetrics.tileHeight, CartoucheHomeMetrics.lineHeight,
                       accuracy: 0.001)
        // A taller screen has the room of both lines whatever the games say.
        let tall = CGSize(width: 402, height: 778)
        XCTAssertEqual(CartoucheHomeMetrics(size: tall, hasDetail: false).heroHeight,
                       CartoucheHomeMetrics(size: tall, hasDetail: true).heroHeight)
    }
}
