//
//  CartoucheGameScreen.swift
//  Cartouche
//
//  The screen of a game running behind the console (CartoucheGameHost):
//  the game's scene, full screen, the Home button over it, which fades
//  away and comes back at a touch, and the ways it turns, as the game
//  allows and as an iPad is held. While the game's picture is on a TV, the
//  iPhone keeps the game's controls; while a copy of the screen goes where
//  the game hides from, a black screen says so. Over a game that saves
//  before it ends, a card says so (CartoucheGameSaving.swift).
//

import SwiftUI
import UIKit

/// The screen of a game running behind the console: the game's scene, full
/// screen, and the Home button that shows the console, at the bottom in the
/// middle, where nxnative's controls on screen leave room, sideways or
/// upright. The Home button fades away a few seconds after the game shows,
/// so that nothing of Cartouche stays over the game; a touch on its place
/// brings it back for a few seconds, and a touch on it then shows the
/// console. Upright or sideways as the game allows, and on an iPhone upright
/// too for a game that lays itself out upright, while its picture is on the
/// iPhone (CartoucheGameOrientations.behindTheConsole); without the status
/// bar, with the home indicator out of the way, and the edges of the screen
/// to the game first.
/// An iPad turns it as it is held, whatever the game allows: there it keeps
/// the way it is turned once the game allows it, and asks the player to
/// turn an iPad held upright sideways (CartoucheGameOrientations).
@available(iOS 18.0, *)
final class CartoucheGameScreen: UIViewController {
    /// The ways the game allows the screen to turn, by its Info.plist.
    private let allowed: CartoucheGameOrientations
    /// The game lays itself out upright, its picture above its controls.
    private let laysOutUpright: Bool
    private let isPad: Bool
    /// The game's picture is on a TV, and the game's controls alone on the
    /// iPhone (CartoucheGameHost.pictureMoved).
    var pictureOnTV = false
    /// nxnative's Rotation of the game, as it starts and as its process
    /// says it then (CartoucheGameHost.followRotation).
    var rotation = CartoucheGameRotation.automatic
    private let onHome: () -> Void
    private let spinner = UIActivityIndicatorView(style: .large)
    private let homeButton = UIButton(type: .custom)
    /// Over the game while a copy of the iPhone's screen goes elsewhere
    /// (hidesGameFrom), with what it says and the way to show the game
    /// anyway.
    private var tvCover: UIView?
    private weak var tvCoverText: UILabel?
    private weak var tvCoverAnyway: UIButton?
    /// The cover has been up long enough for iOS to hand Cartouche a TV.
    private var tvCoverWaited = false
    private var tvCopy: CartoucheScreenCopy?
    /// The player chose to show the game on the iPhone anyway, which a TV
    /// that mirrors it shows too.
    private var showsGameDespiteTV = false
    /// Whether the screen asks iPadOS to keep the way it is turned
    /// (prefersInterfaceOrientationLocked): on an iPad, while the game is
    /// on screen, turned a way it allows (keeps(_:held:isPad:)).
    private(set) var keepsTurn = false
    /// The game on screen, rather than paused under the console, which
    /// turns as the iPad is held.
    var isInFront = true {
        didSet {
            if isInFront != oldValue { followTurns() }
        }
    }
    /// The iPad's turns, followed while the screen shows.
    private var deviceTurns: NSObjectProtocol?
    /// The player was asked to turn the iPad sideways, and has not yet.
    private var askedToTurn = false

