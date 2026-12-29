//
//  AppModelConsole.swift
//  Cartouche Builder
//
//  The games played on this Mac, as Cartouche's console shows them, and
//  what its buttons do (AppModel.swift): the games with an app here, those
//  the games folder keeps in one file (a NAS's), installed when played, and
//  the Mac apps another Mac sent to the iPhone's games folder; the saves
//  folder they play with; Play, Install, Quit, Remove from this Mac. Apart
//  from the app's model, which grows no longer (decision 198): what writes
//  its own state, its start, an install under way, the window's interface,
//  stays there.
//

import AppKit
import BuilderKit
import Combine
import CartoucheCore

extension AppModel {
    // MARK: Playing on this Mac

    /// The library's games that have an app on this Mac, as their
    /// Info.plist names them: their copies' folder is named after it. And
    /// the apps installed from the iPhone's games folder, another Mac's.
    func useMacApps() {
        var apps = (library?.games ?? []).compactMap { game -> MacGameApp? in
            guard let app = game.mac?.app, app.present else { return nil }
            let url = URL(fileURLWithPath: app.path)
            if sample { return MacGameApp(url: url, titleID: game.titleID, name: game.name) }
            return MacGameApp(url: url) ?? MacGameApp(url: url, titleID: game.titleID, name: game.name)
        }
        if sample {
            macGames.preview(apps: apps)
            return
        }
        let have = Set(apps.map { $0.titleID.uppercased() })
        apps += iPhoneGames.fetchedApps.filter { !have.contains($0.titleID) }
            .compactMap { MacGameApp(url: URL(fileURLWithPath: $0.app)) }
        macGames.use(apps: apps)
        showConsoleGames()
    }

    /// Cartouche's console shows the games with an app on this Mac, and
    /// those the games folder keeps in one file (a NAS's) and has not
    /// installed here, with Install, as the iPhone's console shows the IPAs
    /// of its games folder: in the app's words for where they are.
    func showConsoleGames() {
        guard !sample else { return }
        let games = library?.games ?? []
        var apps = games.compactMap { game -> URL? in
            guard let app = game.mac?.app, app.present else { return nil }
            return URL(fileURLWithPath: app.path)
        }
        // The apps installed from the iPhone's games folder, another Mac's.
        let built = Set(games.filter { $0.mac?.hasApp == true || $0.mac?.kept == true }.map { $0.titleID.uppercased() })
        apps += iPhoneGames.fetchedApps.filter { !built.contains($0.titleID) }.map { URL(fileURLWithPath: $0.app) }
        let kept = games.filter { game in
            guard let mac = game.mac else { return false }
            return mac.playable && !mac.hasApp
        }
        // The Mac apps another Mac sent there, of the games it has none of.
        let offers = iPhoneGames.offers.filter { !built.contains($0.titleID) }
        ConsoleLink.show(games: apps, kept: kept, offers: offers, keptIn: ConnectionGames.shownPlace(
            kept: kept.isEmpty ? nil : (gamesOnShare ? tr("common.nas", "the NAS") : tr("common.gamesFolder", "the games folder")),
            offers: offers.isEmpty ? nil : iPhoneGames.placeName(of: offers)))
        // The sessions of the games it shows, played since the app last
        // read them, from the Finder or the Dock too: the console reads the
        // logs of its games only.
        ConsoleLink.readSessions(playing: Set(macGames.playing.keys))
    }

    /// The saves folder of the bridge, or the one the player chose on the
    /// iPhone when it is on one of their connections, which the console
    /// reaches as the iPhone does (ConnectionSaves.swift); none when the
    /// player turned the Mac's saves off.
    func useMacSaves() {
        guard !sample else { return }
        let before = macGames.folder?.place
        defer {
            // A round in the folder now in use, when it is another.
            if macGames.folder?.place != before { Task { await macGames.round() } }
        }
        if !AppSettings.macSaves {
            macGames.use(saves: nil)
        } else if let told = AppSettings.toldFolders.saves, let id = told.connection,
                  let connection = ConsoleLink.currentConnection(id) {
            macGames.use(connection: ConsoleConnectionSaves(connection: connection, path: told.path, scratch: home.savesScratch))
        } else {
            macGames.use(saves: bridge.saves)
        }
    }

    /// CHANGE, made on the console's Storage page to the folders for the
    /// games or the saves, on one of the player's connections, as JSON from
    /// the console's copy of the type: kept as the folders chosen last,
    /// which the paired iPhones take the next time they give their
    /// connections (BridgeController.bridgeFolders), and used here at once.
    func changeFolders(_ change: Data) {
        guard !sample, let change = try? JSONDecoder().decode(CartoucheChosenFolders.Change.self, from: change) else { return }
        AppSettings.toldFolders = AppSettings.toldFolders.changing(change)
        useMacSaves()
        useIPhoneGames()
        bridge.objectWillChange.send()
    }

