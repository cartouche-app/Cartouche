//
//  EngineStopTests.swift
//  BuilderKitTests
//
//  A command of the engine stopped because what asked for it went away. The
//  Storage page measured in its .task, which SwiftUI cancels when the page
//  goes away or is made anew: the engine was sent SIGTERM, the app read its
//  end as a crash and showed "exit 15", and the page measured no more (a
//  player's Mac, Cartouche for Mac 0.5.0 to 0.8.0, 25 November). A stop is
//  now a CancellationError, never the engine's error; and a measurement run
//  through SharedRun goes on to its end whoever stops waiting for it. A
//  command that ends without an answer for another reason says so in the
//  player's words, and a look names the disk that answers no longer.
//

import Foundation
import XCTest
@testable import BuilderKit

final class EngineStopTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("EngineStopTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// An engine whose Python is a script of SHELL's lines, whatever it is asked.
    private func engine(_ shell: String) throws -> Engine {
        let python = folder.appendingPathComponent("python3")
        try Data("#!/bin/sh\n\(shell)\n".utf8).write(to: python)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: python.path)
        return Engine(package: folder, python: python, home: BuilderHome(folder.appendingPathComponent("home", isDirectory: true)))
    }

    func testAStoppedCommandIsACancellationNotTheEnginesError() async throws {
        // What the engine wrote of the Storage page's measurement as the
        // page went away: nothing, and SIGTERM's 15.
        XCTAssertThrowsError(try Engine.decode(StorageAnswer.self, from: RunResult(status: SIGTERM, stopped: true))) { error in
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
        // Ended by a SIGTERM the app did not send: the engine's end, as before.
        XCTAssertThrowsError(try Engine.decode(StorageAnswer.self, from: RunResult(status: SIGTERM))) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "crashed", "\(error)")
            XCTAssertEqual((error as? EngineFailure)?.message, "The Builder stopped before it answered: exit 15")
        }
        // Stopped as it had answered: its answer.
        let answered = RunResult(status: 0, output: Data("{\"api\":1,\"followed\":true}\n".utf8), stopped: true)
        XCTAssertEqual(try Engine.decode(FollowAnswer.self, from: answered).followed, true)
    }

    /// What the app says of a command that ended on ERRORS, without an answer.
    private func failure(_ errors: String, status: Int32 = SIGTERM, timedOut: Bool = true) -> EngineFailure? {
        do {
            _ = try Engine.decode(Library.self, from: RunResult(status: status, errors: Data(errors.utf8), timedOut: timedOut))
        } catch {
            return error as? EngineFailure
        }
        return nil
    }

    /// A look that ended without an answer: what it waited for, in the
    /// player's words, and where it was, for the measurements, from the lines
    /// it wrote of it (cartouche_builder/news.py, whose test_news.py checks
    /// that they are these).
    func testALookThatEndedWithoutAnAnswerSaysWhatItWaitedFor() throws {
        let said = #"""
            Downloading nxnative…
            {"at": "engine.git", "name": ""}
            {"at": "library.folder", "name": "Switch", "disk": ""}

            """#
        // A folder of the Mac's own disk, which only a report does not name.
        let own = try XCTUnwrap(failure(said + #"{"at": "library.folder", "name": "Switch/Kart", "disk": ""}"# + "\n"))
        XCTAssertEqual(own.kind, "timeout")
        XCTAssertEqual(own.details.place, "library.folder")
        XCTAssertEqual(BuilderTelemetry.fields(of: own)["where"], .text("library.folder"))
        let words = "“Switch/Kart” took too long to read, so Cartouche stopped. If it is in iCloud Drive, download it in the Finder; "
            + "if macOS asks for access to its folder, allow it. Then try again."
        XCTAssertEqual(own.message, words)
        let problem = BuilderProblem(own, message: words, step: "library")
        XCTAssertTrue(problem.message.hasPrefix("“…” took too long to read, so"), problem.message)
        XCTAssertFalse(problem.line.contains("Kart"), problem.line)
        // A NAS, or a drive.
        let nas = try XCTUnwrap(failure(said + #"{"at": "ipa.read_info", "name": "Kart.ipa", "disk": "My NAS"}"# + "\n"))
        XCTAssertEqual(nas.message, "The disk “My NAS” stopped answering. Check that it is connected, then try again.")
        XCTAssertEqual(BuilderProblem(nas, message: nas.message, step: "library").message, nas.message)
        XCTAssertEqual(nas.details.place, "ipa.read_info")
        // What asks no disk, or more than one, and what is no look, stopped by
        // its own limit: never what it said of its progress.
        let late = "The Builder took too long to answer, so Cartouche stopped it. Try again."
        for errors in [said + #"{"at": "planner.plan", "name": "Mario Kart World"}"#, "Downloading nxnative…\n", ""] {
            XCTAssertEqual(failure(errors)?.message, late, errors)
            XCTAssertEqual(failure(errors)?.kind, "timeout")
        }
    }

    /// One that ended by itself says why, on its last line; a look that was
    /// killed says nothing after where it was.
    func testACrashSaysItsLastLine() throws {
        let killed = try XCTUnwrap(failure("Downloading nxnative…\n" + #"{"at": "library.walk", "name": "Kart", "disk": "My NAS"}"# + "\n", status: 9, timedOut: false))
        XCTAssertEqual(killed.kind, "crashed")
        XCTAssertEqual(killed.message, "The Builder stopped before it answered: exit 9")
        XCTAssertEqual(killed.details, FailureDetails(place: "library.walk"))
        XCTAssertEqual(killed.exit, 9)
        let broken = try XCTUnwrap(failure("""
            Traceback (most recent call last):
              File "/Applications/Cartouche.app/Contents/Resources/engine/cartouche_builder/cli.py", line 30, in <module>
            ImportError: cannot import name 'news'

            """, status: 1, timedOut: false))
        XCTAssertEqual(broken.message, "The Builder stopped before it answered: ImportError: cannot import name 'news'")
        XCTAssertEqual(broken.details, FailureDetails(exception: "ImportError"))
    }

    /// A look at the library, or at the storage, lasts as long as it says
    /// where it is.
    func testALookIsStoppedForItsSilenceAlone() async throws {
        let going = #"for i in 1 2 3 4 5 6; do echo '{"at": "library.folder", "name": "Switch"}' >&2; sleep 1; done"#
        let engine = try engine(going + #"; echo '{"api": 1, "games": []}'; exit 0"#)
        engine.silence = 4
        let library = try await engine.library(update: false)
        XCTAssertEqual(library.games.count, 0)

        let silent = try self.engine(#"echo '{"at": "storage.parts", "name": "Kart", "disk": "My NAS"}' >&2; exec sleep 30"#)
        silent.silence = 1
        do {
            _ = try await silent.storage()
            XCTFail("a look that says nothing answered")
        } catch {
            XCTAssertEqual((error as? EngineFailure)?.kind, "timeout", "\(error)")
            XCTAssertEqual((error as? EngineFailure)?.details.place, "storage.parts", "\(error)")
            XCTAssertTrue(error.localizedDescription.contains("“My NAS”"), "\(error)")
        }
    }

    func testTheStorageMeasuredInATaskCancelledIsNoError() async throws {
        let engine = try engine("exec sleep 30")
        let measuring = Task { try await engine.storage() }
        try await Task.sleep(nanoseconds: 500_000_000)
        let asked = Date()
        measuring.cancel()
        do {
            _ = try await measuring.value
            XCTFail("a measurement stopped half-way answered")
        } catch {
            XCTAssertTrue(error is CancellationError, "the player read: \(error.localizedDescription)")
        }
        XCTAssertLessThan(Date().timeIntervalSince(asked), 15)
    }

    func testAMeasurementGoesOnWhenItsPageStopsWaiting() async throws {
        let engine = try engine("sleep 1; echo '{\"api\":1,\"followed\":true}'")
        let shared = await SharedRun<String>()
        let runs = Counter()
        let measure: @MainActor () async -> String = {
            runs.add()
            do {
                try await engine.follow("0100000000010000", true)
                return "answered"
            } catch {
                return error is CancellationError ? "stopped" : "failed: \(error)"
            }
        }
        // The page's .task, cancelled as the page goes away.
        let page = Task { await shared.run(measure) }
        try await Task.sleep(nanoseconds: 300_000_000)
        page.cancel()
        // The page made anew, asking again as the first still runs: it waits
        // for that one, which nothing stopped.
        let again = Task { await shared.run(measure) }
        let first = await page.value
        let second = await again.value
        XCTAssertEqual(first, "answered")
        XCTAssertEqual(second, "answered")
        XCTAssertEqual(runs.count, 1)
        let running = await shared.isRunning
        XCTAssertFalse(running)
        // Once ended, a new call measures again.
        let third = await shared.run(measure)
        XCTAssertEqual(third, "answered")
        XCTAssertEqual(runs.count, 2)
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func add() {
        lock.lock()
        value += 1
        lock.unlock()
    }
}
