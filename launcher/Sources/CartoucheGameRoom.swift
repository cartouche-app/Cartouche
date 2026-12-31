//
//  CartoucheGameRoom.swift
//  Cartouche
//
//  The room a game's memory takes on the iPhone's disk. When a game's
//  memory pool and the host's margin do not fit under the memory limit,
//  nxnative keeps the game's memory in files (DM_GUEST_FILE, hle_svc.c),
//  which take up to the pool on the disk as the game touches its memory. It
//  stops the game, with exit code 87, once the room left there, what is
//  free less what the dirty pages may still take, falls under 2 GB
//  (DM_GUEST_FILE_MIN_FREE), or under half of it on its own, even when iOS
//  counts much more as available: the system purges what it could free
//  only once the disk is nearly full, too late for the game.
//
//  So on an iPhone with a few GB free and tens of GB that iOS could purge,
//  a game stopped within seconds, start after start, and Cartouche said
//  only that it had closed on its own (a problem report of 26 November
//  2026). Here, what the game's log says of it: its memory in files and its
//  pool, from the start of the log, which Cartouche checks the free space
//  against before the next start (docs/decisions/169.md), and the stop, at
//  its end, which the notice and the session's measures tell
//  (CartoucheGameLogReader).
//
//  Before a start found short, Cartouche first has iOS free what it holds
//  for later (makeRoom): it fills the disk for a moment with files of its
//  own, whose blocks it reserves without writing them, down to a little
//  above empty, where iOS purges, and lets them go again, so that the room
//  iOS counted is free before the game takes it. Only once it is still
//  short does it warn. The measurements tell each start found short, what
//  making room did, and whether the player played all the same
//  (game.roomShort): up to 0.23.0, nothing told whether the warning was
//  seen, and 52 sessions of 20 copies stopped so from 10 to 19 December
//  2026 (the project's audit of 19 December, B1).
//
//  What the game may need is not all that goes while it plays: iOS and the
//  other apps take room too. Of the 8 games played for ten minutes or more
//  after iOS had freed enough, from 22 to 30 December 2026, 4 stopped for
//  lack of room all the same, after 14 to 50 minutes. So Cartouche aims for
//  a margin beyond, as far as iOS counts it, before a start found short and
//  before one that has what the game may need with little more (isTight,
//  docs/decisions/272.md). The margin never makes a start short: it changes
//  neither what counts as enough nor the warning.
//
//  nxnative writes its sizes in GB of 2^30 bytes. Platform-independent:
//  tested on its own by launcher/Package.swift.
//

import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

public enum CartoucheGameRoom {
    /// nxnative's own minimum when DM_GUEST_FILE_MIN_FREE is not set.
    public static let defaultMinimumBytes: Int64 = 2 << 30
    /// The start of a log that tells how the game keeps its memory: its
    /// first hundred lines or so.
    static let headBytes = 64 << 10
    /// The end of a log that tells why the game stopped.
    static let tailBytes = 16 << 10

    /// What the start of a game's log says: its memory went in files.
    public struct Files: Equatable, Sendable {
        /// The game's memory pool, in bytes: about the most its files take.
        public var poolBytes: Int64
        /// The room under which nxnative stops the game.
        public var minimumBytes: Int64

        /// The free space the game may need while it plays.
        public var neededBytes: Int64 { poolBytes + minimumBytes }
    }

    /// nxnative stopped the game: the room left on the disk of its memory's
    /// files ran out.
    public struct Stop: Equatable, Sendable {
        /// What was free on the disk, without what iOS could purge.
        public var freeBytes: Int64
        /// What iOS counted as available, with what it could purge; nil
        /// when nxnative could not read it.
        public var availableBytes: Int64?
        /// The room under which nxnative stopped it.
        public var minimumBytes: Int64
    }

    /// Whether the log's line is nxnative's stop for lack of room.
    public static func isStop(_ line: String) -> Bool {
        line.contains("guest file: ") && line.contains("stopping the game")
    }

