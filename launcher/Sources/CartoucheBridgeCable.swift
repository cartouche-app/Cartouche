//
//  CartoucheBridgeCable.swift
//  Cartouche
//
//  The bridge through the cable: with the iPhone plugged into the Mac,
//  Cartouche Builder reaches Cartouche through usbmuxd, macOS's own way to
//  the iPhones on its USB ports, which the Finder and the Cartouche
//  Installer use too. Nothing to install, no Wi-Fi: the cable alone.
//
//  Only the Mac opens a connection that way, to a port of the iPhone's:
//  Cartouche listens on the iPhone's own loopback (CartoucheCableListener,
//  port 47921), where nothing from a network arrives. So the Mac keeps one
//  connection open with each iPhone plugged in where Cartouche listens, its
//  link: the Mac says first which Mac it is, in the clear, as its Bonjour
//  record does, then sends a frame with nothing in it every few seconds,
//  for Cartouche to know when it went. When Cartouche wants a session, it
//  asks the link for one with a ticket; the Mac opens another connection,
//  says which Mac it is with the ticket, and from there it is a connection
//  of the bridge as any other (CartoucheBridge.swift): the same handshake
//  with the paired key, or a pairing with its six digits, and the same
//  encryption. Nothing the cable carries is trusted more than the Wi-Fi.
//
//  A game of the iPhone's games folders on a NAS comes through the cable
//  too, when the Mac reaches that NAS on its Ethernet: the Mac reads it
//  there, through the player's connection, which the bridge gave it
//  (CartoucheConnections.swift), and passes it on, a piece read ahead
//  while the one before goes through the cable (CartoucheCableRelay,
//  decision 162). The iPhone asks the Mac first, as the install opens the
//  file; a Mac on its Wi-Fi refuses, the game crossing the Wi-Fi either
//  way, and the iPhone reads the NAS itself, as it did before.
//
//  This file is shared: Cartouche compiles it with the launcher, Cartouche
//  Builder through the CartoucheCore package. It needs only Foundation.
//

import Foundation

public enum CartoucheBridgeCable {
    /// The port Cartouche listens on, on the iPhone's own loopback.
    public static let port: UInt16 = 47921
    public static let version = 1
    /// How often the Mac says on a link that it is still there, in seconds.
    public static let beat: TimeInterval = 4
    /// How long Cartouche hears nothing on a link before it takes the Mac
    /// for gone, in seconds: three beats missed.
    public static let silence: TimeInterval = 13
    /// How long a connection the Mac opened has to say which Mac it comes
    /// from, in seconds.
    public static let helloPatience: TimeInterval = 5
    /// How long Cartouche waits for the connection a ticket asked for, in
    /// seconds, before it looks for the Mac on the network.
    public static let ticketPatience: TimeInterval = 3
    /// How long a Mac plugged in may take to link once Cartouche opens or
    /// comes back to the front, in seconds: Cartouche may have to listen
    /// again first, and the Mac tries every two seconds. An install started
    /// meanwhile waits for it (CartoucheCableLinks.settle).
    public static let settling: TimeInterval = 4

    /// The first frame of each connection the Mac opens through the cable,
    /// in the clear: which Mac, with its ID in Cartouche Builder and its
    /// name, and, for a connection a ticket asked for, the ticket.
    public struct Hello: Codable, Equatable, Sendable {
        public var v: Int
        public var mac: String
        public var name: String
        public var ticket: String?

        public init(v: Int = CartoucheBridgeCable.version, mac: String, name: String, ticket: String? = nil) {
            self.v = v
            self.mac = mac
            self.name = name
            self.ticket = ticket
        }
    }

    /// What Cartouche asks on a link: another connection, for its ticket.
    public struct Ask: Codable, Equatable, Sendable {
        public var ticket: String

        public init(ticket: String) {
            self.ticket = ticket
        }
    }

    // MARK: The Mac's side

