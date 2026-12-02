//
//  ConsoleModCode.swift
//  Cartouche on the Mac
//
//  A mod's code, on a game's Mods page in Cartouche's console, the
//  iPhone's page (CartoucheModsView.swift): a mod that changes the game's
//  code comes to a Mac with its plugins, which the Builder prepares for the
//  build of the game's app, by nxnative's script (MacModCode.swift in
//  BuilderKit, decision 212), once the mod is added, again when the player
//  asks, and before the game starts once it was built anew. The page shows
//  where each mod's code is: prepared, waiting for the game's start, or not
//  prepared, with why and its report. This stand-in asks the app for it
//  (CartoucheMacConsole.onPrepareModCode).
//

import Foundation

/// Why the Builder did not prepare a mod's code, in its words.
public struct CartoucheMacModCodeError: LocalizedError, Equatable, Sendable {
    public var message: String

    public init(message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}

extension CartoucheMacConsole {
    /// Prepares the code of the mod in its folder for the game's app, the
    /// Builder noting beside the mod what came of it: it throws
    /// CartoucheMacModCodeError for what kept it from it.
    public var onPrepareModCode: (_ mod: URL, _ app: URL) async throws -> Void {
        get { CartoucheModCodeLink.shared.prepare }
        set { CartoucheModCodeLink.shared.prepare = newValue }
    }
}

/// The console's way to the Builder for a mod's code.
@MainActor
final class CartoucheModCodeLink {
    static let shared = CartoucheModCodeLink()

    var prepare: (URL, URL) async throws -> Void = { _, _ in
        throw CartoucheMacModCodeError(message: CartoucheText.macModsCodeNoBuilder)
    }
}

// MARK: Words

extension CartoucheText {
    static var macModsCodePreparing: String { s("mac.mods.code.preparing", "Preparing its code for this Mac…") }
    static var macModsCodePrepared: String { s("mac.mods.code.prepared", "Its code is prepared for this Mac’s build of the game.") }
    static var macModsCodeWaits: String {
        s("mac.mods.code.waits", "Its code is prepared for this Mac’s build of the game as the game starts.")
    }
    static var macModsCodeFailed: String { s("mac.mods.code.failed", "Its code could not be prepared for this Mac: it stays out of the game.") }
    static var macModsCodePrepare: String { s("mac.mods.code.prepare", "Prepare its code now") }
    static var macModsCodeAgain: String { s("mac.mods.code.again", "Prepare again") }
    static var macModsCodeNotPrepared: String { s("mac.mods.code.notPrepared", "The mod’s code was not prepared") }
    static var macModsCodeNoBuilder: String { s("mac.mods.code.noBuilder", "This Mac cannot prepare a mod’s code for now.") }
}
