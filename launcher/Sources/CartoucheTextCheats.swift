//
//  CartoucheTextCheats.swift
//  Cartouche
//
//  The words of a game's cheats (CartoucheCheatsView.swift,
//  CartoucheCheats.swift), in Cartouche.xcstrings with the others
//  (CartoucheText.swift). The console on the Mac says its own of a few
//  (builder/mac/console/Console.xcstrings).
//

import Foundation

extension CartoucheText {
    // MARK: The page

    static var cheatsTitle: String { s("cheats.title", "Cheats") }
    static var cheatsNone: String { s("cheats.summary.none", "None") }
    static var cheatsAllOff: String { s("cheats.summary.off", "All off") }
    static func cheatsOn(_ count: Int) -> String {
        count == 1 ? s("cheats.summary.one", "1 on") : f("cheats.summary.many", "%lld on", count)
    }
    static var cheatsIntro: String { s("cheats.intro", "A cheat changes values in the game’s memory as it plays: lives, money, items. Cartouche reads Atmosphère’s cheat files, as they are shared for a Switch: add the game’s from Files, as its .txt, its folder or its ZIP, then tick the cheats you want.") }
    static var cheatsAdd: String { s("cheats.add", "Add cheats") }
    static var cheatsDataOnly: String { s("cheats.dataOnly", "On this iPhone, only cheats that change the game’s data work: those that change its code stay off.") }
    static var cheatsRunning: String { s("cheats.running", "Quit the game to change its cheats.") }
    static var cheatsInstalledHeader: String { s("cheats.installed.header", "For the version installed") }
    static func cheatsVersionHeader(_ version: String) -> String { f("cheats.version.header", "For version %@ of the game", version) }
    static var cheatsFooter: String { s("cheats.footer", "Ticked cheats run from the game’s next start. A cheat can make a game behave strangely: if it does, untick it.") }
    static var cheatsEmpty: String { s("cheats.empty", "No cheats for the version of the game installed yet.") }
    static var cheatsNoBuild: String { s("cheats.noBuild", "Cartouche cannot tell which version of its code this build of the game holds, and a cheat file is made for one. Built again, the game says it.") }
    static var cheatsMaster: String { s("cheats.master", "Always on: the other cheats may need it.") }
    static var cheatsTurnAllOff: String { s("cheats.turnAllOff", "Untick them all") }
    static var cheatsDelete: String { s("cheats.delete", "Delete these cheats") }
    static var cheatsDeleteOne: String { s("cheats.delete.one", "Delete") }
    static var cheatsDeleteQuestion: String { s("cheats.delete.question", "Delete these cheats?") }
    static var cheatsDeleteMessage: String { s("cheats.delete.message", "Their file is deleted from this iPhone.") }
    static var cheatsDeleteFollows: String { s("cheats.delete.follows", "Your other devices delete it too, through your saves folder.") }
    static var cheatsFollow: String { s("cheats.follow", "Through your saves folder, they follow you to your other devices, ticked as here. A cheat this iPhone keeps off stays ticked for your Mac.") }
    static var cheatsStay: String { s("cheats.stay", "They stay on this iPhone: with a saves folder, chosen in System › Storage, they would follow you to your other devices.") }
    static var cheatsOthersHeader: String { s("cheats.others.header", "Other versions of the game") }
    static func cheatsBuild(_ build: String) -> String { f("cheats.others.build", "Build %@", build) }
    static func cheatsCount(_ count: Int) -> String {
        count == 1 ? s("cheats.count.one", "1 cheat") : f("cheats.count.many", "%lld cheats", count)
    }
    static func cheatsOtherVersion(_ version: String) -> String { f("cheats.others.version", "Version %@", version) }
    static var cheatsCarried: String { s("cheats.carried", "Ticked as you had them for another version of the game.") }
    /// A file of another version, which nxnative's script makes for this
    /// one on a Mac alone (decision 215).
    static var cheatsCarryOnMac: String {
        s("cheats.carry.onMac", "nxnative’s script that makes a file for this version from another version’s runs on a Mac, not on this iPhone: on your Mac, with this version of the game installed, the game’s Cheats page makes it, and it comes here through your saves folder.")
    }
    static var cheatsCarryOnMacNoFolder: String {
        s("cheats.carry.onMac.noFolder", "nxnative’s script that makes a file for this version from another version’s runs on a Mac, not on this iPhone: on your Mac, with this version of the game installed, the game’s Cheats page makes it. With a saves folder, chosen in System › Storage on both, it would come here.")
    }

