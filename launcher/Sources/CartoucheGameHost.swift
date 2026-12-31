//
//  CartoucheGameHost.swift
//  Cartouche
//
//  A game that runs behind the console instead of in Cartouche's place
//  (docs/decisions.md, 38). LiveContainer starts it in its LiveProcess
//  extension, a process of its own, and shows the game's scene in a view
//  controller of Cartouche's, AppSceneViewController, as its multitasking
//  windows do. Cartouche shows it full screen, in a window of its own over
//  the console, so that the console stays open under the game:
//
//  - the Home button at the bottom of the screen, the Home button of a
//    controller, and both its sticks pressed in together for a second,
//    show the console and pause the game (from iOS 27, iOS keeps the
//    controller's Home button of a game behind the console for Apple's
//    Games: CartoucheHomeHold, docs/decisions/180.md): its scene goes to the
//    background, as when the player leaves an app, where nxnative pauses
//    the game, its sound and its GPU work (front_ios.m), and the console
//    asks for the keyboard, which brings it the controllers back
//    (CartoucheConsoleKeyboard, docs/decisions/189.md); the controller's
//    Home button again, or Resume on the console, brings it back. The Home
//    button on screen fades away a few seconds after the game shows, and a
//    touch on its place brings it back (CartoucheGameScreen);
//  - a game that loses its last controller while the player plays shows
//    the console too, paused, 3 seconds later, which says that the
//    controller disconnected; a controller that connects again brings it
//    back, as Resume does (CartoucheControllerPause, docs/decisions/166.md);
//  - Quit, on the console, stops the game's process, once a game that keeps
//    progress in memory has saved it, on screen under a card that says so
//    (CartoucheGameSaving, docs/decisions/262.md); a game quit by its own
//    button, as nxnative's in-game menu has, ends its process itself, and
//    the console comes back without a word (CartoucheGameExit);
//  - a game that iOS stops comes back to the console, which says why when
//    it can tell (CartoucheGameActions.gameDidEnd), and so does one whose
//    process LiveProcess ended on an error, with that error.
//
//  The game's own process measures its memory, and posts the presses of a
//  controller's Home button while the game has the controller, and
//  whether it has controllers, as one connects or goes and as the game
//  comes on screen (launcher/LiveProcessSupport/CartoucheGuest.m). It asks for the
//  keyboard, without showing one, while the game is on screen: iOS hands
//  a controller's presses to the process that has the keyboard, and
//  nothing in a game started without nxnative's settings screen asked for
//  it (CartoucheGuestControllers.m). It notes the last press that reached
//  it, which the journal says once, as the game pauses or ends, and, while
//  a scene of the game's is on a TV, whether the game's picture is there,
//  which the journal says too, then and a few seconds after that scene
//  opens and as the TV goes (CartoucheTV.swift).
//

import AVFAudio
import Combine
import UIKit

@available(iOS 18.0, *)
@MainActor
final class CartoucheGameHost {
    static let shared = CartoucheGameHost()

    private(set) var app: LCAppModel?
    /// On screen, rather than paused behind the console.
    private(set) var isInFront = false
    private var scene: AppSceneViewController?
    private var window: UIWindow?
    private weak var consoleWindow: UIWindow?
    private var screen: CartoucheGameScreen?
    private var starting: CheckedContinuation<Void, Error>?
    /// The game's data folder, which its process is named after.
    private var dataFolder = ""
    /// Where the quit the player asked for is.
    private enum Quitting {
        /// The game's process was asked whether the game saves first.
        case asked
        /// It does: it runs again, on screen, under a card that says so.
        case saving
        /// The game's process ends.
        case ending
    }
    private var quitting: Quitting?
    private var quitWait: Task<Void, Never>?
    /// The game runs under the console's card, to save before it ends.
    private var runsToSave = false
    /// The game's scene is in the foreground: on screen, or as it saves
    /// before it ends.
    private var runs: Bool { isInFront || runsToSave }
    private var lastHome = Date.distantPast
    /// Both sticks of a controller pressed in together, as the game's
    /// process says (CartoucheGuest.m): held a second, they show the
    /// console, as the Home button does (CartoucheHomeHold).
    private var sticksHold = CartoucheHomeHold()
    private var sticksHoldWait: Task<Void, Never>?
    private var listensToHome = false
    private var homePresses: AnyCancellable?
    private var activation: NSObjectProtocol?
    private let calls = CartoucheGameSceneCalls()
    /// Cartouche's scene accessories, which ask iOS for the TV while the
    /// game runs (CartoucheTV.swift), with the view controllers they are
    /// on.
    private(set) var tvAccessories: [(controller: UIViewController, registration: AnyObject)] = []
    /// The game's own scene on the TV, which LiveContainer opened in the
    /// game's process.
    private(set) var gameOnTV: UIViewController?
    private var screenWatch: [NSObjectProtocol] = []
    /// The scene's capture state, watched while the game runs
    /// (watchScreens).
    private var captureWatch: (scene: UIWindowScene, registration: any UITraitChangeRegistration)?
    /// Whether the journal says yet that the controller's presses reach the
    /// game.
    private var notedControllerPresses = false
    /// What the journal said last of the game's picture on the TV, as the
    /// game's process sees its scene there.
    private var notedPictureOnTV: Bool?
    /// Follows the game's Rotation in its process's readings, for a game
    /// that has nxnative's Rotation (followRotation).
    private var rotationWatch: Task<Void, Never>?

