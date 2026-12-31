//
//  BridgeFoldersTests.swift
//  BuilderKitTests
//
//  The games folder gone when an iPhone asks this Mac for it, as with the
//  share of a NAS (BridgeFolders.swift): the app has macOS connect it again,
//  and the iPhone is answered from it, a game it was reading included. It
//  waits a moment only, a folder that does not come back is asked for again
//  once in a while, and nothing is asked for a file that is gone alone or
//  for the saves folder.
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

/// The app, with the share the games folder is on: AWAY, where the test
/// puts it, until macOS connects it again.
@MainActor
private final class NAS: BridgeFoldersSource {
    let share: URL
    let away: URL
    /// Whether the NAS is on, and how long macOS takes with it.
    var isOn = true
    var takes: TimeInterval = 0
    private(set) var asked = 0

    init(share: URL) {
        self.share = share
        away = share.deletingLastPathComponent().appendingPathComponent("Away", isDirectory: true)
    }

    func disconnect() throws {
        try FileManager.default.moveItem(at: share, to: away)
    }

    func bridgeConnectGames() async -> Bool {
        asked += 1
        if takes > 0 { try? await Task.sleep(nanoseconds: UInt64(takes * 1_000_000_000)) }
        guard isOn else { return false }
        try? FileManager.default.moveItem(at: away, to: share)
        return FileManager.default.fileExists(atPath: share.path)
    }
}

final class BridgeFoldersTests: XCTestCase {
    private var folder: URL!
    private var share: URL!
    private var saves: URL!
    private var server: BridgeServer!
    private let list = CartoucheBridgeRequest(.list, path: "Games")
    private let game = CartoucheBridgeRequest(.read, path: "Games/A.ipa", offset: 4, count: 5)

    override func setUpWithError() throws {
        let manager = FileManager.default
        folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true).resolvingSymlinksInPath()
        share = folder.appendingPathComponent("Share", isDirectory: true)
        saves = folder.appendingPathComponent("Saves", isDirectory: true)
        let games = share.appendingPathComponent("Jeux", isDirectory: true)
        try manager.createDirectory(at: games, withIntermediateDirectories: true)
        try manager.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("IPA bytes".utf8).write(to: games.appendingPathComponent("A.ipa"))
        server = BridgeServer(devices: BridgeDevices(url: folder.appendingPathComponent("bridge.json")), name: "Mac de test")
        server.roots = BridgeRoots(games: games, saves: saves)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The NAS of the games folder, for the server to ask.
    private func connectedNAS() async -> NAS {
        let (server, share) = (server!, share!)
        return await MainActor.run {
            let nas = NAS(share: share)
            server.folders = nas
            return nas
        }
    }

    private func ask(_ request: CartoucheBridgeRequest) async -> (CartoucheBridgeResponse, Data) {
        await Session(server: server, peer: "iphone").bringing(request, body: Data())
    }

    func testAGamesFolderThatIsGoneIsConnectedAgainAndListed() async throws {
        let nas = await connectedNAS()
        // As often as it goes: one that came back is asked for at once.
        for times in 1 ... 2 {
            try await nas.disconnect()
            let (answer, _) = await ask(list)
            XCTAssertNil(answer.error)
            XCTAssertEqual(answer.items?.map(\.name), ["A.ipa"])
            let asked = await nas.asked
            XCTAssertEqual(asked, times)
        }
        let (still, _) = await ask(list)
        XCTAssertEqual(still.items?.map(\.name), ["A.ipa"])
        let asked = await nas.asked
        XCTAssertEqual(asked, 2, "one that is there is not asked for")
    }

    /// The Mac loses the share as the iPhone installs a game from it.
    func testAGameBeingReadGoesOn() async throws {
        let nas = await connectedNAS()
        try await nas.disconnect()
        let (answer, bytes) = await ask(game)
        XCTAssertNil(answer.error)
        XCTAssertEqual(String(decoding: bytes, as: UTF8.self), "bytes")
    }

    func testAFolderThatDoesNotComeBackIsAskedForOnceInAWhile() async throws {
        let nas = await connectedNAS()
        await MainActor.run { nas.isOn = false }
        try await nas.disconnect()
        for request in [list, game] {
            let (answer, _) = await ask(request)
            XCTAssertEqual(answer.error, .notFound)
            XCTAssertEqual(answer.message, "Games", "the folder is what is not there, not the game")
        }
        let asked = await nas.asked
        XCTAssertEqual(asked, 1)
        // Once the while is over.
        server.comeback = BridgeFolderReturn(spacing: 0)
        _ = await ask(list)
        let later = await nas.asked
        XCTAssertEqual(later, 2)
    }

    func testAnIPhoneWaitsAMomentOnlyAndFindsTheFolderLater() async throws {
        server.comeback = BridgeFolderReturn(patience: 0.1)
        let nas = await connectedNAS()
        await MainActor.run { nas.takes = 1 }
        try await nas.disconnect()
        let sessions = [Session(server: server, peer: "iphone"), Session(server: server, peer: "ipad")]
        async let one = sessions[0].bringing(list, body: Data())
        async let other = sessions[1].bringing(list, body: Data())
        let both = await [one.0.error, other.0.error]
        XCTAssertEqual(both, [.notFound, .notFound])
        let asked = await nas.asked
        XCTAssertEqual(asked, 1, "one try for both")
        let deadline = Date(timeIntervalSinceNow: 20)
        while !FileManager.default.fileExists(atPath: share.path), Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        let (answer, _) = await ask(list)
        XCTAssertEqual(answer.items?.map(\.name), ["A.ipa"])
    }

    func testNothingIsAskedForWhatElseIsGone() async throws {
        let nas = await connectedNAS()
        let (file, _) = await ask(CartoucheBridgeRequest(.read, path: "Games/B.ipa", offset: 0, count: 5))
        XCTAssertEqual(file.error, .notFound)
        XCTAssertNotEqual(file.message, "Games")
        try FileManager.default.removeItem(at: saves)
        let (copies, _) = await ask(CartoucheBridgeRequest(.list, path: "Saves"))
        XCTAssertEqual(copies.error, .notFound)
        let asked = await nas.asked
        XCTAssertEqual(asked, 0)
    }

    /// Without the app, or a games folder chosen: the iPhone is told so.
    func testWithNothingToAsk() async throws {
        try FileManager.default.removeItem(at: share)
        let (gone, _) = await ask(list)
        XCTAssertEqual(gone.error, .notFound)
        XCTAssertEqual(gone.message, "Games")
        server.roots = BridgeRoots(games: nil, saves: saves)
        let (none, _) = await ask(list)
        XCTAssertEqual(none.error, .notFound)
        XCTAssertEqual(none.message, "Games")
    }
}
