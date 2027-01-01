//
//  GalleryStubs.swift
//  CartoucheGallery
//
//  LiveContainer's types and calls the launcher uses, as the gallery stands
//  them in: the player's games are the scenario's, the certificate and the
//  pairing file are there once its setup is done, and the built-in
//  SideStore's last renewal leaves six days; its renewal, which the System
//  page's Renew now asks for, renews Cartouche for seven.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The scenario's state, read by the stand-ins below.
enum GalleryState {
    static var setupDone = false
    /// iOS no longer accepts the certificate (work: certificate).
    static var certificateRefused = false
    /// SideStore keeps the Apple ID of a sign-in that stopped before the
    /// certificate (work: sign-in-unfinished).
    static var signInUnfinished = false
    /// SideStore's keychain holds the Apple ID and the certificate of another
    /// copy of Cartouche, and SideStore is not signed in on this one (work:
    /// sign-in-not-here), until a sign-in.
    static var signInNotHere = false
    /// The part of a game's sheet the sheet opens on: results, the
    /// testers' results (category: results).
    static var sheetSection: String?
    /// Cartouche signed with the player's own certificate (-GallerySigning):
    /// on the iPhone, by a signing app, or by the Cartouche Installer.
    static var signing: CartoucheSigningMode = .account
    /// What that signature gives Cartouche (GalleryScenario.ownSignature).
    static var ownSignature: CartoucheOwnSignature?
    /// Installed by the player's own SideStore (-GallerySigning sidestore):
    /// Increased Memory Limit left for after the setup, then for
    /// Cartouche's reinstall once it is done, as a free team's SideStore
    /// leaves it out.
    static var sideStoreMemory: CartoucheSideStoreMemory?
    /// The profile in Cartouche (CartoucheImportedSigning.ownProfile), for
    /// the imports of the works signing-…: none, as in the simulator's app,
    /// for a Cartouche its signing app put no profile in (work:
    /// signing-no-own-profile).
    static var ownProfile: Data?
    /// What iOS answers the .p12 of those imports (SecPKCS12Import), which
    /// the gallery stands in for: a password that does not open it (works:
    /// signing-wrong-password, and signing-password-needed, none typed).
    static var pkcs12Status: Int32?
    /// LocalDevVPN is connected (CartoucheVPN.isConnected), whatever the
    /// interfaces of the Mac under the simulator (work: device-…).
    static var vpnConnected = false
    /// The app this iPhone goes through (CartoucheWireGuard.current):
    /// WireGuard, as on a new iPhone since LocalDevVPN left the App Store,
    /// or LocalDevVPN (works: localdevvpn, vpn-wait,
    /// tailscale-turned-off).
    static var tunnelApp: CartoucheTunnelApp = .wireGuard
    /// The tunnel has worked once on this copy (CartoucheGuide.tunnelWorked):
    /// set up, as for a player who renewed through it, or connected, unless
    /// it never did (work: tunnel-never, decision 239).
    static var tunnelWorked = false
    /// The IPA for an Apple ID, signed by a signing app without its app
    /// group, which LiveContainer then does not find (work: signed-elsewhere).
    static var appGroupMissing = false
    /// LiveContainer's LiveProcess extension, which the built-in SideStore
    /// runs in, is missing from the app, as after an install that removed
    /// its extensions (CartoucheLiveProcess; works: …-no-liveprocess).
    static var liveProcessMissing = false
    /// The IPA for the player's own SideStore installed by AltStore, as the
    /// marks AltStore leaves in the app's Info.plist say
    /// (CartoucheSideStoreInstall.installer; work: altstore).
    static var altStoreInstall = false
    /// The GPU reads BC-compressed textures (CartoucheDevice), unless the
    /// scenario is an A16's (GalleryBCConversion; works: gpu-no-bc…).
    static var readsBCTextures = true
    /// Game Mode comes a moment after Cartouche opens (work:
    /// game-mode-later): Cartouche's own limit is 6,144 MiB until then, as
    /// on an iPhone with 12 GB, and 8,192 once it came.
    static var gameModeLater = false
    /// When Cartouche first measured its own memory: Game Mode comes 1.5 s
    /// later.
    private static var firstOwnReading: Date?