    private init() {}

    // MARK: Start

    /// Starts APP, from its bundle folder BUNDLE with its data folder
    /// DATAFOLDER, on screen over the console, its screen turned as its
    /// ROTATION says, nxnative's setting, nil for a game built before
    /// nxnative had it (CartoucheGameRotation.starting). Returns once its
    /// process runs, or throws, and then nothing of it is left.
    func start(_ app: LCAppModel, bundle: String, dataFolder: String, rotation: CartoucheGameRotation? = nil) async throws {
        guard self.app == nil, let host = Self.hostScene() else { throw CartoucheGameHostError() }
        self.app = app
        self.dataFolder = dataFolder
        quitting = nil
        consoleWindow = host.keyWindow
        // The game's process asks for the keyboard as it comes on screen.
        CartoucheConsoleKeyboard.leave()

        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let screen = CartoucheGameScreen(allowed: Self.orientations(of: app, isPad: isPad),
                                         laysOutUpright: Self.laysOutUpright(app), isPad: isPad) { [weak self] in
            self?.showConsole()
        }
        followsRotation = rotation != nil
        if let rotation, rotation != .automatic {
            screen.rotation = rotation
            CartoucheReports.note(app.displayName + ": its Rotation, " + rotation.rawValue + ", turns its screen")
        }
        let window = UIWindow(windowScene: host)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        window.backgroundColor = .black
        window.rootViewController = screen
        window.alpha = 0
        window.makeKeyAndVisible()
        self.window = window
        self.screen = screen
        isInFront = true
        // A TV shows the game alone from now on, never the iPhone's screen.
        CartoucheTV.shared.card.show(app)
        CartoucheTV.shared.host = self
        askForTheTV(from: [consoleWindow?.rootViewController, screen])
        watchScreens(in: host)
        guardTheTV()
        UIView.animate(withDuration: 0.25) { window.alpha = 1 }
        screen.rotate()
        // The player may play with a controller alone: the iPhone must not
        // lock meanwhile. iOS asks Cartouche, which is on screen.
        UIApplication.shared.isIdleTimerDisabled = true
        listenToHome()
        // Before the game looks for the other players: iOS may refuse the
        // local network to its process without asking (CartoucheLanPlay).
        if CartoucheGameActions.shared.looksForPlayers(app) {
            CartoucheReports.note(app.displayName + ": starts with LAN play on")
            CartoucheLanPlay.askForNetwork()
        }

        do {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                starting = continuation
                // As LiveContainer opens a window for a game
                // (LCUtils.launchMultitaskGuestApp): it starts the process.
                let made: AppSceneViewController? = AppSceneViewController(bundleId: bundle, dataUUID: dataFolder, delegate: calls)
                guard let made else {
                    // LiveContainer has said why, or says it in a moment.
                    Task { [weak self] in self?.failStart(CartoucheGameHostError()) }
                    return
                }
                scene = made
                screen.embed(made)
            }
        } catch {
            if let scene, scene.isAppRunning {
                scene.terminate()
            }
            tearDown()
            throw error
        }
        // The controller's way back: its Home button opens Apple's Games
        // from iOS 27, both its sticks held in bring the console.
        if CartoucheGamepad.shared.hasSticksToHold {
            screen.showHint(CartoucheText.sticksHoldHint)
        }
        followControllers(of: app)
    }

    fileprivate func failStart(_ error: Error) {
        guard let starting else { return }
        self.starting = nil
        starting.resume(throwing: error)
    }

    fileprivate func didInitialize(_ error: Error?) {
        if let error {
            failStart(error)
        } else if let starting {
            self.starting = nil
            starting.resume()
        }
    }

    /// The game's scene is about to show: it fills the screen, and follows
    /// it as it turns or as the iPhone Duo folds.
    fileprivate func sceneWillShow(_ vc: AppSceneViewController) {
        if let content = vc.contentView {
            content.frame = vc.view.bounds
            content.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        }
        screen?.gameShows()
        if !isInFront {
            setGameForeground(false)
        }
        CartoucheTV.shared.card.status = isInFront ? .playing : .paused
        openGameOnTV()
        guard let app else { return }
        let pid = Int(vc.pid)
        // The game's process writes its first reading as it starts: then
        // the limit iOS set for it is known, before the game is under way.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, self.app === app, let reading = CartoucheGameMemoryReading.last(pid: pid) else { return }
            CartoucheGameActions.shared.gameMeasured(app, reading: reading)
        }
        watchRotation(of: app, pid: pid)
    }

    // MARK: The game's Rotation

    /// Whether the game has nxnative's Rotation, whose choice its process
    /// says in its readings.
    private var followsRotation = false

    /// How often the screen looks at the game's Rotation in its process's
    /// readings, which it writes every 2 seconds (CartoucheGuest.m): a
    /// choice in nxnative's in-game menu turns the screen within 3 seconds.
    static let rotationCheck: Duration = .seconds(1)

    /// Follows the Rotation of APP, whose process is PID, while it runs: a
    /// choice in nxnative's in-game menu turns the game's own view
    /// controllers, in its process, but Cartouche turns the screen behind
    /// the console (docs/decisions/173.md).
    private func watchRotation(of app: LCAppModel, pid: Int) {
        rotationWatch?.cancel()
        guard followsRotation else { return }
        rotationWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.rotationCheck)
                guard let self, self.app === app else { return }
                self.followRotation(in: CartoucheGameMemoryReading.last(pid: pid))
            }
        }
    }

    /// The game's Rotation, as its process says it in READING, turns the
    /// screen, once it changed: at once while the game is on screen, as it
    /// shows again otherwise (showGame). A reading that says none, the
    /// game's process having no DM_ROTATION, changes nothing.
    func followRotation(in reading: CartoucheGameMemoryReading?) {
        guard followsRotation, let screen, let value = reading?.rotation else { return }
        let rotation = CartoucheGameRotation(value)
        guard rotation != screen.rotation else { return }
        screen.rotation = rotation
        if let app {
            CartoucheReports.note(app.displayName + ": its Rotation is now " + rotation.rawValue)
        }
        if isInFront {
            screen.rotate()
        }
    }

    // MARK: The console and the game

    /// The console over the game, which pauses; FORCONTROLLER, as the game
    /// lost its last controller (CartoucheControllerPause), which the
    /// console then says.
    func showConsole(forController: Bool = false) {
        guard app != nil, isInFront, quitting == nil, let window else { return }
        if let scene {
            let reading = CartoucheGameMemoryReading.last(pid: Int(scene.pid))
            noteControllerPresses(in: reading)
            notePictureOnTV(in: reading)
        }
        isInFront = false
        // The console turns as the iPad is held: the game's screen lets go
        // of the way it was turned.
        screen?.isInFront = false
        setGameForeground(false)
        showOnTV(inFront: false)
        CartoucheGamepad.shared.gameInFront = false
        UIView.animate(withDuration: 0.2) { window.alpha = 0 }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(220))
            guard let self, !self.runs, self.window === window else { return }
            window.isHidden = true
            // Again, once the game's window has gone.
            if let consoleWindow = self.consoleWindow {
                CartoucheConsoleKeyboard.take(in: consoleWindow, from: window)
            }
            // The console turns as the iPhone is held, now that the game's
            // window, which turns as the game allows, has gone.
            self.consoleWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        backToConsole()
        // The keyboard, and the controllers with it, back to the console,
        // which the game's process lets go of as its scene resigns active
        // (CartoucheConsoleKeyboard).
        if let consoleWindow {
            CartoucheConsoleKeyboard.take(in: consoleWindow, from: window)
        }
        CartoucheControllerPause.shared.gameMoved(inFront: false)
        CartoucheGameActions.shared.gameDidMove(inFront: false, forController: forController)
    }

    /// The game again, where the player left it.
    func showGame() {
        guard app != nil, !isInFront, let window, let screen,
              // A game the player quits does not come back.
              quitting == nil,
              // Cartouche's own work, the start of this game or an install,
              // shows on the console until it ends.
              CartoucheGameActions.shared.work == nil else { return }
        isInFront = true
        // The game's process asks for the keyboard again as its scene
        // activates.
        CartoucheConsoleKeyboard.leave()
        // Before the game shows again: hidden from a TV that mirrors the
        // iPhone, until iOS hands Cartouche that TV again.
        guardTheTV()
        window.isHidden = false
        window.makeKey()
        UIView.animate(withDuration: 0.2) { window.alpha = 1 }
        screen.isInFront = true
        screen.rotate()
        // The way back shows for a while as the game comes back.
        screen.showHome()
        setGameForeground(true)
        showOnTV(inFront: true)
        CartoucheGamepad.shared.gameInFront = true
        UIApplication.shared.isIdleTimerDisabled = true
        CartoucheControllerPause.shared.gameMoved(inFront: true)
        CartoucheGameActions.shared.gameDidMove(inFront: true)
    }

    /// A press of a controller's Home button, from Cartouche's controller or
    /// from the game's process: the console over the game, or the game
    /// again. Both may see the same press.
    func homePressed() {
        guard app != nil, Date().timeIntervalSince(lastHome) > 0.6 else { return }
        lastHome = Date()
        if isInFront {
            showConsole()
        } else {
            showGame()
        }
    }

    /// The game's process says that both sticks of a controller came down,
    /// pressed in (HELD), or that one came up: held a second while the game
    /// is on screen, they show the console.
    func sticksHeld(_ held: Bool) {
        guard app != nil else { return }
        sticksHold.changed(held: held, now: Date())
        sticksHoldWait?.cancel()
        sticksHoldWait = nil
        guard held, isInFront else { return }
        sticksHoldWait = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CartoucheHomeHold.delay + 0.05))
            guard let self, !Task.isCancelled, self.isInFront, self.sticksHold.check(now: Date()) else { return }
            self.lastHome = Date()
            if let app = self.app {
                CartoucheReports.note(app.displayName + ": both sticks held in, the console shows")
            }
            self.showConsole()
        }
    }

    // MARK: The way out

    /// Quits the game, ASKING its process first whether the game saves
    /// before it ends (CartoucheGameQuit.m, docs/decisions/262.md): one
    /// that does not, as most, ends at once, and so does one whose process
    /// does not answer.
    func quit(asking: Bool = true) {
        guard let scene, let app, quitting == nil else { return }
        guard asking, scene.isAppRunning else { return end() }
        quitting = .asked
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName((Self.quitNotification + dataFolder) as CFString), nil, nil, true)
        quitWait = Task { [weak self] in
            guard (try? await CartoucheMoment.wait(CartoucheGameSaving.answer)) != nil,
                  let self, self.quitting == .asked else { return }
            CartoucheReports.note(app.displayName + ": quit, its process does not say whether it saves first")
            self.end()
        }
    }

    /// The game's process says that the game saves before it ends, which it
    /// does only while it runs: its screen comes back over the console,
    /// under a card that says so, for as long as the game takes, 16 seconds
    /// at most. The console stays where it is, and takes no press of a
    /// controller meanwhile.
    fileprivate func gameSaves() {
        guard quitting == .asked, let app, let window, let screen else { return }
        quitting = .saving
        runsToSave = true
        CartoucheReports.note(app.displayName + ": quit, it saves before it ends")
        screen.coverWhileItSaves(name: app.displayName,
                                 turns: consoleWindow?.rootViewController?.supportedInterfaceOrientations ?? .all) { [weak self] in
            guard let self, self.quitting == .saving else { return }
            CartoucheReports.note(app.displayName + ": the player does not wait for it to save")
            self.end()
        }
        guardTheTV()
        window.isHidden = false
        UIView.animate(withDuration: 0.2) { window.alpha = 1 }
        setGameForeground(true)
        showOnTV(inFront: true)
        CartoucheGamepad.shared.gameInFront = true
        quitWait?.cancel()
        quitWait = Task { [weak self] in
            // Only while Cartouche is on screen: behind another app, the
            // game sleeps too.
            var left = CartoucheGameSaving.patience
            while left > 0 {
                guard (try? await CartoucheMoment.wait(1)) != nil, let self, self.quitting == .saving else { return }
                if UIApplication.shared.applicationState != .background { left -= 1 }
            }
            CartoucheReports.note(app.displayName + ": it has not saved in time")
            self?.end()
        }
    }

    /// The game's process says that the game may end: it saves nothing as it
    /// ends, or it has saved.
    fileprivate func gameMayEnd() {
        guard let app, quitting == .asked || quitting == .saving else { return }
        if quitting == .saving { CartoucheReports.note(app.displayName + ": it saved") }
        end()
    }

    /// Stops the game's process. LiveContainer says when it has gone; if it
    /// does not, Cartouche cleans up after six seconds.
    private func end() {
        guard let scene else { return }
        quitting = .ending
        quitWait?.cancel()
        quitWait = nil
        if scene.isAppRunning {
            scene.terminate()
        } else {
            scene.appTerminationCleanUp()
        }
        Task { [weak self, weak scene] in
            try? await Task.sleep(for: .seconds(6))
            guard let self, let scene, self.scene === scene else { return }
            scene.appTerminationCleanUp()
        }
    }

    /// Paused behind the console, the game's scene is in the background, as
    /// an app the player left: LiveContainer's own way to set it
    /// (AppSceneViewController setBackgroundNotificationEnabled:).
    private func setGameForeground(_ foreground: Bool) {
        scene?.presenter?.scene?.updateSettings { settings in
            guard let settings else { return }
            settings.setValue(foreground, forKey: "foreground")
            if foreground {
                settings.deactivationReasons = 0
            }
        }
    }

    /// Cartouche comes back to the screen: a paused game stays in the
    /// background, and over a game on screen, the Home button shows for a
    /// while, as the game comes back.
    private func cameBack() {
        keepPaused()
        if app != nil, isInFront {
            screen?.showHome()
        }
    }

    /// iOS may bring the game's scene back with Cartouche's when Cartouche
    /// comes back to the screen: a paused game stays in the background.
    private func keepPaused() {
        guard app != nil, !runs else { return }
        setGameForeground(false)
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, self.app != nil, !self.runs else { return }
            self.setGameForeground(false)
        }
    }

    private func listenToHome() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheGameHost.shared.homePressed() }
            },
            "CartoucheGameHome.\(dataFolder)" as CFString,
            nil,
            .deliverImmediately)
        // Both sticks of a controller pressed in together, and one let go.
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheGameHost.shared.sticksHeld(true) }
            },
            (Self.sticksHoldNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheGameHost.shared.sticksHeld(false) }
            },
            (Self.sticksHoldEndNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        // What the game's process says of its controllers.
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheControllerPause.shared.gameSays(hasControllers: true) }
            },
            (Self.controllersNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheControllerPause.shared.gameSays(hasControllers: false) }
            },
            (Self.noControllersNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        // What the game's process says of a quit (quit).
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheGameHost.shared.gameSaves() }
            },
            (Self.savesNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheGameHost.shared.gameMayEnd() }
            },
            (Self.endsNotification + dataFolder) as CFString,
            nil,
            .deliverImmediately)
        listensToHome = true
        let gamepad = CartoucheGamepad.shared
        gamepad.holdsHome = true
        gamepad.gameInFront = true
        homePresses = gamepad.homePresses.sink { [weak self] in
            self?.homePressed()
        }
        activation = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil,
                                                            queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
    }

    private func stopListeningToHome() {
        if listensToHome {
            CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                                    Unmanaged.passUnretained(self).toOpaque())
            listensToHome = false
        }
        homePresses = nil
        if let activation {
            NotificationCenter.default.removeObserver(activation)
        }
        activation = nil
        let gamepad = CartoucheGamepad.shared
        gamepad.holdsHome = false
        gamepad.gameInFront = false
    }

    fileprivate func sceneSettingsChanged(_ vc: AppSceneViewController, settings: UIMutableApplicationSceneSettings,
                                          context: Any?) {
        guard vc === scene else { return }
        let cartoucheInForeground = (settings.value(forKey: "foreground") as? Bool) ?? true
        settings.interruptionPolicy = 0
        if !runs {
            settings.setValue(false, forKey: "foreground")
        }
        vc.presenter?.scene?.updateSettings(settings, withTransitionContext: context, completion: nil)
        // The game's scene on the TV follows Cartouche into the background
        // and back, as its own scene does.
        if gameOnTV != nil {
            vc.setExternalDisplaySceneForeground(runs && cartoucheInForeground)
        }
    }

    // MARK: The controllers

    /// The Darwin notifications the game's process posts, followed by its
    /// data folder, as it has controllers or none (CartoucheGuest.m).
    static let controllersNotification = "CartoucheGameControllers."
    static let noControllersNotification = "CartoucheGameNoControllers."
    /// The Darwin notifications the game's process posts, followed by its
    /// data folder, as both sticks of a controller come down, pressed in,
    /// and as one comes up (CartoucheGuest.m).
    static let sticksHoldNotification = "CartoucheGameHomeHold."
    static let sticksHoldEndNotification = "CartoucheGameHomeHoldEnd."
    /// The Darwin notification Cartouche posts, followed by the game's data
    /// folder, as the player quits the game, and the two its process
    /// answers with: the game saves first, and it may end
    /// (CartoucheGameQuit.m).
    static let quitNotification = "CartoucheGameQuit."
    static let savesNotification = "CartoucheGameSaves."
    static let endsNotification = "CartoucheGameEnds."

    /// From now on, until APP ends: should it lose its last controller on
    /// screen, the console over it, which says so; a controller that
    /// connects again brings it back (CartoucheControllerPause). Each pause
    /// for the controller goes in the journal and the measurements, with
    /// how it ended.
    private func followControllers(of app: LCAppModel) {
        let name = app.displayName
        let catalog = CartoucheCatalog.shared
        let title = catalog.gameTitle(of: app).flatMap { $0.isEmpty ? catalog.titleId(matchingName: name) : $0 }
        CartoucheControllerPause.shared.gameStarted(.init(
            pause: { [weak self] in
                guard let self, self.app === app else { return }
                CartoucheReports.note(name + ": no controller for 3 seconds, the game paused behind the console")
                self.showConsole(forController: true)
            },
            resume: { [weak self] in
                guard let self, self.app === app else { return }
                CartoucheReports.note(name + ": a controller connected, the game comes back")
                self.showGame()
            },
            ended: { pause in
                CartoucheTelemetry.shared.event("game.controllerPause", game: title,
                                                fields: CartoucheControllerLoss.fields(of: pause))
            }))
    }

    // MARK: The end

    fileprivate func sceneDidExit(_ vc: AppSceneViewController) {
        guard vc === scene, let app else { return }
        if starting != nil {
            failStart(CartoucheGameHostError())
            return
        }
        let reading = CartoucheGameMemoryReading.last(pid: Int(vc.pid))
        noteControllerPresses(in: reading)
        notePictureOnTV(in: reading)
        let quit = quitting != nil
        let wasInFront = isInFront
        // Why the game's process ended, when LiveProcess ended it on an
        // error (app/patches/livecontainer/0014): it could not run the game,
        // dyld's words, or the game ended itself, or threw. LiveContainer
        // passes it on to didInitialize too, after this call.
        var error: Error?
        if !quit, let ended = vc.exitError, (ended as NSError).domain == "LiveProcess" {
            error = ended
        }
        tearDown()
        CartoucheGameActions.shared.gameDidEnd(app, quit: quit, wasInFront: wasInFront, reading: reading, error: error)
    }

    private func tearDown() {
        CartoucheControllerPause.shared.gameEnded(quit: quitting != nil)
        quitWait?.cancel()
        quitWait = nil
        runsToSave = false
        sticksHoldWait?.cancel()
        sticksHoldWait = nil
        sticksHold = CartoucheHomeHold()
        rotationWatch?.cancel()
        rotationWatch = nil
        followsRotation = false
        // The TV goes back to iOS, which mirrors the console on it again.
        closeGameOnTV()
        stopAskingForTheTV()
        if CartoucheTV.shared.host === self {
            CartoucheTV.shared.host = nil
            CartoucheTV.shared.card.clear()
        }
        for observer in screenWatch {
            NotificationCenter.default.removeObserver(observer)
        }
        screenWatch = []
        if let captureWatch {
            captureWatch.scene.unregisterForTraitChanges(captureWatch.registration)
        }
        captureWatch = nil
        if let scene {
            scene.delegate = nil
            scene.willMove(toParent: nil)
            scene.view.removeFromSuperview()
            scene.removeFromParent()
        }
        scene = nil
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
        screen = nil
        stopListeningToHome()
        app = nil
        dataFolder = ""
        isInFront = false
        quitting = nil
        notedControllerPresses = false
        notedPictureOnTV = nil
        backToConsole()
        // No game's process left to hand the keyboard to: the console keeps
        // it, and the controllers with it, until a game starts. Letting it
        // go there waited on UIKit's keyboard, up to 2 s of the main thread
        // in the harness, as a paused game ended (docs/decisions/189.md).
    }

    /// Says once in the journal, as the game pauses or ends, that the
    /// controller's presses reached it, when READING, its process's last,
    /// has one: a player's report then says whether the game had its
    /// controller.
    private func noteControllerPresses(in reading: CartoucheGameMemoryReading?) {
        guard !notedControllerPresses, let app, reading?.lastControllerPress != nil else { return }
        notedControllerPresses = true
        CartoucheReports.note(app.displayName + ": the controller's presses reach the game")
    }

    /// Says in the journal, as the game pauses or ends, a few seconds after
    /// its scene opens on the TV and as the TV goes, whether the game's
    /// picture is on its scene on the TV, when READING, its process's last,
    /// says, and it changed since the journal last said it, with the
    /// nxnative commit the game was built from: a report from a player
    /// whose TV shows the game's card then says whether the game put its
    /// picture there, and which nxnative it has.
    private func notePictureOnTV(in reading: CartoucheGameMemoryReading?) {
        guard let onTV = reading?.pictureOnTV, onTV != notedPictureOnTV else { return }
        notedPictureOnTV = onTV
        var step = onTV ? "TV: the game's picture is on its scene there"
                        : "TV: the game's picture is not on its scene there, which shows its card"
        if let app, let commit = CartoucheInstalledBuilds.installedBuild(of: app).shortCommit {
            step += " (nxnative " + commit + ")"
        }
        CartoucheTV.note(step)
    }

    /// The console's window has the screen again, upright or sideways as
    /// the iPhone is held.
    private func backToConsole() {
        consoleWindow?.makeKey()
        consoleWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        consoleWindow?.rootViewController?.setNeedsStatusBarAppearanceUpdate()
        // The iPhone may lock again, unless an install or a copy keeps it
        // awake: a start that did not go through here, which goes on in
        // Cartouche's place or stops, leaves it as before.
        if !CartoucheGameActions.shared.isTransferring {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    // MARK: The TV (CartoucheTV.swift)

    /// Asks iOS for the TV, from CONTROLLERS, while the game runs: iOS 27
    /// mirrors the iPhone on a TV unless the app on screen registers a scene
    /// accessory for it. The console's view controller stays on screen
    /// under the game, paused or not, and the game's screen is on top while
    /// the game is: whichever iOS finds the more relevant, it hands
    /// Cartouche the TV, never a copy of the game with its controls.
    private func askForTheTV(from controllers: [UIViewController?]) {
        guard #available(iOS 27.0, *) else { return }
        let configuration = UISceneConfiguration(name: nil, sessionRole: .windowExternalDisplayNonInteractive)
        configuration.delegateClass = CartoucheTVSceneDelegate.self
        for case let controller? in controllers {
            let registration = controller.registerSceneAccessory(.externalNonInteractive(sceneConfiguration: configuration))
            registration.isEnabled = true
            tvAccessories.append((controller: controller, registration: registration as AnyObject))
        }
    }

    private func stopAskingForTheTV() {
        if #available(iOS 27.0, *) {
            for (controller, registration) in tvAccessories {
                if let registration = registration as? UISceneAccessoryRegistration {
                    controller.unregisterSceneAccessory(registration)
                }
            }
        }
        tvAccessories = []
    }

    /// The game's own scene on the TV, once its process runs and iOS has
    /// handed Cartouche the TV: the game fills it, nxnative with its
    /// picture, docked. Without it the TV shows the game's card.
    private func openGameOnTV() {
        let tv = CartoucheTV.shared
        guard gameOnTV == nil, let tvScreen = tv.screen, let display = tv.window?.windowScene?.screen,
              let scene, scene.isAppRunning else { return }
        guard let made = scene.openExternalDisplayScene(on: display) else {
            CartoucheTV.note("TV: the game has no scene of its own on the TV, which shows its card")
            return
        }
        gameOnTV = made
        tvScreen.showGame(made)
        tvScreen.showsGame = runs
        scene.setExternalDisplaySceneForeground(runs)
        pictureMoved(toTV: true)
        CartoucheTV.note(String(format: "TV: the game's own scene is on the TV (%.0fx%.0f points)",
                                display.bounds.width, display.bounds.height))
        // Whether the game put its picture there, a few of its process's
        // readings later: said even when the game neither pauses nor ends
        // before Cartouche closes.
        let pid = Int(scene.pid)
        Task { [weak self] in
            try? await Task.sleep(for: Self.pictureOnTVCheck)
            guard let self, self.gameOnTV === made else { return }
            self.notePictureOnTV(in: CartoucheGameMemoryReading.last(pid: pid))
        }
    }

    /// How long after the game's scene opens on the TV the journal says
    /// whether the game's picture is there: three readings of the game's
    /// process, which writes one every 2 seconds (CartoucheGuest.m).
    static let pictureOnTVCheck: Duration = .seconds(6)

    private func closeGameOnTV() {
        guard let gameOnTV else { return }
        self.gameOnTV = nil
        if let tvScreen = CartoucheTV.shared.screen, tvScreen.game === gameOnTV {
            tvScreen.removeGame()
        }
        scene?.closeExternalDisplayScene()
        pictureMoved(toTV: false)
    }

    /// nxnative moves the game's picture to the game's own scene on the TV,
    /// and leaves the iPhone its controls alone, laid out to be held
    /// sideways: the game's screen turns sideways only meanwhile, and as
    /// the iPhone is held again once the picture is back on it
    /// (CartoucheGameOrientations.behindTheConsole). Paused, the game's
    /// screen turns as it shows again (showGame).
    private func pictureMoved(toTV onTV: Bool) {
        guard let screen, screen.pictureOnTV != onTV else { return }
        screen.pictureOnTV = onTV
        if isInFront {
            screen.rotate()
        }
    }

    /// What the TV shows as the game comes and goes: the game's own scene
    /// while the game is on screen, its card, paused, while the console is
    /// over it. The game's scene on the TV follows its own into the
    /// background, where nxnative pauses.
    private func showOnTV(inFront: Bool) {
        let tv = CartoucheTV.shared
        if tv.card.status != .starting {
            tv.card.status = inFront ? .playing : .paused
        }
        tv.screen?.showsGame = inFront
        if gameOnTV != nil {
            scene?.setExternalDisplaySceneForeground(inFront)
        }
        guardTheTV()
    }

    /// Never the game with its controls on a TV, even for a moment: while
    /// the game is on screen and a copy of the iPhone's screen goes
    /// elsewhere, as it goes to a TV before iOS hands Cartouche that TV, or
    /// if it never does, the game's screen hides the game, unless the
    /// player shows it anyway.
    func guardTheTV() {
        guard let screen else { return }
        let copy = runs && CartoucheTV.shared.window == nil ? copyOfTheIPhone() : nil
        let hid = screen.hidesGameForTV
        screen.hidesGameFrom = copy
        // Noted as it changes: shown anyway, the game stays so.
        guard screen.hidesGameForTV != hid else { return }
        switch screen.hidesGameFrom {
        case .tv?: CartoucheTV.note("TV: a display mirrors the iPhone, the game hides from it")
        case .elsewhere?: CartoucheTV.note("TV: the iPhone's screen is recorded or copied, the game hides from it")
        case nil: CartoucheTV.note("TV: the game shows again")
        }
    }

    /// Where a copy of the iPhone's screen goes, if one does. iOS 27 copies
    /// it to a TV that it has not handed Cartouche, by cable or AirPlay,
    /// with no screen for that TV among UIScreen.screens, but it tells the
    /// scene that its screen is captured, as it does while the screen is
    /// recorded or shown in a Mac's iPhone Mirroring. Before iOS 27, that
    /// TV is a screen that mirrors the iPhone's. The sound tells a TV from
    /// the rest, as far as it can: it goes to the TV, unless headphones
    /// have it.
    private func copyOfTheIPhone() -> CartoucheScreenCopy? {
        let captured = window?.windowScene?.traitCollection.sceneCaptureState == .active
        let mirrored = UIScreen.screens.contains { $0.mirrored != nil }
        guard captured || mirrored else { return nil }
        return mirrored || Self.soundGoesToADisplay() ? .tv : .elsewhere
    }

    /// Whether the iPhone's sound goes to a display, by cable or AirPlay.
    static func soundGoesToADisplay() -> Bool {
        #if CARTOUCHE_HARNESS
        // In the launcher's harness (launcher/Harness), as a test sets it:
        // the Simulator's sound goes to the Mac.
        if let sound = HarnessLC.soundGoesToADisplay {
            return sound
        }
        #endif
        let displays: [AVAudioSession.Port] = [.HDMI, .airPlay, .displayPort]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { displays.contains($0.portType) }
    }

    /// A copy of the iPhone's screen may start or stop as iOS captures the
    /// screen of SCENE, where the game's window is, or stops; as a display
    /// comes or goes, before iOS 27; and as the sound moves to a TV or back.
    private func watchScreens(in scene: UIWindowScene) {
        let center = NotificationCenter.default
        for name in [UIScreen.didConnectNotification, UIScreen.didDisconnectNotification, UIScreen.modeDidChangeNotification,
                     AVAudioSession.routeChangeNotification] {
            screenWatch.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.guardTheTV() }
            })
        }
        let registration = scene.registerForTraitChanges([UITraitSceneCaptureState.self]) { [weak self] (_: UIWindowScene, _: UITraitCollection) in
            MainActor.assumeIsolated { self?.guardTheTV() }
        }
        captureWatch = (scene, registration)
    }

    // MARK: Where the game shows

    private static func hostScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive && $0.keyWindow != nil }
            ?? scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first
    }

    /// The orientations the Info.plist in the game's bundle allows, among
    /// those Cartouche's allows (CartoucheGameOrientations): sideways only
    /// for nxnative's games on an iPhone. Not LiveContainer's info(), its
    /// own settings for the game, which name none.
    private static func orientations(of app: LCAppModel, isPad: Bool) -> CartoucheGameOrientations {
        let bundle = app.appInfo.bundlePath().map { URL(fileURLWithPath: $0, isDirectory: true) }
        return bundle.map { CartoucheGameOrientations(bundle: $0, isPad: isPad) } ?? .ofCartouche(isPad: isPad)
    }

    /// Whether the game lays itself out upright, as the Info.plist in its
    /// bundle says by the ways it allows on an iPad: nxnative's games since
    /// 4 November 2026 (CartoucheGameOrientations.laysOutUpright).
    private static func laysOutUpright(_ app: LCAppModel) -> Bool {
        guard let path = app.appInfo.bundlePath() else { return false }
        return CartoucheGameOrientations.laysOutUpright(bundle: URL(fileURLWithPath: path, isDirectory: true))
    }
}

