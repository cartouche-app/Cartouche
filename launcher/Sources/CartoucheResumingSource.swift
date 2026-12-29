//
//  CartoucheResumingSource.swift
//  Cartouche
//
//  A file of the player's storage that a failed read does not end: Cartouche
//  connects to the server again, opens the file again and reads on from
//  where it stopped. A game's IPA takes minutes to come over Wi-Fi, and in
//  that time the network can drop for a moment, a NAS can restart, or iOS
//  can take the connection of a Cartouche that left the screen; the install
//  then goes on instead of failing.
//
//  A better way to the file may come while it is read, with nothing that
//  failed: the player's Mac by its cable, plugged in once the game came on
//  the Wi-Fi. The reads move there and go on from where they are (move).
//
//  CartoucheDeadline gives a request that waits for an answer a time limit,
//  for a connection that stopped answering without closing: its read would
//  otherwise wait for good, with nothing that fails and so nothing to retry.
//
//  CartoucheRequestQueue sends the requests of one connection one at a
//  time, in the order they were made, for a client that cannot take two at
//  once: SMB's (CartoucheStorageSMB.swift).
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

final class CartoucheResumingSource: CartoucheByteSource, @unchecked Sendable {
    /// A connection to the server with the file open on it, and how to close
    /// that connection.
    struct Opened {
        let source: CartoucheByteSource
        let close: () async -> Void
    }

    /// The file at another size once opened again: another file took its
    /// place on the server, and the archive cannot go on from where it was.
    struct Changed: LocalizedError {
        let size: UInt64
        let now: UInt64
        var errorDescription: String? { "the file changed on the server while Cartouche read it (\(size) bytes, now \(now))" }
    }

    /// The connection did not come back within the pauses: why the last
    /// attempt failed.
    struct Lost: LocalizedError {
        let attempts: Int
        let last: Error
        var errorDescription: String? { last.localizedDescription }
    }

    /// The pauses before each new attempt after a failed read, in
    /// nanoseconds: three minutes in all, time for the Wi-Fi to come back or
    /// for a NAS to restart.
    static let defaultPauses: [UInt64] = ([1, 2, 4, 8, 15, 30, 30, 30, 30, 30] as [UInt64]).map { $0 * 1_000_000_000 }

    let size: UInt64
    /// How many times the file was opened again.
    private(set) var reopened = 0
    /// Told before each pause: the attempt that follows it, from 1, and why
    /// the last one failed. Called on the reading task.
    var onRetry: ((Int, Error) -> Void)?
    /// Told when a read succeeds again after failing. Called on the reading
    /// task.
    var onResumed: (() -> Void)?
    /// Told the bytes of each read once it ends, for the speed the
    /// install's screen shows (CartoucheTransferMeter). Called on the
    /// reading task.
    var onRead: ((Int) -> Void)?
    /// What looks for a better way to the file (move) while it is read, and
    /// ends with it.
    var looking: Task<Void, Never>?

    private let reopen: () async throws -> Opened
    private let pauses: [UInt64]
    /// What follows is the reading task's and move's, under the lock.
    private let lock = NSLock()
    private var opened: Opened?
    /// The better way the reads move to, until the next one goes there, and
    /// what to call then.
    private var better: (way: Opened, taken: () async -> Void)?
    private var isClosed = false

    private init(size: UInt64, first: Opened, pauses: [UInt64], reopen: @escaping () async throws -> Opened) {
        self.size = size
        opened = first
        self.pauses = pauses
        self.reopen = reopen
    }

    /// The file CONNECT connects to and opens, opened a first time: a
    /// failure there ends at once, since nothing was read yet.
    static func open(pauses: [UInt64] = defaultPauses,
                     _ connect: @escaping () async throws -> Opened) async throws -> CartoucheResumingSource {
        let first = try await connect()
        return CartoucheResumingSource(size: first.source.size, first: first, pauses: pauses, reopen: connect)
    }

    deinit {
        looking?.cancel()
    }

    func read(at offset: UInt64, count: Int) async throws -> Data {
        var failures = 0
        while true {
            try Task.checkCancellation()
            do {
                let data = try await connected().read(at: offset, count: count)
                if failures > 0 { onResumed?() }
                onRead?(data.count)
                return data
            } catch {
                if error is CancellationError { throw error }
                try Task.checkCancellation()
                // The connection is given up, whatever failed on it.
                drop()
                if error is Changed { throw error }
                // Closed for a better way: the read starts again there.
                if isMoving { continue }
                guard failures < pauses.count else { throw Lost(attempts: failures, last: error) }
                failures += 1
                onRetry?(failures, error)
                try await pause(pauses[failures - 1])
            }
        }
    }

    /// Moves the reads to BETTER, the same file open another way, which came
    /// while it is read: the connection it came by is closed, and the read
    /// under way on it starts again on BETTER, as the ones after it, without
    /// a pause. One that waits on a network that went, or for its next
    /// attempt, waits no more either. TAKEN is called on the reading task as
    /// the first read goes there. False when they do not move, and BETTER
    /// stays the caller's to close: the file has another size there, or it
    /// is read already. From any task.
    func move(to better: Opened, taken: @escaping () async -> Void = {}) -> Bool {
        guard better.source.size == size else { return false }
        let left = locked { () -> [Opened]? in
            guard !isClosed else { return nil }
            let left = [opened, self.better?.way].compactMap { $0 }
            opened = nil
            self.better = (better, taken)
            return left
        }
        guard let left else { return false }
        for way in left { letGo(way) }
        return true
    }