    /// From TEXT, the start of a log: the game's memory in files, with its
    /// pool; nil for a game whose memory stayed in the process, or a log
    /// that does not say.
    public static func files(inLog text: String) -> Files? {
        var pool: Double?
        var mapped = false
        var minimum: Double?
        for line in text.split(whereSeparator: \.isNewline) {
            let line = String(line)
            if let groups = groups(poolLine, line) {
                pool = number(groups[0])
            } else if groups(filesLine, line) != nil {
                mapped = true
            } else if let groups = groups(warningLine, line) {
                minimum = number(groups[0])
            }
        }
        guard mapped, let pool, pool > 0 else { return nil }
        return Files(poolBytes: bytes(pool), minimumBytes: minimum.map(bytes) ?? defaultMinimumBytes)
    }

    /// From TEXT, the end of a log: nxnative's stop for lack of room, its
    /// last one; nil when the game ended otherwise.
    public static func stop(inLog text: String) -> Stop? {
        for line in text.split(whereSeparator: \.isNewline).reversed() {
            let line = String(line)
            guard isStop(line) else { continue }
            guard let groups = groups(stopLine, line), let free = number(groups[0]) else { return nil }
            let available = number(groups[1]).flatMap { $0 > 0 ? bytes($0) : nil }
            let minimum = number(groups[2]).map(bytes) ?? defaultMinimumBytes
            return Stop(freeBytes: bytes(free), availableBytes: available, minimumBytes: minimum)
        }
        return nil
    }

    /// The memory in files the log at URL says the game had, from its start.
    public static func files(ofLog url: URL) -> Files? {
        read(url, fromEnd: false).flatMap(files(inLog:))
    }

    /// nxnative's stop for lack of room the log at URL ends on.
    public static func stop(ofLog url: URL) -> Stop? {
        read(url, fromEnd: true).flatMap(stop(inLog:))
    }

    /// Whether FREE, the bytes free on the iPhone now without what iOS could
    /// purge, is short of what a game whose memory went in FILES may need.
    public static func isShort(_ free: Int64, for files: Files) -> Bool {
        free < files.neededBytes
    }

    /// Whether AVAILABLE, what iOS counts with what it could purge, is
    /// enough above FREE for the player to wonder why: then the notice says
    /// that iOS frees the rest too late.
    public static func countsPurgeable(free: Int64, available: Int64?) -> Bool {
        guard let available else { return false }
        return available > free + worthwhile
    }

    /// What iOS has to have to free for Cartouche to fill the disk for it.
    private static let worthwhile: Int64 = 1 << 30

    // MARK: Making room before a start

    /// The room Cartouche aims for before a game that may need NEEDED
    /// bytes: the margin more, as far as iOS counts as much AVAILABLE, and
    /// never less than the slack more.
    static func aim(needed: Int64, available: Int64?, pace: Pace = Pace()) -> Int64 {
        max(needed + pace.slack, min(needed + pace.margin, available ?? 0))
    }

    /// Whether FREE covers the NEEDED bytes a game may take with so little
    /// more that Cartouche makes room all the same: iOS, which counts
    /// AVAILABLE, has over a gigabyte to add to it, up to the margin.
    public static func isTight(_ free: Int64, needed: Int64, available: Int64?, pace: Pace = Pace()) -> Bool {
        free >= needed && aim(needed: needed, available: available, pace: pace) > free + worthwhile
    }

    /// What came of making room before a start (makeRoom).
    public enum Made: String, Sendable {
        /// What is free covers what the game may need now.
        case enough
        /// iOS freed less than the game may need, or nothing.
        case short
        /// iOS counted nothing it could purge: Cartouche did not try.
        case nothing
        /// Cartouche could not make its files, or read what is free.
        case failed
        /// The player starts the game from the warning: Cartouche did not
        /// try again.
        case skipped
    }

    /// What making room did, as the measurements tell it.
    public struct Making: Equatable, Sendable {
        public var made: Made
        /// What was free on the disk before, without what iOS could purge,
        /// and after.
        public var freeBefore: Int64
        public var freeAfter: Int64
        public var seconds: Double

        public init(made: Made, freeBefore: Int64, freeAfter: Int64, seconds: Double) {
            self.made = made
            self.freeBefore = freeBefore
            self.freeAfter = freeAfter
            self.seconds = seconds
        }

