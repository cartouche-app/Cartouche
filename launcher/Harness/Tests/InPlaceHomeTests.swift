//
//  InPlaceHomeTests.swift
//  CartoucheHarnessTests
//
//  The Home button of a game started in Cartouche's place
//  (docs/decisions/247.md): over the game's own window, as the console's is
//  over a game behind it, it shows, fades away a few seconds later, and a
//  touch on its place brings it back, which a line says once. A touch on
//  it, a controller's Home button or both its sticks held in pause the game
//  as nxnative pauses it, under Cartouche's screen, which says that going
//  back to Cartouche closes the game: Resume brings the game back, and Back
//  to Cartouche ends it, once, after it has saved if it is one of those
//  that save as they end (docs/decisions/262.md, GameQuitTests). A
//  controller goes from one to the other.
//  Each pause goes in a record in the game's data folder, which Cartouche
//  reads as it opens again (ControllerPauseTests,
//  CartoucheHomeInPlaceTests).
//
//  The game's process runs Cartouche's code that does it
//  (launcher/Guest/CartoucheInPlaceHome.m): the harness has no such
//  process, so these tests run it in the harness's own scene, which stands
//  in for the game's, with a scene delegate of their own in place of
//  nxnative's. What ends the game and opens Cartouche again needs
//  LiveContainer (CartoucheGameInPlace.m): these tests count that it is
//  asked.
//
//  Without it, a game in Cartouche's place has no way back to Cartouche but
//  the App Switcher.
//

import UIKit
import XCTest
@testable import CartoucheHarness

@available(iOS 18.0, *)
final class InPlaceHomeTests: HarnessCase {
    private var home: URL!
    private var delegate: HarnessGameSceneDelegate!
    /// The pauses that began and ended, as the code that reads the
    /// controllers hears them.
    private var pauses: [Bool] = []
    /// How many times the game was asked to end.
    private var left = 0
    /// What the game answers as the player goes back to Cartouche: as most,
    /// that it may end at once.
    private var asks: HarnessHomeInPlace.Ask = { _, ends in ends() }
    /// Longer than the button stays, on a Mac of the CI that may be busy.
    private let fadeTimeout: TimeInterval = 8

    private let message = "En pause. Revenir à Cartouche ferme ce jeu."
    private let fades = "Le bouton Home s’efface : touchez juste en dessous."
    private let sticks = "Enfoncez les deux sticks et tenez-les."
    private let saving = "Le jeu sauvegarde."

    override func setUp() async throws {
        try await super.setUp()
        home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        delegate = HarnessGameSceneDelegate()
        pauses = []
        left = 0
        asks = { _, ends in ends() }
    }

    override func tearDown() async throws {
        HarnessControllerPause.end()
        HarnessHomeInPlace.end()
        try? FileManager.default.removeItem(at: home)
        try await super.tearDown()
    }

    // MARK: The button

    func testTheButtonShowsOverTheGameFadesAwayAndATouchOnItsPlaceBringsItBack() async throws {
        let started = Date()
        let scene = try following()
        let button = try XCTUnwrap(HarnessHomeInPlace.button, "a Home button over the game")
        let window = try XCTUnwrap(button.superview as? UIWindow, "in the game's own window, over what nxnative shows in it")
        XCTAssertTrue(window.windowScene === scene)
        XCTAssertFalse(window === HarnessHomeInPlace.window)
        // Where the console has its own, whose size it has (HomeButtonTests).
        window.layoutIfNeeded()
        XCTAssertEqual(button.accessibilityLabel, "Revenir à Cartouche")
        XCTAssertNotNil(button.configuration?.image)
        XCTAssertEqual(button.frame.midX, window.bounds.midX, accuracy: 1)
        XCTAssertEqual(button.frame.maxY, window.safeAreaLayoutGuide.layoutFrame.maxY - 2, accuracy: 1)
        XCTAssertGreaterThanOrEqual(button.frame.height, 30)
        XCTAssertTrue(HarnessHomeInPlace.shows)
        XCTAssertEqual(button.alpha, CartoucheGameScreen.homeOpacity, accuracy: 0.01)
        XCTAssertNil(HarnessHomeInPlace.hint, "no line while it shows")

        try await waitUntil("it fades away", timeout: fadeTimeout) { !HarnessHomeInPlace.shows }
        XCTAssertGreaterThan(Date().timeIntervalSince(started), 2.5, "a few seconds later")
        let line = try XCTUnwrap(HarnessHomeInPlace.hint, "the first time ever, a line says how to bring it back")
        XCTAssertEqual(texts(in: line), [fades])
        window.layoutIfNeeded()
        XCTAssertLessThan(line.frame.maxY, button.frame.minY, "over its place")
        try await waitUntil("as good as gone") { button.alpha < 0.05 }
        let place = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: window)
        XCTAssertEqual(window.hitTest(place, with: nil)?.isDescendant(of: button), true, "a touch on its place goes to it")

