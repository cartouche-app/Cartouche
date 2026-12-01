//
//  InPlacePauseTests.swift
//  CartoucheHarnessTests
//
//  A game started in Cartouche's place that loses its last controller
//  while the player plays (docs/decisions/207.md): 3 seconds later, the
//  game pauses as nxnative pauses it, its scene delegate hearing that its
//  scene resigned active and went to the background, and Cartouche's
//  screen shows over it, the game's name, why it paused and Resume, in the
//  words Play wrote in the game's data folder; a controller that connects
//  again brings the game back, as Resume does, the player then playing on
//  the screen until a controller connects. A controller back within the 3
//  seconds pauses nothing, a game played on the screen alone never pauses,
//  and System › While a game runs turns it off. Each pause goes in a record
//  in the game's data folder, which Cartouche reads as it opens again
//  (ControllerPauseTests, CartoucheControllerPauseInPlaceTests).
//
//  The game's process runs Cartouche's code that does it
//  (launcher/Guest/CartoucheControllerPauseScreen.m): the harness has no
//  such process, so these tests run it in the harness's own scene, which
//  stands in for the game's, with a scene delegate of their own in place
//  of nxnative's, and tell it the controllers as GameController would.
//
//  Without it, a game in Cartouche's place plays on under the controls on
//  the screen when its controller goes.
//

import UIKit
import XCTest
@testable import CartoucheHarness

final class InPlacePauseTests: HarnessCase {
    private var home: URL!
    private var delegate: HarnessGameSceneDelegate!

    override func setUp() async throws {
        try await super.setUp()
        home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        delegate = HarnessGameSceneDelegate()
    }

    override func tearDown() async throws {
        HarnessControllerPause.end()
        try? FileManager.default.removeItem(at: home)
        try await super.tearDown()
    }

    private let message = "En pause : la manette s’est déconnectée. Reconnectez-la pour continuer."

    // MARK: The pause

    func testAGameThatLosesItsLastControllerPausesThreeSecondsLaterUnderCartouchesScreen() async throws {
        let scene = try following(controllers: 1)
        try await pause(0.5)
        HarnessControllerPause.controllers(0)
        let gone = Date()
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        XCTAssertGreaterThan(Date().timeIntervalSince(gone), 2.5, "3 seconds after the controller went")
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground"],
                       "nxnative hears its scene go to the background, where it stops the game's sound, clock and picture")

        // Cartouche's screen, over the game's windows and nxnative's alerts.
        let window = try XCTUnwrap(HarnessControllerPause.window, "Cartouche's screen shows over the game")
        XCTAssertFalse(window.isHidden)
        XCTAssertTrue(window.windowScene === scene, "in the game's own scene")
        XCTAssertGreaterThan(window.windowLevel.rawValue, UIWindow.Level.alert.rawValue)
        XCTAssertFalse(window.isKeyWindow, "the game's window keeps the keyboard, and the controllers with it")
        let controller = try XCTUnwrap(window.rootViewController)
        XCTAssertTrue(controller.prefersStatusBarHidden, "as the game keeps it hidden")
        XCTAssertTrue(controller.view.accessibilityViewIsModal, "VoiceOver reads the screen alone")
        let game = try XCTUnwrap(scene.windows.first { $0 !== window && $0.rootViewController != nil }?.rootViewController)
        XCTAssertEqual(controller.supportedInterfaceOrientations, game.supportedInterfaceOrientations,
                       "it turns as the game's own screen does")
        window.layoutIfNeeded()
        XCTAssertEqual(texts(in: controller.view), ["Plain", message])
        let resume = try XCTUnwrap(button(in: controller.view))
        XCTAssertEqual(resume.configuration?.title, "Reprendre")
        XCTAssertGreaterThan(resume.bounds.height, 30, "a button a thumb finds")

