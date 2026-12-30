//
//  GalleryGamesFolders.swift
//  CartoucheGallery
//
//  Two games folders at once (-GalleryWork games-folders): a NAS's, the
//  first, out of reach away from home, and a Google Drive's, which answers.
//  The player's games are in both; the sheet's game too, its newer build on
//  the NAS: Cartouche offers the Drive's copy, which it can reach
//  (CartoucheGameCopies.swift). Or (-GalleryWork folder-gone) a folder of
//  Files picked once, the games folder, which iOS no longer opens, and the
//  NAS's after it: Cartouche asks about it once, over the console
//  (CartoucheGoneFolderQuestion.swift); the same (folder-gone-both) of one
//  that holds the games and the saves, as after Cartouche was installed
//  again, or (saves-folder-gone) of the saves folder alone. Or
//  (mac-folder-away) the player's Mac, which no longer finds its games
//  folder, on a NAS it lost. Made-up servers and accounts.
//

import Foundation

enum GalleryGamesFolders {
    static let nas = CartoucheStorageServer(id: UUID(uuidString: "6E617364-6761-4D65-A000-000000000001")!, kind: .smb, name: "NAS",
                                            host: "nas.local", username: "joueur", share: "Partage")
    static let drive = CartoucheStorageServer(id: UUID(uuidString: "64726976-6567-4D65-A000-000000000002")!, kind: .drive,
                                              name: "Google Drive", host: "joueur@example.com",
                                              username: "123456789012-cartouchegallery.apps.googleusercontent.com")

    /// The NAS's folder and the Drive's as the games folders, the NAS's
    /// saves folder, the NAS offline; OWNED's IPAs in both, and SHEET's,
    /// a game the player does not have yet, newer on the NAS.
    @MainActor
    static func prepare(owned: [CartoucheNxGame], sheet: CartoucheNxGame?) {
        let nasGames = CartoucheStoragePlace(server: nas.id, path: "Jeux")
        let driveGames = CartoucheStoragePlace(server: drive.id, path: "Jeux")
        CartoucheStorageSettings.shared.showForGallery([nas, drive], games: [nasGames, driveGames],
                                                       saves: CartoucheStoragePlace(server: nas.id, path: "Sauvegardes"))
        CartoucheStorageReach.shared.showOfflineForGallery([nas.id])
        let built = Date().addingTimeInterval(-9 * 3_600)
        var stored: [CartoucheStoredGame] = []
        for game in owned {
            for place in [nasGames, driveGames] {
                stored.append(copy(of: game, in: place, version: "1.0.0", built: built))
            }
        }
        if let sheet {
            // Built again last night, copied to the NAS only so far.
            stored.append(copy(of: sheet, in: nasGames, version: "1.1.0", built: Date().addingTimeInterval(-5 * 3_600)))
            stored.append(copy(of: sheet, in: driveGames, version: "1.0.0", built: Date().addingTimeInterval(-3 * 86_400)))
        }
        CartoucheStoredGames.shared.showForGallery(stored, server: nas.name)
    }

    /// A folder of Files picked once, with no bookmark that iOS could
    /// follow.
    static let files = CartoucheStorageServer(id: UUID(uuidString: "66696C65-7367-4D65-A000-000000000003")!, kind: .folder,
                                              name: "Jeux Switch")

    /// The folder of Files as the games folder, gone, and the NAS's after
    /// it, with OWNED's IPAs: Cartouche found it gone, as each start of a
    /// copy the player left it in does (CartoucheStoredGames), with the
    /// report of what it found.
    @MainActor
    static func prepareGone(owned: [CartoucheNxGame]) {
        let filesGames = CartoucheStoragePlace(server: files.id, path: "")
        let nasGames = CartoucheStoragePlace(server: nas.id, path: "Jeux")
        CartoucheStorageSettings.shared.showForGallery([files, nas], games: [filesGames, nasGames],
                                                       saves: CartoucheStoragePlace(server: nas.id, path: "Sauvegardes"))
        let built = Date().addingTimeInterval(-9 * 3_600)
        CartoucheStoredGames.shared.showForGallery(owned.map { copy(of: $0, in: nasGames, version: "1.0.0", built: built) },
                                                   server: files.name)
        CartoucheStoredGames.shared.showGoneForGallery(filesGames, report: goneReport(.games, on: files))
    }

