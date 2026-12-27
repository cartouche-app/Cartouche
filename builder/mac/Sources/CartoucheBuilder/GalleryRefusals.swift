//
//  GalleryRefusals.swift
//  Cartouche Builder
//
//  The gallery's games whose builds stopped on the player's keys or on
//  their own files (cartouche_builder/causes.py): the sheet of a game that
//  prod.keys do not open, the sheet of one nxnative builds only with its
//  update, the end of a batch with a game for each other cause, and the end
//  of one where no prod.keys is chosen. The games are real ones; which of
//  them is refused, and why, is made up, as are their packages. The words
//  are those the player reads today: nxnative's own, in English, whatever
//  the page's language, or the engine's when it has some.
//

import BuilderKit
import Foundation

extension Gallery {
    /// A game whose build stopped: its cause, the engine's words for it, by
    /// their key in its catalog, with the values they take, and whether it
    /// failed or was skipped.
    struct Refusal {
        let titleID: String
        let name: String
        let cause: String
        let words: String
        var values: [String: String] = [:]
        var result = "failed"

        @MainActor var error: String { Gallery.said[cause] ?? Gallery.engineWords(words, values) }
    }

    /// What nxnative says of each, which the engine shows as it is
    /// (seedds/nxnative 26a80504: scripts/build_ipa_from_nsp.py and
    /// dm/tools/nx_extract/Program.cs).
    private static let arm32 = "is a 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear): Apple silicon cannot run 32-bit ARM code, and this repository runs a game's own AArch64 code, so it cannot be ported"
    static let said = [
        "wrong_keys": "no game package with a readable content meta in /Volumes/Jeux/Switch/Metroid Dread",
        "old_keys": "Metroid Dread [010093801237C800][v196608].nsp: prod.keys has no key_area_key_application_0d (master key 0d, which came with firmware 14.0.0): the keys are older than the game; dump prod.keys again from a console on firmware 14.0.0 or later",
        "needs_update": "Mario Kart 8 Deluxe v0 (1.0.0) \(arm32); game profile 0100152000022000 registers v1441792 4.0.0, v1507328 4.0.1: pack one of those versions (-p / PACKAGE) with its update in the folder",
        "no_ticket": "Kirby and the Forgotten Land [01004D300C5AE000][v0].nsp: no title key for rights ID 01004D300C5AE000000000000000000D: the package has no common ticket for it",
        "no_base": "no base game NSP found in /Volumes/Jeux/Switch/Animal Crossing: New Horizons (title ID 01006F8002326000)",
        "damaged": "nx_extract exit code 3 (full output: /Users/player/Library/Application Support/Cartouche Builder/Builds/01006A800016E000/logs/extract_v1835008.log)",
        "several_games": "more than one game in the folder: 01007EF00011E000, 0100F2C0115B6000; keep one game per folder, or name the one to pack with --title-id / TITLE_ID (a cartridge dump that holds two games)",
        "no_game": "no game package with a readable content meta in /Volumes/Jeux/Switch/Pokémon Legends: Arceus",
        "arm32": "Monster Hunter Generations Ultimate v0 (1.0.0) \(arm32)",
    ]

    /// Why each game of PAGE was refused, the one whose sheet it shows
    /// alone; none on the other pages.
    static func refusals(on page: Page) -> [Refusal] {
        let needsUpdate = Refusal(titleID: "0100152000022000", name: "Mario Kart 8 Deluxe", cause: "needs_update", words: "cause.needs_update",
                                  values: ["version": " 4.0.1"])
        switch page {
        case .gameKeys:
            return [Refusal(titleID: "010093801237C000", name: "Metroid Dread", cause: "wrong_keys", words: "cause.wrong_keys")]
        case .gameUpdate:
            return [needsUpdate]
        case .activityRefused:
            return [
                Refusal(titleID: "010093801237C000", name: "Metroid Dread", cause: "old_keys", words: "cause.old_keys",
                        values: ["file": "Metroid Dread [010093801237C800][v196608].nsp", "firmware": "14.0.0"]),
                needsUpdate,
                Refusal(titleID: "01004D300C5AE000", name: "Kirby and the Forgotten Land", cause: "no_ticket", words: "cause.no_ticket",
                        values: ["file": "Kirby and the Forgotten Land [01004D300C5AE000][v0].nsp"]),
                Refusal(titleID: "01006F8002326000", name: "Animal Crossing: New Horizons", cause: "no_base", words: "cause.no_base"),
                Refusal(titleID: "01006A800016E000", name: "Super Smash Bros. Ultimate", cause: "damaged", words: "cause.damaged",
                        values: ["part": " (Super Smash Bros. Ultimate [01006A800016E800][v1835008].nsp)"]),
                Refusal(titleID: "01007EF00011E000", name: "The Legend of Zelda: Breath of the Wild", cause: "several_games", words: "cause.several_games"),
                Refusal(titleID: "01001F5010DFA000", name: "Pokémon Legends: Arceus", cause: "no_game", words: "cause.no_game"),
                Refusal(titleID: "0100770008DD8000", name: "Monster Hunter Generations Ultimate", cause: "arm32", words: "cause.arm32"),
            ]
        case .activityKeys:
            return [("010093801237C000", "Metroid Dread"), ("01004D300C5AE000", "Kirby and the Forgotten Land"),
                    ("01006F8002326000", "Animal Crossing: New Horizons")].map {
                Refusal(titleID: $0.0, name: $0.1, cause: "keys", words: "batch.needs_keys", result: "skipped")
            }
        default:
            return []
        }
    }

