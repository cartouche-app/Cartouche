//
//  MacRelayTests.swift
//  CartoucheStorageTests
//
//  A game of the games folder on a NAS, read through the player's Mac this
//  iPhone is plugged into (CartoucheStorageMac.swift, relayed; decision
//  162): the fake Mac links to Cartouche on the loopback as Cartouche
//  Builder does through usbmuxd, and reads the NAS's files from memory,
//  on its Ethernet or on its Wi-Fi. Through the cable only, a Mac on its
//  Ethernet only, a NAS only; never asked of a Mac too old to know it. Then
//  an install that reads its game on a real NAS, Samba, as the iPhone is
//  plugged in, and goes on through the Mac (decision 269). The Mac's side is
//  in builder/mac's tests (BridgeRelayTests).
//

import Foundation
import Network
import XCTest
@testable import CartoucheStorage

final class MacRelayTests: XCTestCase {
    private var mac: FakeMac!
    private var listener: CartoucheCableListener!
    private var port: UInt16 = 0
    /// The player's NAS, as the iPhone's settings have it.
    private let nas = CartoucheStorageServer(kind: .smb, name: "NAS")
    private let path = "Jeux/Jeu [0100000000010000].ipa"
    private let bytes = Data((0 ..< 3_000_000).map { UInt8($0 % 253) })

    override func setUp() async throws {
        mac = FakeMac(name: "Mac mini")
        for _ in 0 ..< 20 {
            port = UInt16.random(in: 49_152 ... 65_000)
            listener = CartoucheCableListener(port: port)
            if await listener.start() { return }
        }
        XCTFail("no port to listen on")
    }

    override func tearDown() async throws {
        mac.unplug()
        mac.stop()
        listener.stop()
        let macID = mac.macID
        await eventually("unlinked") { !CartoucheCableLinks.shared.isLinked(macID) }
    }