    /// How long the Home button stays: as the game shows, as it comes back
    /// from the console or Cartouche comes back to the screen, and after a
    /// touch on it. Then it fades away.
    static let homeStays: Duration = .seconds(3)
    /// How much of the Home button shows while it shows.
    static let homeOpacity: CGFloat = 0.75
    /// How much of it shows once it has faded away: as good as nothing over
    /// the game, but more than UIKit's 0.01, below which a view takes no
    /// touch. The button stays where it was, so that a touch on its place
    /// comes to Cartouche, which shows it again, rather than to the game,
    /// whose process iOS hands the touches on its scene: a button gone, or
    /// hidden, would never come back.
    static let fadedHomeOpacity: CGFloat = 0.02
    /// The preference that says the player was told, once, as the Home
    /// button faded away for the first time, how to bring it back: here, or
    /// over a game in Cartouche's place (CartoucheHomeInPlace).
    static let homeHintKey = CartoucheHomeInPlace.fadesToldKey

    /// The Home button shows, rather than faded away.
    private(set) var showsHome = true
    /// Until when it shows, at the least.
    private var homeShowsUntil = ContinuousClock.now
    private var homeFade: Task<Void, Never>?
    /// The touch on the Home button that is under way began while it had
    /// faded away: it only brings the button back.
    private var touchBringsHomeBack = false
    /// The game has shown: until then, the Home button stays over the
    /// spinner.
    private var gameHasShown = false
    /// The line over the Home button, while it shows (showHint).
    private weak var shownHint: UIView?
    /// The ways the console turns, which the screen takes while the game
    /// saves before it ends (coverWhileItSaves): nil until then.
    private var consoleTurns: UIInterfaceOrientationMask?

