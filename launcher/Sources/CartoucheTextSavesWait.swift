//
//  CartoucheTextSavesWait.swift
//  Cartouche
//
//  The home's words on saves that have waited for days for their saves
//  folder (CartoucheHomeBanners.swift, decision 267).
//

import Foundation

extension CartoucheText {
    static var savesWaitTitle: String { s("home.savesWait.title", "Saves are waiting") }
    /// Three days at least (CartoucheSavesWait.patience).
    static func savesWaitDetail(_ folder: String, days: Int) -> String {
        f("home.savesWait.detail", "For %2$lld days, %1$@ has not received them, and a reinstall would lose them. Tap to see why.", folder, days)
    }
}