    /// The Mac's side of a link with an iPhone, on TRANSPORT: says which Mac
    /// it is, MAC and NAME, then says every BEAT seconds that it is still
    /// there, and has OPEN open a connection for each ticket the iPhone
    /// gives. Returns once the link is gone, closed.
    public static func serveLink(_ transport: CartoucheBridgeTransport, mac: String, name: String, beat: TimeInterval = beat,
                                 open: @escaping @Sendable (String) async -> Void) async {
        do {
            try await transport.sendFrame(JSONEncoder().encode(Hello(mac: mac, name: name)))
        } catch {
            transport.close()
            return
        }
        let beating = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(beat * 1_000_000_000))
                if Task.isCancelled { break }
                do {
                    try await transport.sendFrame(Data())
                } catch {
                    // Gone: closing it ends the reads below.
                    transport.close()
                    break
                }
            }
        }
        defer {
            beating.cancel()
            transport.close()
        }
        while true {
            let frame: Data
            do {
                frame = try await transport.receiveFrame()
            } catch {
                return
            }
            // Anything else is for a Cartouche newer than this Mac's app.
            guard let ask = try? JSONDecoder().decode(Ask.self, from: frame), !ask.ticket.isEmpty else { continue }
            Task { await open(ask.ticket) }
        }
    }

    /// The Mac's side of a connection it opened for TICKET, on TRANSPORT:
    /// says which Mac, with the ticket. The bridge's handshake follows on
    /// it, as on any other connection.
    public static func sayTicket(_ ticket: String, on transport: CartoucheBridgeTransport, mac: String, name: String) async throws {
        try await transport.sendFrame(JSONEncoder().encode(Hello(mac: mac, name: name, ticket: ticket)))
    }
}

/// Why a session with the player's Mac did not go through the cable, for the
/// reports and the measurements (game.installed's cable): Cartouche's own
/// words, never a Mac's name nor its ID.
public enum CartoucheCableMiss: String, Error, CaseIterable, Sendable {
    /// Cartouche does not listen: iOS gave it no port, or another app has it.
    case notListening
    /// This Mac has not linked since Cartouche opened: the iPhone is not
    /// plugged into it, or Cartouche is closed there.
    case notLinked
    /// This Mac was linked since Cartouche opened, and no longer is:
    /// unplugged, or its link lost.
    case linkLost
    /// This Mac, linked, did not open the connection asked in time.
    case noAnswer
    /// The connection this Mac opened broke before the session began.
    case broken
}

/// A Mac linked through the cable now.
public struct CartoucheCableMac: Hashable, Identifiable, Sendable {
    /// The Mac's ID in Cartouche Builder.
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// The iPhone's side: the Macs linked through the cable, and the sessions
/// Cartouche asks of them. What the listener on the loopback accepts comes
/// here (CartoucheCableListener); the Mac's storage asks it first
/// (CartoucheStorageMac.swift). On the Mac's console, nothing comes, and
/// no Mac is linked.
public final class CartoucheCableLinks: @unchecked Sendable {
    public static let shared = CartoucheCableLinks()
    /// Posted, from any thread, each time a Mac is linked or goes.
    public static let changed = Notification.Name("CartoucheCableLinksChanged")

    private final class Link: @unchecked Sendable {
        let mac: String
        let name: String
        let transport: CartoucheBridgeTransport
        /// One ask at a time on the link.
        let gate = CartoucheBridgeGate()
        private let lock = NSLock()
        private var heard = Date()

        init(mac: String, name: String, transport: CartoucheBridgeTransport) {
            self.mac = mac
            self.name = name
            self.transport = transport
        }

        var lastHeard: Date {
            lock.lock()
            defer { lock.unlock() }
            return heard
        }

        func touch() {
            lock.lock()
            heard = Date()
            lock.unlock()
        }
    }

    /// What asking a Mac for a session gives: a connection it opened, or why
    /// none.
    public typealias Answer = Result<CartoucheBridgeTransport, CartoucheCableMiss>

