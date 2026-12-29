//
//  CartoucheSavesWait.swift
//  Cartouche
//
//  Since when saves of the player's games have waited for their saves
//  folder (CartoucheSaveBackups), for the home to say so once some have for
//  three days (CartoucheSavesWaiting, decision 267). A folder that does not
//  answer is no error (decision 42), so that nothing else on the way of a
//  player who plays says it: only the Storage page and a game's sheet do.
//  Meanwhile, what they played since is on this device alone.
//

import Foundation

struct CartoucheSavesWait: Codable, Equatable, Sendable {
    /// How long saves wait before the home says so: longer than a weekend
    /// away from the folder's server, and well within the week a free
    /// signature lasts.
    static let patience: TimeInterval = 3 * day
    private static let day: TimeInterval = 86_400

    /// The saves folder they wait for: "<server ID>|<path>" on the iPhone,
    /// its path on the Mac.
    private(set) var place: String
    /// Since when the saves of each game have waited, by target key.
    private(set) var since: [String: Date] = [:]
    /// The player took it off the home: it stays off until no saves wait.
    private(set) var isHidden = false

    init(for place: String = "") {
        self.place = place
    }

    /// What a round with the saves folder at PLACE did, at NOW: the saves
    /// of the games LEFT, changed since they were last there, did not go;
    /// those of the games WENT did, or had nothing new. Another folder than
    /// the one before: the saves have not waited for it yet.
    mutating func note(left: Set<String>, went: Set<String>, at place: String, now: Date) {
        if place != self.place { self = CartoucheSavesWait(for: place) }
        for game in went.subtracting(left) { since[game] = nil }
        for game in left {
            // One that began after now: the clock went back meanwhile.
            if let start = since[game], start <= now { continue }
            since[game] = now
        }
        if since.isEmpty { isHidden = false }
    }

    /// The games installed are GAMES: the saves of one that no longer is
    /// wait for nothing.
    mutating func keep(_ games: Set<String>) {
        since = since.filter { games.contains($0.key) }
        if since.isEmpty { isHidden = false }
    }

    /// The player took it off the home.
    mutating func hide() {
        isHidden = !since.isEmpty
    }

    /// For how many whole days the saves that have waited longest have, at
    /// NOW: nil until they have for as long as `patience`, and once the
    /// player took it off the home.
    func days(at now: Date) -> Int? {
        guard !isHidden, let start = since.values.min() else { return nil }
        let waited = now.timeIntervalSince(start)
        return waited >= Self.patience ? Int(waited / Self.day) : nil
    }
}
