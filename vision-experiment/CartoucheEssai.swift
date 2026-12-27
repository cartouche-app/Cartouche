//
//  CartoucheEssai.swift
//
//  For the experiment only (vision-experiment): does in Cartouche what a line
//  of Documents/go.txt says, and notes what happens in Documents/essai.txt.
//

import UIKit

@objc(CartoucheEssai)
final class CartoucheEssai: NSObject {
    private static var file: FileHandle?
    private static var said = ""
    private static var seconds = 0

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).last!
    }

    static func note(_ text: String) {
        if file == nil {
            let url = documents.appendingPathComponent("essai.txt")
            if !FileManager.default.fileExists(atPath: url.path) {
                FileManager.default.createFile(atPath: url.path, contents: nil)
            }
            file = try? FileHandle(forWritingTo: url)
            _ = try? file?.seekToEnd()
        }
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.dateFormat = "HH:mm:ss.SSS"
        let line = clock.string(from: Date()) + " \(getpid()) cartouche: " + text + "\n"
        try? file?.write(contentsOf: Data(line.utf8))
    }

    @objc static func start() {
        note("starts, \(UIDevice.current.systemName) \(UIDevice.current.systemVersion), \(UIDevice.current.model)")
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            Task { @MainActor in look() }
        }
    }

    @MainActor private static func scenes() -> String {
        let app = UIApplication.shared
        let list = app.connectedScenes.map { scene -> String in
            let state: String
            switch scene.activationState {
            case .foregroundActive: state = "active"
            case .foregroundInactive: state = "inactive"
            case .background: state = "background"
            case .unattached: state = "unattached"
            @unknown default: state = "?"
            }
            return String(scene.session.persistentIdentifier.prefix(8)) + " " + state
        }
        return "scenes [" + list.joined(separator: ", ") + "], open sessions \(app.openSessions.count)"
    }

    @MainActor private static func look() {
        seconds += 1
        let actions = CartoucheGameActions.shared
        let now = "work \(actions.work.map { "\($0.kind) \($0.stage)" } ?? "none"), running \(actions.running != nil), "
            + "notice \(actions.notice.map { $0.title + " / " + $0.message } ?? "none"), " + scenes()
        if now != said {
            said = now
            note(now)
        }
        let order = documents.appendingPathComponent("go.txt")
        guard let text = try? String(contentsOf: order, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(at: order)
        for line in text.split(separator: "\n") {
            run(String(line))
        }
    }

    @MainActor private static func run(_ order: String) {
        note("order: " + order)
        if order == "byhand" || order == "itself" {
            UserDefaults.standard.set(order, forKey: "CartoucheEssaiReopen")
            return
        }
        // "opens 4", "window fix", "bench open,uikit": how many times Cartouche
        // opens itself, whether CartoucheVisionWindow.m runs in the game, and
        // the ways the game asks for its window, one after the other.
        let words = order.split(separator: " ").map(String.init)
        let keys = ["opens": "CartoucheEssaiOpens", "window": "CartoucheEssaiWindow", "bench": "CartoucheEssaiBench"]
        if words.count == 2, let key = keys[words[0]] {
            UserDefaults.standard.set(words[1], forKey: key)
            return
        }
        let apps = DataManager.shared.model.apps
        guard let app = apps.first else {
            note("no game among \(apps.count) apps")
            return
        }
        switch order {
        case "sign":
            Task { @MainActor in
                do {
                    try await app.signApp(force: false)
                    note("signed")
                } catch {
                    note("not signed: \(error)")
                }
            }
        case "keep":
            CartoucheGameKeeping.shared.keepsConsoleOpen = true
        case "leave":
            CartoucheGameKeeping.shared.keepsConsoleOpen = false
        case "play":
            note("plays \(app.displayName), " + (app.appInfo.relativeBundlePath ?? "no folder"))
            CartoucheGameActions.shared.play(app)
        case "console":
            CartoucheGameActions.shared.showConsole()
        case "resume":
            CartoucheGameActions.shared.resumeRunningGame()
        case "quit":
            CartoucheGameActions.shared.quitRunningGame()
        default:
            note("unknown order")
        }
    }
}