    init(allowed: CartoucheGameOrientations, laysOutUpright: Bool, isPad: Bool, onHome: @escaping () -> Void) {
        self.allowed = allowed
        self.laysOutUpright = laysOutUpright
        self.isPad = isPad
        self.onHome = onHome
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// The ways the screen turns now.
    var turns: CartoucheGameOrientations {
        allowed.behindTheConsole(isPad: isPad, laysOutUpright: laysOutUpright, pictureOnTV: pictureOnTV, rotation: rotation)
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { consoleTurns ?? Self.mask(of: turns) }
    @available(iOS 26.0, *)
    override var prefersInterfaceOrientationLocked: Bool { keepsTurn }
    override var prefersStatusBarHidden: Bool { consoleTurns == nil }
    override var prefersHomeIndicatorAutoHidden: Bool { consoleTurns == nil }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { consoleTurns == nil ? .all : [] }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        spinner.color = .white
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()
        view.addSubview(spinner)

        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "house.fill",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
        configuration.baseForegroundColor = .white
        configuration.background.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        configuration.background.strokeColor = UIColor.white.withAlphaComponent(0.3)
        configuration.background.strokeWidth = 1
        configuration.cornerStyle = .capsule
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 18, bottom: 6, trailing: 18)
        homeButton.configuration = configuration
        homeButton.alpha = Self.homeOpacity
        homeButton.accessibilityLabel = CartoucheText.backToCartouche
        homeButton.accessibilityIdentifier = "game.home"
        homeButton.translatesAutoresizingMaskIntoConstraints = false
        homeButton.addAction(UIAction { [weak self] _ in self?.homeTouched() }, for: .touchDown)
        homeButton.addAction(UIAction { [weak self] _ in self?.homeTapped() }, for: .primaryActionTriggered)
        homeButton.addAction(UIAction { [weak self] _ in self?.touchBringsHomeBack = false }, for: [.touchUpOutside, .touchCancel])
        view.addSubview(homeButton)
        // VoiceOver and Switch Control reach the buttons on screen only.
        for name in [UIAccessibility.voiceOverStatusDidChangeNotification, UIAccessibility.switchControlStatusDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(assistiveTechnologyChanged), name: name, object: nil)
        }

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            homeButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            homeButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -2),
            homeButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 30),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard isPad, deviceTurns == nil else { return }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        deviceTurns = NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil,
                                                             queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.followTurns() }
        }
        followTurns()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard let deviceTurns else { return }
        NotificationCenter.default.removeObserver(deviceTurns)
        self.deviceTurns = nil
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.followTurns()
        }
    }

    /// The game's scene, under the Home button.
    func embed(_ child: UIViewController) {
        addChild(child)
        child.view.frame = view.bounds
        child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(child.view, at: 0)
        child.didMove(toParent: self)
    }

    func gameShows() {
        spinner.stopAnimating()
        spinner.isHidden = true
        gameHasShown = true
        showHome()
    }

    /// The game, called NAME, saves before it ends: a card over it says so,
    /// which takes every touch, without the Home button, and calls QUITNOW
    /// for a player who does not wait. The screen comes back over the
    /// console, and goes for good in a second or two: it turns as the
    /// console does, TURNS, so that nothing turns meanwhile.
    func coverWhileItSaves(name: String, turns: UIInterfaceOrientationMask, quitNow: @escaping () -> Void) {
        loadViewIfNeeded()
        consoleTurns = turns
        homeFade?.cancel()
        homeButton.isHidden = true
        shownHint?.removeFromSuperview()
        let cover = UIHostingController(rootView: CartoucheGameSavingView(name: name, quitNow: quitNow))
        cover.view.backgroundColor = .clear
        cover.view.accessibilityIdentifier = "game.saving"
        cover.view.accessibilityViewIsModal = true
        addChild(cover)
        cover.view.frame = view.bounds
        cover.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(cover.view)
        cover.didMove(toParent: self)
        UIAccessibility.post(notification: .screenChanged, argument: cover.view)
        setNeedsUpdateOfSupportedInterfaceOrientations()
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    }

    // MARK: The Home button

    /// Shows the Home button for DURATION at the least, then lets it fade
    /// away, unless something keeps it (homeIsKept).
    func showHome(for duration: Duration = CartoucheGameScreen.homeStays) {
        let until = ContinuousClock.now.advanced(by: duration)
        if until > homeShowsUntil {
            homeShowsUntil = until
        }
        setShowsHome(true)
        fadeHomeLater()
    }

    /// Whether the Home button stays, whatever the time: until the game
    /// shows; over the cover that hides the game from a copy of the
    /// iPhone's screen, where the game is no longer to see; and while
    /// VoiceOver or Switch Control runs.
    private var homeIsKept: Bool {
        !gameHasShown || tvCopy != nil || Self.assistiveTechnologyRuns()
    }

    private func fadeHomeLater() {
        homeFade?.cancel()
        homeFade = nil
        guard !homeIsKept else { return }
        let until = homeShowsUntil
        homeFade = Task { [weak self] in
            try? await Task.sleep(until: until, clock: .continuous)
            guard !Task.isCancelled, let self, !self.homeIsKept, ContinuousClock.now >= self.homeShowsUntil else { return }
            self.setShowsHome(false)
            self.tellHowToBringHomeBack()
        }
    }

    private func setShowsHome(_ shows: Bool) {
        guard shows != showsHome else { return }
        showsHome = shows
        let button = homeButton
        UIView.animate(withDuration: shows ? 0.2 : 0.5, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            button.alpha = shows ? Self.homeOpacity : Self.fadedHomeOpacity
        }
    }

    /// A touch on the Home button begins: it shows again, and again for a
    /// while if it shows.
    private func homeTouched() {
        touchBringsHomeBack = !showsHome
        showHome()
    }

    /// A touch on the Home button ends on it: the console, unless the touch
    /// began while the button had faded away, which only brought it back.
    private func homeTapped() {
        if touchBringsHomeBack {
            touchBringsHomeBack = false
            return
        }
        onHome()
    }

    /// The first time ever that the Home button fades away, a line over its
    /// place tells the player how to bring it back.
    private func tellHowToBringHomeBack() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.homeHintKey) else { return }
        defaults.set(true, forKey: Self.homeHintKey)
        showHint(CartoucheText.homeFadesHint)
    }

    @objc private func assistiveTechnologyChanged() {
        showHome()
    }

    /// Whether VoiceOver or Switch Control runs.
    private static func assistiveTechnologyRuns() -> Bool {
        #if CARTOUCHE_HARNESS
        // In the launcher's harness (launcher/Harness), as a test sets it.
        if let runs = HarnessLC.assistiveTechnologyRuns { return runs }
        #endif
        return UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
    }

    /// Where a copy of the iPhone's screen goes that the game hides from
    /// (CartoucheGameHost.guardTheTV), or nil while the game shows: black
    /// over the game, under the Home button. For a TV, while iOS hands
    /// Cartouche the TV, then after a few seconds what the player can do,
    /// and a way to show the game anyway; for the rest, both at once.
    var hidesGameFrom: CartoucheScreenCopy? {
        get { tvCopy }
        set {
            let copy = showsGameDespiteTV ? nil : newValue
            guard copy != tvCopy else { return }
            tvCopy = copy
            // The Home button stays over the cover, and fades away a while
            // after the cover goes.
            showHome()
            guard copy != nil else {
                tvCover?.removeFromSuperview()
                tvCover = nil
                return
            }
            if tvCover == nil {
                coverTheGame()
            }
            explainTheCover()
        }
    }

    /// Whether the game hides from a copy of the iPhone's screen.
    var hidesGameForTV: Bool { tvCopy != nil }

    /// How long the cover waits for iOS to hand Cartouche a TV before it
    /// says why the game hides.
    static let tvWait: Duration = .seconds(4)

    private func coverTheGame() {
        loadViewIfNeeded()
        let cover = UIView(frame: view.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = .black
        cover.accessibilityIdentifier = "game.tvCover"
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .headline)
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.accessibilityIdentifier = "game.tvCover.text"
        label.translatesAutoresizingMaskIntoConstraints = false
        var configuration = UIButton.Configuration.bordered()
        configuration.title = CartoucheText.tvShowAnyway
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .capsule
        let anyway = UIButton(configuration: configuration)
        anyway.isHidden = true
        anyway.accessibilityIdentifier = "game.tvCover.anyway"
        anyway.addAction(UIAction { [weak self] _ in
            CartoucheTV.note("TV: the player shows the game anyway, on the iPhone and on the display that mirrors it")
            self?.showsGameDespiteTV = true
            self?.hidesGameFrom = nil
        }, for: .primaryActionTriggered)
        let stack = UIStackView(arrangedSubviews: [label, anyway])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(stack)
        view.insertSubview(cover, belowSubview: homeButton)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualTo: cover.widthAnchor, constant: -64),
        ])
        tvCover = cover
        tvCoverText = label
        tvCoverAnyway = anyway
        tvCoverWaited = false
        Task { [weak self, weak cover] in
            try? await Task.sleep(for: CartoucheGameScreen.tvWait)
            guard let self, let cover, self.tvCover === cover else { return }
            self.tvCoverWaited = true
            self.explainTheCover()
        }
    }

    /// What the cover says, as the copy goes on: once shown, the way to
    /// show the game anyway stays.
    private func explainTheCover() {
        guard let copy = tvCopy else { return }
        switch copy {
        case .tv where !tvCoverWaited:
            tvCoverText?.text = CartoucheText.tvMoving
        case .tv:
            tvCoverText?.text = CartoucheText.tvMirrored
            tvCoverAnyway?.isHidden = false
        case .elsewhere:
            tvCoverText?.text = CartoucheText.tvCaptured
            tvCoverAnyway?.isHidden = false
        }
    }

    /// Turns the screen as it may turn now (turns), and hides the status
    /// bar.
    func rotate() {
        setNeedsUpdateOfSupportedInterfaceOrientations()
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        view.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: Self.mask(of: turns))) { _ in }
        followTurns()
    }

    /// On an iPad, as the screen or the iPad turns, or the game comes and
    /// goes: asks iPadOS to keep the way the screen is turned, or lets go,
    /// as keeps(_:held:isPad:) says; and asks the player to turn an iPad
    /// that shows a game made to be played sideways upright. iPadOS may not
    /// keep it, in a window of Stage Manager for one: the player turns the
    /// iPad, and the game with it.
    func followTurns() {
        guard isPad else { return }
        let turned = Self.turned(viewIfLoaded?.window?.windowScene)
        let keeps = isInFront && turns.keeps(turned, held: Self.held(), isPad: true)
        if keeps != keepsTurn {
            keepsTurn = keeps
            if #available(iOS 26.0, *) {
                setNeedsUpdateOfPrefersInterfaceOrientationLocked()
            }
            NSLog("[Cartouche] %@", keeps ? "the game's screen keeps the way it is turned" : "the game's screen turns with the iPad")
        }
        let asks = isInFront && turns.asksToTurnSideways(turned, isPad: true)
        if asks, !askedToTurn {
            CartoucheReports.note("The game shows upright on the iPad: the player is asked to turn it sideways")
            showHint(CartoucheText.turnIPadSideways)
        }
        askedToTurn = asks
    }

    /// The way the screen is turned now: none when iOS cannot tell.
    private static func turned(_ scene: UIWindowScene?) -> CartoucheGameOrientations {
        #if CARTOUCHE_HARNESS
        // In the launcher's harness (launcher/Harness), as a test sets it.
        if let turned = HarnessLC.screenTurned { return turned }
        #endif
        guard let scene else { return [] }
        switch scene.effectiveGeometry.interfaceOrientation {
        case .portrait: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        case .landscapeLeft: return .landscapeLeft
        case .landscapeRight: return .landscapeRight
        default: return []
        }
    }

    /// The way the screen would turn for the device as it is held: none
    /// while it lies flat, or when iOS cannot tell.
    private static func held() -> CartoucheGameOrientations {
        #if CARTOUCHE_HARNESS
        if let held = HarnessLC.deviceHeld { return held }
        #endif
        switch UIDevice.current.orientation {
        case .portrait: return .portrait
        case .portraitUpsideDown: return .portraitUpsideDown
        // UIKit names the two sides the other way round for the device and
        // for its screen.
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        default: return []
        }
    }

    private static func mask(of orientations: CartoucheGameOrientations) -> UIInterfaceOrientationMask {
        var mask: UIInterfaceOrientationMask = []
        if orientations.contains(.portrait) { mask.insert(.portrait) }
        if orientations.contains(.portraitUpsideDown) { mask.insert(.portraitUpsideDown) }
        if orientations.contains(.landscapeLeft) { mask.insert(.landscapeLeft) }
        if orientations.contains(.landscapeRight) { mask.insert(.landscapeRight) }
        return mask
    }

    /// A line over the Home button for a few seconds, in place of the one
    /// that showed there, if one did.
    func showHint(_ text: String) {
        shownHint?.removeFromSuperview()
        let hint = UIView()
        shownHint = hint
        hint.backgroundColor = UIColor.black.withAlphaComponent(0.65)
        hint.layer.cornerRadius = 14
        hint.layer.cornerCurve = .continuous
        hint.isUserInteractionEnabled = false
        hint.translatesAutoresizingMaskIntoConstraints = false
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .white
        // Three lines for the way back with a controller, over a game held
        // upright.
        label.numberOfLines = 3
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        hint.addSubview(label)
        view.addSubview(hint)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: hint.leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: hint.trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: hint.topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: hint.bottomAnchor, constant: -8),
            hint.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hint.bottomAnchor.constraint(equalTo: homeButton.topAnchor, constant: -10),
            hint.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -40),
        ])
        Task { [weak hint] in
            try? await Task.sleep(for: .seconds(4))
            UIView.animate(withDuration: 0.4) { hint?.alpha = 0 }
            try? await Task.sleep(for: .milliseconds(450))
            hint?.removeFromSuperview()
        }
    }
}