    private struct Waiting {
        let mac: String
        let continuation: CheckedContinuation<Answer, Never>
    }

    private let lock = NSLock()
    /// The links, oldest first: a Mac linked twice is asked on its newest.
    private var links: [Link] = []
    private var tickets: [String: Waiting] = [:]
    /// When the last link of each Mac went, since Cartouche opened.
    private var left: [String: Date] = [:]
    /// How many links Macs made since Cartouche opened (linksMade), and who
    /// is told of each (followLinks).
    private var madeCount = 0
    private var followers: [UUID: AsyncStream<Int>.Continuation] = [:]
    /// Whether the listener listens, once it said (listening).
    private var listens: Bool?
    /// How many times iOS had cut the listener (cut).
    private var cutCount = 0
    /// Until when a Mac plugged in may be about to link (expect).
    private var expected = Date.distantPast
    private let silence: TimeInterval
    private let helloPatience: TimeInterval

    public init(silence: TimeInterval = CartoucheBridgeCable.silence, helloPatience: TimeInterval = CartoucheBridgeCable.helloPatience) {
        self.silence = silence
        self.helloPatience = helloPatience
    }

    /// The Macs linked now, once each, by name.
    public var macs: [CartoucheCableMac] {
        lock.lock()
        let now = links
        lock.unlock()
        var seen = Set<String>()
        return now.reversed()
            .filter { seen.insert($0.mac).inserted }
            .map { CartoucheCableMac(id: $0.mac, name: $0.name) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Whether the Mac MAC_ID is linked through the cable now.
    public func isLinked(_ macID: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return links.contains { $0.mac == macID }
    }

    /// How many links Macs made since Cartouche opened.
    public var linksMade: Int {
        lock.lock()
        defer { lock.unlock() }
        return madeCount
    }

    /// linksMade now, then at each link a Mac makes, until the task that goes
    /// through it is cancelled: a game that comes on the network asks the
    /// cable again then (CartoucheMacStorage.openForInstall). Only the last
    /// number waits for a task that is busy meanwhile.
    public func followLinks() -> AsyncStream<Int> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            continuation.onTermination = { [weak self] _ in self?.unfollow(id) }
            follow(id, with: continuation)
        }
    }

    /// A connection the Mac opened through the cable, on TRANSPORT: its
    /// link, kept until it goes, or the connection a ticket asked for,
    /// handed to the session waiting for it. Returns once it is handed or
    /// gone. One that does not say which Mac it comes from in time, or says
    /// it in another version, is closed.
    public func take(_ transport: CartoucheBridgeTransport) async {
        let said = CartoucheBridgeOnce()
        let patience = helloPatience
        let deadline = Task {
            try? await Task.sleep(nanoseconds: UInt64(patience * 1_000_000_000))
            if said.claim() { transport.close() }
        }
        let hello: CartoucheBridgeCable.Hello
        do {
            let frame = try await transport.receiveFrame()
            hello = try JSONDecoder().decode(CartoucheBridgeCable.Hello.self, from: frame)
        } catch {
            deadline.cancel()
            transport.close()
            return
        }
        // Claimed before the deadline is cancelled: its sleep, cut short,
        // ends at once, and would claim first, now and then, and close the
        // connection of a Mac that has just said which it is.
        let inTime = said.claim()
        deadline.cancel()
        guard inTime, hello.v == CartoucheBridgeCable.version, !hello.mac.isEmpty else {
            transport.close()
            return
        }
        if let ticket = hello.ticket {
            hand(transport, ticket: ticket, from: hello.mac)
        } else {
            await keep(Link(mac: hello.mac, name: hello.name.isEmpty ? "Mac" : hello.name, transport: transport))
        }
    }

    /// A connection to the Mac MAC_ID through the cable, to open a session
    /// or a pairing on: nil when there is none, whatever the reason (ask).
    public func session(with macID: String, patience: TimeInterval = CartoucheBridgeCable.ticketPatience) async -> CartoucheBridgeTransport? {
        try? await ask(macID, patience: patience).get()
    }