        /// What iOS freed meanwhile.
        public var freed: Int64 { max(0, freeAfter - freeBefore) }
    }

    /// How Cartouche makes room: its file grows a STEP at a time, down to
    /// the FLOOR of what is left free, or by a step all the same at the
    /// floor, which iOS can give only by purging, and holds at most what
    /// the game may need and the SLACK, or the MARGIN as far as iOS counts
    /// it; it waits for iOS a TICK at a time, PATIENCE without anything
    /// freed, the LIMIT in all, then for the file's blocks to come back,
    /// SETTLE at most. Once what the game may need is there, the margin
    /// alone is worth less of the player's time: MARGINPATIENCE without
    /// anything freed, MARGINLIMIT in all. A step is never under SMALLEST,
    /// which leaves the floor alone.
    public struct Pace: Equatable, Sendable {
        public var step: Int64 = 1 << 30
        public var floor: Int64 = 256 << 20
        public var slack: Int64 = 256 << 20
        public var margin: Int64 = 5 << 30
        public var smallest: Int64 = 16 << 20
        public var tick: TimeInterval = 0.25
        public var patience: TimeInterval = 3
        public var limit: TimeInterval = 15
        public var marginPatience: TimeInterval = 2
        public var marginLimit: TimeInterval = 5
        public var settle: TimeInterval = 2

        public init() {}
    }

    /// Has iOS free, before a game whose memory in files may need NEEDED
    /// bytes, what it counts as AVAILABLE beyond what is free: iOS purges
    /// what it holds for later only once its disk is nearly full, which a
    /// game's files reach too late. So DISK's files take what is free, a
    /// step at a time, down to a little above empty, where iOS purges, and
    /// more as iOS does, until what is free and what the files hold cover
    /// what the game may need with the margin (aim); then the files go,
    /// their blocks free for the game. Nothing is tried when the start has
    /// as much already (isTight), when iOS counts nothing it could purge,
    /// nor once the disk refuses Cartouche a file it has room for. What the
    /// game may need is enough, with the margin or without. NOW and PAUSE
    /// are the clock's; STOP gives up at once, as when the player leaves
    /// Cartouche. The files never stay.
    public static func makeRoom(needed: Int64, available: Int64?, on disk: CartoucheRoomDisk, pace: Pace = Pace(),
                                now: () -> Date = Date.init, pause: (TimeInterval) async -> Void,
                                stop: () async -> Bool = { false }) async -> Making {
        defer { disk.release() }
        let started = now()
        func making(_ made: Made, _ before: Int64, _ after: Int64) -> Making {
            Making(made: made, freeBefore: before, freeAfter: after, seconds: now().timeIntervalSince(started))
        }
        guard let before = disk.free() else { return making(.failed, 0, 0) }
        if before >= needed, !isTight(before, needed: needed, available: available, pace: pace) {
            return making(.enough, before, before)
        }
        guard countsPurgeable(free: before, available: available) else { return making(.nothing, before, before) }
        let target = aim(needed: needed, available: available, pace: pace)
        var held: Int64 = 0
        var free = before
        var progressed = started
        // Since when what the game may need is there: only the margin is
        // still waited for.
        var covered: Date? = before >= needed ? started : nil
        while now().timeIntervalSince(started) < pace.limit, !(await stop()) {
            let read = disk.free() ?? free
            if read > free { progressed = now() }
            free = read
            let wanted = target - free - held
            if wanted <= 0 { break }
            if covered == nil, free + held >= needed + pace.slack { covered = now() }
            if let covered, now().timeIntervalSince(covered) >= pace.marginLimit { break }
            let room = free - pace.floor
            // Down to the floor, what the game may still want; at the
            // floor, a step all the same, which only a purge could give.
            let next = room >= pace.smallest ? min(pace.step, room, max(wanted, pace.smallest)) : pace.step
            if let holds = disk.reserve(held + next), holds > held {
                held = holds
                progressed = now()
                continue
            }
            if held == 0, room >= pace.smallest { return making(.failed, before, disk.free() ?? free) }
            let patience = covered == nil ? pace.patience : pace.marginPatience
            if now().timeIntervalSince(progressed) >= patience { break }
            await pause(pace.tick)
        }
        disk.release()
        // The blocks the files held come back a moment after they go: those
        // the game may need, and the margin's but for the slack, which
        // something else may have taken meanwhile.
        let coming = free + held
        let back = max(min(needed, coming - pace.smallest), coming - pace.slack)
        var after = disk.free() ?? free
        var settled: TimeInterval = 0
        while after < back, settled < pace.settle, !(await stop()) {
            await pause(pace.tick)
            settled += pace.tick
            after = max(after, disk.free() ?? after)
        }
        return making(after >= needed ? .enough : .short, before, after)
    }

