//
//  CartoucheGamePlaceTests.swift
//  CartoucheCoreTests
//
//  Where a game has the memory it needs, behind the console or in
//  Cartouche's place (Sources/CartoucheGamePlace.swift), with the limits
//  measured on an iPhone with 12 GB and Increased Memory Limit: 8,192 MiB for
//  Cartouche with Game Mode, 6,144 for a game's process behind the console,
//  and 3,376 for a process without the capability. Why a game starts in
//  Cartouche's place, for its sheet: its memory, or its microphone, which
//  iOS gives it there only. What follows a game's
//  first measurement there, and its end, and what Cartouche keeps of the
//  capability, and of its own highest limit, from one launch to the next.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGamePlaceTests: XCTestCase {
    private let own = 8_192

    func testBeforeAnyGameRanBehindTheConsoleEveryGameTriesThere() {
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 9_000, behindMiB: nil, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.staysInPlace(behindMiB: nil, ownMiB: own))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: nil, ownMiB: own), own)
        XCTAssertNil(CartoucheGamePlace.gameLimitMiB(behindMiB: nil, ownMiB: nil))
    }

    func testWithGameModeCartouchesPlaceHasMoreForTheGamesThatNeedIt() {
        let behind = 6_144
        XCTAssertTrue(CartoucheGamePlace.cartoucheHasMore(than: behind, ownMiB: own))
        // A game whose peak leaves it room keeps the console.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 5_000, behindMiB: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 5_376, behindMiB: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: behind, ownMiB: own))
        // One that needs more, or all it can have, has 8,192 in Cartouche's
        // place: Mario Kart World peaked at up to 6,074 MiB.
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 6_074, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 5_400, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 7_000, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.staysInPlace(behindMiB: behind, ownMiB: own))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: behind, ownMiB: own), own)
    }

    func testAProcessWithoutTheCapabilitySendsTheGamesThatNeedItToCartouchesPlace() {
        let behind = 3_376
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 5_000, behindMiB: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 2_500, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 3_000, behindMiB: behind, ownMiB: own))
        // Until the process says it ran without the capability (below).
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.sendsGamesInPlace(behindMiB: behind, behindLacksIML: false, ownMiB: own))
    }

    func testOnceTheProcessRanWithoutTheCapabilityOnlyAGameWhosePeakFitsStaysThere() {
        let behind = 3_376
        // Donkey Kong Bananza, which has no sheet: iOS stopped it there
        // within seconds, four times.
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: behind,
                                                       behindLacksIML: true, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: behind,
                                                       behindLacksIML: true, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 6_074, behindMiB: behind,
                                                       behindLacksIML: true, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 2_500, behindMiB: behind,
                                                      behindLacksIML: true, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.sendsGamesInPlace(behindMiB: behind, behindLacksIML: true, ownMiB: own))
        // Without Game Mode, Cartouche's place still has more.
        XCTAssertTrue(CartoucheGamePlace.sendsGamesInPlace(behindMiB: behind, behindLacksIML: true, ownMiB: 6_143))
        // Without the capability in Cartouche either, it has no more: every
        // game stays behind the console.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: behind,
                                                      behindLacksIML: true, ownMiB: 3_376))
        XCTAssertFalse(CartoucheGamePlace.sendsGamesInPlace(behindMiB: behind, behindLacksIML: true, ownMiB: 3_376))
        // Nothing measured there yet: every game tries there.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: nil,
                                                      behindLacksIML: true, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.sendsGamesInPlace(behindMiB: nil, behindLacksIML: true, ownMiB: own))
        // The capability back: the sheet decides, as before.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: nil, behindMiB: 6_144,
                                                      behindLacksIML: false, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.sendsGamesInPlace(behindMiB: 6_144, behindLacksIML: false, ownMiB: own))
    }

    func testAGameKeepsAnEighthOfItsLimitOrHalfAGibibyte() {
        XCTAssertEqual(CartoucheGamePlace.roomMiB(under: 6_144), 768)
        XCTAssertEqual(CartoucheGamePlace.roomMiB(under: 8_192), 1_024)
        XCTAssertEqual(CartoucheGamePlace.roomMiB(under: 3_376), 512)
    }

    func testLimitsWithinTheMarginCountAsTheSame() {
        // Increased Memory Limit gave Cartouche 6,143 MiB and a game's process 6,144.
        XCTAssertFalse(CartoucheGamePlace.cartoucheHasMore(than: 6_144, ownMiB: 6_143))
        XCTAssertFalse(CartoucheGamePlace.cartoucheHasMore(than: 6_143, ownMiB: 6_144))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: 8_000, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: 7_800, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.staysInPlace(behindMiB: 8_000, ownMiB: own))
    }

    func testWithGameModeBehindTheConsoleTooEveryGameStaysThere() {
        let behind = own
        XCTAssertFalse(CartoucheGamePlace.cartoucheHasMore(than: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: behind, ownMiB: own))
        // Even one that needs more than either: Cartouche's place has no more.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 9_000, behindMiB: behind, ownMiB: own))
        // One iOS stopped there before, near its limit, goes back there.
        XCTAssertFalse(CartoucheGamePlace.staysInPlace(behindMiB: behind, ownMiB: own))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: behind, ownMiB: own), own)
    }

    func testWithMoreBehindTheConsoleTheSheetCountsThatLimit() {
        let behind = 9_216
        XCTAssertFalse(CartoucheGamePlace.cartoucheHasMore(than: behind, ownMiB: own))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 9_000, behindMiB: behind, ownMiB: own))
        XCTAssertFalse(CartoucheGamePlace.staysInPlace(behindMiB: behind, ownMiB: own))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: behind, ownMiB: own), behind)
    }

    func testWithoutCartouchesOwnLimitItsPlaceCountsAsHavingMore() {
        XCTAssertTrue(CartoucheGamePlace.cartoucheHasMore(than: 8_192, ownMiB: nil))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 9_000, behindMiB: 6_144, ownMiB: nil))
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: nil, behindMiB: 6_144, ownMiB: nil))
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: false, peakMiB: 5_000, behindMiB: 6_144, ownMiB: nil))
        XCTAssertTrue(CartoucheGamePlace.staysInPlace(behindMiB: 6_144, ownMiB: nil))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: 6_144, ownMiB: nil), 6_144)
    }
}

