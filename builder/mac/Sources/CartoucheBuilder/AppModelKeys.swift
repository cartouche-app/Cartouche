//
//  AppModelKeys.swift
//  Cartouche Builder
//
//  The player's prod.keys, for the games given as packages: chosen in the
//  settings, in the setup assistant, and from what says that nxnative
//  refused them, a game's sheet or the end of a batch (AppModel.swift).
//

import BuilderKit
import Foundation

extension AppModel {
    /// A prod.keys is chosen, and its file is there.
    var haveKeys: Bool {
        library?.folders?.keys?.present ?? !(config?.keys ?? "").isEmpty
    }

    /// Has the player choose prod.keys in the Finder's panel. The file
    /// chosen already, dumped again in its place, changes no setting: the
    /// library is read again all the same, and the games nxnative refused
    /// the former one for are due (Refusals.swift).
    func chooseKeys() {
        guard let file = FolderPicker.chooseFile(title: "prod.keys") else { return }
        if file.path == config?.keys {
            Task { await refreshLibrary(update: false) }
        } else {
            update { $0.keys = file.path }
        }
    }
}
