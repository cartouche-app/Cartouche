//
//  CartoucheTextStopping.swift
//  Cartouche
//
//  What Cartouche says as the player stops an install of a game, or its copy
//  to the games folder, from its card (CartoucheGameWorkView.swift,
//  CartoucheGameStop.swift), and, as it opens, of one that its own end cut
//  short (CartoucheGameUnfinished.swift), in Cartouche.xcstrings with the
//  others (CartoucheText.swift).
//

import Foundation

extension CartoucheText {
    // MARK: An install or a copy the player stops

    static var workStop: String { s("work.stop", "Stop") }
    static var workGoOn: String { s("work.stop.goOn", "Go on") }
    static var workStopping: String { s("work.stopping", "Stopping…") }
    static var stopInstallQuestion: String { s("work.stop.install.question", "Stop this install? What is copied so far is erased.") }
    static var stopExportQuestion: String { s("work.stop.export.question", "Stop this copy? What is copied so far is erased.") }

    // MARK: One that Cartouche's end cut short

    static var installUnfinished: String { s("work.install.unfinished", "The install did not finish") }
    static func installUnfinishedMessage(_ game: String) -> String {
        f("work.install.unfinished.message", "Cartouche closed before %@ was installed. Start the install again, and do not close Cartouche before it is done.", game)
    }
    static var exportUnfinished: String { s("work.export.unfinished", "The copy did not finish") }
    static func exportUnfinishedMessage(_ game: String) -> String {
        f("work.export.unfinished.message", "Cartouche closed before %@ was in your games folder. Start the copy again, and do not close Cartouche before it is done.", game)
    }
}
