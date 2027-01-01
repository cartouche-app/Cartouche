//
//  GalleryNups.swift
//  Cartouche Builder
//
//  The gallery's game whose NUP, copied again since its build, was read
//  whole before the next one and found damaged (decision 202): in one NUP,
//  and split over three, its base game, its update and its DLC each in a
//  file of its own (decision 277), its update damaged, which its sheet
//  names. Its numbers and its files are made up.
//

import BuilderKit
import Foundation

extension Gallery {
    static let damagedTitleID = "01006A800016E000"

    /// LIBRARY with Super Smash Bros. Ultimate not built until the damaged
    /// file changes, on PAGE, one of these: first, its tile beside its sheet.
    /// As it is on the others.
    static func damage(_ library: inout Library, on page: Page) {
        guard page == .gameDamaged || page == .gameNups,
              let index = library.games.firstIndex(where: { $0.titleID == damagedTitleID }) else { return }
        var game = library.games.remove(at: index)
        game.state = .damaged
        game.due = false
        game.reasons = ["damaged"]
        var check = NupCheck(state: .damaged, files: 214, damaged: 3, at: ISO8601DateFormatter().string(from: Date().addingTimeInterval(-2 * 3_600)),
                             commit: String(head.prefix(12)), log: "/tmp/smash-check.log", key: "5f0e3b2a91c4d7e8")
        if page == .gameNups {
            let update = "Super Smash Bros. Ultimate [01006A800016E800].nup"
            check.files = 52
            check.nup = "/Volumes/Jeux/Switch/Smash/\(update)"
            game.nups = 3
            // As the engine says it (cartouche_builder/planner.py).
            game.detail = engineWords("plan.damaged_nup", ["nup": update, "count": "\(check.damaged)", "files": "\(check.files)"])
        } else {
            game.detail = engineWords("plan.damaged", ["count": "\(check.damaged)", "files": "\(check.files)"])
        }
        game.check = check
        library.games.insert(game, at: 0)
    }
}
