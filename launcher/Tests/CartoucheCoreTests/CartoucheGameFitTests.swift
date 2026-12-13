//
//  CartoucheGameFitTests.swift
//  CartoucheCoreTests
//
//  How a game fits this iPhone (Sources/CartoucheGameFit.swift): nxnative
//  refuses a GPU that cannot read BC-compressed textures, the A16's and
//  older, for every game, with a sheet or without, unless the player's
//  build converts them.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGameFitTests: XCTestCase {
    /// Mario Kart World's sheet, on an iPhone with iOS 26, Increased Memory
    /// Limit and Game Mode.
    private func verdict(runsMinimumIOS: Bool = true, readsBCTextures: Bool = true, convertsBCTextures: Bool = false,
                         needsIML: Bool = true, hasIML: Bool = true, peakMiB: Int? = 6_074, limitMiB: Int? = 8_192,
                         latestHere: String? = "playable") -> CartoucheGameFit.Verdict {
        CartoucheGameFit.verdict(minimumIOS: "26.0", runsMinimumIOS: runsMinimumIOS, readsBCTextures: readsBCTextures,
                                 convertsBCTextures: convertsBCTextures,
                                 needsIML: needsIML, hasIML: hasIML, peakMiB: peakMiB, limitMiB: limitMiB,
                                 latestHere: latestHere)
    }

    func testAGPUWithoutBCTexturesRefusesEveryGame() {
        // Whatever the sheet says, Mario Kart World's or one that asks for
        // nothing: the game would close before its first image.
        XCTAssertEqual(verdict(readsBCTextures: false), .unsupported([.gpu]))
        XCTAssertEqual(verdict(readsBCTextures: false, needsIML: false, peakMiB: nil, latestHere: nil),
                       .unsupported([.gpu]))
        XCTAssertEqual(verdict(runsMinimumIOS: false, readsBCTextures: false), .unsupported([.iOS(minimum: "26.0"), .gpu]))
    }

    func testAGameWithoutASheetSaysSoOnAGPUNxnativeRefuses() {
        // Silksong, Skyward Sword HD and Wonder, which have none, closed at
        // once on an iPhone 13 Pro and an iPhone 15.
        XCTAssertEqual(CartoucheGameFit.verdictWithoutSheet(readsBCTextures: false), .unsupported([.gpu]))
        XCTAssertNil(CartoucheGameFit.verdictWithoutSheet(readsBCTextures: true))
    }

    func testABuildThatConvertsTheTexturesLiftsTheGPU() {
        // A fork of nxnative stores BC1–3 as ASTC and decompresses the rest
        // (CartoucheBCConversion): Metroid Dread and Breath of the Wild ran
        // on an iPhone 15 so. What else the game needs still counts.
        XCTAssertEqual(verdict(readsBCTextures: false, convertsBCTextures: true), .recommended)
        XCTAssertEqual(verdict(readsBCTextures: false, convertsBCTextures: true, latestHere: nil), .untested)
        XCTAssertEqual(verdict(readsBCTextures: false, convertsBCTextures: true, hasIML: false),
                       .notRecommended([.increasedMemoryLimit]))
        XCTAssertEqual(verdict(runsMinimumIOS: false, readsBCTextures: false, convertsBCTextures: true),
                       .unsupported([.iOS(minimum: "26.0")]))
        // Without a sheet, nothing is then known against it.
        XCTAssertNil(CartoucheGameFit.verdictWithoutSheet(readsBCTextures: false, convertsBCTextures: true))
        // Where the GPU reads them, it changes nothing.
        XCTAssertEqual(verdict(convertsBCTextures: true), verdict())
    }

    func testWithWhatTheGameNeedsTheTestersDecide() {
        XCTAssertEqual(verdict(), .recommended)
        XCTAssertEqual(verdict(latestHere: "playable-with-issues"), .recommended)
        XCTAssertEqual(verdict(latestHere: nil), .untested)
        XCTAssertEqual(verdict(latestHere: "starts"), .untested)
        XCTAssertEqual(verdict(latestHere: "does-not-run"), .notRecommended([.doesNotRun]))
    }

    func testWhatCartouchesSignatureAndMemoryLackAreWarnings() {
        XCTAssertEqual(verdict(hasIML: false), .notRecommended([.increasedMemoryLimit]))
        XCTAssertEqual(verdict(needsIML: false, hasIML: false), .recommended)
        XCTAssertEqual(verdict(limitMiB: 6_000), .notRecommended([.memory(neededMiB: 6_074, limitMiB: 6_000)]))
        XCTAssertEqual(verdict(limitMiB: nil), .recommended)
        XCTAssertEqual(verdict(hasIML: false, limitMiB: 3_376, latestHere: "does-not-run"),
                       .notRecommended([.increasedMemoryLimit, .memory(neededMiB: 6_074, limitMiB: 3_376), .doesNotRun]))
    }

    func testAnOlderIOSRefusesTheGame() {
        XCTAssertEqual(verdict(runsMinimumIOS: false), .unsupported([.iOS(minimum: "26.0")]))
        XCTAssertEqual(verdict(runsMinimumIOS: false, hasIML: false), .unsupported([.iOS(minimum: "26.0")]))
    }

    /// Ocarina of Time's sheet of 10 December: its iPhones' results and
    /// its first iPads' (docs/decisions/225.md).
    private let ocarina: [(device: String, peakMiB: Int?)] = [
        ("iPad16,3", 6_257), ("iPad19,1", 8_243),
        ("iPhone18,1", 7_250), ("iPhone18,2", 7_578), ("iPhone19,2", 8_041), ("iPhone19,4", 8_100),
    ]

    func testAnIPhoneReadsTheIPhonesPeaksAndAnIPadTheIPads() {
        // On an iPhone, the iPads' 8,243 MiB would be above the 8,192 an
        // iPhone of 12 GB gives the game in Cartouche's place, where it
        // peaked at 8,100.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "iPhone18,2"), 8_100)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "iPhone16,1"), 8_100)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "iPad19,1"), 8_243)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "iPad13,8"), 8_243)
        // The sheet's own peak counts on every device.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: 9_000, results: ocarina, on: "iPhone18,2"), 9_000)
    }

    func testWithoutAPeakOfItsKindADeviceReadsEveryResult() {
        // Splatoon Raiders: a tester's result on an iPad, and none on an
        // iPhone; a result without a peak is not one.
        let raiders: [(device: String, peakMiB: Int?)] = [("iPad17,1", 7_680), ("iPhone19,4", nil)]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: raiders, on: "iPhone19,4"), 7_680)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: raiders, on: "iPad17,1"), 7_680)
        // A Mac has no result of its kind: the highest of all.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "Mac16,13"), 8_243)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: [], on: "iPhone19,4"), nil)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: 5_499, results: [], on: "iPhone19,4"), 5_499)
    }
}
