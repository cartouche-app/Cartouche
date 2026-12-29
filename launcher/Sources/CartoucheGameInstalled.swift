//
//  CartoucheGameInstalled.swift
//  Cartouche
//
//  What Cartouche finds of an installed game, its saves, its logs, its
//  album, its folders for its size and play time, its settings page, its
//  uninstall, and that the player deleted it in Files: steps of the game
//  actions (CartoucheGameActions.swift), in a file of their own, as a file
//  over 1,400 lines grows no longer (decision 198).
//

import Foundation

extension CartoucheGameActions {
    // MARK: Saves

    /// Where the game keeps its saves: the Documents of the data folder it
    /// starts with, and the game's version, which each copy of them names.
    /// Nil for an app that is not an nxnative game, or a game that has no
    /// data folder yet: one installed while no saves folder was chosen,
    /// which never started.
    func saves(of app: LCAppModel) -> CartoucheSaveTarget? {
        let catalog = CartoucheCatalog.shared
        guard let found = catalog.gameTitle(of: app), let bundleId = app.appInfo.bundleIdentifier(),
              let container = app.uiSelectedContainer ?? app.uiContainers.first else { return nil }
        let titleId = found.isEmpty ? catalog.titleId(matchingName: app.displayName) : found
        return CartoucheSaveTarget(key: bundleId + "|" + container.folderName, name: app.displayName, titleId: titleId,
                                   documents: container.containerURL.appendingPathComponent("Documents", isDirectory: true),
                                   gameVersion: CartoucheInstalledBuilds.installedBuild(of: app).version)
    }

    /// Where the game keeps its saves, its data folder made now if it never
    /// started, as on its first start: for a save the player brings from
    /// their Switch before then (CartoucheSwitchSaveView). Nil for an app
    /// that is not an nxnative game.
    func savesToImport(of app: LCAppModel) -> CartoucheSaveTarget? {
        guard CartoucheCatalog.shared.gameTitle(of: app) != nil else { return nil }
        _ = Self.dataFolder(of: app)
        return saves(of: app)
    }

    /// Where an nxnative game writes its logs, in the data folder it plays
    /// with, for Share the log on its sheet (CartoucheGameLogView); nil for
    /// any other app, or a game that has no data folder yet.
    func logs(of app: LCAppModel) -> CartoucheGameLogFolder? {
        let catalog = CartoucheCatalog.shared
        guard let found = catalog.gameTitle(of: app),
              let container = app.uiSelectedContainer ?? app.uiContainers.first else { return nil }
        let titleId = found.isEmpty ? catalog.titleId(matchingName: app.displayName) : found
        let build = CartoucheInstalledBuilds.shared.record(of: app) ?? CartoucheInstalledBuilds.installedBuild(of: app)
        return CartoucheGameLogFolder(game: app.displayName, titleId: titleId, build: build,
                                      documents: container.containerURL.appendingPathComponent("Documents", isDirectory: true))
    }

    /// Where nxnative saves the pictures an nxnative game saves to its
    /// album: Documents/album of the data folder it plays with, made at
    /// the first one (CartoucheGameAlbum), for its sheet; nil for any other
    /// app, or a game that has no data folder yet.
    func album(of app: LCAppModel) -> URL? {
        guard CartoucheCatalog.shared.gameTitle(of: app) != nil,
              let container = app.uiSelectedContainer ?? app.uiContainers.first else { return nil }
        return container.containerURL.appendingPathComponent("Documents", isDirectory: true)
            .appendingPathComponent(CartoucheGameAlbum.folderName, isDirectory: true)
    }

    /// Sends the saves of the nxnative games among APPS that changed since
    /// they were last in step with the player's saves folder, if they chose
    /// one (CartoucheSaveBackups).
    func copySaves(of apps: [LCAppModel]) {
        let backups = CartoucheSaveBackups.shared
        guard backups.isOn, work == nil else { return }
        let targets = apps.compactMap { app in saves(of: app).map { (app: app, saves: $0) } }
        backups.waits.keep(Set(targets.map(\.saves.key)))
        // The game behind the console may be writing its saves: they go as
        // it makes them, from a copy made at one moment (watch), and what
        // did not go yet is tried again now.
        backups.retryPlaying()
        backups.copyChanged(targets.filter { $0.app !== running?.app }.map(\.saves))
    }

