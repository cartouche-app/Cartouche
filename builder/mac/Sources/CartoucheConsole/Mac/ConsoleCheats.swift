//
//  ConsoleCheats.swift
//  Cartouche on the Mac
//
//  A game's cheats made for the version installed, on its Cheats page in
//  Cartouche's console, the iPhone's page (CartoucheCheatsView.swift): a
//  cheat file is made for one build of the game, and once the game is
//  installed from another version, the Builder makes the old build's file
//  for the new one with nxnative's scripts/cheat_anchor.py and the game's
//  code of both, which it finds among the game's files (CheatsCarry.swift in
//  BuilderKit, decision 215). The ticks and the values typed go with them.
//  An iPhone says it is done here, the script running on a Mac alone. This
//  stand-in asks the app for it (CartoucheMacConsole.onCarryCheats).
//

import Foundation

/// Why the Builder did not make a game's cheats for its version, in its
/// words.
public struct CartoucheMacCheatsError: LocalizedError, Equatable, Sendable {
    public var message: String

    public init(message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}

extension CartoucheMacConsole {
    /// Makes the cheat file of build OLD in FOLDER, the cheats folder of the
    /// game of TITLEID, for BUILD, the build installed on this Mac: it throws
    /// CartoucheMacCheatsError for what kept it from it.
    public var onCarryCheats: (_ titleID: String, _ folder: URL, _ build: String, _ old: String) async throws -> Void {
        get { CartoucheCheatsLink.shared.carry }
        set { CartoucheCheatsLink.shared.carry = newValue }
    }
}

/// The console's way to the Builder for a game's cheats.
@MainActor
final class CartoucheCheatsLink {
    static let shared = CartoucheCheatsLink()

    var carry: (String, URL, String, String) async throws -> Void = { _, _, _, _ in
        throw CartoucheMacCheatsError(message: CartoucheText.macCheatsNoBuilder)
    }
}

// MARK: Words

extension CartoucheText {
    static func macCheatsCarry(version: String) -> String {
        f("mac.cheats.carry.version", "Make them from the file of version %@", version)
    }
    static func macCheatsCarry(build: String) -> String {
        f("mac.cheats.carry.build", "Make them from the file of build %@", build)
    }
    static var macCheatsCarryNote: String {
        s("mac.cheats.carry.note", "With nxnative’s script and the game’s code of both versions, which the Builder finds among the game’s files, this Mac makes them for this version: your ticks and values go with them, and a cheat whose place is not found in its code is left out.")
    }
    static var macCheatsCarrying: String { s("mac.cheats.carrying", "Making them for this version… It can take a few minutes.") }
    static var macCheatsMade: String { s("mac.cheats.made", "Made for the version installed, with your ticks and values.") }
    static var macCheatsCarryFailed: String { s("mac.cheats.carry.failed", "The cheats were not made for this version") }
    static var macCheatsNoBuilder: String { s("mac.cheats.noBuilder", "This Mac cannot make cheats for this version for now.") }
}