    /// Cartouche's own limit in MiB, as the gallery's iPhone gives it: 8,192
    /// with Increased Memory Limit and Game Mode; 6,144 for the first 1.5 s
    /// after Cartouche first measures it, before Game Mode came (work:
    /// game-mode-later), as the console read it on those iPhones 6 times in
    /// 10 as it opened.
    static var ownLimitMiB: Int {
        guard gameModeLater else { return 8_192 }
        let first = firstOwnReading ?? Date()
        firstOwnReading = first
        return Date().timeIntervalSince(first) < 1.5 ? 6_144 : 8_192
    }

    /// Whether Game Mode came, and a measurement every 2 s, as the console
    /// makes them (CartoucheOwnMemoryWatch), has had the time to see it.
    static var gameModeSettled: Bool {
        guard gameModeLater else { return true }
        return firstOwnReading.map { Date().timeIntervalSince($0) > 1.5 + 2.5 } ?? false
    }

    static let documents: URL = {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Gallery", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let appGroup: URL = {
        let url = documents.appendingPathComponent("AppGroup", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    /// Records Cartouche's signature as expiring EXPIRY seconds from now,
    /// renewed RENEWED seconds ago, as the built-in SideStore does for its
    /// widget, in widget_data.json in the app group.
    static func recordSignature(expiringIn expiry: TimeInterval, renewedAgo renewed: TimeInterval) {
        let record = """
        {"allApps": [{"bundleIdentifier": "\(Bundle.main.bundleIdentifier ?? "")",
                      "expirationDate": \(Date().addingTimeInterval(expiry).timeIntervalSinceReferenceDate),
                      "refreshedDate": \(Date().addingTimeInterval(-renewed).timeIntervalSinceReferenceDate)}]}
        """
        try? Data(record.utf8).write(to: appGroup.appendingPathComponent("widget_data.json"))
    }
}

/// The built-in SideStore's renewal, as LiveContainer loads it with
/// SideStoreSupport (CartoucheRefresh): with it, the System page shows
/// Renew now. Two seconds after it is asked, it renews Cartouche for seven
/// days.
@objc(CartoucheRefresh)
final class GalleryRefresh: NSObject {
    @objc(refreshAllAppsWithProgress:completion:)
    static func refreshAllApps(progress: Progress, completion: @escaping (String?) -> Void) {
        progress.totalUnitCount = 100
        progress.completedUnitCount = 10
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            GalleryState.recordSignature(expiringIn: 7 * 86_400, renewedAgo: 0)
            progress.completedUnitCount = 100
            completion(nil)
        }
    }
}

final class LCAppInfo {
    private let name: String
    private let identifier: String
    private let folder: String
    private let icon: UIImage?
    /// The app's Info.plist, when the scenario gives it one: in the app's
    /// bundle, where LiveContainer leaves it and the launcher reads it.
    var infoPlist: NSMutableDictionary? {
        didSet {
            guard let infoPlist else { return }
            try? FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)
            try? infoPlist.write(to: bundle.appendingPathComponent("Info.plist"))
        }
    }
    var installationDate: Date?

    init(name: String, identifier: String, folder: String, icon: UIImage?) {
        self.name = name
        self.identifier = identifier
        self.folder = folder
        self.icon = icon
    }

    var relativeBundlePath: String? { folder }
    func displayName() -> String? { name }
    func bundleIdentifier() -> String? { identifier }
    /// LiveContainer's own settings for the app (LCAppInfo.plist), never its
    /// Info.plist: the gallery's apps have none.
    func info() -> NSMutableDictionary? { nil }
    func bundlePath() -> String? { infoPlist == nil ? nil : bundle.path }
    private var bundle: URL {
        GalleryState.documents.appendingPathComponent("Applications", isDirectory: true)
            .appendingPathComponent(folder, isDirectory: true)
    }
    func iconIsDarkIcon(_ isDark: Bool) -> UIImage? { icon }
}

final class LCAppModel: ObservableObject, Identifiable, Equatable {
    let appInfo: LCAppInfo

