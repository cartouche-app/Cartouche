//
//  GalleryCheats.swift
//  CartoucheGallery
//
//  The cheats of the scenario's game (work: cheats), made up as
//  nxnative's scripts/cheat_anchor.py compiles a cheat file for a build and
//  Cartouche keeps it (CartoucheCheats, CartoucheCheatsMeta), in the game's
//  Documents of GallerySaves: the file of the build installed and its meta
//  file, with the master code, a value the player typed, notes, a section
//  of two, one placed with less certainty, an on and off pair, nxnative's
//  own never-decrease, a cheat that runs once, one that writes the game's
//  code, which an iPhone keeps off, one left out of this version, and three
//  ticked; and a file of an older build beside it, its version named by
//  the meta file. The build is the one the game's bundle says, in the
//  main.fixups.tsv the gallery gives it. With work: cheats-older, the file
//  of the older build alone, two of its cheats ticked and a value typed,
//  which a Mac makes for the version installed (decision 215). Their names
//  and their code are made up.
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
        guard work == "cheats" || work == "cheats-older" else { return }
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

    /// The file of the build installed, as cheat_anchor.py compiles it.
    static let installed = """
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

        [Mirror tracks - on]
        04100000 00231000 00000001

        [Mirror tracks - off]
        04100000 00231000 00000000

        [Highest rank]

        [Fill the item box]
        04100000 00230A1C 00000003

        [Faster karts]
        04000000 00412A30 52800020

        """

    /// Its meta file: what each cheat is, its note, its value and its
    /// bounds, and the versions of the game's builds.
    static let meta: String = {
        let rows = [
            ["name", "kind", "section", "type", "action", "value", "ask", "value_words", "once", "pair", "resolved", "note", "address"],
            ["Master code", "data", "", "u32", "freeze", "1", "", "", "", "", "exact", "", "1:0xF00"],
            ["Max coins", "data", "", "u32", "freeze", "999", "0..999", "2", "", "", "exact", "The game shows 999 at most.", "1:0x12A4F0"],
            ["Every character", "data", "", "u32", "freeze", "4294967295", "", "", "", "", "exact",
             "For this save: a new one starts without them.", "1:0x12B000"],
            ["Always three items", "data", "Items", "u32", "freeze", "3", "", "", "", "", "exact", "", "1:0x230A18"],
            ["Endless boost", "data", "Items", "u32", "freeze", "99", "", "", "", "", "window: weak", "", "1:0x230A40"],
            ["Mirror tracks - on", "data", "", "u32", "freeze", "1", "", "", "", "", "exact", "", "1:0x231000"],
            ["Mirror tracks - off", "data", "", "u32", "freeze", "0", "", "", "", "", "exact", "", "1:0x231000"],
            ["Highest rank", "data", "", "u8", "never-decrease", "", "", "", "", "", "exact", "", "1:0x231020"],
            ["Fill the item box", "data", "", "u32", "set", "3", "1..3", "2", "1", "", "exact", "", "1:0x230A1C"],
            ["Faster karts", "patch", "", "", "", "", "", "", "", "", "exact", "", "0:0x412A30"],
            ["Every track", "unresolved", "", "", "", "", "", "", "", "", "", "no unique function", ""],
        ]
        return "# cheat_anchor.py: compiled from Kart.cheats.toml for build \(build) on 2026-11-30\n"
            + "# txt sha256 " + String(repeating: "0", count: 64) + "\n"
            + "# build \(build) \(gameVersion)\n# build \(olderBuild) 1.1.0\n"
            + rows.map { $0.joined(separator: "\t") }.joined(separator: "\n") + "\n"
    }()

    /// The file of the older build, shared as it is.
    static let older = "[Max coins]\n04100000 0012A3B0 000003E7\n\n[Every character]\n04100000 0012AF00 FFFFFFFF\n"

    /// The game's cheats, in the Documents GallerySaves made for it: with
    /// OLDERALONE, the older build's file alone.
    @MainActor
    static func prepare(olderAlone: Bool = false) {
        let folder = CartoucheCheats.folder(in: GallerySaves.documents)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if olderAlone {
                try Data(older.utf8).write(to: folder.appendingPathComponent(olderBuild + ".txt"))
                try Data("Max coins\nEvery character\n".utf8).write(to: folder.appendingPathComponent(olderBuild + ".enabled"))
                try Data("Max coins\t500\n".utf8).write(to: folder.appendingPathComponent(olderBuild + ".values"))
                return
            }
            try Data(installed.utf8).write(to: folder.appendingPathComponent(build + ".txt"))
            try Data(meta.utf8).write(to: folder.appendingPathComponent(build + ".meta.tsv"))
            try Data("Max coins\nAlways three items\nFaster karts\n".utf8).write(to: folder.appendingPathComponent(build + ".enabled"))
            try Data("Max coins\t500\n".utf8).write(to: folder.appendingPathComponent(build + ".values"))
            try Data(older.utf8).write(to: folder.appendingPathComponent(olderBuild + ".txt"))
        } catch {
            NSLog("[Gallery] cannot make the game's cheats: %@", String(describing: error))
        }
    }
}
