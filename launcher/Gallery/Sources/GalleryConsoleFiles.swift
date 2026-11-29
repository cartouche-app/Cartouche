//
//  GalleryConsoleFiles.swift
//  CartoucheGallery
//
//  The player's console files (CartoucheConsoleFiles), made up: with work
//  console-files, the Mii heads of the Switch and 12 Miis that Cartouche
//  keeps, as the System page's row says them; and, for the page of the
//  files (screen console-files), the same as a ZIP copied from a console,
//  picked as the page opens into a Cartouche that keeps none yet. Their
//  files are made up and hold nothing of a console's: only their names and
//  the Mii database's frame are as a console's are.
//

import Foundation

enum GalleryConsoleFiles {
    /// The Miis of the made-up database.
    static let miis = 12

    /// The ZIP's name, as a player names what they copied.
    static let pickName = "Switch system files.zip"

    @MainActor private static var pickWritten: Task<URL?, Never>?

    /// Cartouche keeps nothing of a console's: each scenario starts so,
    /// whatever the last left in the gallery's container.
    static func clear() {
        try? FileManager.default.removeItem(at: CartoucheConsoleFilesPlace.store)
    }

    /// The Switch's Mii heads and the Miis, kept as Cartouche keeps them.
    static func prepare() {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("GalleryConsoleFiles-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            for (path, data) in files(heads: CartoucheConsoleFiles.sysdataFolder + "/" + CartoucheConsoleFiles.switchMiiModel + "/") {
                let url = folder.appendingPathComponent(path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url)
            }
            let plan = try CartoucheConsoleFiles.plan(CartoucheConsoleFiles.items(inFolder: folder))
            _ = try CartoucheConsoleFiles.add(plan, from: folder, to: CartoucheConsoleFilesPlace.store)
        } catch {
            NSLog("[Gallery] cannot keep the console's files: %@", String(describing: error))
        }
    }

    /// For the page: the ZIP, written once, that it picks as it opens.
    @MainActor
    static func preparePick() {
        pickWritten = Task { await writePick() }
    }

    @MainActor
    static func pick() async -> URL? {
        await pickWritten?.value
    }

    /// The files of a console as its tools take them out: the Mii heads'
    /// system data in a folder named by its ID, and the Mii service's save.
    private static func files(heads: String) -> [(String, Data)] {
        CartoucheConsoleFiles.modelFiles[CartoucheConsoleFiles.switchMiiModel, default: []].map { (heads + $0, Data(count: 1_024)) }
            + [(CartoucheConsoleFiles.databasePath, database())]
    }

    private static func writePick() async -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(pickName)
        do {
            try? FileManager.default.removeItem(at: url)
            let sink = try CartoucheFileSink(url)
            let writer = CartoucheZipWriter(sink: sink)
            let heads = "Switch/MiiModel [" + CartoucheConsoleFiles.switchMiiModel + "]/romfs/"
            for (path, data) in files(heads: heads) {
                try await writer.addData(path.hasPrefix(heads) ? path : "Switch/" + path, data)
            }
            try await writer.finish()
            try sink.close()
            return url
        } catch {
            NSLog("[Gallery] cannot write %@: %@", pickName, String(describing: error))
            return nil
        }
    }

    /// A Mii database of MIIS Miis, in the frame a console writes it: its
    /// Miis' data made up.
    private static func database() -> Data {
        var bytes = [UInt8](repeating: 0, count: CartoucheConsoleFiles.databaseSize)
        bytes.replaceSubrange(0 ..< 4, with: Array("NFDB".utf8))
        for index in 0 ..< miis { bytes[4 + index * 0x44 + 0x1c] = UInt8(65 + index) }
        bytes[0x1a94] = 1
        bytes[0x1a95] = UInt8(miis)
        let crc = CartoucheConsoleFiles.crc16(bytes[0 ..< 0x1a96])
        bytes[0x1a96] = UInt8(crc >> 8)
        bytes[0x1a97] = UInt8(crc & 0xff)
        return Data(bytes)
    }
}
