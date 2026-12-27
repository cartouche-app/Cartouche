//
//  BridgeSessionTests.swift
//  BuilderKitTests
//
//  What the Mac answers a paired iPhone over the bridge (BridgeServer.swift's
//  Session): the games folder and the saves folder at the top, files read
//  a piece at a time, uploads that only appear once finished, nothing
//  reached outside the two folders, and none of the games' apps for this
//  Mac, which the games folder keeps beside their IPAs. The bridge's own protocol is tested with
//  Cartouche's (launcher/Tests/CartoucheCoreTests/CartoucheBridgeTests.swift).
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

final class BridgeSessionTests: XCTestCase {
    private var folder: URL!
    private var games: URL!
    private var saves: URL!
    private var server: BridgeServer!
    private var session: Session!

    override func setUpWithError() throws {
        let manager = FileManager.default
        folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true).resolvingSymlinksInPath()
        games = folder.appendingPathComponent("Jeux", isDirectory: true)
        saves = folder.appendingPathComponent("Saves", isDirectory: true)
        try manager.createDirectory(at: games, withIntermediateDirectories: true)
        try manager.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("IPA bytes 0123456789".utf8).write(to: games.appendingPathComponent("Mario Kart World [0400C3F00006E000].ipa"))
        try Data("hidden".utf8).write(to: games.appendingPathComponent(".DS_Store"))
        try Data("secret".utf8).write(to: folder.appendingPathComponent("prod.keys"))
        server = BridgeServer(devices: BridgeDevices(url: folder.appendingPathComponent("bridge.json")), name: "Mac de test")
        server.roots = BridgeRoots(games: games, saves: saves)
        session = Session(server: server, peer: "iphone")
    }

    override func tearDownWithError() throws {
        session.discardUploads()
        try? FileManager.default.removeItem(at: folder)
    }

    private func ask(_ request: CartoucheBridgeRequest, body: Data = Data()) -> (CartoucheBridgeResponse, Data) {
        session.handle(request, body: body)
    }

    func testTheTopHasTheGamesAndTheSaves() {
        let (info, _) = ask(CartoucheBridgeRequest(.info))
        XCTAssertNil(info.error)
        XCTAssertEqual(info.name, "Mac de test")
        XCTAssertEqual(info.items?.map(\.name), [CartoucheBridge.gamesFolder, CartoucheBridge.savesFolder])
        XCTAssertEqual(info.readOnly, false)
        XCTAssertNil(info.free, "asks no disk: what an iPhone asks first waits for none")
        XCTAssertNotNil(ask(CartoucheBridgeRequest(.free)).0.free)

        let (top, _) = ask(CartoucheBridgeRequest(.list, path: ""))
        XCTAssertEqual(top.items?.map(\.name), ["Games", "Saves"])
        let (list, _) = ask(CartoucheBridgeRequest(.list, path: "Games"))
        XCTAssertEqual(list.items?.map(\.name), ["Mario Kart World [0400C3F00006E000].ipa"], "no hidden file")
        XCTAssertEqual(list.items?.first?.size, 20)
        XCTAssertEqual(list.items?.first?.folder, false)
    }

    func testInfoKeepsTheModelThePairedIPhoneTells() {
        // What decides the nxnative its games are built from (BuildFor).
        server.devices.add(id: "iphone", name: "iPhone de Lou", key: Data([1, 2, 3]))
        XCTAssertNil(ask(CartoucheBridgeRequest(.info)).0.error)
        XCTAssertNil(server.devices.all[0].model, "an older Cartouche tells nothing")
        let (info, _) = ask(CartoucheBridgeRequest(.info, device: CartoucheBridgeDevice(model: "iPhone15,4", readsBC: false)))
        XCTAssertNil(info.error)
        XCTAssertEqual(server.devices.all.map(\.model), ["iPhone15,4"])
        XCTAssertEqual(server.devices.all.map(\.readsBC), [false])
        XCTAssertEqual(server.devices.all.map(\.gpu), [nil], "an older Cartouche tells no GPU")
        let (withGPU, _) = ask(CartoucheBridgeRequest(.info, device: CartoucheBridgeDevice(model: "iPhone15,4", readsBC: false, gpu: "applegpu_g15p", iOS: 27)))
        XCTAssertNil(withGPU.error)
        XCTAssertEqual(server.devices.all.map(\.gpu), ["applegpu_g15p"])
        XCTAssertEqual(server.devices.all.map(\.iOS), [27])
        // Another session's peer, not paired, changes nothing.
        let (stranger, _) = Session(server: server, peer: "stranger").handle(CartoucheBridgeRequest(.info, device: CartoucheBridgeDevice(model: "iPhone18,1", readsBC: true)),
                                                                             body: Data())
        XCTAssertNil(stranger.error)
        XCTAssertEqual(server.devices.all.map(\.id), ["iphone"])
        XCTAssertEqual(server.devices.all.map(\.model), ["iPhone15,4"])
    }

    func testInfoTellsTheMacsAddressesInTheTailnet() {
        // An iPhone away from home reaches the Mac there, with Tailscale on
        // both (CartoucheStorageMac.swift).
        let withTailscale = BridgeServer(devices: BridgeDevices(url: folder.appendingPathComponent("tailnet.json")), name: "Mac de test",
                                         tailnetAddresses: { ["100.101.102.103", "fd7a:115c:a1e0::1"] })
        withTailscale.roots = BridgeRoots(games: games, saves: saves)
        withExtendedLifetime(withTailscale) {
            let (info, _) = Session(server: withTailscale, peer: "iphone").handle(CartoucheBridgeRequest(.info), body: Data())
            XCTAssertNil(info.error)
            XCTAssertEqual(info.tailscale, ["100.101.102.103", "fd7a:115c:a1e0::1"])
        }

        let without = BridgeServer(devices: BridgeDevices(url: folder.appendingPathComponent("none.json")), name: "Mac de test",
                                   tailnetAddresses: { [] })
        without.roots = BridgeRoots(games: games, saves: saves)
        withExtendedLifetime(without) {
            let (info, _) = Session(server: without, peer: "iphone").handle(CartoucheBridgeRequest(.info), body: Data())
            XCTAssertNil(info.error)
            XCTAssertNil(info.tailscale, "without Tailscale, none: the iPhone keeps those it knew")
        }
    }

    func testAFileIsReadAPieceAtATime() {
        let path = "Games/Mario Kart World [0400C3F00006E000].ipa"
        let (stat, _) = ask(CartoucheBridgeRequest(.stat, path: path))
        XCTAssertEqual(stat.size, 20)
        XCTAssertEqual(stat.folder, false)
        let (read, body) = ask(CartoucheBridgeRequest(.read, path: path, offset: 4, count: 5))
        XCTAssertNil(read.error)
        XCTAssertEqual(read.size, 20)
        XCTAssertEqual(String(decoding: body, as: UTF8.self), "bytes")
        let (end, nothing) = ask(CartoucheBridgeRequest(.read, path: path, offset: 20, count: 5))
        XCTAssertNil(end.error)
        XCTAssertTrue(nothing.isEmpty)
        let (missing, _) = ask(CartoucheBridgeRequest(.read, path: "Games/Nothing.ipa", offset: 0, count: 5))
        XCTAssertEqual(missing.error, .notFound)
    }

    /// A copy of the saves another device wrote to the saves folder, kept
    /// on iCloud Drive, that a paired iPhone reads through this Mac (a player
    /// on Reddit, 8 December 2026): listed here, its data still in iCloud.
    func testACopyICloudKeepsElsewhereComesBeforeTheIPhoneReadsIt() async throws {
        let cloud = CloudDrive()
        server.cloud = cloud
        let folder = saves.appendingPathComponent("Mario Kart 8 Deluxe [0100152000022000]", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let copy = folder.appendingPathComponent("2026-12-08T06-27-28Z.zip")
        try Data("PK copy of saves".utf8).write(to: copy)
        try cloud.evict(copy)
        let path = "Saves/Mario Kart 8 Deluxe [0100152000022000]/2026-12-08T06-27-28Z.zip"
        let (read, body) = await session.bringing(CartoucheBridgeRequest(.read, path: path, offset: 0, count: 64), body: Data())
        XCTAssertNil(read.error)
        XCTAssertEqual(read.size, 16)
        XCTAssertEqual(String(decoding: body, as: UTF8.self), "PK copy of saves")
        XCTAssertEqual(cloud.brought, ["2026-12-08T06-27-28Z.zip"])
        // One iCloud cannot bring fails the read, rather than give the
        // iPhone what is not the copy.
        try cloud.evict(copy)
        cloud.refuses = true
        let (refused, nothing) = await session.bringing(CartoucheBridgeRequest(.read, path: path, offset: 0, count: 64), body: Data())
        XCTAssertEqual(refused.error, .failed)
        XCTAssertTrue(nothing.isEmpty)
    }

    func testAnUploadAppearsOnlyOnceFinished() throws {
        let (created, _) = ask(CartoucheBridgeRequest(.create, path: "Saves/0400C3F00006E000/save.zip", size: 11))
        let upload = try XCTUnwrap(created.upload)
        XCTAssertNil(ask(CartoucheBridgeRequest(.write, upload: upload), body: Data("hello ".utf8)).0.error)
        XCTAssertNil(ask(CartoucheBridgeRequest(.write, upload: upload), body: Data("world".utf8)).0.error)
        let final = saves.appendingPathComponent("0400C3F00006E000/save.zip")
        XCTAssertFalse(FileManager.default.fileExists(atPath: final.path))
        let (listed, _) = ask(CartoucheBridgeRequest(.list, path: "Saves/0400C3F00006E000"))
        XCTAssertEqual(listed.items ?? [], [], "an upload under way is not listed")
        let (finished, _) = ask(CartoucheBridgeRequest(.finish, upload: upload))
        XCTAssertNil(finished.error)
        XCTAssertEqual(finished.size, 11)
        XCTAssertEqual(try String(contentsOf: final, encoding: .utf8), "hello world")
        XCTAssertEqual(ask(CartoucheBridgeRequest(.finish, upload: upload)).0.error, .notFound)

        let (again, _) = ask(CartoucheBridgeRequest(.create, path: "Saves/0400C3F00006E000/other.zip", size: 3))
        let cancelled = try XCTUnwrap(again.upload)
        _ = ask(CartoucheBridgeRequest(.write, upload: cancelled), body: Data("abc".utf8))
        _ = ask(CartoucheBridgeRequest(.cancel, upload: cancelled))
        let left = try FileManager.default.contentsOfDirectory(atPath: final.deletingLastPathComponent().path)
        XCTAssertEqual(left, ["save.zip"])
    }

    /// An iPhone sends a copy of a game's saves at each save of the game, in
    /// place of the one before: each of those went to this Mac's Trash,
    /// where nothing showed them and nothing emptied them. Anything else an
    /// iPhone deletes still goes there.
    func testACopyOfSavesTheIPhoneReplacesIsGoneForGood() throws {
        var trashed: [String] = []
        session.trash = { url in
            trashed.append(url.lastPathComponent)
            try FileManager.default.removeItem(at: url)
        }
        let game = saves.appendingPathComponent("Mario Kart 8 Deluxe [0100152000022000]", isDirectory: true)
        try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
        for name in ["2026-12-08T06-27-28Z.zip", "2026-12-08T06-41-03Z.zip", "Mario Kart 8 Deluxe.zip"] {
            try Data("PK".utf8).write(to: game.appendingPathComponent(name))
        }
        // One of the player's, that has only the name of a copy.
        try Data("PK".utf8).write(to: games.appendingPathComponent("2026-12-08T06-27-28Z.zip"))

        let path = "Saves/Mario Kart 8 Deluxe [0100152000022000]"
        XCTAssertNil(ask(CartoucheBridgeRequest(.delete, path: "\(path)/2026-12-08T06-27-28Z.zip")).0.error)
        XCTAssertEqual(trashed, [], "the copy a newer one replaces is in the Trash")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: game.path).sorted(),
                       ["2026-12-08T06-41-03Z.zip", "Mario Kart 8 Deluxe.zip"])

        XCTAssertNil(ask(CartoucheBridgeRequest(.delete, path: "\(path)/Mario Kart 8 Deluxe.zip")).0.error)
        XCTAssertNil(ask(CartoucheBridgeRequest(.delete, path: "Games/2026-12-08T06-27-28Z.zip")).0.error)
        XCTAssertEqual(trashed, ["Mario Kart 8 Deluxe.zip", "2026-12-08T06-27-28Z.zip"])

        // A network share has no Trash: the file goes for good there.
        session.trash = { _ in throw CocoaError(.featureUnsupported) }
        XCTAssertNil(ask(CartoucheBridgeRequest(.delete, path: "Games/Mario Kart World [0400C3F00006E000].ipa")).0.error)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: games.path), [".DS_Store"])
    }

    func testNothingOutsideTheTwoFolders() throws {
        for path in ["Games/../prod.keys", "Saves/./x", "Games/.DS_Store", "Games\\..\\prod.keys"] {
            let (answer, _) = ask(CartoucheBridgeRequest(.read, path: path, offset: 0, count: 10))
            XCTAssertEqual(answer.error, .denied, path)
        }
        let (other, _) = ask(CartoucheBridgeRequest(.list, path: "Users"))
        XCTAssertEqual(other.error, .notFound)

        // A link inside the games folder that leads outside it.
        try FileManager.default.createSymbolicLink(at: games.appendingPathComponent("outside"), withDestinationURL: folder)
        let (link, _) = ask(CartoucheBridgeRequest(.read, path: "Games/outside/prod.keys", offset: 0, count: 10))
        XCTAssertEqual(link.error, .denied)
        let (linkList, _) = ask(CartoucheBridgeRequest(.list, path: "Games/outside"))
        XCTAssertEqual(linkList.error, .denied)

        XCTAssertEqual(ask(CartoucheBridgeRequest(.delete, path: "Games")).0.error, .denied)
        XCTAssertEqual(ask(CartoucheBridgeRequest(.create, path: "Games", size: 1)).0.error, .denied)
    }

    /// The games' apps for this Mac, kept beside their IPAs when the games
    /// folder is on the Mac's own disk: the iPhone neither sees them nor
    /// reaches into them, where it would look for games as in a folder of
    /// the player's. A folder of the player's is still listed.
    func testAGamesAppForThisMacIsNeitherShownNorReached() throws {
        let contents = games.appendingPathComponent("Mario Kart World.app/Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try Data("plist".utf8).write(to: contents.appendingPathComponent("Info.plist"))
        try FileManager.default.createDirectory(at: games.appendingPathComponent("Plus tard", isDirectory: true), withIntermediateDirectories: true)

        let (list, _) = ask(CartoucheBridgeRequest(.list, path: "Games"))
        XCTAssertNil(list.error)
        XCTAssertEqual(list.items?.map(\.name), ["Mario Kart World [0400C3F00006E000].ipa", "Plus tard"])
        for path in ["Games/Mario Kart World.app", "Games/Mario Kart World.app/Contents", "Games/Mario Kart World.APP/Contents/Info.plist"] {
            XCTAssertEqual(ask(CartoucheBridgeRequest(.list, path: path)).0.error, .denied, path)
            XCTAssertEqual(ask(CartoucheBridgeRequest(.stat, path: path)).0.error, .denied, path)
            XCTAssertEqual(ask(CartoucheBridgeRequest(.read, path: path, offset: 0, count: 5)).0.error, .denied, path)
            XCTAssertEqual(ask(CartoucheBridgeRequest(.delete, path: path)).0.error, .denied, path)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: contents.appendingPathComponent("Info.plist").path))
    }

    func testFoldersAndWhatCanBeWritten() {
        XCTAssertNil(ask(CartoucheBridgeRequest(.makeFolder, path: "Saves/0100000000010000/slot 1")).0.error)
        var isFolder: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: saves.appendingPathComponent("0100000000010000/slot 1").path, isDirectory: &isFolder))
        XCTAssertTrue(isFolder.boolValue)
        XCTAssertEqual(ask(CartoucheBridgeRequest(.canWrite, path: "Games/New.ipa")).0.writable, true)
        XCTAssertEqual(ask(CartoucheBridgeRequest(.canWrite, path: "")).0.writable, false)
        XCTAssertNotNil(ask(CartoucheBridgeRequest(.free, path: "Saves")).0.free)

        server.roots = BridgeRoots(games: games, saves: nil)
        XCTAssertEqual(ask(CartoucheBridgeRequest(.list, path: "")).0.items?.map(\.name), ["Games"])
        XCTAssertEqual(ask(CartoucheBridgeRequest(.list, path: "Saves")).0.error, .notFound)
    }

    /// The room the Mac tells an iPhone is read again at each question: the
    /// games folder's URL, kept since the settings named it, holds what it
    /// read before, as an iPhone's LCPath.docPath held the room of an
    /// install refused 49 seconds earlier (cartouche-reports #10).
    func testTheRoomIsReadAgainAtEachQuestion() throws {
        let kept: Int64 = 9_262_491_986
        var held = URL(fileURLWithPath: games.path, isDirectory: true)
        held.setTemporaryResourceValue(kept, forKey: .volumeAvailableCapacityForImportantUsageKey)
        held.setTemporaryResourceValue(Int(kept), forKey: .volumeAvailableCapacityKey)
        server.roots = BridgeRoots(games: held, saves: saves)
        // What reading the folder's URL itself gives: the value it holds.
        let values = try XCTUnwrap(server.roots.games).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        guard values.volumeAvailableCapacityForImportantUsage == kept else {
            throw XCTSkip("this macOS's own value comes before the one the URL holds")
        }
        let free = ask(CartoucheBridgeRequest(.free, path: "Games")).0.free
        XCTAssertNotNil(free)
        XCTAssertNotEqual(free, UInt64(kept))
        XCTAssertNotEqual(ask(CartoucheBridgeRequest(.info)).0.free, UInt64(kept))
    }
}