    private func eventually(_ what: String, within seconds: TimeInterval = 5, _ condition: @escaping () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > end {
                XCTFail("never: \(what)")
                return
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    private func settings() -> CartoucheStorageSettings {
        CartoucheStorageSettings(defaults: UserDefaults(suiteName: "MacRelayTests." + UUID().uuidString)!)
    }

    /// The iPhone plugged in, and paired through the cable.
    private func pluggedAndPaired() async throws -> (server: CartoucheStorageServer, secret: String) {
        try await mac.plug(into: port)
        let macID = mac.macID
        await eventually("linked through the cable") { CartoucheCableLinks.shared.isLinked(macID) }
        let nearby = CartoucheMacBrowser.merged(bonjour: [], cable: CartoucheCableLinks.shared.macs).first { $0.macID == macID }
            ?? CartoucheNearbyMac(name: mac.name, macID: macID, endpoint: nil, cabled: true)
        return try await CartoucheMacStorage.pair(CartoucheStorageServer(kind: .mac, name: ""), with: nearby, deviceName: "iPhone de test") { _ in }
    }

    private func relayed(_ server: CartoucheStorageServer, through paired: (server: CartoucheStorageServer, secret: String)) async
        -> CartoucheMacStorage.Relayed? {
        await CartoucheMacStorage.relayed(path, on: server, through: [paired], settings: settings(), cable: .shared)
    }

    func testAGameOfTheNASComesThroughTheMacOnItsEthernet() async throws {
        let paired = try await pluggedAndPaired()
        mac.passOn([nas.id: [path: bytes]], ethernet: true)
        guard let relayed = await relayed(nas, through: paired) else {
            return XCTFail("the Mac did not pass the game on")
        }
        XCTAssertEqual(relayed.mac, "Mac mini")
        XCTAssertEqual(relayed.source.size, UInt64(bytes.count))
        var read = Data()
        while read.count < bytes.count {
            let piece = try await relayed.source.read(at: UInt64(read.count), count: 700_000)
            XCTAssertFalse(piece.isEmpty)
            read.append(piece)
        }
        XCTAssertEqual(read, bytes, "the NAS's bytes, as they are")
        XCTAssertGreaterThan(mac.relayReads, 0, "read through the Mac")
        await relayed.close()
    }

    func testAMacOnItsWiFiPassesNothingOnAndTheIPhoneReadsTheNASItself() async throws {
        let paired = try await pluggedAndPaired()
        mac.passOn([nas.id: [path: bytes]], ethernet: false)
        let relayed = await relayed(nas, through: paired)
        XCTAssertNil(relayed, "a Mac on its Wi-Fi: the game would cross the Wi-Fi all the same")
        XCTAssertEqual(mac.relayRequests, 1, "asked once, and it refused")
        XCTAssertEqual(mac.relayReads, 0)
    }

    func testUnpluggedNothingGoesThroughTheMac() async throws {
        let paired = try await pluggedAndPaired()
        mac.passOn([nas.id: [path: bytes]], ethernet: true)
        try await mac.start()
        mac.unplug()
        let macID = mac.macID
        await eventually("unlinked") { !CartoucheCableLinks.shared.isLinked(macID) }
        let before = mac.connectionsThroughCable
        let relayed = await relayed(nas, through: paired)
        XCTAssertNil(relayed, "through the cable alone")
        XCTAssertEqual(mac.relayRequests, 0)
        XCTAssertEqual(mac.connectionsThroughCable, before)
    }

    func testAMacTooOldIsNeverAsked() async throws {
        // Its info says nothing of it: a Cartouche for Mac 0.8.0 ends the
        // session on a request it does not know.
        let paired = try await pluggedAndPaired()
        let relayed = await relayed(nas, through: paired)
        XCTAssertNil(relayed)
        XCTAssertEqual(mac.relayRequests, 0, "never asked")
    }

    func testABucketOrADriveIsReadByTheIPhoneItself() async throws {
        let paired = try await pluggedAndPaired()
        let bucket = CartoucheStorageServer(kind: .s3, name: "Bucket")
        let drive = CartoucheStorageServer(kind: .drive, name: "Drive")
        mac.passOn([bucket.id: [path: bytes], drive.id: [path: bytes]], ethernet: true)
        let fromBucket = await relayed(bucket, through: paired)
        let fromDrive = await relayed(drive, through: paired)
        XCTAssertNil(fromBucket)
        XCTAssertNil(fromDrive)
        XCTAssertEqual(mac.relayRequests, 0, "the internet brings them as fast either way")
    }

    func testAFileTheMacDoesNotFindIsReadOnTheNAS() async throws {
        let paired = try await pluggedAndPaired()
        mac.passOn([nas.id: [:]], ethernet: true)
        let relayed = await relayed(nas, through: paired)
        XCTAssertNil(relayed)
        XCTAssertEqual(mac.relayRequests, 1)
    }

    // MARK: An install, the iPhone plugged in once its game comes

    /// Opens a game on Samba as an install does, over and over if need be:
    /// the Mac paired and unplugged, which reads that NAS on its ETHERNET or
    /// its Wi-Fi.
    private func gameOnTheNAS(ethernet: Bool) async throws
        -> (nas: CartoucheStorageServer, bytes: Data, open: () async throws -> InstallReading) {
        guard let servers = StorageServers.shared else {
            throw XCTSkip("no server: see launcher/StorageTests/README.md")
        }
        let account = servers.smb.account
        let nas = CartoucheStorageServer(kind: .smb, name: "NAS", host: account.host, port: account.port, username: account.user,
                                         share: servers.smb.share)
        let bytes = try Data(contentsOf: URL(fileURLWithPath: StorageFixtures.load(servers).small.ipa))
        let path = servers.games + "/" + servers.smallName
        let paired = try await pluggedAndPaired()
        mac.unplug()
        let macID = mac.macID
        await eventually("unlinked") { !CartoucheCableLinks.shared.isLinked(macID) }
        mac.passOn([nas.id: [path: bytes]], ethernet: ethernet)
        let settings = settings()
        settings.save(paired.server, secret: paired.secret)
        settings.save(nas, secret: account.password)
        // Cartouche has been open for a while: an install waits for no Mac.
        CartoucheCableLinks.shared.expect(within: 0)
        return (nas, bytes, { try await InstallReading.open(path, holding: bytes, on: nas, settings: settings) })
    }

    private func passedOnBy(_ nas: CartoucheStorageServer) async -> String? {
        await MainActor.run { CartoucheMacStorage.relays[nas.id] }
    }

    /// The iPhone plugged into the Mac as a game of the NAS comes on its
    /// Wi-Fi: the rest comes through the Mac's Ethernet and the cable; and
    /// from the NAS again once unplugged.
    func testAGameReadOnTheNASGoesOnThroughTheMacOncePluggedIn() async throws {
        let (nas, bytes, open) = try await gameOnTheNAS(ethernet: true)
        let install = try await open()
        try await install.read(0, 1 << 20)
        var by = await passedOnBy(nas)
        XCTAssertNil(by)
        XCTAssertEqual(mac.relayReads, 0)

        try await mac.plug(into: port)
        try await install.readUntilItMoves(1 << 20, 1 << 20)
        XCTAssertEqual(install.ways, [.init(moved: true)])
        by = await passedOnBy(nas)
        XCTAssertEqual(by, "Mac mini", "the install's screen says through which Mac")
        var at = 2 << 20
        while at < bytes.count - (10 << 20) {
            try await install.read(at, 4 << 20)
            at += 4 << 20
        }
        XCTAssertGreaterThan(mac.relayReads, 1)
        XCTAssertEqual(install.retries, [])

        mac.unplug()
        try await install.read(bytes.count - (1 << 20), 1 << 20)
        XCTAssertEqual(install.retries, [1])
        by = await passedOnBy(nas)
        XCTAssertNil(by, "read on the NAS itself again")
        await install.file.close()
    }

    /// A Mac on its Wi-Fi brings nothing: asked once at each of its links,
    /// and the game goes on coming from the NAS.
    func testAMacOnItsWiFiLeavesTheGameWhereItComes() async throws {
        let (nas, _, open) = try await gameOnTheNAS(ethernet: false)
        let install = try await open()
        try await install.read(0, 1 << 20)
        try await mac.plug(into: port)
        let mac = self.mac!
        await eventually("asked") { mac.relayRequests == 1 }
        await eventually("its session over") { mac.sessions(cable: true) == 0 }
        try await install.read(20 << 20, 4 << 20)
        XCTAssertEqual(install.ways, [])
        XCTAssertEqual(install.retries, [])
        XCTAssertEqual(mac.relayRequests, 1)
        let by = await passedOnBy(nas)
        XCTAssertNil(by)
        await install.file.close()

        // The next game, the iPhone plugged in still: asked as it opens, and
        // not again for the same link.
        let next = try await open()
        XCTAssertEqual(mac.relayRequests, 2)
        try await Task.sleep(nanoseconds: 300_000_000)
        try await next.read(20 << 20, 4 << 20)
        XCTAssertEqual(mac.relayRequests, 2)
        XCTAssertEqual(next.ways, [])
        await next.file.close()
    }
}
