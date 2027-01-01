//
//  EngineAnswerTests.swift
//  BuilderKitTests
//
//  The engine's answers, as the app reads them (Engine.decode and
//  Models.swift): the fixtures are what the engine's commands answered on
//  fake games (builder/tests/test_app_contract.py, which checks that they
//  still have every key the engine writes).
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

enum Fixture {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures", isDirectory: true)

    /// The fixture NAME on one line, as the engine prints its answer.
    static func answer(_ name: String) throws -> Data {
        let data = try Data(contentsOf: folder.appendingPathComponent(name + ".json"))
        return try JSONSerialization.data(withJSONObject: JSONSerialization.jsonObject(with: data))
    }
}

final class EngineAnswerTests: XCTestCase {
    func testBundledIPAAnswerKeepsThePublishedPath() throws {
        let result = RunResult(status: 0, output: Data("{\"api\":1,\"ipa\":\"/Volumes/Games/Example (with ROMFS).ipa\"}\n".utf8))
        let answer = try Engine.decode(BundleIPAAnswer.self, from: result)
        XCTAssertEqual(answer.ipa, "/Volumes/Games/Example (with ROMFS).ipa")
    }

    func testBundledIPAAnswerTellsTheGameForTheMeasurements() throws {
        let line = "{\"api\":1,\"ipa\":\"/Volumes/Games/Example (with ROMFS) [0100152000022000].ipa\",\"title_id\":\"0100152000022000\",\"nxnative\":\"6c3aeb3d70a1\",\"bytes\":5120000000}\n"
        let answer = try Engine.decode(BundleIPAAnswer.self, from: RunResult(status: 0, output: Data(line.utf8)))
        XCTAssertEqual(answer.titleID, "0100152000022000")
        XCTAssertEqual(answer.nxnative, "6c3aeb3d70a1")
        XCTAssertEqual(answer.bytes, 5_120_000_000)
    }

    /// What the engine prints: a tool's line, then its answer.
    private func output(_ name: String) throws -> RunResult {
        var output = Data("Looking at nxnative and the games…\n".utf8)
        output.append(try Fixture.answer(name))
        output.append(10)
        return RunResult(status: 0, output: output)
    }

