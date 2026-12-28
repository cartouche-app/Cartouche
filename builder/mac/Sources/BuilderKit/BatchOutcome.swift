//
//  BatchOutcome.swift
//  BuilderKit
//
//  How a batch that ended went, in a few words: those of its card on the
//  Builds page (ActivityView.swift), and of the notification of its end. The
//  games it left aside, each with why, are Refusals.swift's.
//

import Foundation

extension BatchStatus {
    public var built: [GameProgress] { games.filter { $0.state == "built" } }
    public var failed: [GameProgress] { games.filter { $0.state == "failed" } }

    public enum Outcome: Equatable {
        /// Every game it came to is built, or none was due.
        case done
        /// The player stopped it.
        case stopped
        /// A game is not built, or the batch could not go on.
        case trouble
    }

    public var outcome: Outcome {
        wentWrong ? .trouble : wasStopped ? .stopped : .done
    }

    /// Whether the player stopped it: a batch whose games were all stopped
    /// one by one stopped too.
    private var wasStopped: Bool {
        state == "stopped" || (state != "failed" && built.isEmpty && failed.isEmpty && leftAside.isEmpty && games.contains { $0.state == "stopped" })
    }

    /// What it did, in one line: the games built, failed and left aside, or
    /// after how many it ended before its last.
    public var headline: String {
        let built = self.built.count, failed = self.failed.count, skipped = leftAside.count
        if state == "failed", built + failed + skipped == 0 {
            return tr("activity.batchCouldNotRun", "The batch could not run")
        }
        if state == "failed" || wasStopped {
            return tr("activity.stopped", "Stopped") + (built > 0 ? (built == 1 ? trf("activity.afterGames.one", " after %@ game", "\(built)") : trf("activity.afterGames", " after %@ games", "\(built)")) : "")
        }
        var parts: [String] = []
        if built > 0 { parts.append(built == 1 ? trf("activity.built.one", "%@ built", "\(built)") : trf("activity.built", "%@ built", "\(built)")) }
        if failed > 0 { parts.append(failed == 1 ? trf("activity.failed.one", "%@ failed", "\(failed)") : trf("activity.failed", "%@ failed", "\(failed)")) }
        if skipped > 0 { parts.append(skipped == 1 ? trf("activity.leftAside.one", "%@ skipped", "\(skipped)") : trf("activity.leftAside", "%@ skipped", "\(skipped)")) }
        return parts.isEmpty ? tr("activity.nothingWasDue", "Nothing was due") : parts.joined(separator: ", ")
    }

    /// Whether it ended since BEFORE, what the app read at its last look: it
    /// was running then, or began since and was over before this look, as a
    /// nightly batch whose drive is unplugged.
    public func ended(since before: BatchStatus) -> Bool {
        running == false && (before.running == true || before.started != started)
    }

    /// What tells the player of its end, or nil: none of its games was due,
    /// or it stopped before the first; or it could not run, for the reason
    /// PREVIOUS, the batch before it, gave too: a NAS away for two weeks is
    /// told once, not every night.
    public func notice(after previous: BatchStatus?) -> (title: String, body: String)? {
        let blocked = state == "failed"
        if blocked, built.isEmpty, let previous, previous.state == "failed", previous.error == error { return nil }
        guard blocked || !built.isEmpty || !failed.isEmpty || !leftAside.isEmpty else { return nil }
        // Built, but not for this Mac: its Mac app failed after its IPA.
        let macFailed = games.filter { $0.shownMacError != nil && $0.mac == "failed" }
        let names = { (games: [GameProgress]) in games.map(\.name).joined(separator: ", ") }
        var lines: [String] = []
        if blocked, let error, !error.isEmpty { lines.append(error) }
        if !built.isEmpty { lines.append(tr("appModel.built", "Built: ") + names(built)) }
        if !failed.isEmpty { lines.append(tr("appModel.failed", "Failed: ") + names(failed)) }
        if !leftAside.isEmpty { lines.append(tr("appModel.leftAside", "Skipped: ") + names(leftAside)) }
        if !macFailed.isEmpty { lines.append(tr("appModel.macAppFailed", "Mac app failed: ") + names(macFailed)) }
        let title: String
        if !blocked, !failed.isEmpty || !macFailed.isEmpty {
            title = tr("appModel.buildsEndedWithFailures", "Builds ended, with failures")
        } else if blocked || !leftAside.isEmpty {
            title = headline
        } else {
            title = tr("appModel.yourGamesAreReady", "Your games are ready")
        }
        return (title, lines.joined(separator: "\n"))
    }
}
