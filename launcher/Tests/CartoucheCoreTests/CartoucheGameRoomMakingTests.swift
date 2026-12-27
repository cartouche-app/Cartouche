//
//  CartoucheGameRoomMakingTests.swift
//  CartoucheCoreTests
//
//  Making room before a start found short (Sources/CartoucheGameRoom.swift,
//  makeRoom): iOS frees what it holds for later only once its disk is
//  nearly full, too late for a game whose memory nxnative keeps in files,
//  which it stopped with exit code 87, start after start: 52 sessions of 20
//  copies from 10 to 19 December 2026 (the project's audit of 19 December,
//  B1). Here, a disk as iOS keeps one, which frees what it could purge
//  once little is free, and a clock of the tests' own; and the files
//  Cartouche makes room with, on the disk the tests run on. The figures
//  are those of the game in CartoucheGameRoomTests: a pool of 9 GB and
//  nxnative's 2 GB, 7.5 GB free and 48 GB with what iOS could purge.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGameRoomMakingTests: XCTestCase {
    private static let gigabyte: Int64 = 1 << 30
    private static let megabyte: Int64 = 1 << 20
    private static let needed = 11 * gigabyte
    private static let free = 15 * gigabyte / 2
    private static let available: Int64? = 48 * gigabyte

    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartoucheGameRoomMakingTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A disk as iOS keeps one: what is free, and what iOS would purge,
    /// GIVEN at each tick of the clock while what is free is under LOW, as
    /// iOS purges once it runs short itself. The blocks of the files that
    /// go come back LAG ticks later.
    private final class Disk: CartoucheRoomDisk {
        var freeBytes: Int64
        var purgeable: Int64
        let low: Int64
        let given: Int64
        var lag = 0
        var held: Int64 = 0
        var coming: [(ticks: Int, bytes: Int64)] = []
        var lowest: Int64
        var reserves = 0
        var releases = 0
        var refuses = false
        var unreadable = false

        init(free: Int64, purgeable: Int64, low: Int64 = 1 << 30, given: Int64 = 1 << 30) {
            freeBytes = free
            self.purgeable = purgeable
            self.low = low
            self.given = given
            lowest = free
        }

        func free() -> Int64? { unreadable ? nil : freeBytes }

        func reserve(_ total: Int64) -> Int64? {
            reserves += 1
            let more = total - held
            guard !refuses, more <= freeBytes else { return nil }
            held = max(held, total)
            freeBytes -= max(0, more)
            lowest = min(lowest, freeBytes)
            return held
        }

        func release() {
            releases += 1
            if lag == 0 { freeBytes += held } else { coming.append((lag, held)) }
            held = 0
        }

        func tick() {
            coming = coming.map { ($0.ticks - 1, $0.bytes) }
            freeBytes += coming.filter { $0.ticks <= 0 }.map(\.bytes).reduce(0, +)
            coming.removeAll { $0.ticks <= 0 }
            guard freeBytes < low, purgeable > 0 else { return }
            let bytes = min(given, purgeable)
            purgeable -= bytes
            freeBytes += bytes
        }
    }

    /// The tests' clock, which moves only as making room pauses.
    private final class Clock {
        let disk: Disk
        var time = Date(timeIntervalSinceReferenceDate: 0)
        var ticks = 0

        init(_ disk: Disk) { self.disk = disk }

        func now() -> Date { time }

        func pause(_ seconds: TimeInterval) async {
            time += seconds
            ticks += 1
            disk.tick()
        }
    }

    private func make(_ disk: Disk, needed: Int64 = CartoucheGameRoomMakingTests.needed,
                      available: Int64? = CartoucheGameRoomMakingTests.available,
                      stop: @escaping (Clock) -> Bool = { _ in false }) async -> (CartoucheGameRoom.Making, Clock) {
        let clock = Clock(disk)
        let making = await CartoucheGameRoom.makeRoom(needed: needed, available: available, on: disk,
                                                      now: clock.now, pause: clock.pause, stop: { stop(clock) })
        return (making, clock)
    }

    /// Enough free: nothing is tried.
    func testEnoughFreeTriesNothing() async {
        let disk = Disk(free: 12 * Self.gigabyte, purgeable: 36 * Self.gigabyte)
        let (making, clock) = await make(disk)
        XCTAssertEqual(making.made, .enough)
        XCTAssertEqual(making.freed, 0)
        XCTAssertEqual(disk.reserves, 0)
        XCTAssertEqual(clock.ticks, 0)
    }

    /// iOS counts nothing it could purge, or too little to matter: nothing
    /// is tried, and the warning comes at once.
    func testNothingIOSCouldPurgeTriesNothing() async {
        for available in [nil, Self.free, Self.free + Self.gigabyte] {
            let disk = Disk(free: Self.free, purgeable: 0)
            let (making, clock) = await make(disk, available: available)
            XCTAssertEqual(making.made, .nothing)
            XCTAssertEqual(making.freeAfter, Self.free)
            XCTAssertEqual(disk.reserves, 0)
            XCTAssertEqual(clock.ticks, 0)
        }
    }

    /// iOS purges once its disk is nearly full: the files take what is
    /// free down to the floor, take what iOS frees as it frees it, and go
    /// once what is free and what they hold cover what the game may need,
    /// with the slack. Free never falls under the floor.
    func testIOSPurgesOnceTheDiskIsNearlyFull() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte)
        let (making, clock) = await make(disk)
        XCTAssertEqual(making.made, .enough)
        XCTAssertEqual(making.freeBefore, Self.free)
        XCTAssertGreaterThanOrEqual(making.freeAfter, Self.needed + CartoucheGameRoom.Pace().slack)
        XCTAssertEqual(making.freed, making.freeAfter - Self.free)
        XCTAssertEqual(disk.lowest, CartoucheGameRoom.Pace().floor)
        XCTAssertEqual(disk.held, 0)
        XCTAssertEqual(disk.freeBytes, making.freeAfter)
        XCTAssertLessThan(clock.ticks, 8)
        XCTAssertEqual(making.seconds, Double(clock.ticks) * CartoucheGameRoom.Pace().tick)
    }

    /// iOS frees less than the game may need: Cartouche waits a moment
    /// more, then gives up, the files gone, with what iOS freed.
    func testIOSFreesLessThanNeeded() async {
        let disk = Disk(free: Self.free, purgeable: 2 * Self.gigabyte)
        let (making, _) = await make(disk)
        XCTAssertEqual(making.made, .short)
        XCTAssertEqual(making.freed, 2 * Self.gigabyte)
        XCTAssertEqual(disk.held, 0)
        XCTAssertGreaterThanOrEqual(making.seconds, CartoucheGameRoom.Pace().patience)
        XCTAssertLessThan(making.seconds, CartoucheGameRoom.Pace().patience + 1)
    }

    /// iOS counts room it does not free: Cartouche gives up after a few
    /// seconds without anything freed, and does not wait for blocks that
    /// came back already.
    func testIOSFreesNothing() async {
        let disk = Disk(free: Self.free, purgeable: 0)
        let (making, _) = await make(disk)
        XCTAssertEqual(making.made, .short)
        XCTAssertEqual(making.freed, 0)
        XCTAssertEqual(making.freeAfter, Self.free)
        XCTAssertEqual(disk.held, 0)
        XCTAssertEqual(disk.lowest, CartoucheGameRoom.Pace().floor)
        XCTAssertEqual(making.seconds, CartoucheGameRoom.Pace().patience)
    }

    /// iOS frees slowly: Cartouche gives up at its limit, the files gone.
    func testALongPurgeStopsAtTheLimit() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte, given: 32 * Self.megabyte)
        let (making, _) = await make(disk)
        XCTAssertEqual(making.made, .short)
        XCTAssertEqual(making.seconds, CartoucheGameRoom.Pace().limit)
        XCTAssertGreaterThan(making.freed, Self.gigabyte)
        XCTAssertEqual(disk.held, 0)
    }

    /// The blocks of the files come back a moment after they go: Cartouche
    /// waits for them, a few seconds at most.
    func testTheBlocksComeBackAMomentLater() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte)
        disk.lag = 3
        let (making, _) = await make(disk)
        XCTAssertEqual(making.made, .enough)
        XCTAssertGreaterThanOrEqual(making.freeAfter, Self.needed)
    }

    /// A disk that refuses Cartouche a file it has room for: no waiting.
    func testARefusedFileGivesUpAtOnce() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte)
        disk.refuses = true
        let (making, clock) = await make(disk)
        XCTAssertEqual(making.made, .failed)
        XCTAssertEqual(disk.reserves, 1)
        XCTAssertEqual(clock.ticks, 0)
        XCTAssertEqual(making.freeBefore, Self.free)
    }

    /// The free space cannot be read: nothing is tried.
    func testAnUnreadableDiskTriesNothing() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte)
        disk.unreadable = true
        let (making, clock) = await make(disk)
        XCTAssertEqual(making.made, .failed)
        XCTAssertEqual(disk.reserves, 0)
        XCTAssertEqual(clock.ticks, 0)
    }

    /// The player leaves Cartouche: it gives up at once, and the files go
    /// with it, whatever iOS does next.
    func testLeavingCartoucheGivesUpAtOnce() async {
        let disk = Disk(free: Self.free, purgeable: 40 * Self.gigabyte, given: 32 * Self.megabyte)
        let (making, clock) = await make(disk, stop: { $0.ticks >= 2 })
        XCTAssertEqual(making.made, .short)
        XCTAssertEqual(clock.ticks, 2)
        XCTAssertEqual(disk.held, 0)
        XCTAssertEqual(disk.freeBytes, making.freeAfter)
    }

    /// The files always go, however making room ends.
    func testTheFilesAlwaysGo() async {
        for disk in [Disk(free: 12 * Self.gigabyte, purgeable: 0), Disk(free: Self.free, purgeable: 0),
                     Disk(free: Self.free, purgeable: 40 * Self.gigabyte)] {
            _ = await make(disk)
            XCTAssertGreaterThanOrEqual(disk.releases, 1)
            XCTAssertEqual(disk.held, 0)
        }
    }

    /// What the measurements tell: gigabytes to a tenth, what iOS freed and
    /// how long only when Cartouche tried.
    func testTheMeasurements() {
        let tried = CartoucheGameRoom.Making(made: .enough, freeBefore: Self.free, freeAfter: 23 * Self.gigabyte / 2,
                                             seconds: 1.04)
        XCTAssertEqual(CartoucheGameRoom.fields(needed: Self.needed, free: Self.free, available: Self.available,
                                                making: tried, warned: false, anyway: false),
                       ["needed": .number(11), "free": .number(7.5), "available": .number(48), "made": .text("enough"),
                        "freed": .number(4), "seconds": .number(1), "warned": .flag(false), "anyway": .flag(false)])
        let skipped = CartoucheGameRoom.Making(made: .skipped, freeBefore: Self.free, freeAfter: Self.free, seconds: 0)
        XCTAssertEqual(CartoucheGameRoom.fields(needed: Self.needed, free: Self.free, available: nil,
                                                making: skipped, warned: false, anyway: true),
                       ["needed": .number(11), "free": .number(7.5), "made": .text("skipped"), "warned": .flag(false),
                        "anyway": .flag(true)])
        XCTAssertEqual(CartoucheGameRoom.gigabytes(1_288_490_189), 1.2)
        XCTAssertEqual(CartoucheGameRoom.event, "game.roomShort")
    }

    // MARK: The files on the disk

    /// Cartouche's files hold what they are asked, each step in a file of
    /// its own, in a folder of their own, which goes with them.
    func testTheFilesHoldTheDiskAndGo() throws {
        let files = try XCTUnwrap(CartoucheGameRoom.RoomFiles(in: folder))
        let room = folder.appendingPathComponent(CartoucheGameRoom.RoomFiles.folderName)
        XCTAssertNotNil(files.free())
        XCTAssertEqual(files.reserve(4 * Self.megabyte), 4 * Self.megabyte)
        XCTAssertEqual(files.reserve(12 * Self.megabyte), 12 * Self.megabyte)
        XCTAssertEqual(files.reserve(8 * Self.megabyte), 12 * Self.megabyte)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: room.path).sorted(), ["0", "1"])
        files.release()
        XCTAssertFalse(FileManager.default.fileExists(atPath: room.path))
        XCTAssertNil(files.reserve(16 * Self.megabyte))
        XCTAssertNotNil(files.free())
        files.release()
    }

    /// More than the disk has: none of it, and no file left.
    func testTheFilesTakeAllOrNothing() throws {
        let files = try XCTUnwrap(CartoucheGameRoom.RoomFiles(in: folder))
        let room = folder.appendingPathComponent(CartoucheGameRoom.RoomFiles.folderName)
        let free = try XCTUnwrap(files.free())
        XCTAssertNil(files.reserve(free + 64 * Self.gigabyte))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: room.path), [])
        files.release()
    }

    /// Files a Cartouche iOS ended while it made room left: the next go
    /// first, and Cartouche takes them away as it opens.
    func testLeftoverFilesGo() throws {
        let room = folder.appendingPathComponent(CartoucheGameRoom.RoomFiles.folderName)
        try FileManager.default.createDirectory(at: room, withIntermediateDirectories: false)
        try Data([1]).write(to: room.appendingPathComponent("0"))
        let files = try XCTUnwrap(CartoucheGameRoom.RoomFiles(in: folder))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: room.path), [])
        XCTAssertEqual(files.reserve(Self.megabyte), Self.megabyte)
        files.release()
        try FileManager.default.createDirectory(at: room, withIntermediateDirectories: false)
        try Data([1]).write(to: room.appendingPathComponent("0"))
        CartoucheGameRoom.RoomFiles.removeLeftover(in: folder)
        XCTAssertFalse(FileManager.default.fileExists(atPath: room.path))
        CartoucheGameRoom.RoomFiles.removeLeftover(in: folder)
    }

    /// On the disk the tests run on, with more free than the game needs:
    /// nothing tried, no file left.
    func testEnoughOnTheDisk() async throws {
        let files = try XCTUnwrap(CartoucheGameRoom.RoomFiles(in: folder))
        let making = await CartoucheGameRoom.makeRoom(needed: Self.megabyte, available: nil, on: files, pause: { _ in })
        XCTAssertEqual(making.made, .enough)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(CartoucheGameRoom.RoomFiles.folderName).path))
    }
}
