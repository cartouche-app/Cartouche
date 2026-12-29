//
//  CartoucheBridgeCableTests.swift
//  CartoucheCoreTests
//
//  The bridge through the cable (Sources/CartoucheBridgeCable.swift), over
//  connections in memory: a Mac linked once it says which it is, listed
//  until it goes, closed or silent; a session asked with a ticket on the
//  link, the Mac opening another connection for it, and the bridge's own
//  handshake with the paired key on that one; and what gives none, with
//  why: no link, a Mac that does not open it in time, another Mac answering
//  the ticket, a task cancelled, a connection that never says which Mac it
//  is. Then the time a Mac plugged in has to link, just after Cartouche
//  opens or comes back to the front, the links told as Macs make them, for
//  an install that came on the network, and what a report says of the cable.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheBridgeCableTests: XCTestCase {
    let mac = UUID().uuidString
    let device = UUID().uuidString
    let key = Data((0 ..< 32).map { UInt8($0) })

    /// Waits until CONDITION holds, or fails after SECONDS.
    private func eventually(_ what: String, within seconds: TimeInterval = 3, _ condition: @escaping () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while !condition() {
            if Date() > end {
                XCTFail("never: \(what)")
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    /// The Mac's side of a link to LINKS, as Cartouche Builder serves it,
    /// each ticket answered by ANSWER with a new connection of its own,
    /// whose iPhone end LINKS takes as the listener would.
    func link(_ links: CartoucheCableLinks, name: String = "MacBook Air", beat: TimeInterval = CartoucheBridgeCable.beat,
              answer: @escaping @Sendable (String, MemoryTransport) async -> Void) -> (mac: MemoryTransport, served: Task<Void, Never>) {
        let (phone, macSide) = MemoryTransport.pair()
        Task { await links.take(phone) }
        let mac = self.mac
        let served = Task {
            await CartoucheBridgeCable.serveLink(macSide, mac: mac, name: name, beat: beat) { ticket in
                let (phone, macSide) = MemoryTransport.pair()
                Task { await links.take(phone) }
                await answer(ticket, macSide)
            }
        }
        return (macSide, served)
    }

    func testAMacIsLinkedOnceItSaysWhichItIsThenGoesWhenItCloses() async {
        let links = CartoucheCableLinks()
        XCTAssertFalse(links.isLinked(mac))
        let (macSide, served) = link(links) { _, connection in connection.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        XCTAssertEqual(links.macs, [CartoucheCableMac(id: mac, name: "MacBook Air")])
        macSide.close()
        await served.value
        await eventually("gone") { !links.isLinked(self.mac) }
        XCTAssertEqual(links.macs, [])
    }

    func testASessionThroughTheCableOpensTheBridgeWithThePairedKey() async throws {
        let links = CartoucheCableLinks()
        let mac = self.mac, key = self.key, device = self.device
        let (macSide, _) = link(links) { ticket, connection in
            // As the Builder does: the ticket, then the bridge's handshake.
            do {
                try await CartoucheBridgeCable.sayTicket(ticket, on: connection, mac: mac, name: "MacBook Air")
                let opening = try await CartoucheBridgeHandshake.server(connection, mac: mac, name: "MacBook Air",
                                                                         keyOf: { $0 == device ? key : nil }, allow: nil,
                                                                         keep: { _, _, _ in })
                guard case let .session(channel) = opening else { return connection.close() }
                let (request, _) = try await channel.receive(CartoucheBridgeRequest.self)
                var response = CartoucheBridgeResponse()
                response.name = "answered \(request.op.rawValue)"
                try await channel.send(response)
            } catch {
                connection.close()
            }
        }
        defer { macSide.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        let opened = await links.session(with: mac)
        let transport = try XCTUnwrap(opened)
        let channel = try await CartoucheBridgeHandshake.client(transport, device: device, key: key, mac: mac)
        XCTAssertEqual(channel.peer, mac)
        let client = CartoucheBridgeClient(channel: channel, address: nil)
        let info = try await client.info()
        XCTAssertEqual(info.name, "answered info")
    }

    func testEachSessionHasItsOwnConnection() async throws {
        let links = CartoucheCableLinks()
        let opened = CableCounter()
        let mac = self.mac
        let (macSide, _) = link(links) { ticket, connection in
            opened.add()
            try? await CartoucheBridgeCable.sayTicket(ticket, on: connection, mac: mac, name: "MacBook Air")
        }
        defer { macSide.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        async let first = links.session(with: mac)
        async let second = links.session(with: mac)
        let (a, b) = await (first, second)
        let one = try XCTUnwrap(a), two = try XCTUnwrap(b)
        XCTAssertFalse(one === two)
        XCTAssertEqual(opened.value, 2)
    }

    func testNoSessionWithoutALink() async {
        let links = CartoucheCableLinks()
        let started = Date()
        let transport = await links.session(with: mac)
        XCTAssertNil(transport)
        XCTAssertLessThan(Date().timeIntervalSince(started), 0.5, "waited for a Mac that is not linked")
    }

    func testAMacThatDoesNotOpenTheConnectionInTimeGivesNone() async {
        let links = CartoucheCableLinks()
        let (macSide, _) = link(links) { _, _ in }
        defer { macSide.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        let started = Date()
        let transport = await links.session(with: mac, patience: 0.3)
        XCTAssertNil(transport)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
    }

    func testAnotherMacAnsweringTheTicketGivesNone() async {
        let links = CartoucheCableLinks()
        let (macSide, _) = link(links) { ticket, connection in
            try? await CartoucheBridgeCable.sayTicket(ticket, on: connection, mac: UUID().uuidString, name: "Another Mac")
        }
        defer { macSide.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        let transport = await links.session(with: mac, patience: 2)
        XCTAssertNil(transport)
    }

    func testCancellingTheSessionGivesNoneAtOnce() async {
        let links = CartoucheCableLinks()
        let (macSide, _) = link(links) { _, _ in }
        defer { macSide.close() }
        let mac = self.mac
        await eventually("linked") { links.isLinked(self.mac) }
        let asked = Task { await links.session(with: mac, patience: 30) }
        try? await Task.sleep(nanoseconds: 100_000_000)
        let started = Date()
        asked.cancel()
        let transport = await asked.value
        XCTAssertNil(transport)
        XCTAssertLessThan(Date().timeIntervalSince(started), 1)
    }

    func testTheMacBeatsOnTheLinkAndASilentLinkGoes() async throws {
        // Beats: frames with nothing in them, after the Mac said which it is.
        let (phone, macSide) = MemoryTransport.pair()
        let served = Task { await CartoucheBridgeCable.serveLink(macSide, mac: mac, name: "MacBook Air", beat: 0.05) { _ in } }
        let hello = try JSONDecoder().decode(CartoucheBridgeCable.Hello.self, from: try await phone.receiveFrame())
        XCTAssertEqual(hello, CartoucheBridgeCable.Hello(mac: mac, name: "MacBook Air"))
        // A Mac that does not beat leaves the read waiting: closed after a
        // while, it fails rather than waits.
        let watchdog = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            phone.close()
        }
        let beat = try await phone.receiveFrame()
        watchdog.cancel()
        XCTAssertEqual(beat, Data())
        phone.close()
        await served.value

        // A Mac that says which it is, then nothing: gone after the silence.
        let links = CartoucheCableLinks(silence: 0.3)
        let (silentPhone, silentMac) = MemoryTransport.pair()
        Task { await links.take(silentPhone) }
        try await silentMac.sendFrame(JSONEncoder().encode(CartoucheBridgeCable.Hello(mac: mac, name: "MacBook Air")))
        await eventually("linked") { links.isLinked(self.mac) }
        await eventually("gone, silent", within: 3) { !links.isLinked(self.mac) }
    }

    func testAConnectionThatNeverSaysWhichMacItIsIsClosed() async {
        let links = CartoucheCableLinks(helloPatience: 0.2)
        let (phone, macSide) = MemoryTransport.pair()
        let taken = Task { await links.take(phone) }
        do {
            _ = try await macSide.receiveFrame()
            XCTFail("the iPhone sent something")
        } catch {
            // Closed by the iPhone.
        }
        await taken.value
        XCTAssertEqual(links.macs, [])
    }

    /// The time a connection has to say which Mac it comes from ends as the
    /// Mac says it, and must not close the connection then: closed there, a
    /// link just made was dropped, and a game whose connection it was came
    /// on the network, the cable in. It took two threads to meet, on a busy
    /// iPhone above all: hence busy threads, and one Mac after the other.
    func testAMacThatSaidWhichItIsIsNotHungUpOn() async throws {
        let links = CartoucheCableLinks()
        let hello = try JSONEncoder().encode(CartoucheBridgeCable.Hello(mac: mac, name: "MacBook Air"))
        let busy = (0 ..< 2 * ProcessInfo.processInfo.activeProcessorCount).map { _ in
            Thread { while !Thread.current.isCancelled {} }
        }
        for thread in busy { thread.start() }
        defer { for thread in busy { thread.cancel() } }
        let end = Date().addingTimeInterval(60)
        for count in 1 ... 1500 {
            let (phone, macSide) = MemoryTransport.pair()
            let gone = CableCounter()
            Task {
                await links.take(phone)
                gone.add()
            }
            try await macSide.sendFrame(hello)
            while links.linksMade < count, gone.value == 0, Date() < end { try? await Task.sleep(nanoseconds: 100_000) }
            macSide.close()
            guard links.linksMade == count else {
                return XCTFail("the iPhone dropped the link of Mac \(count) as it made it")
            }
        }
    }

    /// Why ask gives no connection to the Mac MAC_ID; nil when it gives one.
    private func miss(_ links: CartoucheCableLinks, _ macID: String, patience: TimeInterval = 0.3) async -> CartoucheCableMiss? {
        switch await links.ask(macID, patience: patience) {
        case .success: return nil
        case let .failure(miss): return miss
        }
    }

    /// Each way a session has not to go through the cable is told apart: a
    /// game that came on the Wi-Fi with the cable in said nothing of it.
    func testNoSessionSaysWhy() async {
        let links = CartoucheCableLinks()
        var said = await miss(links, mac)
        XCTAssertEqual(said, .notLinked, "the listener said nothing yet")
        links.listening(false)
        said = await miss(links, mac)
        XCTAssertEqual(said, .notListening)
        links.listening(true)
        said = await miss(links, mac)
        XCTAssertEqual(said, .notLinked)

        let mac = self.mac
        let answers = CableCounter()
        let (macSide, _) = link(links) { ticket, connection in
            // The first ticket alone gets no connection.
            answers.add()
            if answers.value > 1 { try? await CartoucheBridgeCable.sayTicket(ticket, on: connection, mac: mac, name: "MacBook Air") }
        }
        await eventually("linked") { links.isLinked(self.mac) }
        said = await miss(links, mac)
        XCTAssertEqual(said, .noAnswer)
        said = await miss(links, mac, patience: 2)
        XCTAssertNil(said, "through the cable")
        said = await miss(links, UUID().uuidString)
        XCTAssertEqual(said, .notLinked, "another Mac than the one linked")

        macSide.close()
        await eventually("gone") { !links.isLinked(self.mac) }
        said = await miss(links, mac)
        XCTAssertEqual(said, .linkLost)
    }

    /// An install started as Cartouche opens, or just as it comes back to
    /// the front, waits for the Mac plugged in, which tries every two
    /// seconds: without it, it asks the cable too early, and the whole game
    /// comes on the Wi-Fi.
    func testAnInstallWaitsForTheMacToLinkJustAfterCartoucheOpens() async {
        let links = CartoucheCableLinks()
        links.expect(within: 5)
        let started = Date()
        let plugged = Task { () -> MemoryTransport in
            try? await Task.sleep(nanoseconds: 300_000_000)
            return self.link(links) { _, connection in connection.close() }.mac
        }
        await links.settle(for: [UUID().uuidString, mac])
        let waited = Date().timeIntervalSince(started)
        XCTAssertTrue(links.isLinked(mac))
        XCTAssertGreaterThan(waited, 0.2)
        XCTAssertLessThan(waited, 3, "it went on waiting once the Mac was linked")
        let macSide = await plugged.value
        macSide.close()
    }

    func testAnInstallWaitsForNoMacOnceItWouldHaveLinked() async {
        let links = CartoucheCableLinks()
        // Cartouche open for a while: nothing to wait for.
        var started = Date()
        await links.settle(for: [mac])
        XCTAssertLessThan(Date().timeIntervalSince(started), 0.2)
        // Just back, with no cable in: no longer than a Mac takes to link.
        links.expect(within: 0.4)
        started = Date()
        await links.settle(for: [mac])
        let waited = Date().timeIntervalSince(started)
        XCTAssertGreaterThan(waited, 0.3)
        XCTAssertLessThan(waited, 2)
        // Nor for a player with no Mac.
        links.expect(within: 5)
        started = Date()
        await links.settle(for: [])
        XCTAssertLessThan(Date().timeIntervalSince(started), 0.2)
    }

    /// An install whose game comes on the network asks the cable again at
    /// each link a Mac makes, the iPhone plugged in meanwhile.
    func testEachLinkAMacMakesIsTold() async throws {
        let links = CartoucheCableLinks()
        let told = CableNumbers()
        let following = Task { for await made in links.followLinks() { told.add(made) } }
        await eventually("told what there is") { told.all == [0] }
        XCTAssertEqual(links.linksMade, 0)

        let (macSide, _) = link(links) { _, connection in connection.close() }
        await eventually("told of the link") { told.all == [0, 1] }
        XCTAssertEqual(links.linksMade, 1)
        XCTAssertTrue(links.isLinked(mac), "linked by the time it is told")
        macSide.close()
        await eventually("gone") { !links.isLinked(self.mac) }
        XCTAssertEqual(told.all, [0, 1], "a link that goes is no way to ask")

        // Plugged in again; and what follows from here on is told as much.
        let (again, _) = link(links) { _, connection in connection.close() }
        defer { again.close() }
        await eventually("told of the next") { told.all == [0, 1, 2] }
        XCTAssertEqual(links.linksMade, 2)
        let since = CableNumbers()
        let late = Task { for await made in links.followLinks() { since.add(made) } }
        await eventually("told what there is") { since.all == [2] }

        // The install over, nothing is told any more, and its task ends.
        following.cancel()
        await following.value
        let (another, _) = link(links) { _, connection in connection.close() }
        defer { another.close() }
        await eventually("told the other") { since.all == [2, 3] }
        XCTAssertEqual(told.all, [0, 1, 2])
        late.cancel()
        await late.value
    }

    /// Busy while Macs link, as an install that opens its game by the cable
    /// is, it is told the last number alone.
    func testOnlyTheLastNumberOfLinksWaits() async {
        let links = CartoucheCableLinks()
        var numbers = links.followLinks().makeAsyncIterator()
        var macs: [MemoryTransport] = []
        for count in 1 ... 3 {
            macs.append(link(links) { _, connection in connection.close() }.mac)
            await eventually("linked, \(count)") { links.linksMade == count }
        }
        let told = await numbers.next()
        XCTAssertEqual(told, 3)
        for mac in macs { mac.close() }
    }

    /// "Cable" of a report, in Cartouche's own words: never the Mac's name
    /// nor its ID.
    func testAReportSaysWhereTheCableStands() async {
        let links = CartoucheCableLinks()
        XCTAssertEqual(links.summary(), "no Mac linked since Cartouche opened, not listening")
        links.listening(true)
        XCTAssertEqual(links.summary(), "no Mac linked since Cartouche opened")
        let (macSide, _) = link(links, name: "MacBook Air de Jeanne") { _, connection in connection.close() }
        await eventually("linked") { links.isLinked(self.mac) }
        XCTAssertEqual(links.summary(), "a Mac linked")
        macSide.close()
        await eventually("gone") { !links.isLinked(self.mac) }
        links.wasCut()
        XCTAssertEqual(links.cuts, 1)
        XCTAssertEqual(links.summary(at: Date().addingTimeInterval(12 * 60 + 5)),
                       "no Mac linked, the last one 12 min ago, listening again after iOS cut it once")
        links.wasCut()
        links.listening(false)
        XCTAssertEqual(links.summary(), "no Mac linked, the last one 0 min ago, not listening, listening again after iOS cut it 2 times")
    }

    func testAConnectionInAnotherVersionIsLeftOut() async throws {
        let links = CartoucheCableLinks()
        let (phone, macSide) = MemoryTransport.pair()
        let left = CableCounter()
        Task {
            await links.take(phone)
            left.add()
        }
        try await macSide.sendFrame(JSONEncoder().encode(CartoucheBridgeCable.Hello(v: 99, mac: mac, name: "MacBook Air")))
        // Closed at once, not kept until it falls silent.
        await eventually("left out", within: 2) { left.value == 1 }
        XCTAssertFalse(links.isLinked(mac))
        macSide.close()
    }
}

/// The numbers a task was told, in order.
final class CableNumbers: @unchecked Sendable {
    private let lock = NSLock()
    private var told: [Int] = []

    func add(_ number: Int) {
        lock.lock()
        told.append(number)
        lock.unlock()
    }

    var all: [Int] {
        lock.lock()
        defer { lock.unlock() }
        return told
    }
}

/// A count shared with the Mac's side.
final class CableCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func add() {
        lock.lock()
        count += 1
        lock.unlock()
    }

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}
