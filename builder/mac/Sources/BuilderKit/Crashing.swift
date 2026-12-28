//
//  Crashing.swift
//  Cartouche Builder
//
//  The games that a commit of nxnative crashes as they start (decision
//  255). nxnative has no releases: a commit can build every game and crash
//  some of them, as it did Kirby and the Forgotten Land from the 7th to the
//  19th of December 2026, and no build says so. The players' sessions do,
//  and the project lists these commits (decision 251). The engine reads the
//  list each time it checks nxnative (cartouche_builder/crashing.py): it
//  builds again a game built from one of them, from the newest commit once
//  that one runs it, else from the last known to, and leaves a game that
//  the newest alone crashes as it is. The library and the game's page say
//  so, in the words below.
//

import Foundation

/// What crashes a game as it starts: its own builds, nxnative's newest
/// commit, or both.
public struct GameCrashing: Codable, Equatable, Sendable {
    /// Its IPA crashes, and its app for this Mac.
    public var ipa: Bool
    public var mac: Bool
    /// nxnative's newest commit crashes it.
    public var newest: Bool
    /// The commit a build of it comes from in the newest's place, its
    /// first digits: "" when none is known to run it, or the newest does.
    public var older: String

    /// A build of it runs, now: from the newest commit, or from an older one.
    public var isMended: Bool { !newest || !older.isEmpty }

    private enum CodingKeys: String, CodingKey { case ipa, mac, newest, older }

    public init(ipa: Bool = false, mac: Bool = false, newest: Bool = false, older: String = "") {
        self.ipa = ipa
        self.mac = mac
        self.newest = newest
        self.older = older
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ipa = (try? c.decodeIfPresent(Bool.self, forKey: .ipa)) ?? false
        mac = (try? c.decodeIfPresent(Bool.self, forKey: .mac)) ?? false
        newest = (try? c.decodeIfPresent(Bool.self, forKey: .newest)) ?? false
        older = (try? c.decodeIfPresent(String.self, forKey: .older)) ?? ""
    }
}

extension Game {
    /// What the player has of it crashes as it starts: its IPA, its app for
    /// this Mac, or both.
    public var crashes: Bool { crashing.map { $0.ipa || $0.mac } ?? false }
    /// Its app for this Mac alone does, its IPA running.
    public var onlyMacAppCrashes: Bool { crashes && crashing?.ipa == false && onIOS }

    /// The engine's reasons for a game built again because it crashes: its
    /// IPA, or its app for this Mac alone.
    public static let crashReasons: Set<String> = ["crashing", "mac_crashing"]

    /// Due because it crashes as it starts: a build of it runs.
    public var dueForCrash: Bool {
        state == .due && !Game.crashReasons.isDisjoint(with: reasons)
    }

    /// What its page says first of a game that crashes as it starts, or
    /// would, built from nxnative's newest commit; nil for the others.
    public var crashingTitle: String? {
        guard let crashing, crashes || canBuild else { return nil }
        guard crashes else { return tr("crashing.theNewestNxnativeCrashesIt", "The newest nxnative crashes it as it starts") }
        if onlyMacAppCrashes { return tr("crashing.itsMacAppCrashesAsIt", "Its Mac app crashes as it starts") }
        return onMac && !crashing.mac ? tr("crashing.itsIpaCrashesAsIt", "Its IPA crashes as it starts")
            : tr("crashing.thisGameCrashesAsIt", "This game crashes as it starts")
    }

    /// And under it: how Cartouche knows, whether nxnative has fixed it, and
    /// what a build of it comes from until then.
    public var crashingText: String? {
        guard let crashing, crashingTitle != nil else { return nil }
        let older = String(crashing.older.prefix(8))
        if crashes {
            guard crashing.newest else {
                return tr("crashing.fixedSince", "The nxnative it was built from crashes it as it starts, as the sessions of Cartouche’s players show. nxnative has fixed that since: rebuild it.")
            }
            return older.isEmpty
                ? tr("crashing.notFixedYet", "The nxnative it was built from crashes it as it starts, as the sessions of Cartouche’s players show. nxnative has not fixed that yet: Cartouche offers to rebuild it once it has.")
                : trf("crashing.rebuiltFromAnOlderOne", "The nxnative it was built from crashes it as it starts, as the sessions of Cartouche’s players show. nxnative has not fixed that yet: rebuilt, it comes from %@, the last commit known to run it.", "\(older)")
        }
        if state == .upToDate || state == .notFollowed {
            return tr("crashing.itStaysAsItIs", "The sessions of Cartouche’s players show it. The build you have runs: the game stays as it is until nxnative fixes that.")
        }
        return older.isEmpty
            ? tr("crashing.betterWaitToBuildIt", "The sessions of Cartouche’s players show it. Better wait until nxnative fixes that before you build it.")
            : trf("crashing.builtFromAnOlderOne", "The sessions of Cartouche’s players show it. Until nxnative fixes that, it is built from %@, the last commit known to run it.", "\(older)")
    }
}

extension GameProgress {
    /// The older commit it was built from, or builds from, alone, the last
    /// known to run it, the newest crashing it as it starts and the other
    /// games building from the newest: not the last commit that built on
    /// this Mac.
    public var crashingCommit: String? {
        crashing == true ? fallbackCommit : nil
    }
}
