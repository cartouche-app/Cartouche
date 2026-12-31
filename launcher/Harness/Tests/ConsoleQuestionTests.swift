//
//  ConsoleQuestionTests.swift
//  CartoucheHarnessTests
//
//  What a touch has the console ask the player, or tell them: whether to
//  quit the game paused behind it, alone or for another one, whether to
//  install a game on a GPU nxnative refuses, why a game does not start, and
//  the guide. Cartouche says that one of them changes before it has
//  (@Published), and SwiftUI may draw the console right then, in the midst
//  of the touch: the console read that there was nothing, and nothing told
//  it otherwise since. A touch on the home's Quit brought no question so,
//  one time in ten in the UI tests, where a finger touches it
//  (launcher/Gallery/UITests/GameUITests.swift). Nothing touches the
//  harness: here a screen is drawn right then, each time.
//

import Combine
import SwiftUI
import UIKit
import XCTest
@testable import CartoucheHarness

@available(iOS 18.0, *)
final class ConsoleQuestionTests: HarnessCase {
    /// A screen with the console's questions, and nothing else of it: see
    /// showQuestions(drawnAs:).
    private var screen: UIWindow?
    /// What draws that screen, or reads, as Cartouche says that something
    /// changes.
    private var hearing: AnyCancellable?

    override func tearDown() async throws {
        hearing = nil
        actions.quitQuestion = nil
        actions.switching = nil
        screen?.rootViewController?.dismiss(animated: false)
        screen?.isHidden = true
        screen?.rootViewController = nil
        screen = nil
        CartoucheGuide.shared.noteOpenRequestTaken()
        try await super.tearDown()
    }

    // MARK: On screen

    func testQuitAsksOnAScreenDrawnAsTheQuestionIsOnItsWay() async throws {
        let app = try await pausedBehindTheConsole()
        try await showQuestions(drawnAs: actions.$quitQuestion)
        actions.askToQuit()
        try await waitUntil("the question shows") { question == CartoucheText.quitQuestion(app.displayName) }
        // As when the game ends by itself: nothing is left to ask.
        actions.quitQuestion = nil
        try await waitUntil("the question goes") { question == nil }
    }

    func testPlayOnAnotherGameAsksOnAScreenDrawnAsTheQuestionIsOnItsWay() async throws {
        let other = try await installed(.plain(1))
        let app = try await pausedBehindTheConsole()
        try await showQuestions(drawnAs: actions.$switching)
        actions.play(other)
        try await waitUntil("the question shows") { question == CartoucheText.quitQuestion(app.displayName) }
        actions.switching = nil
        try await waitUntil("the question goes") { question == nil }
    }

    // MARK: Read as Cartouche says that it changes

    /// A game the player deleted in Files.
    func testWhyAGameDoesNotStartIsSaidOnceItIsThere() async throws {
        let app = try await installed(.plain())
        try FileManager.default.removeItem(at: try bundle(of: app))
        let read = reads(as: actions) { self.actions.notice?.title }
        actions.play(app)
        XCTAssertEqual(actions.notice?.title, CartoucheText.startFailed)
        XCTAssertEqual(read.value, CartoucheText.startFailed, "what the console has read, once told")
        actions.notice = nil
        XCTAssertNil(read.value, "it goes the same way")
    }

    /// An install on an iPhone 13 Pro or 15.
    func testTheQuestionOfAnInstallIsSaidOnceItIsThere() async throws {
        HarnessLC.readsBCTextures = false
        let ipa = try HarnessIPA.game(.plain())
        let read = reads(as: actions) { self.actions.installQuestion?.source }
        actions.install(ipa)
        try await waitUntil("its build is read") { actions.installQuestion != nil }
        XCTAssertEqual(read.value, .file(ipa), "what the console has read, once told")
        actions.dropInstall(try XCTUnwrap(actions.installQuestion))
        XCTAssertNil(read.value, "it goes the same way")
    }

    /// How to get a game, on a game's sheet, and the guide's row of the
    /// System page.
    func testTheGuideAskedForIsSaidOnceItIs() {
        let guide = CartoucheGuide.shared
        let read = reads(as: guide) { guide.isOpenRequested }
        guide.requestOpen()
        XCTAssertEqual(read.value, true, "what the console has read, once told")
        guide.noteOpenRequestTaken()
        XCTAssertEqual(read.value, false)
    }

    // MARK: Helpers

    /// A game paused behind the console, as the player who quits it from
    /// there finds it.
    private func pausedBehindTheConsole(file: StaticString = #filePath, line: UInt = #line) async throws -> LCAppModel {
        let (app, scene) = try await started(.plain(), file: file, line: line)
        try await pause(0.7)
        scene.pressControllerHome()
        try await waitUntil("the console shows", file: file, line: line) { actions.running?.isInFront == false }
        return app
    }

    /// Shows the console's questions on a screen of their own, drawn each
    /// time Cartouche says that WHAT changes, before it has: what $ gives
    /// comes once SwiftUI has heard of the change, and before the change
    /// is made; and once at first, for what is there already.
    private func showQuestions<Value>(drawnAs what: Published<Value>.Publisher, file: StaticString = #filePath,
                                      line: UInt = #line) async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first,
                                  "the harness's scene", file: file, line: line)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: Color.clear.modifier(CartoucheRunningGameQuestions(shown: true)))
        window.isHidden = false
        screen = window
        try await pause(0.3)
        hearing = what.dropFirst().sink { _ in
            window.rootViewController?.view.setNeedsLayout()
            window.rootViewController?.view.layoutIfNeeded()
        }
    }

    /// The question over that screen, by its title; nil without one.
    private var question: String? {
        (screen?.rootViewController?.presentedViewController as? UIAlertController)?.title
    }

    /// What VALUE reads each time OBJECT says that it changes, from now on:
    /// the last one is what a screen drawn right then keeps.
    private func reads<Value>(as object: some ObservableObject, _ value: @escaping () -> Value?) -> HarnessBox<Value?> {
        let read = HarnessBox<Value?>(nil)
        hearing = object.objectWillChange.sink { _ in read.value = value() }
        return read
    }
}
