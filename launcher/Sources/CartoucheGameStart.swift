//
//  CartoucheGameStart.swift
//  Cartouche
//
//  What Cartouche puts in a game's data folder before it starts, behind
//  the console or in Cartouche's place (CartoucheGameActions.swift, which
//  calls prepareStart): nxnative's switch for its settings screen, the file
//  of its session events, the mods, the cheats and the amiibo of its
//  sheet, its language, what gives it its motion, other apps' sound, the
//  stretch of its picture, the pause for its controller and its Home button
//  in Cartouche's place, nxnative's texts, the player's console files, its
//  sending of its shader list and the newest list of nxnative's
//  (CartoucheGamePrewarm.swift); and the data folder it starts with, and its
//  home as LiveContainer sets it.
//  Before it all, the room on the disk of a game whose memory nxnative
//  keeps in files (checkRoom, docs/decisions/232.md). Apart from the game
//  actions, which grow no longer (decision 198).
//

import Foundation
import UIKit

extension CartoucheGameActions {
    /// nxnative's switch for its settings screen, in the data folder the
    /// game starts with, the file of its session events, the mods the
    /// player turned on in its sheet, the cheats ticked there and the
    /// amiibo chosen there, the game's language, what gives it its motion,
    /// other apps' sound, the stretch of its picture, the pause for its
    /// controller and its Home button in Cartouche's place, nxnative's texts
    /// in Cartouche's language, its sending of the game's shader list, as
    /// the measurements switch says, the player's console files, and the
    /// newest list of the pipelines it prepares before its first image,
    /// waited for a few seconds at most.
    static func prepareStart(of app: LCAppModel, showingSettings: Bool) async throws {
        let container = dataFolder(of: app)
        // Only an nxnative game reads it.
        guard let bundle = app.appInfo.bundlePath(),
              FileManager.default.fileExists(atPath: (bundle as NSString).appendingPathComponent("dm")),
              let container else { return }
        // Asked for while the rest is prepared (CartouchePrewarmList).
        let prewarmList = askPrewarmList(of: app, container: container)
        try CartoucheStartSwitch.write(showingSettings: showingSettings, home: container.containerURL)
        // The file nxnative tells how the game started and ended in, which
        // its measurements read (CartoucheSessionEvents): without it, they
        // read its log alone, and the game starts all the same.
        try? CartoucheSessionEvents.prepareStart(home: container.containerURL)
        // In their order, by the paths the game sees, its home as
        // LiveContainer sets it: Cartouche's folders may have moved since
        // the last start, as after Cartouche was installed again.
        let documents = container.containerURL.appendingPathComponent("Documents", isDirectory: true)
        let gameDocuments = guestHome(of: container).appendingPathComponent("Documents", isDirectory: true)
        let taken = try CartoucheMods.prepareStart(documents: documents, gameDocuments: gameDocuments)
        if taken > 0 {
            CartoucheReports.note(app.displayName + ": starts with " + String(taken) + (taken == 1 ? " mod" : " mods"))
        }
        // The cheats ticked in its sheet, for the build installed: those
        // that write the game's code stay off, as nxnative turns them off on
        // an iPhone.
        let cheats = try CartoucheCheats.prepareStart(
            documents: documents, gameDocuments: gameDocuments,
            module: CartoucheCheats.module(ofBundle: URL(fileURLWithPath: bundle, isDirectory: true)), refusesCode: true)
        if cheats > 0 {
            CartoucheReports.note(app.displayName + ": starts with " + String(cheats) + (cheats == 1 ? " cheat" : " cheats"))
        }
        // The amiibo chosen in its sheet, one of the player's, copied where
        // the game reads it and on its reader as it starts (CartoucheAmiibo).
        if try CartoucheAmiibo.prepareStart(store: CartoucheAmiibo.store, documents: documents, gameDocuments: gameDocuments) != nil {
            CartoucheReports.note(app.displayName + ": starts with an amiibo on the reader")
        }
        chooseLanguage(of: app, bundle: URL(fileURLWithPath: bundle, isDirectory: true), container: container)
        chooseMotion(of: app, bundle: URL(fileURLWithPath: bundle, isDirectory: true), container: container)
        keepOtherAudio(of: app, container: container)
        stretchPicture(of: app, container: container)
        pauseForController(of: app, container: container)
        giveHomeButton(of: app, container: container)
        giveTexts(of: app, container: container)
        giveConsoleFiles(of: app, container: container)
        followMeasures(of: app, container: container)
        if let prewarmList { await CartouchePrewarmList.wait(for: prewarmList, upTo: CartouchePrewarmList.wait) }
    }

