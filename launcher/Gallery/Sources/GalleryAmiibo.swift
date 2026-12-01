//
//  GalleryAmiibo.swift
//  CartoucheGallery
//
//  The player's amiibo (work: amiibo), made up as a figure's dump is laid
//  out (CartoucheAmiibo): three of them, kept by Cartouche in a folder of
//  the gallery's, the sheet's game, in the Documents of GallerySaves,
//  starting with the second. On the amiibo's page (screen amiibo), two
//  files picked as it opens: a fourth figure, added, and a file of the same
//  size that is no amiibo's, refused. With work amiibo-running, the game
//  runs, started with its reader, as Cartouche starts it (CartoucheAmiibo
//  .prepareStart), to place one on. Their names, tags and models are made
//  up; no figure's dump is in the gallery.
//

import Foundation

enum GalleryAmiibo {
    /// The figures the player added, and the one the game starts with.
    static let figures = ["Blue knight", "Racer", "Wolf"]
    static let chosen = "Racer"

    /// Where the gallery keeps them, out of an earlier scenario's way.
    private static var store: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GalleryAmiibo", isDirectory: true)
    }

    /// The made-up dump of figure INDEX: the size of a figure's tag, the
    /// marks nxnative checks, a tag and a model of its own.
    static func dump(_ index: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: 540)
        bytes[0] = 0x04
        bytes[1] = UInt8(0x30 + index)
        bytes[0x0C] = 0xF1
        bytes[0x0D] = 0x10
        bytes[0x0E] = 0xFF
        bytes[0x0F] = 0xEE
        bytes[0x55] = UInt8(0x10 + index)
        bytes[0x5B] = 0x02
        return Data(bytes)
    }

    /// The player's amiibo, and the choice of the sheet's game, in the
    /// Documents GallerySaves made for it; RUNNING, the game started with
    /// them, its reader made.
    @MainActor
    static func prepare(running: Bool = false) {
        let manager = FileManager.default
        try? manager.removeItem(at: store)
        CartoucheAmiibo.store = store.appendingPathComponent("Amiibo", isDirectory: true)
        do {
            try manager.createDirectory(at: CartoucheAmiibo.store, withIntermediateDirectories: true)
            for (index, name) in figures.enumerated() {
                try dump(index).write(to: CartoucheAmiibo.store.appendingPathComponent(name + ".bin"))
            }
            try CartoucheAmiibo.choose(chosen + ".bin", in: GallerySaves.documents)
            if running {
                try CartoucheAmiibo.prepareStart(store: CartoucheAmiibo.store, documents: GallerySaves.documents,
                                                 gameDocuments: GallerySaves.documents)
            }
        } catch {
            NSLog("[Gallery] cannot make the player's amiibo: %@", String(describing: error))
        }
    }

    /// What the player picks in Files as the page opens: a fourth figure,
    /// and a file of a figure's size that is not one.
    static func pick() async -> [URL] {
        let picked = store.appendingPathComponent("Picked", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: picked, withIntermediateDirectories: true)
            let fox = picked.appendingPathComponent("Fox.bin")
            let notes = picked.appendingPathComponent("Notes.bin")
            try dump(figures.count).write(to: fox)
            try Data(count: 540).write(to: notes)
            return [fox, notes]
        } catch {
            NSLog("[Gallery] cannot make the files picked: %@", String(describing: error))
            return []
        }
    }
}
