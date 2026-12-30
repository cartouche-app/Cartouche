//
//  ConsoleGallery.swift
//  Cartouche Builder
//
//  Cartouche's console in the gallery (Gallery.swift): its home with the
//  sheet of the game in focus beside it, every game, a game's settings page
//  in place of its sheet, its info over the console, and the whole sheet of
//  a game played on this Mac, with the pages its saves open, as the console
//  shows the games built for this Mac, and one a NAS keeps that is not
//  installed here, in the window as the app shows it (MainView). The games
//  are real ones nxnative builds, with their covers from IGDB as the
//  console shows them; their apps are the gallery's own, empty but for
//  their Info.plist and the list of settings nxnative gives a game on the
//  Mac, in a temporary folder, their play time and their sizes made up, as
//  are the saves of the sheet's game and their copies, the logs of its
//  last two sessions, and its album's pictures, landscapes drawn here,
//  never a game's; the NAS's file is only a name, and nothing of the
//  player's is read or kept: no data folder or log of nxnative's, no saves
//  folder, no game's preferences, no play time, no journal or report, no
//  question to Cartouche's server.
//  Like ConsoleWindow.swift, this file imports the console and not
//  CartoucheCore, whose names it shares.
//

import AppKit
import CartoucheConsole
import ImageIO

@MainActor
enum ConsoleGallery {
    /// The games built for this Mac: the console sorts them by name.
    static let games: [(name: String, titleID: String)] = [
        ("Donkey Kong Bananza", "040074A01BF12000"),
        ("Mario Kart World", "0400C3F00006E000"),
        ("The Legend of Zelda: Link's Awakening", "01006BB00C6F0000"),
    ]

    /// A game the NAS keeps, not installed on this Mac: first by name, in
    /// focus, with Install.
    static let kept = [
        CartoucheMacKeptGame(titleID: "01006F8002326000", name: "Animal Crossing: New Horizons",
                             file: "/Volumes/Jeux/Animal Crossing New Horizons [01006F8002326000].app.zip",
                             size: 7_340_032_000, built: Date().addingTimeInterval(-26 * 3_600)),
    ]

    /// The game whose whole sheet the gallery shows: played on this Mac, and
    /// the one of them testers wrote a sheet for (catalog/games), which says
    /// how it fits this Mac.
    static let sheetGame = "0400C3F00006E000"

    /// The time two of them were played on this Mac, and the space each
    /// takes here, its app and its data.
    static let playTimes = [
        "040074A01BF12000": CartouchePlayTime(seconds: 45_240, sessions: 23, firstPlayed: Date().addingTimeInterval(-9 * 86_400),
                                              lastPlayed: Date().addingTimeInterval(-86_400)),
        "0400C3F00006E000": CartouchePlayTime(seconds: 2_820, sessions: 2, firstPlayed: Date().addingTimeInterval(-4 * 3_600),
                                              lastPlayed: Date().addingTimeInterval(-3 * 3_600)),
    ]
    static let sizes: [String: (app: UInt64, data: UInt64)] = [
        "040074A01BF12000": (14_173_392_076, 48_234_496),
        "0400C3F00006E000": (21_474_836_480, 327_155_712),
        "01006BB00C6F0000": (3_113_851_290, 6_291_456),
    ]