    /// The player's console files, the Miis' heads and their Miis, which
    /// Cartouche keeps (CartoucheConsoleFilesView), in the game's own
    /// system folder, Documents/system, which nxnative's app reads on an
    /// iPhone (DM_SYSTEM_DIR): copied again only when they changed since
    /// its last start. Files that cannot be copied leave the game as
    /// nxnative starts it without them: the game starts all the same.
    private static func giveConsoleFiles(of app: LCAppModel, container: LCContainer) {
        let folder = container.containerURL.appendingPathComponent("Documents", isDirectory: true)
            .appendingPathComponent(CartoucheConsoleFiles.gameFolder, isDirectory: true)
        do {
            if case .placed(let parts) = try CartoucheConsoleFiles.place(from: CartoucheConsoleFilesPlace.store, into: folder) {
                CartoucheReports.note(app.displayName + ": "
                    + (parts.isEmpty ? "the console's files taken out" : "starts with " + parts.map(\.note).joined(separator: ", ")))
            }
        } catch {
            CartoucheReports.note(app.displayName + ": the console's files not given, they could not be copied: "
                + error.localizedDescription)
        }
    }

    /// Whether the games may send what leaves the iPhone with them: the
    /// player's switch, System › Game measurements. Without measurements
    /// (before iOS 17), nothing goes.
    static var measuresOn: Bool {
        guard #available(iOS 17.0, *) else { return false }
        return CartoucheTelemetry.shared.isOn
    }

    /// Makes each installed game's own sending of its shader list follow
    /// the measurements switch, which the player just turned: a game paused
    /// behind the console sends as it comes to the front again
    /// (CartouchePrewarmUpload).
    func followMeasures() {
        for app in DataManager.shared.model.apps {
            guard let container = app.uiSelectedContainer ?? app.uiContainers.first else { continue }
            Self.followMeasures(of: app, container: container)
        }
    }

    /// nxnative's sending of the list of the shaders the game prepared,
    /// pso_user.tsv, to nxnative's inbox, as the measurements switch says
    /// (CartouchePrewarmUpload): in the game's preferences, where nxnative
    /// reads it. Only an nxnative game has it; preferences that cannot be
    /// opened leave it as it is.
    private static func followMeasures(of app: LCAppModel, container: LCContainer) {
        guard let bundle = app.appInfo.bundlePath(),
              FileManager.default.fileExists(atPath: (bundle as NSString).appendingPathComponent("dm")),
              let domain = app.appInfo.bundleIdentifier(),
              let choices = CartoucheGamePreferences(domain: domain, home: guestHome(of: container)) else { return }
        switch CartouchePrewarmUpload.follow(allowed: measuresOn, in: choices) {
        case .none: break
        case .turnedOff: CartoucheReports.note(app.displayName + ": nxnative's sending of its shader list turned off, as the measurements are")
        case .givenBack: CartoucheReports.note(app.displayName + ": nxnative's sending of its shader list given back, the measurements on again")
        }
    }

    /// nxnative's prompt that waits for more players and its menu over the
    /// game, in the language Cartouche speaks, the Mac's words
    /// (CartoucheGameTexts): Cartouche's code in the game's process puts
    /// them in its environment, from its data folder. A file that cannot be
    /// written leaves them in nxnative's English: the game starts all the
    /// same.
    private static func giveTexts(of app: LCAppModel, container: LCContainer) {
        let language = CartoucheGameTexts.language(of: CartoucheText.bundle.preferredLocalizations.first)
        do {
            let given = try CartoucheGameTexts.write(game: app.displayName, language: language, home: container.containerURL)
            if !given.isEmpty {
                CartoucheReports.note(app.displayName + ": nxnative's texts in " + language + " (" + given.joined(separator: ", ") + ")")
            }
        } catch {
            CartoucheReports.note(app.displayName + ": nxnative's texts left in English, their file could not be written: "
                + error.localizedDescription)
        }
    }

