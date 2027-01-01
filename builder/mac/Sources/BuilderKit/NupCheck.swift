//
//  NupCheck.swift
//  Cartouche on the Mac
//
//  A Switch 2 game's NUP, read whole by the engine in the background before
//  it is built (cartouche_builder/checks.py, decision 202): nxnative's
//  pack_nup.py --verify checks each of its files against its size and
//  SHA-256. A NUP found damaged is no longer built until it changes; the
//  library and the game's sheet say so, the iPhone reads it as a failure in
//  the Mac's words (BridgeBuilds.swift), and the measurements learn it once
//  (builder.skipped, cause damaged, at the step "check"): the numbers, never
//  a name or a path. Each .nup of a game split over several (nups.py,
//  decision 277) is read on its own, and the check told is the one that
//  matters most, with the file it is of.
//

import Foundation

public struct NupCheck: Codable, Equatable {
    public enum State: String, Codable {
        /// To be read, or being read now.
        case waiting, checking
        /// Every file matches; some do not, or the container itself is cut
        /// short; the check could not tell (tried again later).
        case sound, damaged, unknown

        public init(from decoder: Decoder) throws {
            self = State(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .unknown
        }
    }

    public var state: State
    /// How many files the NUP holds, and how many of them are damaged: 0
    /// for a container cut short, which nxnative reads none of.
    public var files: Int
    public var damaged: Int
    /// When it was checked ("" while it never was), with which nxnative.
    public var at: String?
    public var commit: String?
    /// What nxnative said, for the player.
    public var log: String?
    /// The check's name, which says neither the file's name nor its path.
    public var key: String?
    /// Of a game split over several .nup files, the one this check is of, its
    /// path: "" of a game in one. Shown to the player, never sent.
    public var nup: String?

    public init(state: State, files: Int = 0, damaged: Int = 0, at: String? = nil, commit: String? = nil, log: String? = nil, key: String? = nil,
                nup: String? = nil) {
        self.state = state
        self.files = files
        self.damaged = damaged
        self.at = at
        self.commit = commit
        self.log = log
        self.key = key
        self.nup = nup
    }

    enum CodingKeys: String, CodingKey { case state, files, damaged, at, commit, log, key, nup }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = try c.decodeIfPresent(State.self, forKey: .state) ?? .unknown
        files = (try? c.decodeIfPresent(Int.self, forKey: .files)) ?? 0
        damaged = (try? c.decodeIfPresent(Int.self, forKey: .damaged)) ?? 0
        at = try? c.decodeIfPresent(String.self, forKey: .at)
        commit = try? c.decodeIfPresent(String.self, forKey: .commit)
        log = try? c.decodeIfPresent(String.self, forKey: .log)
        key = try? c.decodeIfPresent(String.self, forKey: .key)
        nup = try? c.decodeIfPresent(String.self, forKey: .nup)
    }

    public var date: Date? { at.flatMap { $0.isEmpty ? nil : ISODate.parse($0) } }
    /// Waiting for its check, or being read.
    public var pending: Bool { state == .waiting || state == .checking }
    /// The name of the file it is of; nil of a game in one .nup.
    public var nupName: String? { nup.flatMap { $0.isEmpty ? nil : ($0 as NSString).lastPathComponent } }

    /// The events for the NUPs of LIBRARY found damaged that were not told
    /// yet (SENT, by their keys): builder.skipped, its cause damaged, at the
    /// step "check", with how many files the NUP holds and how many are
    /// damaged, and the nxnative that checked it. Never a name, a message or
    /// a path.
    public static func events(_ library: Library, sent: Set<String>) -> [(key: String, event: BatchEvent)] {
        library.games.compactMap { game in
            guard let check = game.check, check.state == .damaged, let key = check.key, !key.isEmpty, !sent.contains(key) else { return nil }
            var fields: [String: TelemetryValue] = ["cause": .text("damaged"), "stage": .text("check"), "source": .text(game.kind),
                                                    "files": .count(check.files), "damagedFiles": .count(check.damaged)]
            if let commit = check.commit.flatMap(BuilderTelemetry.commit) { fields["nxnative"] = .text(commit) }
            return (key, BatchEvent("builder.skipped", game: game.titleID, fields: fields))
        }
    }
}

extension Game {
    /// Built from several .nup files: its base game, its updates, its DLC.
    public var inSeveralNups: Bool { (nups ?? 0) > 1 }
}