/// Why a game starts in Cartouche's place, as its sheet says it, with
/// whether the player can try it behind the console again.
final class CartoucheGameInPlaceTests: XCTestCase {
    private func inPlace(marked: Bool = false, needsIML: Bool = false, peak: Int? = nil, behind: Int? = 6_144,
                         lacksIML: Bool = false, own: Int? = 8_192, hears: Bool = false) -> CartoucheGamePlace.InPlace? {
        CartoucheGamePlace.inPlace(marked: marked, needsIML: needsIML, peakMiB: peak, behindMiB: behind,
                                   behindLacksIML: lacksIML, ownMiB: own, hearsPlayer: hears)
    }

    /// A game's choices, as its preferences keep them.
    private final class Choices: CartoucheGameChoices {
        private var values: [String: String]
        init(_ values: [String: String] = [:]) { self.values = values }
        func string(forKey key: String) -> String? { values[key] }
        func data(forKey key: String) -> Data? { nil }
        func set(_ value: Any?, forKey key: String) { values[key] = value as? String }
    }

    func testAGameHearsThePlayerOnceTheyTurnItsMicrophoneOn() {
        let on = Choices(["launcher.DM_MIC": "1"])
        XCTAssertTrue(CartoucheGamePlace.hearsPlayer(choices: on, fixed: [:]))
        XCTAssertFalse(CartoucheGamePlace.hearsPlayer(choices: Choices(), fixed: [:]), "off until the player turns it on")
        XCTAssertFalse(CartoucheGamePlace.hearsPlayer(choices: Choices(["launcher.DM_MIC": "0"]), fixed: [:]))
        XCTAssertFalse(CartoucheGamePlace.hearsPlayer(choices: Choices(["launcher.DM_MIC_GAIN": "1"]), fixed: [:]))
        XCTAssertFalse(CartoucheGamePlace.hearsPlayer(choices: nil, fixed: [:]), "a game that never started")
        // nxnative keeps an env file over the player's choices.
        XCTAssertTrue(CartoucheGamePlace.hearsPlayer(choices: Choices(), fixed: ["DM_MIC": "1"]))
        XCTAssertFalse(CartoucheGamePlace.hearsPlayer(choices: on, fixed: ["DM_MIC": "0"]))
    }