        // A tap on its place brings it back, and only that.
        tap(button)
        XCTAssertTrue(HarnessHomeInPlace.shows)
        XCTAssertFalse(HarnessHomeInPlace.isPaused, "the touch that brought it back pauses nothing")
        XCTAssertEqual(delegate.heard, [])
        try await waitUntil("it fades away again", timeout: fadeTimeout) { !HarnessHomeInPlace.shows }
        XCTAssertTrue(HarnessHomeInPlace.hint == nil || HarnessHomeInPlace.hint === line, "the line comes once only")
        // It shows again as the game comes back to the front.
        HarnessHomeInPlace.cameToFront()
        XCTAssertTrue(HarnessHomeInPlace.shows)
        XCTAssertTrue(HarnessHomeInPlace.button === button, "the same one")
        XCTAssertEqual(record().count, 0)
    }

    func testAControllerWithTwoSticksHasALineSayWhatTheyDoOnce() async throws {
        _ = try following(told: true)
        XCTAssertNil(HarnessHomeInPlace.hint)
        HarnessHomeInPlace.hasSticks()
        let line = try XCTUnwrap(HarnessHomeInPlace.hint)
        XCTAssertEqual(texts(in: line), [sticks])
        try await waitUntil("the line goes", timeout: fadeTimeout) { HarnessHomeInPlace.hint == nil }
        XCTAssertFalse(HarnessHomeInPlace.shows, "the player was told before how to bring the button back")
        HarnessHomeInPlace.hasSticks()
        XCTAssertNil(HarnessHomeInPlace.hint, "once a start")
    }

    // MARK: The pause

    func testATouchOnItPausesTheGameUnderCartouchesScreenAndResumeBringsItBack() async throws {
        let scene = try following()
        tap(try XCTUnwrap(HarnessHomeInPlace.button))
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertEqual(pauses, [true])
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground"],
                       "nxnative hears its scene go to the background, where it stops the game's sound, clock and picture")
        let window = try XCTUnwrap(HarnessHomeInPlace.window, "Cartouche's screen shows over the game")
        XCTAssertTrue(window.windowScene === scene)
        XCTAssertGreaterThan(window.windowLevel.rawValue, UIWindow.Level.alert.rawValue)
        XCTAssertFalse(window.isKeyWindow)
        let view = try XCTUnwrap(window.rootViewController?.view)
        window.layoutIfNeeded()
        XCTAssertEqual(texts(in: view), ["Plain", message])
        XCTAssertEqual(buttons(in: view).map { $0.configuration?.title }, ["Reprendre", "Revenir à Cartouche"])
        XCTAssertEqual(filled(in: view), ["Reprendre"], "the one that loses nothing")
        let frames = buttons(in: view).map { $0.convert($0.bounds, to: window) }
        XCTAssertTrue(frames.allSatisfy { window.bounds.insetBy(dx: 20, dy: 0).contains($0) && $0.height > 30 },
                      "both on the screen, for a thumb: \(frames)")
        XCTAssertFalse(frames[0].intersects(frames[1]))
        XCTAssertEqual(record().map(\.way), [.button])
        XCTAssertEqual(record().map(\.ending), [.ended], "a pause the game would end in, should it end now")

        // The player went out and back: the game stays paused.
        HarnessHomeInPlace.cameToFront()
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertEqual(delegate.heard.count, 2)

        try await pause(1)
        buttons(in: view).first?.sendActions(for: .primaryActionTriggered)
        XCTAssertFalse(HarnessHomeInPlace.isPaused)
        XCTAssertNil(HarnessHomeInPlace.window, "Cartouche's screen goes")
        XCTAssertEqual(delegate.heard.suffix(2), ["enterForeground", "becomeActive"])
        XCTAssertEqual(pauses, [true, false])
        XCTAssertTrue(HarnessHomeInPlace.shows, "the button shows as the game comes back")
        XCTAssertEqual(record().map(\.ending), [.resume])
        XCTAssertGreaterThan(record().first?.seconds ?? 0, 0.9)
        XCTAssertEqual(left, 0)
    }

    /// The screen turns as the game does: its choices go one above the
    /// other over a game held upright, where they would not fit side by
    /// side in every language, and side by side over one held sideways,
    /// where the screen is low; each as large as the other, its words on
    /// one line.
    func testItsChoicesFitTheScreenAsTheGameTurns() throws {
        _ = try following()
        HarnessHomeInPlace.controllerHome()
        let window = try XCTUnwrap(HarnessHomeInPlace.window)
        window.layoutIfNeeded()
        // Its window fits them as it lays the screen out.
        expectChoices(in: try XCTUnwrap(window.rootViewController?.view), upright: window.bounds.width < 480)

        let view = try XCTUnwrap(HarnessHomeInPlace.screen(game: "Plain", message: message, resume: "Reprendre",
                                                           leave: "Revenir à Cartouche"))
        for upright in [true, false, true] {
            view.frame = CGRect(x: 0, y: 0, width: upright ? 402 : 874, height: upright ? 874 : 402)
            HarnessHomeInPlace.fit(view)
            view.layoutIfNeeded()
            expectChoices(in: view, upright: upright)
        }
    }

    func testBackToCartoucheEndsTheGameOnceUnderAScreenThatSaysCartoucheOpens() async throws {
        _ = try following()
        tap(try XCTUnwrap(HarnessHomeInPlace.button))
        let view = try XCTUnwrap(HarnessHomeInPlace.window?.rootViewController?.view)
        try XCTUnwrap(buttons(in: view).last).sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(texts(in: view), ["Plain", "Ouverture de Cartouche…"])
        XCTAssertEqual(buttons(in: view).count, 0, "nothing left to choose")
        XCTAssertEqual(spinners(in: view).map(\.isAnimating), [true])
        try await waitUntil("the game is asked to end", timeout: 1) { left == 1 }
        XCTAssertEqual(pauses, [true, false], "the controllers are no longer read")
        XCTAssertEqual(record().map(\.ending), [.left])
        XCTAssertEqual(texts(in: view), ["Plain", "Ouverture de Cartouche…"])

        // Nothing brings the game back meanwhile, nor ends it twice.
        HarnessHomeInPlace.cameToFront()
        HarnessHomeInPlace.resume()
        HarnessHomeInPlace.take()
        HarnessHomeInPlace.controllerHome()
        // Nor what Cartouche had for a game that would not answer.
        try await pause(TimeInterval(CartoucheInPlaceHomeAnswer) + 0.5)
        XCTAssertEqual(left, 1)
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground"], "the game stays paused until it ends")
    }

    // MARK: A game that saves as it ends

    /// It saves only while it runs: it does, under the screen, which says
    /// so, until it has saved; then it ends, once.
    func testAGameThatSavesAsItEndsRunsUnderTheScreenUntilItHas() async throws {
        var ends: (() -> Void)?
        asks = { saves, then in
            ends = then
            saves()
        }
        let view = try backToCartouche()
        try await waitUntil("it saves") { texts(in: view) == ["Plain", saving] }
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground", "enterForeground", "becomeActive"],
                       "nxnative hears its scene come back to the front, where it lets the game run")
        XCTAssertNotNil(HarnessHomeInPlace.window, "under Cartouche's screen, which takes every touch")
        XCTAssertEqual(buttons(in: view).count, 0)
        XCTAssertEqual(spinners(in: view).map(\.isAnimating), [true])
        XCTAssertTrue(HarnessHomeInPlace.isPaused, "nothing gives the game back to the player")
        HarnessHomeInPlace.controllerHome()
        HarnessHomeInPlace.resume()
        try await pause(TimeInterval(CartoucheInPlaceHomeAnswer) + 0.5)
        XCTAssertEqual(left, 0, "it has not saved yet")
        XCTAssertEqual(record().map(\.ending), [.ended], "a pause the game would end in, should it end now")

        // On a thread of the game's.
        let mayEnd = try XCTUnwrap(ends)
        DispatchQueue.global().async(execute: mayEnd)
        try await waitUntil("the game is asked to end", timeout: 1) { left == 1 }
        XCTAssertEqual(texts(in: view), ["Plain", "Ouverture de Cartouche…"])
        XCTAssertEqual(spinners(in: view).count, 1)
        XCTAssertEqual(record().map(\.ending), [.left])
        mayEnd()
        try await pause(0.3)
        XCTAssertEqual(left, 1)
    }

    /// Back to Cartouche shows again after five seconds, for a player who
    /// does not want to wait for the game to save.
    func testThePlayerMayGoBackToCartoucheWithoutWaitingForTheGameToSave() async throws {
        asks = { saves, _ in saves() }
        let view = try backToCartouche()
        try await waitUntil("it saves") { texts(in: view) == ["Plain", saving] }
        let saves = Date()
        try await waitUntil("Back to Cartouche shows again", timeout: 10) { !buttons(in: view).isEmpty }
        XCTAssertGreaterThan(Date().timeIntervalSince(saves), 4)
        XCTAssertEqual(buttons(in: view).map { $0.configuration?.title }, ["Revenir à Cartouche"])
        XCTAssertEqual(left, 0)
        buttons(in: view).first?.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(left, 1)
        XCTAssertEqual(texts(in: view), ["Plain", "Ouverture de Cartouche…"])
        XCTAssertEqual(buttons(in: view).count, 0)
        XCTAssertEqual(record().map(\.ending), [.left])
    }

    /// With a controller too, which the screen takes a press of only once it
    /// offers something.
    func testAControllerGoesBackToCartoucheWithoutWaitingForTheGameToSave() async throws {
        asks = { saves, _ in saves() }
        let view = try backToCartouche()
        try await waitUntil("it saves") { texts(in: view) == ["Plain", saving] }
        HarnessHomeInPlace.take()
        XCTAssertEqual(left, 0)
        XCTAssertEqual(pauses, [true], "the controllers are still read")
        try await waitUntil("Back to Cartouche shows again", timeout: 10) { filled(in: view) == ["Revenir à Cartouche"] }
        HarnessHomeInPlace.take()
        XCTAssertEqual(left, 1)
        XCTAssertEqual(pauses, [true, false])
        XCTAssertEqual(record().map(\.ending), [.left])
    }

    /// Horizon gives a game 15 seconds to save.
    func testAGameThatNeverSaysItHasSavedEndsAllTheSame() async throws {
        CartoucheInPlaceHomePatience = 2
        defer { CartoucheInPlaceHomePatience = 16 }
        asks = { saves, _ in saves() }
        let view = try backToCartouche()
        try await waitUntil("it saves") { texts(in: view) == ["Plain", saving] }
        let saves = Date()
        try await waitUntil("the game is asked to end", timeout: 6) { left == 1 }
        XCTAssertGreaterThan(Date().timeIntervalSince(saves), 1.5)
        XCTAssertEqual(record().map(\.ending), [.left])
    }

    func testAGameThatDoesNotAnswerEndsAllTheSame() async throws {
        asks = { _, _ in }
        let view = try backToCartouche()
        let asked = Date()
        try await waitUntil("the game is asked to end", timeout: 6) { left == 1 }
        XCTAssertGreaterThan(Date().timeIntervalSince(asked), TimeInterval(CartoucheInPlaceHomeAnswer) - 0.5)
        XCTAssertEqual(texts(in: view), ["Plain", "Ouverture de Cartouche…"])
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground"], "the game stays paused until it ends")
    }

    // MARK: A controller

    func testAControllersHomeButtonAndBothItsSticksHeldASecondDoTheSame() async throws {
        _ = try following()
        HarnessHomeInPlace.controllerHome()
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertEqual(record().map(\.way), [.controller])
        HarnessHomeInPlace.resume()
        XCTAssertFalse(HarnessHomeInPlace.isPaused)

        // Both sticks pressed in for a moment, which a game may ask for.
        HarnessHomeInPlace.sticks(true)
        try await pause(0.4)
        HarnessHomeInPlace.sticks(false)
        try await pause(1)
        XCTAssertFalse(HarnessHomeInPlace.isPaused)
        // Held in for a second: once a hold.
        HarnessHomeInPlace.sticks(true)
        try await waitUntil("the game pauses") { HarnessHomeInPlace.isPaused }
        XCTAssertEqual(record().map(\.way), [.controller, .sticks])
        HarnessHomeInPlace.resume()
        try await pause(1.5)
        XCTAssertFalse(HarnessHomeInPlace.isPaused, "the same hold brings no second pause")
    }

    func testAControllerGoesFromResumeToBackToCartoucheAndTakesOne() async throws {
        _ = try following()
        HarnessHomeInPlace.controllerHome()
        var view = try XCTUnwrap(HarnessHomeInPlace.window?.rootViewController?.view)
        HarnessHomeInPlace.previous()
        XCTAssertEqual(filled(in: view), ["Reprendre"], "nothing before it")
        HarnessHomeInPlace.next()
        XCTAssertEqual(filled(in: view), ["Revenir à Cartouche"])
        HarnessHomeInPlace.next()
        XCTAssertEqual(filled(in: view), ["Revenir à Cartouche"], "nothing after it")
        HarnessHomeInPlace.previous()
        HarnessHomeInPlace.take()
        XCTAssertFalse(HarnessHomeInPlace.isPaused, "Resume")
        XCTAssertEqual(left, 0)
        XCTAssertEqual(record().map(\.ending), [.resume])

        HarnessHomeInPlace.controllerHome()
        view = try XCTUnwrap(HarnessHomeInPlace.window?.rootViewController?.view)
        XCTAssertEqual(filled(in: view), ["Reprendre"], "each pause proposes to resume")
        HarnessHomeInPlace.next()
        HarnessHomeInPlace.take()
        try await waitUntil("Back to Cartouche", timeout: 1) { left == 1 }
        XCTAssertEqual(record().map(\.ending), [.resume, .left])
    }

    /// One pause at a time: the game its player paused does not pause for
    /// its controller (InPlacePauseTests), and is played as it is once
    /// resumed; the game paused for its controller has its own screen.
    func testTheTwoPausesOfAGameInPlaceKeepOutOfEachOthersWay() async throws {
        let scene = try following()
        XCTAssertTrue(HarnessControllerPause.follow(scene, delegate: delegate, home: home, controllers: 1))
        HarnessHomeInPlace.controllerHome()
        HarnessControllerPause.controllers(0)
        try await pause(4)
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertEqual(delegate.heard.count, 2)
        HarnessHomeInPlace.resume()
        try await pause(4)
        XCTAssertFalse(HarnessControllerPause.isPaused, "the player resumed it without a controller: it plays on the screen")

        HarnessControllerPause.controllers(1)
        HarnessControllerPause.controllers(0)
        try await waitUntil("the game pauses for its controller", timeout: 8) { HarnessControllerPause.isPaused }
        HarnessHomeInPlace.controllerHome()
        XCTAssertFalse(HarnessHomeInPlace.isPaused)
        HarnessControllerPause.controllers(1)
        XCTAssertFalse(HarnessControllerPause.isPaused)
        XCTAssertEqual(delegate.heard.suffix(2), ["enterForeground", "becomeActive"])
    }

    /// The switch of the pause for the controller, System › While a game
    /// runs, leaves the Home button.
    func testTheButtonStaysWithThePauseForTheControllerTurnedOff() async throws {
        let scene = try following()
        try CartoucheControllerPauseInPlace.write(pauses: false, game: "Plain", message: "", resume: "", home: home)
        XCTAssertFalse(HarnessControllerPause.follow(scene, delegate: delegate, home: home, controllers: 1))
        HarnessHomeInPlace.controllerHome()
        XCTAssertTrue(HarnessHomeInPlace.isPaused)
        XCTAssertEqual(delegate.heard, ["resignActive", "enterBackground"])
    }

    /// Without the file Play writes, as after an older Cartouche started
    /// the game: in English, without the game's name nor a line.
    func testWithoutPlaysFileTheButtonAndItsScreenSpeakEnglish() async throws {
        let scene = try gameScene()
        XCTAssertTrue(follow(scene))
        let button = try XCTUnwrap(HarnessHomeInPlace.button)
        XCTAssertEqual(button.accessibilityLabel, "Back to Cartouche")
        HarnessHomeInPlace.hasSticks()
        XCTAssertNil(HarnessHomeInPlace.hint)
        tap(button)
        let view = try XCTUnwrap(HarnessHomeInPlace.window?.rootViewController?.view)
        XCTAssertEqual(texts(in: view), ["Paused. Going back to Cartouche closes this game: progress since it last saved will be lost."])
        XCTAssertEqual(buttons(in: view).map { $0.configuration?.title }, ["Resume", "Back to Cartouche"])
    }

    // MARK: Helpers

    /// Both choices of VIEW, a screen, on it, Resume first: one above the
    /// other when UPRIGHT, side by side otherwise, each as large as the
    /// other, its words on one line.
    private func expectChoices(in view: UIView, upright: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let choices = buttons(in: view)
        let frames = choices.map { $0.convert($0.bounds, to: view) }
        guard frames.count == 2 else { return XCTFail("the choices: \(frames)", file: file, line: line) }
        if upright {
            XCTAssertLessThan(frames[0].maxY, frames[1].minY, "one above the other", file: file, line: line)
            XCTAssertEqual(frames[0].midX, frames[1].midX, accuracy: 1, "one above the other", file: file, line: line)
        } else {
            XCTAssertLessThan(frames[0].maxX, frames[1].minX, "side by side", file: file, line: line)
            XCTAssertEqual(frames[0].midY, frames[1].midY, accuracy: 1, "side by side", file: file, line: line)
        }
        XCTAssertEqual(frames[0].width, frames[1].width, accuracy: 1, "as wide", file: file, line: line)
        XCTAssertEqual(frames[0].height, frames[1].height, accuracy: 1, "as high", file: file, line: line)
        // A button's title goes on another line sooner than it asks for
        // room: Revenir à Cartouche took two, in a button no wider than
        // Reprendre, and as wide as it.
        let font = UIFont.preferredFont(forTextStyle: .body)
        for (choice, frame) in zip(choices, frames) {
            let title = choice.configuration?.title ?? ""
            let words = (title as NSString).size(withAttributes: [.font: font])
            XCTAssertGreaterThan(frame.width, words.width, "\(title) on one line: \(frame)", file: file, line: line)
            XCTAssertLessThan(frame.height, words.height * 3, "\(title) on one line: \(frame)", file: file, line: line)
            XCTAssertEqual(choice.configuration?.titleAlignment, .center, "and centred on several, in the largest text",
                           file: file, line: line)
        }
        let screen = view.bounds.insetBy(dx: 20, dy: 0)
        XCTAssertTrue(frames.allSatisfy { screen.contains($0) }, "on the screen: \(frames)", file: file, line: line)
    }

    /// The harness's scene, which stands in for the game's.
    private func gameScene(file: StaticString = #filePath, line: UInt = #line) throws -> UIWindowScene {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }, file: file, line: line)
        XCTAssertEqual(scene.activationState, .foregroundActive, "the game in front", file: file, line: line)
        return scene
    }

    private func follow(_ scene: UIWindowScene) -> Bool {
        HarnessHomeInPlace.follow(scene, delegate: delegate, home: home, paused: { [weak self] in self?.pauses.append($0) },
                                  ask: asks, leave: { [weak self] in self?.left += 1 })
    }

    /// The player pauses the game by its button and goes back to Cartouche:
    /// the screen's view.
    private func backToCartouche(file: StaticString = #filePath, line: UInt = #line) throws -> UIView {
        _ = try following(file: file, line: line)
        HarnessHomeInPlace.controllerHome()
        let view = try XCTUnwrap(HarnessHomeInPlace.window?.rootViewController?.view, file: file, line: line)
        try XCTUnwrap(buttons(in: view).last, file: file, line: line).sendActions(for: .primaryActionTriggered)
        return view
    }

    /// The game started by Play, its scene followed; TOLD, the player was
    /// told before how to bring the button back once it has faded away.
    private func following(told: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws -> UIWindowScene {
        try CartoucheHomeInPlace.write(game: "Plain", words: .init(
            back: "Revenir à Cartouche", message: message, resume: "Reprendre", leaving: "Ouverture de Cartouche…",
            saving: saving, sticks: sticks, fades: told ? nil : fades), home: home)
        let scene = try gameScene(file: file, line: line)
        XCTAssertTrue(follow(scene), file: file, line: line)
        XCTAssertFalse(HarnessHomeInPlace.isPaused, file: file, line: line)
        return scene
    }

    /// The pauses in the record, as Cartouche reads them.
    private func record() -> [CartoucheHomeInPlace.Recorded] {
        CartoucheHomeInPlace.record(home: home)
    }

    /// A tap on BUTTON, as UIKit sends it (HomeButtonTests.tap).
    private func tap(_ button: UIButton) {
        button.sendActions(for: .touchDown)
        button.sendActions(for: .primaryActionTriggered)
    }

    /// The views of type VIEW in ROOT that show, from the top.
    private func shown<View: UIView>(_ type: View.Type, in root: UIView) -> [View] {
        if root.isHidden { return [] }
        if let view = root as? View { return [view] }
        return root.subviews.flatMap { shown(type, in: $0) }
    }

    /// The texts of the labels in VIEW, from the top, but its buttons'.
    private func texts(in view: UIView) -> [String] {
        if let label = view as? UILabel { return [label.text ?? ""] }
        if view is UIButton { return [] }
        return view.subviews.flatMap { texts(in: $0) }
    }

    private func buttons(in view: UIView) -> [UIButton] {
        shown(UIButton.self, in: view)
    }

    private func spinners(in view: UIView) -> [UIActivityIndicatorView] {
        shown(UIActivityIndicatorView.self, in: view)
    }

    /// The titles of the buttons filled in Cartouche's indigo, rather than
    /// in the grey the stage shows through: the one a controller takes.
    private func filled(in view: UIView) -> [String] {
        buttons(in: view).filter { ($0.configuration?.baseBackgroundColor?.cgColor.alpha ?? 0) > 0.9 }
            .compactMap { $0.configuration?.title }
    }
}