    init(appInfo: LCAppInfo) {
        self.appInfo = appInfo
    }

    var displayName: String { appInfo.displayName() ?? "?" }

    static func == (lhs: LCAppModel, rhs: LCAppModel) -> Bool { lhs === rhs }
}

/// CartoucheGameActions.swift, which installs, starts, uninstalls and copies
/// games with LiveContainer and opens their preferences, as the gallery
/// stands it in: nothing happens, a scenario can show a step in progress,
/// every game has the settings of GallerySettings, kept in memory, and an
/// install, a start or an uninstall says, for the UI tests, which IPA, game
/// or app it was given (GalleryTesting.swift).
@MainActor
final class CartoucheGameActions: ObservableObject {
    static let shared = CartoucheGameActions()

    @Published var work: CartoucheGameWork?
    /// As the app's, what the console tells and asks the player is said
    /// again once it is there (sayChanged).
    @Published var notice: CartoucheGameNotice? { didSet { sayChanged() } }
    @Published var installed: LCAppModel?
    /// The game paused behind the console (work: paused), which saves
    /// before it ends, or not (work: paused-saves), and as it does
    /// (GalleryGameSaving).
    @Published var running: CartoucheRunningGame?
    var savesAsItEnds = false
    @Published var saving: CartoucheRunningGame?
    @Published var switching: CartoucheGameSwitch? { didSet { sayChanged() } }
    @Published var quitQuestion: CartoucheRunningGame? { didSet { sayChanged() } }
    @Published var installQuestion: CartoucheInstallQuestion? { didSet { sayChanged() } }

    /// The files another app opened Cartouche with (GalleryOpenedFile).
    @Published var openedFiles = CartoucheOpenedFiles()

    nonisolated static func takes(_ url: URL) -> Bool { CartoucheImportedFile.isForAGame(url.lastPathComponent) }
    func open(_ url: URL) { openedFiles.add(url, installing: work != nil) }
    func installOpenedFile() {
        guard work == nil, notice == nil, let url = openedFiles.next() else { return }
        install(url)
    }
    func install(_ url: URL) { GalleryTest.install(url, with: self) }
    func install(_ source: CartoucheInstallQuestion.Source, gameFiles image: URL) {
        GalleryTest.install(source, gameFiles: image, with: self)
    }
    func install(stored game: CartoucheStoredGame) {}
    func install(cloud game: CartoucheCloudBuilt) {}
    func installAnyway(_ question: CartoucheInstallQuestion) { installQuestion = nil }
    func dropInstall(_ question: CartoucheInstallQuestion) { installQuestion = nil }
    func closeInstallQuestion() { installQuestion = nil }
    func play(_ app: LCAppModel, showingSettings: Bool = false) { GalleryTest.play(app, with: self) }
    func signAgain(_ bundleId: String) { notice = nil }
    func playAnyway(_ bundleId: String) { notice = nil }
    func resumeRunningGame() {}
    func showConsole() { running?.isInFront = false }
    func askToQuit() { quitQuestion = running }
    func quitRunningGame() {
        quitQuestion = nil
        if savesAsItEnds { saving = running }
    }
    func confirmSwitch(_ change: CartoucheGameSwitch) { switching = nil }

