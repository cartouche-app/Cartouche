//
//  BridgeDiskTests.swift
//  BuilderKitTests
//
//  The folders the Mac shares when the disk of one of them no longer
//  answers, a NAS's (BridgeDisk.swift): the iPhone is told so rather than
//  left waiting, what else is asked of that folder is refused at once until
//  it answers again, the other folder is served meanwhile, and a request
//  that takes long on a disk that answers goes on. Here, a disk that does
//  not answer is a session's queue held back, with a look at the folder
//  that waits for the test.
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

final class BridgeDiskTests: XCTestCase {
    private var folder: URL!
    private var games: URL!
    private var saves: URL!
    private var server: BridgeServer!
    /// The folders whose disk does not answer the Mac's look.
    private var silent: SilentDisks!

    override func setUpWithError() throws {
        let manager = FileManager.default
        folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true).resolvingSymlinksInPath()
        games = folder.appendingPathComponent("Jeux", isDirectory: true)
        saves = folder.appendingPathComponent("Saves", isDirectory: true)
        try manager.createDirectory(at: games, withIntermediateDirectories: true)
        try manager.createDirectory(at: saves, withIntermediateDirectories: true)
        try Data("IPA".utf8).write(to: games.appendingPathComponent("A.ipa"))
        try Data("PK".utf8).write(to: saves.appendingPathComponent("A.zip"))
        server = BridgeServer(devices: BridgeDevices(url: folder.appendingPathComponent("bridge.json")), name: "Mac de test")
        server.roots = BridgeRoots(games: games, saves: saves)
        let silent = SilentDisks()
        self.silent = silent
        server.disk = BridgeDisk(patience: 0.2, limit: 0.2, look: { silent.look(at: $0) })
    }

    override func tearDownWithError() throws {
        for folder in [games!, saves!] { silent.wake(folder) }
        try? FileManager.default.removeItem(at: folder)
    }

    /// What a session answers REQUEST, as the server asks it.
    private func ask(_ session: Session, _ request: CartoucheBridgeRequest, body: Data = Data()) async -> CartoucheBridgeResponse {
        await session.bringing(request, body: body).0
    }

    /// The folder's disk goes silent as SESSION asks it something.
    private func silence(_ folder: URL, for session: Session) {
        silent.silence(folder)
        session.queue.suspend()
    }

    /// "B.ipa" in the games folder, a pipe nobody writes to: whatever opens
    /// it waits for good, as on a disk that does not answer.
    private func silentGame() throws -> URL {
        let pipe = games.appendingPathComponent("B.ipa")
        guard mkfifo(pipe.path, 0o600) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return pipe
    }

    private func names(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    func testAFolderWhoseDiskDoesNotAnswerIsGivenUp() async throws {
        let session = Session(server: server, peer: "iphone")
        silence(games, for: session)
        let refused = await ask(session, CartoucheBridgeRequest(.list, path: "Games"))
        XCTAssertEqual(refused.error, .timeout)
        XCTAssertTrue(session.isOver, "nothing more is asked in it")

        // Another session: refused at once, with nothing left to wait there.
        let next = Session(server: server, peer: "iphone")
        next.queue.suspend()
        let start = Date()
        let again = await ask(next, CartoucheBridgeRequest(.stat, path: "Games/A.ipa"))
        XCTAssertEqual(again.error, .timeout)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.15, "no wait for a disk known not to answer")
        next.queue.resume()

        // What the iPhone asks besides, the saves a game's start waits for,
        // is served as usual.
        let other = Session(server: server, peer: "iphone")
        let info = await ask(other, CartoucheBridgeRequest(.info))
        XCTAssertNil(info.error)
        XCTAssertEqual(info.items?.map(\.name), ["Games", "Saves"])
        let copies = await ask(other, CartoucheBridgeRequest(.list, path: "Saves"))
        XCTAssertEqual(copies.items?.map(\.name), ["A.zip"])
        let copy = await ask(other, CartoucheBridgeRequest(.read, path: "Saves/A.zip", offset: 0, count: 8))
        XCTAssertEqual(copy.size, 2)
        XCTAssertFalse(other.isOver)

        // The disk answers again: so does the Mac.
        session.queue.resume()
        silent.wake(games)
        try await until { !self.server.disk.isSilent(self.games) }
        let back = await ask(other, CartoucheBridgeRequest(.list, path: "Games"))
        XCTAssertNil(back.error)
        XCTAssertEqual(back.items?.map(\.name), ["A.ipa"])
    }

    /// A game that comes from iCloud Drive first, a big folder emptied: the
    /// disk works, and answers what else it is asked.
    func testALongAnswerFromADiskThatWorksIsWaitedFor() async throws {
        let session = Session(server: server, peer: "iphone")
        session.queue.suspend()
        let queue = session.queue
        DispatchQueue.global().asyncAfter(deadline: .now() + 1) { queue.resume() }
        let read = await ask(session, CartoucheBridgeRequest(.read, path: "Games/A.ipa", offset: 0, count: 8))
        XCTAssertNil(read.error)
        XCTAssertEqual(read.size, 3)
        XCTAssertFalse(session.isOver)
    }

    /// An upload the disk only takes up once the iPhone was told it did not:
    /// nothing of it stays there.
    func testWhatIsDoneTooLateLeavesNothing() async throws {
        let session = Session(server: server, peer: "iphone")
        silence(saves, for: session)
        let refused = await ask(session, CartoucheBridgeRequest(.create, path: "Saves/B.zip"))
        XCTAssertEqual(refused.error, .timeout)
        session.end()
        XCTAssertEqual(try names(in: saves), ["A.zip"])
        session.queue.resume()
        session.queue.sync {}
        XCTAssertEqual(try names(in: saves), ["A.zip"])
    }

    func testAnUploadIsAskedOfItsOwnFolder() async throws {
        let session = Session(server: server, peer: "iphone")
        let created = await ask(session, CartoucheBridgeRequest(.create, path: "Saves/B.zip"))
        let upload = try XCTUnwrap(created.upload)
        silence(saves, for: session)
        let refused = await ask(session, CartoucheBridgeRequest(.write, upload: upload), body: Data("PK".utf8))
        XCTAssertEqual(refused.error, .timeout)
        session.queue.resume()
    }

    /// The app's work shares as many threads as this Mac has cores: requests
    /// that wait for a disk take none of them, however many they are.
    func testTheRestOfTheAppGoesOnWhileADiskDoesNotAnswer() throws {
        let pipe = try silentGame()
        // Nothing given up while this lasts.
        server.disk = BridgeDisk(patience: 60, limit: 60)
        let count = ProcessInfo.processInfo.activeProcessorCount * 2
        let ended = expectation(description: "the requests ended")
        ended.expectedFulfillmentCount = count
        for _ in 0..<count {
            let session = Session(server: server, peer: "iphone")
            Task {
                _ = await self.ask(session, CartoucheBridgeRequest(.read, path: "Games/B.ipa", offset: 0, count: 8))
                ended.fulfill()
            }
        }
        Thread.sleep(forTimeInterval: 0.3)
        let listed = expectation(description: "the saves are listed")
        let session = Session(server: server, peer: "iphone")
        Task {
            _ = await self.ask(session, CartoucheBridgeRequest(.list, path: "Saves"))
            listed.fulfill()
        }
        wait(for: [listed], timeout: 5)
        let writer = open(pipe.path, O_RDWR | O_NONBLOCK)
        wait(for: [ended], timeout: 10)
        close(writer)
    }

    /// A paired iPhone's own session, up to what the player reads there: the
    /// Mac's connection is lost, and the next one is served.
    func testTheIPhoneHearsItAndItsSessionEnds() async throws {
        let key = Data(repeating: 7, count: 32)
        server.devices.add(id: "iphone", name: "iPhone de Lou", key: key)
        func signIn() async throws -> (client: CartoucheBridgeClient, mac: MemoryPipe) {
            let (phoneSide, macSide) = MemoryPipe.pair()
            let server = self.server!
            Task { await server.open(macSide) }
            let channel = try await CartoucheBridgeHandshake.client(phoneSide, device: "iphone", key: key, mac: server.devices.macID)
            // What the iPhone gives the Mac, longer than the Mac needs here.
            return (CartoucheBridgeClient(channel: channel, address: nil, patience: { _, _ in 15 }), macSide)
        }
        func failure<T>(_ work: () async throws -> T) async -> CartoucheBridgeError? {
            do {
                _ = try await work()
                return nil
            } catch {
                return error as? CartoucheBridgeError
            }
        }
        let pipe = try silentGame()
        silent.silence(games)
        let first = try await signIn()
        let heard = await failure { try await first.client.read("Games/B.ipa", at: 0, count: 8) }
        XCTAssertEqual(heard, CartoucheBridgeError(.timeout, "the folder's disk does not answer"), "from the Mac, before the iPhone gives it up")
        let after = await failure { try await first.client.info() }
        XCTAssertEqual(after?.kind, .closed)
        let second = try await signIn()
        let copies = try await second.client.list("Saves")
        XCTAssertEqual(copies.map(\.name), ["A.zip"])
        second.client.close()
        // Whatever opened the pipe goes on, for the test to end.
        close(open(pipe.path, O_RDWR | O_NONBLOCK))
        withExtendedLifetime((first.mac, second.mac)) {}
    }

    /// The iPhone hears it from the Mac before it gives the Mac up, and
    /// waits for a copy as long as iCloud has to bring it, and for a game as
    /// long as the Mac keeps its session.
    func testTheMacAnswersBeforeTheIPhoneGivesUp() {
        let disk = BridgeDisk()
        for op in [CartoucheBridgeRequest.Operation.list, .stat, .read, .create, .write, .finish, .canWrite, .delete] {
            XCTAssertLessThan(disk.patience + disk.limit, CartoucheBridge.patience(for: CartoucheBridgeRequest(op)), op.rawValue)
        }
        XCTAssertLessThan(MacICloudFiles().limit, CartoucheBridge.patience(for: CartoucheBridgeRequest(.read, path: "Saves/A.zip")))
        XCTAssertLessThanOrEqual(BridgeServer.idleTimeout, CartoucheBridge.patience(for: CartoucheBridgeRequest(.read, path: "Games/A.ipa")))
    }

    /// Waits until DONE, a few seconds at most.
    private func until(_ done: @escaping () -> Bool) async throws {
        for _ in 0..<250 {
            if done() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("still waiting")
    }
}

/// Folders whose disk answers nothing until the test wakes it.
private final class SilentDisks: @unchecked Sendable {
    private let condition = NSCondition()
    private var folders: Set<URL> = []

    func silence(_ folder: URL) {
        condition.lock()
        folders.insert(folder)
        condition.unlock()
    }

    func wake(_ folder: URL) {
        condition.lock()
        folders.remove(folder)
        condition.broadcast()
        condition.unlock()
    }

    func look(at folder: URL) {
        condition.lock()
        while folders.contains(folder) { condition.wait() }
        condition.unlock()
    }
}