    /// As above, or why there is none: Cartouche does not listen, the Mac is
    /// not linked, or it does not open the connection within PATIENCE, in
    /// seconds. Cancelling the task gives none at once.
    public func ask(_ macID: String, patience: TimeInterval = CartoucheBridgeCable.ticketPatience) async -> Answer {
        let link: Link
        switch self.link(of: macID) {
        case let .success(found): link = found
        case let .failure(miss): return .failure(miss)
        }
        let ticket = UUID().uuidString
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Answer, Never>) in
                lock.lock()
                tickets[ticket] = Waiting(mac: macID, continuation: continuation)
                lock.unlock()
                if Task.isCancelled {
                    resolve(ticket, with: .noAnswer)
                    return
                }
                Task {
                    await link.gate.enter()
                    do {
                        try await link.transport.sendFrame(JSONEncoder().encode(CartoucheBridgeCable.Ask(ticket: ticket)))
                    } catch {
                        // The link is gone: closing it ends its reads.
                        link.transport.close()
                        self.resolve(ticket, with: .linkLost)
                    }
                    await link.gate.leave()
                }
                Task {
                    try? await Task.sleep(nanoseconds: UInt64(patience * 1_000_000_000))
                    self.resolve(ticket, with: .noAnswer)
                }
            }
        } onCancel: {
            resolve(ticket, with: .noAnswer)
        }
    }

    // MARK: What the listener says

    /// Cartouche opened, or came back to the front: a Mac plugged in may
    /// take WITHIN, in seconds, to link from now (settle).
    public func expect(within seconds: TimeInterval = CartoucheBridgeCable.settling) {
        lock.lock()
        expected = Date().addingTimeInterval(seconds)
        lock.unlock()
    }

    /// Whether Cartouche listens from now on.
    public func listening(_ on: Bool) {
        lock.lock()
        listens = on
        lock.unlock()
    }

    /// iOS had cut the listener, as it does while Cartouche is suspended:
    /// Cartouche found it out, and listens again.
    public func wasCut() {
        lock.lock()
        cutCount += 1
        lock.unlock()
    }

    /// How many times since Cartouche opened iOS had cut what it listens to
    /// the cable with, and Cartouche listened again: for the measurements
    /// (game.installed's cableCut).
    public var cuts: Int {
        lock.lock()
        defer { lock.unlock() }
        return cutCount
    }

    /// Leaves the Macs MAC_IDS the time to link, when Cartouche opened or
    /// came back to the front only just now (expect): returns once one of
    /// them is linked, or once one plugged in would be. A game takes
    /// minutes to come, and the cable saves most of them.
    public func settle(for macIDs: [String]) async {
        guard !macIDs.isEmpty else { return }
        let end = expectedUntil
        while !Task.isCancelled, Date() < end, !macIDs.contains(where: isLinked) {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    private var expectedUntil: Date {
        lock.lock()
        defer { lock.unlock() }
        return expected
    }

    /// Where the cable stands, for a report (CartoucheReports.environment):
    /// "a Mac linked", "no Mac linked, the last one 12 min ago, listening
    /// again after iOS cut it 2 times". Cartouche's own words and numbers.
    public func summary(at now: Date = Date()) -> String {
        let count = macs.count
        lock.lock()
        let listens = self.listens, last = left.values.max(), cuts = cutCount
        lock.unlock()
        var said: [String]
        if count > 0 {
            said = [count == 1 ? "a Mac linked" : "\(count) Macs linked"]
        } else {
            said = [last.map { "no Mac linked, the last one \(max(Int(now.timeIntervalSince($0) / 60), 0)) min ago" }
                        ?? "no Mac linked since Cartouche opened"]
        }
        if listens != true {
            said.append("not listening")
        }
        if cuts > 0 {
            said.append("listening again after iOS cut it \(cuts == 1 ? "once" : "\(cuts) times")")
        }
        return said.joined(separator: ", ")
    }

    // MARK: Inside

    /// Keeps LINK until it goes: closed by the Mac, unplugged, or silent
    /// too long.
    private func keep(_ link: Link) async {
        add(link)
        announce()
        let silence = self.silence
        let watch = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(silence / 4 * 1_000_000_000))
                if Task.isCancelled { break }
                if Date().timeIntervalSince(link.lastHeard) > silence {
                    link.transport.close()
                    break
                }
            }
        }
        while true {
            do {
                _ = try await link.transport.receiveFrame()
                link.touch()
            } catch {
                break
            }
        }
        watch.cancel()
        link.transport.close()
        remove(link)
        announce()
    }

    // The links, under the lock, from synchronous code alone: an NSLock is
    // not to be held across a suspension.

    /// The newest link of the Mac MAC_ID, or why it has none.
    private func link(of macID: String) -> Result<Link, CartoucheCableMiss> {
        lock.lock()
        defer { lock.unlock() }
        if let link = links.last(where: { $0.mac == macID }) { return .success(link) }
        if listens == false { return .failure(.notListening) }
        return .failure(left[macID] == nil ? .notLinked : .linkLost)
    }

    private func add(_ link: Link) {
        lock.lock()
        links.append(link)
        madeCount += 1
        for follower in followers.values { follower.yield(madeCount) }
        lock.unlock()
    }

    // The number goes out under the lock, so that an older one never comes
    // after a newer.

    private func follow(_ id: UUID, with continuation: AsyncStream<Int>.Continuation) {
        lock.lock()
        followers[id] = continuation
        continuation.yield(madeCount)
        lock.unlock()
    }

    private func unfollow(_ id: UUID) {
        lock.lock()
        followers[id] = nil
        lock.unlock()
    }

    private func remove(_ link: Link) {
        lock.lock()
        links.removeAll { $0 === link }
        left[link.mac] = Date()
        lock.unlock()
    }

    /// The connection TRANSPORT, which the Mac MAC opened for TICKET, to the
    /// session waiting for it; closed when none waits, or another Mac than
    /// the one asked says it opened it.
    private func hand(_ transport: CartoucheBridgeTransport, ticket: String, from mac: String) {
        lock.lock()
        let waiting = tickets.removeValue(forKey: ticket)
        lock.unlock()
        guard let waiting else {
            transport.close()
            return
        }
        if waiting.mac == mac {
            waiting.continuation.resume(returning: .success(transport))
        } else {
            transport.close()
            waiting.continuation.resume(returning: .failure(.noAnswer))
        }
    }

    /// Tells the session waiting for TICKET that it gets none, and why,
    /// unless it has its connection already.
    private func resolve(_ ticket: String, with miss: CartoucheCableMiss) {
        lock.lock()
        let waiting = tickets.removeValue(forKey: ticket)
        lock.unlock()
        waiting?.continuation.resume(returning: .failure(miss))
    }

    private func announce() {
        NotificationCenter.default.post(name: Self.changed, object: self)
    }
}