    /// APP runs behind the console, paused there, since a quarter of an hour.
    func showRunningForGallery(_ app: LCAppModel, forController: Bool = false) {
        // On screen first, then paused as the player comes back to the
        // console, which puts the game in focus on the home; FORCONTROLLER,
        // as it lost its last controller.
        running = CartoucheRunningGame(app: app, dataFolder: "gallery", started: Date().addingTimeInterval(-15 * 60),
                                       isInFront: true)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            self.running?.isInFront = false
            self.running?.pausedForController = forController
        }
    }
    func uninstall(_ app: LCAppModel, erasingData: Bool) { GalleryTest.uninstall(app, with: self) }
    func export(_ app: LCAppModel, titleId: String?, then next: (() -> Void)? = nil) {}
    /// Stop, on the card of a step in progress, which asks first when a part
    /// of the game is copied, then goes (CartoucheGameStop.swift).
    func stop() {
        guard let shown = work, shown.canStop else { return }
        if shown.asksToStop || !shown.losesIfStopped { work = nil } else { work?.asksToStop = true }
    }
    func goOn() { work?.asksToStop = false }
    /// A game's saves live in its LiveContainer data folder, which the
    /// gallery has none of, but for the game whose saves a scenario syncs
    /// (work: saves, GallerySaves).
    func saves(of app: LCAppModel) -> CartoucheSaveTarget? { GallerySaves.target(of: app) }
    func savesToImport(of app: LCAppModel) -> CartoucheSaveTarget? { GallerySaves.target(of: app) }
    /// Nor any log, but for the game whose logs a scenario shares (work:
    /// log, GalleryLogs).
    func logs(of app: LCAppModel) -> CartoucheGameLogFolder? { GalleryLogs.folder(of: app) }
    /// Nor any album, but for the game whose pictures a scenario shows
    /// (work: album, GalleryAlbum).
    func album(of app: LCAppModel) -> URL? { GalleryAlbum.folder(of: app) }
    func copySaves(of apps: [LCAppModel]) {}
    /// Nor any app folder a player could delete in Files.
    func forgetGamesGone() {}
    /// Nor any folder to measure: the scenario gives each game its size and
    /// play time (CartoucheGameStats.showForGallery).
    func folders(of app: LCAppModel) -> CartoucheGameFolders? { nil }
    /// Nor anything an install left as Cartouche was closed in its midst.
    static let leftoverGone = Task {}
    /// Nor any install to tell of (CartoucheGameUnfinished.swift).
    static func tellUnfinished() {}
    /// Nor any game to leave out of the iPhone's backups (CartoucheBackup).
    @discardableResult
    static func leaveGamesOutOfBackups(of model: SharedModel) async -> [URL] { [] }
    /// Nor any game that ended in Cartouche's place
    /// (CartoucheGameEndedInPlace.swift).
    static func tellEndInPlace(among apps: [LCAppModel]) {}

    func settings(for app: LCAppModel, tileKey: String) -> CartoucheGameSettingsModel {
        CartoucheGameSettingsModel(name: app.displayName, tileKey: tileKey,
                                   settings: GalleryLanguages.rows ?? CartoucheGameSetting.rows(in: Data(GallerySettings.list.utf8)) ?? [],
                                   fixed: [:], choices: GallerySettings.choices)
    }

    /// Whether Microphone is on among those choices (CartoucheGamePlace).
    func hearsPlayer(_ app: LCAppModel) -> Bool {
        CartoucheGamePlace.hearsPlayer(choices: GallerySettings.choices, fixed: [:])
    }
}

/// CartoucheTelemetry.swift, which reads LiveContainer's apps for the games'
/// sessions, as the gallery stands it in: on, with reports sent, and the
/// last one a game session.
@MainActor
final class CartoucheTelemetry: ObservableObject {
    static let shared = CartoucheTelemetry()
    static let endpoint = URL(string: "https://telemetry.example.workers.dev")
    static let privacyURL = URL(string: "https://github.com/cartouche-app/Cartouche/blob/main/docs/privacy.md")!

    @Published private(set) var isOn = true
    @Published private(set) var lastReport: String? = """
        {"cartouche":"0.9.0","device":"iPhone19,4","fps":{"low5":52,"median":59.9},"game":"0400C3F00006E000",\
        "kind":"session","memory":{"peakMiB":4813},"minutes":35.2}
        """
    @Published private(set) var lastSent: Date? = Date(timeIntervalSince1970: 1_794_300_000)
    @Published private(set) var sent = 42
    @Published private(set) var waiting = 0
    @Published private(set) var isErasing = false

    func start() {}
    func setOn(_ on: Bool) { isOn = on }
    func erase() async -> Bool { true }
    func event(_ name: String, game: String? = nil, fields: [String: CartoucheTelemetryValue] = [:]) {}
    func renewed(fields: [String: CartoucheTelemetryValue]) {}