    func setMacSaves(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: AppSettings.macSavesKey)
        useMacSaves()
        objectWillChange.send()
    }

    /// Starts GAME on this Mac: its newest copy of saves first; straight
    /// into the game, or with nxnative's own settings window (SETTINGS).
    /// An app the games folder keeps in one file (a NAS's) is installed on
    /// this Mac first, or its copy here made again of a newer build; when
    /// that cannot be done, the copy already here plays, as it does at the
    /// next Play once the player stopped the newer one (stopInstall).
    func play(_ game: Game, settings: Bool = false) {
        guard !sample else { return }
        macGames.language = L10n.code
        Task {
            do {
                if let mac = game.mac, mac.needsInstall, !macGames.isPlaying(game.titleID),
                   !(mac.hasApp && stoppedInstall(of: game.titleID)) {
                    do {
                        try await installMac(game)
                    } catch {
                        guard mac.hasApp, !(error is CancellationError) else { throw error }
                        show(error, said: trf("appModel.couldNotBeUpdatedOn", "%@ could not be updated on this Mac (%@): the version already here starts.", "\(game.name)", "\(DiskSpace.words(for: error))"),
                             origin: "install")
                    }
                }
                try await macGames.play(game.titleID, settings: settings)
            } catch {
                show(error, origin: "play")
            }
        }
    }

    /// Whether GAME can be played on this Mac now: its app is here, or the
    /// games folder keeps it in one file, installed when played.
    func canPlay(_ game: Game) -> Bool {
        game.mac?.playable ?? false
    }

    /// The game page's buttons: installs GAME's app, saying what went wrong.
    func installOnThisMac(_ game: Game) {
        guard !sample else { return }
        Task {
            do {
                try await installMac(game)
            } catch {
                show(error, origin: "install")
            }
        }
    }

    /// Puts the game's Mac app in the Trash, never while the game runs from
    /// it, and builds the game no longer for this Mac (no longer at all,
    /// when it was built for this Mac alone): its saves stay on the Mac.
    /// This Mac's copy of an app the games folder keeps in one file (a
    /// NAS's) goes alone: the game stays built, its file where it is, and
    /// it is installed again the next time it is played.
    func removeMacApp(_ app: MacAppCopy) {
        guard !sample else { return }
        let url = URL(fileURLWithPath: app.path)
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleURL?.standardizedFileURL == url.standardizedFileURL }) {
            banner = Banner(kind: .error, text: trf("appModel.quitFirstItIsOpen", "Quit %@ first: it is open on this Mac.", "\(app.name)"))
            return
        }
        Task {
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            } catch {
                show(error, origin: "trash")
                return
            }
            telemetry.event("builder.cleaned", fields: ["what": .text(app.isInstalledCopy ? "mac_copy" : "mac_app"), "items": .count(1),
                                                        "freedMB": .number((Double(app.size) / 1_000_000).rounded())])
            if app.isInstalledCopy {
                banner = Banner(kind: .info, text: gamesOnShare
                    ? trf("appModel.isInTheTrashThe", "%@ is in the Trash. The NAS keeps its app: it is installed again when you play it.", "\(app.name)")
                    : trf("appModel.isInTheTrashThe2", "%@ is in the Trash. The games folder keeps its app: it is installed again when you play it.", "\(app.name)"))
                await loadStorage()
                await refreshLibrary(update: false)
                return
            }
            if let engine, config?.onMac(app.titleID) ?? app.on {
                do {
                    if config?.onIOS(app.titleID) ?? true {
                        _ = try await engine.platform(app.titleID, "mac", false)
                    } else {
                        try await engine.follow(app.titleID, false)
                    }
                } catch {
                    show(error, origin: "platform")
                }
            }
            banner = Banner(kind: .info, text: trf("appModel.isInTheTrash", "%@ is in the Trash.", "\(app.name)"))
            await loadConfig()
            await loadStorage()
            await refreshLibrary(update: false)
        }
    }

    /// The games folder is on a network share: the player's words call it
    /// the NAS.
    var gamesOnShare: Bool { library?.folders?.games?.isShare ?? false }

    // MARK: Cartouche's console

    /// The game whose app on this Mac is APP, as the console knows a game.
    private func game(ofApp app: URL) -> Game? {
        let path = app.standardizedFileURL.path
        return game(macGames.apps.values.first { $0.url.standardizedFileURL.path == path }?.titleID)
    }

    /// The console's Play, and the last button of its settings page:
    /// nxnative's settings window first.
    func play(app: URL, settings: Bool) {
        guard let game = self.game(ofApp: app) else { return }
        play(game, settings: settings)
    }

    /// The game whose app is APP lost its last controller in front
    /// (CartoucheControllerPause, in the console): it pauses, its app
    /// stopped, and the console comes in front of it, which says so. The
    /// console's Resume, a controller that connects again, or the game's
    /// app brought to the front, bring it back (MacGames.release).
    func pauseForController(app: URL) {
        guard !sample, let game = self.game(ofApp: app), macGames.isPlaying(game.titleID) else { return }
        macGames.hold(game.titleID)
        show(.console)
        showMainWindow()
    }

    /// The console's Quit, once the player said so, as the console asks on
    /// the iPhone.
    func askToQuit(app: URL) {
        guard !sample, let game = self.game(ofApp: app), macGames.isPlaying(game.titleID) else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = trf("appModel.quit", "Quit %@?", "\(game.name)")
        alert.informativeText = tr("appModel.progressSinceTheGameLast", "Progress since the game last saved will be lost.")
        alert.addButton(withTitle: tr("appModel.quitTheGame", "Quit the game")).hasDestructiveAction = true
        alert.addButton(withTitle: tr("common.cancel", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        macGames.quit(game.titleID)
    }

    /// The console's Remove from this Mac, once the player said so: the
    /// game's app goes to the Trash, and the game is built for this Mac no
    /// longer (removeMacApp); this Mac's copy of an app the games folder
    /// keeps in one file (a NAS's) goes alone, the game installed again the
    /// next time it is played.
    func askToRemove(app: URL) {
        guard !sample, let game = self.game(ofApp: app), let built = game.mac?.app else { return }
        let packed = game.mac?.packed ?? false
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = trf("appModel.removeFromThisMac", "Remove %@ from this Mac?", "\(game.name)")
        if !packed {
            alert.informativeText = tr("appModel.itsAppGoesToThe", "Its app goes to the Trash, and the builder no longer builds it for this Mac. Its saves stay on this Mac and in the saves folder.")
        } else if gamesOnShare {
            alert.informativeText = tr("appModel.itsAppGoesToThe2", "Its app goes to the Trash. The NAS keeps it: it is installed again when you play the game. Its saves stay on this Mac and in the saves folder.")
        } else {
            alert.informativeText = tr("appModel.itsAppGoesToThe3", "Its app goes to the Trash. The games folder keeps it: it is installed again when you play the game. Its saves stay on this Mac and in the saves folder.")
        }
        alert.addButton(withTitle: tr("common.moveToTheTrash", "Move to the Trash")).hasDestructiveAction = true
        alert.addButton(withTitle: tr("common.cancel", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        removeMacApp(MacAppCopy(path: built.path, titleID: game.titleID, name: game.name, size: built.size,
                                on: game.platforms?.mac ?? true, packed: packed))
    }

    /// The console's Install, on a game the games folder keeps in one file
    /// (a NAS's): installs it on this Mac, as the game page's button does.
    func install(titleID: String) {
        if let game = self.game(titleID), game.mac?.kept == true {
            installOnThisMac(game)
        } else if let offer = iPhoneGames.offer(titleID) {
            // Another Mac's, from the iPhone's games folder.
            guard !sample else { return }
            Task {
                do {
                    try await iPhoneGames.install(offer)
                } catch {
                    show(error, origin: "install")
                }
            }
        }
    }

    /// The games this Mac has an app of: built here, kept in the games
    /// folder or installed, or installed from the iPhone's games folder.
    func macTitleIDs() -> Set<String> {
        var found = Set((library?.games ?? []).filter { $0.mac?.hasApp == true || $0.mac?.kept == true }.map { $0.titleID.uppercased() })
        found.formUnion(iPhoneGames.fetchedApps.map(\.titleID))
        return found
    }

    /// The games folder chosen on the iPhone, when it is on one of the
    /// player's connections: the Builder sends its games there, and the
    /// console installs from there the Mac apps another Mac sent, as from
    /// the other games folders the iPhone reads.
    func useIPhoneGames() {
        guard !sample else { return }
        let told = AppSettings.toldFolders
        func folder(_ told: CartoucheChosenFolders.Folder?) -> IPhoneGames.Folder? {
            guard let told, let id = told.connection, let connection = ConsoleLink.currentConnection(id) else { return nil }
            return IPhoneGames.Folder(connection: connection, path: told.path)
        }
        // The other games folders the iPhone reads, for the Mac apps
        // another Mac sent there.
        iPhoneGames.use(folder(told.games), others: (told.otherGames ?? []).compactMap { folder($0) })
    }
}