    /// The settings nxnative lists for a game built for the Mac
    /// (dm/games/settings.tsv, its rows for the Mac at its commit b6652858
    /// of 11 December 2026, for a Switch 2 game drawn with NVN; the app's
    /// Contents/Resources/dm/launcher.json), with a game's defaults: one
    /// tested at 30 fps, which shows Frame generation (nxnative's 55d32282,
    /// 2 December 2026), and docked, which shows TV resolution. Its Game
    /// has Mute sound (b6652858, 11 December 2026) and the Mac's Pause
    /// when the game window loses focus (2a0dddc7, 5 December 2026), its
    /// Controls Buttons by letter (ba97cd07, 7
    /// December 2026), the Mac's Keyboard mode and Controllers in the
    /// background, and the sticks' dead zones (nxnative's 91e6b3da,
    /// fdeb84af and 06ae23e6, 4 December 2026).
    static func settings(of titleID: String, languages: Languages? = nil) -> String {
        let list = """
        {"schema": 1, "game": "\(titleID)", "settings": [
          {"env": "DM_FPS_TARGET", "kind": "choice", "section": "Game", "label": "Frame rate", "note": "", "default": "30",
           "level": "basic", "options": [["30", "30 fps"], ["60", "60 fps"]]},
          {"env": "DM_FRAMEGEN", "kind": "toggle", "section": "Game", "label": "Frame generation",
           "note": "Shows 60 frames a second while the game draws 30 by synthesizing a frame between each two presents. Less work and heat than 60 fps, with more input delay than real 60; fast motion can smear.",
           "default": "0", "needs": "DM_FPS_TARGET=30", "on": "1", "off": "0"},
          {"env": "DM_OPMODE", "kind": "choice", "section": "Game", "label": "Console mode", "note": "", "default": "1",
           "level": "basic", "options": [["1", "Docked"], ["0", "Handheld"]]},
          {"env": "DM_DISPLAY_RES", "kind": "choice", "section": "Game", "label": "TV resolution",
           "note": "Higher renders more pixels: slower and warmer.", "default": "auto", "needs": "DM_OPMODE=1",
           "options": [["auto", "Automatic"], ["720", "720p"], ["1080", "1080p"], ["1440", "1440p"], ["2160", "4K"]]},
          {"env": "DM_PRESENT_UPSCALE", "kind": "choice", "section": "Game", "label": "Upscaling",
           "note": "Uses more GPU time and can increase heat.", "default": "off", "options": [["off", "Standard"], ["metalfx", "MetalFX"]]},
          {"env": "DM_HDR", "kind": "choice", "section": "Game", "label": "HDR",
           "note": "Brighter picture on an HDR (EDR) screen. A brighter screen uses more power.", "default": "0",
           "options": [["0", "Off"], ["1", "BT.2446"], ["2", "Game's HDR"]]},
          {"env": "DM_NVN_ANISO", "kind": "choice", "section": "Game", "label": "Texture filtering",
           "note": "Sharper ground and walls seen at an angle. 16x costs little on a Mac.", "default": "0",
           "options": [["0", "Game default"], ["2", "2x"], ["4", "4x"], ["8", "8x"], ["16", "16x"]]},
          {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "note": "", "default": "en-US", "level": "basic",
           "options": [["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"], ["de", "German"],
                       ["es-419", "Latin American Spanish"], ["es", "Spanish"], ["it", "Italian"], ["nl", "Dutch"], ["fr-CA", "Canadian French"]]},
          {"env": "DM_AUDIO_MUTE", "kind": "toggle", "section": "Game", "label": "Mute sound", "note": "", "default": "0",
           "on": "1", "off": "0"},
          {"env": "DM_FULLSCREEN", "kind": "choice", "section": "Game", "label": "Display mode", "note": "", "default": "0",
           "level": "basic", "options": [["0", "Window"], ["1", "Fullscreen"]]},
          {"env": "DM_PAUSE_ON_FOCUS_LOSS", "kind": "toggle", "section": "Game", "label": "Pause when the game window loses focus",
           "note": "Suspends the game, graphics, and audio until its window is active again.", "default": "0", "on": "1", "off": "0"},
          {"env": "DM_WINDOW_TOP", "kind": "toggle", "section": "Game", "label": "Keep the game window on top",
           "note": "Stays above other apps' windows. Fullscreen still works.", "default": "0", "on": "1", "off": "0"},
          {"env": "DM_RUMBLE", "kind": "toggle", "section": "Controls", "label": "Game rumble", "note": "", "default": "1",
           "level": "basic", "on": "1", "off": "0"},
          {"env": "DM_RUMBLE_GAIN", "kind": "range", "section": "Controls", "label": "Rumble strength", "note": "", "default": "1.0",
           "needs": "DM_RUMBLE=1", "min": 0.0, "max": 16.0, "step": 0.5},
          {"env": "DM_RUMBLE_MIN", "kind": "range", "section": "Controls", "label": "Rumble cutoff", "note": "", "default": "0",
           "min": 0.0, "max": 0.9, "step": 0.05},
          {"env": "DM_PAD_PRESS_TO_JOIN", "kind": "toggle", "section": "Controls", "label": "Press a button to join", "note": "",
           "default": "0", "on": "1", "off": "0"},
          {"env": "DM_PAD_LETTERS", "kind": "toggle", "section": "Controls", "label": "Buttons by letter", "note": "",
           "default": "0", "on": "1", "off": "0"},
          {"env": "DM_KBD_PLAYER", "kind": "choice", "section": "Controls", "label": "Keyboard mode",
           "note": "Shared: All keyboards and the first controller play as one player. Separate: All keyboards share one separate player, joining on their first mapped key press. Per keyboard: Each physical keyboard joins as its own player on its first mapped key press. Combine with Press a button to join to choose player order across keyboards and controllers. Per keyboard requires macOS Input Monitoring (applied after restarting the app; uses Separate until granted).",
           "default": "default", "options": [["default", "Shared"], ["separate", "Separate"], ["each", "Per keyboard"]]},
          {"env": "DM_PAD_BACKGROUND", "kind": "toggle", "section": "Controls", "label": "Controllers in the background",
           "note": "Controllers keep playing the game while another window is in front. The keyboard and the mouse still stop.",
           "default": "0", "on": "1", "off": "0"},
          {"env": "DM_STICK_DEADZONE_L", "kind": "choice", "section": "Controls", "label": "Left stick dead zone", "note": "",
           "default": "default", "options": [["default", "Default"], ["0", "Off"], ["5", "5%"], ["10", "10%"], ["15", "15%"], ["20", "20%"],
                       ["25", "25%"], ["30", "30%"], ["40", "40%"], ["50", "50%"]]},
          {"env": "DM_STICK_DEADZONE_R", "kind": "choice", "section": "Controls", "label": "Right stick dead zone", "note": "",
           "default": "default", "options": [["default", "Default"], ["0", "Off"], ["5", "5%"], ["10", "10%"], ["15", "15%"], ["20", "20%"],
                       ["25", "25%"], ["30", "30%"], ["40", "40%"], ["50", "50%"]]},
          {"env": "DM_SW2", "kind": "toggle", "section": "Controls", "label": "Switch 2 controllers",
           "note": "Plays Joy-Con 2 and Pro Controller 2 over Bluetooth: hold Sync on one during the game to pair it (on iPhone and iPad, after each start). The system asks once for Bluetooth access.",
           "default": "0", "on": "1", "off": "0"},
          {"env": "DM_NETWORK", "kind": "toggle", "section": "Controls", "label": "LAN play",
           "note": "Finds other players on the same Wi-Fi. For Ethernet, enter peer addresses. The system asks for local network access when this is turned on. If a player does not appear, add their address.",
           "default": "off", "level": "basic", "on": "lan", "off": "off"},
          {"env": "DM_MIC", "kind": "toggle", "section": "Controls", "label": "Microphone",
           "note": "Lets the game hear your microphone. The system asks for access when you launch with this enabled.",
           "default": "0", "level": "basic", "on": "1", "off": "0"},
          {"env": "DM_MIC_GAIN", "kind": "range", "section": "Controls", "label": "Microphone gain", "note": "", "default": "1",
           "needs": "DM_MIC=1", "min": 1.0, "max": 8.0, "step": 0.5},
          {"env": "DM_PRESENT_SNAP", "kind": "toggle", "section": "Performance", "label": "Frame buffering",
           "note": "Up to one frame more display latency.", "default": "0", "on": "1", "off": "0"},
          {"env": "DM_PSO_MTL4", "kind": "toggle", "section": "Performance", "label": "Metal 4 pipelines",
           "note": "Keeps a pipeline archive; uses more memory.", "default": "1", "on": "1", "off": "0"},
          {"env": "DM_PSO_PREBUILD", "kind": "toggle", "section": "Performance", "label": "Pipeline prebuild",
           "note": "The first start waits a few minutes for it, once.", "default": "1", "needs": "DM_PSO_MTL4=1", "on": "1", "off": "0"},
          {"env": "DM_PSO_WARM_MAX", "kind": "choice", "section": "Performance", "label": "Startup shader limit",
           "note": "Caps how many shaders prepare before the first frame (your device's list warms first and memory limits still stop prewarm early even with No limit). Lower values save startup time and memory, with more shader compilation during play.",
           "default": "0", "options": [["0", "No limit"], ["3000", "3000"], ["6000", "6000"], ["12000", "12000"], ["20000", "20000"], ["30000", "30000"]]},
          {"env": "DM_NVN_ENC_THREAD", "kind": "toggle", "section": "Performance", "label": "Encode thread", "note": "",
           "default": "1", "on": "1", "off": "0"},
          {"env": "DM_FPS_HOLD", "kind": "toggle", "section": "Performance", "label": "Hold frames when late", "note": "",
           "default": "on", "on": "on", "off": "off"},
          {"env": "DM_METAL_HUD", "kind": "toggle", "section": "Performance", "label": "Performance HUD", "note": "",
           "default": "0", "on": "1", "off": "0"}
        ]}
        """
        return languages == nil ? list : list.replacingOccurrences(of: languageRow, with: unlistedRow)
    }