// MARK: A game of a NAS, through the Mac

/// What the Mac reads for an iPhone plugged into it: a file of the iPhone's
/// games folders on one of the player's connections to a server of the
/// local network, a NAS, when the Mac reaches that server on its Ethernet
/// (decision 162). On its Wi-Fi, the game would cross the Wi-Fi all the
/// same, then the cable: no faster than the iPhone reading the NAS itself.
public enum CartoucheCableRelay {
    /// The kinds of place the Mac reads for the iPhone: a NAS's shared
    /// folder, an FTP or an SFTP server, of the local network. Not a bucket
    /// nor a Google Drive, which the internet brings as fast either way.
    public static let kinds: Set<String> = ["smb", "ftp", "sftp"]

    /// The port the server of KIND takes when the connection gives none
    /// (GIVEN); nil for a kind the Mac does not read.
    public static func port(of kind: String, given: Int?) -> Int? {
        guard kinds.contains(kind) else { return nil }
        if let given, (1 ... 65535).contains(given) { return given }
        switch kind {
        case "smb": return 445
        case "ftp": return 21
        default: return 22
        }
    }

    /// Whether the Mac reads for the iPhone from a server its connection
    /// reaches on NETWORK, as it sees it: on its Ethernet alone. Nil, a way
    /// the Mac could not tell, is not its Ethernet.
    public static func relays(over network: CartoucheMacNetwork?) -> Bool {
        network?.medium == CartoucheMacNetwork.ethernet
    }