    /// The games PAGE shows refused, as the engine gives them, never built,
    /// first in the library; and no prod.keys chosen, on the page that says
    /// so.
    static func refuse(in library: inout Library, _ config: inout BuilderConfig, on page: Page) {
        for refusal in refusals(on: page).reversed() {
            guard let index = library.games.firstIndex(where: { $0.titleID == refusal.titleID }) else { continue }
            let size = library.games.remove(at: index).sourceSize ?? 0
            library.games.insert(refused(refusal, size: size), at: 0)
        }
        if page == .activityKeys {
            config.keys = ""
            library.folders?.keys = nil
        }
    }

    private static func refused(_ refusal: Refusal, size: UInt64) -> Game {
        let skipped = refusal.result == "skipped"
        let game: [String: Any] = [
            "title_id": refusal.titleID, "name": refusal.name, "kind": "packages", "source": "/Volumes/Jeux/Switch/\(refusal.name)", "source_size": size,
            "followed": true, "profile": true, "state": skipped ? "due" : "failed", "due": skipped, "reasons": [skipped ? "new" : "failed_here"],
            "attempt": ["commit": String(head.prefix(12)), "at": "@-240", "result": refusal.result, "error": refusal.error, "log": "/tmp/refused.log",
                        "cause": refusal.cause] as [String: Any],
            "platforms": ["ios": true, "mac": true],
            "mac": ["folder": "/Volumes/Jeux/iPhone", "packed": true, "installs": "/Users/player/Applications", "due": skipped,
                    "reason": skipped ? "with_ipa" : "after_ipa"] as [String: Any],
        ]
        return decoded(Game.self, game)
    }

    /// The batch that ended on PAGE's refusals, as the engine says it
    /// (status.py), after Super Mario Odyssey, built, on the page of the
    /// causes; nil on the other pages.
    static func refusedBatch(on page: Page) -> BatchStatus? {
        guard page == .activityRefused || page == .activityKeys else { return nil }
        let commit = String(head.prefix(12))
        var games: [[String: Any]] = page == .activityKeys ? [] : [
            ["title_id": "0100000000010000", "name": "Super Mario Odyssey", "reasons": ["new"], "state": "built", "started": "@-2000", "ended": "@-300",
             "duration": 1130, "ipa": "/Volumes/Jeux/iPhone/Super Mario Odyssey.ipa", "commit": commit, "makes": ["ios", "mac"], "platform": "mac",
             "mac": "built", "mac_only": false, "mac_duration": 480],
        ]
        let refusals = refusals(on: page)
        for refusal in refusals {
            games.append(["title_id": refusal.titleID, "name": refusal.name, "reasons": ["new"], "state": refusal.result,
                          "stage": refusal.cause == "keys" ? "keys" : "read game files", "started": "@-244", "ended": "@-240", "duration": 2,
                          "error": refusal.error, "cause": refusal.cause, "log": "/tmp/refused.log", "commit": commit, "makes": ["ios", "mac"],
                          "platform": "ios", "mac": "", "mac_only": false])
        }
        let status: [String: Any] = [
            "pid": 4242, "scheduled": false, "state": "done", "started": "@-2010", "updated": "@-240", "ended": "@-240", "head": head, "latest": head,
            "running": false, "games": games, "lines": refusals.map { "\($0.name): \($0.error)" },
        ]
        return decoded(BatchStatus.self, status)
    }

    /// The engine's words KEY in the page's language, with VALUES in place
    /// of their {names}, from its catalog in the app; without them, the
    /// gallery ends, and says which it lacks.
    static func engineWords(_ key: String, _ values: [String: String] = [:]) -> String {
        guard let words = engineCatalog[key]?[L10n.code] else {
            FileHandle.standardError.write(Data("gallery: the engine has no words \(key) in \(L10n.code)\n".utf8))
            exit(1)
        }
        return values.reduce(words) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    private static let engineCatalog: [String: [String: String]] = {
        guard let engine = Engine.bundledPackage(),
              let data = try? Data(contentsOf: engine.appendingPathComponent("cartouche_builder/Engine.xcstrings")) else { return [:] }
        return L10n.texts(ofCatalog: data)
    }()
}
