//
//  CartoucheTextGoneFolder.swift
//  Cartouche
//
//  The words of the question Cartouche asks once about a folder of Files,
//  a games folder or the saves folder, that iOS no longer opens
//  (CartoucheGoneFolderQuestion.swift), in Cartouche.xcstrings with the
//  others (CartoucheText.swift). Its other answer, Stop using this folder,
//  is the Storage page's, which has Choose it again too.
//

import Foundation

extension CartoucheText {
    // MARK: A folder of Files gone

    static var goneFolderTitle: String { s("storage.gone.title", "Games folder not found") }
    static func goneFolderMessage(_ name: String) -> String {
        f("storage.gone.message", "Cartouche can no longer open “%@”, one of your games folders. If its drive or its server is not connected, connect it. Otherwise, choose the folder again in Files: iOS requires this after Cartouche was installed again, or after the folder was moved.", name)
    }
    static func goneGamesAndSavesMessage(_ name: String) -> String {
        f("storage.gone.both.message", "Cartouche can no longer open “%@”, the folder with your games and your saves. If its drive or its server is not connected, connect it. Otherwise, choose the folder again in Files: iOS requires this after Cartouche was installed again, or after the folder was moved.", name)
    }
    static var goneSavesFolderTitle: String { s("storage.gone.saves.title", "Saves folder not found") }
    static func goneSavesFolderMessage(_ name: String) -> String {
        f("storage.gone.saves.message", "Cartouche can no longer open “%@”, your saves folder: your saves no longer go there or come from there. If its drive or its server is not connected, connect it. Otherwise, choose the folder again in Files: iOS requires this after Cartouche was installed again, or after the folder was moved.", name)
    }
    static var goneFolderChoose: String { s("storage.gone.choose", "Choose it again") }
    static var goneFolderLater: String { s("storage.gone.later", "Later") }
}
