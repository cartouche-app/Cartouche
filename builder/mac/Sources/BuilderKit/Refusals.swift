//
//  Refusals.swift
//  Cartouche Builder
//
//  A build that stopped on the player's prod.keys or on the game's own
//  files (cartouche_builder/causes.py, decision 254): theirs to mend, not
//  nxnative's, which would refuse them again at any of its commits. The
//  engine says what to do in the player's words; here is what the app does
//  beside them: whether it offers to choose other prod.keys, when it says
//  the game is tried again, and which games a batch left aside, and why.
//

import Foundation

extension GameAttempt {
    /// prod.keys stopped it: none chosen, older than the game, or not the
    /// console's.
    public var stoppedOnKeys: Bool {
        ["keys", "old_keys", "wrong_keys"].contains(cause ?? "")
    }

    /// The player's prod.keys or the game's files stopped it, as its words
    /// say, whatever nxnative's commit.
    public var stoppedOnKeysOrFiles: Bool {
        stoppedOnKeys || ["damaged", "no_ticket", "no_base", "needs_update", "bits", "several_games", "no_game"].contains(cause ?? "")
    }
}

/// When a game whose last build did not go through is tried again, as the
/// engine plans it (cartouche_builder/planner.py). Of a refusal, what mends
/// it alone: nxnative's next commit makes the game due as well, and would
/// refuse the same keys and the same files.
public enum TriedAgain: Equatable, Sendable {
    /// At the next build: it was left aside, or something changed since.
    case nextBuild
    /// Once prod.keys change: another file, or the same one dumped again.
    case otherKeys
    /// Once the game's files change: copied again, or an update added.
    case otherFiles
    /// Once nxnative or the game's files change.
    case changes

    public var words: String {
        switch self {
        case .nextBuild: return tr("gameDetail.itIsTriedAgainAt", "It is tried again at the next build.")
        case .otherKeys: return tr("gameDetail.itIsTriedAgainOnce", "It is tried again once your prod.keys change.")
        case .otherFiles: return tr("gameDetail.itIsTriedAgainOnceIts", "It is tried again once its files change.")
        case .changes: return tr("gameDetail.itIsTriedAgainWhen", "It is tried again once nxnative or its files change.")
        }
    }
}

extension Game {
    /// When the game is tried again after ATTEMPT, its last that did not
    /// build: its app for this Mac when MAC, its IPA otherwise.
    public func triedAgain(after attempt: GameAttempt, mac: Bool = false) -> TriedAgain {
        let due = mac ? self.mac?.due == true : [.due, .queued, .building].contains(state)
        if attempt.result == "skipped" || due { return .nextBuild }
        // Held for its keys or its files; a game up to date, whose build
        // asked for again failed on them, is due for nothing else once they
        // change.
        guard mac ? self.mac?.failed == true : state == .failed else { return .changes }
        return attempt.stoppedOnKeys ? .otherKeys : attempt.stoppedOnKeysOrFiles ? .otherFiles : .changes
    }

    /// Whether other prod.keys are what ATTEMPT lacks, for the app to offer
    /// to choose them: any, when none is chosen or its file is gone (HAVEKEYS
    /// false); others than those nxnative refused, until they change.
    public func wantsKeys(after attempt: GameAttempt, mac: Bool = false, haveKeys: Bool) -> Bool {
        guard attempt.stoppedOnKeys else { return false }
        return attempt.cause == "keys" ? !haveKeys : triedAgain(after: attempt, mac: mac) != .nextBuild
    }

    /// The same of the game's last attempts, of its IPA and of its app for
    /// this Mac, for the end of a batch.
    public func wantsKeys(haveKeys: Bool) -> Bool {
        if onIOS, let attempt, wantsKeys(after: attempt, haveKeys: haveKeys) { return true }
        if onMac, let attempt = mac?.attempt, wantsKeys(after: attempt, mac: true, haveKeys: haveKeys) { return true }
        return false
    }

    /// The game waits for its files or for prod.keys to change, not for
    /// nxnative: its last attempt says so better than "failed at this commit
    /// of nxnative".
    public var refused: Bool {
        guard state == .failed else { return false }
        return (onIOS ? attempt : mac?.attempt)?.stoppedOnKeysOrFiles == true
    }
}

extension BatchStatus {
    /// The games the batch left aside, each with why: no prod.keys, no
    /// room, the Mac's Xcode. They are no failures of theirs, and the batch
    /// did not go as the player wanted either.
    public var leftAside: [GameProgress] {
        games.filter { $0.state == "skipped" && $0.shownError != nil }
    }

    /// Something of the batch wants a look: it could not run, a game failed,
    /// or one was left aside. No green tick then.
    public var wentWrong: Bool {
        state == "failed" || !leftAside.isEmpty || games.contains { $0.state == "failed" }
    }
}
