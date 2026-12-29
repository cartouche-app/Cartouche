//
//  CartoucheTextStopping.swift
//  Cartouche
//
//  What Cartouche says as the player stops an install of a game, or its copy
//  to the games folder, from its card (CartoucheGameWorkView.swift,
//  CartoucheGameStop.swift), in Cartouche.xcstrings with the others
//  (CartoucheText.swift).
//

import Foundation

extension CartoucheText {
    // MARK: An install or a copy the player stops

    static var workStop: String { s("work.stop", "Stop") }
    static var workGoOn: String { s("work.stop.goOn", "Go on") }
    static var workStopping: String { s("work.stopping", "Stopping…") }
    static var stopInstallQuestion: String { s("work.stop.install.question", "Stop this install? What is copied so far is erased.") }
    static var stopExportQuestion: String { s("work.stop.export.question", "Stop this copy? What is copied so far is erased.") }
}