    func testAGameThatHearsThePlayerNeverStartsBehindTheConsole() {
        // Whatever its memory: before any game ran there, with room there,
        // or once Cartouche's place has no more.
        XCTAssertEqual(inPlace(behind: nil, hears: true), .hearsPlayer)
        XCTAssertEqual(inPlace(peak: 3_000, hears: true), .hearsPlayer)
        XCTAssertEqual(inPlace(needsIML: true, peak: 8_187, own: 6_143, hears: true), .hearsPlayer)
        // Trying behind the console again would change nothing while its
        // microphone is on: the sheet says that first.
        XCTAssertEqual(inPlace(marked: true, hears: true), .hearsPlayer)
        XCTAssertEqual(inPlace(behind: 3_376, lacksIML: true, hears: true), .hearsPlayer)
        // Its microphone turned off, it would start there all the same.
        XCTAssertEqual(inPlace(needsIML: true, peak: 8_187, hears: true), .needsMore)
        XCTAssertEqual(inPlace(peak: 5_000, behind: 3_376, lacksIML: true, hears: true),
                       .withoutIML(limitMiB: 3_376, canTry: false))
    }

    func testAGameThatNeedsMoreByItsSheetSaysSo() {
        // Mario Kart World, up to 8,187 MiB, on an iPhone with 12 GB: its
        // sheet said nothing, though the game started in Cartouche's place.
        XCTAssertEqual(inPlace(needsIML: true, peak: 8_187), .needsMore)
        // Pokopia's peak comes within the room Cartouche counts as near the
        // limit there.
        XCTAssertEqual(inPlace(peak: 5_566), .needsMore)
        // The capability, without a peak.
        XCTAssertEqual(inPlace(needsIML: true), .needsMore)
        // Started there after its first measurement too: trying again would
        // change nothing, by its sheet.
        XCTAssertEqual(inPlace(marked: true, needsIML: true, peak: 8_187), .needsMore)
    }

    func testAGameIOSStoppedBehindTheConsoleCanTryThereAgain() {
        XCTAssertEqual(inPlace(marked: true), .stoppedBehind)
        XCTAssertEqual(inPlace(marked: true, needsIML: true, peak: 5_000), .stoppedBehind)
        // Once Cartouche's place has no more, it goes behind the console.
        XCTAssertNil(inPlace(marked: true, own: 6_143))
    }

    func testWithoutTheCapabilityThereAGameThatMayFitCanTryAgain() {
        // Donkey Kong Bananza, as when it had no sheet.
        XCTAssertEqual(inPlace(behind: 3_376, lacksIML: true), .withoutIML(limitMiB: 3_376, canTry: true))
        // Its sheet says it needs more than that limit: trying again would
        // change nothing.
        XCTAssertEqual(inPlace(needsIML: true, peak: 8_187, behind: 3_376, lacksIML: true),
                       .withoutIML(limitMiB: 3_376, canTry: false))
        XCTAssertEqual(inPlace(needsIML: true, behind: 3_376, lacksIML: true), .withoutIML(limitMiB: 3_376, canTry: false))
    }

    func testAGameBehindTheConsoleSaysNothing() {
        // Donkey Kong Bananza and Link's Awakening, by their sheets.
        XCTAssertNil(inPlace(needsIML: true, peak: 4_600))
        XCTAssertNil(inPlace(peak: 2_613))
        XCTAssertNil(inPlace())
        XCTAssertNil(inPlace(peak: 2_613, behind: 3_376, lacksIML: true))
        // Before any game ran there, and where Cartouche has no more.
        XCTAssertNil(inPlace(needsIML: true, peak: 8_187, behind: nil))
        XCTAssertNil(inPlace(needsIML: true, peak: 8_187, own: 6_143))
    }

