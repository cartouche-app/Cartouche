//
//  Heights.swift
//  Cartouche Builder
//
//  How tall the window's page, the settings and the app's sheets are: as
//  each asks, or as a low screen allows (CartoucheMacScreen).
//

import CartoucheConsole
import Foundation

@MainActor
enum Heights {
    /// The least the window's page keeps.
    static var window: CGFloat {
        CartoucheMacScreen.height(Columns.window.height, under: CartoucheMacScreen.toolbar)
    }

    static var assistant: CGFloat {
        CartoucheMacScreen.height(SetupAssistant.size.height, under: CartoucheMacScreen.overSheet)
    }

    static var namingHelp: CGFloat {
        CartoucheMacScreen.height(NamingHelp.size.height, under: CartoucheMacScreen.overSheet)
    }

    /// Under the title and the tabs of their own window.
    static var settings: CGFloat {
        CartoucheMacScreen.height(SettingsTab.size.height, under: 88)
    }

    // MARK: The lowest screen

    /// The room a laptop of 1024 × 640 points leaves, the lowest of those
    /// Cartouche runs on: a MacBook Air of 13 inches, set to its largest
    /// text.
    nonisolated static let lowest: CGFloat = 540

    /// The window at its smallest there, and the setup assistant, for the
    /// gallery.
    nonisolated static let lowestWindow = CGSize(width: Columns.window.width, height: lowest)
    nonisolated static let lowestAssistant = CGSize(width: SetupAssistant.size.width, height: lowest - CartoucheMacScreen.overSheet)

    /// Every height as that screen allows, on any Mac, for the layout check.
    static func pretendLowest() {
        CartoucheMacScreen.pretended = lowest
    }
}
