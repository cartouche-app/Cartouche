//
//  CartoucheBridgeTests.swift
//  CartoucheCoreTests
//
//  The bridge between Cartouche and Cartouche Builder
//  (Sources/CartoucheBridge.swift), over a connection in memory: pairing
//  with the code both sides show, the iPhone known on the Mac before it
//  hears it is accepted, a session with the paired key, the messages it
//  carries, and what a device in between, or one that never paired, gets.
//

import CryptoKit
import Foundation
import XCTest
@testable import CartoucheCore

/// One end of a connection in memory; frames go to the other end.
final class MemoryTransport: CartoucheBridgeTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var frames: [Data] = []
    private var waiting: CheckedContinuation<Data, Error>?
    private var closed = false
    weak var other: MemoryTransport?
    /// What the other end receives instead of what is sent, for a device in between.
    var tamper: ((Data) -> Data)?

    static func pair() -> (MemoryTransport, MemoryTransport) {
        let a = MemoryTransport(), b = MemoryTransport()
        a.other = b
        b.other = a
        return (a, b)
    }

    func sendFrame(_ data: Data) async throws {
        guard let other else { throw CartoucheBridgeError(.closed) }
        other.deliver(tamper?(data) ?? data)
    }

    private func deliver(_ data: Data) {
        lock.lock()
        if let waiting {
            self.waiting = nil
            lock.unlock()
            waiting.resume(returning: data)
        } else {
            frames.append(data)
            lock.unlock()
        }
    }

    func receiveFrame() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            if !frames.isEmpty {
                let frame = frames.removeFirst()
                lock.unlock()
                continuation.resume(returning: frame)
            } else if closed {
                lock.unlock()
                continuation.resume(throwing: CartoucheBridgeError(.closed))
            } else {
                waiting = continuation
                lock.unlock()
            }
        }
    }

    /// The frames that arrived and wait to be received.
    var queued: Int {
        lock.lock()
        defer { lock.unlock() }
        return frames.count
    }

    func close() {
        lock.lock()
        closed = true
        let waiting = self.waiting
        self.waiting = nil
        lock.unlock()
        waiting?.resume(throwing: CartoucheBridgeError(.closed))
        other?.closeFromOther()
    }

    private func closeFromOther() {
        lock.lock()
        let waiting = self.waiting
        self.waiting = nil
        closed = true
        lock.unlock()
        waiting?.resume(throwing: CartoucheBridgeError(.closed))
    }
}

final class CartoucheBridgeTests: XCTestCase {
    let mac = UUID().uuidString
    let device = UUID().uuidString

    /// For a Mac that pairs nothing: it keeps no device.
    static func keepsNothing(_ device: String, _ name: String, _ key: Data) async {
        XCTFail("kept \(device) without a pairing")
    }

