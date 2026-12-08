//
//  App.swift
//  MenuScreens
//
//  Screenshots of nxnative's gear menu over a game on the iPhone, with the
//  texts Cartouche gives a game before this branch (main's table, a copy in
//  MainGameTexts.swift) and after it (launcher/Sources/CartoucheGameTexts.swift),
//  for the review of this branch's pull request alone, removed before it
//  opens. The branch's texts go the way they go in a game: CartoucheGameTexts.write
//  into a data folder, as Play writes them, then CartoucheGameTextsApply
//  from that folder, as Cartouche's code in the game's process puts them in
//  its environment. The menu is nxnative's GameMenu.swift at its commit
//  8b9db21b (8 December 2026; MIT License, Copyright (c) 2026 seedds), with
//  the settings of its docs/settings.md, "In-game menu", in place of a
//  game's list, and its prewarm switch.
//
//  Arguments: -show menu|touch, -table main|branch, -texts fr|es|de|en.
//

import UIKit

// nxnative's GameMenu.swift, unchanged.
enum GameMenuText: Int, CaseIterable {
    case moreSettings, controllerLayout, tap, fixedSetting, screenshot, touchControls

    var english: String {
        switch self {
        case .moreSettings: return "More settings on the start screen"
        case .controllerLayout: return "Controller layout"
        case .tap: return "Tap"
        case .fixedSetting: return "Set in env.txt"
        case .screenshot: return "Take Screenshot"
        case .touchControls: return "Touch controls"
        }
    }

    static func line(_ label: GameMenuText, in payload: String?) -> String {
        let lines = (payload ?? "").replacingOccurrences(of: "\\n", with: "\n").components(separatedBy: "\n")
        guard label.rawValue < lines.count else { return label.english }
        let text = lines[label.rawValue].trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? label.english : text
    }

    var text: String { Self.line(self, in: getenv("DM_GAME_MENU_TEXT").flatMap { String(validatingCString: $0) }) }
}

/// A setting of the menu, as nxnative's launcher.json names it.
private struct Row {
    let label: String
    let options: [String]
    let current: Int
    let fixed: Bool
    var toggle: Bool { options.isEmpty }
}

private func gameMenu() -> UIMenu {
    UIMenu(title: GameMenuText.moreSettings.text, children: [UIDeferredMenuElement.uncached { done in done(gameMenuItems()) }])
}

// nxnative's gameMenuItems, with the settings the menu holds.
private func gameMenuItems() -> [UIMenuElement] {
    var controls: [UIMenuElement] = []
    controls.append(UIAction(title: GameMenuText.tap.text, state: .off) { _ in })
    controls.append(touchControlsMenu())
    let game = [Row(label: "Console mode", options: ["Docked", "Handheld"], current: 1, fixed: false),
                Row(label: "Custom viewport", options: [], current: 0, fixed: false),
                Row(label: "Rotation", options: ["Automatic", "Landscape", "Portrait"], current: 0, fixed: true),
                Row(label: "Frame-rate counter", options: [], current: 0, fixed: false)]
    let rows = [Row(label: "Touch feedback", options: [], current: 1, fixed: false),
                Row(label: "Game rumble", options: [], current: 1, fixed: false)]
    var items: [UIMenuElement] = [UIMenu(options: .displayInline, children: game.map(gameMenuRow)),
                                  UIMenu(options: .displayInline, children: controls + rows.map(gameMenuRow))]
    let upload = UIAction(title: "Contribute prewarm lists automatically", state: .on) { _ in }
    upload.subtitle = "Sends pso_user.tsv, the game title ID, and version to the nxnative inbox."
    items.append(UIMenu(options: .displayInline, children: [upload]))
    let shot = UIAction(title: GameMenuText.screenshot.text, image: UIImage(systemName: "camera")) { _ in }
    items.insert(UIMenu(options: .displayInline, children: [shot]), at: 0)
    return items
}

// nxnative's touchControlsMenu, unchanged but for its state, the defaults.
private func touchControlsMenu() -> UIMenu {
    let scales = [80, 100, 120].map { pct in UIAction(title: "\(pct)%", state: pct == 100 ? .on : .off) { _ in } }
    let size = UIMenu(title: "Size", options: .singleSelection, children: scales)
    let opacities = [25, 50, 75, 100].map { pct in UIAction(title: "\(pct)%", state: pct == 100 ? .on : .off) { _ in } }
    let opacity = UIMenu(title: "Opacity", options: .singleSelection, children: opacities)
    let swap = UIAction(title: "Swap A/B and X/Y", state: .off) { _ in }
    let toggles = ["Left stick", "D-pad", "Right stick", "L3 / R3"].map { title in UIAction(title: title, state: .on) { _ in } }
    let groups: [UIMenuElement] = [
        UIMenu(options: .displayInline, children: [size, opacity]),
        UIMenu(options: .displayInline, children: [swap] + toggles),
    ]
    return UIMenu(title: GameMenuText.touchControls.text, children: groups)
}