    /// Whether the game lets other apps' sound play on, as the player
    /// chose on the System page: Cartouche's code in the game's process
    /// reads it in its data folder (CartoucheOtherAudio.swift). A file that
    /// cannot be written leaves the game's sound as nxnative sets it: the
    /// game starts all the same.
    private static func keepOtherAudio(of app: LCAppModel, container: LCContainer) {
        let keeps = CartoucheOtherAudioSetting.shared.keeps
        do {
            try CartoucheOtherAudio.write(keeping: keeps, home: container.containerURL)
            if keeps { CartoucheReports.note(app.displayName + ": starts with other apps' sound kept") }
        } catch {
            CartoucheReports.note(app.displayName + ": other apps' sound not kept, its file could not be written: "
                + error.localizedDescription)
        }
    }

    /// Whether the game's picture fills the screen in landscape, stretched,
    /// as the player chose in the game's settings, which its preferences
    /// keep: Cartouche's code in the game's process reads it in its data
    /// folder (CartoucheStretchedPicture.swift). Preferences that cannot be
    /// opened, or a file that cannot be written, leave the picture as
    /// nxnative fits it: the game starts all the same.
    private static func stretchPicture(of app: LCAppModel, container: LCContainer) {
        let stretching = app.appInfo.bundleIdentifier()
            .flatMap { CartoucheGamePreferences(domain: $0, home: guestHome(of: container)) }
            .map { CartoucheStretchedPicture.isChosen(in: $0) } ?? false
        do {
            try CartoucheStretchedPicture.write(stretching: stretching, home: container.containerURL)
            if stretching { CartoucheReports.note(app.displayName + ": starts with its picture stretched to the screen in landscape") }
        } catch {
            CartoucheReports.note(app.displayName + ": its picture not stretched, its file could not be written: "
                + error.localizedDescription)
        }
    }

    /// Whether the game pauses as its last controller disconnects, as the
    /// player chose on the System page, with the words of Cartouche's
    /// screen over it, in Cartouche's language: Cartouche's code in the
    /// game's process reads them in its data folder, in Cartouche's place
    /// (CartoucheControllerPauseInPlace, docs/decisions/207.md). A file
    /// that cannot be written leaves the game pausing with the screen's
    /// English words: the game starts all the same.
    private static func pauseForController(of app: LCAppModel, container: LCContainer) {
        do {
            try CartoucheControllerPauseInPlace.write(pauses: CartoucheControllerLoss.isOn(), game: app.displayName,
                                                       message: CartoucheText.pausedForController,
                                                       resume: CartoucheText.resume, home: container.containerURL)
        } catch {
            CartoucheReports.note(app.displayName
                + ": the pause for the controller in Cartouche's place left in English, its file could not be written: "
                + error.localizedDescription)
        }
    }

    /// The words of the game's Home button in Cartouche's place, and of the
    /// screen it pauses the game under, in Cartouche's language: Cartouche's
    /// code in the game's process reads them in its data folder
    /// (CartoucheHomeInPlace, docs/decisions/247.md); how to bring the
    /// button back once it has faded away is among them until the player
    /// was told. A file that cannot be written leaves the button with its
    /// English words: the game starts all the same.
    private static func giveHomeButton(of app: LCAppModel, container: LCContainer) {
        let told = UserDefaults.standard.bool(forKey: CartoucheHomeInPlace.fadesToldKey)
        do {
            try CartoucheHomeInPlace.write(game: app.displayName, words: .init(
                back: CartoucheText.backToCartouche, message: CartoucheText.pausedInPlace, resume: CartoucheText.resume,
                leaving: CartoucheText.openingCartouche, saving: CartoucheText.gameSaves, sticks: CartoucheText.sticksHoldHint,
                fades: told ? nil : CartoucheText.homeFadesHint), home: container.containerURL)
        } catch {
            CartoucheReports.note(app.displayName
                + ": its Home button in Cartouche's place left in English, its file could not be written: "
                + error.localizedDescription)
        }
    }