    /// The app group as the scenario has it (LCSharedUtils appGroupPath),
    /// which Check my installation reads: the gallery's signature and
    /// profile carry none.
    static func appGroupFacts() -> CartoucheAppGroupFacts {
        CartoucheAppGroupFacts(reachable: LCSharedUtils.appGroupPath() != nil, own: CartoucheAppGroupFacts.sideStoreGroup,
                               signed: [], allowed: [], info: Bundle.main.infoDictionary ?? [:])
    }
}

/// A settings list as nxnative writes one into a game (dm/launcher.json,
/// from its settings.tsv, at its commit b6652858 of 11 December 2026), for
/// a Switch 2 game drawn with NVN, played in handheld mode, and a player's
/// choices: a lower render scale, a dead zone of 15% on the right stick and
/// a limit of 12000 shaders at startup, a share and a count Cartouche
/// writes in the player's digits (CartoucheSettingNumber.swift). Frame
/// generation shows with 30 fps only, which a scenario chooses
/// (frame-generation), and TV resolution while docked. Stretch the
/// picture, Cartouche's own, is off until a scenario turns it on (stretch).
enum GallerySettings {
    static let choices = GalleryChoices(["launcher.DM_RENDER_SCALE": "0.85", "launcher.DM_STICK_DEADZONE_R": "15",
                                         "launcher.DM_PSO_WARM_MAX": "12000"])

    /// The player chose 30 fps, and Frame generation with it (nxnative's
    /// 55d32282, 2 December 2026).
    static func generateFrames() {
        choices.set("30", forKey: "launcher.DM_FPS_TARGET")
        choices.set("1", forKey: "launcher.DM_FRAMEGEN")
    }

    /// The player lets the game hear them (nxnative's 384f7c91, 27 December
    /// 2026).
    static func hearPlayer() {
        choices.set("1", forKey: "launcher." + CartoucheGamePlace.microphone)
    }

    /// The player stretches the game's picture to fill the screen in
    /// landscape (CartoucheStretchedPicture).
    static func stretchPicture() {
        CartoucheStretchedPicture.choose(true, in: choices)
    }

    /// The player aims with the right stick, in place of a gyroscope
    /// (CartoucheMotion).
    static func aimWithRightStick() {
        CartoucheMotion.choose(.rightStick, in: choices)
    }

