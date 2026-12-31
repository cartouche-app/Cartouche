//
//  CartoucheGameCrashTests.swift
//  CartoucheCoreTests
//
//  A game that crashed (Sources/CartoucheGameCrash.swift), as nxnative says
//  it: in the session's events, and in the crash line of the game's log.
//  The console said of it only that it had closed on its own. The lines
//  are nxnative's (dm/host/crash.c, at its commit 65ef5cb1) and the events
//  those it documents (docs/frontends.md); the addresses, times and
//  processes are made up.
//

import XCTest
@testable import CartoucheCore

final class CartoucheGameCrashTests: XCTestCase {
    private var home: URL!
    private let started = Date(timeIntervalSinceNow: -600)

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartoucheGameCrashTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    private func write(_ text: String, at path: String, seconds: TimeInterval) throws {
        let url = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: started.addingTimeInterval(seconds)], ofItemAtPath: url.path)
    }

    /// The log of a session, last written SECONDS after it started.
    private func writeLog(_ lines: [String], seconds: TimeInterval = 20) throws {
        try write((["boot: game language en-US", "[dm] >>> nnosInitialize"] + lines).joined(separator: "\n") + "\n",
                  at: "Documents/log.txt", seconds: seconds)
    }

    /// The events of a session of the process PID, started STARTEDAT
    /// seconds after Cartouche started it, and its end, if END tells one.
    private func events(pid: Int = 4021, startedAt: TimeInterval = 1, end: String? = nil) -> String {
        let time = started.timeIntervalSince1970 + startedAt
        var lines = String(format: "{\"schema\":1,\"ev\":\"start\",\"t\":%.3f,\"pid\":%d}\n", time, pid)
        if let end {
            lines += String(format: "{\"schema\":1,\"ev\":\"end\",\"t\":%.3f,\"pid\":%d,%@}\n", time + 9, pid, end as NSString)
        }
        return lines
    }

    private func writeEvents(_ text: String) throws {
        try write(text, at: CartoucheSessionEvents.file, seconds: 20)
    }

    private var crash: CartoucheGameCrash? { CartoucheGameCrash.of(home: home, since: started) }

    /// The crash line, and what follows it: the registers, what they point
    /// at, the backtrace and the threads.
    private static let line = "[dm] CRASH sig=11 addr=0x10 pc=main+0x1a2b3c lr=main+0x1a2b10 sp=0x16f0a2b40"
    private static let after = (0..<29).map { "[dm] *x\($0): 0x1 0x2 0x3 0x4 0x5 0x6" }
        + ["[dm] bt: main+0x1a2b3c main+0x90 nnSdk+0x44"]
        + (0..<60).map { "[dm] host thread 0x\(String($0, radix: 16)): running, main+0x\(String($0 * 64, radix: 16))" }

    // MARK: What nxnative tells

    func testASignalAndWhereItCrashed() throws {
        try writeEvents(events(end: "\"outcome\":\"crash\",\"sig\":11"))
        try writeLog(["[dm] fps 60.0", Self.line] + Self.after)
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "crash", signal: 11, place: "main+0x1a2b3c"))
        XCTAssertEqual(crash?.words, "signal 11 at main+0x1a2b3c")
    }

    /// The line where it crashed stands far above the last ones: a game has
    /// hundreds of threads, and each says where it was.
    func testTheCrashLineIsFoundAboveALongDump() throws {
        try writeEvents(events(end: "\"outcome\":\"crash\",\"sig\":11"))
        let threads = (0..<1_500).map { "[dm] host thread 0x\(String($0, radix: 16)): waiting, bt: nnSdk+0x1200 nnSdk+0x1f40 main+0x\(String($0 * 16, radix: 16))" }
        try writeLog([Self.line] + threads)
        XCTAssertEqual(crash?.place, "main+0x1a2b3c")
    }

    /// Several threads crash at once: the first line is the crash's.
    func testTheFirstCrashLineIsTheCrash() throws {
        try writeLog([Self.line, "[dm] CRASH sig=10 pc=nnSdk+0x44 lr=nnSdk+0x40"])
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "crash", signal: 11, place: "main+0x1a2b3c"))
    }

    func testAStopOfNxnativesHasItsExitCode() throws {
        try writeEvents(events(end: "\"outcome\":\"crash\",\"exit_code\":42"))
        try writeLog(["[dm] svcBreak(0x80000000)"])
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "crash", exitCode: 42))
        XCTAssertEqual(crash?.words, "stopped by nxnative, exit code 42")
    }

    /// The GPU taken away: iOS then aborts the game, and that crash line is
    /// not what ended it.
    func testTheGPUTakenAway() throws {
        try writeEvents(events(end: "\"outcome\":\"gpu_lost\""))
        try writeLog(["[dm] CRASH sig=6 pc=libsystem_kernel.dylib+0x9 lr=0x1"])
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "gpu_lost"))
        XCTAssertEqual(crash?.words, "iOS ran none of its GPU work any more")
    }

    /// A game that did not get to run writes an end without a start.
    func testAGameThatDidNotGetToRun() throws {
        let time = started.timeIntervalSince1970 + 1
        try writeEvents(String(format: "{\"schema\":1,\"ev\":\"end\",\"t\":%.3f,\"pid\":4021,\"outcome\":\"boot_failed\"}\n", time))
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "boot_failed"))
        XCTAssertEqual(crash?.words, "before the game ran")
    }

    /// A game built before nxnative's events: its log alone says it.
    func testAnOlderBuildSaysItInItsLog() throws {
        try writeLog([Self.line] + Self.after)
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "crash", signal: 11, place: "main+0x1a2b3c"))
        try writeLog(["[dm] CRASH sig=4 (stderr held for 1 s, no dump) pc=0x1a2b lr=0x1"])
        XCTAssertEqual(crash, CartoucheGameCrash(outcome: "crash", signal: 4), "an address alone says nothing")
        XCTAssertEqual(crash?.words, "signal 4")
    }

    // MARK: What is no crash

    func testAGameIOSStoppedOrThePlayerQuitDidNotCrash() throws {
        XCTAssertNil(crash, "nothing said")
        try writeLog(["[dm] fps 60.0"])
        try writeEvents(events())
        XCTAssertNil(crash, "a start without an end: iOS stopped it")
        try writeEvents(events(end: "\"outcome\":\"quit\""))
        XCTAssertNil(crash)
        // What a game writes as it quits, once its GPU work is over.
        try writeLog([Self.line])
        XCTAssertNil(crash, "nxnative says that it quit")
        // An end of a kind nxnative does not write yet.
        try writeEvents(events(end: "\"outcome\":\"paused\""))
        XCTAssertNil(crash)
    }

    /// The crash of the session before is not this one's.
    func testTheCrashOfTheSessionBefore() throws {
        try writeLog([Self.line], seconds: -20)
        try writeEvents(events(startedAt: -400, end: "\"outcome\":\"crash\",\"sig\":11"))
        XCTAssertNil(crash)
        try writeEvents(events(startedAt: -400, end: "\"outcome\":\"crash\",\"sig\":11") + events(pid: 4090))
        XCTAssertNil(crash, "this one started, and iOS stopped it")
    }
}