    /// The games' languages for the pages of a game's settings that show
    /// them (decision 184): nxnative's list for a game whose control data
    /// lists none, eighteen languages and a note, with the game's files
    /// listing four (FROMFILES: Japanese, Korean and Chinese, as an edition
    /// for Asia), or none (UNLISTED), as the console showed every such game
    /// before it read them.
    enum Languages {
        case fromFiles, unlisted
    }

    /// The game's files' own line of languages (System/RegionLangMask.txt).
    static let languagesMask = "JPja KRko TWzh CNzh\n"

    private static let languageRow = """
          {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "note": "", "default": "en-US", "level": "basic",
           "options": [["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"], ["de", "German"],
                       ["es-419", "Latin American Spanish"], ["es", "Spanish"], ["it", "Italian"], ["nl", "Dutch"], ["fr-CA", "Canadian French"]]},
        """

    /// As nxnative's settings.py lists the game's language for a game
    /// whose control data lists none (UNKNOWN_LANGUAGES).
    private static let unlistedRow = """
          {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "default": "en-US", "level": "basic",
           "note": "This game's files do not list its languages, so some of these may not be in the game. It may then show another one.",
           "options": [["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"], ["de", "German"],
                       ["es-419", "Latin American Spanish"], ["es", "Spanish"], ["it", "Italian"], ["nl", "Dutch"], ["fr-CA", "Canadian French"],
                       ["pt", "Portuguese"], ["ru", "Russian"], ["ko", "Korean"], ["zh-Hant", "Traditional Chinese"],
                       ["zh-Hans", "Simplified Chinese"], ["pt-BR", "Brazilian Portuguese"], ["pl", "Polish"], ["th", "Thai"]]},
        """

    /// Each game's settings list, and its files' list of languages, for
    /// the page about to be drawn: LANGUAGES's, else the gallery's own.
    private static func writeLanguages(_ languages: Languages?) {
        for (game, app) in zip(games, apps) {
            let resources = app.appendingPathComponent("Contents/Resources", isDirectory: true)
            let romfs = resources.appendingPathComponent("romfs", isDirectory: true)
            try? Data(settings(of: game.titleID, languages: languages).utf8)
                .write(to: resources.appendingPathComponent("dm/launcher.json"))
            try? FileManager.default.removeItem(at: romfs)
            guard languages == .fromFiles else { continue }
            let system = romfs.appendingPathComponent("System", isDirectory: true)
            try? FileManager.default.createDirectory(at: system, withIntermediateDirectories: true)
            try? Data(languagesMask.utf8).write(to: system.appendingPathComponent("RegionLangMask.txt"))
        }
    }

    private static var folder: URL?
    private static var apps: [URL] = []

    /// The copies of the sheet's game's saves in the saves folder, made up:
    /// the newest synced a few minutes ago, the others on the days before.
    static let copies: [CartoucheMacSaveCopy] = {
        let made: [(ago: TimeInterval, size: UInt64)] = [(12 * 60, 1_310_720), (21 * 3_600, 1_298_432), (46 * 3_600, 1_261_568),
                                                         (5 * 86_400, 1_179_648)]
        let now = (Date().timeIntervalSince1970 / 60).rounded(.down) * 60
        return made.map { copy in
            let date = Date(timeIntervalSince1970: now - copy.ago)
            return CartoucheMacSaveCopy(name: ConsoleGallery.copyName(date), date: date, size: copy.size)
        }
    }()

    /// The copies nxnative's app made of the sheet's game's saves as its
    /// last three sessions started, in DOCUMENTS/save-backups, as it makes
    /// them: a while ago, the evening before and two days before.
    private static func writeStartCopies(in documents: URL) {
        let made: [(ago: TimeInterval, size: Int)] = [(38 * 60, 1_310_720), (22 * 3_600 + 17 * 60, 1_298_432),
                                                      (2 * 86_400 + 5 * 3_600, 1_261_568)]
        let now = (Date().timeIntervalSince1970 / 60).rounded(.down) * 60
        // In local time, as nxnative names them (save_sync.c, backup_dir).
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        for copy in made {
            let name = formatter.string(from: Date(timeIntervalSince1970: now - copy.ago)) + " start"
            let folder = documents.appendingPathComponent("save-backups/" + name, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder.appendingPathComponent("save"), withIntermediateDirectories: true)
            try? Data(repeating: 0x2A, count: copy.size).write(to: folder.appendingPathComponent("save/save.dat"))
        }
    }

    /// A copy's name, as Cartouche names them: its date, in UTC.
    private static func copyName(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH-mm-ss'Z'"
        return formatter.string(from: date) + ".zip"
    }

