//
//  CartoucheHomeInPlaceTests.swift
//  CartoucheCoreTests
//
//  What Cartouche tells its code in the process of a game started in its
//  place, which shows the game's Home button there, and what it reads back
//  from it (Sources/CartoucheHomeInPlace.swift, decision 247): the words of
//  the button and of its screen, written before each start, with how to
//  bring the button back until the player was told; the pauses the game
//  recorded, each told once, how the player asked for Cartouche, how each
//  ended, and how long Cartouche took to open again after the player went
//  back to it. The game's own code is tested in the launcher's harness
//  (launcher/Harness/Tests/InPlaceHomeTests.swift).
//
//  Without them, the button and its screen speak English whatever
//  Cartouche speaks, and nothing says whether Cartouche opens again as the
//  player goes back to it.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheHomeInPlaceTests: XCTestCase {
    private var home: URL!

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    private func words(fades: String?) -> CartoucheHomeInPlace.Words {
        .init(back: "Revenir à Cartouche", message: "En pause.", resume: "Reprendre", leaving: "Ouverture de Cartouche…",
              saving: "Le jeu sauvegarde.", sticks: "Enfoncez les deux sticks.", fades: fades)
    }

    /// The files the game's process reads and writes
    /// (CartoucheInPlaceHome.m), beside Cartouche's others there, apart
    /// from the pause's for its controller.
    func testTheFilesAreInTheGamesDataFolderBesideCartouchesOthers() {
        XCTAssertEqual(CartoucheHomeInPlace.file, "Library/Cartouche/HomeInPlace.plist")
        XCTAssertEqual(CartoucheHomeInPlace.recordFile, "Library/Cartouche/HomesInPlace.plist")
        XCTAssertNotEqual(CartoucheHomeInPlace.recordFile, CartoucheControllerPauseInPlace.recordFile)
    }

    func testTheStartWritesTheButtonsWords() throws {
        try CartoucheHomeInPlace.write(game: "Stardew Valley", words: words(fades: "Touchez juste en dessous."), home: home)
        let written = try XCTUnwrap(CartoucheHomeInPlace.written(home: home))
        XCTAssertEqual(written["game"] as? String, "Stardew Valley")
        XCTAssertEqual(written["back"] as? String, "Revenir à Cartouche")
        XCTAssertEqual(written["message"] as? String, "En pause.")
        XCTAssertEqual(written["resume"] as? String, "Reprendre")
        XCTAssertEqual(written["leaving"] as? String, "Ouverture de Cartouche…")
        XCTAssertEqual(written["saving"] as? String, "Le jeu sauvegarde.")
        XCTAssertEqual(written["sticks"] as? String, "Enfoncez les deux sticks.")
        XCTAssertEqual(written["fades"] as? String, "Touchez juste en dessous.")

        // The player was told how to bring the button back: the next start
        // no longer says it.
        try CartoucheHomeInPlace.write(game: "Stardew Valley", words: words(fades: nil), home: home)
        XCTAssertNil(try XCTUnwrap(CartoucheHomeInPlace.written(home: home))["fades"])
    }

    func testWithoutAFileNothingIsWritten() {
        XCTAssertNil(CartoucheHomeInPlace.written(home: home))
    }

    private let first = Date(timeIntervalSince1970: 1_798_000_000)

    private func writeRecord(_ entries: [[String: Any]]) throws {
        let url = home.appendingPathComponent(CartoucheHomeInPlace.recordFile)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: entries, format: .binary, options: 0)
        try data.write(to: url)
    }

    func testThePausesRecordedAreReadInTheirOrderWithWhoAskedAndHowTheyEnded() throws {
        try writeRecord([
            ["paused": first, "seconds": 12.4, "ending": "resume", "by": "button"],
            ["paused": first.addingTimeInterval(600), "seconds": 3.0, "ending": "left", "by": "sticks"],
            // The game ended in it, its last reading 45 seconds in.
            ["paused": first.addingTimeInterval(900), "seconds": 45.0, "by": "controller"],
            // Not a pause.
            ["seconds": 2.0, "ending": "resume", "by": "button"],
            // A way a later Cartouche brought.
            ["paused": first.addingTimeInterval(1200), "seconds": 1.0, "ending": "resume", "by": "voice"],
        ])
        let pauses = CartoucheHomeInPlace.record(home: home)
        XCTAssertEqual(pauses.map(\.paused), [0, 600, 900, 1200].map { first.addingTimeInterval($0) })
        XCTAssertEqual(pauses.map(\.way), [.button, .sticks, .controller, nil])
        XCTAssertEqual(pauses.map(\.ending), [.resume, .left, .ended, .resume])
        XCTAssertEqual(pauses.map(\.seconds), [12.4, 3.0, 45.0, 1.0])
    }

    func testEachPauseIsToldOnce() throws {
        try writeRecord([["paused": first, "seconds": 5.0, "ending": "left", "by": "button"]])
        XCTAssertEqual(CartoucheHomeInPlace.take(home: home).count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent(CartoucheHomeInPlace.recordFile).path))
        XCTAssertEqual(CartoucheHomeInPlace.take(home: home), [])
    }

    func testARecordThatIsNoListTellsNothing() throws {
        let url = home.appendingPathComponent(CartoucheHomeInPlace.recordFile)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not a list".utf8).write(to: url)
        XCTAssertEqual(CartoucheHomeInPlace.record(home: home), [])
        XCTAssertEqual(CartoucheHomeInPlace.take(home: home), [])
    }

    /// Whether Cartouche opened again by itself, which no iPhone of ours
    /// tried as it came: a few seconds after the player went back to it, or
    /// as they opened it again later.
    func testCartoucheOpenAgainIsCountedFromWhenThePlayerWentBackToIt() {
        let left = CartoucheHomeInPlace.Recorded(paused: first, way: .button, ending: .left, seconds: 10)
        XCTAssertEqual(left.reopened(now: first.addingTimeInterval(13)), 3)
        XCTAssertEqual(left.reopened(now: first.addingTimeInterval(5)), 0, "a clock that went back")
        for ending in [CartoucheHomeInPlace.Ending.resume, .ended] {
            let other = CartoucheHomeInPlace.Recorded(paused: first, way: .button, ending: ending, seconds: 10)
            XCTAssertNil(other.reopened(now: first.addingTimeInterval(13)))
        }
    }

    func testTheMeasurementsSayHowItWasAskedForHowItEndedAndHowLongCartoucheTookToOpen() {
        func fields(_ way: CartoucheHomeInPlace.Way?, _ ending: CartoucheHomeInPlace.Ending, _ seconds: TimeInterval,
                    openedAfter: TimeInterval) -> [String: CartoucheTelemetryValue] {
            CartoucheHomeInPlace.fields(of: .init(paused: first, way: way, ending: ending, seconds: seconds),
                                        now: first.addingTimeInterval(seconds + openedAfter))
        }
        XCTAssertEqual(fields(.button, .left, 4.2, openedAfter: 2.6),
                       ["by": .text("button"), "ended": .text("left"), "seconds": .number(4), "reopened": .number(3)])
        XCTAssertEqual(fields(.controller, .left, 4, openedAfter: 86_400)["reopened"], .number(3600), "an hour at most")
        XCTAssertEqual(fields(.sticks, .resume, 30, openedAfter: 500),
                       ["by": .text("sticks"), "ended": .text("resume"), "seconds": .number(30)])
        XCTAssertEqual(fields(nil, .ended, 45, openedAfter: 9), ["ended": .text("ended"), "seconds": .number(45)])
    }

    func testTheJournalSaysHowEachPauseWentOn() {
        func note(_ way: CartoucheHomeInPlace.Way?, _ ending: CartoucheHomeInPlace.Ending) -> String {
            CartoucheHomeInPlace.note(.init(paused: first, way: way, ending: ending, seconds: 12.4),
                                      game: "Stardew Valley", now: first.addingTimeInterval(15))
        }
        XCTAssertEqual(note(.button, .resume),
                       "Stardew Valley: in Cartouche's place, its Home button paused the game; Resume after 12 s")
        XCTAssertEqual(note(.controller, .left),
                       "Stardew Valley: in Cartouche's place, the controller's Home button paused the game; "
                       + "back to Cartouche after 12 s, which ended the game; Cartouche open again 3 s later")
        XCTAssertEqual(note(.sticks, .ended),
                       "Stardew Valley: in Cartouche's place, both sticks held paused the game; "
                       + "the game ended in it, 12 s or more after it began")
        XCTAssertEqual(note(nil, .resume),
                       "Stardew Valley: in Cartouche's place, an unknown way paused the game; Resume after 12 s")
    }
}