private func gameMenuRow(_ s: Row) -> UIMenuElement {
    let attributes: UIMenuElement.Attributes = s.fixed ? .disabled : []
    if s.toggle {
        let a = UIAction(title: s.label, attributes: attributes, state: s.current == 1 ? .on : .off) { _ in }
        if s.fixed { a.subtitle = GameMenuText.fixedSetting.text }
        return a
    }
    let current = s.options[s.current]
    let actions = s.options.enumerated().map { i, o in UIAction(title: o, attributes: attributes, state: i == s.current ? .on : .off) { _ in } }
    return UIMenu(title: s.label, subtitle: s.fixed ? "\(current) · \(GameMenuText.fixedSetting.text)" : nil, options: .singleSelection, children: actions)
}

private func argument(_ name: String) -> String? {
    let arguments = ProcessInfo.processInfo.arguments
    guard let i = arguments.firstIndex(of: "-" + name), i + 1 < arguments.count else { return nil }
    return arguments[i + 1]
}

final class GameViewController: UIViewController {
    private let gear = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        let gradient = CAGradientLayer()
        gradient.colors = [UIColor(red: 0.16, green: 0.24, blue: 0.36, alpha: 1).cgColor,
                           UIColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 1).cgColor]
        gradient.frame = view.bounds
        view.layer.addSublayer(gradient)
        gear.setImage(UIImage(systemName: "gearshape.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22)), for: .normal)
        gear.tintColor = UIColor(white: 1, alpha: 0.85)
        gear.backgroundColor = UIColor(white: 1, alpha: 0.12)
        gear.layer.cornerRadius = 22
        gear.translatesAutoresizingMaskIntoConstraints = false
        // The Touch controls menu alone, as it opens from the gear's menu,
        // its title at its top.
        gear.menu = argument("show") == "touch" ? touchControlsMenu() : gameMenu()
        gear.showsMenuAsPrimaryAction = true
        view.addSubview(gear)
        NSLayoutConstraint.activate([gear.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                                     gear.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
                                     gear.widthAnchor.constraint(equalToConstant: 44), gear.heightAnchor.constraint(equalToConstant: 44)])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in openMenu() }
    }

    /// Opens the gear's menu as a tap does.
    private func openMenu() {
        let present = NSSelectorFromString("_presentMenuAtLocation:")
        if let interaction = gear.contextMenuInteraction, interaction.responds(to: present) {
            typealias Present = @convention(c) (AnyObject, Selector, CGPoint) -> Void
            let call = unsafeBitCast(interaction.method(for: present), to: Present.self)
            call(interaction, present, CGPoint(x: gear.bounds.midX, y: gear.bounds.midY))
            NSLog("menu-screens: menu opened by _presentMenuAtLocation:")
        } else {
            gear.performPrimaryAction()
            NSLog("menu-screens: menu opened by performPrimaryAction")
        }
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = GameViewController()
        window.makeKeyAndVisible()
        self.window = window
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let language = argument("texts") ?? "en"
        if argument("table") == "main" {
            // What main gives a game: its own table, as the game's process
            // would set it.
            let menu = CartoucheGameTextsOfMain.environment(game: "Mario Kart 8 Deluxe", language: language, on: .iPhone)["DM_GAME_MENU_TEXT"]
            if let menu { setenv("DM_GAME_MENU_TEXT", menu, 1) }
            NSLog("menu-screens: main, \(language): \(menu?.components(separatedBy: "\n").count ?? 0) lines")
        } else {
            // As Play, then the game's process.
            let home = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("game-home", isDirectory: true)
            do {
                let written = try CartoucheGameTexts.write(game: "Mario Kart 8 Deluxe", language: language, home: home)
                let set = CartoucheGameTextsApply(home.path)
                NSLog("menu-screens: branch, \(language): written \(written), set \(set)")
            } catch {
                NSLog("menu-screens: \(error)")
            }
        }
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}
