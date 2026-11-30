//
//  CartoucheTextAlbum.swift
//  Cartouche
//
//  The words of a game's album (CartoucheAlbumView.swift,
//  CartoucheGameAlbum.swift), in Cartouche.xcstrings with the others
//  (CartoucheText.swift). The console on the Mac says its own of a few
//  (builder/mac/console/Console.xcstrings).
//

import Foundation

extension CartoucheText {
    // MARK: The sheet and the page

    static var albumTitle: String { s("album.title", "Album") }
    static func albumCount(_ count: Int) -> String {
        count == 1 ? s("album.count.one", "1 picture") : f("album.count.many", "%lld pictures", count)
    }
    static var albumIntro: String { s("album.intro", "The pictures the game saved to its album, from its photo mode or its camera. They are kept with its saves on this iPhone, and erased with them: save them to Photos to keep them, or share them.") }
    static var albumSaveAll: String { s("album.saveAll", "Save all to Photos") }
    static var albumShareAll: String { s("album.shareAll", "Share all") }

    // MARK: A picture

    static var albumSave: String { s("album.save", "Save to Photos") }
    static var albumShare: String { s("album.share", "Share") }
    static var albumDelete: String { s("album.delete", "Delete") }
    static var albumPrevious: String { s("album.previous", "Previous picture") }
    static var albumNext: String { s("album.next", "Next picture") }
    static var albumDeleteQuestion: String { s("album.delete.question", "Delete this picture?") }
    static var albumDeleteMessage: String { s("album.delete.message", "It is deleted from this iPhone. A copy saved to Photos stays there.") }

    // MARK: What came

    static func albumSaved(_ count: Int) -> String {
        count == 1 ? s("album.saved.one", "The picture is saved to Photos.") : f("album.saved.many", "%lld pictures are saved to Photos.", count)
    }
    static var albumDenied: String { s("album.denied", "Cartouche may not add pictures to Photos: allow it in Settings › Privacy & Security › Photos › Cartouche.") }

    // MARK: What failed

    static var albumSaveFailed: String { s("album.failed.save", "The pictures were not saved to Photos") }
    static var albumDeleteFailed: String { s("album.failed.delete", "The picture was not deleted") }
}
