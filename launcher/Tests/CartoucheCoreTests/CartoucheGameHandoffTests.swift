//
//  CartoucheGameHandoffTests.swift
//  CartoucheCoreTests
//
//  A game that asks for its next program (Sources/CartoucheGameHandoff.swift):
//  nxnative records it in the game's Documents and ends, and the console,
//  which said the game had closed on its own, starts it again at once
//  (docs/decisions/244.md). The records are as nxnative writes them
//  (dm/host/hle_oe.c, oe_start): the program's index on 4 bytes, then its
//  parameter, in program.bin; the parameter alone, maybe none, in
//  restart_param.bin.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGameHandoffTests: XCTestCase {
    private var documents: URL!
    private let started = Date()

    override func setUpWithError() throws {
        documents = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartoucheGameHandoffTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: documents)
    }

    /// Writes BYTES in the file NAME of the game's Documents, as written at
    /// WRITTEN.
    private func write(_ name: String, _ bytes: [UInt8], at written: Date) throws {
        let url = documents.appendingPathComponent(name)
        try Data(bytes).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: written], ofItemAtPath: url.path)
    }

    private func record() -> CartoucheGameHandoff.Record? {
        CartoucheGameHandoff.record(inDocuments: documents, since: started)
    }

    /// A collection's menu started the game the player picked: program 0,
    /// with the menu's 100 bytes of parameters.
    func testTheProgramASessionRecordedIsAskedFor() throws {
        try write("program.bin", [0, 0, 0, 0] + Array(repeating: 0x2f, count: 100), at: started.addingTimeInterval(55))
        XCTAssertEqual(record(), .program)
    }

    /// A program started without a parameter is its index alone.
    func testAProgramWithoutAParameterIsAskedFor() throws {
        try write("program.bin", [1, 0, 0, 0], at: started.addingTimeInterval(8))
        XCTAssertEqual(record(), .program)
    }

    /// Shorter than an index, nxnative leaves the record alone and starts
    /// the app's first program: nothing asked for.
    func testARecordShorterThanAnIndexAsksForNothing() throws {
        try write("program.bin", [1, 0, 0], at: started.addingTimeInterval(8))
        XCTAssertNil(record())
    }

    /// A game of one program that starts itself again, with its parameter
    /// or without one.
    func testARestartOfTheGamesOneProgramIsAskedFor() throws {
        try write("restart_param.bin", [], at: started.addingTimeInterval(30))
        XCTAssertEqual(record(), .restart)
        try write("restart_param.bin", Array("chapter2".utf8), at: started.addingTimeInterval(31))
        XCTAssertEqual(record(), .restart)
    }

    /// nxnative takes the record away as the game starts: one written
    /// before the session started is not the session's.
    func testARecordFromBeforeTheSessionIsNotItsOwn() throws {
        try write("program.bin", [2, 0, 0, 0], at: started.addingTimeInterval(-1))
        try write("restart_param.bin", [], at: started.addingTimeInterval(-600))
        XCTAssertNil(record())
    }

    /// A game that ended without a record, quit, stopped by iOS or crashed,
    /// asks for nothing.
    func testNoRecordAsksForNothing() {
        XCTAssertNil(record())
        XCTAssertNil(CartoucheGameHandoff.record(inDocuments: documents.appendingPathComponent("missing"), since: started))
    }

    // MARK: Starts for records

    /// Three starts within a minute, as a menu, its game and the menu again
    /// would take; a fourth would be a game that asks as soon as it starts.
    func testAGameGetsThreeStartsWithinAMinute() {
        var starts = CartoucheGameHandoff.Starts()
        let now = Date()
        XCTAssertTrue(starts.allow("game", now: now))
        XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(10)))
        XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(20)))
        XCTAssertFalse(starts.allow("game", now: now.addingTimeInterval(30)))
        XCTAssertFalse(starts.allow("game", now: now.addingTimeInterval(59)))
        // The two refused were no starts: a minute after its first, the
        // game gets one more.
        XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(61)))
    }

    /// A minute later, the first start no longer counts.
    func testAStartCountsForAMinute() {
        var starts = CartoucheGameHandoff.Starts()
        let now = Date()
        for second in [0.0, 10, 20] {
            XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(second)))
        }
        XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(60)))
        XCTAssertFalse(starts.allow("game", now: now.addingTimeInterval(61)))
        XCTAssertTrue(starts.allow("game", now: now.addingTimeInterval(80)))
    }

    /// Each game counts its own starts.
    func testEachGameCountsItsOwnStarts() {
        var starts = CartoucheGameHandoff.Starts()
        let now = Date()
        for second in [0.0, 1, 2] {
            XCTAssertTrue(starts.allow("one", now: now.addingTimeInterval(second)))
        }
        XCTAssertFalse(starts.allow("one", now: now.addingTimeInterval(3)))
        XCTAssertTrue(starts.allow("other", now: now.addingTimeInterval(3)))
    }
}
