//
//  CartoucheTextGoneFolder.swift
//  Cartouche
//
//  The words of the question Cartouche asks once about a games folder of
//  Files that iOS no longer finds (CartoucheGoneFolderQuestion.swift), in
//  Cartouche.xcstrings with the others (CartoucheText.swift). Its other
//  answer, Stop using this folder, is the Storage page's.
//

import Foundation

extension CartoucheText {
    // MARK: A games folder gone

    static var goneFolderTitle: String { s("storage.gone.title", "Games folder not found") }
    static func goneFolderMessage(_ name: String) -> String {
        f("storage.gone.message", "Cartouche can no longer open “%@”, one of your games folders: it was moved, renamed or deleted, or the app that kept it was removed. Choose it again in Files, or stop using it.", name)
    }
    static var goneFolderChoose: String { s("storage.gone.choose", "Choose it again") }
    static var goneFolderLater: String { s("storage.gone.later", "Later") }
}