    /// The event of each start found short.
    public static let event = "game.roomShort"
    /// The event of each start with little more than the game may need
    /// (isTight).
    public static let tightEvent = "game.roomTight"

    /// The fields of a start found short, those of any start Cartouche
    /// made room before and two more: whether Cartouche WARNED the player
    /// rather than start the game, and whether the game starts ANYWAY, short
    /// still, the player warned before since Cartouche opened.
    static func fields(needed: Int64, free: Int64, available: Int64?, making: Making, warned: Bool,
                       anyway: Bool) -> [String: CartoucheTelemetryValue] {
        fields(needed: needed, free: free, available: available, making: making)
            .merging(["warned": .flag(warned), "anyway": .flag(anyway)]) { $1 }
    }

    /// The fields of a start with little more than the game may need, in
    /// gigabytes to a tenth: what the game may NEED, what was FREE and what
    /// iOS counted as AVAILABLE as Cartouche found it; what making room did,
    /// and when it tried, what iOS freed and how long it took.
    static func fields(needed: Int64, free: Int64, available: Int64?,
                       making: Making) -> [String: CartoucheTelemetryValue] {
        var fields: [String: CartoucheTelemetryValue] = [
            "needed": .number(gigabytes(needed)),
            "free": .number(gigabytes(free)),
            "made": .text(making.made.rawValue),
        ]
        if let available { fields["available"] = .number(gigabytes(available)) }
        if making.made == .enough || making.made == .short {
            fields["freed"] = .number(gigabytes(making.freed))
            fields["seconds"] = .number((making.seconds * 10).rounded() / 10)
        }
        return fields
    }

    /// BYTES in gigabytes of 2^30 bytes, to a tenth.
    static func gigabytes(_ bytes: Int64) -> Double {
        (Double(bytes) / 1_073_741_824 * 10).rounded() / 10
    }

    // MARK: Reading

