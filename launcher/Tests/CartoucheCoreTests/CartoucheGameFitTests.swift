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
                         toBuild: Bool = false,
                         needsIML: Bool = true, hasIML: Bool = true, peakMiB: Int? = 6_074, limitMiB: Int? = 8_192,
                         latestHere: String? = "playable") -> CartoucheGameFit.Verdict {
        CartoucheGameFit.verdict(minimumIOS: "26.0", runsMinimumIOS: runsMinimumIOS, readsBCTextures: readsBCTextures,
                                 convertsBCTextures: convertsBCTextures, toBuild: toBuild,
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

    func testAGameStillToBuildFitsAsItsBuildWould() {
        // On an iPhone 13, every game of the library was Not supported,
        // while Cartouche on the Mac and Cartouche Cloud build one that
        // plays there: what else the game needs decides instead.
        XCTAssertEqual(verdict(readsBCTextures: false, toBuild: true), .recommended)
        XCTAssertEqual(verdict(readsBCTextures: false, toBuild: true, latestHere: nil), .untested)
        XCTAssertEqual(verdict(readsBCTextures: false, toBuild: true, limitMiB: 3_376),
                       .notRecommended([.memory(neededMiB: 6_074, limitMiB: 3_376)]))
        XCTAssertEqual(verdict(runsMinimumIOS: false, readsBCTextures: false, toBuild: true),
                       .unsupported([.iOS(minimum: "26.0")]))
        XCTAssertNil(CartoucheGameFit.verdictWithoutSheet(readsBCTextures: false, toBuild: true))
    }

    func testAGameNeedsABuildWhereTheGPUReadsNoBCTextures() {
        func needsBuild(_ graphics: String?, reads: Bool = false, converts: Bool = false) -> Bool {
            CartoucheGameFit.needsBuild(graphics: graphics, readsBCTextures: reads, convertsBCTextures: converts)
        }
        // Mario Kart World, Breath of the Wild, Hades, and a game the list
        // does not know.
        for graphics in ["NVN2", "NVN", "Vulkan", nil] { XCTAssertTrue(needsBuild(graphics)) }
        // OpenGL's textures stay as they are in every build: the game does
        // not play there, and its sheet says so.
        for graphics in ["OpenGL", "NVN + OpenGL ES"] { XCTAssertFalse(needsBuild(graphics)) }
        // The player's build converts them already, or the GPU reads them.
        XCTAssertFalse(needsBuild("NVN", converts: true))
        XCTAssertFalse(needsBuild("NVN", reads: true))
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

    /// A sheet's result, on a model the game plays on unless STATUS says
    /// otherwise.
    private typealias Peak = (device: String, peakMiB: Int?, status: String)

    private func peak(_ device: String, _ peakMiB: Int?, status: String = "playable") -> Peak {
        (device, peakMiB, status)
    }

    /// Ocarina of Time's sheet of 10 December: its iPhones' results and
    /// its first iPads' (docs/decisions/225.md).
    private var ocarina: [Peak] {
        [peak("iPad16,3", 6_257), peak("iPad19,1", 8_243),
         peak("iPhone18,1", 7_250), peak("iPhone18,2", 7_578), peak("iPhone19,2", 8_041), peak("iPhone19,4", 8_100)]
    }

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
        let raiders = [peak("iPad17,1", 7_680), peak("iPhone19,4", nil)]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: raiders, on: "iPhone19,4"), 7_680)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: raiders, on: "iPad17,1"), 7_680)
        // A Mac has no result of its kind: the highest of all.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: ocarina, on: "Mac16,13"), 8_243)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: [], on: "iPhone19,4"), nil)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: 5_499, results: [], on: "iPhone19,4"), 5_499)
    }

    /// Super Mario Odyssey's sheet of 24 December: two iPhones with 8 GB,
    /// one with 12, and two iPads (docs/decisions/246.md).
    private var odyssey: [Peak] {
        [peak("iPad13,8", 5_668), peak("iPad15,7", 3_931, status: "playable-with-issues"),
         peak("iPhone16,1", 6_135), peak("iPhone16,2", 5_332), peak("iPhone19,4", 4_278)]
    }

    /// Whether a game that needs Increased Memory Limit starts behind the
    /// console of an iPhone with 12 GB, which gives it 6,144 MiB there and
    /// 8,192 in Cartouche's place, by the peak its sheet gives it on DEVICE.
    private func startsBehind(_ results: [Peak], on device: String, memoryGB: Int? = nil) -> Bool {
        CartoucheGamePlace.startsBehind(
            needsIML: true, peakMiB: CartoucheGameFit.peakMiB(sheetMiB: nil, results: results, on: device, memoryGB: memoryGB),
            behindMiB: 6_144, ownMiB: 8_192)
    }

    func testAnIPhoneReadsFirstThePeaksOfIPhonesWithAsMuchMemory() {
        // Every iPhone with 12 GB reads the Duo's peak, and starts the game
        // behind the console, with the Home button: the iPhone 15 Pro's sent
        // it to Cartouche's place there.
        for device in ["iPhone18,1", "iPhone18,2", "iPhone18,4", "iPhone19,2", "iPhone19,3", "iPhone19,4", "iPhone19,7"] {
            XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: device), 4_278, device)
            XCTAssertTrue(startsBehind(odyssey, on: device), device)
        }
        // Mario Kart 8 Deluxe, on the same day: the highest of the three.
        let mk8 = [peak("iPhone17,2", 5_834, status: "playable-with-issues"), peak("iPhone18,1", 4_453),
                   peak("iPhone18,2", 3_493), peak("iPhone18,3", 6_093), peak("iPhone19,4", 3_715)]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: mk8, on: "iPhone19,4"), 4_453)
        XCTAssertTrue(startsBehind(mk8, on: "iPhone19,4"))
        // An iPhone with 8 GB reads those with 8, and Ocarina of Time's
        // 4,639 there no longer says that the game needs 8,100.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone17,3"), 6_135)
        let measured = ocarina + [peak("iPhone18,3", 4_639, status: "playable-with-issues")]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: measured, on: "iPhone17,1"), 4_639)
        // Still to Cartouche's place on an iPhone with 12 GB.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: measured, on: "iPhone18,1"), 8_100)
        XCTAssertFalse(startsBehind(measured, on: "iPhone18,1"))
        // None with 6 GB: the highest of the iPhones'. The sheet's own peak
        // counts on every iPhone, and an iPad still reads the iPads'.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone15,4"), 6_135)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: 5_900, results: odyssey, on: "iPhone19,4"), 5_900)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPad15,7", memoryGB: 6), 5_668)
    }

    func testAPeakWhereTheGameDoesNotPlayIsNotWhatItNeeds() {
        // Donkey Kong Bananza crashed in half of its sessions on the iPhone
        // 16 Pro Max, at 2,233 MiB at most: with that, an iPhone with 8 GB
        // whose games have 3,376 MiB behind the console, without Increased
        // Memory Limit, would start it there, where iOS stopped it.
        let bananza = [peak("iPhone17,2", 2_233, status: "boots"), peak("iPhone18,2", 3_727, status: "playable-with-issues"),
                       peak("iPhone19,3", 4_600, status: "playable-with-issues")]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: bananza, on: "iPhone17,2"), 4_600)
        // Nor does it on an iPhone 13, where iOS stopped 39 of DRAGON BALL:
        // Sparking! ZERO's 63 sessions for their memory.
        let sparking = [peak("iPhone14,5", 2_368, status: "boots"), peak("iPhone18,2", 3_311)]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: sparking, on: "iPhone14,5"), 3_311)
        // On the only iPhones measured, it is all there is.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: [peak("iPhone17,2", 2_233, status: "boots")],
                                                on: "iPhone17,2"), 2_233)
    }

    func testAnIPhoneOutAfterThisListCountsTheMemoryIOSSaysItHas() {
        // Without it, only its own model's results are like it.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone99,1", memoryGB: 12), 4_278)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone99,1", memoryGB: 16), 6_135)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone99,1"), 6_135)
        let later = odyssey + [peak("iPhone99,1", 4_800), peak("iPhone99,2", 7_000)]
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: later, on: "iPhone99,1"), 4_800)
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: later, on: "iPhone99,1", memoryGB: 12), 4_800)
        // The list's comes first: the simulator says the Mac's memory.
        XCTAssertEqual(CartoucheGameFit.peakMiB(sheetMiB: nil, results: odyssey, on: "iPhone19,4", memoryGB: 8), 4_278)
    }
}