    /// The console with the gallery's games, speaking LANGUAGE (en, fr, es or de),
    /// the saves of the sheet's game kept in step with a NAS's share: the
    /// newest copy came, or, NEWER, it waits for the game's update, version
    /// 1.2.0 of the game having written it and this Mac's app being 1.0.0.
    /// The covers of the console's games are in memory before each page:
    /// every game's, which the French gallery's console library shows,
    /// leave the home's out of the cover store's memory, and the next
    /// language's home showed Cartouche's own drawings, or its covers half
    /// faded in, as its first page did (English, 25 November).
    /// With SAVESOFFER, the saves are in the builder's own folder, on this
    /// Mac alone, and the home offers a saves folder (decision 178), which
    /// no other page shows. With SAVESAWAY, the NAS has been away for five
    /// days, which the home says (decision 267), as no other page does
    /// either. With OLDERCHEATS, the sheet's game has the cheat
    /// file of an older build alone, which this Mac makes for the version
    /// installed (decision 215).
    static func prepare(language: String, newer: Bool = false, firstGame: Bool = false, savesOffer: Bool = false,
                        savesAway: Bool = false, languages: Languages? = nil, olderCheats: Bool = false) {
        let covers = makeGames() ?? loadCovers()
        writeLanguages(languages)
        writeCheats(in: CartoucheMacConsole.shared.dataFolder.appendingPathComponent(sheetGame, isDirectory: true),
                    olderAlone: olderCheats)
        let deadline = Date().addingTimeInterval(60)
        while !covers.loaded && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        show(language: language, newer: newer, firstGame: firstGame, savesOffer: savesOffer, savesAway: savesAway)
    }

