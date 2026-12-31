//
//  GalleryInstall.swift
//  Cartouche Builder
//
//  The gallery's game whose app comes from the NAS, installed on this Mac:
//  on its page and over the console, with Stop on both
//  (AppModelInstall.swift). How far it is stands in the engine's words
//  (cartouche_builder/api.py, _install_packed).
//

import BuilderKit

extension Gallery {
    /// Animal Crossing being installed, shown by PAGE when it is one of
    /// these; no game on the others.
    static func install(on page: Page, in model: AppModel) {
        let titleID = "01006F8002326000", name = "Animal Crossing: New Horizons"
        let shown = page == .gameInstall || page == .consoleInstall
        // As disks.decimal writes them.
        let amounts = L10n.code == "en" ? ["done": "3.1", "total": "9.9"] : ["done": "3,1", "total": "9,9"]
        if page == .gameInstall { model.selection = titleID }
        model.macInstall = shown ? MacInstall(titleID: titleID, name: name,
                                              message: engineWords("mac.installing", amounts.merging(["name": name]) { $1 }),
                                              canStop: true) : nil
        ConsoleLink.showInstall(page == .consoleInstall ? model.macInstall : nil)
    }
}
