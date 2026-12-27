//
//  GalleryCrashing.swift
//  Cartouche Builder
//
//  The gallery's pages of a game that a commit of nxnative crashes as it
//  starts (decision 255), as Kirby and the Forgotten Land was from the 7th
//  to the 19th of December 2026: the library's card, its tile and its
//  sheet, nxnative having fixed it since; its sheet while nxnative has not,
//  a build of it coming from an older commit, and while its own build runs,
//  which stays; the menu bar's list; and a batch that built it from that
//  older commit, the next game from the newest. Its builds and the commits
//  are made up.
//

import BuilderKit
import Foundation

extension Gallery {
    static let crashingTitleID = "01004D300C5AE000"
    /// The last commit known to run it.
    static let lastToRunIt = "9e41b7c05d2a"

    /// LIBRARY with Kirby as the engine says it (crashing.py) on PAGE, one
    /// of these; as it is on the others.
    static func crash(_ library: inout Library, on page: Page) {
        guard [Page.gameCrashing, .gameCrashingOlder, .gameCrashingKept, .menubarCrashing, .activityCrashing].contains(page),
              let index = library.games.firstIndex(where: { $0.titleID == crashingTitleID }) else { return }
        var game = library.games[index]
        switch page {
        case .gameCrashingOlder:
            game.reasons = ["crashing"]
            game.crashing = GameCrashing(ipa: true, mac: true, newest: true, older: lastToRunIt)
        case .gameCrashingKept, .activityCrashing:
            game.state = .upToDate
            game.due = false
            game.reasons = ["up_to_date"]
            game.crashing = GameCrashing(newest: true, older: lastToRunIt)
        default:
            game.reasons = ["crashing", "named"]
            game.crashing = GameCrashing(ipa: true, mac: true)
        }
        library.games[index] = game
        if page == .activityCrashing, let next = library.games.firstIndex(where: { $0.titleID == "0100152000022000" }) {
            library.games[next].state = .building
        }
    }

    /// The batch that built Kirby from there, alone, back to the newest for
    /// Mario Kart 8 Deluxe, building now (status.py).
    static var crashingBatch: BatchStatus {
        let status: [String: Any] = [
            "pid": 4242, "scheduled": false, "state": "building", "started": "@-1900", "updated": "@-1", "head": head, "latest": head, "running": true,
            "games": [
                ["title_id": crashingTitleID, "name": "Kirby and the Forgotten Land", "reasons": ["crashing"], "state": "built", "started": "@-1900",
                 "ended": "@-610", "duration": 890, "ipa": "/Volumes/Jeux/iPhone/Kirby and the Forgotten Land.ipa", "commit": lastToRunIt,
                 "fallback": true, "split": false, "crashing": true, "makes": ["ios", "mac"], "platform": "mac", "mac": "built", "mac_only": false,
                 "mac_duration": 400],
                ["title_id": "0100152000022000", "name": "Mario Kart 8 Deluxe", "reasons": ["profile", "shared"], "state": "building",
                 "stage": "shaders", "step": tr("gallery.pipelines10882410", "Pipelines 1,088 / 2,410"), "k": 1088, "n": 2410, "frac": 0.45,
                 "overall": 0.52, "eta": 520, "started": "@-600", "commit": String(head.prefix(12)), "fallback": false, "split": false,
                 "crashing": false, "makes": ["ios", "mac"], "platform": "ios", "mac": "waiting", "mac_only": false],
            ] as [[String: Any]],
            "lines": [String](),
        ]
        return decoded(BatchStatus.self, status)
    }
}
