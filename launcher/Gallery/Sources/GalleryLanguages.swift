//
//  GalleryLanguages.swift
//  CartoucheGallery
//
//  The settings of a game nxnative found no list of languages for, as a
//  Switch 2 game packed as a NUP (decision 184): the gallery's settings
//  (GallerySettings), the game's language as nxnative's settings.py lists
//  it then, its eighteen languages and its note, in a game's app made in
//  the gallery's temporary folder, read as Cartouche reads a game's
//  (CartoucheGameSetting.rows(inBundle:)). With -GalleryWork
//  languages-from-files, the game's files, beside the list, name four of
//  them in System/RegionLangMask.txt, as an edition for Asia: Japanese,
//  Korean and Chinese, neither French nor English; with
//  languages-unlisted, its files list none, as before Cartouche read them.
//

import Foundation

enum GalleryLanguages {
    /// The settings the game's page shows, nil for the gallery's own.
    static var rows: [CartoucheGameSetting]?

    /// The game's files' own line of languages.
    static let mask = "JPja KRko TWzh CNzh\n"

    /// The game's language as nxnative lists it for a game whose control
    /// data lists none (dm/games/settings.py, UNKNOWN_LANGUAGES).
    static let unlisted: [String: Any] = [
        "env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "default": "en-US", "level": "basic",
        "note": "This game's files do not list its languages, so some of these may not be in the game. It may then show another one.",
        "options": [
            ["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"], ["de", "German"],
            ["es-419", "Latin American Spanish"], ["es", "Spanish"], ["it", "Italian"], ["nl", "Dutch"], ["fr-CA", "Canadian French"],
            ["pt", "Portuguese"], ["ru", "Russian"], ["ko", "Korean"], ["zh-Hant", "Traditional Chinese"],
            ["zh-Hans", "Simplified Chinese"], ["pt-BR", "Brazilian Portuguese"], ["pl", "Polish"], ["th", "Thai"],
        ],
    ]

    static func prepare(fromFiles: Bool) {
        let app = FileManager.default.temporaryDirectory
            .appendingPathComponent("gallery-languages-\(UUID().uuidString).app", isDirectory: true)
        do {
            guard var list = try JSONSerialization.jsonObject(with: Data(GallerySettings.list.utf8)) as? [String: Any],
                  let settings = list["settings"] as? [[String: Any]] else { return }
            list["settings"] = settings.map { ($0["env"] as? String) == "DM_LANG" ? unlisted : $0 }
            let dm = app.appendingPathComponent("dm", isDirectory: true)
            try FileManager.default.createDirectory(at: dm, withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: list).write(to: dm.appendingPathComponent("launcher.json"))
            if fromFiles {
                let system = app.appendingPathComponent("romfs/System", isDirectory: true)
                try FileManager.default.createDirectory(at: system, withIntermediateDirectories: true)
                try Data(mask.utf8).write(to: system.appendingPathComponent("RegionLangMask.txt"))
            }
            rows = CartoucheGameSetting.rows(inBundle: app)
        } catch {
            FileHandle.standardError.write(Data("gallery: the game's languages: \(error)\n".utf8))
        }
    }
}
