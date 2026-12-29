//
//  BehindConsoleTests.swift
//  CartoucheHarnessTests
//
//  A game behind the console (CartoucheGameHost, docs/decisions.md, 38):
//  LiveContainer starts it in a process of its own, Cartouche shows its
//  scene over the console, the Home button pauses it and brings it back,
//  Quit ends it, iOS may end it, and a game short of memory there starts
//  in Cartouche's place. The harness's AppSceneViewController goes through
//  LiveContainer's steps, on its threads; the tests press the controller's
//  Home button and hold both its sticks in as the game's process posts it,
//  write the game's memory as it does, and kill it as iOS does.
//

import UIKit
import XCTest
@testable import CartoucheHarness

final class BehindConsoleTests: HarnessCase {
    func testPlayRunsTheGameBehindTheConsole() async throws {
        let (app, scene) = try await started(.plain())
        let running = try XCTUnwrap(actions.running)
        XCTAssertTrue(running.isInFront)
        XCTAssertEqual(running.dataFolder, app.appInfo.dataUUID)
        XCTAssertTrue(actions.isRunning(app))
        XCTAssertEqual(scene.bundleId, app.appInfo.relativeBundlePath)
        XCTAssertEqual(scene.dataUUID, running.dataFolder)
        XCTAssertTrue(scene.isAppRunning)
        XCTAssertTrue(HarnessLC.launches.isEmpty, "Cartouche stays open")
        XCTAssertNotNil(scene.view.window, "the game's scene is on screen")
        XCTAssertTrue(scene.contentView?.superview === scene.view)
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled, "the iPhone does not lock while the game is on")
        let env = try String(contentsOf: try dataFolder(of: app).appendingPathComponent("Documents/env.txt"), encoding: .utf8)
        XCTAssertTrue(env.contains("DM_LAUNCHER=0"))
        let launched: Date? = app.appInfo.lastLaunched
        XCTAssertNotNil(launched)
    }

    func testHomePausesTheGameUnderTheConsoleAndBringsItBack() async throws {
        let (app, scene) = try await started(.plain())
        let paused = try await notifications(.cartoucheGameDidPause) {
            try await pause(0.7)
            scene.pressControllerHome()
            try await waitUntil("the console shows") { actions.running?.isInFront == false }
        }
        XCTAssertEqual(paused.count, 1)
        XCTAssertTrue(paused.first?.object as AnyObject? === app)
        XCTAssertEqual(scene.presenter?.scene?.settings.foreground, false, "the game's scene goes to the background")
        XCTAssertTrue(scene.isAppRunning)

        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        XCTAssertEqual(scene.presenter?.scene?.settings.foreground, true)
        XCTAssertEqual(HarnessScenes.all.count, 1, "the same game, not another start")
    }

    func testResumeOnTheConsoleBringsThePausedGameBack() async throws {
        let (_, scene) = try await started(.plain())
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        actions.resumeRunningGame()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        XCTAssertEqual(scene.presenter?.scene?.settings.foreground, true)
    }

    func testPlayingThePausedGameAgainResumesIt() async throws {
        let (app, scene) = try await started(.plain())
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        actions.play(app)
        XCTAssertNil(actions.work, "nothing to start")
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        XCTAssertEqual(HarnessScenes.all.count, 1)
    }

    func testAPausedGameStaysInTheBackgroundWhenCartoucheComesBack() async throws {
        let (_, scene) = try await started(.plain())
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        // iOS hands Cartouche's scene change on, as the player comes back.
        scene.hostSceneChanged()
        try await pause(0.2)
        XCTAssertEqual(scene.presenter?.scene?.foregroundUpdates.last, false)
        XCTAssertEqual(actions.running?.isInFront, false)
    }

    // MARK: Both sticks held in

    // From iOS 27, iOS keeps the controller's Home button of a game behind
    // the console for Apple's Games (docs/decisions/180.md): both sticks
    // pressed in together, held a second, show the console instead.
    // Without it, the game stayed on screen.

    func testBothSticksHeldInASecondShowTheConsoleAndPauseTheGame() async throws {
        let (app, scene) = try await started(.plain())
        let paused = try await notifications(.cartoucheGameDidPause) {
            scene.holdSticks(true)
            try await pause(0.5)
            XCTAssertEqual(actions.running?.isInFront, true, "not before a second")
            try await waitUntil("the console shows") { actions.running?.isInFront == false }
        }
        XCTAssertEqual(paused.count, 1)
        XCTAssertTrue(paused.first?.object as AnyObject? === app)
        XCTAssertEqual(scene.presenter?.scene?.settings.foreground, false, "the game's scene goes to the background")
        XCTAssertTrue(scene.isAppRunning)

        // Held in again on the console, they bring nothing: Resume does.
        scene.holdSticks(false)
        scene.holdSticks(true)
        try await pause(1.4)
        XCTAssertEqual(actions.running?.isInFront, false)
        scene.holdSticks(false)
        actions.resumeRunningGame()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
    }

    func testBothSticksPressedInForAMomentShowNothing() async throws {
        let (_, scene) = try await started(.plain())
        scene.holdSticks(true)
        try await pause(0.3)
        scene.holdSticks(false)
        try await pause(1.4)
        XCTAssertEqual(actions.running?.isInFront, true, "a game may ask for both at once")
        XCTAssertEqual(scene.presenter?.scene?.settings.foreground, true)
    }

    func testBothSticksHeldOnShowTheConsoleOnceOnly() async throws {
        let (_, scene) = try await started(.plain())
        scene.holdSticks(true)
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        actions.resumeRunningGame()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        // Still held from before, they bring no console again.
        scene.holdSticks(true)
        try await pause(1.4)
        XCTAssertEqual(actions.running?.isInFront, true, "one hold, one console")
        // Let go, then held in anew: the console again.
        scene.holdSticks(false)
        scene.holdSticks(true)
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
    }

    // MARK: The controllers on the console

    // iOS hands a controller's presses to the process that has the
    // keyboard, which the game's process asks for while the game is on
    // screen (docs/decisions/123.md) and lets go of as it pauses: nothing
    // in Cartouche asked for it back, and the controller drove nothing on
    // the console over the paused game, neither its pages nor Resume, until
    // the player touched the screen (Ad, 0.18.0, docs/decisions/189.md).

    func testTheConsoleAsksForTheKeyboardAsTheGamePausesAndLetsItGoAsTheGameComesBack() async throws {
        let (_, scene) = try await started(.plain())
        XCTAssertFalse(CartoucheConsoleKeyboard.holds, "the game's process has it while the game plays")

        scene.holdSticks(true)
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        scene.holdSticks(false)
        XCTAssertTrue(CartoucheConsoleKeyboard.holds, "the console asks for it, and the controllers with it")
        let view = try XCTUnwrap(consoleKeyboard(), "a view of the console's asks for the keyboard")
        XCTAssertTrue(view.isFirstResponder)
        XCTAssertTrue(view.window?.isKeyWindow == true, "in the console's window")
        // No keyboard shows, nothing on the console, no touch taken from
        // it, nothing for VoiceOver.
        XCTAssertEqual(view.inputView?.bounds.height, 0)
        XCTAssertNil(view.inputAccessoryView)
        XCTAssertEqual(view.alpha, 0)
        XCTAssertFalse(view.isAccessibilityElement)
        XCTAssertTrue(view.accessibilityElementsHidden)
        try await pause(0.4)
        XCTAssertTrue(CartoucheConsoleKeyboard.holds, "still, once the game's window has gone")

        // Resume: the game's process asks for it again as the game shows.
        actions.resumeRunningGame()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        XCTAssertFalse(CartoucheConsoleKeyboard.holds)

        // The Home button as well.
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        XCTAssertTrue(CartoucheConsoleKeyboard.holds)
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the game shows again") { actions.running?.isInFront == true }
        XCTAssertFalse(CartoucheConsoleKeyboard.holds)

        // Quit from the console: no game left to hand it to, the console
        // keeps it, and the controllers with it. Letting it go there waited
        // on UIKit's keyboard, which held the main thread up to 2.2 s as a
        // paused game ended (testAnInstallKeepsTheIPhoneAwakeAsThePausedGameEnds).
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertTrue(CartoucheConsoleKeyboard.holds, "the console keeps it as the game ends")
        XCTAssertTrue(consoleKeyboard()?.isFirstResponder == true)

        // The next game's start lets it go, for its process to ask for it.
        _ = try await started(.plain(1))
        XCTAssertFalse(CartoucheConsoleKeyboard.holds, "the next game's process gets it")
        XCTAssertNil(consoleKeyboard())
    }

    // MARK: Its end

    func testQuitEndsTheGameWithoutAWord() async throws {
        let (_, scene) = try await started(.plain())
        let folder = try XCTUnwrap(actions.running?.dataFolder)
        let ended = try await notifications(.cartoucheGameDidEnd) {
            actions.askToQuit()
            XCTAssertEqual(actions.quitQuestion, actions.running)
            actions.quitRunningGame()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertNil(actions.notice, "the player quit it")
        XCTAssertNil(actions.quitQuestion)
        XCTAssertNotNil(scene.terminatedAt)
        XCTAssertFalse(scene.isAppRunning)
        XCTAssertEqual(HarnessScenes.endedCount, 1)
        XCTAssertEqual(ended.count, 1)
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, true)
        XCTAssertEqual(ended.first?.userInfo?["dataFolder"] as? String, folder)
        XCTAssertNil(scene.view.window, "the game's screen is gone")
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
    }

    /// Deleted in Files while it plays: the console still shows it, to go
    /// back to it and quit it, and forgets it once it has ended.
    func testAGameDeletedInFilesStaysInTheListWhileItPlays() async throws {
        let (app, _) = try await started(.plain())
        try FileManager.default.removeItem(at: try bundle(of: app))
        actions.forgetGamesGone()
        XCTAssertEqual(model.apps, [app])
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        actions.forgetGamesGone()
        XCTAssertTrue(model.apps.isEmpty)
        XCTAssertNil(actions.notice)
    }

    func testAGameThatTakesThreeSecondsToEndEndsAllTheSame() async throws {
        HarnessLC.gameEndsOnTerminate = false
        let (_, scene) = try await started(.plain())
        actions.quitRunningGame()
        try await waitUntil("the game has ended", timeout: 8) { actions.running == nil }
        XCTAssertNil(actions.notice)
        XCTAssertGreaterThan(Date().timeIntervalSince(try XCTUnwrap(scene.terminatedAt)), 2.5)
    }

    func testCartoucheCleansUpAGameLiveContainerNeverSaysHasEnded() async throws {
        HarnessLC.extensionReportsExit = false
        let (_, scene) = try await started(.plain())
        actions.quitRunningGame()
        try await waitUntil("Cartouche cleans up, six seconds later", timeout: 10) { actions.running == nil }
        XCTAssertFalse(scene.isAppRunning)
        XCTAssertNil(actions.notice)
    }

    func testAGameIOSStopsComesBackToTheConsoleWhichSaysSo() async throws {
        let (app, scene) = try await started(.plain())
        let ended = try await notifications(.cartoucheGameDidEnd) {
            scene.kill()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStopped)
        XCTAssertNil(scene.terminatedAt, "Cartouche did not stop it")
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, false)
    }

    func testAPausedGameIOSStopsIsSaidToHaveStoppedWhilePaused() async throws {
        let (app, scene) = try await started(.plain())
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStoppedPaused)
    }

    // A game of several programs, as a collection's menu starting the game
    // the player picked (oe::ExecuteProgram), records the program in its
    // Documents and ends, as an iPhone needs to start it: the console said
    // it had closed on its own, and the player pressed Play again
    // (docs/decisions/244.md). The harness's game ends as iOS ends it,
    // which Cartouche sees as nxnative's own end.

    /// What nxnative records (hle_oe.c, DM_EXEC_OUT): the program's index,
    /// then its parameter.
    private func recordNextProgram(of app: LCAppModel) throws -> URL {
        let record = try dataFolder(of: app).appendingPathComponent("Documents/program.bin")
        try Data([1, 0, 0, 0] + Array("/launcher:off".utf8)).write(to: record)
        return record
    }

    func testAGameThatAsksForItsNextProgramStartsAgainAtOnce() async throws {
        let (app, scene) = try await started(.plain())
        let record = try recordNextProgram(of: app)
        let ended = try await notifications(.cartoucheGameDidEnd) {
            scene.kill()
            try await waitUntil("it starts again") { HarnessScenes.all.count == 2 && actions.running != nil && actions.work == nil }
        }
        XCTAssertNil(actions.notice, "nothing to say: the game starts again")
        XCTAssertEqual(ended.count, 1)
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, false)
        XCTAssertTrue(HarnessLC.launches.isEmpty, "behind the console, where it was")
        XCTAssertTrue(actions.running?.app === app)
        XCTAssertEqual(actions.running?.dataFolder, app.appInfo.dataUUID)
        XCTAssertTrue(FileManager.default.fileExists(atPath: record.path), "the game's next start reads the record")
    }

    func testAGameThatAskedThreeTimesWithinAMinuteEndsAndTheConsoleSaysSo() async throws {
        let (app, scene) = try await started(.plain())
        // As the console notes them: on a busy Mac of the CI, three starts
        // one after the other could take more than the minute they count in.
        let folder = try XCTUnwrap(actions.running?.dataFolder)
        for _ in 1...CartoucheGameHandoff.startsInWindow {
            XCTAssertTrue(actions.handoffStarts.allow(folder))
        }
        _ = try recordNextProgram(of: app)
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil && actions.notice != nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStopped)
        XCTAssertEqual(HarnessScenes.all.count, 1, "no fourth start within the minute")
    }

    func testAGameThePlayerQuitsDoesNotStartAgainForItsRecord() async throws {
        let (app, _) = try await started(.plain())
        _ = try recordNextProgram(of: app)
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        try await pause(1)
        XCTAssertNil(actions.running, "the player quit it: the record waits for the next Play")
        XCTAssertEqual(HarnessScenes.all.count, 1)
        XCTAssertNil(actions.notice)
    }

    // A game quit by its own button, which nxnative's in-game menu has and
    // other builds of it had before, ends its process itself: the console
    // told the player who had just quit it that it had closed on its own
    // (CartoucheGameExit). The harness's game ends as above.

    func testAGameThePlayerQuitsByItsOwnButtonEndsWithoutAWord() async throws {
        let game = HarnessGame.plain()
        let (app, scene) = try await started(game)
        scene.writeMemory(footprintMiB: 5_900, availableMiB: 150)
        try recordQuit(of: app, why: "in-game quit")
        let ended = try await notifications(.cartoucheGameDidEnd) {
            scene.kill()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertNil(actions.notice, "the player quit it")
        XCTAssertNil(scene.terminatedAt, "Cartouche did not stop it")
        XCTAssertEqual(ended.count, 1)
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, true)
        XCTAssertFalse(CartoucheGameKeeping.shared.inPlace.contains(game.bundleIdentifier), "memory is not what ended it")
        XCTAssertEqual(HarnessScenes.all.count, 1, "nothing starts again")
    }

    func testAGameThatEndsItselfNearItsMemoryLimitStaysBehindTheConsole() async throws {
        let game = HarnessGame.plain()
        let (app, scene) = try await started(game)
        scene.writeMemory(footprintMiB: 5_900, availableMiB: 150)
        try recordQuit(of: app, why: "svcExitProcess")
        let ended = try await notifications(.cartoucheGameDidEnd) {
            scene.kill()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName), "the player did not quit it")
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStopped)
        XCTAssertEqual(ended.first?.userInfo?["quit"] as? Bool, false)
        XCTAssertFalse(CartoucheGameKeeping.shared.inPlace.contains(game.bundleIdentifier), "iOS did not stop it")
    }

    // A game that crashes ends its process too: the console said only that
    // it had closed on its own, without a report (CartoucheGameCrash).

    func testAGameThatCrashesSaysSoWithItsReport() async throws {
        let (app, scene) = try await started(.plain())
        scene.writeMemory(footprintMiB: 2_100, availableMiB: 4_000)
        try recordEnd(of: app, Self.crashEvent, log: Self.crashLine)
        let reported = try await notifications(CartoucheReports.reported) {
            scene.kill()
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameCrashedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameCrashed)
        let report = try XCTUnwrap(actions.notice?.report, "the player can copy a report")
        XCTAssertEqual(report.facts.first { $0.name == "Crash" }?.value, "signal 11 at main+0x1a2b3c")
        XCTAssertTrue(CartoucheReports.recent.contains { $0.title == report.title }, "among the last problems of System")
        XCTAssertTrue(reported.isEmpty, "the session's measurements tell the crash already")
        XCTAssertEqual(HarnessScenes.all.count, 1, "nothing starts again")
    }

    /// On an iPhone whose GPU nxnative refuses, the same nxnative built
    /// again would stop there too: the notice says which one to take.
    func testACrashOnAGPUNxnativeRefusesSaysWhichBuildToTake() async throws {
        let (app, scene) = try await started(.plain())
        HarnessLC.readsBCTextures = false
        try recordEnd(of: app, "\"outcome\":\"boot_failed\"", log: "[dm] the Metal device has no BC texture formats\n")
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameCrashedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.installGPUAdvice)
    }

    /// Close to its memory limit, more memory is what may help first: the
    /// game starts in Cartouche's place from then on, as before.
    func testACrashNearTheMemoryLimitStillMovesTheGame() async throws {
        let game = HarnessGame.plain()
        let (app, scene) = try await started(game)
        scene.writeMemory(footprintMiB: 5_900, availableMiB: 150)
        try recordEnd(of: app, Self.crashEvent, log: Self.crashLine)
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertTrue(CartoucheGameKeeping.shared.inPlace.contains(game.bundleIdentifier))
    }

    func testAnInstallKeepsTheIPhoneAwakeAsThePausedGameEnds() async throws {
        let (_, scene) = try await started(.plain(0))
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows") { actions.running?.isInFront == false }
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "the console over the paused game lets the iPhone lock")

        // Another game installs from the console meanwhile, and iOS ends the
        // paused one on the way.
        HarnessLC.signingTime = 2
        let installing = Task { try await self.install(try HarnessIPA.game(.plain(1))) }
        try await waitUntil("the install is on its way") { actions.isTransferring }
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled, "the install keeps the iPhone awake")
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertTrue(actions.isTransferring, "the install goes on")
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled, "still awake, for the install")
        let installed = try await installing.value
        XCTAssertNotNil(installed)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "the install over, the iPhone may lock")
    }

    func testAGameThatCrashesAsItStartsSaysItStopped() async throws {
        HarnessLC.nextGameStart = .crashes
        let app = try await installed(.plain())
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStopped)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
    }

    // MARK: A game LiveProcess ends on an error

    /// Plays APP until LiveProcess ends it on an error: what Cartouche
    /// reported meanwhile.
    private func playUntilItEndsOnAnError(_ app: LCAppModel) async throws -> [CartoucheFailure] {
        let reported = try await notifications(CartoucheReports.reported) {
            actions.play(app)
            try await waitUntil("the start is over") { actions.work == nil }
            try await waitUntil("the game has ended") { actions.running == nil }
        }
        return reported.compactMap { $0.userInfo?["failure"] as? CartoucheFailure }
    }

    /// What LiveProcess said, in the report.
    private var liveProcessSaid: String? {
        actions.notice?.report?.facts.first { $0.name == "LiveProcess said" }?.value
    }

    /// dyld's words for a game whose signature iOS refuses, as LiveProcess
    /// passes them on: before, the console said only that the game had
    /// closed, start after start.
    func testAGameWhoseSignatureIOSRefusesAsItStartsSaysSoAndOffersToSignItAgain() async throws {
        let dyld = "dlopen(/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game, 0x0009): "
            + "tried: '/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game' "
            + "(code signature invalid in <8E1F2A3B-0C4D-3E5F-9A6B-7C8D9E0F1A2B> "
            + "'/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game' (errno=1) "
            + "sliceOffset=0x00000000, codeBlobOffset=0x00F0A000, codeBlobSize=0x0001E2A0)"
        HarnessLC.nextGameStart = .endsOnError(dyld)
        let game = HarnessGame.plain()
        let app = try await installed(game)
        let failures = try await playUntilItEndsOnAnError(app)
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameSignatureRefused)
        XCTAssertEqual(actions.notice?.signAgain, game.bundleIdentifier)
        XCTAssertEqual(liveProcessSaid, dyld)
        XCTAssertEqual(app.appInfo.cartoucheSigningFailure, "codeSignature", "marked, for Play to sign it again whole")
        XCTAssertTrue(HarnessLC.launches.isEmpty, "not started again in Cartouche's place, where it would end the same way")
        let failure = try XCTUnwrap(failures.last)
        XCTAssertEqual(failure.cause, .notSigned)
        XCTAssertEqual(failure.stage, "gameProcess")
        XCTAssertEqual(failure.details["kind"], .text("codeSignature"))

        // Signed again from the notice, whole, it starts.
        HarnessLC.nextGameStart = .starts
        let signed = HarnessLC.signed.count
        actions.signAgain(game.bundleIdentifier)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, signed + 1, "signed again, whole, once")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
        XCTAssertTrue(actions.running?.app === app)
    }

    func testAGameThatEndsOnAnErrorSaysSoWithLiveProcesssWords() async throws {
        HarnessLC.nextGameStart = .endsOnError("App returned from its main function with code 3.")
        let app = try await installed(.plain())
        let failures = try await playUntilItEndsOnAnError(app)
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStoppedOnError)
        XCTAssertNil(actions.notice?.signAgain, "signing it again would not help")
        XCTAssertEqual(liveProcessSaid, "App returned from its main function with code 3.")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        let failure = try XCTUnwrap(failures.last)
        XCTAssertEqual(failure.cause, .gameEndedOnError)
        XCTAssertEqual(failure.details["kind"], .text("returnedFromMain"))
        XCTAssertEqual(failure.details["code"], .number(3))
    }

    func testAGameThatNeedsANewerIOSSaysToUpdateItAndNotToInstallTheGameAgain() async throws {
        let dyld = "dlopen(/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game, 0x0009): "
            + "Symbol not found: _OBJC_CLASS_$_MTL4CommandQueueDescriptor\n"
            + "  Referenced from: <8E1F2A3B-0C4D-3E5F-9A6B-7C8D9E0F1A2B> "
            + "/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game\n"
            + "  Expected in:     <1C2D3E4F-5A6B-3C7D-8E9F-0A1B2C3D4E5F> /System/Library/Frameworks/Metal.framework/Metal"
        HarnessLC.nextGameStart = .endsOnError(dyld)
        let app = try await installed(.plain())
        let failures = try await playUntilItEndsOnAnError(app)
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameNeedsNewerIOS(CartoucheDevice.iOSVersion))
        XCTAssertNil(actions.notice?.signAgain, "signing it again would not help")
        XCTAssertEqual(liveProcessSaid, dyld)
        let failure = try XCTUnwrap(failures.last)
        XCTAssertEqual(failure.cause, .gameEndedOnError)
        XCTAssertEqual(failure.details["kind"], .text("symbolMissing"))
    }

    // MARK: Memory

    /// What a game's process behind the console writes of its memory, with
    /// LIMITMIB, and whether it has Increased Memory Limit.
    private func reading(limitMiB: UInt64, increasedMemoryLimit: Bool? = true) throws -> CartoucheGameMemoryReading {
        var plist: [String: Any] = ["container": "harness", "pid": NSNumber(value: 1),
                                    "footprint": NSNumber(value: UInt64(512) << 20),
                                    "available": NSNumber(value: (limitMiB - 512) << 20)]
        if let increasedMemoryLimit {
            plist["increasedMemoryLimit"] = NSNumber(value: increasedMemoryLimit)
        }
        return try XCTUnwrap(CartoucheGameMemoryReading(plist: plist))
    }

    func testTheFirstReadingOfTheGamesMemoryIsKept() async throws {
        let (_, scene) = try await started(.plain())
        scene.writeMemory(footprintMiB: 900, availableMiB: 5_000)
        try await waitUntil("Cartouche reads the limit iOS set for the game", timeout: 8) {
            CartoucheGameKeeping.shared.limitMiB == 5_900
        }
        XCTAssertNotNil(actions.running, "a game that fits stays")
    }

    func testAGameStoppedNearItsMemoryLimitStartsInCartouchesPlaceNextTime() async throws {
        let game = HarnessGame.plain()
        let (app, scene) = try await started(game)
        scene.writeMemory(footprintMiB: 5_900, availableMiB: 150)
        scene.kill()
        try await waitUntil("the game has ended") { actions.running == nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStoppedMemory(CartoucheText.memoryAmount(mebibytes: 6_050)))
        XCTAssertTrue(CartoucheGameKeeping.shared.inPlace.contains(game.bundleIdentifier))

        actions.notice = nil
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertEqual(HarnessLC.launches.count, 1, "in Cartouche's place, with all of its memory")
        XCTAssertEqual(HarnessScenes.all.count, 1)
    }

    func testAGameThatNeedsMoreMemoryStartsInCartouchesPlace() async throws {
        let (needing, behindMiB) = try XCTUnwrap(HarnessCatalog.gameNeedingMoreMemory(),
                                                 "a sheet in catalog/games says a game needs Increased Memory Limit, or gives its peak")
        // A game ran behind the console before, with less than Cartouche.
        CartoucheGameKeeping.shared.measured(try reading(limitMiB: UInt64(behindMiB)))
        let app = try await installed(HarnessGame(titleId: needing.titleId, name: needing.name))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertTrue(HarnessScenes.all.isEmpty)
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    // MARK: Microphone

    /// Behind the console, the game's process is an app extension, and iOS
    /// lets none record (docs/decisions/264.md): with nxnative's Microphone
    /// on, a game that has the memory it needs there starts in Cartouche's
    /// place; off again, behind the console.
    func testAGameThatHearsThePlayerStartsInCartouchesPlace() async throws {
        let app = try await installed(.plain())
        XCTAssertFalse(actions.hearsPlayer(app), "off until the player turns it on")
        // The game's settings page makes its data folder, as the player who
        // opens it before a first start.
        _ = actions.settings(for: app, tileKey: "")
        let choices = try XCTUnwrap(CartoucheGamePreferences(domain: try XCTUnwrap(app.appInfo.bundleIdentifier()),
                                                             home: try gameHome(of: app)))
        choices.set("1", forKey: "launcher.DM_MIC")
        XCTAssertTrue(actions.hearsPlayer(app))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertTrue(HarnessScenes.all.isEmpty)
        XCTAssertEqual(HarnessLC.launches.count, 1, "in Cartouche's place, where iOS lets it record")

        choices.set(nil, forKey: "launcher.DM_MIC")
        XCTAssertFalse(actions.hearsPlayer(app))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertTrue(actions.running?.app === app, "behind the console again")
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    /// An env.txt in the game's Documents, which nxnative keeps over the
    /// player's choices, counts too.
    func testAGameWhoseEnvFileTurnsItsMicrophoneOnStartsInCartouchesPlace() async throws {
        let app = try await installed(.plain())
        _ = actions.settings(for: app, tileKey: "")
        try write("DM_MIC=1\n", in: try dataFolder(of: app), at: "Documents/env.txt")
        XCTAssertTrue(actions.hearsPlayer(app))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    // MARK: LAN play

    /// iOS may refuse the local network to a game behind the console without
    /// asking the player: Cartouche has it ask, in front, as they turn LAN
    /// play on, which the setting's line says, and as a game starts with it.
    func testIOSAsksForTheNetworkAsLANPlayIsTurnedOnAndAsTheGameStartsWithIt() async throws {
        var game = HarnessGame.plain()
        game.hasLANPlay = true
        let app = try await installed(game)
        let page = actions.settings(for: app, tileKey: "")
        let lanPlay = try XCTUnwrap(page.settings.first { $0.env == CartoucheLanPlay.variable })
        XCTAssertFalse(actions.looksForPlayers(app), "off until the player turns it on")
        page.choose(lanPlay, "off")
        XCTAssertEqual(HarnessLC.networkQuestions, 0)
        page.choose(lanPlay, CartoucheLanPlay.on)
        XCTAssertEqual(HarnessLC.networkQuestions, 1)
        page.choose(lanPlay, CartoucheLanPlay.on)
        XCTAssertEqual(HarnessLC.networkQuestions, 1, "on already")

        XCTAssertTrue(actions.looksForPlayers(app))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertTrue(actions.running?.app === app, "behind the console")
        XCTAssertEqual(HarnessLC.networkQuestions, 2)
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil && actions.work == nil }

        page.choose(lanPlay, "off")
        XCTAssertFalse(actions.looksForPlayers(app))
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertTrue(actions.running?.app === app)
        XCTAssertEqual(HarnessLC.networkQuestions, 2, "nothing to look for")
    }

    /// An env.txt in the game's Documents that turns it on, which nxnative
    /// keeps over the player's choices, counts too. In Cartouche's place,
    /// the game is Cartouche's own process, in front: iOS asks for it.
    func testAGameWhoseEnvFileTurnsLANPlayOnHasIOSAskBehindTheConsoleAlone() async throws {
        let app = try await installed(.plain())
        _ = actions.settings(for: app, tileKey: "")
        try write("DM_NETWORK=lan\n", in: try dataFolder(of: app), at: "Documents/env.txt")
        XCTAssertTrue(actions.looksForPlayers(app))
        CartoucheGameKeeping.shared.keepsConsoleOpen = false
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertEqual(HarnessLC.launches.count, 1, "in Cartouche's place")
        XCTAssertEqual(HarnessLC.networkQuestions, 0)

        CartoucheGameKeeping.shared.keepsConsoleOpen = true
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertTrue(actions.running?.app === app, "behind the console")
        XCTAssertEqual(HarnessLC.networkQuestions, 1)
    }

    // MARK: A game's process without Increased Memory Limit

    func testAGameIOSStopsAtOnceWithoutIncreasedMemoryLimitStartsAgainInCartouchesPlace() async throws {
        // As Donkey Kong Bananza: 3,376 MiB behind the console, its process
        // signed without the capability, stopped within two seconds, before
        // Cartouche measured it (docs/decisions.md, 67).
        let game = HarnessGame.plain()
        let (app, scene) = try await started(game)
        scene.writeMemory(footprintMiB: 3_200, availableMiB: 176, increasedMemoryLimit: false)
        scene.kill()
        try await waitUntil("it starts again in Cartouche's place") { HarnessLC.launches.count == 1 }
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertNil(actions.notice, "nothing to say: the game starts again")
        XCTAssertEqual(HarnessLC.launches.first?.container, app.appInfo.dataUUID)
        XCTAssertEqual(HarnessScenes.all.count, 1)
        let keeping = CartoucheGameKeeping.shared
        XCTAssertTrue(keeping.behindLacksIML)
        XCTAssertEqual(keeping.limitMiB, 3_376)
        XCTAssertFalse(keeping.inPlace.contains(game.bundleIdentifier),
                       "not for good: for the capability missing there, not for its own needs")
    }

    func testWithoutIncreasedMemoryLimitThereEveryGameStartsInCartouchesPlaceUntilThePlayerTriesAgain() async throws {
        // The first game's first measurement, three seconds in, says its
        // process lacks the capability and has less than Cartouche: it starts
        // again in Cartouche's place at once.
        let first = HarnessGame.plain(0)
        let (_, scene) = try await started(first)
        scene.writeMemory(footprintMiB: 900, availableMiB: 2_476, increasedMemoryLimit: false)
        try await waitUntil("it starts again in Cartouche's place", timeout: 10) { HarnessLC.launches.count == 1 }
        try await waitUntil("the start is over") { actions.work == nil && actions.running == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(scene.terminatedAt, "Cartouche quit it behind the console")
        XCTAssertTrue(CartoucheGameKeeping.shared.behindLacksIML)
        XCTAssertFalse(CartoucheGameKeeping.shared.inPlace.contains(first.bundleIdentifier))

        // Another game goes to Cartouche's place too, from the start.
        let second = try await installed(.plain(1))
        actions.play(second)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertEqual(HarnessLC.launches.count, 2)
        XCTAssertEqual(HarnessScenes.all.count, 1)

        // The player tries behind the console again (System › Games): the
        // next game goes there, and says whether its process has it now.
        CartoucheGameKeeping.shared.tryBehindAgain()
        actions.play(second)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertTrue(actions.running?.app === second)
        XCTAssertEqual(HarnessScenes.all.count, 2)
    }

    func testAProcessWithIncreasedMemoryLimitAgainSendsTheGamesBehindTheConsoleAgain() async throws {
        CartoucheGameKeeping.shared.measured(try reading(limitMiB: 3_376, increasedMemoryLimit: false))
        XCTAssertTrue(CartoucheGameKeeping.shared.behindLacksIML)
        // A reading that cannot tell leaves what Cartouche knew.
        CartoucheGameKeeping.shared.measured(try reading(limitMiB: 3_376, increasedMemoryLimit: nil))
        XCTAssertTrue(CartoucheGameKeeping.shared.behindLacksIML)
        CartoucheGameKeeping.shared.measured(try reading(limitMiB: 6_144, increasedMemoryLimit: true))
        XCTAssertFalse(CartoucheGameKeeping.shared.behindLacksIML)
        let (app, _) = try await started(.plain())
        XCTAssertTrue(actions.running?.app === app)
    }

    // MARK: Where LiveProcess fails

    func testAGameStartsInCartouchesPlaceWhenLiveProcessIsMissing() async throws {
        HarnessLC.nextGameStart = .noExtension
        let app = try await installed(.plain())
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.launches.count, 1)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "nothing left of the start behind the console")
    }

    func testAGameStartsInCartouchesPlaceWhenLiveProcessRefusesIt() async throws {
        HarnessLC.nextGameStart = .refused
        let app = try await installed(.plain())
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.launches.count, 1)
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "nothing left of the start behind the console")
    }

    func testTheConsoleKeptClosedStartsEveryGameInCartouchesPlace() async throws {
        CartoucheGameKeeping.shared.keepsConsoleOpen = false
        let app = try await installed(.plain())
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    func testACertificateIOSRefusesStopsTheStartBehindTheConsoleToo() async throws {
        let app = try await installed(.plain())
        HarnessLC.iOSRefusesCertificate = true
        actions.play(app)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.running)
        XCTAssertTrue(HarnessScenes.all.isEmpty)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        XCTAssertEqual(actions.notice?.message, CartoucheText.startCertificateRefused)
    }

    // MARK: Another game, while one runs

    func testAnotherGameTakesThePlaceOfTheRunningOneOnceThePlayerSaysSo() async throws {
        let second = HarnessGame.plain(1)
        let secondApp = try await installed(second)
        let (firstApp, firstScene) = try await started(.plain(0))

        actions.play(secondApp)
        let change = try XCTUnwrap(actions.switching, "the console asks first")
        XCTAssertTrue(change.running.app === firstApp)
        XCTAssertTrue(change.next === secondApp)
        XCTAssertTrue(firstScene.isAppRunning, "nothing quits before the player says so")

        actions.confirmSwitch(change)
        try await waitUntil("the other game runs") { actions.running?.app === secondApp && actions.work == nil }
        try await waitUntil("its scene shows") { HarnessScenes.shownCount >= 2 }
        XCTAssertNotNil(firstScene.terminatedAt)
        XCTAssertFalse(firstScene.isAppRunning)
        XCTAssertEqual(HarnessScenes.all.count, 2)
        XCTAssertNil(actions.notice)
        XCTAssertNil(actions.switching)
    }

    func testTheRunningGameCannotBeReplacedNorUninstalled() async throws {
        let game = HarnessGame.plain()
        let (app, _) = try await started(game)

        let replaced = try await install(try HarnessIPA.game(game))
        XCTAssertNil(replaced)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.quitFirst(app.displayName))
        XCTAssertTrue(actions.running?.app === app)
        XCTAssertTrue(model.apps.contains(app))

        actions.notice = nil
        actions.uninstall(app, erasingData: false)
        XCTAssertNil(actions.work)
        XCTAssertEqual(actions.notice?.title, CartoucheText.uninstallFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.quitFirst(app.displayName))
        XCTAssertTrue(model.apps.contains(app))
    }

    /// The view of the console's that asks for the keyboard, in a window
    /// of Cartouche's.
    private func consoleKeyboard() -> UIView? {
        UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).flatMap(\.subviews)
            .first { $0.accessibilityIdentifier == CartoucheConsoleKeyboard.identifier }
    }
}