    // MARK: What a compiled file says

    static var cheatsHoldsHighest: String { s("cheats.holdsHighest", "Keeps its value from going below the highest it reached.") }
    static var cheatsWeak: String { s("cheats.weak", "Its place in this version was found with less certainty: if the game behaves strangely, untick it.") }
    static var cheatsOnce: String { s("cheats.once", "It applies once, while the game plays, from nxnative’s Cheats window on a Mac: this iPhone cannot apply it.") }
    static var cheatsValue: String { s("cheats.value", "Value") }
    static func cheatsValueRange(_ lowest: String, _ highest: String) -> String { f("cheats.value.range", "From %1$@ to %2$@", lowest, highest) }
    static func cheatsValueAtLeast(_ lowest: String) -> String { f("cheats.value.atLeast", "%@ or more", lowest) }
    static func cheatsValueAtMost(_ highest: String) -> String { f("cheats.value.atMost", "%@ or less", highest) }
    static var cheatsValueRefusedWhole: String { s("cheats.value.refused.whole", "Not kept: type a whole number within these bounds.") }
    static var cheatsValueRefusedNumber: String { s("cheats.value.refused.number", "Not kept: type a number within these bounds.") }
    static var cheatsLeftOutHeader: String { s("cheats.leftOut.header", "Not in this version") }
    static var cheatsLeftOutFooter: String { s("cheats.leftOut.footer", "When this file was made for this version of the game, their place in its code was not found: they are not in it.") }

    static var cheatsOthersFooter: String { s("cheats.others.footer", "A cheat file is made for one version of the game: these work only with the version they were made for.") }

    // MARK: What came

    static func cheatsAdded(_ count: Int) -> String {
        count == 1 ? s("cheats.added.one", "1 cheat added for the version installed: tick it to turn it on.")
            : f("cheats.added.many", "%lld cheats added for the version installed: tick those you want.", count)
    }
    static var cheatsAddedRenamed: String { s("cheats.added.renamed", "Its name did not say which version of the game it is for: Cartouche took it for the version installed.") }
    static var cheatsAddedOther: String { s("cheats.added.other", "Added for another version of the game: its cheats work only with that version.") }
    static func cheatsNotAdded(_ name: String, _ why: String) -> String { f("cheats.notAdded", "Not added: %1$@. %2$@", name, why) }

    // MARK: What stops a cheat

    static var cheatsUnsupported: String { s("cheats.problem.unsupported", "It uses an instruction that cannot run here: it stays off.") }
    static var cheatsMalformed: String { s("cheats.problem.malformed", "A line of it is not code: it stays off.") }
    static var cheatsCode: String { s("cheats.problem.code", "It changes the game’s code, and iOS runs only the code signed with the game: it stays off on this iPhone.") }

    // MARK: What stops a file

    static var cheatsNoFile: String { s("cheats.problem.noFile", "There is no cheat file in it: a cheat file is named after the game’s build, such as 0123456789ABCDEF.txt.") }
    static var cheatsNoCheats: String { s("cheats.problem.noCheats", "There is no cheat in it.") }
    static func cheatsOtherGame(_ game: String) -> String { f("cheats.problem.otherGame", "It is a cheat file of another game: %@.", game) }
    static var cheatsUnknownBuild: String { s("cheats.problem.noBuild", "Cartouche cannot tell which version of the game it is for: its name should be the game’s build, such as 0123456789ABCDEF.txt.") }
    static var cheatsNotText: String { s("cheats.problem.notText", "It is not a cheat file, which is text.") }
    static var cheatsUnsafe: String { s("cheats.problem.unsafe", "It holds a link or a path that leads out of it: Cartouche does not copy it.") }
    static var cheatsUnreadable: String { s("cheats.problem.unreadable", "It is not a ZIP Cartouche can read.") }

    // MARK: What failed

    static var cheatsAddFailed: String { s("cheats.failed.add", "The cheats were not added") }
    static var cheatsChangeFailed: String { s("cheats.failed.change", "The cheats were not changed") }
    static var cheatsDeleteFailed: String { s("cheats.failed.delete", "The cheats were not deleted") }
    static var cheatsValueFailed: String { s("cheats.failed.value", "The value was not kept") }
}