    /// Closes the connection, once the file is read.
    func close() async {
        looking?.cancel()
        let left = locked { () -> [Opened] in
            isClosed = true
            defer { (opened, better) = (nil, nil) }
            return [opened, better?.way].compactMap { $0 }
        }
        for way in left { await way.close() }
    }

    private func connected() async throws -> CartoucheByteSource {
        while true {
            if let (way, taken) = takeBetter() {
                await taken()
                return way.source
            }
            if let opened = locked({ opened }) { return opened.source }
            let again = try await reopen()
            guard again.source.size == size else {
                letGo(again)
                throw Changed(size: size, now: again.source.size)
            }
            locked { opened = again }
            reopened += 1
        }
    }

    /// The better way there is, which the reads go on from now on.
    private func takeBetter() -> (way: Opened, taken: () async -> Void)? {
        let (found, before) = locked { () -> ((way: Opened, taken: () async -> Void)?, Opened?) in
            guard let found = better else { return (nil, nil) }
            let before = opened
            (opened, better) = (found.way, nil)
            return (found, before)
        }
        // The file, opened again meanwhile the way it came before.
        if let before { letGo(before) }
        return found
    }

    /// Whether a better way waits for the next read.
    private var isMoving: Bool { locked { better != nil } }

    /// Waits NANOSECONDS before another attempt, less when a better way
    /// comes.
    private func pause(_ nanoseconds: UInt64) async throws {
        var left = nanoseconds
        while left > 0, !isMoving {
            let step = min(left, 200_000_000)
            try await Task.sleep(nanoseconds: step)
            left -= step
        }
    }

    /// Lets the connection go.
    private func drop() {
        let closing = locked { () -> Opened? in
            defer { opened = nil }
            return opened
        }
        if let closing { letGo(closing) }
    }

    /// Closes WAY without waiting: one that stopped answering could keep a
    /// polite goodbye waiting for good.
    private func letGo(_ way: Opened) {
        Task { await way.close() }
    }

    /// BODY under the lock, from synchronous code: an NSLock is not to be
    /// held across a suspension.
    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}

/// A time limit for a request that waits for the server's answer.
enum CartoucheDeadline {
    /// The server did not answer in time.
    struct Passed: LocalizedError {
        let seconds: UInt64
        var errorDescription: String? { "the server did not answer for \(seconds) seconds" }
    }

    /// BODY's result, unless it takes longer than NANOSECONDS: CUT then
    /// closes the connection BODY waits on, which makes BODY fail, and this
    /// throws Passed. CUT must close it at once, without a word to the
    /// server, since the server no longer answers.
    static func within<T>(_ nanoseconds: UInt64, cut: @escaping () -> Void,
                          _ body: () async throws -> T) async throws -> T {
        let passed = CartoucheFlag()
        let timer = Task {
            try await Task.sleep(nanoseconds: nanoseconds)
            passed.raise()
            cut()
        }
        defer { timer.cancel() }
        do {
            return try await body()
        } catch {
            if passed.isRaised { throw Passed(seconds: nanoseconds / 1_000_000_000) }
            throw error
        }
    }
}

/// The requests of one connection, one at a time, in the order they were
/// made: each starts once the one made before it has ended, whether it
/// succeeded or failed. For a client that numbers each request as it is
/// made and cannot take two at once, as SMBClient does: two requests made
/// at the same moment on its connection can get the same number, and the
/// server then hangs up on the connection (CartoucheStorageSMB.swift).
final class CartoucheRequestQueue: @unchecked Sendable {
    /// One request's turn, which ends with it.
    private final class Turn: @unchecked Sendable {
        private let lock = NSLock()
        private var ended = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func end() {
            lock.lock()
            ended = true
            let waiting = self.waiting
            self.waiting = []
            lock.unlock()
            for waiter in waiting { waiter.resume() }
        }

        func wait() async {
            await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
                lock.lock()
                if ended {
                    lock.unlock()
                    waiter.resume()
                } else {
                    waiting.append(waiter)
                    lock.unlock()
                }
            }
        }
    }

    private let lock = NSLock()
    /// The turn of the request made last.
    private var last: Turn?

    /// The next turn, and the turn before it to wait for.
    private func take() -> (before: Turn?, own: Turn) {
        lock.lock()
        defer { lock.unlock() }
        let own = Turn()
        let before = last
        last = own
        return (before, own)
    }

    /// REQUEST's result, once the requests made before it have ended; it
    /// runs on the task that makes it. REQUEST must not use this queue
    /// itself: it would wait for its own end.
    @discardableResult
    func run<T>(_ request: () async throws -> T) async throws -> T {
        let turn = take()
        await turn.before?.wait()
        defer { turn.own.end() }
        return try await request()
    }

    /// Takes REQUEST's turn now and returns at once, for a deinit, which
    /// cannot wait: REQUEST still comes after the requests made before it,
    /// and before any made after it. What it throws is dropped.
    func queue(_ request: @escaping () async throws -> Void) {
        let turn = take()
        Task {
            await turn.before?.wait()
            defer { turn.own.end() }
            try? await request()
        }
    }
}

/// A flag that one thread raises and another reads.
final class CartoucheFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var raised = false

    func raise() {
        lock.lock()
        raised = true
        lock.unlock()
    }

    var isRaised: Bool {
        lock.lock()
        defer { lock.unlock() }
        return raised
    }
}
