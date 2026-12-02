//
//  MacModCodeTests.swift
//  BuilderKitTests
//
//  A mod's code, prepared for the build of the game's app on this Mac
//  (MacModCode, decision 212): noted beside the mod once the engine
//  rewrote it, for the build its app names, or why nxnative could not;
//  nothing noted when the Builder has not set nxnative up; one preparation
//  of a mod at a time; and before a start, the mods on whose code waits,
//  as once the game was built anew. The engine here is the tests' own,
//  which writes what nxnative's script writes.
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

final class MacModCodeTests: XCTestCase {
    private var folder: URL!
    private var documents: URL!
    private var app: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("MacModCodeTests-\(UUID().uuidString)", isDirectory: true)
        documents = folder.appendingPathComponent("0100000000010000", isDirectory: true)
        app = folder.appendingPathComponent("Fake Game.app", isDirectory: true)
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try build("0123456789ab")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The game's app, built by nxnative's commit BUILD, as its Info.plist
    /// names it.
    private func build(_ build: String) throws {
        let contents = app.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let info: [String: Any] = ["DMTitleID": "0100000000010000", "DMCommit": build]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
    }

    /// A mod with a plugin beside its romfs, as the Mods page adds it, on
    /// or off.
    @discardableResult
    private func mod(_ name: String, on: Bool = true) throws -> URL {
        let mod = CartoucheMods.folder(in: documents).appendingPathComponent(name, isDirectory: true)
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: mod.appendingPathComponent("romfs", isDirectory: true), withIntermediateDirectories: true)
        try Data("data".utf8).write(to: mod.appendingPathComponent("romfs/data.bin"))
        try fileManager.createDirectory(at: mod.appendingPathComponent("exefs", isDirectory: true), withIntermediateDirectories: true)
        try Data("NSO0 \(name)".utf8).write(to: mod.appendingPathComponent("exefs/subsdk9"))
        try CartoucheMods.turn(name, on: on, in: documents, host: .mac(build: nil))
        return mod
    }

    private func state(_ name: String) -> CartoucheModCodeState? {
        CartoucheMods.load(in: documents, host: .mac(build: CartoucheModCode.build(ofApp: app))).first { $0.folder == name }?.code
    }

    /// What nxnative's script writes of the mod's plugin, for the engine
    /// of the tests: the mods it was asked for, and the builds.
    private actor Asked {
        var mods: [String] = []
        var builds: [String?] = []

        func add(_ mod: URL, _ build: String?) {
            mods.append(mod.lastPathComponent)
            builds.append(build)
        }
    }

    private func engine(_ asked: Asked, failing: [String: EngineFailure] = [:], wait: UInt64 = 0) -> MacModCode {
        MacModCode { mod, build in
            await asked.add(mod, build)
            if wait > 0 { try await Task.sleep(nanoseconds: wait) }
            if let failure = failing[mod.lastPathComponent] { throw failure }
            let prepared = mod.appendingPathComponent("exefs/nxnative", isDirectory: true)
            try FileManager.default.createDirectory(at: prepared, withIntermediateDirectories: true)
            try Data("patched".utf8).write(to: prepared.appendingPathComponent("subsdk9.patched.bin"))
            try Data("fixups".utf8).write(to: prepared.appendingPathComponent("subsdk9.fixups.tsv"))
            return ModCodeAnswer(plugins: 1, nxnative: build ?? "fedcba987654", matched: build != nil)
        }
    }

    func testAModsCodeIsPreparedForTheBuildItsGamesAppNames() async throws {
        let compass = try mod("Compass")
        XCTAssertEqual(state("Compass"), .toPrepare(1))
        let asked = Asked()
        let answer = try await engine(asked).prepare(compass, app: app)
        XCTAssertEqual(answer.nxnative, "0123456789ab")
        let builds = await asked.builds
        XCTAssertEqual(builds, ["0123456789ab"])
        XCTAssertEqual(state("Compass"), .prepared(1))
        // The game built anew: prepared again before it starts.
        try build("ba9876543210")
        XCTAssertEqual(state("Compass"), .toPrepare(1))
    }

    func testWhyNxnativeCouldNotIsNotedAndABuilderNotSetUpNotesNothing() async throws {
        let broken = try mod("Broken")
        let early = try mod("Early")
        let asked = Asked()
        let modCode = engine(asked, failing: [
            "Broken": EngineFailure(kind: "mod_code", message: "nxnative could not prepare the mod’s code: Broken/exefs/subsdk9 is not an NSO binary"),
            "Early": EngineFailure(kind: "blocked", message: "The Builder has not set up nxnative on this Mac yet"),
        ])
        do {
            try await modCode.prepare(broken, app: app)
            XCTFail("prepared")
        } catch let failure as EngineFailure {
            XCTAssertEqual(failure.kind, "mod_code")
        }
        XCTAssertEqual(state("Broken"), .failed("nxnative could not prepare the mod’s code: Broken/exefs/subsdk9 is not an NSO binary"))
        do {
            try await modCode.prepare(early, app: app)
            XCTFail("prepared")
        } catch let failure as EngineFailure {
            XCTAssertEqual(failure.kind, "blocked")
        }
        XCTAssertEqual(state("Early"), .toPrepare(1))
        // Prepared since: why it was not goes.
        try await engine(Asked()).prepare(broken, app: app)
        XCTAssertEqual(state("Broken"), .prepared(1))
        XCTAssertFalse(FileManager.default.fileExists(atPath: broken.appendingPathComponent(".cartouche-code.json").path))
    }

    func testAModIsPreparedOnceAtATime() async throws {
        let compass = try mod("Compass")
        let asked = Asked()
        let modCode = engine(asked, wait: 300_000_000)
        async let first = modCode.prepare(compass, app: app)
        async let second = modCode.prepare(compass, app: app)
        let answers = try await [first, second]
        XCTAssertEqual(answers.map(\.plugins), [1, 1])
        let mods = await asked.mods
        XCTAssertEqual(mods, ["Compass"])
    }

    func testBeforeAStartTheModsOnWhoseCodeWaitsArePrepared() async throws {
        try mod("Compass")
        try mod("Map", on: false)
        let broken = try mod("Broken")
        let asked = Asked()
        let failing = ["Broken": EngineFailure(kind: "mod_code", message: "not an NSO binary")]
        // Broken fails: the game starts all the same, without it.
        let prepared = await engine(asked, failing: failing).prepareBeforeStart(documents: documents, app: app)
        XCTAssertEqual(prepared, 1)
        var mods = await asked.mods
        XCTAssertEqual(mods.sorted(), ["Broken", "Compass"])
        XCTAssertEqual(state("Compass"), .prepared(1))
        XCTAssertEqual(state("Map"), .toPrepare(1))
        XCTAssertEqual(try CartoucheMods.prepareStart(documents: documents, gameDocuments: documents,
                                                      host: .mac(build: CartoucheModCode.build(ofApp: app))), 1)
        let line = try String(contentsOf: documents.appendingPathComponent("env.txt"), encoding: .utf8)
        XCTAssertTrue(line.contains("/mods/Compass/romfs"), line)
        XCTAssertFalse(line.contains("Broken"), line)

        // The next start: nxnative said why Broken's was not, for this
        // build, and is not asked again; the game built anew, both are.
        let again = Asked()
        var count = await engine(again).prepareBeforeStart(documents: documents, app: app)
        XCTAssertEqual(count, 0)
        mods = await again.mods
        XCTAssertEqual(mods, [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: broken.path).sorted(), [".cartouche-code.json", "exefs", "romfs"])
        try build("ba9876543210")
        count = await engine(again).prepareBeforeStart(documents: documents, app: app)
        XCTAssertEqual(count, 2)
        mods = await again.mods
        XCTAssertEqual(mods.sorted(), ["Broken", "Compass"])
    }
}
