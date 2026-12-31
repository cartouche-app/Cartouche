//
//  CartoucheGameExitTests.swift
//  CartoucheCoreTests
//
//  A game that quit by itself (Sources/CartoucheGameExit.swift): by
//  nxnative's Quit Game or another build's own button, by its own exit, or
//  for its next program. The console said to the player who had just quit
//  a game by its own button that it had closed on its own. The log's lines
//  are nxnative's (dm/host/hle_lifecycle.c, hle_svc.c, hle_oe.c,
//  front_ios.m) and the events those it documents (docs/frontends.md, at
//  its commit 65ef5cb1); the games, times and processes are made up.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGameExitTests: XCTestCase {
    private var home: URL!
    private let started = Date(timeIntervalSinceNow: -600)

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartoucheGameExitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    /// Writes TEXT at PATH in the game's data folder, as written SECONDS
    /// after the session started.
    private func write(_ text: String, at path: String, seconds: TimeInterval = 300) throws {
        let url = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: started.addingTimeInterval(seconds)], ofItemAtPath: url.path)
    }

    private func writeLog(_ lines: String..., seconds: TimeInterval = 300) throws {
        try write((["boot: game language en-US", "[dm] >>> nnosInitialize"] + lines).joined(separator: "\n") + "\n",
                  at: "Documents/log.txt", seconds: seconds)
    }

    /// One session's lines, its process PID, started a second after
    /// Cartouche started it and ended with OUTCOME, or not yet.
    private func events(pid: Int = 4021, startedAt: TimeInterval = 1, outcome: String? = nil, _ more: String = "") -> String {
        let time = started.timeIntervalSince1970 + startedAt
        var lines = String(format: "{\"schema\":1,\"ev\":\"start\",\"t\":%.3f,\"pid\":%d}\n", time, pid)
        if let outcome {
            lines += String(format: "{\"schema\":1,\"ev\":\"end\",\"t\":%.3f,\"pid\":%d,\"outcome\":\"%@\"%@}\n",
                            time + 299, pid, outcome as NSString, more as NSString)
        }
        return lines
    }

    private func writeEvents(_ text: String) throws {
        try write(text, at: CartoucheSessionEvents.file)
    }

    private var exit: CartoucheGameExit? { CartoucheGameExit.of(home: home, since: started) }

    // MARK: The player's quit

    /// nxnative's Quit Game, in its in-game menu.
    func testNxnativesQuitGameIsThePlayers() throws {
        try writeLog("[dm] received in-game quit: graceful exit", "[dm] [nvn] graphics suspended: in-flight GPU work drained",
                     "[dm] graceful exit done (0.031 s)")
        try writeEvents(events(outcome: "quit"))
        XCTAssertEqual(exit, .player)
    }

    /// A game that iOS stopped as it was quitting wrote no end: the player
    /// had asked for it all the same.
    func testAQuitThatDidNotGetToItsEndIsStillThePlayers() throws {
        try writeLog("[dm] received in-game quit: graceful exit")
        try writeEvents(events())
        XCTAssertEqual(exit, .player)
    }

    /// Another build's own button, whose words are its own, or that ends
    /// the process without a line: the session's events say that it quit.
    func testAnotherBuildsOwnButtonIsThePlayers() throws {
        try writeEvents(events(outcome: "quit"))
        for line in ["[dm] received menu exit: graceful exit", "[dm] received SIGTERM: graceful exit", "[dm] front end: bye"] {
            try writeLog(line)
            XCTAssertEqual(exit, .player, line)
        }
        try FileManager.default.removeItem(at: home.appendingPathComponent("Documents/log.txt"))
        XCTAssertEqual(exit, .player, "no log at all")
    }

    /// The reason stands above what the game still wrote as it quit.
    func testTheReasonIsFoundAboveTheLastLines() throws {
        let compiling = (0..<100).map { "[dm] [nvn-mtl] pipeline archive: \($0) of 100 written as the game quits" }
        try writeLog((["[dm] received in-game quit: graceful exit"] + compiling).joined(separator: "\n"))
        XCTAssertEqual(exit, .player)
    }

    // MARK: The game's own end

    func testAGameThatEndsItsOwnProcessIsNotThePlayers() throws {
        try writeLog("[dm] svcExitProcess: the guest ended the process", "[dm] received svcExitProcess: graceful exit",
                     "[dm] graceful exit done (0.004 s)")
        try writeEvents(events(outcome: "quit"))
        XCTAssertEqual(exit, .game)
    }

    /// Each way a game starts a program, recorded or not.
    func testAGameThatEndsForAProgramIsNotThePlayers() throws {
        try writeEvents(events(outcome: "quit"))
        for call in ["oe::ExecuteProgram", "oe::RestartProgram", "oe::RequestToRelaunchApplication"] {
            try writeLog("[dm] received " + call + ": graceful exit", "[dm] graceful exit done (0.004 s)")
            XCTAssertEqual(exit, .game, call)
        }
    }

    /// Whatever the log says, a session that recorded the game's next
    /// program ended for it, and the console starts it again.
    func testARecordOfTheNextProgramIsTheGames() throws {
        try writeEvents(events(outcome: "quit"))
        try write("\u{1}\0\0\0/launcher:off", at: "Documents/program.bin")
        XCTAssertEqual(exit, .game, "without a log")
        try writeLog("[dm] received the next program: graceful exit")
        XCTAssertEqual(exit, .game, "with words Cartouche does not know")
        try write("\u{1}\0\0\0/launcher:off", at: "Documents/program.bin", seconds: -5)
        XCTAssertEqual(exit, .player, "the record of a session before")
    }

    // MARK: Ended by something else

    /// iOS stops a process without a word: a start without an end.
    func testAGameIOSStoppedDidNotQuit() throws {
        try writeLog("[dm] fps 60.0", "[dm] front end: thermal state → 1 (2617 s after launch)")
        try writeEvents(events())
        XCTAssertNil(exit)
    }

    func testAGameThatCrashedDidNotQuit() throws {
        try writeLog("[dm] *** signal 11 at 0x10", "[dm] host thread 0x3cff: 0")
        for (outcome, more) in [("crash", ",\"sig\":11"), ("crash", ",\"exit_code\":87"), ("gpu_lost", ""), ("boot_failed", "")] {
            try writeEvents(events(outcome: outcome, more))
            XCTAssertNil(exit, outcome + more)
        }
    }

    /// A game built before nxnative wrote its events, and one that says
    /// nothing: the console says what it said before.
    func testNothingSaid() throws {
        XCTAssertNil(exit)
        try writeLog("[dm] fps 60.0")
        XCTAssertNil(exit)
    }

    // MARK: The session before

    /// A game that stopped before it opened its log left the log and the
    /// events of the session before, which the player had quit.
    func testTheQuitOfTheSessionBeforeIsNotThisOnes() throws {
        try writeLog("[dm] received in-game quit: graceful exit", seconds: -20)
        try writeEvents(events(startedAt: -400, outcome: "quit"))
        XCTAssertNil(exit)
        // This one started, and iOS stopped it.
        try writeEvents(events(startedAt: -400, outcome: "quit") + events(pid: 4090))
        XCTAssertNil(exit)
        // This one quit in its turn.
        try writeEvents(events(startedAt: -400, outcome: "crash", ",\"sig\":6") + events(pid: 4090, outcome: "quit"))
        XCTAssertEqual(exit, .player)
    }

    /// Played again at once: the end the session before wrote less than a
    /// second before this start stays its own.
    func testAStartRightAfterAQuitDoesNotTakeItsEnd() throws {
        try writeEvents(events(startedAt: -299.4, outcome: "quit") + events(pid: 4090, startedAt: 0.2))
        XCTAssertNil(exit)
    }
}
