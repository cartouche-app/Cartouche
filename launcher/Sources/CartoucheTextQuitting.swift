//
//  CartoucheTextQuitting.swift
//  Cartouche
//
//  What Cartouche says while a game the player quits saves before it ends
//  (CartoucheGameSaving.swift, docs/decisions/262.md), in
//  Cartouche.xcstrings with the others (CartoucheText.swift).
//

import Foundation

extension CartoucheText {
    // MARK: A game that saves before it ends

    static var gameSaves: String { s("running.quit.saving", "The game is saving before it closes. This takes 15 seconds at most.") }
    static var quitNow: String { s("running.quit.now", "Quit now") }
}
