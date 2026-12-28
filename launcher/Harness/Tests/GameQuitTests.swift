//
//  GameQuitTests.swift
//  CartoucheHarnessTests
//
//  The player's quit of a game that keeps progress in memory and writes it
//  only as it is closed (docs/decisions/262.md): the console asks the
//  game's process, which finds nxnative's function in the game's program
//  and has the game save (launcher/Guest/CartoucheGameQuitRequest.m); the
//  game runs again on screen meanwhile, under a card that says so, and
//  ends once it has saved. Most games have nothing to save, and end at
//  once, as before. The harness's games have a function that stands in for
//  nxnative's (HarnessGameExit.m), and their process answers with
//  Cartouche's own code (HarnessScenes.swift). The same in Cartouche's
//  place is in InPlaceHomeTests.
//
//  Without it, what such a game had in memory was lost: its process ended
//  without a word to it.
//

import SwiftUI
import UIKit
import XCTest
@testable import CartoucheHarness

@available(iOS 18.0, *)
final class GameQuitTests: HarnessCase {
    override func tearDown() async throws {
        // The game left behind the console, if any, ends at once.
        HarnessGameReset()
        try await super.tearDown()
    }

    func testTheFunctionOfTheGamesProgramIsFoundByItsNameAlone() throws {
        let program = try XCTUnwrap(HarnessGameProgram(), "the harness's own program")
        HarnessGameHoldsExitLock = true
        let found = try XCTUnwrap(CartoucheGameQuitFunction(program, "dm_oe_request_exit"))
        typealias Request = @convention(c) (@convention(c) () -> Void) -> Int32
        let request = unsafeBitCast(found, to: Request.self)
        XCTAssertEqual(request {}, 1, "nxnative's, which says that the game holds the lock")
        XCTAssertEqual(HarnessGameTimesTold(), 1)
        XCTAssertNil(CartoucheGameQuitFunction(program, "dm_oe_request"))
        XCTAssertNil(CartoucheGameQuitFunction(nil, "dm_oe_request_exit"))
    }

    func testAGameThatSavesAsItEndsRunsUnderACardUntilItHasThenEnds() async throws {
        let (app, scene) = try await pausedBehindTheConsole()
        HarnessGameHoldsExitLock = true
        let ended = try await notifications(.cartoucheGameDidEnd) {
            actions.askToQuit()
            actions.quitRunningGame()
            try await waitUntil("a card says that the game saves") { cover(over: scene) != nil }
            XCTAssertEqual(HarnessGameTimesTold(), 1)
            XCTAssertEqual(cover(over: scene)?.rootView.name, app.displayName)
            XCTAssertEqual(scene.presenter?.scene?.settings.foreground, true, "it saves only while it runs")
            XCTAssertEqual(scene.view.window?.isHidden, false, "on screen, which it draws on")
            XCTAssertNil(scene.terminatedAt)
            XCTAssertTrue(CartoucheGamepad.shared.gameInFront, "the console takes no press meanwhile")

            // The console stays where it is: nothing brings the game back
            // to the player, nor pauses it.
            XCTAssertEqual(actions.running?.isInFront, false)
            actions.resumeRunningGame()
            scene.pressControllerHome()
            actions.quitRunningGame()
            scene.hostSceneChanged()
            try await pause(0.7)
            XCTAssertEqual(actions.running?.isInFront, false)
            XCTAssertEqual(scene.presenter?.scene?.foregroundUpdates.last, true)
            XCTAssertNil(scene.terminatedAt, "it has not saved yet")
            XCTAssertEqual(HarnessGameTimesTold(), 1)

            HarnessGameHasSaved()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertNotNil(scene.terminatedAt)
        XCTAssertEqual(HarnessGameTimesBack(), 0, "its thread never goes back to the game, which goes no further")
        XCTAssertNil(actions.notice, "the player quit it")
        XCTAssertEqual(ended.count, 1)
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, true)
        XCTAssertNil(scene.view.window, "its screen is gone")
        XCTAssertFalse(CartoucheGamepad.shared.gameInFront)
    }

