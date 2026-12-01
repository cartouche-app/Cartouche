//
//  GallerySaves.swift
//  CartoucheGallery
//
//  The saves of the gallery's game of the player's, and the saves folder
//  they are kept in step with (GalleryApp.swift's scenarios, work: saves):
//  apart from the gallery's app, which grows no longer (decision 198).
//

import SwiftUI
import UIKit

/// The saves of a game of the player's and the saves folder they are kept
/// in step with, a folder in Files as the player picks one, both in the
/// gallery's Application Support (work: saves): Cartouche's own sync and
/// copies run on them, as on an iPhone, with nothing stood in for but the
/// game's data folder, which LiveContainer gives a game.
enum GallerySaves {
    /// The folder's name, as the Storage page and the sheet show it: a
    /// name a player gives theirs, rather than the gallery's own.
    static let folderName = "NAS"

    /// Whether the sheet is on its way down to its saves, which the
    /// screenshot waits for (GalleryScenario.settle).
    @MainActor static var bringingDown = false

    /// Whether the sheet goes down to the row of its mods, below its saves,
    /// instead of the row of the Switch saves.
    @MainActor static var toMods = false
    /// Whether it goes down to the row of its cheats, below its mods.
    @MainActor static var toCheats = false
    /// Whether it goes down to the row of its amiibo, below its cheats.
    @MainActor static var toAmiibo = false
    /// Whether it goes down to the row of its album, below its amiibo.
    @MainActor static var toAlbum = false

    /// Where the row the sheet goes down to is in the window.
    @MainActor
    private static var rowFrame: CGRect? {
        toCheats ? CartoucheCheatsSection.galleryRowFrame
            : toAmiibo ? CartoucheAmiiboSection.galleryRowFrame
            : toAlbum ? CartoucheAlbumSection.galleryRowFrame
            : toMods ? CartoucheModsSection.galleryRowFrame : CartoucheSavesSection.galleryRowFrame
    }

    /// Brings the sheet down to the row of the Switch saves, in the middle
    /// of the screen, with SCROLLTO, SwiftUI's scroll to it: a few times, as
    /// the gallery's first seconds can hold the main thread for a second or
    /// more; else by hand, down the list until it has laid the row out, then
    /// to the row. A single scroll half a second after the sheet showed left
    /// it at its top (run 43548937064).
    @MainActor
    static func bringDown(_ scrollTo: @escaping @MainActor () -> Void) async {
        defer { bringingDown = false }
        for _ in 0..<5 where !rowInTheMiddle {
            try? await Task.sleep(for: .milliseconds(300))
            scrollTo()
        }
        for _ in 0..<40 where !rowInTheMiddle {
            guard let list = collectionView(), list.bounds.height > 0 else { break }
            let shown = list.convert(list.bounds, to: nil)
            let by = rowFrame.map { $0.midY - shown.midY } ?? list.bounds.height * 0.6
            let end = max(0, list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height)
            let y = min(end, max(-list.adjustedContentInset.top, list.contentOffset.y + by))
            guard abs(y - list.contentOffset.y) >= 1 else { break }
            list.setContentOffset(CGPoint(x: list.contentOffset.x, y: y), animated: false)
            try? await Task.sleep(for: .milliseconds(150))
        }
        try? await Task.sleep(for: .milliseconds(300))
        if !rowInTheMiddle {
            NSLog("[Gallery] the sheet did not come down to the row of the %@",
                  toCheats ? "cheats" : toAmiibo ? "amiibo" : toAlbum ? "album" : toMods ? "mods" : "Switch saves")
        }
    }

    /// Whether the row of the Switch saves is in the middle three fifths of
    /// the list on the screen.
    @MainActor
    private static var rowInTheMiddle: Bool {
        guard let row = rowFrame, let list = collectionView() else { return false }
        let shown = list.convert(list.bounds, to: nil)
        return row.minY >= shown.minY + shown.height / 5 && row.maxY <= shown.maxY - shown.height / 5
    }

    /// The collection view of the list on the screen, a SwiftUI list's.
    @MainActor
    private static func collectionView() -> UICollectionView? {
        let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first
        guard let window = scene?.windows.first else { return nil }
        return collectionView(in: window)
    }

    @MainActor
    private static func collectionView(in view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView { return list }
        for subview in view.subviews {
            if let list = collectionView(in: subview) { return list }
        }
        return nil
    }

    /// The game whose saves these are, once the scenario has them.
    @MainActor private static var titleId: String?

