//
//  CartoucheHomeButton.swift
//  Cartouche
//
//  Where a press of a controller's Home button goes while Cartouche is in
//  front (docs/decisions/180.md). From iOS 27, iOS gives the Home button to
//  an app only once the player has added it to Home Button Overrides
//  (Settings › General › Game Controllers, under Home Button); for any
//  other app, it does what the button does everywhere else, Apple's Games
//  or its overlay, whatever the app asks (preferredSystemGestureState). A
//  game behind the console asks for it, and so does Cartouche
//  (CartoucheGuest.m, CartoucheGamepad.swift), so that the button shows the
//  console: on an iPhone where Cartouche was not in the list, it opened
//  Apple's Games overlay over the game instead, and the console never came
//  (iOS 27.3, 2026-11-28).
//
//  GameController says which, while a controller is connected, through its
//  Home button settings (GCControllerHomeButtonSettingsManager):
//  CartoucheGamepad reads them, and the game's screen and the System page
//  say what to do. This is the reading of its answer alone, Foundation
//  only, so that it is tested on a Mac (swift test --package-path
//  launcher).
//

import Foundation

/// Where a press of a controller's Home button goes while Cartouche is in
/// front.
enum CartoucheHomeButton: String, Equatable, Sendable {
    /// To Cartouche: over a game, it shows the console, then the game again.
    case cartouche
    /// To iOS, which opens Apple's Games or its overlay: Cartouche is not
    /// in Home Button Overrides.
    case apple
    /// Not known: before iOS 27, on the Mac, without a controller, or iOS
    /// did not say.
    case unknown

    /// From GameController's in-app action of the Home button
    /// (GCControllerHomeButtonSettingInAppAction), by its raw value: 1,
    /// defer, the system leaves the button to the app that asks for it,
    /// which Cartouche does, and NSIntegerMax, disabled, the system does
    /// nothing with it (the Mac's alone); 0, its default, the system does
    /// its own action whatever the app asks; -1, unavailable, iOS did not
    /// say, as with any value it may add later.
    init(inAppAction: Int) {
        switch inAppAction {
        case 1, Int.max: self = .cartouche
        case 0: self = .apple
        default: self = .unknown
        }
    }

    /// What the journal of a player's report says of it as GAME starts with
    /// a controller, nothing when it is not known.
    func journal(of game: String) -> String? {
        switch self {
        case .cartouche:
            return game + ": the controller's Home button comes to Cartouche, which is in Home Button Overrides"
        case .apple:
            return game + ": iOS keeps the controller's Home button for Apple's Games: Cartouche is not in Home Button Overrides"
        case .unknown:
            return nil
        }
    }
}
