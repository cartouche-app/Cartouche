//
//  CartoucheConsoleKeyboard.swift
//  Cartouche
//
//  The controllers back to the console over a paused game behind it.
//  iOS hands a controller's presses to the process that has the keyboard.
//  While the game is on screen, its process asks for it
//  (launcher/LiveProcessSupport/CartoucheGuestControllers.m, decision
//  123), and LiveContainer's scene hosting gives it the keyboard
//  (AppSceneViewController.m, its event deferring); as the game pauses,
//  its process lets it go, but nothing in Cartouche asked for it back: the
//  console showed over the paused game, and its controller drove nothing,
//  neither the console nor Resume, until the player touched the screen,
//  as a touch on Cartouche's window gives it the keyboard (Ad, iOS 27.3,
//  0.18.0, 29 November 2026, the console brought back by both sticks held
//  in, docs/decisions/189.md).
//
//  So, as the console shows over the paused game, Cartouche asks for the
//  keyboard as the game's process does: a view of its own, in the
//  console's window, that takes text and is the first responder, with no
//  keyboard, nothing on screen, no touch and nothing for VoiceOver. It lets
//  the keyboard go as the game comes back on screen, or as a game starts,
//  so that the game's process has it again. As the game ends, the console
//  keeps it, and the controllers with it: there is no process to hand it
//  to, and letting it go waits on UIKit's keyboard, which held the main
//  thread up to 2 s in the harness as a paused game ended. A text field of
//  the console's being typed in keeps it.
//

import UIKit

/// What Cartouche puts in the console's window to ask for the keyboard,
/// and the controllers with it, over a paused game.
final class CartoucheConsoleKeyboard: UIView, UIKeyInput {
    /// What it is called, for the harness's tests.
    static let identifier = "cartouche.console.controllers"

    /// The one in the console's window, once a game has paused.
    private static var shown: CartoucheConsoleKeyboard?

    /// In the keyboard's place: nothing, of no height.
    private let noKeyboard = UIView(frame: .zero)

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        // Nothing on screen, and so no touch: UIKit gives none to a view
        // that does not show.
        alpha = 0
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        accessibilityIdentifier = Self.identifier
        // No bar of shortcuts over a hardware keyboard on an iPad.
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    override var canBecomeFirstResponder: Bool { true }
    override var inputView: UIView? { noKeyboard }
    override var inputAccessoryView: UIView? { nil }

    // UIKeyInput: what a hardware keyboard types goes nowhere.
    var hasText: Bool { false }
    func insertText(_ text: String) {}
    func deleteBackward() {}

    // UITextInputTraits: nothing to correct, to check or to suggest.
    var autocorrectionType: UITextAutocorrectionType = .no
    var spellCheckingType: UITextSpellCheckingType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none

    /// Whether Cartouche asks for the keyboard in the console now.
    static var holds: Bool { shown?.isFirstResponder == true }

    /// The console shows over the paused game, in WINDOW: Cartouche asks
    /// for the keyboard there, unless something of the console's has it.
    /// The game's window, GAME, lets go of what it holds of it.
    static func take(in window: UIWindow, from game: UIWindow?) {
        // What holds the keyboard there for the game's process, as
        // LiveContainer's scene hosting makes its own view controller the
        // first responder while the game has it.
        if let game, let held = firstResponder(of: game) {
            held.resignFirstResponder()
        }
        let keyboard = shown ?? CartoucheConsoleKeyboard(frame: .zero)
        shown = keyboard
        if keyboard.isFirstResponder, keyboard.window === window { return }
        // A text field of the console's being typed in keeps it; anything
        // else of the console's that holds no text lets it go.
        if let current = firstResponder(of: window), current !== keyboard, current is UITextInput { return }
        if keyboard.window !== window {
            keyboard.removeFromSuperview()
            window.addSubview(keyboard)
        }
        keyboard.becomeFirstResponder()
    }

    /// The game comes back on screen, or a game starts: Cartouche lets the
    /// keyboard go, for the game's process to have it.
    static func leave() {
        guard let keyboard = shown else { return }
        if keyboard.isFirstResponder {
            keyboard.resignFirstResponder()
        }
        keyboard.removeFromSuperview()
    }

    /// The first responder of WINDOW, as UIKit keeps it, nil when it has
    /// none or UIKit does not say (as CartoucheGuestControllers.m reads it).
    private static func firstResponder(of window: UIWindow) -> UIResponder? {
        let selector = NSSelectorFromString("firstResponder")
        guard window.responds(to: selector) else { return nil }
        return window.perform(selector)?.takeUnretainedValue() as? UIResponder
    }
}