    func testAGameWithNothingToSaveEndsWithoutComingBackToTheScreen() async throws {
        let (_, scene) = try await pausedBehindTheConsole()
        let updates = scene.presenter?.scene?.foregroundUpdates.count ?? 0
        let asked = Date()
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(HarnessGameTimesTold(), 0)
        XCTAssertLessThan(try XCTUnwrap(scene.terminatedAt).timeIntervalSince(asked), 1,
                          "its process answered: Cartouche would have waited for it longer")
        XCTAssertEqual(scene.presenter?.scene?.foregroundUpdates.dropFirst(updates).contains(true) ?? false, false)
    }

    func testAGameWhoseProcessIsStuckEndsAllTheSame() async throws {
        HarnessLC.gameAnswersQuit = false
        let (_, scene) = try await pausedBehindTheConsole()
        let asked = Date()
        actions.quitRunningGame()
        try await waitUntil("the game has ended", timeout: 8) { actions.running == nil }
        XCTAssertGreaterThan(try XCTUnwrap(scene.terminatedAt).timeIntervalSince(asked), CartoucheGameSaving.answer - 0.5)
        XCTAssertNil(actions.notice)
    }

    func testAGameThatNeverSaysItHasSavedEndsAllTheSame() async throws {
        HarnessLC.savePatience = 2
        let (_, scene) = try await pausedBehindTheConsole()
        HarnessGameHoldsExitLock = true
        actions.quitRunningGame()
        try await waitUntil("a card says that the game saves") { cover(over: scene) != nil }
        let saves = Date()
        try await waitUntil("the game has ended", timeout: 8) { actions.running == nil }
        XCTAssertGreaterThan(try XCTUnwrap(scene.terminatedAt).timeIntervalSince(saves), 1.5)
        XCTAssertNil(actions.notice)
    }

    func testThePlayerMayQuitWithoutWaitingForTheGameToSave() async throws {
        let (_, scene) = try await pausedBehindTheConsole()
        HarnessGameHoldsExitLock = true
        actions.quitRunningGame()
        try await waitUntil("a card says that the game saves") { cover(over: scene) != nil }
        // Quit now, on the card (GameSavingUITests).
        cover(over: scene)?.rootView.quitNow()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertNotNil(scene.terminatedAt)
        XCTAssertNil(actions.notice)
    }

    /// The player starts another game: the one behind the console saves
    /// before it gives its place.
    func testAGameThatGivesItsPlaceToAnotherSavesFirst() async throws {
        let (first, scene) = try await pausedBehindTheConsole()
        let second = try await installed(.plain(1))
        HarnessGameHoldsExitLock = true
        actions.play(second)
        actions.confirmSwitch(try XCTUnwrap(actions.switching, "the console asks first"))
        try await waitUntil("a card says that the first game saves") { cover(over: scene) != nil }
        XCTAssertTrue(actions.running?.app === first)
        HarnessGameHasSaved()
        try await waitUntil("the other game runs") { actions.running?.app === second && actions.work == nil }
        XCTAssertNotNil(scene.terminatedAt)
    }

    // MARK: Helpers

    /// A game paused behind the console, as the player who quits it from
    /// there finds it.
    private func pausedBehindTheConsole(file: StaticString = #filePath,
                                        line: UInt = #line) async throws -> (LCAppModel, AppSceneViewController) {
        let (app, scene) = try await started(.plain(), file: file, line: line)
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows", file: file, line: line) { actions.running?.isInFront == false }
        return (app, scene)
    }

    /// The card over the game of SCENE, while it saves.
    private func cover(over scene: AppSceneViewController) -> UIHostingController<CartoucheGameSavingView>? {
        scene.parent?.children.lazy.compactMap { $0 as? UIHostingController<CartoucheGameSavingView> }.first
    }
}