    static let list = """
    {"schema": 1, "settings": [
      {"env": "DM_FPS_TARGET", "kind": "choice", "section": "Game", "label": "Frame rate", "note": "", "default": "60",
       "options": [["30", "30 fps"], ["60", "60 fps"]], "level": "basic"},
      {"env": "DM_FRAMEGEN", "kind": "toggle", "section": "Game", "label": "Frame generation",
       "note": "Shows 60 frames a second while the game draws 30 by synthesizing a frame between each two presents. Less work and heat than 60 fps, with more input delay than real 60; fast motion can smear.",
       "default": "0", "on": "1", "off": "0", "needs": "DM_FPS_TARGET=30"},
      {"env": "DM_RENDER_SCALE", "kind": "range", "section": "Game", "label": "Render scale", "note": "", "default": "1.0",
       "min": 0.5, "max": 1.0, "step": 0.05, "base": {"docked": [1920, 1080], "handheld": [1280, 720]}, "level": "basic"},
      {"env": "DM_OPMODE", "kind": "choice", "section": "Game", "label": "Console mode", "note": "", "default": "0",
       "options": [["1", "Docked"], ["0", "Handheld"]], "level": "basic"},
      {"env": "DM_DISPLAY_RES", "kind": "choice", "section": "Game", "label": "TV resolution",
       "note": "Higher renders more pixels: slower and warmer.", "default": "auto", "needs": "DM_OPMODE=1",
       "options": [["auto", "Automatic"], ["720", "720p"], ["1080", "1080p"], ["1440", "1440p"], ["2160", "4K"]]},
      {"env": "DM_PRESENT_UPSCALE", "kind": "choice", "section": "Game", "label": "Upscaling",
       "note": "Uses more GPU time and can increase heat.", "default": "off", "options": [["off", "Standard"], ["metalfx", "MetalFX"]]},
      {"env": "DM_HDR", "kind": "choice", "section": "Game", "label": "HDR",
       "note": "Brighter picture on an HDR (EDR) screen. A brighter screen uses more power.", "default": "0",
       "options": [["0", "Off"], ["1", "BT.2446"], ["2", "Game's HDR"]]},
      {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "note": "", "default": "fr",
       "options": [["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"],
                   ["de", "German"], ["es", "Spanish"], ["it", "Italian"], ["fr-CA", "Canadian French"]], "level": "basic"},
      {"env": "DM_AUDIO_MUTE", "kind": "toggle", "section": "Game", "label": "Mute sound", "note": "", "default": "0",
       "on": "1", "off": "0"},
      {"env": "DM_VIEWPORT_CUSTOM", "kind": "toggle", "section": "Game", "label": "Custom viewport",
       "note": "Sizes and moves the landscape picture while keeping its shape and the touch controls in place.",
       "default": "0", "on": "1", "off": "0"},
      {"env": "DM_VIEWPORT_SCALE", "kind": "range", "section": "Game", "label": "Picture size", "note": "Relative to Fit, in landscape.",
       "default": "1.00", "min": 0.6, "max": 1.0, "step": 0.05, "needs": "DM_VIEWPORT_CUSTOM=1"},
      {"env": "DM_VIEWPORT_X", "kind": "range", "section": "Game", "label": "Horizontal position",
       "note": "Negative moves left; positive moves right.", "default": "0", "min": -1.0, "max": 1.0, "step": 0.25,
       "needs": "DM_VIEWPORT_CUSTOM=1"},
      {"env": "DM_VIEWPORT_Y", "kind": "range", "section": "Game", "label": "Vertical position",
       "note": "Negative moves up; positive moves down.", "default": "0", "min": -1.0, "max": 1.0, "step": 0.25,
       "needs": "DM_VIEWPORT_CUSTOM=1"},
      {"env": "DM_ROTATION", "kind": "choice", "section": "Game", "label": "Rotation", "note": "", "default": "auto",
       "options": [["auto", "Automatic"], ["landscape", "Landscape"], ["portrait", "Portrait"]]},
      {"env": "DM_SHOW_FPS", "kind": "toggle", "section": "Game", "label": "Frame-rate counter", "note": "", "default": "0"},
      {"env": "DM_TOUCH_HAPTICS", "kind": "toggle", "section": "Controls", "label": "Touch feedback", "note": "", "default": "1"},
      {"env": "DM_MENU_BUTTON", "kind": "choice", "section": "Controls", "label": "Menu button", "note": "", "default": "dim",
       "options": [["dim", "Dimmed"], ["fade", "Auto-hide"], ["off", "Off"]]},
      {"env": "DM_RUMBLE", "kind": "toggle", "section": "Controls", "label": "Game rumble", "note": "", "default": "1", "level": "basic"},
      {"env": "DM_RUMBLE_GAIN", "kind": "range", "section": "Controls", "label": "Rumble strength", "note": "", "default": "1.0",
       "min": 0, "max": 16, "step": 0.5, "needs": "DM_RUMBLE=1"},
      {"env": "DM_RUMBLE_MIN", "kind": "range", "section": "Controls", "label": "Rumble cutoff", "note": "", "default": "0",
       "min": 0, "max": 0.9, "step": 0.05},
      {"env": "DM_PAD_PRESS_TO_JOIN", "kind": "toggle", "section": "Controls", "label": "Press a button to join", "note": "",
       "default": "0", "on": "1", "off": "0"},
      {"env": "DM_PAD_LETTERS", "kind": "toggle", "section": "Controls", "label": "Buttons by letter", "note": "",
       "default": "0", "on": "1", "off": "0"},
      {"env": "DM_STICK_DEADZONE_L", "kind": "choice", "section": "Controls", "label": "Left stick dead zone", "note": "",
       "default": "default", "options": [["default", "Default"], ["0", "Off"], ["5", "5%"], ["10", "10%"], ["15", "15%"], ["20", "20%"], ["25", "25%"],
                   ["30", "30%"], ["40", "40%"], ["50", "50%"]]},
      {"env": "DM_STICK_DEADZONE_R", "kind": "choice", "section": "Controls", "label": "Right stick dead zone", "note": "",
       "default": "default", "options": [["default", "Default"], ["0", "Off"], ["5", "5%"], ["10", "10%"], ["15", "15%"], ["20", "20%"], ["25", "25%"],
                   ["30", "30%"], ["40", "40%"], ["50", "50%"]]},
      {"env": "DM_SW2", "kind": "toggle", "section": "Controls", "label": "Switch 2 controllers",
       "note": "Plays Joy-Con 2 and Pro Controller 2 over Bluetooth: hold Sync on one during the game to pair it (on iPhone and iPad, after each start). The system asks once for Bluetooth access.",
       "default": "0", "on": "1", "off": "0"},
      {"env": "DM_NETWORK", "kind": "toggle", "section": "Controls", "label": "LAN play",
       "note": "Finds other players on the same Wi-Fi. For Ethernet, enter peer addresses. The system asks for local network access when this is turned on. If a player does not appear, add their address.",
       "default": "off", "on": "lan", "off": "off", "level": "basic"},
      {"env": "DM_MIC", "kind": "toggle", "section": "Controls", "label": "Microphone",
       "note": "Lets the game hear your microphone. The system asks for access when you launch with this enabled.",
       "default": "0", "on": "1", "off": "0", "level": "basic"},
      {"env": "DM_MIC_GAIN", "kind": "range", "section": "Controls", "label": "Microphone gain", "note": "", "default": "1",
       "needs": "DM_MIC=1", "min": 1.0, "max": 8.0, "step": 0.5},
      {"env": "DM_PRESENT_SNAP", "kind": "toggle", "section": "Performance", "label": "Frame buffering",
       "note": "Up to one frame more display latency.", "default": "1"},
      {"env": "DM_PSO_MTL4", "kind": "toggle", "section": "Performance", "label": "Metal 4 pipelines",
       "note": "Keeps a pipeline archive; uses more memory.", "default": "1"},
      {"env": "DM_PSO_PREBUILD", "kind": "toggle", "section": "Performance", "label": "Pipeline prebuild",
       "note": "The first start waits a few minutes for it, once.", "default": "1", "needs": "DM_PSO_MTL4=1"},
      {"env": "DM_PSO_WARM_MAX", "kind": "choice", "section": "Performance", "label": "Startup shader limit",
       "note": "Caps how many shaders prepare before the first frame (your device's list warms first and memory limits still stop prewarm early even with No limit). Lower values save startup time and memory, with more shader compilation during play.",
       "default": "0", "options": [["0", "No limit"], ["3000", "3000"], ["6000", "6000"], ["12000", "12000"], ["20000", "20000"], ["30000", "30000"]]},
      {"env": "DM_NVN_ENC_THREAD", "kind": "toggle", "section": "Performance", "label": "Encode thread", "note": "", "default": "1"},
      {"env": "DM_FPS_HOLD", "kind": "toggle", "section": "Performance", "label": "Hold frames when late", "note": "", "default": "on",
       "on": "on", "off": "off"},
      {"env": "DM_METAL_HUD", "kind": "toggle", "section": "Performance", "label": "Performance HUD", "note": "", "default": "0"}
    ]}
    """
}