    /// Whatever the limits: a reason for each game that Cartouche's place
    /// takes, none for the others, and the player offered to try again only
    /// where that puts the game behind the console.
    func testAGameHasAReasonWhenItStartsInCartouchesPlaceOnly() {
        for marked in [false, true] {
            for needsIML in [false, true] {
                for peak in [nil, 2_500, 5_000, 5_376, 5_377, 8_187] {
                    for behind in [nil, 3_376, 6_144, 8_192] {
                        for lacksIML in [false, true] {
                            for own in [nil, 3_376, 6_143, 8_192] {
                                let fits = { (lacks: Bool) in
                                    CartoucheGamePlace.startsBehind(needsIML: needsIML, peakMiB: peak, behindMiB: behind,
                                                                    behindLacksIML: lacks, ownMiB: own)
                                }
                                let stays = marked && CartoucheGamePlace.staysInPlace(behindMiB: behind, ownMiB: own)
                                let why = inPlace(marked: marked, needsIML: needsIML, peak: peak, behind: behind,
                                                  lacksIML: lacksIML, own: own)
                                let game = "marked \(marked), IML \(needsIML), peak \(peak ?? 0), "
                                    + "behind \(behind ?? 0), lacks IML \(lacksIML), own \(own ?? 0)"
                                XCTAssertEqual(why == nil, fits(lacksIML) && !stays, game)
                                switch why {
                                case .needsMore: XCTAssertFalse(fits(false), game)
                                case .stoppedBehind: XCTAssertTrue(fits(lacksIML), game)
                                case .withoutIML(let limitMiB, let canTry):
                                    XCTAssertEqual(limitMiB, behind, game)
                                    XCTAssertEqual(canTry, fits(false), game)
                                case .hearsPlayer: XCTFail("its microphone is off: " + game)
                                case nil: break
                                }
                                // With its microphone on, never behind the
                                // console: its microphone is why when it
                                // fits there, its memory otherwise.
                                let hears = inPlace(marked: marked, needsIML: needsIML, peak: peak, behind: behind,
                                                    lacksIML: lacksIML, own: own, hears: true)
                                XCTAssertNotNil(hears, game)
                                XCTAssertEqual(hears, fits(false) ? .hearsPlayer : why, game)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// What follows the first measurement of a game behind the console, three
/// seconds in, and its end when iOS stopped it there.
final class CartoucheGamePlaceAfterTests: XCTestCase {
    private let own = 8_192

    private func afterMeasure(limit: Int, needsIML: Bool = false, peak: Int? = nil,
                              lacksIML: Bool) -> CartoucheGamePlace.AfterMeasure {
        CartoucheGamePlace.afterMeasure(limitMiB: limit, needsIML: needsIML, peakMiB: peak,
                                        behindLacksIML: lacksIML, ownMiB: own)
    }

    private func afterStop(limit: Int?, nearLimit: Bool = false, inFront: Bool = true, pending: Bool = false,
                           needsIML: Bool = false, peak: Int? = nil, lacksIML: Bool,
                           own: Int? = 8_192) -> CartoucheGamePlace.AfterStop {
        CartoucheGamePlace.afterStop(limitMiB: limit, nearLimit: nearLimit, wasInFront: inFront, startPending: pending,
                                     needsIML: needsIML, peakMiB: peak, behindLacksIML: lacksIML, ownMiB: own)
    }

    func testAGameMeasuredWithoutTheCapabilityStartsAgainInCartouchesPlaceUnmarked() {
        // Donkey Kong Bananza, which has no sheet, with 3,376 MiB.
        XCTAssertEqual(afterMeasure(limit: 3_376, lacksIML: true), .startsAgainInPlace(fromNowOn: false))
        XCTAssertEqual(afterMeasure(limit: 3_376, needsIML: true, peak: 6_074, lacksIML: true),
                       .startsAgainInPlace(fromNowOn: false))
        // A peak that fits there keeps the console.
        XCTAssertEqual(afterMeasure(limit: 3_376, peak: 2_500, lacksIML: true), .staysBehind)
    }

    func testAGameMeasuredWithTheCapabilityGoesByItsSheet() {
        XCTAssertEqual(afterMeasure(limit: 6_144, lacksIML: false), .staysBehind)
        XCTAssertEqual(afterMeasure(limit: 6_144, peak: 5_000, lacksIML: false), .staysBehind)
        // Mario Kart World, up to 6,074 MiB: in Cartouche's place from then on.
        XCTAssertEqual(afterMeasure(limit: 6_144, needsIML: true, peak: 6_074, lacksIML: false),
                       .startsAgainInPlace(fromNowOn: true))
        XCTAssertEqual(afterMeasure(limit: 6_144, needsIML: true, lacksIML: false), .startsAgainInPlace(fromNowOn: true))
        // A peak that does not fit 3,376 MiB, without the record of the
        // capability missing: marked, as before.
        XCTAssertEqual(afterMeasure(limit: 3_376, peak: 5_000, lacksIML: false), .startsAgainInPlace(fromNowOn: true))
    }

    func testAGameStoppedEarlyWithoutTheCapabilityStartsAgainInCartouchesPlace() {
        // Donkey Kong Bananza: iOS stopped it within two seconds, before its
        // first measurement, on screen.
        XCTAssertEqual(afterStop(limit: 3_376, lacksIML: true), .startsAgainInPlace)
        XCTAssertEqual(afterStop(limit: 3_376, nearLimit: true, lacksIML: true), .startsAgainInPlace)
        XCTAssertEqual(afterStop(limit: 3_376, needsIML: true, lacksIML: true), .startsAgainInPlace)
        // Without Game Mode, Cartouche's 6,143 MiB still are more.
        XCTAssertEqual(afterStop(limit: 3_376, lacksIML: true, own: 6_143), .startsAgainInPlace)
    }

    func testAGameStoppedForAnotherCauseDoesNotStartAgain() {
        // In the background, or without a reading: the console says so.
        XCTAssertEqual(afterStop(limit: 3_376, inFront: false, lacksIML: true), .stopped)
        XCTAssertEqual(afterStop(limit: nil, lacksIML: true), .stopped)
        // Already to start again, as after its first measurement.
        XCTAssertEqual(afterStop(limit: 3_376, pending: true, lacksIML: true), .stopped)
        // Its peak fits there: it did not stop for the capability.
        XCTAssertEqual(afterStop(limit: 3_376, peak: 2_500, lacksIML: true), .stopped)
        // Cartouche has no more, without the capability either.
        XCTAssertEqual(afterStop(limit: 3_376, lacksIML: true, own: 3_376), .stopped)
        // With the capability, far from its limit.
        XCTAssertEqual(afterStop(limit: 6_144, lacksIML: false), .stopped)
        XCTAssertEqual(afterStop(limit: 6_144, needsIML: true, lacksIML: false), .stopped)
    }

    func testAGameStoppedNearItsLimitGoesWhereItHasMore() {
        XCTAssertEqual(afterStop(limit: 6_144, nearLimit: true, lacksIML: false), .startsInPlaceFromNowOn)
        XCTAssertEqual(afterStop(limit: 6_144, nearLimit: true, lacksIML: false, own: 6_143), .staysBehind)
        XCTAssertEqual(afterStop(limit: 8_192, nearLimit: true, lacksIML: false), .staysBehind)
        XCTAssertEqual(afterStop(limit: 6_144, nearLimit: true, pending: true, lacksIML: false), .startsInPlaceFromNowOn)
        XCTAssertEqual(afterStop(limit: 6_144, nearLimit: true, inFront: false, lacksIML: false), .stopped)
        // A peak that fits 3,376 MiB, without the capability, near the limit.
        XCTAssertEqual(afterStop(limit: 3_376, nearLimit: true, peak: 2_500, lacksIML: true), .startsInPlaceFromNowOn)
        XCTAssertEqual(afterStop(limit: 3_376, nearLimit: true, lacksIML: true, own: 3_376), .staysBehind)
    }
}

/// What Cartouche keeps of the capability of the game's process from one
/// launch to the next.
final class CartoucheBehindIMLRecordTests: XCTestCase {
    private let suite = "CartoucheBehindIMLRecordTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        defaults = nil
        super.tearDown()
    }

    private func record(_ install: String = "0.11.2 112 /Bundle/A/Cartouche.app") -> CartoucheBehindIMLRecord {
        CartoucheBehindIMLRecord(defaults: defaults, install: install)
    }

    func testAProcessWithoutTheCapabilityIsKeptForTheNextLaunch() {
        XCTAssertFalse(record().load())
        XCTAssertTrue(record().record(has: false, lacked: false))
        XCTAssertTrue(record().load())
        XCTAssertEqual(defaults.string(forKey: CartoucheBehindIMLRecord.key), "0.11.2 112 /Bundle/A/Cartouche.app")
    }

    func testAnotherInstallTriesBehindTheConsoleAgain() {
        XCTAssertTrue(record().record(has: false, lacked: false))
        // An update, or the same version installed again in another folder.
        XCTAssertFalse(record("0.12.0 120 /Bundle/B/Cartouche.app").load())
        XCTAssertNil(defaults.string(forKey: CartoucheBehindIMLRecord.key))
        XCTAssertFalse(record().load())
    }

    func testAReadingThatCannotTellChangesNothing() {
        XCTAssertTrue(record().record(has: false, lacked: false))
        XCTAssertTrue(record().record(has: nil, lacked: true))
        XCTAssertTrue(record().load())
        XCTAssertFalse(record().record(has: nil, lacked: false))
    }

    func testTheCapabilityBackOrTryingAgainForgetsIt() {
        XCTAssertTrue(record().record(has: false, lacked: false))
        XCTAssertFalse(record().record(has: true, lacked: true))
        XCTAssertFalse(record().load())
        XCTAssertTrue(record().record(has: false, lacked: false))
        record().clear()
        XCTAssertFalse(record().load())
    }
}

/// Cartouche's own limit, as a game in its place has it: Game Mode raises
/// it a moment after Cartouche comes to the front, from 6,144 MiB to 8,192
/// on an iPhone with 12 GB, and Cartouche keeps the highest it measured on
/// the same iPhone, iOS and signature (CartoucheOwnLimitRecord).
final class CartoucheOwnLimitRecordTests: XCTestCase {
    private let suite = "CartoucheOwnLimitRecordTests"
    private var defaults: UserDefaults!
    private let system = "iPhone19,4 27.3 iml"

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        defaults = nil
        super.tearDown()
    }

    private func record(_ system: String? = nil) -> CartoucheOwnLimitRecord {
        CartoucheOwnLimitRecord(defaults: defaults, system: system ?? self.system)
    }

    /// The console opens before Game Mode came, and measures 6,144 MiB, then
    /// 8,192 a moment later: from then on, and at the next launch, a game
    /// in Cartouche's place has 8,192, however low Cartouche reads its own
    /// as it opens, or in the background.
    func testTheHighestLimitIsKeptForTheNextLaunch() {
        XCTAssertNil(record().load())
        var highest = record().record(6_144, highest: nil)
        XCTAssertEqual(highest, 6_144)
        highest = record().record(8_192, highest: highest)
        XCTAssertEqual(highest, 8_192)
        XCTAssertEqual(record().record(6_144, highest: highest), 8_192)
        XCTAssertEqual(record().load(), 8_192)
        XCTAssertEqual(CartoucheOwnLimitRecord.placeMiB(measured: 6_144, highest: record().load()), 8_192)
    }

    /// Without a measurement kept, the one Cartouche makes now; with no
    /// limit from iOS either, none.
    func testWithoutARecordTheMeasurementCounts() {
        XCTAssertEqual(CartoucheOwnLimitRecord.placeMiB(measured: 6_144, highest: nil), 6_144)
        XCTAssertNil(CartoucheOwnLimitRecord.placeMiB(measured: nil, highest: nil))
        XCTAssertEqual(CartoucheOwnLimitRecord.placeMiB(measured: nil, highest: 8_192), 8_192)
        XCTAssertNil(record().record(nil, highest: nil))
        XCTAssertNil(record().load())
    }

    /// Another iOS, or a signature without Increased Memory Limit, gives
    /// another limit: the record of the one before goes.
    func testAnotherSystemForgetsTheRecord() {
        XCTAssertEqual(record().record(8_192, highest: nil), 8_192)
        XCTAssertNil(record("iPhone19,4 27.4 iml").load())
        XCTAssertNil(defaults.object(forKey: CartoucheOwnLimitRecord.key))
        XCTAssertNil(record().load())
        XCTAssertEqual(record("iPhone19,4 27.3 no-iml").record(3_376, highest: nil), 3_376)
        XCTAssertEqual(record("iPhone19,4 27.3 no-iml").load(), 3_376)
        XCTAssertNil(record().load())
    }

    /// The sheet of Mario Kart World, up to 8,183 MiB, with games kept in
    /// Cartouche's place or behind the console: the game fits once Game
    /// Mode came, though the console read 6,144 MiB as it opened.
    func testTheSheetCountsCartouchesPlaceOnceGameModeCame() {
        let opened = 6_144
        let place = CartoucheOwnLimitRecord.placeMiB(measured: opened, highest: 8_192)
        XCTAssertEqual(place, 8_192)
        // Behind the console, 6,144 MiB there: the game goes to Cartouche's
        // place, which has more, and the sheet counts its limit.
        XCTAssertFalse(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 8_183, behindMiB: 6_144, ownMiB: place))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: 6_144, ownMiB: place), 8_192)
        // Read as the console opened, Cartouche's place had no more than
        // behind the console, and the game did not fit.
        XCTAssertTrue(CartoucheGamePlace.startsBehind(needsIML: true, peakMiB: 8_183, behindMiB: 6_144, ownMiB: opened))
        XCTAssertEqual(CartoucheGamePlace.gameLimitMiB(behindMiB: 6_144, ownMiB: opened), 6_144)
    }
}
