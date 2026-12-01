//
//  CartoucheControllerPauseInPlace.swift
//  Cartouche
//
//  A game started in Cartouche's place pauses too as it loses its last
//  controller while the player plays (docs/decisions/207.md). There, the
//  game is Cartouche's own process, and nothing of the console runs while
//  it plays: Cartouche's code in the game's process pauses it, as the rule
//  of CartoucheControllerLoss says, and shows Cartouche's screen over it
//  (launcher/Guest/CartoucheControllerPauseScreen.m). This is what
//  Cartouche tells that code, and reads back from it, by two files in the
//  game's data folder:
//
//  - before each start, behind the console or in Cartouche's place
//    (CartoucheGameActions.prepareStart): whether the player's switch is
//    on, System › While a game runs, and the screen's words in Cartouche's
//    language, Library/Cartouche/ControllerPause.plist
//    (CartoucheControllerPauseFile);
//  - each pause of the game there, as it began, every 15 seconds while it
//    lasted, and as it ended, Library/Cartouche/ControllerPauses.plist
//    (CartoucheControllerPauseRecordFile): Cartouche takes it as it opens
//    again after the game, for its journal and the measurements
//    (CartoucheTelemetry.notePausesInPlace). A pause that never ended is
//    one the game ended in: the player closed it from the App Switcher, or
//    iOS ended it.
//
//  Foundation only, tested on its own by launcher/Package.swift.
//

import Foundation

enum CartoucheControllerPauseInPlace {
    /// In the game's data folder (CartoucheControllerPauseFile).
    static let file = "Library/Cartouche/ControllerPause.plist"
    /// In the game's data folder (CartoucheControllerPauseRecordFile).
    static let recordFile = "Library/Cartouche/ControllerPauses.plist"
    static let version = 1

    /// Writes in HOME, the data folder of a game about to start, whether
    /// it PAUSES for its controller, the GAME's name, the MESSAGE that says
    /// why it paused, and the words of RESUME.
    static func write(pauses: Bool, game: String, message: String, resume: String, home: URL) throws {
        let url = home.appendingPathComponent(file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let plist: [String: Any] = ["pauses": pauses, "game": game, "message": message, "resume": resume, "version": version]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try data.write(to: url, options: .atomic)
    }

    /// What the file in HOME says, nil without one.
    static func written(home: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: home.appendingPathComponent(file)) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    /// A pause of the game in Cartouche's place, as its process recorded it.
    struct Recorded: Equatable {
        /// When it began.
        let paused: Date
        /// How it ended, and how long it lasted.
        let pause: CartoucheControllerLoss.Pause
    }

    /// The pauses the game's process recorded in HOME, the oldest first: an
    /// entry without an ending is a pause the game ended in, as long as its
    /// last reading says. Entries that are not a pause are left out.
    static func record(home: URL) -> [Recorded] {
        guard let data = try? Data(contentsOf: home.appendingPathComponent(recordFile)),
              let entries = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [[String: Any]] else {
            return []
        }
        return entries.compactMap { entry in
            guard let paused = entry["paused"] as? Date else { return nil }
            let seconds = max(0, (entry["seconds"] as? NSNumber)?.doubleValue ?? 0)
            let ending: CartoucheControllerLoss.Ending
            switch entry["ending"] as? String {
            case "controller": ending = .controller
            case "resume": ending = .resume
            default: ending = .ended
            }
            return Recorded(paused: paused, pause: .init(ending: ending, seconds: seconds))
        }
    }

    /// The pauses recorded in HOME, which leave the data folder: each is
    /// told once.
    static func take(home: URL) -> [Recorded] {
        let url = home.appendingPathComponent(recordFile)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let pauses = record(home: home)
        try? FileManager.default.removeItem(at: url)
        return pauses
    }

    /// The journal's line for PAUSE of the game NAME.
    static func note(_ pause: Recorded, game name: String) -> String {
        let seconds = String(Int(pause.pause.seconds.rounded()))
        let how: String
        switch pause.pause.ending {
        case .controller: how = "a controller connected after " + seconds + " s, the game came back"
        case .resume: how = "Resume after " + seconds + " s, the game played on the screen"
        case .quit, .ended: how = "the game ended in it, " + seconds + " s or more after it began"
        }
        return name + ": in Cartouche's place, no controller for 3 seconds, the game paused; " + how
    }
}