    /// As prepare(language:newer:), from a task of the main actor: the
    /// layout check's. Spun inside such a task, prepare(language:newer:)'s
    /// run loop does not run the covers' task, also the main actor's, which
    /// waits for it to end: the layout check waited the whole minute (17
    /// November).
    static func prepareInTask(language: String, newer: Bool = false) async {
        if let covers = makeGames() {
            let deadline = Date().addingTimeInterval(60)
            while !covers.loaded && Date() < deadline {
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
        writeCheats(in: CartoucheMacConsole.shared.dataFolder.appendingPathComponent(sheetGame, isDirectory: true), olderAlone: false)
        show(language: language, newer: newer, firstGame: false, savesOffer: false, savesAway: false)
    }

    /// The games and the NAS's in the console, speaking LANGUAGE, the
    /// newest copy of the sheet's game's saves waiting for its update when
    /// NEWER; the guide to a first game for a player who has played none of
    /// them yet when FIRSTGAME, its card on the home, and done otherwise;
    /// the saves in the builder's own folder when SAVESOFFER, and the
    /// home's offer of a saves folder; the NAS away for five days when
    /// SAVESAWAY, which the home says.
    private static func show(language: String, newer: Bool, firstGame: Bool, savesOffer: Bool, savesAway: Bool) {
        let console = CartoucheMacConsole.shared
        let nas = named(language, "the NAS", "le NAS", "el NAS", "dem NAS")
        console.show(games: apps, kept: kept, keptIn: nas)
        let saves = newer ? CartoucheMacGameSaves(lastSync: copies[0].date, newer: "1.2.0", game: "1.0.0")
                          : CartoucheMacGameSaves(lastSync: copies[0].date, fetched: copies[1].date, waiting: savesAway)
        // The saves on the NAS, or, for the offer of a saves folder, in the
        // folder the builder took by itself (BuilderHome.saves).
        let savesPath = savesOffer ? "/Users/joueur/Library/Application Support/Cartouche Builder/Saves"
                                   : "/Volumes/Partage/Cartouche/Saves"
        let savesName = savesOffer ? named(language, "the saves folder", "le dossier des sauvegardes",
                                           "la carpeta de partidas guardadas", "der Spielstandordner") : nas
        console.showSaves(folder: CartoucheMacSavesFolder(name: savesName, path: savesPath, isAway: savesAway, isBuilders: savesOffer),
                          games: [sheetGame: saves])
        console.showSavesOfferForGallery(savesOffer)
        console.showSavesWaitForGallery(days: savesAway ? 5 : nil, folder: named(language, "the NAS", "le NAS", "el NAS", "das NAS"))
        // The Storage page: the NAS's folders under This Mac, and made-up
        // connections, kept in memory only.
        console.showFolders(games: URL(fileURLWithPath: "/Volumes/Jeux", isDirectory: true),
                            saves: URL(fileURLWithPath: savesPath, isDirectory: true))
        console.showStorageForGallery(language: language)
        // The games folder chosen on the iPhone, on the NAS: Mario Kart
        // World's Mac app going there, Animal Crossing's, another Mac's,
        // to install; and the other one the iPhone reads, on the Google
        // Drive, with another Mac's app too.
        console.showIPhoneGames(CartoucheMacGamesFolder(connection: CartoucheMacConsole.galleryNAS,
                                                        path: "Cartouche/" + named(language, "Games", "Jeux", "Juegos", "Spiele"),
                                                        state: .sending(game: "Mario Kart World", packing: false, done: 1_288_490_188,
                                                                        total: 2_915_000_000, index: 1, count: 2),
                                                        offers: 1,
                                                        others: [.init(connection: CartoucheMacConsole.galleryDrive,
                                                                       path: named(language, "Games", "Jeux", "Juegos", "Spiele"),
                                                                       offers: 1)]))
        // System › Game measurements: on, reports sent, the last one a
        // session of the sheet's game; a server, which the console never
        // reaches itself.
        CartoucheMacConsole.measuresServer = URL(string: "https://telemetry.example.invalid")
        console.showMeasures(CartoucheMacMeasures(isOn: true, sent: 48, waiting: 0, lastSent: copies[0].date, lastReport: lastReport))
        // System › Updates: this copy, up to date when its updater last
        // looked, an hour ago, as the app's would say; nothing asks GitHub.
        let updates = CartoucheMacUpdates.shared
        updates.version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
        updates.enabled = true
        updates.checked = Date().addingTimeInterval(-3_600)
        updates.phase = .upToDate
        console.showGuideForGallery(played: !firstGame)
        console.speak(language)
    }

    /// The last report System › Game measurements opens: a made-up session
    /// of the sheet's game, as the console makes them.
    static let lastReport = #"{"schema":1,"kind":"session","id":"6a1d9e3c-0000-4000-8000-000000000048","seq":48,"#
        + #""install":"8c1f6c2e-7a2f-4e19-8c3d-2f6a9b0e1d7c","cartouche":"0.6.0","device":"Mac16,12","ios":"26.6","language":"fr","deviceLanguage":"fr","#
        + #""session":"c4d1b8e0-7a2f-4e19-8c3d-2f6a9b0e1d7c","game":"0400C3F00006E000","gameVersion":"1.0.0","#
        + #""nxnative":"6c3aeb3d70a1","nxnativeChanged":false,"settings":{"DM_FPS_TARGET":"60","DM_FULLSCREEN":"1"},"#
        + #""minutes":42,"reader":4,"frames":151200,"targetFps":60,"fps":{"median":60,"low5":58},"#
        + #""frameMs":{"p50":16.67,"p95":17.4,"p99":19.8},"gpuMs":{"p50":7.1,"p95":9.4},"droppedPercent":0.2,"#
        + #""stutters":{"count":3,"perMinute":0.07,"shaders":2,"textures":0,"other":1},"memory":{"peakMiB":5210,"exactPeak":false},"#
        + #""end":{"kind":"quit"}}"#

    /// WORDS in LANGUAGE: English, French, Spanish or German.
    private static func named(_ language: String, _ english: String, _ french: String, _ spanish: String,
                              _ german: String) -> String {
        ["fr": french, "es": spanish, "de": german][language] ?? english
    }

    /// Whether the covers are loaded, as the task loading them says.
    private final class Covers {
        var loaded = false
    }

    /// The covers and backdrops of the console's games, loading into the
    /// cover store's memory again, from its folder on disk.
    private static func loadCovers() -> Covers {
        let covers = Covers()
        Task { @MainActor in
            await CartoucheMacConsole.shared.loadCovers(everyGame: false)
            covers.loaded = true
        }
        return covers
    }

    /// The games' apps, made once, shown by the console, their covers
    /// loading: nil when they were made before.
    private static func makeGames() -> Covers? {
        guard folder == nil else { return nil }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("cartouche-gallery-\(UUID().uuidString)", isDirectory: true)
        self.folder = folder
        var apps: [URL] = []
        for game in games {
            let app = folder.appendingPathComponent("Applications/\(game.name).app", isDirectory: true)
            let contents = app.appendingPathComponent("Contents", isDirectory: true)
            // As nxnative writes them: the game's title ID, the macOS its
            // apps need.
            let info: [String: Any] = ["CFBundleIdentifier": "org.nxnative." + game.titleID.lowercased(),
                                       "CFBundleName": game.name, "CFBundlePackageType": "APPL",
                                       "DMTitleID": game.titleID, "LSMinimumSystemVersion": "26.6"]
            let dm = contents.appendingPathComponent("Resources/dm", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
                try FileManager.default.createDirectory(at: dm, withIntermediateDirectories: true)
                try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
                    .write(to: contents.appendingPathComponent("Info.plist"))
                try Data(settings(of: game.titleID).utf8).write(to: dm.appendingPathComponent("launcher.json"))
                // The build of its code, as nxnative's rewriter writes it,
                // which its cheats are made for.
                if game.titleID == sheetGame {
                    try Data(cheatsFixups.utf8).write(to: dm.appendingPathComponent("main.fixups.tsv"))
                }
                apps.append(app)
            } catch {
                FileHandle.standardError.write(Data("gallery: the console's game \(game.name): \(error)\n".utf8))
            }
        }
        self.apps = apps
        let console = CartoucheMacConsole.shared
        console.asksServer = false
        console.keepsChoicesInMemory = true
        console.dataFolder = folder.appendingPathComponent("nxnative", isDirectory: true)
        console.logsFolder = writeLogs(in: folder.appendingPathComponent("Logs/nxnative", isDirectory: true))
        // The sheet's game's album, for its sheet's row and its page.
        console.albumFolder = folder.appendingPathComponent("Pictures/nxnative", isDirectory: true)
        writeAlbum(in: console.albumFolder.appendingPathComponent(sheetGame, isDirectory: true))
        // The sheet's game's saves, a file of made-up bytes, for its saves
        // section and its Switch saves; their copies, without a saves folder.
        let saves = console.dataFolder.appendingPathComponent(sheetGame + "/save", isDirectory: true)
        try? FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        try? Data(repeating: 0x2A, count: 4_096).write(to: saves.appendingPathComponent("save.dat"))
        // Its mods, three on, for its sheet's row and its page.
        let sheetApp = games.first { $0.titleID == sheetGame }.map { folder.appendingPathComponent("Applications/\($0.name).app", isDirectory: true) }
        writeMods(in: console.dataFolder.appendingPathComponent(sheetGame, isDirectory: true), app: sheetApp)
        // Its cheats, three ticked, for its sheet's row and its page, as
        // each page asks them (prepare).
        // The player's amiibo, in the gallery's own folder, and the one it
        // starts with, for its sheet's row and its page.
        writeAmiibo(store: folder.appendingPathComponent("Cartouche/Amiibo", isDirectory: true),
                    documents: console.dataFolder.appendingPathComponent(sheetGame, isDirectory: true))
        writeStartCopies(in: console.dataFolder.appendingPathComponent(sheetGame, isDirectory: true))
        // The player's console files, in nxnative's own folder of them.
        writeConsoleFiles(in: console.dataFolder.appendingPathComponent(CartoucheConsoleFiles.gameFolder, isDirectory: true))
        console.onSaveCopies = { _ in copies }
        console.showForGallery(playTimes: playTimes, sizes: sizes)
        console.show(games: apps, kept: kept)

        let covers = Covers()
        Task { @MainActor in
            await console.loadCovers(everyGame: true)
            covers.loaded = true
        }
        return covers
    }

    /// The mods of the sheet's game in DOCUMENTS, its folder, made up as
    /// Cartouche keeps them (CartoucheMods): three that change the game's
    /// code too, whose code is prepared for this Mac, could not be, and
    /// waits (CartoucheModCode); then two on, in their order, one off, and
    /// one copied in by hand without the romfs folder a mod's files go in,
    /// which shows what stops it.
    private static func writeMods(in documents: URL, app: URL?) {
        let folder = CartoucheMods.folder(in: documents)
        let made: [(folder: String, on: Bool, files: [String])] = [
            ("Sixty frames", true, ["romfs/System/frames.bin", "exefs/subsdk9", "exefs/main.npdm"]),
            ("Free camera", false, ["exefs/subsdk4", "exefs/main.npdm"]),
            ("Photo mode", false, ["romfs/UI/photo.bflyt", "exefs/subsdk5"]),
            ("Brighter colours", true, ["romfs/Shader/colour.bin"]),
            ("Retro soundtrack", true, ["romfs/Sound/Resource/Stream/track1.bfstm", "romfs/Sound/Resource/Stream/track2.bfstm"]),
            ("Bigger text", false, ["romfs/UI/font.bfttf"]),
            ("Old textures", false, ["Texture/kart.bntx"]),
        ]
        var mods: [CartoucheMod] = []
        for (index, mod) in made.enumerated() {
            let root = folder.appendingPathComponent(mod.folder, isDirectory: true)
            for file in mod.files {
                let url = root.appendingPathComponent(file)
                try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? Data(repeating: 0x2A, count: 1_536_000 * (index + 1)).write(to: url)
            }
            // The one copied in by hand is not in the list.
            if mod.files.allSatisfy({ $0.hasPrefix("romfs/") || $0.hasPrefix("exefs/") }) {
                mods.append(CartoucheMod(folder: mod.folder, name: mod.folder, isOn: mod.on, files: mod.files.count,
                                         size: UInt64(1_536_000 * (index + 1) * mod.files.count),
                                         added: Date().addingTimeInterval(-Double(index + 1) * 86_400)))
            }
        }
        try? CartoucheMods.save(mods, in: documents)
        // The code of the first, as nxnative's script writes it for this
        // Mac's build of the game; why the second's could not be, in
        // nxnative's words.
        let build = app.flatMap(CartoucheModCode.build(ofApp:))
        let sixty = folder.appendingPathComponent("Sixty frames", isDirectory: true)
        let prepared = sixty.appendingPathComponent("exefs/" + CartoucheModCode.preparedName, isDirectory: true)
        try? FileManager.default.createDirectory(at: prepared, withIntermediateDirectories: true)
        for file in ["subsdk9.patched.bin", "subsdk9.fixups.tsv"] {
            try? Data(repeating: 0x2A, count: 4_096).write(to: prepared.appendingPathComponent(file))
        }
        try? CartoucheModCode.markPrepared(sixty, build: build, nxnative: build)
        try? CartoucheModCode.markFailed(folder.appendingPathComponent("Free camera", isDirectory: true), build: build,
                                         message: "Free camera/exefs/subsdk4 is not an NSO binary")
    }

    /// The player's amiibo in STORE, made up as a figure's dump is laid out
    /// (CartoucheAmiibo): three of them, their tags and models invented,
    /// the sheet's game in DOCUMENTS starting with the second.
    private static func writeAmiibo(store: URL, documents: URL) {
        CartoucheAmiibo.store = store
        do {
            try FileManager.default.createDirectory(at: store, withIntermediateDirectories: true)
            for (index, name) in ["Blue knight", "Racer", "Wolf"].enumerated() {
                var bytes = [UInt8](repeating: 0, count: 540)
                bytes[0] = 0x04
                bytes[1] = UInt8(0x30 + index)
                bytes[0x0C] = 0xF1
                bytes[0x0D] = 0x10
                bytes[0x0E] = 0xFF
                bytes[0x0F] = 0xEE
                bytes[0x55] = UInt8(0x10 + index)
                bytes[0x5B] = 0x02
                try Data(bytes).write(to: store.appendingPathComponent(name + ".bin"))
            }
            try CartoucheAmiibo.choose("Racer.bin", in: documents)
        } catch {
            FileHandle.standardError.write(Data("gallery: the player's amiibo: \(error)\n".utf8))
        }
    }

    /// The build of the sheet's game, in its main.fixups.tsv: made up.
    private static let cheatsFixups = "# BUILD_ID F3B1A6E2C49D08571E2A3B4C5D6E7F80\n# TEXT_END 0x6a3c10\n"

    /// The cheats of the sheet's game in DOCUMENTS, its folder, made up as
    /// nxnative's scripts/cheat_anchor.py compiles a cheat file for a build
    /// (CartoucheCheats, CartoucheCheatsMeta), as the iPhone's gallery
    /// makes them (launcher/Gallery/Sources/GalleryCheats.swift): the file
    /// of the build installed and its meta file, with the master code, a
    /// value the player typed, notes, a section of two, one placed with
    /// less certainty, an on and off pair, nxnative's own never-decrease, a
    /// cheat that runs once, from nxnative's Cheats window, one that writes
    /// the game's code, which a Mac runs, one left out of this version, and
    /// three ticked; a file of an older build beside it, its version named
    /// by the meta file. Their names and their code are made up. With
    /// OLDERALONE, the file of the older build alone, as shared, two of its
    /// cheats ticked and a value typed: the version installed has none yet.
    private static func writeCheats(in documents: URL, olderAlone: Bool) {
        let folder = CartoucheCheats.folder(in: documents)
        try? FileManager.default.removeItem(at: folder)
        let build = "F3B1A6E2C49D0857", olderBuild = "8A41C2F09B3D7E15"
        let installed = """
            {Master code}
            04100000 00000F00 00000001

            [Max coins]
            04100000 0012A4F0 000003E7

            [Every character]
            04100000 0012B000 FFFFFFFF

            [--SectionStart:Items--]

            [Always three items]
            04100000 00230A18 00000003

            [Endless boost]
            04100000 00230A40 00000063

            [--SectionEnd:Items--]

            [Mirror tracks - on]
            04100000 00231000 00000001

            [Mirror tracks - off]
            04100000 00231000 00000000

            [Highest rank]

            [Fill the item box]
            04100000 00230A1C 00000003

            [Faster karts]
            04000000 00412A30 52800020

            """
        let rows = [
            ["name", "kind", "section", "type", "action", "value", "ask", "value_words", "once", "pair", "resolved", "note", "address"],
            ["Master code", "data", "", "u32", "freeze", "1", "", "", "", "", "exact", "", "1:0xF00"],
            ["Max coins", "data", "", "u32", "freeze", "999", "0..999", "2", "", "", "exact", "The game shows 999 at most.", "1:0x12A4F0"],
            ["Every character", "data", "", "u32", "freeze", "4294967295", "", "", "", "", "exact",
             "For this save: a new one starts without them.", "1:0x12B000"],
            ["Always three items", "data", "Items", "u32", "freeze", "3", "", "", "", "", "exact", "", "1:0x230A18"],
            ["Endless boost", "data", "Items", "u32", "freeze", "99", "", "", "", "", "window: weak", "", "1:0x230A40"],
            ["Mirror tracks - on", "data", "", "u32", "freeze", "1", "", "", "", "", "exact", "", "1:0x231000"],
            ["Mirror tracks - off", "data", "", "u32", "freeze", "0", "", "", "", "", "exact", "", "1:0x231000"],
            ["Highest rank", "data", "", "u8", "never-decrease", "", "", "", "", "", "exact", "", "1:0x231020"],
            ["Fill the item box", "data", "", "u32", "set", "3", "1..3", "2", "1", "", "exact", "", "1:0x230A1C"],
            ["Faster karts", "patch", "", "", "", "", "", "", "", "", "exact", "", "0:0x412A30"],
            ["Every track", "unresolved", "", "", "", "", "", "", "", "", "", "no unique function", ""],
        ]
        let meta = "# cheat_anchor.py: compiled from Kart.cheats.toml for build \(build) on 2026-11-30\n"
            + "# txt sha256 " + String(repeating: "0", count: 64) + "\n"
            + "# build \(build) 1.2.0\n# build \(olderBuild) 1.1.0\n"
            + rows.map { $0.joined(separator: "\t") }.joined(separator: "\n") + "\n"
        let older = "[Max coins]\n04100000 0012A3B0 000003E7\n\n[Every character]\n04100000 0012AF00 FFFFFFFF\n"
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(older.utf8).write(to: folder.appendingPathComponent(olderBuild + ".txt"))
            if olderAlone {
                try Data("Max coins\nEvery character\n".utf8).write(to: folder.appendingPathComponent(olderBuild + ".enabled"))
                try Data("Max coins\t500\n".utf8).write(to: folder.appendingPathComponent(olderBuild + ".values"))
                return
            }
            try Data(installed.utf8).write(to: folder.appendingPathComponent(build + ".txt"))
            try Data(meta.utf8).write(to: folder.appendingPathComponent(build + ".meta.tsv"))
            try Data("Max coins\nAlways three items\nFaster karts\n".utf8).write(to: folder.appendingPathComponent(build + ".enabled"))
            try Data("Max coins\t500\n".utf8).write(to: folder.appendingPathComponent(build + ".values"))
        } catch {
            FileHandle.standardError.write(Data("gallery: the sheet's game's cheats: \(error)\n".utf8))
        }
    }

    /// The files of the player's console in STORE, as Cartouche keeps them
    /// (CartoucheConsoleFiles): the Mii heads of the Switch and a database
    /// of 12 Miis, made up, only their names and the database's frame as a
    /// console's are.
    private static func writeConsoleFiles(in store: URL) {
        let picked = FileManager.default.temporaryDirectory
            .appendingPathComponent("cartouche-gallery-console-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: picked) }
        var bytes = [UInt8](repeating: 0, count: CartoucheConsoleFiles.databaseSize)
        bytes.replaceSubrange(0 ..< 4, with: Array("NFDB".utf8))
        for index in 0 ..< 12 { bytes[4 + index * 0x44 + 0x1c] = UInt8(65 + index) }
        bytes[0x1a94] = 1
        bytes[0x1a95] = 12
        let crc = CartoucheConsoleFiles.crc16(bytes[0 ..< 0x1a96])
        bytes[0x1a96] = UInt8(crc >> 8)
        bytes[0x1a97] = UInt8(crc & 0xff)
        let heads = CartoucheConsoleFiles.sysdataFolder + "/" + CartoucheConsoleFiles.switchMiiModel + "/"
        let files = CartoucheConsoleFiles.modelFiles[CartoucheConsoleFiles.switchMiiModel, default: []]
            .map { (heads + $0, Data(repeating: 0x2A, count: 1_024)) } + [(CartoucheConsoleFiles.databasePath, Data(bytes))]
        do {
            for (path, data) in files {
                let url = picked.appendingPathComponent(path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url)
            }
            let plan = try CartoucheConsoleFiles.plan(CartoucheConsoleFiles.items(inFolder: picked))
            _ = try CartoucheConsoleFiles.add(plan, from: picked, to: store)
        } catch {
            NSLog("[Gallery] cannot keep the console's files: %@", String(describing: error))
        }
    }

    /// The album of the sheet's game in FOLDER, as nxnative's app for the
    /// Mac saves it: 11 pictures named after the moment each was saved,
    /// over four days, two in the same second; landscapes, each in colours
    /// of its own.
    private static func writeAlbum(in folder: URL) {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let names = DateFormatter()
        names.locale = Locale(identifier: "en_US_POSIX")
        names.dateFormat = "yyyyMMdd_HHmmss"
        let now = Date()
        for index in 0..<11 {
            let taken = now.addingTimeInterval(-3_600 - Double(index) * 31_000 - Double(index * index) * 900)
            let stamp = names.string(from: index == 1 ? now.addingTimeInterval(-3_600) : taken)
            let name = stamp + "_" + sheetGame + (index == 1 ? "_01" : "") + ".png"
            try? landscape(index, width: 1920, height: 1080)?.write(to: folder.appendingPathComponent(name))
        }
    }

    /// A landscape of hills under a sky, in colours of INDEX, as a PNG.
    private static func landscape(_ index: Int, width: Int, height: Int) -> Data? {
        let palettes: [(sky: (UInt32, UInt32), sun: UInt32, hills: [UInt32])] = [
            ((0x2B3A67, 0xF6A15F), 0xFFE29A, [0x4E3D6B, 0x2D2447, 0x18142B]),
            ((0x6EC6F0, 0xD9F2FB), 0xFFFFFF, [0x7CC47F, 0x3F8F5A, 0x1F5C3D]),
            ((0x0F1A3A, 0x3E2C68), 0xF2F0FF, [0x29315C, 0x1B2244, 0x0D1128]),
            ((0xF7C873, 0xFBE9C4), 0xFFF6DA, [0xD88B4A, 0xA65A33, 0x6B3523]),
            ((0x8FD3E8, 0xF4D3E8), 0xFFFFFF, [0xB5D99C, 0x6FAE7B, 0x3E7A5E]),
            ((0x1B4F72, 0x5DADE2), 0xFDFEFE, [0x1F618D, 0x154360, 0x0B2638]),
        ]
        let palette = palettes[index % palettes.count]
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        func color(_ rgb: UInt32, alpha: CGFloat = 1) -> CGColor {
            CGColor(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                    blue: CGFloat(rgb & 0xFF) / 255, alpha: alpha)
        }
        let w = CGFloat(width), h = CGFloat(height)
        if let sky = CGGradient(colorsSpace: space, colors: [color(palette.sky.0), color(palette.sky.1)] as CFArray, locations: [0, 1]) {
            context.drawLinearGradient(sky, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.3), options: [.drawsAfterEndLocation])
        }
        let sunX = w * (0.2 + 0.6 * CGFloat((index * 37) % 11) / 10), sunY = h * (0.6 + 0.08 * CGFloat(index % 3))
        context.setFillColor(color(palette.sun, alpha: 0.9))
        context.fillEllipse(in: CGRect(x: sunX - h * 0.08, y: sunY - h * 0.08, width: h * 0.16, height: h * 0.16))
        for (row, hill) in palette.hills.enumerated() {
            let base = h * (0.52 - 0.14 * CGFloat(row))
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 0))
            for step in 0...48 {
                let x = w * CGFloat(step) / 48
                let phase = CGFloat(index * 3 + row * 5)
                let y = base + h * 0.06 * sin(x / w * .pi * CGFloat(2 + row) + phase)
                    + h * 0.025 * sin(x / w * .pi * CGFloat(7 + row * 2) + phase * 1.7)
                path.addLine(to: CGPoint(x: x, y: y))
            }
            path.addLine(to: CGPoint(x: w, y: 0))
            path.closeSubpath()
            context.addPath(path)
            context.setFillColor(color(hill))
            context.fillPath()
        }
        guard let image = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, "public.png" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    /// The logs of the sheet's game's last two sessions in FOLDER, made up
    /// as nxnative's app for the Mac writes them, the one before ending in a
    /// crash; FOLDER, for the console to read them.
    private static func writeLogs(in folder: URL) -> URL {
        let start = [
            "launcher: Mario Kart World (\(sheetGame)), host /Applications/Mario Kart World.app/Contents/MacOS/dmhost",
            "launcher: env DM_FPS_TARGET=60 (saved choice)",
            "[dm] build: commit 6c3aeb3d70a1, shader chain 844bf1a5ea8f, profile mkw",
            "[dm] [nvn-mtl] pipeline prepare: 4210 lines (3000 shaders, 4000 render pipelines, 210 compute pipelines) in 6.20 s",
            "[dm] [nvn] timing up to frame 300: frame time p50 16.67 / p95 17.80 / max 40.00 ms (300 frames)",
        ].map { $0 + "\n" }.joined()
        let now = Date()
        let sessions: [(name: String, end: String, start: TimeInterval, minutes: Double)] = [
            (sheetGame + ".log", "launcher: the host exited with 0\n", -3 * 3_600 - 25 * 60, 25),
            (sheetGame + ".prev.log", "[dm] CRASH sig=11 (SIGSEGV) at main+0x1a2b3c\nlauncher: the host stopped on signal 11\n",
             -4 * 3_600, 22),
        ]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for session in sessions {
            let file = folder.appendingPathComponent(session.name)
            let started = now.addingTimeInterval(session.start)
            // A longer session writes more: lines of its frames.
            let frames = String(repeating: "[dm] [nvn] on-screen up to frame 600: 300 frames, dropped 0 (discarded 0), p99 17.50 ms\n",
                                count: Int(session.minutes * 40))
            try? Data((start + frames + session.end).utf8).write(to: file)
            try? FileManager.default.setAttributes([.creationDate: started,
                                                    .modificationDate: started.addingTimeInterval(session.minutes * 60)],
                                                   ofItemAtPath: file.path)
        }
        return folder
    }

    /// The made-up connections of the console's Storage page, named in
    /// LANGUAGE, kept in memory only: for the builder's iPhone page too,
    /// which names the NAS, the iPhone's games folder on it.
    static func showConnections(language: String) {
        CartoucheMacConsole.shared.showStorageForGallery(language: language)
    }

    /// The made-up NAS among them.
    static var nas: UUID { CartoucheMacConsole.galleryNAS }

    /// The games' apps go once the pictures are taken.
    static func cleanUp() {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder)
        self.folder = nil
        apps = []
    }
}
