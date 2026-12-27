//
//  CrashingTests.swift
//  BuilderKitTests
//
//  A game that a commit of nxnative crashes as it starts (decision 255), as
//  the engine says it (cartouche_builder/crashing.py) and the app shows it:
//  what its page says and what to do, the games due in their order, the
//  notifications, and a build of it from an older commit, in the activity
//  and in the measurements.
//

import Foundation
import XCTest
@testable import BuilderKit

final class CrashingTests: XCTestCase {
    /// Its IPA crashes, nxnative having fixed it since.
    private let fixed = GameCrashing(ipa: true)
    /// The newest commit crashes it, its own builds running.
    private let newest = GameCrashing(newest: true, older: "9e41b7c05d2a")

    private func game(_ crashing: GameCrashing?, id: String = "01004D300C5AE000", name: String = "Kirby and the Forgotten Land",
                      state: GameState = .due, reasons: [String] = ["crashing"], built: Bool = true, ios: Bool = true, mac: Bool = false) -> Game {
        let build = GameBuild(commit: "eaa6f5c3a1b2", builtAt: "2026-12-08T20:00:00+00:00")
        var game = Game(titleID: id, name: name, kind: "nup", state: state, reasons: reasons, build: built ? build : nil,
                        platforms: GamePlatforms(ios: ios, mac: mac))
        game.crashing = crashing
        return game
    }

