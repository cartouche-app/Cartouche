//
//  GalleryCheats.swift
//  CartoucheGallery
//
//  The cheats of the scenario's game (work: cheats), made up as a cheat
//  file is shared and kept by Cartouche (CartoucheCheats), in the game's
//  Documents of GallerySaves: the file of the build installed, with the
//  master code, a section of two, a cheat that writes the game's code,
//  which an iPhone keeps off, and three ticked; and a file of an older
//  build beside it. The build is the one the game's bundle says, in the
//  main.fixups.tsv the gallery gives it. Their names and their code are
//  made up.
//

import Foundation

enum GalleryCheats {
    /// The game's version on this iPhone.
    static let gameVersion = "1.2.0"

    /// The build installed, and an older one.
    static let build = "F3B1A6E2C49D0857"
    static let olderBuild = "8A41C2F09B3D7E15"

    /// Gives INFO, the sheet's game, for WORK cheats, the main.fixups.tsv
    /// nxnative's rewriter writes in its dm folder: the build of its code
    /// and where its code ends.
    static func install(_ info: LCAppInfo, work: String?) {
        guard work == "cheats" else { return }
        if info.infoPlist == nil {
            info.infoPlist = NSMutableDictionary(dictionary: ["CFBundleExecutable": "Game"])
        }
        guard let bundle = info.bundlePath() else { return }
        let dm = URL(fileURLWithPath: bundle, isDirectory: true).appendingPathComponent("dm", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dm, withIntermediateDirectories: true)
            try Data("# BUILD_ID \(build)1E2A3B4C5D6E7F80\n# TEXT_END 0x6a3c10\n".utf8)
                .write(to: dm.appendingPathComponent("main.fixups.tsv"))
        } catch {
            NSLog("[Gallery] cannot give the game its build: %@", String(describing: error))
        }
    }

    /// The game's cheats, in the Documents GallerySaves made for it.
    @MainActor
    static func prepare() {
        let folder = CartoucheCheats.folder(in: GallerySaves.documents)
        let installed = """
            {Master code}
            04100000 00000F00 00000001

            [Max coins]
            04100000 0012A4F0 000003E7

            [Every character]
            04100000 0012B000 FFFFFFFF

            [--SectionStart:Items--]

            [Always three items]
            04100000 00230A18 00000003

            [Endless boost]
            04100000 00230A40 00000063

            [--SectionEnd:Items--]

            [Faster karts]
            04000000 00412A30 52800020

            """
        let older = "[Max coins]\n04100000 0012A3B0 000003E7\n\n[Every character]\n04100000 0012AF00 FFFFFFFF\n"
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(installed.utf8).write(to: folder.appendingPathComponent(build + ".txt"))
            try Data("Max coins\nAlways three items\nFaster karts\n".utf8).write(to: folder.appendingPathComponent(build + ".enabled"))
            try Data(older.utf8).write(to: folder.appendingPathComponent(olderBuild + ".txt"))
        } catch {
            NSLog("[Gallery] cannot make the game's cheats: %@", String(describing: error))
        }
    }
}
