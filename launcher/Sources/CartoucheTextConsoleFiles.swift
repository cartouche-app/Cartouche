//
//  CartoucheTextConsoleFiles.swift
//  Cartouche
//
//  The words of the player's console files (CartoucheConsoleFilesView.swift,
//  CartoucheConsoleFiles.swift), in Cartouche.xcstrings with the others
//  (CartoucheText.swift). The console on the Mac says its own of a few
//  (builder/mac/console/Console.xcstrings).
//

import Foundation

extension CartoucheText {
    // MARK: On the System page

    static var consoleFilesSection: String { s("consoleFiles.section", "Miis") }
    static var consoleFilesTitle: String { s("consoleFiles.title", "Your console’s files") }
    static var consoleFilesSectionFooter: String { s("consoleFiles.section.footer", "Mii heads and your own Miis come from your console: add its files once, and every game finds them.") }
    static var consoleFilesNone: String { s("consoleFiles.summary.none", "None") }
    static var consoleFilesHeadsSummary: String { s("consoleFiles.summary.heads", "Mii heads") }

    /// What the System page's row says of KEPT: the heads, the Miis.
    static func consoleFilesSummary(_ kept: CartoucheConsoleFilesKept) -> String {
        var parts: [String] = []
        if kept.hasSwitchHeads || kept.hasSwitch2Heads { parts.append(consoleFilesHeadsSummary) }
        if let miis = kept.miis, miis > 0 { parts.append(consoleFilesMiis(miis)) }
        if parts.isEmpty, !kept.isEmpty { parts.append(consoleFilesOther(kept.archives.count)) }
        return parts.isEmpty ? consoleFilesNone : parts.joined(separator: ", ")
    }

    // MARK: The page

    static var consoleFilesIntro: String { s("consoleFiles.intro", "Mii heads, and the Miis you made, come from your own console: Cartouche does not have them, and without them Miis have no head. Add them once, as the folder or the ZIP you copied, and every game finds them at its next start.") }
    static var consoleFilesAdd: String { s("consoleFiles.add", "Add files") }
    static var consoleFilesSwitchHeads: String { s("consoleFiles.heads.switch", "Mii heads (Switch)") }
    static var consoleFilesSwitch2Heads: String { s("consoleFiles.heads.switch2", "Mii heads (Switch 2)") }
    static var consoleFilesYourMiis: String { s("consoleFiles.miis", "Your Miis") }
    static var consoleFilesOtherData: String { s("consoleFiles.other", "Other system data") }
    static var consoleFilesHeadsAdded: String { s("consoleFiles.heads.added", "Added") }
    static var consoleFilesHeadsMissing: String { s("consoleFiles.heads.missing", "Missing") }
    static var consoleFilesMiisNone: String { s("consoleFiles.miis.none", "None") }
    static func consoleFilesMiis(_ count: Int) -> String {
        count == 1 ? s("consoleFiles.miis.one", "1 Mii") : f("consoleFiles.miis.many", "%lld Miis", count)
    }
    static func consoleFilesOther(_ count: Int) -> String {
        count == 1 ? s("consoleFiles.other.one", "1 archive") : f("consoleFiles.other.many", "%lld archives", count)
    }

    static var consoleFilesWhatTitle: String { s("consoleFiles.what.title", "What to copy from your console") }
    static var consoleFilesWhatHeads: String { s("consoleFiles.what.heads", "The Mii heads: the folder of the system data 0100000000000802 (MiiModel), or 0400000000000849 on a Switch 2, as your console’s tools take it out.") }
    static var consoleFilesWhatMiis: String { s("consoleFiles.what.miis", "Your Miis: MiiDatabase.dat, in the save of the Mii service, 8000000000000030.") }
    static var consoleFilesWhatFooter: String { s("consoleFiles.what.footer", "Cartouche keeps them on this iPhone and sends them nowhere. A game built before 13 November 2026 does not read them: build it again.") }

    static var consoleFilesRemove: String { s("consoleFiles.remove", "Remove these files") }
    static var consoleFilesRemoveQuestion: String { s("consoleFiles.remove.question", "Remove your console’s files?") }
    static var consoleFilesRemoveMessage: String { s("consoleFiles.remove.message", "Games lose them at their next start, and Miis have no head again. What you picked stays where it is.") }
    static var consoleFilesRemoved: String { s("consoleFiles.removed", "Removed: games lose them at their next start.") }

    // MARK: What came

    static func consoleFilesAdded(_ parts: String) -> String { f("consoleFiles.added", "Added: %@. Games find them at their next start.", parts) }

    /// The parts that came, as the player reads them.
    static func consoleFilesCame(_ added: CartoucheConsoleFilesAdded) -> String {
        added.came.map { part -> String in
            switch part {
            case .systemData(CartoucheConsoleFiles.switchMiiModel): return consoleFilesSwitchHeads
            case .systemData(CartoucheConsoleFiles.switch2MiiModel): return consoleFilesSwitch2Heads
            case .systemData(let id): return id
            case .miiDatabase: return consoleFilesMiis(added.miis ?? 0)
            }
        }.joined(separator: ", ")
    }

    // MARK: What does not come

    static var consoleFilesNothing: String { s("consoleFiles.problem.nothing", "None of your console’s files is in it: pick the folder you copied from your console, or its ZIP.") }
    static var consoleFilesEncrypted: String { s("consoleFiles.problem.encrypted", "These are your console’s encrypted files (.nca): Cartouche reads the files taken out of them, such as the folder of the system data 0100000000000802.") }
    static func consoleFilesIncomplete(_ heads: String, _ missing: String) -> String { f("consoleFiles.problem.incomplete", "%1$@: %2$@ missing or empty. Copy their folder whole.", heads, missing) }
    static var consoleFilesMixed: String { s("consoleFiles.problem.mixed", "The Mii heads of the Switch and of the Switch 2 are in one folder: put each in a folder of its own.") }
    static var consoleFilesNotADatabase: String { s("consoleFiles.problem.notADatabase", "MiiDatabase.dat is not a Mii database.") }
    static var consoleFilesDatabaseVersion: String { s("consoleFiles.problem.version", "MiiDatabase.dat is of a version games do not read.") }
    static var consoleFilesDatabaseDamaged: String { s("consoleFiles.problem.damaged", "MiiDatabase.dat is damaged: copy it again from your console.") }
    static var consoleFilesSeveralDatabases: String { s("consoleFiles.problem.several", "There are several MiiDatabase.dat files in it: pick the folder of one of them.") }
    static var consoleFilesUnsafe: String { s("consoleFiles.problem.unsafe", "It holds a link, a path that leads out of it, or too many files: Cartouche does not copy it.") }

    // MARK: What failed

    static var consoleFilesAddFailed: String { s("consoleFiles.failed.add", "The files were not added") }
    static var consoleFilesRemoveFailed: String { s("consoleFiles.failed.remove", "The files were not removed") }
}
