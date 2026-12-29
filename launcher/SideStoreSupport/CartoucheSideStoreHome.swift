//
//  CartoucheSideStoreHome.swift
//  Cartouche
//
//  The built-in SideStore's folder, Documents/SideStore, which LiveContainer's
//  bridge (SideStoreSupport/SideStore.swift, RefreshHandler) gives the process
//  it starts SideStore in as its home, through a bookmark
//  (app/patches/livecontainer/0023). iOS makes no bookmark of a folder that is
//  not there, and on a new copy of Cartouche nothing makes this one before the
//  pairing file goes into it: the bridge took the bookmark for granted, and
//  Cartouche closed at once. The Apple ID and the certificate stay in the
//  keychain when a player deletes Cartouche: installed again, it signed in by
//  itself for a new certificate as soon as it opened, and so closed each time
//  they opened it.
//
//  This file joins LiveContainer's SideStoreSupport framework, as
//  CartoucheSignIn.swift does.
//

import Foundation

enum CartoucheSideStoreHome {
    /// A bookmark of the folder HOME, which MAKE gives, or nil when iOS makes
    /// none: the folder is made first when it is not there yet.
    static func bookmark(of home: URL, make: (URL) -> Data?) throws -> Data {
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        guard let bookmark = make(home) else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: home])
        }
        return bookmark
    }
}
