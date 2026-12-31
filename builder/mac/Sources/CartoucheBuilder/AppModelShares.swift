//
//  AppModelShares.swift
//  Cartouche Builder
//
//  The games folder on a NAS, whose share macOS no longer has connected as
//  an iPhone asks for it (BridgeFolders.swift). The player may be away from
//  the Mac: nothing is shown there, and the iPhone says what it did not get.
//

import BuilderKit

extension AppModel {
    /// Has macOS connect the share of the games folder again, and says
    /// whether the folder is there now. A folder of this Mac's own drives is
    /// not asked for: none brings back one that is unplugged.
    func connectGamesFolder() async -> Bool {
        guard !sample, let engine else { return false }
        if let games = library?.folders?.games, !games.isShare { return false }
        return (try? await engine.mount(games: true))?.games?.present == true
    }
}