    /// The language the game starts in: the first of the iPhone's that the
    /// game has, unless the player chose one (CartoucheGameLanguage), saved
    /// where nxnative keeps the player's choice, so that its screen shows
    /// it too. A game of one language has nothing to choose.
    private static func chooseLanguage(of app: LCAppModel, bundle: URL, container: LCContainer) {
        guard let row = CartoucheGameSetting.rows(inBundle: bundle, home: container.containerURL)?
                .first(where: { $0.env == CartoucheGameLanguage.variable }),
              row.kind == "choice",
              CartoucheGameSetting.fixedValues(home: container.containerURL, bundle: bundle)[row.env] == nil,
              let domain = app.appInfo.bundleIdentifier(),
              let choices = CartoucheGamePreferences(domain: domain, home: guestHome(of: container)) else { return }
        let preferred = Locale.preferredLanguages
        let offered = row.optionValues
        let record = CartoucheGameLanguage.beforeStart(choices.languageRecord, preferred: preferred, offered: offered,
                                                      gameDefault: row.def)
        choices.keepLanguage(record)
        let language = CartoucheGameLanguage.language(of: record, offered: offered, gameDefault: row.def)
        let source: String
        if record.source == .player {
            source = "the player's choice"
        } else if CartoucheGameLanguage.best(for: preferred, among: offered) == nil {
            source = "its own, as it has none of the iPhone's"
        } else {
            source = "the iPhone's"
        }
        // A game nxnative found no list of languages for: those its files
        // list (CartoucheGameFileLanguages).
        let listed = row.fromGameFiles ? "; its languages, as its files list them: " + offered.joined(separator: " ") : ""
        CartoucheReports.note(app.displayName + ": starts in " + language + ", " + source + listed)
    }

    /// What gives the game its motion, as the player chose in the game's
    /// settings, which its preferences keep: written in its env.txt, where
    /// nxnative reads it (CartoucheMotion.swift). Preferences that cannot be
    /// opened, or a file that cannot be written, leave the game the motion
    /// of its last start: it starts all the same.
    private static func chooseMotion(of app: LCAppModel, bundle: URL, container: LCContainer) {
        guard let domain = app.appInfo.bundleIdentifier(),
              let choices = CartoucheGamePreferences(domain: domain, home: guestHome(of: container)) else { return }
        let documents = container.containerURL.appendingPathComponent("Documents", isDirectory: true)
        let motion = CartoucheMotion.starting(choices: choices, documents: documents, bundle: bundle, on: .iPhone)
        do {
            try motion.write(documents: documents, on: .iPhone)
            if motion != .automatic { CartoucheReports.note(app.displayName + ": starts with its motion from: " + motion.rawValue) }
        } catch {
            CartoucheReports.note(app.displayName + ": its motion left as it was, its env.txt could not be written: "
                + error.localizedDescription)
        }
    }

    /// nxnative's Rotation the game starts with behind the console, where
    /// Cartouche turns its screen (CartoucheGameRotation.starting): its env
    /// files', else the player's choice in its preferences, else its
    /// settings list's default; nil for a game built before nxnative had
    /// it.
    static func rotation(of app: LCAppModel, container: LCContainer) -> CartoucheGameRotation? {
        guard let path = app.appInfo.bundlePath() else { return nil }
        let bundle = URL(fileURLWithPath: path, isDirectory: true)
        guard let rows = CartoucheGameSetting.rows(inBundle: bundle) else { return nil }
        let chosen = app.appInfo.bundleIdentifier()
            .flatMap { CartoucheGamePreferences(domain: $0, home: guestHome(of: container)) }?
            .string(forKey: CartoucheGameRotation.savedKey)
        return CartoucheGameRotation.starting(rows: rows, fixed: CartoucheGameSetting.fixedValues(home: container.containerURL, bundle: bundle),
                                              chosen: chosen)
    }