/// A game's preferences, in memory.
final class GalleryChoices: CartoucheGameChoices {
    private var values: [String: Any]

    init(_ values: [String: Any]) {
        self.values = values
    }

    func string(forKey key: String) -> String? { values[key] as? String }
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

public enum LCTabIdentifier: Hashable {
    case games
    case sources
    case apps
    case system
    case tweaks
    case settings

    static var initial: LCTabIdentifier { .games }
}

final class SharedModel: ObservableObject {
    @Published var selectedTab: LCTabIdentifier = .games
    @Published var deepLink: URL?
    @Published var apps: [LCAppModel] = []
}

/// LiveContainer's holder of its model, whose apps Siri and Shortcuts name
/// (CartoucheShortcuts.swift): the gallery shows this model.
final class DataManager {
    static let shared = DataManager()
    let model = SharedModel()
}

extension UTType {
    static let ipa = UTType(filenameExtension: "ipa")!
}

enum LCUtils {
    static func certificateData() -> Data? { GalleryState.setupDone ? Data([0x30]) : nil }
    static func getCertTeamId(withKeyData data: Data, password: String) -> String? { nil }
    /// The signer the games are signed with, asked of a .p12 iOS does not
    /// open: in the gallery, it does not load, and what iOS answered stands.
    static func getCertificate(withKeyData data: Data, password: String, status: UnsafeMutablePointer<Int32>) -> Data? {
        status.pointee = -1
        return nil
    }
    static var appGroupUserDefault: UserDefaults { .standard }
    static func validateJITLessSetup(completionHandler: @escaping (Bool, Error?) -> Void) {
        DispatchQueue.main.async { completionHandler(!GalleryState.certificateRefused, nil) }
    }
}

enum LCSharedUtils {
    static func setCartoucheSigningCandidate(_ material: [String: Any]?) {}
    static func certificatePassword() -> String? { GalleryState.setupDone ? "" : nil }
    static func appGroupPath() -> URL? { GalleryState.appGroupMissing ? nil : GalleryState.appGroup }
}

struct LCPath {
    static var docPath: URL { GalleryState.documents }
}

/// The icon of a game the player imported, and a cover of the player's
/// own. The gallery draws them from the game's initials and name, never
/// the game's own art.
enum GalleryIcon {
    /// A cover of the player's own, upright as a game case: the game's name
    /// on bands of its colours, as a player might make one.
    static func cover(name: String, key: String, width: CGFloat = 600) -> UIImage {
        let height = width / CartoucheTheme.labelAspect
        let colors = CartoucheTheme.colors(for: key + "-own")
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            let cg = context.cgContext
            UIColor(colors.dark).setFill()
            cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
            for band in 0..<6 {
                UIColor(colors.light).withAlphaComponent(0.16 + 0.1 * CGFloat(band % 3)).setFill()
                let y = height * (0.18 + 0.11 * CGFloat(band))
                UIBezierPath(roundedRect: CGRect(x: -width * 0.1, y: y, width: width * 1.2, height: height * 0.06),
                             cornerRadius: height * 0.03).fill()
            }
            UIColor.white.withAlphaComponent(0.85).setFill()
            UIBezierPath(ovalIn: CGRect(x: width * 0.58, y: height * 0.06, width: width * 0.3, height: width * 0.3)).fill()
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .left
            let font = UIFont.systemFont(ofSize: width * 0.12, weight: .heavy)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: UIColor.white, .paragraphStyle: paragraph,
            ]
            (name as NSString).draw(in: CGRect(x: width * 0.08, y: height * 0.7, width: width * 0.84, height: height * 0.28),
                                    withAttributes: attributes)
        }
    }

    static func make(name: String, key: String, side: CGFloat = 512) -> UIImage {
        let colors = CartoucheTheme.colors(for: key)
        let words = name.split { !$0.isLetter && !$0.isNumber }
            .filter { !["the", "of", "and"].contains($0.lowercased()) }
        let initials = String(words.prefix(3).compactMap(\.first)).uppercased()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let cg = context.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let gradient = CGGradient(colorsSpace: space,
                                      colors: [UIColor(colors.light).cgColor, UIColor(colors.dark).cgColor] as CFArray,
                                      locations: [0, 1])!
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: side, y: side), options: [])
            UIColor.white.withAlphaComponent(0.18).setFill()
            UIBezierPath(ovalIn: CGRect(x: side * 0.45, y: -side * 0.2, width: side * 0.9, height: side * 0.9)).fill()
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let font = UIFont.systemFont(ofSize: side * (initials.count > 2 ? 0.26 : 0.34), weight: .black)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: UIColor.white, .paragraphStyle: paragraph,
            ]
            let height = font.lineHeight
            (initials as NSString).draw(in: CGRect(x: 0, y: (side - height) / 2, width: side, height: height),
                                        withAttributes: attributes)
        }
    }
}
