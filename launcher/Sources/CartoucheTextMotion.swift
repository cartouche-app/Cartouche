//
//  CartoucheTextMotion.swift
//  Cartouche
//
//  The words of Motion, among a game's settings (CartoucheGameSettings.swift,
//  CartoucheMotion.swift, decision 276). The console on the Mac says its
//  own of the two that name the iPhone or its screen
//  (builder/mac/console/Console.xcstrings).
//

import Foundation

extension CartoucheText {
    static var motion: String { s("settings.motion", "Motion") }
    static var motionNote: String { s("settings.motion.note", "What the game follows when you aim or tilt by motion. Automatic: the controller if it has a gyroscope, otherwise the iPhone you hold. From the game’s next start.") }
    static func motionName(_ motion: CartoucheMotion) -> String {
        switch motion {
        case .automatic: return s("settings.motion.automatic", "Automatic")
        case .iPhone: return s("settings.motion.iPhone", "Only the iPhone")
        case .controller: return s("settings.motion.controller", "Only the controller")
        case .rightStick: return s("settings.motion.rightStick", "The right stick")
        case .off: return s("settings.motion.off", "Off")
        }
    }
    /// Under the row, while the right stick is chosen.
    static var motionRightStickNote: String { s("settings.motion.rightStick.note", "While you play, the right stick, or a finger on the right of the screen, tilts the controller instead of turning the camera. A game built before 27 November 2026 does not do it: build it again.") }
}