    private static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GallerySaves", isDirectory: true)
    }

    /// The game's Documents, where nxnative keeps its saves, and Cartouche
    /// its mods (GalleryMods).
    static var documents: URL { root.appendingPathComponent("Game/Documents", isDirectory: true) }

    /// Puts a save in the Documents of the game of TITLEID, as nxnative
    /// writes one, and, FOLDER, the folder in Files in its place as the
    /// saves folder, with nothing in it yet.
    @MainActor
    static func prepare(titleId: String, folder makesFolder: Bool = true) {
        let manager = FileManager.default
        try? manager.removeItem(at: root)
        let save = documents.appendingPathComponent("save/0000000000000001", isDirectory: true)
        let folder = root.appendingPathComponent(folderName, isDirectory: true)
        do {
            try manager.createDirectory(at: save, withIntermediateDirectories: true)
            try manager.createDirectory(at: folder.appendingPathComponent("Saves", isDirectory: true),
                                        withIntermediateDirectories: true)
            // Two MiB of a game's progress, which compresses as little as a
            // real save.
            var progress = Data(count: 2 << 20)
            progress.withUnsafeMutableBytes { arc4random_buf($0.baseAddress, $0.count) }
            try progress.write(to: save.appendingPathComponent("progress.bin"))
            if makesFolder {
                let server = CartoucheStorageServer(kind: .folder, name: folderName, bookmark: try CartoucheFolder.bookmark(of: folder))
                CartoucheStorageSettings.shared.showForGallery(server, games: "", saves: "Saves")
            }
            self.titleId = titleId
            switchExportWritten = Task { await writeSwitchExport(titleId: titleId) }
        } catch {
            NSLog("[Gallery] cannot make the saves and their folder: %@", String(describing: error))
        }
    }

    /// A minute ago, without its seconds: the dates the copies are made
    /// up from, as the Builder's gallery makes its own.
    private static var now: TimeInterval { (Date().timeIntervalSince1970 / 60).rounded(.down) * 60 }

    /// The copies nxnative made of the game's saves as its last three
    /// sessions started, in its save-backups, as it makes them: a while ago,
    /// the evening before and two days before, each a little smaller.
    @MainActor
    static func writeStartCopies() {
        let made: [(ago: TimeInterval, size: Int)] = [(38 * 60, 2 << 20), (22 * 3_600 + 17 * 60, 2_017_280),
                                                      (2 * 86_400 + 5 * 3_600, 1_908_736)]
        for copy in made {
            let date = Date(timeIntervalSince1970: now - copy.ago)
            let folder = CartoucheSwitchSave.newBackup(CartoucheSwitchSave.atStart, in: documents, at: date)
            let save = folder.appendingPathComponent("save/0000000000000001", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: save, withIntermediateDirectories: true)
                var progress = Data(count: copy.size)
                progress.withUnsafeMutableBytes { arc4random_buf($0.baseAddress, $0.count) }
                try progress.write(to: save.appendingPathComponent("progress.bin"))
                try Data((String(repeating: "0", count: 64) + "\t\(copy.size)\n").utf8)
                    .write(to: folder.appendingPathComponent(".hash"))
            } catch {
                NSLog("[Gallery] cannot make nxnative's copy of a start: %@", String(describing: error))
            }
        }
    }

    /// Copies of the saves of the game of TITLEID in the saves folder, as
    /// Cartouche names them: the newest of a few minutes ago, the others of
    /// the days before. Only their names and sizes are read here.
    @MainActor
    static func writeFolderCopies(titleId: String) {
        let game = root.appendingPathComponent(folderName + "/Saves/Game [" + titleId + "]", isDirectory: true)
        let made: [(ago: TimeInterval, size: Int)] = [(12 * 60, 1_310_720), (21 * 3_600, 1_298_432), (46 * 3_600, 1_261_568)]
        do {
            try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
            for copy in made {
                let name = CartoucheSaveSync.fileName(Date(timeIntervalSince1970: now - copy.ago))
                try Data(count: copy.size).write(to: game.appendingPathComponent(name))
            }
        } catch {
            NSLog("[Gallery] cannot make the copies of the saves folder: %@", String(describing: error))
        }
    }

    /// The save JKSV exported on the Switch that the gallery offers, a ZIP
    /// archive of the scenario's game's in its Documents, which the Files
    /// picker shows under On My iPhone › Gallery; the UI tests pick the same
    /// that uitests.sh puts in On My iPhone itself. Named as JKSV names its
    /// exports, the player and the time: no label of the page under the
    /// picker begins as it does, which the UI tests would tap for the file
    /// (FilesPicker.pick), as they tapped the page's title, Switch saves,
    /// for "Switch save.zip".
    static let switchExportName = "Player - 2026-11-13_15-20-00.zip"
    @MainActor private static var switchExportWritten: Task<URL?, Never>?

    /// The save JKSV exported, once written.
    @MainActor
    static func switchExport() async -> URL? {
        await switchExportWritten?.value
    }

    /// Writes a save of the game TITLEID as JKSV exports one: its fiche, a
    /// file and a folder with a file.
    private static func writeSwitchExport(titleId: String) async -> URL? {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = documents.appendingPathComponent(switchExportName)
        var fiche = [UInt8](repeating: 0, count: CartoucheSwitchSaveMeta.size)
        let id = UInt64(titleId, radix: 16) ?? 0
        for index in 0 ..< 4 { fiche[index] = UInt8(truncatingIfNeeded: CartoucheSwitchSaveMeta.magic >> (8 * UInt32(index))) }
        fiche[4] = 1
        for index in 0 ..< 8 { fiche[5 + index] = UInt8(truncatingIfNeeded: id >> (8 * UInt64(index))) }
        fiche[37] = 1   // a player's save
        do {
            try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
            let sink = try CartoucheFileSink(url)
            let writer = CartoucheZipWriter(sink: sink)
            try await writer.addData(CartoucheSwitchSaveMeta.fileName, Data(fiche))
            var progress = Data(count: 1 << 20)
            progress.withUnsafeMutableBytes { arc4random_buf($0.baseAddress, $0.count) }
            try await writer.addData("progress.bin", progress)
            try await writer.addFolder("slots/")
            try await writer.addData("slots/1.bin", Data("slot 1".utf8))
            try await writer.finish()
            try sink.close()
            return url
        } catch {
            NSLog("[Gallery] cannot write %@: %@", switchExportName, String(describing: error))
            return nil
        }
    }

    /// The saves of APP, if it is the scenario's game.
    @MainActor
    static func target(of app: LCAppModel) -> CartoucheSaveTarget? {
        guard let titleId, app.appInfo.relativeBundlePath == titleId + ".app",
              let bundleId = app.appInfo.bundleIdentifier() else { return nil }
        return CartoucheSaveTarget(key: bundleId + "|gallery", name: app.displayName, titleId: titleId, documents: documents)
    }
}