    /// Pairs DEVICE with the Mac, the player answering ALLOW: the iPhone's
    /// result, the Mac's, the codes each showed, and what the Mac kept.
    func pairing(allow: Bool) async throws -> (phone: Result<(key: Data, mac: String, name: String), Error>, mac: CartoucheBridgeHandshake.Opening,
                                               shown: [String], kept: KeptDevices) {
        let (phone, macSide) = MemoryTransport.pair()
        let codes = CodeBox()
        let kept = KeptDevices()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Ad's Mac", keyOf: { _ in nil }, allow: { name, code in
            XCTAssertEqual(name, "Ad's iPhone")
            codes.add(code)
            return allow
        }, keep: { device, name, key in
            kept.keep(key, of: device, name: name)
        })
        let result: Result<(key: Data, mac: String, name: String), Error>
        do {
            result = .success(try await CartoucheBridgeHandshake.pair(phone, device: device, name: "Ad's iPhone") { codes.add($0) })
        } catch {
            result = .failure(error)
        }
        return (result, try await opening, codes.all, kept)
    }

    func testPairingThenASession() async throws {
        let paired = try await pairing(allow: true)
        let phone = try paired.phone.get()
        guard case let .paired(device, name) = paired.mac else { return XCTFail("not paired: \(paired.mac)") }
        XCTAssertEqual(device, self.device)
        XCTAssertEqual(name, "Ad's iPhone")
        XCTAssertEqual(paired.kept.all, [self.device])
        XCTAssertEqual(paired.kept.name(of: self.device), "Ad's iPhone")
        let key = try XCTUnwrap(paired.kept.key(of: self.device))
        XCTAssertEqual(key, phone.key)
        XCTAssertEqual(phone.mac, mac)
        XCTAssertEqual(phone.name, "Ad's Mac")
        XCTAssertEqual(paired.shown.count, 2)
        XCTAssertEqual(paired.shown[0], paired.shown[1])
        XCTAssertEqual(paired.shown[0].count, 6)
        XCTAssertEqual(CartoucheBridge.spaced("482913"), "482 913")

        // A session with that key, and a request and its answer.
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Ad's Mac", keyOf: { $0 == self.device ? key : nil },
                                                            allow: nil, keep: Self.keepsNothing)
        let client = try await CartoucheBridgeHandshake.client(phoneSide, device: self.device, key: phone.key, mac: mac)
        guard case let .session(server) = try await opening else { return XCTFail("no session") }
        XCTAssertEqual(server.peer, self.device)
        let body = Data((0..<100_000).map { UInt8($0 % 251) })
        let answering = Task { () throws -> (CartoucheBridgeRequest, Data) in
            let (request, data) = try await server.receive(CartoucheBridgeRequest.self)
            var response = CartoucheBridgeResponse()
            response.size = 123
            try await server.send(response, body: body)
            return (request, data)
        }
        try await client.send(CartoucheBridgeRequest(.read, path: "Games/Game.ipa", offset: 8, count: 100_000))
        let (response, data) = try await client.receive(CartoucheBridgeResponse.self)
        let (request, sent) = try await answering.value
        XCTAssertEqual(request, CartoucheBridgeRequest(.read, path: "Games/Game.ipa", offset: 8, count: 100_000))
        XCTAssertTrue(sent.isEmpty)
        XCTAssertEqual(response.size, 123)
        XCTAssertEqual(data, body)
    }

    func testRefusedOnTheMac() async throws {
        let paired = try await pairing(allow: false)
        XCTAssertThrowsError(try paired.phone.get()) { error in
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .refused)
        }
        guard case .refused = paired.mac else { return XCTFail("paired anyway") }
        XCTAssertEqual(paired.kept.all, [], "nothing kept")
    }

    func testTheMacKnowsTheIPhoneBeforeItSaysItIsAccepted() async throws {
        // Cartouche signs in as soon as it reads that the Mac accepted it,
        // to take the Mac's folders: by then the Mac knows it, even a Mac
        // slow to write the pairing down.
        let (phone, macSide) = MemoryTransport.pair()
        let kept = KeptDevices()
        let known = CodeBox()
        macSide.tamper = { frame in
            if let answer = try? JSONDecoder().decode(CartoucheBridgePaired.self, from: frame), answer.accepted {
                known.add(kept.key(of: self.device) == nil ? "unknown" : "known")
            }
            return frame
        }
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Ad's Mac", keyOf: { kept.key(of: $0) },
                                                            allow: { _, _ in true }, keep: { device, name, key in
            try? await Task.sleep(nanoseconds: 300_000_000)
            kept.keep(key, of: device, name: name)
        })
        let paired = try await CartoucheBridgeHandshake.pair(phone, device: device, name: "Ad's iPhone") { _ in }
        XCTAssertEqual(known.all, ["known"], "the Mac knew the iPhone when it said it was accepted")
        XCTAssertEqual(kept.key(of: device), paired.key)

        // Its first session, at once, whatever the Mac's side of the
        // pairing still does.
        let (phoneSide, macSession) = MemoryTransport.pair()
        async let session = CartoucheBridgeHandshake.server(macSession, mac: mac, name: "Ad's Mac", keyOf: { kept.key(of: $0) },
                                                            allow: nil, keep: Self.keepsNothing)
        let channel = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: paired.key, mac: paired.mac)
        guard case let .session(server) = try await session else { return XCTFail("no session") }
        XCTAssertEqual(server.peer, device)
        channel.close()
        guard case .paired = try await opening else { return XCTFail("not paired") }
    }

    func testAnUnpairedDeviceGetsNoSession() async throws {
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in nil }, allow: nil, keep: Self.keepsNothing)
        do {
            _ = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: Data(repeating: 1, count: 32), mac: nil)
            XCTFail("a session without pairing")
        } catch {
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .notPaired)
        }
        guard case .refused = try await opening else { return XCTFail("a session without pairing") }
    }

    func testAnotherKeyGetsNoSession() async throws {
        let (phoneSide, macSide) = MemoryTransport.pair()
        let stored = Data(repeating: 7, count: 32)
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in stored }, allow: nil, keep: Self.keepsNothing)
        do {
            _ = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: Data(repeating: 8, count: 32), mac: mac)
            XCTFail("a session with another key")
        } catch {
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .notPaired)
        }
        macSide.close()
        _ = try? await opening
    }

    func testTheWrongMacIsRefused() async throws {
        let (phoneSide, macSide) = MemoryTransport.pair()
        let key = Data(repeating: 3, count: 32)
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: "another", name: "Other Mac", keyOf: { _ in key }, allow: nil, keep: Self.keepsNothing)
        do {
            _ = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: key, mac: mac)
            XCTFail("another Mac")
        } catch {
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .notMac)
        }
        phoneSide.close()
        _ = try? await opening
    }

    func testAnotherMacThatDoesNotKnowThisIPhoneSaysItIsAnotherMac() async throws {
        // At the address the paired Mac had: the iPhone looks for its Mac
        // on the network instead of asking to pair again.
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: "another", name: "Other Mac", keyOf: { _ in nil }, allow: nil, keep: Self.keepsNothing)
        do {
            _ = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: Data(repeating: 3, count: 32), mac: mac)
            XCTFail("another Mac")
        } catch {
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .notMac)
        }
        guard case .refused = try await opening else { return XCTFail("a session on another Mac") }
    }

    func testAFrameChangedOnTheWayIsRefused() async throws {
        let key = Data(repeating: 5, count: 32)
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in key }, allow: nil, keep: Self.keepsNothing)
        let client = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: key, mac: mac)
        guard case let .session(server) = try await opening else { return XCTFail("no session") }
        phoneSide.tamper = { frame in
            var changed = frame
            changed[changed.startIndex + 5] ^= 0x01
            return changed
        }
        try await client.send(CartoucheBridgeRequest(.info))
        do {
            _ = try await server.receive(CartoucheBridgeRequest.self)
            XCTFail("a changed frame was read")
        } catch {
            XCTAssertEqual((error as? CartoucheBridgeError)?.kind, .protocolError)
        }
    }

    func testADeviceInBetweenMakesTheCodesDiffer() async throws {
        // Each side pairs with the device in between: it cannot choose its
        // halves to make the two codes the same.
        let (phone, middleToPhone) = MemoryTransport.pair()
        let (middleToMac, macSide) = MemoryTransport.pair()
        let codes = CodeBox()
        async let macOpening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in nil }, allow: { _, code in
            codes.add("mac:" + code)
            return false
        }, keep: Self.keepsNothing)
        async let middleWithPhone = CartoucheBridgeHandshake.server(middleToPhone, mac: mac, name: "Mac", keyOf: { _ in nil },
                                                                    allow: { _, _ in false }, keep: Self.keepsNothing)
        async let middleWithMac = try? CartoucheBridgeHandshake.pair(middleToMac, device: device, name: "iPhone") { _ in }
        _ = try? await CartoucheBridgeHandshake.pair(phone, device: device, name: "iPhone") { codes.add("phone:" + $0) }
        _ = try? await macOpening
        _ = try? await middleWithPhone
        _ = await middleWithMac
        let shown = codes.all
        let phoneCode = shown.first { $0.hasPrefix("phone:") }?.dropFirst(6)
        let macCode = shown.first { $0.hasPrefix("mac:") }?.dropFirst(4)
        XCTAssertNotNil(phoneCode)
        XCTAssertNotNil(macCode)
        XCTAssertNotEqual(phoneCode, macCode)
    }

    func testAnErrorLetsTheRequestsWaitingThroughOneAtATime() async throws {
        let key = Data(repeating: 7, count: 32)
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in key }, allow: nil, keep: Self.keepsNothing)
        let channel = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: key, mac: mac)
        guard case let .session(server) = try await opening else { return XCTFail("no session") }
        let client = CartoucheBridgeClient(channel: channel, address: nil)
        // The Mac answers each request after a while, the first one it gets
        // with an error, and notes a request that came before it answered
        // the one before it: two requests at once on the session.
        let overlaps = CodeBox()
        let serving = Task { () throws -> Void in
            for index in 0..<3 {
                let (request, _) = try await server.receive(CartoucheBridgeRequest.self)
                try await Task.sleep(nanoseconds: 150_000_000)
                let path = request.path ?? ""
                if macSide.queued > 0 {
                    overlaps.add(path)
                    return
                }
                var response = index == 0 ? CartoucheBridgeResponse.failure(.notFound, path) : CartoucheBridgeResponse()
                response.name = path
                try await server.send(response)
            }
        }
        let paths = ["Games/A.ipa", "Games/B.ipa", "Games/C.ipa"]
        let calls = paths.map { path in
            Task { () -> String? in try? await client.stat(path).name }
        }
        try await serving.value
        guard overlaps.all.isEmpty else {
            phoneSide.close()
            return XCTFail("two requests at once after an error: \(overlaps.all)")
        }
        var answers: [String?] = []
        for call in calls {
            answers.append(await call.value)
        }
        XCTAssertEqual(answers.filter { $0 == nil }.count, 1, "the one the Mac refused")
        for (path, answer) in zip(paths, answers) where answer != nil {
            XCTAssertEqual(answer, path, "each answer to its own request")
        }
    }

    // MARK: A Mac that stops answering

    /// A session with a Mac, its end of it, which answers what the test has
    /// it answer, and a client that waits PATIENCE seconds for each answer.
    private func session(patience: TimeInterval) async throws
        -> (client: CartoucheBridgeClient, mac: CartoucheBridgeSecureChannel, transport: MemoryTransport) {
        let key = Data(repeating: 7, count: 32)
        let (phoneSide, macSide) = MemoryTransport.pair()
        async let opening = CartoucheBridgeHandshake.server(macSide, mac: mac, name: "Mac", keyOf: { _ in key }, allow: nil, keep: Self.keepsNothing)
        let channel = try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: key, mac: mac)
        guard case let .session(server) = try await opening else { throw CartoucheBridgeError(.refused) }
        return (CartoucheBridgeClient(channel: channel, address: nil, patience: { _, _ in patience }), server, phoneSide)
    }

    /// Why WORK failed, for a test that waits for it.
    private static func failure<T>(_ work: () async throws -> T) async -> CartoucheBridgeError.Kind? {
        do {
            _ = try await work()
            return nil
        } catch {
            return (error as? CartoucheBridgeError)?.kind
        }
    }

    /// The copies of a game's saves, which its start waits for, asked of a
    /// Mac gone without closing the connection, or waiting itself for a NAS
    /// that no longer answers: the start waited as long, up to a quarter of
    /// an hour.
    func testAMacThatStopsAnsweringIsGivenUp() async throws {
        let (client, server, transport) = try await session(patience: 0.3)
        let ended = expectation(description: "the requests ended")
        ended.expectedFulfillmentCount = 3
        let asked = (0..<3).map { index in
            Task { () -> CartoucheBridgeError.Kind? in
                defer { ended.fulfill() }
                return await Self.failure { try await client.list("Saves/Game \(index)") }
            }
        }
        await fulfillment(of: [ended], timeout: 10)
        // Without the limit, what ends the requests, for the test to fail
        // rather than wait for good.
        transport.close()
        var kinds: [CartoucheBridgeError.Kind?] = []
        for ask in asked { kinds.append(await ask.value) }
        XCTAssertEqual(kinds.filter { $0 == .timeout }.count, 1, "the request the Mac left without an answer")
        XCTAssertEqual(kinds.filter { $0 == .closed }.count, 2, "those behind it do not wait as long again, each in its turn")
        let next = await Self.failure { try await client.info() }
        XCTAssertEqual(next, .closed, "nor does the next one")
        withExtendedLifetime(server) {}
    }

    func testAnAnswerThatComesInTimeIsWaitedFor() async throws {
        let (client, server, transport) = try await session(patience: 5)
        let answering = Task {
            let (request, _) = try await server.receive(CartoucheBridgeRequest.self)
            try await Task.sleep(nanoseconds: 400_000_000)
            var response = CartoucheBridgeResponse()
            response.name = request.path
            try await server.send(response)
        }
        let answer = try await client.stat("Games/A.ipa")
        XCTAssertEqual(answer.name, "Games/A.ipa")
        try await answering.value
        transport.close()
    }

    /// macOS takes connections for an app that hangs: the Mac then answers
    /// nothing to the iPhone's first word.
    func testAMacWhoseAppHangsOpensNoSession() async throws {
        let (phoneSide, macSide) = MemoryTransport.pair()
        let device = self.device, mac = self.mac
        let ended = expectation(description: "the opening ended")
        let opening = Task { () -> CartoucheBridgeError.Kind? in
            defer { ended.fulfill() }
            return await Self.failure {
                try await CartoucheBridgeHandshake.client(phoneSide, device: device, key: Data(repeating: 7, count: 32), mac: mac, patience: 0.3)
            }
        }
        await fulfillment(of: [ended], timeout: 10)
        phoneSide.close()
        let kind = await opening.value
        XCTAssertEqual(kind, .timeout)
        withExtendedLifetime(macSide) {}
    }

    func testHowLongEachRequestWaits() {
        typealias Operation = CartoucheBridgeRequest.Operation
        // What a game's start, the games and the builds ask: a minute, as a
        // NAS has (CartoucheSMB.patience).
        for op in [Operation.info, .list, .stat, .create, .write, .cancel, .makeFolder, .free, .canWrite, .builds, .build, .stop, .connections] {
            XCTAssertEqual(CartoucheBridge.patience(for: CartoucheBridgeRequest(op)), 60, op.rawValue)
        }
        // More where the Mac itself waits for something else: a NAS it reads
        // for the iPhone, or iCloud Drive, for a copy of saves, and longer
        // for a whole game.
        XCTAssertGreaterThan(CartoucheBridge.patience(for: CartoucheBridgeRequest(.relayRead)), 60)
        XCTAssertEqual(CartoucheBridge.patience(for: CartoucheBridgeRequest(.read, path: "Saves/A/2026-12-27T14-00-00Z.zip")), 330)
        XCTAssertEqual(CartoucheBridge.patience(for: CartoucheBridgeRequest(.read, path: "Games/A.ipa")), 900)
        // A slow network is not a silent Mac: 4 MB at 64 KB a second, each
        // way.
        XCTAssertEqual(CartoucheBridge.patience(for: CartoucheBridgeRequest(.read, path: "Saves/A.zip", count: 4 << 20)), 330 + 64)
        XCTAssertEqual(CartoucheBridge.patience(for: CartoucheBridgeRequest(.write), sending: 4 << 20), 60 + 64)
    }

    // MARK: Messages

    func testPaths() {
        XCTAssertEqual(CartoucheBridgePath.parts("Games/Mario Kart World [0400C3F00006E000].ipa"), ["Games", "Mario Kart World [0400C3F00006E000].ipa"])
        XCTAssertEqual(CartoucheBridgePath.parts(""), [])
        XCTAssertNil(CartoucheBridgePath.parts("Games/../../etc/passwd"))
        XCTAssertNil(CartoucheBridgePath.parts("Saves/./x"))
    }

    func testMessages() throws {
        let data = try CartoucheBridgeMessage.encode(CartoucheBridgeRequest(.list, path: "Saves"), body: Data([1, 2, 3]))
        let (request, body) = try CartoucheBridgeMessage.decode(CartoucheBridgeRequest.self, from: data)
        XCTAssertEqual(request.op, .list)
        XCTAssertEqual(request.path, "Saves")
        XCTAssertEqual(body, Data([1, 2, 3]))
        XCTAssertThrowsError(try CartoucheBridgeMessage.decode(CartoucheBridgeRequest.self, from: Data([0, 0, 1, 0])))
    }

    func testInfoTellsTheMacThisIPhonesModelAndNothingElse() throws {
        // Cartouche Builder builds the games of an iPhone whose GPU reads no
        // BC from nxnative-nobc, a separate fork (cartouche_builder/build_for.py),
        // and makes a game's pipeline archive for its GPU and its iOS
        // (cartouche_builder/pipelines.py, decision 174).
        let asked = CartoucheBridgeRequest(.info, device: CartoucheBridgeDevice(model: "iPhone15,4", readsBC: false, gpu: "applegpu_g15p", iOS: 27))
        let data = try CartoucheBridgeMessage.encode(asked, body: Data())
        let (request, _) = try CartoucheBridgeMessage.decode(CartoucheBridgeRequest.self, from: data)
        XCTAssertEqual(request.device, CartoucheBridgeDevice(model: "iPhone15,4", readsBC: false, gpu: "applegpu_g15p", iOS: 27))
        let told = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(asked)) as? [String: Any])
        let device = try XCTUnwrap(told["device"] as? [String: Any])
        XCTAssertEqual(Set(device.keys), ["model", "readsBC", "gpu", "iOS"])
        XCTAssertEqual(device["gpu"] as? String, "applegpu_g15p")
        XCTAssertEqual(device["iOS"] as? Int, 27)
        // A name Metal does not give is not sent; an older Cartouche sent
        // neither, which a Mac reads as before.
        let odd = CartoucheBridgeDevice(model: "iPhone18,1", readsBC: true, gpu: "Apple A19 Pro GPU", iOS: 0)
        XCTAssertNil(odd.gpu)
        XCTAssertNil(odd.iOS)
        let older = try JSONDecoder().decode(CartoucheBridgeDevice.self, from: Data(#"{"model":"iPhone15,4","readsBC":false}"#.utf8))
        XCTAssertEqual(older, CartoucheBridgeDevice(model: "iPhone15,4", readsBC: false))
        let olderJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(older)) as? [String: Any])
        XCTAssertEqual(Set(olderJSON.keys), ["model", "readsBC"])
        for name in ["applegpu_g18p", "g19p", "applegpu_g14s", "applegpu_g17g"] {
            XCTAssertTrue(CartoucheBridgeDevice.isGPUArchitecture(name), name)
        }
        for name in ["", "applegpu_", "Apple M2 Max", "applegpu_g18p,g19p", "none", "../g18p", "applegpu_g18p\n"] {
            XCTAssertFalse(CartoucheBridgeDevice.isGPUArchitecture(name), name)
        }
        // Without it, as on the Mac or from an older Cartouche, nothing.
        let plain = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(CartoucheBridgeRequest(.info))) as? [String: Any])
        XCTAssertNil(plain["device"])
    }

    func testInfoTellsTheMacsAddressesInTheTailnet() throws {
        // With Tailscale on the Mac, its Cartouche Builder tells them; the
        // iPhone tries them away from home (CartoucheStorageMac.swift).
        var told = CartoucheBridgeResponse()
        told.name = "MacBook Air"
        told.tailscale = ["100.101.102.103", "fd7a:115c:a1e0::1"]
        let data = try CartoucheBridgeMessage.encode(told, body: Data())
        let (info, _) = try CartoucheBridgeMessage.decode(CartoucheBridgeResponse.self, from: data)
        XCTAssertEqual(info.tailscale, ["100.101.102.103", "fd7a:115c:a1e0::1"])

        // A Cartouche Builder older than this one says nothing of them.
        var older = CartoucheBridgeResponse()
        older.name = "MacBook Air"
        let (before, _) = try CartoucheBridgeMessage.decode(CartoucheBridgeResponse.self,
                                                            from: try CartoucheBridgeMessage.encode(older, body: Data()))
        XCTAssertNil(before.tailscale)
        XCTAssertEqual(before.name, "MacBook Air")
    }

    /// The causes the measurements give the bridge's errors
    /// (CartoucheFailure.bridgeCauses) are those of kinds it has, as their
    /// domain carries them, "CartoucheBridge.timeout": a kind renamed here
    /// would leave its errors "other" again.
    func testTheMeasurementsKnowTheBridgesKinds() {
        for kind in CartoucheFailure.bridgeCauses.keys {
            XCTAssertNotNil(CartoucheBridgeError.Kind(rawValue: kind), kind)
        }
        for kind in [CartoucheBridgeError.Kind.timeout, .closed] {
            let error = NSError(domain: CartoucheFailure.bridgeDomain + kind.rawValue, code: 0)
            XCTAssertEqual(CartoucheFailure.of(error).cause, .network, kind.rawValue)
        }
    }
}

/// The devices the Mac kept, from its task.
final class KeptDevices: @unchecked Sendable {
    private let lock = NSLock()
    private var devices: [String: (name: String, key: Data)] = [:]

    func keep(_ key: Data, of device: String, name: String) {
        lock.lock()
        devices[device] = (name, key)
        lock.unlock()
    }

    func key(of device: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return devices[device]?.key
    }

    func name(of device: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return devices[device]?.name
    }

    var all: [String] {
        lock.lock()
        defer { lock.unlock() }
        return devices.keys.sorted()
    }
}

/// The codes the two sides showed, from their tasks.
final class CodeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var codes: [String] = []

    func add(_ code: String) {
        lock.lock()
        codes.append(code)
        lock.unlock()
    }

    var all: [String] {
        lock.lock()
        defer { lock.unlock() }
        return codes
    }
}
