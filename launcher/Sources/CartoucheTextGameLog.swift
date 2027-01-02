//
//  CartoucheTextGameLog.swift
//  Cartouche
//
//  The words of what a game's log asks before Send to Cartouche: what went
//  wrong, in one touch (CartoucheGameLogView.swift, CartoucheGameTrouble,
//  decision 280). The page's other words are in CartoucheText.swift. What
//  Cartouche receives says it in English, whatever the language here
//  (CartoucheGameLogShare.swift).
//

import Foundation

extension CartoucheText {
    static var gameLogTrouble: String { s("gameLog.trouble", "What went wrong?") }
    static func gameTrouble(_ trouble: CartoucheGameTrouble) -> String {
        switch trouble {
        case .crash: return s("gameLog.trouble.crash", "Crash")
        case .freeze: return s("gameLog.trouble.freeze", "Freeze or endless loading")
        case .picture: return s("gameLog.trouble.picture", "Picture")
        case .sound: return s("gameLog.trouble.sound", "Sound")
        case .slowness: return s("gameLog.trouble.slowness", "Slowness")
        case .allIsWell: return s("gameLog.trouble.allIsWell", "All is well")
        }
    }
}
