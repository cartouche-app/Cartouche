//
//  CartoucheControllerPauseInPlaceTests.swift
//  CartoucheCoreTests
//
//  What Cartouche tells its code in the process of a game started in its
//  place, which pauses the game as its last controller disconnects, and
//  what it reads back from it (Sources/CartoucheControllerPauseInPlace.swift,
//  decision 207): the player's switch and the screen's words, written
//  before each start; the pauses the game recorded, each told once, how
//  they ended and how long they lasted, a pause the game ended in as such.
//  The game's own code is tested in the launcher's harness
//  (launcher/Harness/Tests/InPlacePauseTests.swift).
//
//  Without them, a game in Cartouche's place plays on under the controls on
//  the screen when its controller goes, and its pauses reach neither the
//  journal nor the measurements.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheControllerPauseInPlaceTests: XCTestCase {
    private var home: URL!

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    /// The files the game's process reads and writes
    /// (CartoucheControllerPauseScreen.m), beside Cartouche's others there.
    func testTheFilesAreInTheGamesDataFolderBesideCartouchesOthers() {
        XCTAssertEqual(CartoucheControllerPauseInPlace.file, "Library/Cartouche/ControllerPause.plist")
        XCTAssertEqual(CartoucheControllerPauseInPlace.recordFile, "Library/Cartouche/ControllerPauses.plist")
    }

    func testTheStartWritesTheSwitchAndTheScreensWords() throws {
        try CartoucheControllerPauseInPlace.write(pauses: true, game: "Stardew Valley",
                                                  message: "En pause : la manette s’est déconnectée.", resume: "Reprendre",
                                                  home: home)
        let written = try XCTUnwrap(CartoucheControllerPauseInPlace.written(home: home))
        XCTAssertEqual(written["pauses"] as? Bool, true)
        XCTAssertEqual(written["game"] as? String, "Stardew Valley")
        XCTAssertEqual(written["message"] as? String, "En pause : la manette s’est déconnectée.")
        XCTAssertEqual(written["resume"] as? String, "Reprendre")

        // The player turned it off: the next start says so.
        try CartoucheControllerPauseInPlace.write(pauses: false, game: "Stardew Valley", message: "Paused", resume: "Resume",
                                                  home: home)
        XCTAssertEqual(CartoucheControllerPauseInPlace.written(home: home)?["pauses"] as? Bool, false)
    }

    private func writeRecord(_ entries: [[String: Any]]) throws {
        let url = home.appendingPathComponent(CartoucheControllerPauseInPlace.recordFile)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: entries, format: .binary, options: 0)
        try data.write(to: url)
    }

    func testThePausesRecordedAreReadInTheirOrderWithHowTheyEnded() throws {
        let first = Date(timeIntervalSince1970: 1_796_000_000)
        try writeRecord([
            ["paused": first, "seconds": 12.4, "ending": "controller"],
            ["paused": first.addingTimeInterval(600), "seconds": 3.0, "ending": "resume"],
            // The game ended in it, its last reading 45 seconds in.
            ["paused": first.addingTimeInterval(900), "seconds": 45.0],
            // Not a pause.
            ["seconds": 2.0, "ending": "controller"],
        ])
        let pauses = CartoucheControllerPauseInPlace.record(home: home)
        XCTAssertEqual(pauses.map(\.paused), [first, first.addingTimeInterval(600), first.addingTimeInterval(900)])
        XCTAssertEqual(pauses.map(\.pause.ending), [.controller, .resume, .ended])
        XCTAssertEqual(pauses.map(\.pause.seconds), [12.4, 3.0, 45.0])
        // As the measurements say them, as behind the console.
        let fields = CartoucheControllerLoss.fields(of: pauses[0].pause)
        XCTAssertEqual(fields["ended"], .text("controller"))
        XCTAssertEqual(fields["seconds"], .number(12))
    }

    func testEachPauseIsToldOnce() throws {
        try writeRecord([["paused": Date(), "seconds": 5.0, "ending": "controller"]])
        XCTAssertEqual(CartoucheControllerPauseInPlace.take(home: home).count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent(CartoucheControllerPauseInPlace.recordFile).path))
        XCTAssertEqual(CartoucheControllerPauseInPlace.take(home: home), [])
    }

    func testARecordThatIsNoListTellsNothing() throws {
        let url = home.appendingPathComponent(CartoucheControllerPauseInPlace.recordFile)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not a list".utf8).write(to: url)
        XCTAssertEqual(CartoucheControllerPauseInPlace.record(home: home), [])
        XCTAssertEqual(CartoucheControllerPauseInPlace.take(home: home), [])
    }

    func testTheJournalSaysHowEachPauseEnded() {
        let paused = Date()
        func note(_ ending: CartoucheControllerLoss.Ending, _ seconds: TimeInterval) -> String {
            CartoucheControllerPauseInPlace.note(.init(paused: paused, pause: .init(ending: ending, seconds: seconds)),
                                                 game: "Stardew Valley")
        }
        XCTAssertEqual(note(.controller, 12.4),
                       "Stardew Valley: in Cartouche's place, no controller for 3 seconds, the game paused; "
                       + "a controller connected after 12 s, the game came back")
        XCTAssertEqual(note(.resume, 3),
                       "Stardew Valley: in Cartouche's place, no controller for 3 seconds, the game paused; "
                       + "Resume after 3 s, the game played on the screen")
        XCTAssertEqual(note(.ended, 45),
                       "Stardew Valley: in Cartouche's place, no controller for 3 seconds, the game paused; "
                       + "the game ended in it, 45 s or more after it began")
    }
}