    /// A folder of Files with the games and the saves, each in a folder of
    /// its own, gone, as after Cartouche was installed again: found so by
    /// the reading of the games and by a sync of the saves.
    @MainActor
    static func prepareBothGone() {
        let both = CartoucheStorageServer(id: files.id, kind: .folder, name: "Cartouche")
        let games = CartoucheStoragePlace(server: both.id, path: "Jeux")
        let saves = CartoucheStoragePlace(server: both.id, path: "Sauvegardes")
        CartoucheStorageSettings.shared.showForGallery([both], games: [games], saves: saves)
        CartoucheStoredGames.shared.showForGallery([], server: both.name)
        CartoucheStoredGames.shared.showGoneForGallery(games, report: goneReport(.games, on: both))
        CartoucheSaveBackups.shared.showGoneForGallery(saves, report: goneReport(.saves, on: both))
    }

    /// The saves folder alone in a folder of Files, gone, the games on the
    /// NAS, with OWNED's IPAs: found so by a sync of the saves.
    @MainActor
    static func prepareSavesGone(owned: [CartoucheNxGame]) {
        let mine = CartoucheStorageServer(id: files.id, kind: .folder, name: "Sauvegardes Switch")
        let nasGames = CartoucheStoragePlace(server: nas.id, path: "Jeux")
        let saves = CartoucheStoragePlace(server: mine.id, path: "")
        CartoucheStorageSettings.shared.showForGallery([nas, mine], games: [nasGames], saves: saves)
        let built = Date().addingTimeInterval(-9 * 3_600)
        CartoucheStoredGames.shared.showForGallery(owned.map { copy(of: $0, in: nasGames, version: "1.0.0", built: built) },
                                                   server: nas.name)
        CartoucheSaveBackups.shared.showGoneForGallery(saves, report: goneReport(.saves, on: mine))
    }

    /// The games folder of MAC, the player's, on a NAS it lost, as its
    /// answer to the last reading said: the Storage page says what to do.
    @MainActor
    static func showAway(on mac: CartoucheStorageServer) {
        let folder = CartoucheBridge.gamesFolder
        let away = CartoucheMacStorage.explained(CartoucheBridgeError(.notFound, folder), mac: mac.name, path: folder)
        let report = CartoucheReports.make(.storage, CartoucheText.storageGamesFailed, message: away.localizedDescription, error: away,
                                           step: "Listing " + CartoucheReports.place(.games, on: mac), stage: "gamesFolder",
                                           inBackground: true, telling: false)
        CartoucheStoredGames.shared.showGoneForGallery(CartoucheStoragePlace(server: mac.id, path: folder), report: report)
    }

    /// The report of ROLE's folder found gone on SERVER, as Cartouche makes
    /// it.
    @MainActor
    private static func goneReport(_ role: CartoucheStorageRole, on server: CartoucheStorageServer) -> CartoucheReport {
        let gone = CartoucheStorageError(.folderGone, CartoucheText.storageFolderGone)
        let isGames = role == .games
        let step = isGames ? "Connecting to " : "Syncing the saves with "
        return CartoucheReports.make(isGames ? .storage : .saves,
                                     isGames ? CartoucheText.storageGamesFailed : CartoucheText.savesCopyFailed,
                                     message: gone.localizedDescription, error: gone,
                                     step: step + CartoucheReports.place(role, on: server),
                                     stage: isGames ? "gamesFolder" : "savesSync", inBackground: true, telling: false)
    }

    private static func copy(of game: CartoucheNxGame, in place: CartoucheStoragePlace, version: String,
                             built: Date) -> CartoucheStoredGame {
        CartoucheStoredGame(
            path: "\(place.path)/\(game.name) [\(game.titleId)].ipa", size: 21_474_836_480, modified: built,
            bundleId: "org.nxnative." + game.titleId.lowercased(), displayName: game.name, version: version,
            build: CartoucheGameBuild(version: version, commit: version == "1.0.0" ? "7bddb8c1e2f3" : "9c1d0e7a4b52",
                                      chain: "adec7d81d970", builtAt: built.addingTimeInterval(-120)),
            titleId: game.titleId, isGame: true, server: place.server, folder: place.path)
    }
}
