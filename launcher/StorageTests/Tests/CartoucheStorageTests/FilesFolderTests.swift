//
//  FilesFolderTests.swift
//  CartoucheStorageTests
//
//  A folder the player picked in the Files picker (CartoucheFolder), by the
//  bookmark Cartouche kept of it, on a real folder: moved or renamed, it is
//  still read, and the new bookmark the system gives of it is kept in the
//  place of the one out of date, once, never of a folder that cannot be
//  read then, and never over one removed or chosen again meanwhile;
//  deleted, it is gone, with what the system said under Cartouche's error,
//  for its report. It needs no server, so it always runs. Cartouche on the
//  Mac, where these tests run, keeps no folder of Files for its next start:
//  the harness looks at that, on an iPhone
//  (launcher/Harness/Tests/StorageTests.swift).
//

import Foundation
import XCTest
@testable import CartoucheStorage

final class FilesFolderTests: XCTestCase {
    private var folder: URL!
    private var suite = ""
    private var settings: CartoucheStorageSettings!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("FilesFolderTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        suite = "FilesFolderTests." + UUID().uuidString
        settings = CartoucheStorageSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    override func tearDownWithError() throws {
        UserDefaults().removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: folder)
    }

    /// The folder NAME, with a game in it, as the player picks it in Files.
    private func picked(_ name: String) throws -> CartoucheStorageServer {
        let url = folder.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data("a game".utf8).write(to: url.appendingPathComponent("Game.ipa"))
        let server = CartoucheStorageServer(kind: .folder, name: name, bookmark: try CartoucheFolder.bookmark(of: url))
        settings.save(server, secret: nil)
        return server
    }

    /// The bookmark Cartouche keeps of SERVER.
    private func kept(_ server: CartoucheStorageServer) throws -> Data {
        try XCTUnwrap(settings.server(server.id)?.bookmark)
    }

    func testAFolderMovedOrRenamedIsReadAndItsNewBookmarkKept() async throws {
        let server = try picked("Games")
        let first = try kept(server)
        _ = try await CartoucheStorage.connect(server, settings: settings)
        XCTAssertEqual(try kept(server), first, "where it was picked: nothing to renew")

        let elsewhere = folder.appendingPathComponent("Disk", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: folder.appendingPathComponent("Games"), to: elsewhere.appendingPathComponent("Switch"))
        let remote = try await CartoucheStorage.connect(server, settings: settings)
        let found = try await remote.list("").map(\.name)
        XCTAssertEqual(found, ["Game.ipa"], "the folder is followed where it went")

        // The bookmark kept from now on names the folder where it is.
        let renewed = try kept(server)
        XCTAssertNotEqual(renewed, first)
        var stale = true
        let url = try URL(resolvingBookmarkData: renewed, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        XCTAssertEqual(url.lastPathComponent, "Switch")
        XCTAssertFalse(stale)
    }

    func testAFolderMovedThatCannotBeReadKeepsItsBookmark() async throws {
        try XCTSkipIf(getuid() == 0, "root reads every folder")
        let server = try picked("Games")
        let first = try kept(server)
        let moved = folder.appendingPathComponent("Switch", isDirectory: true)
        try FileManager.default.moveItem(at: folder.appendingPathComponent("Games"), to: moved)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: moved.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: moved.path) }
        _ = try await CartoucheStorage.connect(server, settings: settings)
        XCTAssertEqual(try kept(server), first, "a bookmark made of a folder Cartouche may not read opens nothing later")
    }

    func testAFolderDeletedIsGoneWithWhatTheSystemSaid() async throws {
        let server = try picked("Games")
        try FileManager.default.removeItem(at: folder.appendingPathComponent("Games"))
        // One no system made stands for one of another install of
        // Cartouche's, which iOS refuses.
        let another = CartoucheStorageServer(kind: .folder, name: "Games", bookmark: Data("another install's".utf8))
        settings.save(another, secret: nil)
        for gone in [server, another] {
            do {
                _ = try await CartoucheStorage.connect(gone, settings: settings)
                XCTFail("the folder is not there")
            } catch let error as CartoucheStorageError {
                XCTAssertEqual(error.kind, .folderGone)
                XCTAssertNotNil(error.underlyingError, "the system's own error, for the report")
                XCTAssertNotNil((error as NSError).userInfo[NSUnderlyingErrorKey])
            }
            XCTAssertEqual(try kept(gone), gone.bookmark, "it may come back: the same bookmark finds it")
        }
    }

    func testARenewedBookmarkIsKeptOnceAndNeverOverAnotherFolder() throws {
        let server = try picked("Games")
        settings.renew(server, bookmark: Data("renewed".utf8))
        XCTAssertEqual(try kept(server), Data("renewed".utf8))
        // iOS may call each one out of date: one a start is enough.
        settings.renew(try XCTUnwrap(settings.server(server.id)), bookmark: Data("renewed again".utf8))
        XCTAssertEqual(try kept(server), Data("renewed".utf8))

        // The player chose the folder again, or removed it, while Cartouche
        // was reading it by its former bookmark.
        let other = try picked("Others")
        var chosen = other
        chosen.bookmark = Data("chosen again".utf8)
        settings.save(chosen, secret: nil)
        settings.renew(other, bookmark: Data("renewed".utf8))
        XCTAssertEqual(try kept(other), Data("chosen again".utf8))
        settings.remove(chosen)
        settings.renew(chosen, bookmark: Data("renewed".utf8))
        XCTAssertNil(settings.server(other.id))
    }

    /// What a folder chosen again is looked through for: the folders
    /// Cartouche's places were in, not a file of the same name, nor one
    /// that is no longer there; the places there then read as they did.
    func testAFolderChosenAgainSaysWhichOfItsFoldersAreThere() async throws {
        let gone = try picked("Cartouche")
        settings.addGamesFolder(CartoucheStoragePlace(server: gone.id, path: "Games/Switch"))
        settings.setPlace(CartoucheStoragePlace(server: gone.id, path: "Saves"), for: .saves)
        let again = folder.appendingPathComponent("Disk", isDirectory: true)
        try FileManager.default.createDirectory(at: again.appendingPathComponent("Games/Switch"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: again.appendingPathComponent("Saves"), withIntermediateDirectories: true)
        try Data("a file".utf8).write(to: again.appendingPathComponent("Other"))
        try Data("a game".utf8).write(to: again.appendingPathComponent("Games/Switch/Game.ipa"))
        XCTAssertEqual(CartoucheFolder.folders(["Games/Switch", "Saves", "Other", "Gone"], in: again), ["Games/Switch", "Saves"])

        let place = try XCTUnwrap(settings.gamesFolders.first)
        let chosen = try XCTUnwrap(settings.chooseAgain(place, bookmark: try CartoucheFolder.bookmark(of: again), name: "Disk",
                                                        holding: CartoucheFolder.folders(settings.paths(on: gone.id), in: again)))
        XCTAssertEqual(settings.place(.saves), CartoucheStoragePlace(server: chosen.server, path: "Saves"))
        let server = try XCTUnwrap(settings.server(chosen.server))
        let found = try await CartoucheStorage.connect(server, settings: settings).list(chosen.path).map(\.name)
        XCTAssertEqual(found, ["Game.ipa"])
    }
}