    /// The engine's own answer, one of its games built from a commit that
    /// crashes it, mended since; then what an answer may lack.
    func testWhatTheEngineSaysOfAGameThatCrashes() throws {
        let library = try JSONDecoder().decode(Library.self, from: Fixture.answer("library"))
        let crashing = try XCTUnwrap(library.game("0400C3F00006E000"))
        XCTAssertEqual(crashing.crashing, GameCrashing(ipa: true, mac: false, newest: false, older: ""))
        XCTAssertTrue(crashing.crashes && crashing.dueForCrash)
        XCTAssertFalse(crashing.onlyMacAppCrashes)
        XCTAssertEqual(library.games.filter { $0.crashing != nil }.map(\.titleID), ["0400C3F00006E000"])

        func read(_ crashing: String) throws -> GameCrashing? {
            let json = #"{"title_id": "01004D300C5AE000", "name": "Kirby", "state": "due", "crashing": "# + crashing + "}"
            return try JSONDecoder().decode(Game.self, from: Data(json.utf8)).crashing
        }
        XCTAssertEqual(try read(#"{"ipa": false, "mac": true, "newest": true, "older": "9e41b7c05d2a"}"#),
                       GameCrashing(mac: true, newest: true, older: "9e41b7c05d2a"))
        XCTAssertEqual(try read(#"{"ipa": true, "newest": "yes", "older": null}"#), fixed)
        XCTAssertNil(try read("null"))
        XCTAssertNil(try read(#""yes""#))
    }

    /// What its page says first, by what crashes: the game, its IPA or its
    /// Mac app alone, or nxnative's newest commit alone.
    func testWhichOfItsBuildsCrashes() {
        defer { L10n.use("") }
        L10n.use("en")
        XCTAssertEqual(game(fixed).crashingTitle, "This game crashes as it starts")
        XCTAssertEqual(game(GameCrashing(mac: true), ios: false, mac: true).crashingTitle, "This game crashes as it starts")
        XCTAssertEqual(game(GameCrashing(ipa: true, mac: true), mac: true).crashingTitle, "This game crashes as it starts")
        XCTAssertEqual(game(fixed, mac: true).crashingTitle, "Its IPA crashes as it starts")
        let macAlone = game(GameCrashing(mac: true), reasons: ["mac_crashing"], mac: true)
        XCTAssertEqual(macAlone.crashingTitle, "Its Mac app crashes as it starts")
        XCTAssertTrue(macAlone.crashes && macAlone.onlyMacAppCrashes && macAlone.dueForCrash)
        // Its IPA up to date: its Mac app alone is built again.
        XCTAssertTrue(macAlone.dueForMacAppAlone)
        let kept = game(newest, state: .upToDate, reasons: ["up_to_date"])
        XCTAssertEqual(kept.crashingTitle, "The newest nxnative crashes it as it starts")
        XCTAssertFalse(kept.crashes || kept.dueForCrash)

        // Nothing to say: all is well, or its IPA alone is here and runs.
        XCTAssertNil(game(nil).crashingTitle)
        XCTAssertNil(game(nil).crashingText)
        var ipaOnly = game(newest, state: .noSource, reasons: ["no_source"])
        ipaOnly.kind = "ipa"
        XCTAssertNil(ipaOnly.crashingTitle)
        XCTAssertNil(ipaOnly.crashingText)
        ipaOnly.crashing = fixed
        XCTAssertEqual(ipaOnly.crashingTitle, "This game crashes as it starts")
    }

    /// And under it: whether nxnative has fixed it, and what a build of it
    /// comes from.
    func testWhatToDoWithAGameThatCrashes() {
        defer { L10n.use("") }
        func says(_ game: Game, _ end: String, line: UInt = #line) {
            XCTAssertEqual(game.crashingText?.hasSuffix(end), true, game.crashingText ?? "nothing", line: line)
        }
        L10n.use("en")
        XCTAssertEqual(game(fixed).crashingText,
                       "The nxnative it was built from crashes it as it starts, as the sessions of Cartouche’s players show. "
                       + "nxnative has fixed that since: rebuild it.")
        says(game(GameCrashing(ipa: true, newest: true, older: "9e41b7c05d2a")),
             "nxnative has not fixed that yet: rebuilt, it comes from 9e41b7c0, the last commit known to run it.")
        says(game(GameCrashing(ipa: true, newest: true), state: .upToDate, reasons: ["up_to_date"]),
             "nxnative has not fixed that yet: Cartouche offers to rebuild it once it has.")
        // Its build runs: it stays, followed or not; due for its new files,
        // it is built from the last commit that ran it.
        XCTAssertEqual(game(newest, state: .upToDate, reasons: ["up_to_date"]).crashingText,
                       "The sessions of Cartouche’s players show it. The build you have runs: the game stays as it is until nxnative fixes that.")
        says(game(newest, state: .notFollowed, reasons: ["not_selected"]), "the game stays as it is until nxnative fixes that.")
        says(game(newest, reasons: ["source"]), "Until nxnative fixes that, it is built from 9e41b7c0, the last commit known to run it.")
        says(game(newest, reasons: ["new"], built: false), "it is built from 9e41b7c0, the last commit known to run it.")
        says(game(GameCrashing(newest: true), reasons: ["new"], built: false), "Better wait until nxnative fixes that before you build it.")
        L10n.use("fr")
        XCTAssertEqual(game(GameCrashing(ipa: true, newest: true, older: "9e41b7c05d2a")).crashingText,
                       "Le nxnative de sa construction le fait planter au démarrage, comme le montrent les parties des joueurs de Cartouche. "
                       + "nxnative ne l’a pas encore corrigé : reconstruit, il viendra de 9e41b7c0, le dernier commit connu pour le faire tourner.")
    }

    /// Those that crash first, as the batch builds them, each in the
    /// library's order.
    func testTheGamesThatCrashComeFirst() throws {
        var library = try JSONDecoder().decode(Library.self, from: Data(#"{"games": []}"#.utf8))
        library.games = [
            game(nil, id: "A", reasons: ["profile"]),
            game(fixed, id: "B"),
            game(nil, id: "C", state: .upToDate, reasons: ["up_to_date"]),
            game(GameCrashing(mac: true), id: "D", reasons: ["mac_crashing"], mac: true),
            game(nil, id: "E", reasons: ["new"], built: false),
            // None runs it yet: nothing to build.
            game(GameCrashing(ipa: true, newest: true), id: "F", state: .upToDate, reasons: ["up_to_date"]),
        ]
        XCTAssertEqual(library.due.map(\.titleID), ["B", "D", "A", "E"])
        XCTAssertEqual(library.games.filter(\.crashes).map(\.titleID), ["B", "D", "F"])
    }

    /// The player is told once of each game due, but for one never built:
    /// those that crash, then those nxnative improved; and again of one told
    /// of for nxnative's improvements that is known to crash since.
    func testWhatThePlayerIsToldOfTheGamesDue() {
        defer { L10n.use("") }
        L10n.use("en")
        let dread = game(nil, id: "010093801237C000", name: "Metroid Dread", reasons: ["profile"])
        let odyssey = game(nil, id: "0100000000010000", name: "Super Mario Odyssey", reasons: ["shared"])
        let new = game(nil, id: "01007EF00011E000", name: "Breath of the Wild", reasons: ["new"], built: false)

        let improved = DueNews.of([dread, new], told: [])
        XCTAssertEqual(improved.news, [DueNews(title: "nxnative improved Metroid Dread", body: "A rebuild is ready to start.", game: "010093801237C000")])
        XCTAssertEqual(improved.told, ["010093801237C000"])
        XCTAssertEqual(DueNews.of([dread, new], told: Set(improved.told)).news, [])
        XCTAssertEqual(DueNews.of([dread, odyssey], told: []).news,
                       [DueNews(title: "nxnative improved 2 of your games", body: "Metroid Dread, Super Mario Odyssey")])

        let known = game(fixed, id: "010093801237C000", name: "Metroid Dread", reasons: ["crashing", "profile"])
        let crashes = DueNews.of([known, odyssey], told: Set(improved.told))
        XCTAssertEqual(crashes.news, [
            DueNews(title: "Metroid Dread crashes as it starts", body: "A rebuild fixes it, and is ready to start.", game: "010093801237C000"),
            DueNews(title: "nxnative improved Super Mario Odyssey", body: "A rebuild is ready to start.", game: "0100000000010000"),
        ])
        XCTAssertEqual(DueNews.of([known, odyssey], told: Set(crashes.told)).news, [])
        XCTAssertEqual(DueNews.of([game(fixed), known], told: []).news,
                       [DueNews(title: "2 of your games crash as they start", body: "Kirby and the Forgotten Land, Metroid Dread")])
        // More than its line holds.
        let many = (1...5).map { game(nil, id: "\($0)", name: "Game \($0)", reasons: ["shared"]) }
        XCTAssertEqual(DueNews.of(many, told: []).news.map(\.body), ["Game 1, Game 2, Game 3, Game 4…"])
        XCTAssertEqual(DueNews.of([], told: ["1"]).told, [])
    }

    /// A game built alone from the last commit known to run it, the newest
    /// crashing it, the next game from the newest: the activity says which
    /// commit it is and why, and its events that it was for a crash, its
    /// IPA's and its Mac app's.
    func testABuildFromTheLastCommitThatRanIt() throws {
        let json = #"""
            {"state": "done", "scheduled": false, "head": "7f2a1b3c4d5e6f70", "latest": "7f2a1b3c4d5e6f70", "fallback": null,
             "started": "2026-12-20T20:00:00+00:00", "ended": "2026-12-20T21:00:00+00:00",
             "games": [
               {"title_id": "01004D300C5AE000", "name": "Kirby and the Forgotten Land", "state": "built", "reasons": ["crashing"], "duration": 890.4,
                "commit": "9e41b7c05d2a", "fallback": true, "split": false, "crashing": true, "platform": "mac", "mac": "built", "mac_only": false,
                "mac_duration": 400},
               {"title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "built", "reasons": ["shared"], "duration": 1200,
                "commit": "7f2a1b3c4d5e", "fallback": false, "split": false, "crashing": false},
               {"title_id": "010093801237C000", "name": "Metroid Dread", "state": "built", "commit": "24e007be1c3f", "fallback": true, "split": true}]}
            """#
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(json.utf8))
        XCTAssertEqual(status.games.map(\.crashingCommit), ["9e41b7c05d2a", nil, nil])
        XCTAssertEqual(status.games.map(\.splitCommit), [nil, nil, "24e007be1c3f"])

        let events = BuilderTelemetry.batchEvents(status, library: nil, jobs: 1)
        XCTAssertEqual(events.map(\.name), ["builder.built", "builder.built", "builder.built", "builder.macBuilt", "builder.batch"])
        XCTAssertEqual(events[0].fields, ["crashing": .flag(true), "fallback": .flag(true), "nxnative": .text("9e41b7c05d2a"),
                                          "reasons": .text("crashing"), "seconds": .number(890)])
        XCTAssertEqual(events[1].fields, ["nxnative": .text("7f2a1b3c4d5e"), "reasons": .text("shared"), "seconds": .number(1200)])
        XCTAssertNil(events[2].fields["crashing"])
        XCTAssertEqual(events[3].fields, ["alone": .flag(false), "crashing": .flag(true), "fallback": .flag(true), "nxnative": .text("9e41b7c05d2a"),
                                          "reasons": .text("crashing"), "seconds": .number(400)])
        XCTAssertNil(events[4].fields["fallback"])
        XCTAssertNil(events[4].fields["crashing"])
    }
}