    /// Syncs the game's saves with the player's saves folder, if they chose
    /// one, the newest copy coming when it is the one to play: when the game
    /// is installed, as after Cartouche was installed again, and before it
    /// starts, as when another iPhone played it since; its mods and cheats
    /// with them, how far they came shown (CartoucheKits). The game gets its
    /// data folder for it. A server offline from here is left alone: the
    /// game plays with the saves it has. What did not go through shows.
    func fetchSaves(of app: LCAppModel) async {
        let backups = CartoucheSaveBackups.shared
        guard backups.isOn, CartoucheCatalog.shared.gameTitle(of: app) != nil,
              let location = CartoucheStorageSettings.shared.location(.saves),
              !CartoucheStorageReach.shared.isOffline(location.server.id) else { return }
        _ = Self.dataFolder(of: app)
        guard let target = saves(of: app) else { return }
        work?.syncSaves(with: location.server.name)
        await backups.sync(target) { done, total in
            Task { @MainActor [weak self] in self?.work?.kitsCome(done, of: total, from: location.server.name) }
        }
    }

    // MARK: Size and play time

    /// The game's bundle and its data folders in Cartouche, for its size and
    /// its play time (CartoucheGameStats): not the folders the player picked
    /// elsewhere, which LiveContainer's storage page leaves out too. Nil for
    /// an app that is not an nxnative game.
    func folders(of app: LCAppModel) -> CartoucheGameFolders? {
        guard let found = CartoucheCatalog.shared.gameTitle(of: app), let bundlePath = app.appInfo.bundlePath(),
              let bundleId = CartoucheGameStats.bundleId(of: app) else { return nil }
        var data: [String: URL] = [:]
        for container in app.uiContainers where container.storageBookMark == nil {
            data[container.folderName] = container.containerURL
        }
        return CartoucheGameFolders(bundleId: bundleId, titleId: found.isEmpty ? nil : found,
                                    bundle: URL(fileURLWithPath: bundlePath, isDirectory: true), data: data)
    }

    // MARK: Settings

    /// The game's settings page: the rows of its dm/launcher.json, and the
    /// choices in the game's own preferences, in the data folder it starts
    /// with (made now if the game never started).
    func settings(for app: LCAppModel, tileKey: String) -> CartoucheGameSettingsModel {
        let bundle = app.appInfo.bundlePath().map { URL(fileURLWithPath: $0, isDirectory: true) }
        let container = Self.dataFolder(of: app)
        var choices: CartoucheGameChoices?
        // The game's domain: LiveContainer gives the game its own bundle ID,
        // the original one when the game borrows LiveContainer's.
        if let container, let domain = app.appInfo.bundleIdentifier() {
            choices = CartoucheGamePreferences(domain: domain, home: Self.guestHome(of: container))
        }
        return CartoucheGameSettingsModel(
            name: app.displayName,
            tileKey: tileKey,
            settings: bundle.flatMap { CartoucheGameSetting.rows(inBundle: $0, home: container?.containerURL) } ?? [],
            fixed: bundle.map { CartoucheGameSetting.fixedValues(home: container?.containerURL, bundle: $0) } ?? [:],
            choices: choices)
    }

    /// Whether the player lets the game hear them, with nxnative's setting
    /// Microphone, among its choices in the data folder it plays with:
    /// Cartouche's place is where iOS lets it (CartoucheGamePlace.inPlace).
    func hearsPlayer(_ app: LCAppModel) -> Bool {
        let start = startChoices(of: app)
        return CartoucheGamePlace.hearsPlayer(choices: start.choices, fixed: start.fixed)
    }

    /// Whether the game starts looking for other players on the Wi-Fi, with
    /// nxnative's setting LAN play, read as Microphone is (CartoucheLanPlay).
    func looksForPlayers(_ app: LCAppModel) -> Bool {
        let start = startChoices(of: app)
        return CartoucheLanPlay.isOn(choices: start.choices, fixed: start.fixed)
    }