        // The record, as Cartouche reads it: a pause, not ended yet.
        let recorded = CartoucheControllerPauseInPlace.record(home: home)
        XCTAssertEqual(recorded.count, 1)
        XCTAssertEqual(recorded.first?.pause.ending, .ended, "a pause the game would end in, should it end now")
        XCTAssertEqual(recorded.first?.paused.timeIntervalSinceNow ?? -10, 0, accuracy: 2)

        try await pause(4)
        XCTAssertTrue(HarnessControllerPause.isPaused, "it stays paused without a controller")
        XCTAssertEqual(delegate.heard.count, 2)
    }

    func testAControllerConnectedAgainBringsTheGameBack() async throws {
        _ = try following(controllers: 1)
        try await pause(0.3)
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        try await pause(1)
        HarnessControllerPause.controllers(1)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertNil(HarnessControllerPause.window, "Cartouche's screen goes")
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground", "enterForeground", "becomeActive"],
                       "nxnative hears its scene come back, as iOS says it is")
        let recorded = CartoucheControllerPauseInPlace.record(home: home)
        XCTAssertEqual(recorded.map(\.pause.ending), [.controller])
        XCTAssertGreaterThan(recorded.first?.pause.seconds ?? 0, 0.9)

        // It pauses again should the controller go again.
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses again", timeout: 8) { HarnessControllerPause.isPaused }
        XCTAssertEqual(CartoucheControllerPauseInPlace.record(home: home).map(\.pause.ending), [.controller, .ended])
    }

    func testResumeWithoutAControllerPlaysOnTheScreenUntilAControllerConnects() async throws {
        _ = try following(controllers: 1)
        try await pause(0.3)
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        let window = try XCTUnwrap(HarnessControllerPause.window)
        try XCTUnwrap(button(in: try XCTUnwrap(window.rootViewController?.view))).sendActions(for: .primaryActionTriggered)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertNil(HarnessControllerPause.window)
        XCTAssertEqual(delegate.heard.suffix(2), ["enterForeground", "becomeActive"])
        XCTAssertEqual(CartoucheControllerPauseInPlace.record(home: home).map(\.pause.ending), [.resume])

        try await pause(4)
        XCTAssertFalse(HarnessControllerPause.isPaused, "the player plays on the screen")
        // A controller connects, then goes: the game pauses again.
        HarnessControllerPause.controllers(1)
        try await pause(0.3)
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses again", timeout: 8) { HarnessControllerPause.isPaused }
    }

    func testAControllerBackWithinThreeSecondsPausesNothing() async throws {
        _ = try following(controllers: 1)
        try await pause(0.3)
        HarnessControllerPause.controllers(0)
        try await pause(1.5)
        HarnessControllerPause.controllers(1)
        try await pause(3)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertEqual(delegate.heard, [])
        XCTAssertEqual(CartoucheControllerPauseInPlace.record(home: home), [])
    }

    // MARK: No pause

    func testAGamePlayedOnTheScreenAloneNeverPauses() async throws {
        _ = try following(controllers: 0)
        HarnessControllerPause.controllers(0)
        try await pause(4)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertEqual(delegate.heard, [])
    }

    func testWithTheSwitchOffTheGamePlaysOn() async throws {
        try CartoucheControllerPauseInPlace.write(pauses: false, game: "Plain", message: message, resume: "Reprendre",
                                                  home: home)
        let scene = try gameScene()
        XCTAssertFalse(HarnessControllerPause.follow(scene, delegate: delegate, home: home, controllers: 1),
                       "the player turned it off, on the System page")
        HarnessControllerPause.controllers(0)
        try await pause(4)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertEqual(delegate.heard, [])
    }

    // MARK: The game's scene

    /// While the game is paused, what iOS says of its scene waits: nxnative
    /// would otherwise bring back the sound and the picture of a game that
    /// stays paused. Out of a pause, it reaches the game as iOS says it.
    func testWhatIOSSaysOfTheSceneWaitsWhileTheGameIsPaused() async throws {
        let scene = try following(controllers: 1)
        delegate.iOSSays("sceneWillResignActive", of: scene)
        delegate.iOSSays("sceneDidBecomeActive", of: scene)
        XCTAssertEqual(delegate.heard, ["resignActive", "becomeActive"], "out of a pause, as iOS says it")

        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        XCTAssertEqual(delegate.heard.count, 4)
        delegate.iOSSays("sceneWillEnterForeground", of: scene)
        delegate.iOSSays("sceneDidBecomeActive", of: scene)
        XCTAssertEqual(delegate.heard.count, 4, "held while the game is paused")
        XCTAssertTrue(HarnessControllerPause.isPaused)

        HarnessControllerPause.controllers(1)
        XCTAssertEqual(delegate.heard, ["resignActive", "becomeActive", "resignActive", "enterBackground",
                                        "enterForeground", "becomeActive"])
    }

    /// Out of the front, behind Control Center, another app or the lock
    /// screen, the game is not counted; back in front without the
    /// controller it had, which went meanwhile, it pauses 3 seconds later,
    /// as iOS gives it back to the player at once.
    func testAControllerThatWentWhileTheGameWasNotInFrontPausesItThreeSecondsAfterItComesBack() async throws {
        _ = try following(controllers: 1)
        HarnessControllerPause.inFront(false)
        HarnessControllerPause.controllers(0)
        try await pause(4)
        XCTAssertFalse(HarnessControllerPause.isPaused, "not in front, not counted")
        HarnessControllerPause.inFront(true)
        let back = Date()
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        XCTAssertGreaterThan(Date().timeIntervalSince(back), 2.5, "3 seconds after it came back")
    }

    /// Without the file Play writes, as after an older Cartouche started
    /// the game: on, as the switch is until the player turns it off, in
    /// English, without the game's name.
    func testWithoutPlaysFileTheGamePausesWithTheScreensEnglishWords() async throws {
        let scene = try gameScene()
        XCTAssertTrue(HarnessControllerPause.follow(scene, delegate: delegate, home: home, controllers: 1))
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses", timeout: 8) { HarnessControllerPause.isPaused }
        let view = try XCTUnwrap(HarnessControllerPause.window?.rootViewController?.view)
        XCTAssertEqual(texts(in: view), ["Paused: the controller disconnected. Connect it again to play on."])
        XCTAssertEqual(button(in: view)?.configuration?.title, "Resume")
    }

    // MARK: Helpers

    /// The harness's scene, which stands in for the game's.
    private func gameScene(file: StaticString = #filePath, line: UInt = #line) throws -> UIWindowScene {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }, file: file, line: line)
        XCTAssertEqual(scene.activationState, .foregroundActive, "the game in front", file: file, line: line)
        return scene
    }

    /// The game started by Play, with CONTROLLERS, its scene followed.
    private func following(controllers: Int, file: StaticString = #filePath, line: UInt = #line) throws -> UIWindowScene {
        try CartoucheControllerPauseInPlace.write(pauses: true, game: "Plain", message: message, resume: "Reprendre",
                                                  home: home)
        let scene = try gameScene(file: file, line: line)
        XCTAssertTrue(HarnessControllerPause.follow(scene, delegate: delegate, home: home, controllers: controllers),
                      file: file, line: line)
        XCTAssertFalse(HarnessControllerPause.isPaused, file: file, line: line)
        return scene
    }

    /// The texts of the labels in VIEW, from the top, but its button's.
    private func texts(in view: UIView) -> [String] {
        if let label = view as? UILabel { return [label.text ?? ""] }
        if view is UIButton { return [] }
        return view.subviews.flatMap { texts(in: $0) }
    }

    private func button(in view: UIView) -> UIButton? {
        if let button = view as? UIButton { return button }
        return view.subviews.lazy.compactMap { self.button(in: $0) }.first
    }
}
