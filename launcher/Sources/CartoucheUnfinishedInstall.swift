//
//  CartoucheUnfinishedInstall.swift
//  Cartouche
//
//  An install of a game, or its copy to the games folder, whose end
//  Cartouche never saw: the player closed it, iOS ended it in the
//  background, or it crashed. It opened again on its console without the
//  game and without a word, and neither a report nor the measurements knew
//  of it: in December, one file chosen for a game in ten ended so. What is
//  under way is written down as it goes, and what is still there at the next
//  opening is told then (CartoucheGameUnfinished.swift).
//

import Foundation

/// The install or the copy, as it was when Cartouche last wrote it down.
struct CartoucheUnfinishedInstall: Codable, Equatable {
    /// The game's name, or its IPA's until the IPA is read.
    var name: String
    /// Whether the game went to the games folder: an install otherwise.
    var isCopy = false
    /// Where the game came from, as `game.installed` names it: "file",
    /// "smb", "cloud"; nil for a copy.
    var from: String?
    /// What its card said, for the report.
    var step: String
    /// The same, as a key (CartoucheGameWork.stage).
    var stage: String
    /// How far it had got, from 0 to 1; nil while nothing was measured.
    var fraction: Double?
    var started: Date
    /// When Cartouche last wrote it down.
    var seen: Date
    /// Whether Cartouche was on screen then, and whether iOS had taken the
    /// step, to go on with it once the player leaves
    /// (CartoucheContinuedWork).
    var inFront: Bool
    var outside: Bool
    /// Whether iOS said that it was ending Cartouche: it does as the player
    /// takes a running app out of the app switcher, and not as it crashes,
    /// nor as iOS ends one it had suspended
    /// (https://developer.apple.com/forums/thread/758118).
    var closed = false

    /// How long it ran, as far as Cartouche knows.
    var seconds: TimeInterval { max(0, seen.timeIntervalSince(started)) }

    /// Why it did not finish, and how far it was, for its report and its
    /// `error` event.
    var failure: CartoucheFailure {
        CartoucheFailure(.interrupted, stage: stage, fraction: fraction, seconds: seconds,
                         details: ["inFront": .flag(inFront), "outside": .flag(outside), "closed": .flag(closed)])
    }

    /// What its `error` event says of where the game came from.
    var measures: [String: CartoucheTelemetryValue] {
        from.map { ["from": .text($0)] } ?? [:]
    }
}

/// Where it is written down: in Cartouche's defaults, which its end, however
/// it comes, leaves as they were.
struct CartoucheUnfinishedMark {
    static let standard = CartoucheUnfinishedMark(defaults: .standard)
    static let key = "CartoucheInstallUnderWay"

    let defaults: UserDefaults

    func write(_ install: CartoucheUnfinishedInstall) {
        guard let data = try? JSONEncoder().encode(install) else { return }
        defaults.set(data, forKey: Self.key)
    }

    func clear() {
        defaults.removeObject(forKey: Self.key)
    }

    /// What was under way when Cartouche last ended, once: it is wiped as it
    /// is read.
    func take() -> CartoucheUnfinishedInstall? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        clear()
        return try? JSONDecoder().decode(CartoucheUnfinishedInstall.self, from: data)
    }
}