    /// The data folder runApp starts the game with, made as runApp makes it
    /// on a first start.
    static func dataFolder(of app: LCAppModel) -> LCContainer? {
        if app.uiContainers.isEmpty, let bundleId = app.appInfo.bundleIdentifier() {
            let name = NSUUID().uuidString
            let container = LCContainer(folderName: name, name: name, isShared: app.uiIsShared)
            app.uiContainers.append(container)
            if app.uiSelectedContainer == nil {
                app.uiSelectedContainer = container
            }
            app.appInfo.containers = app.uiContainers
            container.makeLCContainerInfoPlist(appIdentifier: bundleId,
                                               keychainGroupId: Int.random(in: 0..<SharedModel.keychainAccessGroupCount))
            app.appInfo.dataUUID = name
            app.uiDefaultDataFolder = name
        }
        return app.uiSelectedContainer ?? app.uiContainers.first
    }

    /// The game's home, letter for letter as LiveContainer sets HOME for it
    /// (LCBootstrap.m), so that its preferences are the ones cfprefsd hands
    /// the game.
    static func guestHome(of container: LCContainer) -> URL {
        if container.storageBookMark == nil, !container.isShared, let home = getenv("LC_HOME_PATH") {
            return URL(fileURLWithPath: String(cString: home) + "/Documents/Data/Application/" + container.folderName,
                       isDirectory: true)
        }
        return container.containerURL
    }

    // MARK: Room on the disk

    /// Before the game starts: true when Cartouche warns instead that it
    /// may close for lack of space. nxnative keeps the memory of a game
    /// that does not fit under the memory limit in files, which take up to
    /// its pool on the disk as it plays, and stops it once the room left
    /// there falls under its minimum, whatever iOS counts as available,
    /// since iOS frees what it could purge only once it runs short itself
    /// (CartoucheGameRoom, docs/decisions/169.md). Its log of the last
    /// start says whether it did and how large the pool is; it is checked
    /// against what is free now. Short, Cartouche has iOS free what it
    /// holds for later first, with a margin for what goes while the game
    /// plays, then, still short, warns, once a game since Cartouche opened:
    /// the next start goes ahead without trying again, so that the player
    /// may play all the same, and later ones try again without a warning
    /// (docs/decisions/232.md). With what the game may need and little
    /// more, Cartouche has iOS free the margin too, and the game starts
    /// whatever comes of it (docs/decisions/272.md).
    func checkRoom(of app: LCAppModel, showingSettings: Bool) async -> Bool {
        guard let bundleId = app.appInfo.bundleIdentifier(), let container = Self.dataFolder(of: app) else { return false }
        let log = container.containerURL.appendingPathComponent("Documents/log.txt")
        let warnedJustNow = roomAnyway.remove(bundleId) != nil
        guard let room = await Self.roomLacking(ofLog: log) else { return false }
        let needed = room.files.neededBytes
        let short = CartoucheGameRoom.isShort(room.free, for: room.files)
        // The room came since the warning: the player waited enough.
        guard short || !warnedJustNow else { return false }
        let making: CartoucheGameRoom.Making
        if warnedJustNow {
            making = CartoucheGameRoom.Making(made: .skipped, freeBefore: room.free, freeAfter: room.free, seconds: 0)
        } else {
            making = await Self.makeRoom(needed: needed, available: room.available, free: room.free)
        }
        let warn = short && making.made != .enough && roomWarned[bundleId] == nil
        Self.noteRoom(of: app, needed: needed, free: room.free, available: room.available, making: making,
                      short: short, warned: warn)
        guard warn else { return false }
        roomWarned[bundleId] = showingSettings
        roomAnyway.insert(bundleId)
        let free = making.made == .failed ? room.free : making.freeAfter
        let available = CartoucheGameRoom.countsPurgeable(free: free, available: room.available)
            ? room.available.map(CartoucheText.storageAmount(bytes:)) : nil
        notice = CartoucheGameNotice(title: CartoucheText.startSpaceTitle(app.displayName),
                                     message: CartoucheText.startSpace(needed: CartoucheText.storageAmount(bytes: needed),
                                                                       free: CartoucheText.storageAmount(bytes: free),
                                                                       available: available),
                                     playAnyway: bundleId)
        return true
    }

