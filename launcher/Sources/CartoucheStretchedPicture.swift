//
//  CartoucheStretchedPicture.swift
//  Cartouche
//
//  Stretch the picture, a choice of each game's own in its settings, beside
//  nxnative's: in landscape, the game's picture fills the whole screen,
//  stretched, rather than keeping its shape between two black bands. Off
//  until the player turns it on: then nothing changes from before, the
//  picture keeps its shape, as nxnative fits it (docs/decisions/229.md).
//
//  The player's choice is kept in the game's preferences, beside nxnative's
//  own choices, under a key nxnative does not read; the game's settings
//  page shows it among nxnative's rows (CartoucheGameSettings.swift). As
//  Play starts one of nxnative's games, behind the console or in
//  Cartouche's place, Cartouche writes it in the game's data folder:
//  Library/Cartouche/StretchedPicture.plist, which Cartouche's code in the
//  game's process reads (launcher/Guest/CartoucheStretchedPicture.m), and
//  which stretches the game's view on the screen and makes a finger on the
//  game follow it (CartoucheStretchedPictureView.m). Off, the file goes. A
//  game paused behind the console keeps what it started with until it
//  starts again. The game measurements say, for each session, whether the
//  game started with it (stretched, telemetry/README.md), as the file in
//  its data folder says.
//
//  Only the iPhone and the iPad have it: on the Mac, the game is nxnative's
//  own app, where Cartouche puts no code, and its window, in full screen
//  too, keeps the picture's shape, with bands where the window's differs.
//
//  Foundation only: tested on its own by launcher/Package.swift.
//

import Foundation

/// The player's choice to stretch a game's picture, and the file that tells
/// the game.
enum CartoucheStretchedPicture {
    /// In the game's data folder; CartoucheStretchedPictureView.m reads it
    /// (CartoucheStretchedPictureFile).
    static let file = "Library/Cartouche/StretchedPicture.plist"
    /// YES while the player stretches the picture
    /// (CartoucheStretchedPictureKey).
    static let key = "stretch"
    static let version = 1
    /// In the game's preferences: "1" while the player stretches the
    /// picture, nothing otherwise. Not a "launcher." key, which nxnative
    /// would read as one of its own.
    static let choiceKey = "cartouche.stretchPicture"
    /// The section of nxnative's settings the choice shows in, and the
    /// setting it shows before there: the place of the picture, Custom
    /// viewport (nxnative's settings.tsv).
    static let section = "Game"
    static let before = "DM_VIEWPORT_CUSTOM"

    /// Whether the player stretches the picture of the game whose
    /// preferences are CHOICES.
    static func isChosen(in choices: CartoucheGameChoices) -> Bool {
        choices.string(forKey: choiceKey) == "1"
    }

    /// Keeps the player's choice in the game's preferences CHOICES: off,
    /// no key at all.
    static func choose(_ stretching: Bool, in choices: CartoucheGameChoices) {
        choices.set(stretching ? "1" : nil, forKey: choiceKey)
    }

    /// The section of the game's settings the choice shows in, among
    /// SECTIONS, nxnative's: Game, else the first; none for a game without
    /// settings.
    static func section(among sections: [String]) -> String? {
        sections.contains(section) ? section : sections.first
    }

    /// Where the choice goes among ROWS, the rows of its section on screen:
    /// before Custom viewport, else after them all.
    static func index(among rows: [CartoucheGameSetting]) -> Int {
        rows.firstIndex { $0.env == before } ?? rows.count
    }

    /// Writes STRETCHING in HOME, the data folder of a game about to start:
    /// the file, or none at all.
    static func write(stretching: Bool, home: URL) throws {
        let url = home.appendingPathComponent(file)
        guard stretching else {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            return
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let plist: [String: Any] = [key: true, "version": version]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try data.write(to: url, options: .atomic)
    }

    /// Whether the game whose data folder is HOME started with its picture
    /// stretched, as its file says.
    static func isStretched(home: URL) -> Bool {
        guard let data = try? Data(contentsOf: home.appendingPathComponent(file)),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return false
        }
        return (plist[key] as? NSNumber)?.boolValue == true
    }
}
