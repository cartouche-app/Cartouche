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
//  through SharedRun goes on to its end whoever stops waiting for it.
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
            XCTAssertEqual((error as? EngineFailure)?.message, "exit 15")
        }
        // Stopped as it had answered: its answer.
        let answered = RunResult(status: 0, output: Data("{\"api\":1,\"followed\":true}\n".utf8), stopped: true)
        XCTAssertEqual(try Engine.decode(FollowAnswer.self, from: answered).followed, true)
    }

    /// A look that ended without an answer: where it was, for the measurements,
    /// from the lines it wrote of it (cartouche_builder/news.py, whose
    /// test_news.py checks that they are these), which are no words for the
    /// player.
    func testALookThatEndedWithoutAnAnswerSaysWhereItWas() throws {
        let said = #"""
            Downloading nxnative…
            {"at": "engine.git", "name": ""}
            {"at": "library.folder", "name": "Switch/Kart"}
            """#
        func failure(_ errors: String, timedOut: Bool = true) -> EngineFailure? {
            do {
                _ = try Engine.decode(Library.self, from: RunResult(status: SIGTERM, errors: Data(errors.utf8), timedOut: timedOut))
            } catch {
                return error as? EngineFailure
            }
            return nil
        }
        let silent = failure(said + "\n")
        XCTAssertEqual(silent?.kind, "timeout")
        XCTAssertEqual(silent?.message, "Downloading nxnative…")
        XCTAssertEqual(silent?.details.place, "library.folder")
        XCTAssertEqual(silent.map { BuilderTelemetry.fields(of: $0)["where"] }, .text("library.folder"))
        // Ended by something else than its silence, and with nothing more to say.
        let ended = failure(#"{"at": "library.walk", "name": "Kart"}"#, timedOut: false)
        XCTAssertEqual(ended?.kind, "crashed")
        XCTAssertEqual(ended?.message, "exit 15")
        XCTAssertEqual(ended?.details.place, "library.walk")
        // A command that says nothing of where it is: as before.
        XCTAssertEqual(failure("usage: cartouche-builder api")?.message, "usage: cartouche-builder api")
        XCTAssertNil(failure("usage: cartouche-builder api")?.details.place)
    }

    /// A look at the library, or at the storage, lasts as long as it says
    /// where it is.
    func testALookIsStoppedForItsSilenceAlone() async throws {
        let going = #"for i in 1 2 3 4 5 6; do echo '{"at": "library.folder", "name": "Switch"}' >&2; sleep 1; done"#
        let engine = try engine(going + #"; echo '{"api": 1, "games": []}'; exit 0"#)
        engine.silence = 4
        let library = try await engine.library(update: false)
        XCTAssertEqual(library.games.count, 0)

        let silent = try self.engine(#"echo '{"at": "storage.parts", "name": "Kart"}' >&2; exec sleep 30"#)
        silent.silence = 1
        do {
            _ = try await silent.storage()
            XCTFail("a look that says nothing answered")
        } catch {
            XCTAssertEqual((error as? EngineFailure)?.kind, "timeout", "\(error)")
            XCTAssertEqual((error as? EngineFailure)?.details.place, "storage.parts", "\(error)")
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
