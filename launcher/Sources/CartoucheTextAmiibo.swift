//
//  CartoucheTextAmiibo.swift
//  Cartouche
//
//  The words of a game's amiibo (CartoucheAmiiboView.swift,
//  CartoucheAmiibo.swift), in Cartouche.xcstrings with the others
//  (CartoucheText.swift). The console on the Mac says its own of a few
//  (builder/mac/console/Console.xcstrings).
//

import Foundation

extension CartoucheText {
    // MARK: The page

    static var amiiboTitle: String { s("amiibo.title", "Amiibo") }
    static var amiiboNone: String { s("amiibo.summary.none", "None") }
    static var amiiboIntro: String { s("amiibo.intro", "An amiibo unlocks bonuses in the games that read them. Cartouche reads the .bin files dumped from your own figures: add them from Files once, then choose one for each game.") }
    static var amiiboAdd: String { s("amiibo.add", "Add amiibo") }
    static var amiiboChosenHeader: String { s("amiibo.chosen.header", "On the reader as the game starts") }
    static var amiiboNoneRow: String { s("amiibo.none", "No amiibo") }
    static var amiiboEmpty: String { s("amiibo.empty", "No amiibo added yet.") }
    static var amiiboFooter: String { s("amiibo.footer", "The game finds the chosen amiibo the first time it looks for one after it starts, once a session, as a figure placed then lifted. What the figure keeps of its own, its nickname, its Mii and its progress, does not come: the game sees it new. A game built before 30 November 2026 does not read amiibo: build it again.") }
    static var amiiboRemove: String { s("amiibo.remove", "Remove") }
    static func amiiboRemoveOne(_ name: String) -> String { f("amiibo.remove.one", "Remove %@", name) }
    static var amiiboRemoveQuestion: String { s("amiibo.remove.question", "Remove this amiibo?") }
    static var amiiboRemoveMessage: String { s("amiibo.remove.message", "Its file is deleted from this iPhone, for all your games.") }
    static var amiiboRemoveFollows: String { s("amiibo.remove.follows", "Your other devices delete it too, through your saves folder.") }
    static var amiiboFollow: String { s("amiibo.follow", "Through your saves folder, your amiibo follow you to your other devices, and so does the one each game starts with.") }
    static var amiiboStay: String { s("amiibo.stay", "They stay on this iPhone: with a saves folder, chosen in System › Storage, they would follow you to your other devices.") }

    // MARK: While the game runs

    static var amiiboReaderHeader: String { s("amiibo.reader.header", "On the reader now") }
    static func amiiboPlace(_ name: String) -> String { f("amiibo.reader.place", "Place %@", name) }
    static var amiiboLift: String { s("amiibo.reader.lift", "Take it off the reader") }
    static func amiiboPlaced(_ name: String) -> String { f("amiibo.reader.placed", "%@ is on the reader: back in the game, it finds it the next time it looks for one.", name) }
    static var amiiboLifted: String { s("amiibo.reader.lifted", "The reader is empty.") }
    static func amiiboNotPlaced(_ name: String, _ why: String) -> String { f("amiibo.reader.notPlaced", "%1$@ was not placed. %2$@", name, why) }
    static var amiiboReaderLater: String { s("amiibo.reader.later", "Quit the game and start it again: an amiibo can then be placed while it runs.") }
    static var amiiboReaderFooter: String { s("amiibo.reader.footer", "When the game asks for an amiibo, place one here, then go back to the game. It finds it once, as a figure placed then lifted: place it again for the next time.") }

    // MARK: What came

    static func amiiboAdded(_ count: Int) -> String {
        count == 1 ? s("amiibo.added.one", "1 amiibo added.") : f("amiibo.added.many", "%lld amiibo added.", count)
    }
    static func amiiboKnown(_ name: String) -> String { f("amiibo.known", "Already added: %@.", name) }
    static func amiiboNotAdded(_ name: String, _ why: String) -> String { f("amiibo.notAdded", "Not added: %1$@. %2$@", name, why) }

    // MARK: What stops a file

    static func amiiboWrongSize(_ size: Int) -> String { f("amiibo.problem.size", "An amiibo’s file is 520 to 572 bytes, and this one is %lld.", size) }
    static var amiiboNotAmiibo: String { s("amiibo.problem.notAmiibo", "It is not the dump of an amiibo’s tag.") }
    static var amiiboUnsafe: String { s("amiibo.problem.unsafe", "It is a link, or a folder of too many files: Cartouche does not read it.") }
    static var amiiboNoneInFolder: String { s("amiibo.problem.none", "There is no .bin file in it.") }

    // MARK: What failed

    static var amiiboAddFailed: String { s("amiibo.failed.add", "The amiibo were not added") }
    static var amiiboChooseFailed: String { s("amiibo.failed.choose", "The amiibo was not chosen") }
    static var amiiboRemoveFailed: String { s("amiibo.failed.remove", "The amiibo was not removed") }
    static var amiiboPlaceFailed: String { s("amiibo.failed.place", "The amiibo was not placed") }
}