// MARK: The TV's comings and goings

@available(iOS 18.0, *)
extension CartoucheGameHost: CartoucheTVHost {
    /// iOS handed Cartouche the TV: the game's own scene goes there, once
    /// its process runs.
    func tvDidConnect(_ tv: CartoucheTV) {
        openGameOnTV()
        guardTheTV()
    }

    /// iOS takes the TV back, unplugged or no longer asked for: the game's
    /// scene there closes, and nxnative puts its picture back on the
    /// iPhone.
    func tvWillDisconnect(_ tv: CartoucheTV) {
        // Whether the game's picture was there, which the game's process
        // stops saying once its scene there closes.
        if gameOnTV != nil, let scene {
            notePictureOnTV(in: CartoucheGameMemoryReading.last(pid: Int(scene.pid)))
        }
        closeGameOnTV()
        Task { @MainActor [weak self] in self?.guardTheTV() }
    }
}

// MARK: LiveContainer's calls

/// LiveContainer's calls about the game's scene, on to the host, on the
/// main thread: LiveContainer makes them there, but for the start of the
/// process, which may come on another.
@available(iOS 18.0, *)
private final class CartoucheGameSceneCalls: NSObject, AppSceneViewControllerDelegate {
    private func onMain(_ work: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated(work)
        } else {
            Task { @MainActor in work() }
        }
    }

    func appSceneVC(_ vc: AppSceneViewController!, didInitializeWithError error: (any Error)!) {
        let failure: Error? = error
        onMain { CartoucheGameHost.shared.didInitialize(failure) }
    }

    func appSceneVCWillActivateScene(_ vc: AppSceneViewController!) {
        guard let vc else { return }
        onMain { CartoucheGameHost.shared.sceneWillShow(vc) }
    }

    /// Cartouche's scene changed: the game's takes its settings, as in a
    /// window of LiveContainer's own (MultitaskAppWindow.swift), but stays
    /// in the background while it is paused.
    func appSceneVC(_ vc: AppSceneViewController!, didUpdateFrom settings: UIMutableApplicationSceneSettings!,
                    transitionContext context: Any!, lifecycleActionType actionType: UInt32) {
        guard let vc, let settings else { return }
        onMain { CartoucheGameHost.shared.sceneSettingsChanged(vc, settings: settings, context: context) }
    }

    func appSceneVCAppDidExit(_ vc: AppSceneViewController!) {
        guard let vc else { return }
        onMain { CartoucheGameHost.shared.sceneDidExit(vc) }
    }
}

/// The game did not start behind the console: Play starts it in Cartouche's
/// place instead.
struct CartoucheGameHostError: Error {}

/// Where a copy of the iPhone's screen goes, which the game hides from
/// (CartoucheGameHost.guardTheTV).
enum CartoucheScreenCopy: Equatable {
    /// A TV, by cable or AirPlay, that iOS has not handed Cartouche.
    case tv
    /// A recording of the screen, a Mac's iPhone Mirroring, or a TV whose
    /// sound goes to headphones: Cartouche cannot tell them apart.
    case elsewhere
}