    /// What the game starts with, in the data folder it plays with: the
    /// player's CHOICES, nil before its first start, and what its env files
    /// set, FIXED, which nxnative keeps over them.
    private func startChoices(of app: LCAppModel) -> (choices: CartoucheGameChoices?, fixed: [String: String]) {
        let container = app.uiSelectedContainer ?? app.uiContainers.first
        let choices = container.flatMap { container in
            app.appInfo.bundleIdentifier().flatMap { CartoucheGamePreferences(domain: $0, home: Self.guestHome(of: container)) }
        }
        let fixed = app.appInfo.bundlePath().map {
            CartoucheGameSetting.fixedValues(home: container?.containerURL, bundle: URL(fileURLWithPath: $0, isDirectory: true))
        }
        return (choices, fixed ?? [:])
    }

    // MARK: Uninstall

    /// Removes the game. Its data folder stays, with the saves, unless
    /// erasingData: then it goes too, as LiveContainer deletes it. What the
    /// game makes again at each start goes either way.
    func uninstall(_ app: LCAppModel, erasingData: Bool) {
        guard work == nil, let bundlePath = app.appInfo.bundlePath() else { return }
        if app === running?.app {
            notice = CartoucheGameNotice(title: CartoucheText.uninstallFailed, message: CartoucheText.quitFirst(app.displayName))
            return
        }
        let model = DataManager.shared.model
        // Folders the player picked elsewhere are theirs: never deleted.
        let folders = app.uiContainers.filter { $0.storageBookMark == nil }.map { container in
            (name: container.folderName,
             url: (container.isShared ? LCPath.lcGroupDataPath : LCPath.dataPath).appendingPathComponent(container.folderName))
        }
        facts = [.init("Saves", erasingData ? "erased too" : "kept")]
        work = CartoucheGameWork(kind: .uninstalling, name: app.displayName, step: CartoucheText.uninstallStep, fraction: nil,
                                 stage: "removing")
        Task {
            do {
                try await Self.remove(bundlePath: bundlePath, folders: folders.map(\.url), erasingData: erasingData)
                model.apps.removeAll { $0 == app }
                model.hiddenApps.removeAll { $0 == app }
                if erasingData {
                    for folder in folders {
                        LCUtils.removeAppKeychain(dataUUID: folder.name)
                        model.appDataFolderNames.removeAll { $0 == folder.name }
                    }
                }
            } catch {
                fail(.uninstall, CartoucheText.uninstallFailed, error: error)
            }
            work = nil
        }
    }

    /// Off the main thread: a game's bundle holds gigabytes.
    nonisolated private static func remove(bundlePath: String, folders: [URL], erasingData: Bool) async throws {
        try removeIfThere(URL(fileURLWithPath: bundlePath, isDirectory: true))
        for folder in folders {
            if erasingData {
                try removeIfThere(folder)
            } else {
                // The guest's memory files and caches; Documents keeps the saves.
                for leftover in ["tmp", "Library/Caches", "Documents/temp"] {
                    try? FileManager.default.removeItem(at: folder.appendingPathComponent(leftover))
                }
            }
        }
    }

    /// What the player deleted in Files already is as good as removed: the
    /// rest of the game goes too, rather than an uninstall that says it
    /// failed.
    nonisolated private static func removeIfThere(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    // MARK: Deleted in Files

    /// Takes off the list the games whose app is no longer on the iPhone,
    /// as once the player deleted one in Files to make room: LiveContainer
    /// reads which are there as Cartouche opens, and never again. Their
    /// data folders stay, for their next install to take back (leftData).
    func forgetGamesGone() {
        // The one that plays behind the console stays until it ends.
        let playing = running?.app
        let isGone = { (app: LCAppModel) in app !== playing && !Self.isThere(app) }
        let model = DataManager.shared.model
        // Each change of the list draws the console again: none without one.
        if model.apps.contains(where: isGone) { model.apps.removeAll(where: isGone) }
        if model.hiddenApps.contains(where: isGone) { model.hiddenApps.removeAll(where: isGone) }
    }

    /// Whether APP is still on the iPhone, for Play. If not, it leaves the
    /// list and the player reads why it does not start, TITLE above:
    /// LiveContainer would sign what is not there, and blame a certificate
    /// that works.
    func isStillThere(_ app: LCAppModel, orElse title: String) -> Bool {
        if Self.isThere(app) { return true }
        fail(.start, title, message: CartoucheText.shortcutNotInstalled(app.displayName), cause: .fileMissing)
        forgetGamesGone()
        return false
    }

    private static func isThere(_ app: LCAppModel) -> Bool {
        guard let path = app.appInfo.bundlePath() else { return false }
        return FileManager.default.fileExists(atPath: path)
    }
}