    /// The room the log at URL says the game's memory may take, when what
    /// is free now, without what iOS could purge, is short of it, or covers
    /// it with little more; with what iOS counts as available, off the main
    /// thread: it takes iOS a moment, which a start with room to spare does
    /// not wait for.
    nonisolated private static func roomLacking(ofLog url: URL)
        async -> (files: CartoucheGameRoom.Files, free: Int64, available: Int64?)? {
        guard let files = CartoucheGameRoom.files(ofLog: url),
              let free = CartoucheFreeSpace.available(at: LCPath.docPath),
              free < files.neededBytes + CartoucheGameRoom.Pace().margin else { return nil }
        let available = CartoucheFreeSpace.forImportantUsage(at: LCPath.docPath)
        guard CartoucheGameRoom.isShort(free, for: files)
            || CartoucheGameRoom.isTight(free, needed: files.neededBytes, available: available) else { return nil }
        return (files, free, available)
    }

    /// Has iOS free what it holds for later before the game starts
    /// (CartoucheGameRoom.makeRoom), with files in Cartouche's temporary
    /// folder, on the disk of the games' data, off the main thread: given
    /// up as soon as the player leaves Cartouche. FREE, what was found
    /// free, stands when Cartouche cannot make its files.
    nonisolated private static func makeRoom(needed: Int64, available: Int64?,
                                             free: Int64) async -> CartoucheGameRoom.Making {
        guard let disk = CartoucheGameRoom.RoomFiles(in: FileManager.default.temporaryDirectory) else {
            return CartoucheGameRoom.Making(made: .failed, freeBefore: free, freeAfter: free, seconds: 0)
        }
        return await CartoucheGameRoom.makeRoom(
            needed: needed, available: available, on: disk,
            pause: { try? await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
            stop: { await MainActor.run { UIApplication.shared.applicationState == .background } })
    }

    /// The journal's line and the measurements' event of a start found
    /// SHORT of space (game.roomShort), what making room did, and whether
    /// Cartouche warned the player or the game starts all the same; or of
    /// one with little more than the game may need (game.roomTight).
    private static func noteRoom(of app: LCAppModel, needed: Int64, free: Int64, available: Int64?,
                                 making: CartoucheGameRoom.Making, short: Bool, warned: Bool) {
        let anyway = short && !warned && making.made != .enough
        let amount = CartoucheText.storageAmount(bytes:)
        var line = app.displayName + (short ? ": short of space" : ": little space to spare") + ", needing up to " + amount(needed)
            + " for its memory in files, with " + amount(free) + " free"
        switch making.made {
        case .enough, .short:
            line += "; iOS freed " + amount(making.freed) + " in " + String(format: "%.1f", making.seconds) + " s"
        case .nothing: line += "; iOS counted nothing it could purge"
        case .failed: line += "; Cartouche could not make room"
        case .skipped: line += "; the start right after the warning"
        }
        CartoucheReports.note(line + (warned ? ": may close for lack of space" : anyway ? ": starts all the same" : ": starts"))
        guard #available(iOS 17.0, *) else { return }
        let catalog = CartoucheCatalog.shared
        let game = catalog.gameTitle(of: app).flatMap { $0.isEmpty ? catalog.titleId(matchingName: app.displayName) : $0 }
        let fields = short
            ? CartoucheGameRoom.fields(needed: needed, free: free, available: available, making: making,
                                       warned: warned, anyway: anyway)
            : CartoucheGameRoom.fields(needed: needed, free: free, available: available, making: making)
        CartoucheTelemetry.shared.event(short ? CartoucheGameRoom.event : CartoucheGameRoom.tightEvent, game: game, fields: fields)
    }

    /// The player read that the game may close for lack of space, and
    /// starts it all the same.
    func playAnyway(_ bundleId: String) {
        notice = nil
        guard let app = DataManager.shared.model.apps.first(where: { $0.appInfo.bundleIdentifier() == bundleId }) else { return }
        play(app, showingSettings: roomWarned[bundleId] ?? false)
    }
}