    private static func read(_ url: URL, fromEnd: Bool) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let data: Data?
        if fromEnd {
            let end = (try? handle.seekToEnd()) ?? 0
            try? handle.seek(toOffset: end > UInt64(tailBytes) ? end - UInt64(tailBytes) : 0)
            data = try? handle.readToEnd()
        } else {
            data = try? handle.read(upToCount: headBytes)
        }
        return data.map { String(decoding: $0, as: UTF8.self) }
    }

    private static func bytes(_ gigabytes: Double) -> Int64 {
        Int64((gigabytes * 1_073_741_824).rounded())
    }

    private static func number(_ text: String) -> Double? {
        Double(text).flatMap { $0.isFinite ? $0 : nil }
    }

    private static func expression(_ pattern: String) -> NSRegularExpression {
        // The patterns are constants: one that does not compile fails every test.
        try! NSRegularExpression(pattern: pattern)
    }

    /// guest_file_init, on iOS: why the memory goes in files. What it says
    /// between the pool and the answer is left alone: the host's margin came
    /// there on 15 November 2026 (nxnative fb26adf), and players still start
    /// games built before.
    private static let poolLine = expression(#"\[mem\] guest memory: memory pool ([0-9.]+) GB.*: in files"#)
    /// guest_file_init, once the files are mapped.
    private static let filesLine = expression(#"\[mem\] guest memory: [0-9]+ files? of [0-9.]+ GB in .*\(unlinked, sparse, shared\)"#)
    /// guest_file_init, when the files may not fit: its minimum.
    private static let warningLine = expression(#"guest file: the files may take up to the memory pool, .*the game is stopped if under ([0-9.]+) GB is left"#)
    /// guest_file_thread, as it stops the game.
    private static let stopLine = expression(
        #"guest file: ([0-9.]+) GB free on its disk \((-?[0-9.]+) with what the system can purge\), -?[0-9.]+ GB of it still to be taken by dirty pages: under ([0-9.]+) GB left, stopping the game"#)

    private static func groups(_ expression: NSRegularExpression, _ line: String) -> [String]? {
        let range = NSRange(line.startIndex..., in: line)
        guard let match = expression.firstMatch(in: line, range: range) else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: line).map { String(line[$0]) } ?? ""
        }
    }
}

/// The disk Cartouche fills for a moment to make room before a start
/// (CartoucheGameRoom.makeRoom): what is free on it, without what the
/// system could purge, and files of Cartouche's whose blocks it reserves.
public protocol CartoucheRoomDisk: AnyObject {
    /// What is free on the disk now; nil when the system cannot say.
    func free() -> Int64?
    /// Has the files hold TOTAL bytes of the disk in all: what they hold
    /// then; nil when the disk could not give them that much.
    func reserve(_ total: Int64) -> Int64?
    /// The files go, and their blocks with them. Once is enough.
    func release()
}

extension CartoucheGameRoom {
    /// The files Cartouche makes room with, in a hidden folder of its own
    /// on the disk of the games' data: a new file for each step, whose
    /// blocks the system reserves without anything written, so that nothing
    /// wears the disk and it takes a moment. A new file each time, since
    /// APFS counts F_PREALLOCATE from a file's size, which stays nothing,
    /// where its manual says from its last block: a new file's are the
    /// same. Each stays open until the files go, since a reservation past
    /// a file's end may go with its last descriptor. Files left by a
    /// Cartouche iOS ended meanwhile go the next time, and as Cartouche
    /// opens (removeLeftover).
    public final class RoomFiles: CartoucheRoomDisk {
        public static let folderName = ".cartouche-room"
        /// Files at most, each with its descriptor open.
        static let most = 64
        private let parent: URL
        private let folder: URL
        private var descriptors: [Int32] = []
        private var holds: Int64 = 0
        private var released = false

        /// Files in a folder of their own in PARENT; nil when it cannot be
        /// made.
        public init?(in parent: URL) {
            self.parent = parent
            folder = parent.appendingPathComponent(Self.folderName, isDirectory: true)
            try? FileManager.default.removeItem(at: folder)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            } catch {
                return nil
            }
        }

        deinit { release() }

        /// The files a Cartouche iOS ended while it made room left in PARENT.
        public static func removeLeftover(in parent: URL) {
            try? FileManager.default.removeItem(at: parent.appendingPathComponent(folderName, isDirectory: true))
        }

        public func free() -> Int64? {
            CartoucheFreeSpace.available(at: parent)
        }

        public func reserve(_ total: Int64) -> Int64? {
            guard !released else { return nil }
            let more = total - holds
            guard more > 0 else { return holds }
            guard descriptors.count < Self.most else { return nil }
            let path = folder.appendingPathComponent(String(descriptors.count)).path
            let descriptor = open(path, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0o600)
            guard descriptor >= 0 else { return nil }
            guard Self.reserve(more, for: descriptor) else {
                close(descriptor)
                unlink(path)
                return nil
            }
            descriptors.append(descriptor)
            holds += more
            return holds
        }

        public func release() {
            guard !released else { return }
            released = true
            for descriptor in descriptors { close(descriptor) }
            descriptors = []
            try? FileManager.default.removeItem(at: folder)
        }

        /// Has the system reserve LENGTH bytes of the disk for the new,
        /// empty file DESCRIPTOR, nothing written: all of them, or none.
        private static func reserve(_ length: Int64, for descriptor: Int32) -> Bool {
            #if canImport(Darwin)
            var store = fstore_t(fst_flags: UInt32(F_ALLOCATEALL), fst_posmode: F_PEOFPOSMODE, fst_offset: 0,
                                 fst_length: off_t(length), fst_bytesalloc: 0)
            return fcntl(descriptor, F_PREALLOCATE, &store) != -1
            #else
            // Linux, for the tests alone.
            return posix_fallocate(descriptor, 0, off_t(length)) == 0
            #endif
        }
    }
}
