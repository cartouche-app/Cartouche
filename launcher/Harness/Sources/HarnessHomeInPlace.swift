//
//  HarnessHomeInPlace.swift
//  CartoucheHarness
//
//  Cartouche's code in the process of a game started in its place, which
//  shows the game's Home button, pauses the game by it and goes back to
//  Cartouche (launcher/Guest/CartoucheInPlaceHome.m,
//  docs/decisions/247.md), for the tests (Tests/InPlaceHomeTests.swift): on
//  the iPhone, it runs in the game's process, which the harness has none
//  of, so the tests run it in the harness's own scene, with a scene
//  delegate of their own in place of nxnative's (HarnessGameSceneDelegate),
//  and tell it what a controller presses, and count what it asks of
//  CartoucheGameInPlace.m, which ends the game.
//

import UIKit

enum HarnessHomeInPlace {
    /// The file the game's process reads in its data folder.
    static var file: String { CartoucheInPlaceHomeFile }
    /// The record it writes there.
    static var recordFile: String { CartoucheInPlaceHomeRecordFile }
    /// How long the button stays, and how long both sticks are held in.
    static var stays: TimeInterval { CartoucheInPlaceHomeStays }
    static var holdDelay: TimeInterval { CartoucheInPlaceHomeHoldDelay }

    /// What a game tells as the player goes back to Cartouche: that it saves
    /// first, then that it may end (CartoucheGameQuitRequest.m).
    typealias Ask = (_ saves: @escaping () -> Void, _ ends: @escaping () -> Void) -> Void

    /// From now on, the game whose scene is SCENE, its delegate DELEGATE,
    /// has a Home button, in the words of its data folder HOME: false when
    /// it has none. PAUSED hears each pause begin and end; ASK answers for
    /// the game as the player goes back to Cartouche; LEAVE ends the game.
    @discardableResult
    static func follow(_ scene: UIWindowScene, delegate: HarnessGameSceneDelegate, home: URL,
                       paused: @escaping (Bool) -> Void, ask: @escaping Ask, leave: @escaping () -> Void) -> Bool {
        CartoucheInPlaceHomeFollow(scene, delegate, home.path, paused, ask, leave)
    }

    /// The game's scene became active.
    static func cameToFront() {
        CartoucheInPlaceHomeCameToFront()
    }

    /// The controller's Home button came down.
    static func controllerHome() {
        CartoucheInPlaceHomeAsk(.controller)
    }

    /// Both sticks of a controller are pressed in, or no longer.
    static func sticks(_ held: Bool) {
        CartoucheInPlaceHomeSticks(held)
    }

    /// A controller with two sticks to press in connected.
    static func hasSticks() {
        CartoucheInPlaceHomeHasSticks()
    }

    /// What a controller does on the button's screen.
    static func previous() {
        CartoucheInPlaceHomeMove(.previous)
    }

    static func next() {
        CartoucheInPlaceHomeMove(.next)
    }

    static func take() {
        CartoucheInPlaceHomeMove(.take)
    }

    static func resume() {
        CartoucheInPlaceHomeResume()
    }

    static var isPaused: Bool { CartoucheInPlaceHomeIsPaused() }

    /// The button over the game, and whether it shows rather than faded
    /// away.
    static var button: UIButton? { CartoucheInPlaceHomeButton() as? UIButton }
    static var shows: Bool { CartoucheInPlaceHomeShows() }

    /// A button like the one over the game, LABEL what VoiceOver says of it,
    /// over VIEW, where the game's window has it.
    static func button(label: String, over view: UIView) -> UIButton? {
        guard let button = CartoucheInPlaceHomeMakeButton(label) as? UIButton else { return nil }
        CartoucheInPlaceHomeAddButton(button, view)
        return button
    }

    /// The line over the button while one shows.
    static var hint: UIView? { CartoucheInPlaceHomeHint() as? UIView }

    /// The screen's window while it shows.
    static var window: UIWindow? { CartoucheInPlaceWindow() as? UIWindow }

    /// A screen like the button's, out of its window: the GAME's name, the
    /// MESSAGE, and RESUME and LEAVE, the words of its choices.
    static func screen(game: String, message: String, resume: String, leave: String) -> UIView? {
        CartoucheInPlaceHomeView(game, message, resume, leave, {}, {}) as? UIView
    }

    /// Fits VIEW, such a screen, to the width it has.
    @MainActor
    static func fit(_ view: UIView) {
        CartoucheInPlaceViewFit(view, view.bounds.width)
    }

    static func end() {
        CartoucheInPlaceHomeEnd()
        CartoucheInPlaceEnd()
    }
}
