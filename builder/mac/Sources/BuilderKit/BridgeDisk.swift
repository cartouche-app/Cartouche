//
//  BridgeDisk.swift
//  Cartouche Builder
//
//  What the bridge asks of this Mac's disks for the iPhones (BridgeServer's
//  Session). The games folder and the saves folder can be on a NAS this Mac
//  mounts, and one that stops answering without a word blocks whatever
//  reads it for as long as macOS waits for it. An iPhone gives such a
//  request up (CartoucheBridge.patience) and asks again a moment later: each
//  time, one more of the few threads all the app's work shares stayed
//  blocked, until the app itself went no further.
//
//  - Each session asks on a queue of its own, off those threads, one
//    request after the other.
//  - A request that takes long has the Mac look whether its folder answers
//    at all. While it does, the request goes on for as long as it takes: a
//    game that comes from iCloud Drive first, a big folder emptied. When it
//    does not, the iPhone is told so and its session ends: what was asked
//    may still be done later, and nothing follows it.
//  - Until a folder that does not answer does again, whatever else is asked
//    of it is refused at once, so that nothing more waits on it. The other
//    folder, the builds and the connections are served as usual.
//

import Foundation

/// The disks of the folders the Mac shares, asked for the iPhones.
final class BridgeDisk: @unchecked Sendable {
    /// How long a request may take, in seconds, before the Mac looks at its
    /// folder, and again each time it took as long.
    let patience: TimeInterval
    /// How long the folder then has to answer: a NAS wakes its disks in
    /// less. With the patience, less than an iPhone waits.
    let limit: TimeInterval
    /// Asks a folder something its disk has to answer. The tests give their
    /// own.
    private let look: (URL) -> Void
    private let lock = NSLock()
    /// The folders looked at now: since when, and what tells the end of it.
    private var looks: [URL: (start: DispatchTime, end: BridgeAnswer<Bool>)] = [:]

    init(patience: TimeInterval = 20, limit: TimeInterval = 25, look: @escaping (URL) -> Void = BridgeDisk.look) {
        self.patience = patience
        self.limit = limit
        self.look = look
    }

    /// WORK's result, run on QUEUE, for a request about FOLDER, nil for one
    /// that asks nothing of a disk. Nil when the folder does not answer:
    /// WORK, if it began, may still end later, on QUEUE.
    func ask<Value>(_ folder: URL?, on queue: DispatchQueue, _ work: @escaping () -> Value) async -> Value? {
        if let folder, isSilent(folder) { return nil }
        let answer = BridgeAnswer<Value>()
        queue.async { answer.give(work()) }
        while true {
            if let value = await answer.value(within: patience) { return value }
            guard let folder else { continue }
            guard await answers(folder) else { return answer.value }
        }
    }

    /// Whether FOLDER was looked at and still has not answered once its time
    /// is up.
    func isSilent(_ folder: URL) -> Bool {
        lock.withLock { looks[folder].map { left(of: $0.start) == 0 } ?? false }
    }

    /// How long a folder looked at since START still has to answer.
    private func left(of start: DispatchTime) -> TimeInterval {
        let passed = DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds
        return max(0, limit - TimeInterval(passed) / 1_000_000_000)
    }

    /// Whether FOLDER answers in time: one look at it for all who ask.
    private func answers(_ folder: URL) async -> Bool {
        let (start, end) = lock.withLock { () -> (DispatchTime, BridgeAnswer<Bool>) in
            if let look = looks[folder] { return look }
            let look = (start: DispatchTime.now(), end: BridgeAnswer<Bool>())
            looks[folder] = look
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                self.look(folder)
                lock.withLock { looks[folder] = nil }
                look.end.give(true)
            }
            return look
        }
        return await end.value(within: left(of: start)) != nil
    }

    /// Asks FOLDER for a file it does not have, which its disk has to say:
    /// this Mac may remember what it holds.
    static func look(at folder: URL) {
        _ = access(folder.appendingPathComponent(".cartouche-" + UUID().uuidString).path, F_OK)
    }
}

/// What a thread gives once, for tasks that wait for it only so long.
final class BridgeAnswer<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var given: Value?
    private var waiting: [UUID: CheckedContinuation<Value?, Never>] = [:]

    func give(_ value: Value) {
        let waiting = lock.withLock { () -> [CheckedContinuation<Value?, Never>] in
            given = value
            defer { self.waiting = [:] }
            return Array(self.waiting.values)
        }
        for waiter in waiting { waiter.resume(returning: value) }
    }

    /// What was given, nil before.
    var value: Value? { lock.withLock { given } }

    /// What is given within SECONDS; nil past them.
    func value(within seconds: TimeInterval) async -> Value? {
        let id = UUID()
        var timer: Task<Void, Error>?
        let value = await withCheckedContinuation { (waiter: CheckedContinuation<Value?, Never>) in
            let given = lock.withLock { () -> Value? in
                if self.given == nil { waiting[id] = waiter }
                return self.given
            }
            if let given { return waiter.resume(returning: given) }
            timer = Task { [self] in
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                lock.withLock { waiting.removeValue(forKey: id) }?.resume(returning: nil)
            }
        }
        timer?.cancel()
        return value
    }
}