    /// The games folders of CHOSEN on the connection CONNECTION, paths from
    /// its root: the games folder, then the others the iPhone reads, as the
    /// Mac keeps them.
    public static func gamesFolders(on connection: UUID, in chosen: CartoucheChosenFolders?) -> [String] {
        guard let chosen else { return [] }
        return ([chosen.games].compactMap { $0 } + (chosen.otherGames ?? []))
            .filter { $0.connection == connection }
            .map(\.path)
    }

    /// Whether PATH, from the root of a connection, is a file in one of
    /// FOLDERS, or in a folder of theirs: the Mac reads nothing else there
    /// for the iPhone. A folder at the root ("") holds the whole place.
    public static func holds(_ folders: [String], path: String) -> Bool {
        guard let parts = CartoucheBridgePath.parts(path), !parts.isEmpty, path.utf8.count < 4096 else { return false }
        return folders.contains { folder in
            guard let base = CartoucheBridgePath.parts(folder) else { return false }
            return parts.count > base.count && Array(parts.prefix(base.count)) == base
        }
    }
}

/// A file the Mac passes on, read a piece ahead: while the piece asked goes
/// through the cable, the next comes from the server, of the same size,
/// for the read that follows it, as an install reads an IPA from start to
/// end. A read elsewhere lets the one ahead end first, the server reading
/// one piece at a time.
public actor CartoucheReadingAhead {
    public nonisolated let size: UInt64
    private let fetch: @Sendable (UInt64, Int) async throws -> Data
    private var ahead: (offset: UInt64, count: Int, task: Task<Data, Error>)?
    /// How many reads the piece read ahead answered, for the tests.
    public private(set) var hits = 0

    /// FETCH reads COUNT bytes at an offset, all of them unless the file
    /// ends first.
    public init(size: UInt64, fetch: @escaping @Sendable (UInt64, Int) async throws -> Data) {
        self.size = size
        self.fetch = fetch
    }

    /// COUNT bytes at OFFSET, fewer only at the end of the file.
    public func read(at offset: UInt64, count: Int) async throws -> Data {
        guard offset < size, count > 0 else { return Data() }
        let wanted = Int(min(UInt64(count), size - offset))
        let kept = ahead
        ahead = nil
        var data: Data
        if let kept, kept.offset == offset {
            hits += 1
            data = try await kept.task.value
            if data.count > wanted {
                data = Data(data.prefix(wanted))
            } else if data.count < wanted, data.count == kept.count {
                data.append(try await fetch(offset + UInt64(data.count), wanted - data.count))
            }
        } else {
            if let kept {
                kept.task.cancel()
                _ = try? await kept.task.value
            }
            data = try await fetch(offset, wanted)
        }
        let next = offset + UInt64(data.count)
        if data.count == wanted, next < size {
            let count = Int(min(UInt64(wanted), size - next))
            let fetch = self.fetch
            ahead = (next, count, Task { try await fetch(next, count) })
        }
        return data
    }

    /// Stops the read ahead, once the file is done with: it ends before this
    /// returns, so that the connection it reads on can close.
    public func close() async {
        let kept = ahead
        ahead = nil
        guard let kept else { return }
        kept.task.cancel()
        _ = try? await kept.task.value
    }
}