    private func answer<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        try Engine.decode(type, from: output(name))
    }

    func testTheLibraryHasEachKindOfGame() throws {
        let library = try answer(Library.self, "library")
        XCTAssertEqual(library.games.count, 3)
        XCTAssertNotNil(library.checked.flatMap(ISODate.parse))
        XCTAssertEqual(library.engine?.short.count, 12)
        XCTAssertEqual(library.engine?.head.hasPrefix(library.engine?.short ?? "-"), true)
        XCTAssertEqual(library.folders?.games?.present, true)
        XCTAssertEqual(library.folders?.remote, false)

        let due = try XCTUnwrap(library.game("0400C3F00006E000"))
        XCTAssertEqual(due.state, .due)
        XCTAssertEqual(due.kind, "dump")
        XCTAssertTrue(due.canBuild)
        XCTAssertTrue(due.hasIPA)
        XCTAssertEqual(due.changes.count, 2)
        XCTAssertEqual(due.ownChanges.map(\.subject), ["Mario Kart World: the menus (PR #3)"])
        XCTAssertEqual(due.changeCounts?.own, 1)
        XCTAssertNotNil(due.build?.date)
        XCTAssertNil(due.progress)

        let failed = try XCTUnwrap(library.game("0100000000010000"))
        XCTAssertEqual(failed.state, .failed)
        XCTAssertEqual(failed.attempt?.result, "failed")
        XCTAssertEqual(failed.attempt?.error, "the fake build failed on purpose")
        XCTAssertNotNil(failed.attempt?.date)

        let ipaOnly = try XCTUnwrap(library.game("0100A0000E2F0000"))
        XCTAssertEqual(ipaOnly.state, .noSource)
        XCTAssertEqual(ipaOnly.kind, "ipa")
        XCTAssertFalse(ipaOnly.canBuild)
        XCTAssertTrue(ipaOnly.hasIPA)
        XCTAssertEqual(ipaOnly.build?.version, "1.5")

        XCTAssertEqual(library.due.map(\.titleID), ["0400C3F00006E000"])
        XCTAssertEqual(library.failed.map(\.titleID), ["0100000000010000"])

        // Each built for the iPhone and for this Mac: Mario Kart World's
        // Mac app, which failed before, after its IPA; Super Mario Odyssey's,
        // built before, once its IPA builds again; Hollow Knight, an IPA
        // alone, has none.
        XCTAssertEqual(library.games.map(\.platforms), Array(repeating: GamePlatforms(ios: true, mac: true), count: 3))
        XCTAssertTrue(due.onIOS && due.onMac)
        let dueMac = try XCTUnwrap(due.mac)
        XCTAssertEqual(dueMac.reason, "with_ipa")
        XCTAssertTrue(dueMac.due)
        XCTAssertFalse(dueMac.alone)
        XCTAssertFalse(dueMac.hasApp)
        XCTAssertEqual(dueMac.attempt?.result, "failed")
        XCTAssertNotNil(dueMac.attempt?.date)
        XCTAssertFalse(dueMac.detail.isEmpty)
        XCTAssertFalse(due.hasMacApp)
        let built = try XCTUnwrap(failed.mac)
        XCTAssertEqual(built.reason, "after_ipa")
        XCTAssertFalse(built.due)
        XCTAssertTrue(built.hasApp)
        XCTAssertEqual(built.app?.name, "Super Mario Odyssey.app")
        // In the games folder beside its IPA, on this Mac's own disk: played
        // from there.
        XCTAssertEqual(built.app?.path, built.folder + "/Super Mario Odyssey.app")
        XCTAssertEqual(built.folder, library.folders?.games?.path)
        XCTAssertFalse(built.packed)
        XCTAssertEqual(built.library, built.app)
        XCTAssertFalse(built.behind)
        XCTAssertTrue(built.kept && built.playable)
        XCTAssertFalse(built.needsInstall)
        XCTAssertEqual(built.build?.commit.count, 12)
        XCTAssertNotNil(built.build?.date)
        XCTAssertTrue(failed.hasMacApp)
        XCTAssertEqual(ipaOnly.mac?.reason, "")
        XCTAssertFalse(ipaOnly.hasMacApp)
        XCTAssertEqual(Set(library.games.compactMap { $0.mac?.folder }).count, 1)
    }

    /// A game of an engine older than the Mac's builds: its IPA alone.
    func testAGameOfAnOlderEngineIsBuiltForTheIPhoneAlone() throws {
        let game = try JSONDecoder().decode(Game.self, from: Data(#"{"title_id": "0100152000022000", "name": "A game", "state": "up_to_date"}"#.utf8))
        XCTAssertNil(game.platforms)
        XCTAssertNil(game.mac)
        XCTAssertTrue(game.onIOS)
        XCTAssertFalse(game.onMac)
        XCTAssertFalse(game.hasMacApp)
        // Built for this Mac alone.
        let mac = try JSONDecoder().decode(Game.self, from: Data(#"""
            {"title_id": "0100152000022000", "name": "A game", "state": "due", "reasons": ["new"], "platforms": {"ios": false, "mac": true},
             "mac": {"folder": "/Users/player/Applications", "due": true, "alone": true, "reason": "new", "detail": "Never built"}}
            """#.utf8))
        XCTAssertFalse(mac.onIOS)
        XCTAssertTrue(mac.onMac)
        XCTAssertEqual(mac.mac, GameMac(folder: "/Users/player/Applications", due: true, alone: true, reason: "new", detail: "Never built"))
        // What is not as the engine writes it reads as nothing.
        let odd = try JSONDecoder().decode(Game.self, from: Data(#"{"title_id": "0100152000022000", "name": "A game", "state": "due", "platforms": 3, "mac": {"due": "yes"}}"#.utf8))
        XCTAssertNil(odd.platforms)
        XCTAssertEqual(odd.mac, GameMac())
    }

    /// A games folder on a NAS: the game's app kept there in one file, this
    /// Mac's copy installed from it to be played.
    func testAMacAppKeptOnANAS() throws {
        let library = try answer(Library.self, "library-nas")
        let mac = try XCTUnwrap(library.game("0400C3F00006E000")?.mac)
        XCTAssertTrue(mac.packed)
        XCTAssertEqual(mac.library?.name, "Mario Kart World [0400C3F00006E000].app.zip")
        XCTAssertEqual(mac.library?.path, mac.folder + "/Mario Kart World [0400C3F00006E000].app.zip")
        XCTAssertEqual(mac.app?.path, mac.installs + "/Mario Kart World.app")
        XCTAssertTrue(mac.hasApp && mac.kept && mac.playable)
        XCTAssertFalse(mac.behind)
        XCTAssertFalse(mac.needsInstall)
        // Not installed, or of an older build: installed first.
        var away = mac
        away.app = nil
        XCTAssertTrue(away.playable && away.needsInstall)
        var older = mac
        older.behind = true
        XCTAssertTrue(older.needsInstall)
        // Its file no longer in the games folder: nothing to play until it
        // is built again.
        let odyssey = try XCTUnwrap(library.game("0100000000010000")?.mac)
        XCTAssertTrue(odyssey.packed)
        XCTAssertFalse(odyssey.kept || odyssey.playable)

        let installed = try answer(MacInstallAnswer.self, "mac-install")
        XCTAssertEqual(installed.titleID, "0400C3F00006E000")
        XCTAssertEqual(installed.app.path, mac.app?.path)
        XCTAssertEqual(installed.bytes, Int64(installed.app.size))
        XCTAssertNotNil(installed.seconds)

        // An app the games folder keeps as it is, packed for the iPhone's.
        let packed = try answer(MacPackAnswer.self, "mac-pack")
        XCTAssertEqual(packed.titleID, "0400C3F00006E000")
        XCTAssertEqual(packed.file.name, "Mario Kart World [0400C3F00006E000].app.zip")
        XCTAssertTrue(packed.file.present)
        XCTAssertEqual(packed.bytes, Int64(packed.file.size))

        let storage = try answer(StorageAnswer.self, "storage-nas").storage
        let copy = try XCTUnwrap(storage.apps.first { $0.titleID == "0400C3F00006E000" })
        XCTAssertTrue(copy.isInstalledCopy)
        XCTAssertEqual(copy.path, mac.app?.path)
        XCTAssertEqual(storage.macAppsDisk?.path, mac.installs)
    }

    /// The room on the build folders' disk, said before a build would be
    /// skipped for it (disks.py, room): the card only when it falls short.
    func testTheLibrarySaysTheRoomBeforeABuild() throws {
        let short = try XCTUnwrap(try answer(Library.self, "library").room)
        XCTAssertEqual(short.freeGB, 13)
        XCTAssertEqual(short.keepGB, 20)
        XCTAssertEqual(short.folders, 2)
        XCTAssertEqual(short.shortfall?.title, "7 GB missing to build")
        XCTAssertTrue(short.shortfall?.text.hasPrefix("Cartouche starts a build only with 20 GB free on your Mac's disk") ?? false)
        let enough = try XCTUnwrap(try answer(Library.self, "library-building").room)
        XCTAssertNil(enough.shortfall)
        // A disk that cannot be read (a share not connected), or an engine
        // older than the card: no card.
        let line = #"{"api": 1, "games": [], "room": null}"#
        XCTAssertNil(try Engine.decode(Library.self, from: RunResult(status: 0, output: Data(line.utf8))).room)
        let odd = #"{"api": 1, "games": [], "room": "13 GB"}"#
        XCTAssertNil(try Engine.decode(Library.self, from: RunResult(status: 0, output: Data(odd.utf8))).room)
    }

    /// The Xcode nxnative builds the shaders with, as its checkout says
    /// (toolchain.py, wanted_xcode): the page "This Mac's tools" asks for it.
    func testTheDoctorSaysTheXcodeNxnativeWants() throws {
        let line = #"{"api": 1, "ready": false, "engine": true, "xcode": "27.2", "checks": [{"key": "xcode", "label": "Xcode", "ok": false, "found": "27.1 (27B44)", "fix": "Xcode 27.1 is older than Xcode 27.2.", "command": "", "blocking": true}]}"#
        let doctor = try Engine.decode(Doctor.self, from: RunResult(status: 0, output: Data(line.utf8)))
        XCTAssertEqual(doctor.xcode, "27.2")
        XCTAssertEqual(doctor.checks.first?.blocking, true)
        let older = #"{"api": 1, "ready": true, "checks": []}"#
        XCTAssertNil(try Engine.decode(Doctor.self, from: RunResult(status: 0, output: Data(older.utf8))).xcode)
    }

    func testAGameBeingBuiltHasItsProgress() throws {
        let library = try answer(Library.self, "library-building")
        let building = try XCTUnwrap(library.game("0400C3F00006E000"))
        XCTAssertEqual(building.state, .building)
        let progress = try XCTUnwrap(building.progress)
        XCTAssertEqual(progress.state, "building")
        XCTAssertFalse((progress.stage ?? "").isEmpty)
        XCTAssertNotNil(progress.startedDate)
    }

    func testTheBatches() throws {
        let done = try XCTUnwrap(try answer(StatusAnswer.self, "status").status)
        XCTAssertEqual(done.state, "done")
        XCTAssertFalse(done.isRunning)
        XCTAssertEqual(done.running, false)
        XCTAssertEqual(done.finished.map(\.state), ["failed"])
        XCTAssertEqual(done.finished.first?.error, "the fake build failed on purpose")
        XCTAssertNotNil(done.endedDate)
        // Why it failed, as names and numbers, and the commit it was built from.
        let failed = try XCTUnwrap(done.finished.first)
        XCTAssertEqual(failed.cause, "nxnative")
        XCTAssertEqual(failed.exit, 1)
        XCTAssertEqual(failed.commit?.count, 12)
        XCTAssertEqual(failed.fallback, false)
        XCTAssertNotNil(failed.duration)
        XCTAssertNil(done.fallback)
        XCTAssertEqual(BuilderTelemetry.fields(cause: failed.cause, exit: failed.exit, failure: failed.failure),
                       ["cause": .text("nxnative"), "exit": .count(1)])

        let building = try XCTUnwrap(try answer(StatusAnswer.self, "status-building").status)
        XCTAssertTrue(building.isRunning)
        XCTAssertEqual(building.running, true)
        XCTAssertEqual(building.current.map(\.titleID), ["0400C3F00006E000"])
        XCTAssertTrue(building.queued.isEmpty)
        XCTAssertFalse(building.lines.isEmpty)
        // Its IPA first, its Mac app waiting.
        let game = try XCTUnwrap(building.current.first)
        XCTAssertEqual(game.mac, "waiting")
        XCTAssertEqual(game.macOnly, false)
        XCTAssertEqual(game.platform, "ios")
        XCTAssertTrue(game.buildsMac)
        XCTAssertFalse(game.onMacNow)
        XCTAssertNil(game.shownMacError)
        XCTAssertEqual(failed.mac, "")
        XCTAssertFalse(failed.buildsMac)
    }

    /// The Mac apps of a batch: one after its IPA, which failed, the IPA
    /// staying built; one built for this Mac alone, which failed, its
    /// error being the game's own; one building now.
    func testTheMacAppsOfABatch() throws {
        let json = #"""
            {"state": "building", "games": [
               {"title_id": "0100152000022000", "name": "A game", "state": "built", "ipa": "/Volumes/Jeux/A game.ipa", "platform": "mac",
                "mac": "failed", "mac_only": false, "mac_error": "The disk “Games SSD” is full.", "mac_cause": "no_space", "mac_exit": 1,
                "mac_duration": 312.4, "mac_log": "/x/mac.log", "mac_failure": {}},
               {"title_id": "01007EF00011E000", "name": "Another", "state": "failed", "error": "the Mac host did not build", "platform": "mac",
                "mac": "failed", "mac_only": true, "mac_error": "the Mac host did not build", "mac_cause": "nxnative", "mac_exit": 1},
               {"title_id": "010093801237C000", "name": "A third", "state": "building", "stage": "Mac shaders", "platform": "mac",
                "mac": "building", "mac_only": false, "mac_exit": null}]}
            """#
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(json.utf8))
        XCTAssertEqual(status.games.map(\.buildsMac), [true, true, true])
        XCTAssertEqual(status.games.map(\.onMacNow), [true, true, true])
        XCTAssertEqual(status.games.map(\.shownMacError), ["The disk “Games SSD” is full.", nil, nil])
        XCTAssertEqual(status.games.map(\.shownError), [nil, "the Mac host did not build", nil])
        XCTAssertEqual(status.games[0].macDuration, 312.4)
        XCTAssertEqual(status.games[0].macFailure, FailureDetails())
        XCTAssertEqual(status.current.map(\.titleID), ["010093801237C000"])
    }

    /// What a build makes, and the part it makes now (decision 127): as the
    /// engine says once the batch planned the game; from an older engine,
    /// by how the batch builds its Mac app; nothing for a game asked for
    /// that the batch has not planned yet, which the app says from the
    /// game's settings (Game.plannedTargets).
    func testWhatABuildMakesAndThePartItMakesNow() throws {
        func progress(_ state: String, makes: [String]?, on platform: String = "ios", mac: String? = nil,
                      macOnly: Bool = false) throws -> GameProgress {
            var fields: [String: Any] = ["title_id": "0100152000022000", "name": "A game", "state": state, "platform": platform,
                                         "mac_only": macOnly]
            if let makes { fields["makes"] = makes }
            if let mac { fields["mac"] = mac }
            return try JSONDecoder().decode(GameProgress.self, from: JSONSerialization.data(withJSONObject: fields))
        }
        // As the engine says: its IPA now, its app for this Mac after it.
        XCTAssertEqual(try progress("building", makes: ["ios", "mac"], mac: "waiting").targets?.line, .iPhoneThenMac)
        XCTAssertEqual(try progress("building", makes: ["ios", "mac"], on: "mac", mac: "building").targets?.line, .macAfterIPhone)
        XCTAssertEqual(try progress("building", makes: ["ios"]).targets?.line, .iPhone)
        XCTAssertEqual(try progress("building", makes: ["mac"], on: "mac", mac: "building", macOnly: true).targets?.line, .mac)
        // Its app for this Mac alone, its IPA up to date.
        XCTAssertEqual(try progress("building", makes: ["mac"], on: "mac", mac: "building", macOnly: true).targets?.platforms, [.mac])
        // Waiting its turn: what it will make, nothing made now.
        let waiting = try progress("queued", makes: ["ios", "mac"], mac: "waiting")
        XCTAssertEqual(waiting.targets?.line, .both)
        XCTAssertNil(waiting.targets?.now)
        // Asked for, not planned yet: nothing said.
        XCTAssertNil(try progress("queued", makes: []).targets)
        // From an older engine: by its Mac app; nothing without one.
        XCTAssertEqual(try progress("building", makes: nil, on: "mac", mac: "building").targets?.line, .macAfterIPhone)
        XCTAssertEqual(try progress("building", makes: nil, on: "mac", mac: "building", macOnly: true).targets?.line, .mac)
        XCTAssertNil(try progress("building", makes: nil).targets)
    }

    /// What a game asked for makes until the batch plans it: what it is
    /// built for, or its app for this Mac alone when that alone is due and
    /// the build is not forced, as the planner does.
    func testWhatAGameAskedForMakesBeforeThePlan() {
        func game(_ state: GameState, reasons: [String] = [], ios: Bool = true, mac: Bool = true) -> Game {
            Game(titleID: "0100152000022000", name: "A game", kind: "nsp", state: state, reasons: reasons,
                 platforms: GamePlatforms(ios: ios, mac: mac))
        }
        XCTAssertEqual(game(.upToDate).plannedTargets(forced: true)?.platforms, [.iPhone, .mac])
        XCTAssertEqual(game(.due, reasons: ["profile"]).plannedTargets(forced: false)?.platforms, [.iPhone, .mac])
        // Its app for this Mac alone due: built alone, unless forced.
        let macAlone = game(.due, reasons: ["mac_new"])
        XCTAssertTrue(macAlone.dueForMacAppAlone)
        XCTAssertEqual(macAlone.plannedTargets(forced: false)?.platforms, [.mac])
        XCTAssertEqual(macAlone.plannedTargets(forced: true)?.platforms, [.iPhone, .mac])
        XCTAssertFalse(game(.due, reasons: ["mac_new", "profile"]).dueForMacAppAlone)
        XCTAssertFalse(game(.upToDate, reasons: ["mac_new"]).dueForMacAppAlone)
        // Built for one of the two, or for neither.
        XCTAssertEqual(game(.due, reasons: ["new"], mac: false).plannedTargets(forced: false)?.platforms, [.iPhone])
        XCTAssertEqual(game(.due, reasons: ["new"], ios: false).plannedTargets(forced: false)?.platforms, [.mac])
        XCTAssertNil(game(.due, ios: false, mac: false).plannedTargets(forced: true))
        // From an engine older than the Mac's builds: its IPA alone.
        XCTAssertEqual(Game(titleID: "0100152000022000", name: "A game", kind: "nsp", state: .upToDate).builtFor?.platforms, [.iPhone])
    }

    /// A batch on the last nxnative commit that built on this Mac, its
    /// newest not building (cartouche_builder/fallback.py), and a game
    /// skipped for a full disk.
    func testABatchOnTheLastCommitThatBuilt() throws {
        let json = #"""
            {"state": "done", "head": "6da69001c0ffee00", "latest": "7867152deadbeef0",
             "fallback": {"from": "7867152deadbeef0", "to": "6da69001c0ffee00"},
             "games": [{"title_id": "0100152000022000", "name": "A game", "state": "built", "commit": "6da69001c0ff", "fallback": true},
                       {"title_id": "01007EF00011E000", "name": "A third", "state": "failed", "commit": "6da69001c0ff", "fallback": true,
                        "cause": "app_build", "exit": 1, "error": "xcodebuild failed (exit 65)"},
                       {"title_id": "010093801237C000", "name": "Another", "state": "skipped", "cause": "no_space", "exit": 1, "failure": {},
                        "commit": "6da69001c0ff", "fallback": true, "error": "Your Mac's disk is full (0.4 GB left)."}]}
            """#
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(json.utf8))
        XCTAssertEqual(status.fallback, BatchFallback(from: "7867152deadbeef0", to: "6da69001c0ffee00"))
        XCTAssertEqual(status.latest, "7867152deadbeef0")
        XCTAssertEqual(status.games.count, 3)
        XCTAssertEqual(status.games.first?.fallback, true)
        XCTAssertEqual(status.games.first?.commit, "6da69001c0ff")
        XCTAssertEqual(status.games.last?.cause, "no_space")
        XCTAssertEqual(status.games.last?.failure, FailureDetails())
        // What the activity shows of each: the commit a game was built from
        // while the newest does not build, and why a game failed, or was
        // skipped.
        XCTAssertEqual(status.games.map(\.fallbackCommit), ["6da69001c0ff", nil, nil])
        XCTAssertEqual(status.games.map(\.shownError), [nil, "xcodebuild failed (exit 65)", "Your Mac's disk is full (0.4 GB left)."])
        // What an older engine wrote still reads.
        let older = try JSONDecoder().decode(BatchStatus.self, from: Data(#"{"state": "done", "fallback": "not one", "games": []}"#.utf8))
        XCTAssertNil(older.fallback)
        // What the telemetry may say of it: names and numbers it checks.
        XCTAssertEqual(BuilderTelemetry.fields(cause: "No space on /Volumes/Jeux", exit: 99_999, failure: nil), [:])
        XCTAssertEqual(BuilderTelemetry.commit("6DA69001C0FFEE00"), "6da69001c0ff")
        XCTAssertNil(BuilderTelemetry.commit("not a commit"))

        let held = try JSONDecoder().decode(EngineCommit.self, from: Data(#"""
            {"head": "6da69001c0ffee00", "short": "6da69001c0ff", "latest": "7867152deadbeef0", "latest_short": "7867152deadb", "held": true}
            """#.utf8))
        XCTAssertEqual(held.heldBehind, "7867152deadb")
        let current = try JSONDecoder().decode(EngineCommit.self, from: Data(#"{"head": "6da69001c0ffee00", "short": "6da69001c0ff"}"#.utf8))
        XCTAssertNil(current.heldBehind)
    }

    /// A game built alone from the commit before nxnative's shader splitter
    /// changed, the newest splitting its shaders otherwise than its profile
    /// says, the others from the newest (decision 133): the activity says
    /// which older commit it is, not the last one that built on this Mac.
    func testAGameBuiltFromBeforeTheSplitterChanged() throws {
        let json = #"""
            {"state": "done", "head": "7f2a1b3c4d5e6f70", "latest": "7f2a1b3c4d5e6f70", "fallback": null,
             "games": [{"title_id": "0400C3F00006E000", "name": "Mario Kart World", "state": "built", "commit": "24e007be1c3f",
                        "fallback": true, "split": true},
                       {"title_id": "0100000000010000", "name": "Super Mario Odyssey", "state": "built", "commit": "7f2a1b3c4d5e",
                        "fallback": false, "split": false},
                       {"title_id": "010093801237C000", "name": "Not built", "state": "failed", "commit": "7f2a1b3c4d5e",
                        "fallback": false, "split": false, "cause": "tables", "error": "nxnative reads this game's shaders otherwise than its profile says"},
                       {"title_id": "01007EF00011E000", "name": "An older engine's", "state": "built", "commit": "6da69001c0ff", "fallback": true}]}
            """#
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(json.utf8))
        XCTAssertNil(status.fallback)
        XCTAssertEqual(status.games.map(\.split), [true, false, false, nil])
        XCTAssertEqual(status.games.map(\.splitCommit), ["24e007be1c3f", nil, nil, nil])
        XCTAssertEqual(status.games.map(\.fallbackCommit), ["24e007be1c3f", nil, nil, "6da69001c0ff"])
        XCTAssertEqual(status.games[2].cause, "tables")
        XCTAssertEqual(status.games[2].shownError, "nxnative reads this game's shaders otherwise than its profile says")
    }

    func testAFullDiskInThePlayersWords() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        XCTAssertTrue(DiskSpace.isFull(NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError)))
        XCTAssertTrue(DiskSpace.isFull(NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError, userInfo: [NSUnderlyingErrorKey: posix])))
        XCTAssertFalse(DiskSpace.isFull(NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError)))
        XCTAssertFalse(DiskSpace.isFull(EngineFailure(kind: "no_space", message: "Your Mac's disk is full.")))
        defer { L10n.use("") }
        L10n.use("fr")
        XCTAssertEqual(DiskSpace.amount(412_000_000), "0,4 Go")
        XCTAssertEqual(DiskSpace.message(free: 412_000_000),
                       "Le disque du Mac est plein (il reste 0,4 Go). Libérez de la place, par exemple dans Stockage, puis réessayez.")
        L10n.use("en")
        XCTAssertEqual(DiskSpace.amount(12_400_000_000), "12 GB")
        XCTAssertEqual(DiskSpace.message(free: nil), "Your Mac's disk is full. Free some room, on the Storage page for example, then try again.")
        XCTAssertNotNil(DiskSpace.free(at: URL(fileURLWithPath: NSTemporaryDirectory())))
        // What the app shows of an error: a full disk in these words, not
        // Cocoa's; the engine's own words; another error's.
        let temporary = URL(fileURLWithPath: NSTemporaryDirectory())
        XCTAssertTrue(DiskSpace.words(for: posix, at: temporary).hasPrefix("Your Mac's disk is full ("), DiskSpace.words(for: posix, at: temporary))
        XCTAssertTrue(DiskSpace.words(for: NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError), at: temporary).hasPrefix("Your Mac's disk is full ("))
        XCTAssertEqual(DiskSpace.words(for: EngineFailure(kind: "no_space", message: "The disk “NAS” is full. Free some room on it, then try again.")),
                       "The disk “NAS” is full. Free some room on it, then try again.")
        let denied = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError)
        XCTAssertEqual(DiskSpace.words(for: denied), denied.localizedDescription)
    }

    func testTheQueue() throws {
        let reply = try answer(QueueAnswer.self, "queue")
        XCTAssertEqual(reply.queued, true)
        XCTAssertEqual(reply.running, true)
        let queue = reply.queue
        XCTAssertEqual(queue.games.map(\.titleID), ["0100000000010000"])
        XCTAssertEqual(queue.games.first?.force, true)
        XCTAssertEqual(queue.stop, ["0100A0000E2F0000"])
        let batch = try XCTUnwrap(queue.games.first?.batch)
        XCTAssertEqual(queue.waiting(for: batch), ["0100000000010000"])
        XCTAssertEqual(queue.waiting(for: batch + 1), [], "asked of a batch that ended")
        // queue.json is the answer's queue, and no file is none.
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Fixture.answer("queue")) as? [String: Any])
        let file = try JSONSerialization.data(withJSONObject: XCTUnwrap(object["queue"]))
        XCTAssertEqual(try JSONDecoder().decode(BuildQueue.self, from: file), queue)
        let home = BuilderHome(FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        XCTAssertEqual(Engine.readQueue(home), BuildQueue())
    }

    func testStorageSettingsAndFolders() throws {
        let storage = try answer(StorageAnswer.self, "storage").storage
        XCTAssertEqual(storage.folders.count, 2)
        XCTAssertEqual(storage.ipaCopies.count, 2)
        XCTAssertNotNil(storage.workspaceDisk)
        XCTAssertNotNil(storage.gamesDisk)
        XCTAssertEqual(storage.buildFolders, storage.folders.reduce(0) { $0 + $1.size })
        XCTAssertEqual(storage.settings?.keepExtracted, false)
        XCTAssertTrue(storage.ipaCopies.allSatisfy(\.sameDisk))

        let answer = try answer(ConfigAnswer.self, "config")
        XCTAssertEqual(answer.config.jobs, 1)
        XCTAssertEqual(answer.config.enginePolicy, "weekly")
        XCTAssertTrue(answer.config.setupDone)
        XCTAssertFalse(answer.builder.version.isEmpty)
        var changed = answer.config
        changed.jobs = 2
        changed.keepExtracted = true
        changed.setupDone = false
        XCTAssertEqual(Set(changed.changes(from: answer.config).keys), ["jobs", "keep_extracted", "setup_done"])
        // Settings that do not say it: the setup assistant opens.
        let older = try JSONDecoder().decode(BuilderConfig.self, from: Data(#"{"sources": "/s", "games": "/g"}"#.utf8))
        XCTAssertFalse(older.setupDone)
        // Each game built for the iPhone and for this Mac, its app in the
        // Applications folder of the player's session; one of the two off,
        // for every game or for one.
        XCTAssertTrue(answer.config.ios)
        XCTAssertTrue(answer.config.mac)
        XCTAssertEqual(answer.config.skipIOS, [])
        XCTAssertEqual(answer.config.skipMac, [])
        XCTAssertEqual(answer.config.macApps, "")
        XCTAssertTrue(older.ios && older.mac)
        XCTAssertEqual(answer.builder.macApps, answer.builder.defaultMacApps)
        XCTAssertEqual(answer.builder.macApps?.hasSuffix("/Applications"), true)
        var macOff = answer.config
        macOff.mac = false
        macOff.skipIOS = ["0100000000010000"]
        macOff.macApps = "/Volumes/Games SSD/Apps"
        XCTAssertEqual(Set(macOff.changes(from: answer.config).keys), ["mac", "skip_ios", "mac_apps"])
        XCTAssertFalse(macOff.onMac("0400C3F00006E000"))
        XCTAssertFalse(macOff.onIOS("0100000000010000"))
        XCTAssertTrue(macOff.onIOS("0400c3f00006e000"))

        // The games' Mac apps: Super Mario Odyssey's, whose game files no
        // longer share their room with its build folder.
        XCTAssertEqual(storage.apps.map(\.titleID), ["0100000000010000"])
        let app = try XCTUnwrap(storage.apps.first)
        XCTAssertEqual(app.name, "Super Mario Odyssey")
        XCTAssertTrue(app.on)
        XCTAssertEqual(app.sharesBuild, false)
        XCTAssertTrue(app.path.hasSuffix("/Super Mario Odyssey.app"))
        XCTAssertNotNil(app.date)
        XCTAssertEqual(storage.total("mac_apps"), app.size)
        XCTAssertNotNil(storage.macAppsDisk)
        XCTAssertFalse(app.isInstalledCopy)
        // Of an engine older than the Mac's builds: none.
        let plain = try JSONDecoder().decode(StorageReport.self, from: Data(#"{"workspace": "/w", "disks": {}, "folders": [], "ipa_copies": [], "totals": {}}"#.utf8))
        XCTAssertEqual(plain.apps, [])
        XCTAssertNil(plain.macAppsDisk)

        // A game built for one of the two only.
        let platform = try self.answer(PlatformAnswer.self, "platform")
        XCTAssertEqual(platform.titleID, "0100000000010000")
        XCTAssertEqual(platform.platforms, GamePlatforms(ios: true, mac: false))
        XCTAssertTrue(platform.followed)

        XCTAssertEqual(try self.answer(MountAnswer.self, "mount").folders.sources?.present, true)
        XCTAssertEqual(try self.answer(CleanAnswer.self, "clean").cleaned.freed, 0)
        XCTAssertEqual(try self.answer(FollowAnswer.self, "follow").followed, true)
    }

    /// The build folders chosen on a NAS keep the games' between two builds,
    /// made on this Mac (decision 163): the Storage page counts them apart.
    func testTheBuildFoldersANASKeepsAreCountedApart() throws {
        let storage = try answer(StorageAnswer.self, "storage").storage
        XCTAssertFalse(storage.folders.isEmpty)
        XCTAssertEqual(storage.folders.filter(\.onNAS), [])
        XCTAssertNil(storage.shelfDisk)
        XCTAssertEqual(storage.onNAS, 0)
        let kept = try JSONDecoder().decode(StorageReport.self, from: Data(#"""
            {"workspace": "/Volumes/Games/Builds", "disks": {"workspace": {"path": "/w", "free": 1, "total": 2, "present": true},
             "shelf": {"path": "/Volumes/Games/Builds", "free": 3, "total": 4, "present": true}},
             "folders": [{"path": "/Volumes/Games/Builds/0100000000010000_build", "workspace": "/Volumes/Games/Builds", "title_id": "0100000000010000",
                          "name": "Super Mario Odyssey", "kind": "build", "size": 300, "parts": {"shaders": 300}, "used": 1, "shelf": true},
                         {"path": "/w/0100152000022000_build", "workspace": "/w", "title_id": "0100152000022000", "name": "Mario Kart 8 Deluxe",
                          "kind": "build", "size": 700, "parts": {"extracted": 700}, "used": 2}],
             "ipa_copies": [], "totals": {"extracted": 700, "shelf": 300}}
            """#.utf8))
        XCTAssertEqual(kept.folders.map(\.onNAS), [true, false])
        XCTAssertEqual(kept.shelfDisk?.free, 3)
        XCTAssertEqual(kept.onNAS, 300)
        XCTAssertEqual(kept.buildFolders, 700)
    }

    func testWhatGoesWrongIsAFailureOfItsKind() throws {
        XCTAssertThrowsError(try answer(ConfigAnswer.self, "error")) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "bad_request")
        }
        let crash = RunResult(status: 1, errors: Data("Traceback (most recent call last):\n  ...\nKeyError: 'x'\n".utf8))
        XCTAssertThrowsError(try Engine.decode(Library.self, from: crash)) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "crashed")
            XCTAssertEqual((error as? EngineFailure)?.details, FailureDetails(exception: "KeyError"))
            XCTAssertEqual((error as? EngineFailure)?.exit, 1)
        }
        let slow = RunResult(status: 15, timedOut: true)
        XCTAssertThrowsError(try Engine.decode(Library.self, from: slow)) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "timeout")
        }
        let odd = RunResult(status: 0, output: Data("{\"api\": 1, \"storage\": 3}\n".utf8))
        XCTAssertThrowsError(try Engine.decode(StorageAnswer.self, from: odd)) { error in
            XCTAssertEqual((error as? EngineFailure)?.kind, "unreadable")
        }
    }

    func testAFailureSaysItsExceptionWhereAndErrnoNeverItsWords() throws {
        let answer = #"{"error": {"kind": "failed", "message": "PermissionError: [Errno 13] Permission denied: '/Users/player/Jeux'", "#
            + #""exception": "PermissionError", "where": "storage.survey", "errno": 13}}"#
        XCTAssertThrowsError(try Engine.decode(Library.self, from: RunResult(status: 3, output: Data((answer + "\n").utf8)))) { error in
            let failure = error as? EngineFailure
            XCTAssertEqual(failure?.kind, "failed")
            XCTAssertEqual(failure?.details, FailureDetails(exception: "PermissionError", place: "storage.survey", errorNumber: 13))
            XCTAssertNil(failure?.exit)
            XCTAssertEqual(failure.map { BuilderTelemetry.fields(of: $0.details) },
                           ["exception": .text("PermissionError"), "where": .text("storage.survey"), "errno": .count(13)])
        }
        // An older engine says none of it; whatever else it says is left out.
        let older = try JSONDecoder().decode(EngineFailure.self, from: Data(#"{"kind": "engine", "message": "git failed"}"#.utf8))
        XCTAssertTrue(older.details.isEmpty)
        let odd = FailureDetails(exception: "No space left on /Volumes/Jeux", place: "/Users/player/x.py", errorNumber: -1)
        XCTAssertEqual(BuilderTelemetry.fields(of: odd), [:])
        // A batch that failed says it in status.json.
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(#"{"state": "failed", "failure": {"exception": "OSError", "errno": 28}}"#.utf8))
        XCTAssertEqual(status.failure, FailureDetails(exception: "OSError", errorNumber: 28))
    }

    /// A look at nxnative whose git command failed (engine.py): which
    /// command, how it ended, its exit status, why, as a word, and its
    /// seconds, never what git said (telemetry of 28 November 2026: 16
    /// checks on 7 Macs that said "engine.git" alone).
    func testAGitCommandThatFailedSaysWhichAndWhy() throws {
        let answer = #"{"error": {"kind": "engine", "message": "git checkout failed: fatal: Unable to create '/Users/player/nxnative/.git/index.lock': File exists.", "#
            + #""exception": "EngineError", "where": "engine.git", "git": "checkout", "git_ended": "failed", "git_exit": 128, "git_reason": "lock", "#
            + #""git_seconds": 0.4}}"#
        XCTAssertThrowsError(try Engine.decode(Library.self, from: RunResult(status: 3, output: Data((answer + "\n").utf8)))) { error in
            let failure = error as? EngineFailure
            XCTAssertEqual(failure?.details, FailureDetails(exception: "EngineError", place: "engine.git",
                                                            git: GitFailure(command: "checkout", ended: "failed", exit: 128, reason: "lock", seconds: 0.4)))
            XCTAssertEqual(failure.map { BuilderTelemetry.fields(of: $0.details) },
                           ["exception": .text("EngineError"), "where": .text("engine.git"), "git": .text("checkout"), "gitEnded": .text("failed"),
                            "gitExit": .count(128), "gitReason": .text("lock"), "gitSeconds": .number(0)])
        }
        // Its time up: no exit status, nor reason.
        let late = try JSONDecoder().decode(FailureDetails.self, from: Data(#"{"git": "fetch", "git_ended": "timeout", "git_seconds": 600.2}"#.utf8))
        XCTAssertEqual(BuilderTelemetry.fields(of: late), ["git": .text("fetch"), "gitEnded": .text("timeout"), "gitSeconds": .number(600)])
        // Whatever is not a command's name, an ending, a number or a word stays out.
        let odd = FailureDetails(git: GitFailure(command: "fetch /Users/player", ended: "failed", exit: 128, reason: "dns"))
        XCTAssertEqual(BuilderTelemetry.fields(of: odd), [:])
        let words = FailureDetails(git: GitFailure(command: "fetch", ended: "gone", exit: 128))
        XCTAssertEqual(BuilderTelemetry.fields(of: words), [:])
        let said = FailureDetails(git: GitFailure(command: "fetch", ended: "failed", exit: 99_999, reason: "Could not resolve host: github.com", seconds: -3))
        XCTAssertEqual(BuilderTelemetry.fields(of: said), ["git": .text("fetch"), "gitEnded": .text("failed")])
        // A batch that failed on git says it in status.json too; it goes back as the engine wrote it.
        let status = try JSONDecoder().decode(BatchStatus.self, from: Data(#"{"state": "failed", "failure": {"exception": "EngineError", "git": "fetch", "git_ended": "failed", "git_exit": 128, "git_reason": "dns"}}"#.utf8))
        XCTAssertEqual(status.failure?.git, GitFailure(command: "fetch", ended: "failed", exit: 128, reason: "dns"))
        let again = try JSONDecoder().decode(FailureDetails.self, from: JSONEncoder().encode(status.failure))
        XCTAssertEqual(again, status.failure)
    }

    /// A look whose git did not reach nxnative still answers the library,
    /// and says why beside it, as an error (api.library, test_api.py): the
    /// app shows both, and measures the error as it did when nothing else
    /// came.
    func testALibraryReadWithoutANetworkSaysWhy() throws {
        let said = #"{"api": 1, "reached": "2026-12-27T08:00:00+00:00", "updated": false, "games": [{"title_id": "0400C3F00006E000", "name": "Mario Kart World", "state": "due"}], "#
            + #""unreached": {"kind": "engine", "message": "The download of nxnative did not go through: check the Internet connection.", "#
            + #""exception": "EngineError", "where": "engine.git", "git": "fetch", "git_ended": "failed", "git_exit": 128, "git_reason": "dns", "git_seconds": 0.1}}"#
        let library = try Engine.decode(Library.self, from: RunResult(status: 0, output: Data((said + "\n").utf8)))
        XCTAssertEqual(library.games.map(\.name), ["Mario Kart World"])
        XCTAssertEqual(library.checked, "2026-12-27T08:00:00+00:00")
        XCTAssertEqual(library.updated, false)
        let unreached = try XCTUnwrap(library.unreached)
        XCTAssertEqual(unreached.localizedDescription, "The download of nxnative did not go through: check the Internet connection.")
        XCTAssertEqual(BuilderTelemetry.fields(of: unreached.details),
                       ["exception": .text("EngineError"), "where": .text("engine.git"), "git": .text("fetch"), "gitEnded": .text("failed"),
                        "gitExit": .count(128), "gitReason": .text("dns"), "gitSeconds": .number(0)])
        // Reached: nothing to say. What an older version kept says when it
        // read the library, not that it reached nxnative.
        XCTAssertNil(try answer(Library.self, "library").unreached)
        let older = try JSONDecoder().decode(Library.self, from: Data(#"{"checked": "2026-12-27T08:00:00+00:00", "games": []}"#.utf8))
        XCTAssertNil(older.checked)
    }

    func testTheExceptionATracebackEndsOn() {
        let chained = """
            Traceback (most recent call last):
              File "/Users/player/Builder/engine/cartouche_builder/batch.py", line 3, in run
                raise OSError(28, "No space left")
            OSError: [Errno 28] No space left on device: '/Volumes/Jeux'

            During handling of the above exception, another exception occurred:

            Traceback (most recent call last):
              File "/Users/player/Builder/engine/cartouche_builder/cli.py", line 9, in main
                    ^^^^^^^^^
            cartouche_builder.engine.EngineError: git fetch failed for /Users/player/nxnative
            """
        XCTAssertEqual(FailureDetails.exception(in: chained), "EngineError")
        XCTAssertEqual(FailureDetails.exception(in: "Traceback (most recent call last):\n  File \"x.py\"\nKeyboardInterrupt\n"), "KeyboardInterrupt")
        XCTAssertNil(FailureDetails.exception(in: "Note: something went wrong\nError: no such folder /Users/player"))
        XCTAssertNil(FailureDetails.exception(in: "Traceback (most recent call last):\n  File \"x.py\"\nNo space left on /Volumes/Jeux: what now\n"))
        XCTAssertEqual(FailureDetails.place("library.scan"), "library.scan")
        XCTAssertNil(FailureDetails.place("library"))
        XCTAssertNil(FailureDetails.place("a.b.c"))
    }

    /// A NUP read whole before its build (NupCheck.swift): found damaged,
    /// its check as the engine says it (api.py, checks.states); the NUPs
    /// that wait for theirs; a check state the app does not know, not told.
    func testANupFoundDamagedAndItsCheck() throws {
        let json = #"""
            {"nup_checks": 2, "games": [
              {"title_id": "0100A3D008C5C000", "name": "A game", "kind": "nup", "state": "damaged", "reasons": ["damaged"],
               "detail": "Damaged file: copy the game again or make its NUP again. 3 of the 214 files in its NUP are not the ones it says it holds",
               "check": {"state": "damaged", "files": 214, "damaged": 3, "at": "2026-12-01T09:00:00+00:00", "commit": "b635080f1e2d",
                         "log": "/tmp/logs/checks/0100A3D008C5C000.log", "key": "5f0e3b2a91c4d7e8"}},
              {"title_id": "0100152000022000", "name": "Another", "kind": "nup", "state": "due", "reasons": ["new"],
               "check": {"state": "checking", "files": 0, "damaged": 0, "at": "", "commit": "", "log": "", "key": ""}},
              {"title_id": "01007EF00011E000", "name": "A third", "kind": "nup", "state": "due", "reasons": ["new"],
               "check": {"state": "something_new", "files": "many"}},
              {"title_id": "0100000000010000", "name": "Packages", "kind": "packages", "state": "due", "check": null}]}
            """#
        let library = try JSONDecoder().decode(Library.self, from: Data(json.utf8))
        XCTAssertEqual(library.nupChecks, 2)
        let damaged = library.games[0]
        XCTAssertEqual(damaged.state, .damaged)
        XCTAssertEqual(damaged.check, NupCheck(state: .damaged, files: 214, damaged: 3, at: "2026-12-01T09:00:00+00:00", commit: "b635080f1e2d",
                                               log: "/tmp/logs/checks/0100A3D008C5C000.log", key: "5f0e3b2a91c4d7e8"))
        XCTAssertEqual(damaged.check?.date, ISODate.parse("2026-12-01T09:00:00+00:00"))
        XCTAssertEqual(damaged.check?.pending, false)
        let checking = try XCTUnwrap(library.games[1].check)
        XCTAssertEqual(checking.state, .checking)
        XCTAssertTrue(checking.pending)
        XCTAssertNil(checking.date)
        XCTAssertEqual(library.games[2].check?.state, .unknown)
        XCTAssertEqual(library.games[2].check?.files, 0)
        XCTAssertNil(library.games[3].check)
        // An engine without the check: none, and no NUP waiting.
        XCTAssertNil(try JSONDecoder().decode(Library.self, from: Data(#"{"games": []}"#.utf8)).nupChecks)
        // Nor one that builds a game from several NUPs.
        XCTAssertNil(damaged.nups)
        XCTAssertFalse(damaged.inSeveralNups)
        XCTAssertNil(damaged.check?.nupName)
    }

    /// A game split over several .nup files (cartouche_builder/nups.py): how
    /// many, and the one its check is of, by its name; a game in one NUP,
    /// whose check names none, and one of another kind.
    func testAGameSplitOverSeveralNups() throws {
        let json = #"""
            {"nup_checks": 1, "games": [
              {"title_id": "0100A3D008C5C000", "name": "A game", "kind": "nup", "nups": 3, "state": "damaged", "reasons": ["damaged"],
               "check": {"state": "damaged", "files": 52, "damaged": 3, "at": "2026-12-01T09:00:00+00:00", "commit": "b635080f1e2d",
                         "log": "/tmp/logs/checks/0100A3D008C5C000-5f0e3b2a.log", "key": "5f0e3b2a91c4d7e8",
                         "nup": "/Games/A game/Its update [v131072].nup", "left": 1}},
              {"title_id": "0100152000022000", "name": "Another", "kind": "nup", "nups": 1, "state": "due", "reasons": ["new"],
               "check": {"state": "waiting", "files": 0, "damaged": 0, "at": "", "commit": "", "log": "", "key": "", "nup": "", "left": 1}},
              {"title_id": "0100000000010000", "name": "Packages", "kind": "packages", "nups": 0, "state": "due", "check": null}]}
            """#
        let games = try JSONDecoder().decode(Library.self, from: Data(json.utf8)).games
        XCTAssertEqual(games.map(\.nups), [3, 1, 0])
        XCTAssertEqual(games.map(\.inSeveralNups), [true, false, false])
        XCTAssertEqual(games[0].check?.nup, "/Games/A game/Its update [v131072].nup")
        XCTAssertEqual(games[0].check?.nupName, "Its update [v131072].nup")
        XCTAssertNil(games[1].check?.nupName)
    }

    /// Builds made with nxnative's commands beside a game's files
    /// (Handmade.swift, decision 209), as the engine says them (api.py,
    /// handmade.describe): its IPA in the games folder already, its build
    /// saying where it was made; its Mac app being copied there; another
    /// game's IPA waiting for room; an engine without them.
    func testBuildsMadeWithNxnativesCommandsAndTheirCopy() throws {
        let json = #"""
            {"taking_in": 2, "games": [
              {"title_id": "0100E2E000A10000", "name": "Paper Lantern", "kind": "packages", "state": "up_to_date", "reasons": ["up_to_date"],
               "build": {"commit": "b635080f1e2d", "built_at": "2026-12-01T09:00:00+00:00", "origin": "handmade",
                         "source": "/Games/Paper Lantern [0100E2E000A10000]/PaperLantern.ipa"},
               "mac": {"reason": "handmade", "build": {"commit": "b635080f1e2d", "built_at": "2026-12-01T09:05:00+00:00", "origin": "handmade",
                                                       "source": "/Games/Paper Lantern [0100E2E000A10000]/Paper Lantern.app"}},
               "handmade": {"ipa": {"path": "/Games/Paper Lantern [0100E2E000A10000]/PaperLantern.ipa", "name": "PaperLantern.ipa",
                                    "built_at": "2026-12-01T09:00:00+00:00", "commit": "b635080f1e2d", "due": false, "last": null},
                            "app": {"path": "/Games/Paper Lantern [0100E2E000A10000]/Paper Lantern.app", "name": "Paper Lantern.app",
                                    "built_at": "2026-12-01T09:05:00+00:00", "commit": "b635080f1e2d", "due": true, "last": null},
                            "now": "app"}},
              {"title_id": "0100F00000A20000", "name": "Stray Comet", "kind": "packages", "state": "no_profile", "reasons": ["no_profile"],
               "handmade": {"ipa": {"path": "/Games/Stray Comet/StrayComet.ipa", "built_at": "2026-12-01T08:00:00+00:00", "commit": "b635080f1e2d",
                                    "due": true, "last": {"result": "no_room", "needed": 31, "free": 12, "at": "2026-12-01T08:01:00+00:00"}},
                            "app": null, "now": ""}},
              {"title_id": "0100000000010000", "name": "Packages", "kind": "packages", "state": "due", "handmade": null}]}
            """#
        let library = try JSONDecoder().decode(Library.self, from: Data(json.utf8))
        XCTAssertEqual(library.takingIn, 2)
        let lantern = library.games[0]
        XCTAssertEqual(lantern.build?.origin, "handmade")
        XCTAssertEqual(lantern.build?.source, "/Games/Paper Lantern [0100E2E000A10000]/PaperLantern.ipa")
        XCTAssertEqual(lantern.mac?.build?.source, "/Games/Paper Lantern [0100E2E000A10000]/Paper Lantern.app")
        let made = try XCTUnwrap(lantern.handmade)
        XCTAssertNil(made.ipaDue)
        XCTAssertEqual(made.appDue?.name, "Paper Lantern.app")
        XCTAssertEqual(made.appDue?.date, ISODate.parse("2026-12-01T09:05:00+00:00"))
        XCTAssertEqual(made.now, "app")
        let comet = try XCTUnwrap(library.games[1].handmade)
        XCTAssertEqual(comet.ipaDue?.name, "StrayComet.ipa")
        XCTAssertEqual(comet.ipaDue?.last, GameHandmade.Last(result: "no_room", needed: 31, free: 12))
        XCTAssertNil(comet.app)
        XCTAssertEqual(comet.now, "")
        XCTAssertNil(library.games[2].handmade)
        XCTAssertNil(library.games[2].build?.source)
        // An engine without them: no build of the kind, none copied.
        XCTAssertNil(try JSONDecoder().decode(Library.self, from: Data(#"{"games": []}"#.utf8)).takingIn)
    }

    func testAGameStateTheAppDoesNotKnowIsUnknown() throws {
        let data = Data(#"{"title_id": "0100000000010000", "name": "A game", "state": "something_new"}"#.utf8)
        let game = try JSONDecoder().decode(Game.self, from: data)
        XCTAssertEqual(game.state, .unknown)
        XCTAssertTrue(game.followed)
        XCTAssertEqual(game.reasons, [])
    }
}
