//
//  CartoucheHomeInPlace.swift
//  Cartouche
//
//  A game started in Cartouche's place has a Home button too
//  (docs/decisions/247.md). There, the game is Cartouche's own process, and
//  nothing of the console runs while it plays: Cartouche's code in the
//  game's process shows the button over the game, pauses it under a screen
//  of Cartouche's, and, should the player go back to Cartouche, ends the
//  game and opens Cartouche again (launcher/Guest/CartoucheInPlaceHome.m).
//  This is what Cartouche tells that code, and reads back from it, by two
//  files in the game's data folder:
//
//  - before each start, behind the console or in Cartouche's place
//    (CartoucheGameActions.prepareStart): the button's words and its
//    screen's, in Cartouche's language, Library/Cartouche/HomeInPlace.plist
//    (CartoucheInPlaceHomeFile);
//  - each pause of the game by its button, as it began, every 15 seconds
//    while it lasted, and as it ended, Library/Cartouche/HomesInPlace.plist
//    (CartoucheInPlaceHomeRecordFile): Cartouche takes it as it opens again
//    after the game, for its journal and the measurements
//    (CartoucheTelemetry.notePausesInPlace). They say how the player asked
//    for Cartouche, whether they went back to it, and how long it took to
//    open again.
//
//  Foundation only, tested on its own by launcher/Package.swift.
//

import Foundation

enum CartoucheHomeInPlace {
    /// In the game's data folder (CartoucheInPlaceHomeFile).
    static let file = "Library/Cartouche/HomeInPlace.plist"
    /// In the game's data folder (CartoucheInPlaceHomeRecordFile).
    static let recordFile = "Library/Cartouche/HomesInPlace.plist"
    static let version = 1
    /// The preference that says the player was told, once, how to bring the
    /// Home button back once it has faded away: over a game behind the
    /// console (CartoucheGameScreen), or over one in Cartouche's place.
    static let fadesToldKey = "CartoucheHomeFadeHintShown"

    /// The words of the button and of its screen, in Cartouche's language.
    struct Words: Equatable {
        /// What the button does, for VoiceOver, and the button of its screen
        /// that does it.
        let back: String
        /// Why the game is paused, and what going back costs.
        let message: String
        /// The other button of the screen.
        let resume: String
        /// While the game ends and Cartouche opens.
        let leaving: String
        /// Before that, while a game that saves as it ends does so.
        let saving: String
        /// The line over the button as a controller with two sticks to hold
        /// connects.
        let sticks: String
        /// The line over the button as it fades away; nil once the player
        /// was told.
        let fades: String?
    }

    /// Writes in HOME, the data folder of a game about to start, the GAME's
    /// name and the WORDS of its Home button in Cartouche's place.
    static func write(game: String, words: Words, home: URL) throws {
        let url = home.appendingPathComponent(file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var plist: [String: Any] = [
            "game": game, "back": words.back, "message": words.message, "resume": words.resume,
            "leaving": words.leaving, "saving": words.saving, "sticks": words.sticks, "version": version,
        ]
        plist["fades"] = words.fades
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try data.write(to: url, options: .atomic)
    }

    /// What the file in HOME says, nil without one.
    static func written(home: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: home.appendingPathComponent(file)) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    /// How the player asked for Cartouche.
    enum Way: String {
        /// The button on the screen.
        case button
        /// A controller's Home button.
        case controller
        /// Both sticks of a controller, held in.
        case sticks
    }

    /// How a pause by the Home button ended.
    enum Ending: String {
        /// The player resumed the game.
        case resume
        /// The player went back to Cartouche, which ended the game.
        case left
        /// The game ended in it otherwise: closed from the App Switcher, or
        /// ended by iOS.
        case ended
    }

    /// A pause of the game by its Home button, as its process recorded it.
    struct Recorded: Equatable {
        /// When it began.
        let paused: Date
        /// How the player asked for it: nil for a way this version does not
        /// know.
        let way: Way?
        let ending: Ending
        /// How long it lasted: for one the game ended in, as long as its
        /// last reading says.
        let seconds: TimeInterval

        /// How long Cartouche took to open again after the player went back
        /// to it, open at NOW: nil for a pause that ended otherwise.
        func reopened(now: Date) -> TimeInterval? {
            guard ending == .left else { return nil }
            return max(0, now.timeIntervalSince(paused) - seconds)
        }
    }

    /// The pauses the game's process recorded in HOME, the oldest first.
    /// Entries that are not a pause are left out.
    static func record(home: URL) -> [Recorded] {
        guard let data = try? Data(contentsOf: home.appendingPathComponent(recordFile)),
              let entries = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [[String: Any]] else {
            return []
        }
        return entries.compactMap { entry in
            guard let paused = entry["paused"] as? Date else { return nil }
            return Recorded(paused: paused, way: (entry["by"] as? String).flatMap(Way.init(rawValue:)),
                            ending: (entry["ending"] as? String).flatMap(Ending.init(rawValue:)) ?? .ended,
                            seconds: max(0, (entry["seconds"] as? NSNumber)?.doubleValue ?? 0))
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

    /// The journal's line for PAUSE of the game NAME, Cartouche open again
    /// at NOW.
    static func note(_ pause: Recorded, game name: String, now: Date) -> String {
        let seconds = String(Int(pause.seconds.rounded()))
        let asked: String
        switch pause.way {
        case .button: asked = "its Home button"
        case .controller: asked = "the controller's Home button"
        case .sticks: asked = "both sticks held"
        case nil: asked = "an unknown way"
        }
        let how: String
        switch pause.ending {
        case .resume:
            how = "Resume after " + seconds + " s"
        case .left:
            let opened = String(Int((pause.reopened(now: now) ?? 0).rounded()))
            how = "back to Cartouche after " + seconds + " s, which ended the game; Cartouche open again " + opened + " s later"
        case .ended:
            how = "the game ended in it, " + seconds + " s or more after it began"
        }
        return name + ": in Cartouche's place, " + asked + " paused the game; " + how
    }

    /// The fields of game.homeInPlace for PAUSE (telemetry/README.md),
    /// Cartouche open again at NOW: how the player asked for Cartouche, how
    /// the pause ended, how long it lasted, and how long Cartouche took to
    /// open again, an hour at most.
    static func fields(of pause: Recorded, now: Date) -> [String: CartoucheTelemetryValue] {
        var fields: [String: CartoucheTelemetryValue] = [
            "ended": .text(pause.ending.rawValue), "seconds": .number(pause.seconds.rounded()),
        ]
        if let way = pause.way { fields["by"] = .text(way.rawValue) }
        if let reopened = pause.reopened(now: now) { fields["reopened"] = .number(min(reopened, 3600).rounded()) }
        return fields
    }
}
