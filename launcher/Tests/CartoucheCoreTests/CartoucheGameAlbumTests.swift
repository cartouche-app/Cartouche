//
//  CartoucheGameAlbumTests.swift
//  CartoucheCoreTests
//
//  A game's album (Sources/CartoucheGameAlbum.swift): the moment a
//  picture's name says it was saved, as nxnative names it (hle_album.c);
//  the pictures of a folder, the newest first, never the hidden file
//  nxnative is writing, a folder or a link; a picture deleted only from the
//  album it was read from; and the pictures a log tells of.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheGameAlbumTests: XCTestCase {
    private let paris = TimeZone(identifier: "Europe/Paris")!
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartoucheGameAlbumTests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("album", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int,
                      in timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    @discardableResult
    private func write(_ name: String, bytes: Int = 4, modified: Date? = nil) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data(repeating: 0x89, count: bytes).write(to: url)
        if let modified {
            try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        }
        return url
    }

    // MARK: Names

    /// nxnative names a picture after the moment it was saved, in the
    /// device's time zone, and the game's title ID; a second one saved in
    /// the same second gets _01.
    func testTheNameSaysWhenThePictureWasSaved() {
        let saved = date(2026, 11, 28, 21, 45, 2, in: paris)
        XCTAssertEqual(CartoucheGameAlbum.taken(name: "20261128_214502_0100F2C0115B6000.png", timeZone: paris), saved)
        XCTAssertEqual(CartoucheGameAlbum.taken(name: "20261128_214502_0100F2C0115B6000_01.png", timeZone: paris), saved)
        XCTAssertEqual(CartoucheGameAlbum.taken(name: "20261128_214502_0100F2C0115B6000.png", timeZone: TimeZone(identifier: "UTC")!),
                       date(2026, 11, 28, 21, 45, 2, in: TimeZone(identifier: "UTC")!))
    }

    func testANameNxnativeDidNotGiveSaysNothing() {
        for name in ["IMG_0042.png", "Capture.png", "2026112_214502_0100F2C0115B6000.png", "20261128-214502.png",
                     "20261328_214502_0100F2C0115B6000.png", "20260231_214502_0100F2C0115B6000.png",
                     "20261128_254502_0100F2C0115B6000.png", "20261128_21450a_0100F2C0115B6000.png",
                     "２０２６1128_214502_0100F2C0115B6000.png", ""] {
            XCTAssertNil(CartoucheGameAlbum.taken(name: name, timeZone: paris), name)
        }
    }

    // MARK: The pictures of a folder

    func testThePicturesComeTheNewestFirst() throws {
        try write("20261127_101500_0100F2C0115B6000.png")
        try write("20261128_214502_0100F2C0115B6000.png", bytes: 10)
        try write("20261128_214502_0100F2C0115B6000_01.png", bytes: 20)
        try write("20261128_214502_0100F2C0115B6000_02.png", bytes: 30)
        // A picture the player put there by hand, by its file's date.
        try write("Mon fond d'écran.JPG", modified: date(2026, 11, 28, 9, 0, 0, in: paris))
        let pictures = CartoucheGameAlbum.pictures(in: folder, timeZone: paris)
        XCTAssertEqual(pictures.map(\.id), [
            "20261128_214502_0100F2C0115B6000_02.png",
            "20261128_214502_0100F2C0115B6000_01.png",
            "20261128_214502_0100F2C0115B6000.png",
            "Mon fond d'écran.JPG",
            "20261127_101500_0100F2C0115B6000.png",
        ])
        XCTAssertEqual(pictures[3].taken, date(2026, 11, 28, 9, 0, 0, in: paris))
        XCTAssertEqual(pictures.first?.size, 30)
        XCTAssertEqual(CartoucheGameAlbum.size(of: pictures), 4 + 10 + 20 + 30 + 4)
    }

    /// The hidden file nxnative is writing a picture in, a folder, a link
    /// and a file that is no picture are never shown: a picture listed is
    /// always whole, and in the album.
    func testOnlyWholePicturesOfTheAlbumAreShown() throws {
        try write("20261128_214502_0100F2C0115B6000.png")
        try write(".album-a1B2c3.tmp")
        try write(".20261128_214503_0100F2C0115B6000.png")
        try write("notes.txt")
        try write("20261128_214504_0100F2C0115B6000.png.part")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("old.png", isDirectory: true),
                                                withIntermediateDirectories: false)
        let outside = folder.deletingLastPathComponent().appendingPathComponent("secret.png")
        try Data([1, 2, 3]).write(to: outside)
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("link.png"), withDestinationURL: outside)
        XCTAssertEqual(CartoucheGameAlbum.pictures(in: folder, timeZone: paris).map(\.id), ["20261128_214502_0100F2C0115B6000.png"])
    }

    /// The game saved no picture yet: nxnative makes the folder at the
    /// first.
    func testNoFolderIsNoPicture() {
        XCTAssertEqual(CartoucheGameAlbum.pictures(in: folder.appendingPathComponent("none", isDirectory: true)), [])
    }

    // MARK: Deleting

    func testAPictureIsDeletedFromItsAlbumOnly() throws {
        try write("20261128_214502_0100F2C0115B6000.png")
        try write("20261127_101500_0100F2C0115B6000.png")
        let pictures = CartoucheGameAlbum.pictures(in: folder, timeZone: paris)
        try CartoucheGameAlbum.delete(pictures[0], in: folder)
        XCTAssertEqual(CartoucheGameAlbum.pictures(in: folder, timeZone: paris).map(\.id), ["20261127_101500_0100F2C0115B6000.png"])

        // A picture that says it is elsewhere is not deleted, wherever it
        // says it is.
        let outside = folder.deletingLastPathComponent().appendingPathComponent("save.png")
        try Data([1]).write(to: outside)
        let elsewhere = CartoucheAlbumPicture(url: folder.appendingPathComponent("../save.png"), taken: Date(), size: 1)
        XCTAssertThrowsError(try CartoucheGameAlbum.delete(elsewhere, in: folder))
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
        let other = CartoucheAlbumPicture(url: outside, taken: Date(), size: 1)
        XCTAssertThrowsError(try CartoucheGameAlbum.delete(other, in: folder))
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
    }

    // MARK: What a log tells

    /// The lines nxnative writes for each picture (hle_album.c, through its
    /// LOG, "[dm] " first): the pictures saved, and those it did not save.
    func testTheLogTellsThePicturesSavedAndThoseThatWereNot() {
        var count = CartoucheGameAlbum.LogCount()
        for line in [
            "[dm] album::SaveScreenshot 1920x1080 (orient=0) -> /var/mobile/Containers/Data/Application/0F1E/Documents/album/20261128_214502_0100F2C0115B6000.png",
            "[dm] album::SaveScreenshot 1080x1920 (orient=1) -> /Users/lou/Pictures/nxnative/0100F2C0115B6000/20261128_214502_0100F2C0115B6000_01.png",
            "[dm] [RED] album::SaveScreenshot cannot create /var/mobile/x/album (errno=28: No space left on device)",
            "[dm] [RED] album::SaveScreenshot no album folder configured (set DM_ALBUM_DIR, DM_ROOT or DM_SAVE)",
            "[dm] album::SaveCurrentScreenshot (not implemented)",
            // A build from before nxnative's album, which saved none.
            "[dm] album::SaveScreenshot (no album)",
            "[dm] album: could not remove temp file /var/mobile/x/album/.album-a1B2c3.tmp (errno=2)",
            "[dm] album::GetAlbumFileList stub",
            "[dm] boot: game files ready",
        ] {
            count.read(Substring(line))
        }
        XCTAssertEqual(count, CartoucheGameAlbum.LogCount(saved: 2, failed: 4))
    }
}
