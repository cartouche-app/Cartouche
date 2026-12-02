import XCTest
@testable import CartoucheCore

/// The mods that change a game's code (CartoucheModCode.swift,
/// CartoucheMods.swift): a Mac takes their code plugins and the game takes
/// them once prepared for its build; an iPhone refuses them, one come from
/// a Mac too, and what a Mac prepared never follows them (CartoucheKits).
final class CartoucheModCodeTests: XCTestCase {
    private let game = "0100F2C0115B6000"
    private let build = "0123456789ab"
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheModCodeTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var documents: URL { root.appendingPathComponent("Mac/0100F2C0115B6000", isDirectory: true) }
    private var iPhone: URL { root.appendingPathComponent("iPhone/Documents", isDirectory: true) }
    private var mac: CartoucheModsHost { .mac(build: build) }

    private func file(_ path: String, in folder: URL, _ text: String = "data") throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func exists(_ path: String, in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path)
    }

    private func items(_ paths: [String]) -> [CartoucheModItem] {
        paths.map { path in
            path.hasSuffix("/") ? CartoucheModItem(path: path, isFolder: true) : CartoucheModItem(path: path, size: 10)
        }
    }

    /// What nxnative's prepare_mod.py writes for PLUGINS of the mod NAME.
    private func prepare(_ name: String, plugins: [String] = ["subsdk9"], in documents: URL) throws {
        for plugin in plugins {
            try file("mods/" + name + "/exefs/nxnative/" + plugin + ".patched.bin", in: documents, "rewritten")
            try file("mods/" + name + "/exefs/nxnative/" + plugin + ".fixups.tsv", in: documents, "# fixups")
        }
    }

    /// A mod of romfs and code, as the Mods page adds it on a Mac.
    private func addCodeMod(_ name: String = "Compass", in documents: URL, on: Bool = true) throws {
        let pick = root.appendingPathComponent("Picked/" + name, isDirectory: true)
        try file("romfs/script/main.blua", in: pick, "script")
        try file("exefs/subsdk9", in: pick, "NSO0plugin")
        try file("exefs/main.npdm", in: pick, "npdm")
        var mods = CartoucheMods.load(in: documents, host: mac)
        let folder = CartoucheMods.folder(in: documents).appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for part in ["romfs", "exefs"] {
            try FileManager.default.copyItem(at: pick.appendingPathComponent(part), to: folder.appendingPathComponent(part))
        }
        mods.insert(CartoucheMod(folder: name, name: name, isOn: on, files: 3, size: 30, added: Date()), at: 0)
        try CartoucheMods.save(mods, in: documents)
    }

    // MARK: Its files

    func testAPluginIsASubsdkAndItsNumberAndAnythingElseButItsDescriptionIsRefused() {
        XCTAssertTrue(CartoucheModCode.isPlugin("subsdk9"))
        XCTAssertTrue(CartoucheModCode.isPlugin("subsdk12"))
        XCTAssertFalse(CartoucheModCode.isPlugin("subsdk"))
        XCTAssertFalse(CartoucheModCode.isPlugin("subsdk9.bak"))
        XCTAssertTrue(CartoucheModCode.isPlugin("subsdk123456789"))
        XCTAssertFalse(CartoucheModCode.isPlugin("subsdk1234567890"))
        XCTAssertEqual(CartoucheModCode.classify(["subsdk10", "main.npdm", "subsdk2", ".DS_Store"]),
                       CartoucheModCodeFiles(plugins: ["subsdk2", "subsdk10"], refused: []))
        XCTAssertEqual(CartoucheModCode.classify(["main", "main.npdm", "subsdk0"]),
                       CartoucheModCodeFiles(plugins: ["subsdk0"], refused: ["main"]))
        // Its description alone is no code.
        XCTAssertNil(CartoucheModCode.classify(["main.npdm", "._main.npdm"]))
    }

    func testTheGamesBuildIsTheCommitItsAppNames() throws {
        let app = root.appendingPathComponent("Game.app", isDirectory: true)
        let info: [String: Any] = ["DMTitleID": game, "DMCommit": "0123456789ab"]
        try file("Contents/Info.plist", in: app)
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
        XCTAssertEqual(CartoucheModCode.build(ofApp: app), "0123456789ab")
        XCTAssertNil(CartoucheModCode.build(ofApp: root.appendingPathComponent("Other.app")))
    }

    // MARK: What the player picked

    func testAMacTakesAModsCodeBesideItsRomfsAndAnIPhoneDoesNot() throws {
        let picked = items(["Compass/romfs/script/main.blua", "Compass/exefs/subsdk9", "Compass/exefs/main.npdm"])
        let onMac = try CartoucheMods.plan(picked, pickName: "Compass", titleIds: [game], host: mac)
        XCTAssertEqual(onMac.found, [CartoucheModFound(name: "Compass", romfs: "Compass/romfs", files: 3, size: 30,
                                                       exefs: "Compass/exefs")])
        XCTAssertThrowsError(try CartoucheMods.plan(picked, pickName: "Compass", titleIds: [game])) { error in
            XCTAssertEqual(error as? CartoucheModProblem, .code)
        }
    }

    func testAModThatReplacesTheGamesOwnCodeIsRefusedOnAMacToo() throws {
        let pack = try CartoucheMods.plan(items(["Pack/Hooks/romfs/a", "Pack/Hooks/exefs/subsdk9",
                                                 "Pack/Overhaul/romfs/a", "Pack/Overhaul/exefs/main", "Pack/Overhaul/exefs/main.npdm"]),
                                          pickName: "Pack", titleIds: [game], host: mac)
        XCTAssertEqual(pack.found.map(\.name), ["Hooks"])
        XCTAssertEqual(pack.refused, [CartoucheModRefused(name: "Overhaul", problem: .replacesCode)])
        // Its description alone changes nothing: a mod of files.
        let described = try CartoucheMods.plan(items(["M/romfs/a", "M/exefs/main.npdm"]), pickName: "M", titleIds: [game], host: mac)
        XCTAssertEqual(described.found.map(\.exefs), [nil])
    }

    func testAModOfCodeAloneComesToAMacOnly() throws {
        let picked = items(["Hooks/exefs/subsdk3", "Hooks/exefs/main.npdm", "Hooks/readme.txt"])
        let onMac = try CartoucheMods.plan(picked, pickName: "Hooks", titleIds: [game], host: mac)
        XCTAssertEqual(onMac.found, [CartoucheModFound(name: "Hooks", romfs: "", files: 2, size: 20, exefs: "Hooks/exefs",
                                                       hasRomfs: false)])
        XCTAssertThrowsError(try CartoucheMods.plan(picked, pickName: "Hooks", titleIds: [game])) { error in
            XCTAssertEqual(error as? CartoucheModProblem, .code)
        }
        // A folder named exefs inside the romfs is the game's files.
        XCTAssertEqual(try CartoucheMods.plan(items(["M/romfs/exefs/a"]), pickName: "M", titleIds: [game], host: mac).found.map(\.exefs),
                       [nil])
    }

    func testAMacAddsAModsCodeInLowerCaseWithoutWhatAnotherMacPrepared() async throws {
        let pick = root.appendingPathComponent("Picked/Compass", isDirectory: true)
        try file("romfs/script/main.blua", in: pick)
        try file("ExeFS/subsdk9", in: pick, "NSO0")
        try file("ExeFS/main.npdm", in: pick)
        try file("ExeFS/.DS_Store", in: pick)
        try file("ExeFS/nxnative/subsdk9.patched.bin", in: pick)
        let read = try await CartoucheMods.read(pick, titleIds: [game], host: mac)
        let came = try await CartoucheMods.add(read.found, of: read, to: documents, on: true, gameVersion: "1.0.0")
        XCTAssertEqual(came.map(\.folder), ["Compass"])
        let mod = CartoucheMods.folder(in: documents).appendingPathComponent("Compass", isDirectory: true)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: mod.appendingPathComponent("exefs").path).sorted(),
                       ["main.npdm", "subsdk9"])
        XCTAssertTrue(exists("romfs/script/main.blua", in: mod))
        // From its ZIP too.
        let zip = root.appendingPathComponent("Hooks.zip")
        let sink = try CartoucheFileSink(zip)
        let writer = CartoucheZipWriter(sink: sink)
        try await writer.addFile("Hooks/exefs/subsdk3", from: pick.appendingPathComponent("ExeFS/subsdk9"), date: Date())
        try await writer.addFile("Hooks/exefs/nxnative/subsdk3.patched.bin", from: pick.appendingPathComponent("ExeFS/subsdk9"),
                                 date: Date())
        try await writer.finish()
        try sink.close()
        let zipped = try await CartoucheMods.read(zip, titleIds: [game], host: mac)
        _ = try await CartoucheMods.add(zipped.found, of: zipped, to: documents, on: false, gameVersion: nil)
        let hooks = CartoucheMods.folder(in: documents).appendingPathComponent("Hooks", isDirectory: true)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: hooks.path), ["exefs"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: hooks.appendingPathComponent("exefs").path), ["subsdk3"])
    }

    // MARK: Prepared for the game's build

    func testTheGameTakesAModsCodeOnceItIsPreparedForItsBuild() throws {
        try addCodeMod(in: documents)
        var mods = CartoucheMods.load(in: documents, host: mac)
        XCTAssertNil(mods[0].problem)
        XCTAssertEqual(mods[0].code, .toPrepare(1))
        XCTAssertTrue(mods[0].isOnHere)
        XCTAssertFalse(mods[0].isTaken)
        XCTAssertNil(CartoucheMods.overlay(mods, documents: documents, gameDocuments: documents))

        try prepare("Compass", in: documents)
        // What nxnative wrote, before Cartouche notes it: not yet.
        XCTAssertEqual(CartoucheMods.load(in: documents, host: mac)[0].code, .toPrepare(1))
        try CartoucheModCode.markPrepared(CartoucheMods.folder(in: documents).appendingPathComponent("Compass"), build: build,
                                          nxnative: build)
        mods = CartoucheMods.load(in: documents, host: mac)
        XCTAssertEqual(mods[0].code, .prepared(1))
        XCTAssertTrue(mods[0].isTaken)
        XCTAssertEqual(try CartoucheMods.prepareStart(documents: documents, gameDocuments: documents, host: mac), 1)
        let line = try String(contentsOf: documents.appendingPathComponent("env.txt"), encoding: .utf8)
        XCTAssertTrue(line.contains("DM_ROMFS_OVERLAY=" + documents.appendingPathComponent("mods/Compass/romfs").path))

        // The game built anew: prepared again before it takes it.
        let rebuilt = CartoucheMods.load(in: documents, host: .mac(build: "fedcba987654"))
        XCTAssertEqual(rebuilt[0].code, .toPrepare(1))
        XCTAssertEqual(try CartoucheMods.prepareStart(documents: documents, gameDocuments: documents, host: .mac(build: "fedcba987654")), 0)
        XCTAssertFalse(exists("env.txt", in: documents))
    }

    func testAPluginChangedSinceItsPreparationIsPreparedAgain() throws {
        try addCodeMod(in: documents)
        try prepare("Compass", in: documents)
        let mod = CartoucheMods.folder(in: documents).appendingPathComponent("Compass")
        try CartoucheModCode.markPrepared(mod, build: build, nxnative: build)
        try file("exefs/subsdk9", in: mod, "NSO0another")
        XCTAssertEqual(CartoucheModCode.state(of: mod, build: build), .toPrepare(1))
    }

    func testWhyItsCodeWasNotPreparedShowsUntilItIs() throws {
        try addCodeMod(in: documents)
        let mod = CartoucheMods.folder(in: documents).appendingPathComponent("Compass")
        try CartoucheModCode.markFailed(mod, build: build, message: "subsdk9 is not an NSO binary")
        XCTAssertEqual(CartoucheMods.load(in: documents, host: mac)[0].code, .failed("subsdk9 is not an NSO binary"))
        // For another build, it is to prepare again.
        XCTAssertEqual(CartoucheModCode.state(of: mod, build: "fedcba987654"), .toPrepare(1))
        try prepare("Compass", in: documents)
        try CartoucheModCode.markPrepared(mod, build: build, nxnative: build)
        XCTAssertEqual(CartoucheModCode.state(of: mod, build: build), .prepared(1))
        XCTAssertFalse(exists(".cartouche-code.json", in: mod))
    }

    func testAModWhoseCodeWaitsTurnsOnAndCountsAmongThoseOn() throws {
        try addCodeMod(in: documents, on: false)
        let mods = try CartoucheMods.turn("Compass", on: true, in: documents, host: mac)
        XCTAssertTrue(mods[0].isOn)
        XCTAssertEqual(mods[0].code, .toPrepare(1))
    }

    func testAModOfCodeAloneNamesItsFolderOnTheLine() throws {
        try file("mods/Hooks/exefs/subsdk3", in: documents, "NSO0")
        try CartoucheMods.save([CartoucheMod(folder: "Hooks", name: "Hooks", isOn: true, files: 1, size: 4, added: Date())],
                               in: documents)
        try prepare("Hooks", plugins: ["subsdk3"], in: documents)
        try CartoucheModCode.markPrepared(CartoucheMods.folder(in: documents).appendingPathComponent("Hooks"), build: build,
                                          nxnative: build)
        let mods = CartoucheMods.load(in: documents, host: mac)
        XCTAssertNil(mods[0].problem)
        XCTAssertEqual(CartoucheMods.overlay(mods, documents: documents, gameDocuments: documents),
                       documents.appendingPathComponent("mods/Hooks/romfs").path)
        // An iPhone shows it, refused for its code, not for a romfs it lacks.
        XCTAssertEqual(CartoucheMods.load(in: documents)[0].problem, .code)
    }

    // MARK: On an iPhone

    func testAnIPhoneKeepsAModOfCodeOffAsTheMacSetIt() throws {
        try addCodeMod(in: iPhone)
        let mods = CartoucheMods.load(in: iPhone)
        XCTAssertEqual(mods[0].problem, .code)
        XCTAssertNil(mods[0].code)
        XCTAssertTrue(mods[0].isOn)
        XCTAssertFalse(mods[0].isTaken)
        XCTAssertEqual(try CartoucheMods.prepareStart(documents: iPhone, gameDocuments: iPhone), 0)
        XCTAssertThrowsError(try CartoucheMods.turn("Compass", on: true, in: iPhone)) { error in
            XCTAssertEqual(error as? CartoucheModProblem, .code)
        }
        // Moved, it keeps its switch.
        let moved = try CartoucheMods.move("Compass", by: 1, in: iPhone)
        XCTAssertTrue(moved[0].isOn)
    }

    func testWhatAMacPreparedNeverFollowsTheModAndPreparingAgainSendsNothing() async throws {
        let there = root.appendingPathComponent("Saves/Game [0100F2C0115B6000]/mods", isDirectory: true)
        let place = "server|/Saves"
        try addCodeMod(in: documents)
        try prepare("Compass", in: documents)
        let mod = CartoucheMods.folder(in: documents).appendingPathComponent("Compass")
        try CartoucheModCode.markPrepared(mod, build: build, nxnative: build)
        var moved = try await CartoucheKits.keep(.mods, in: documents, there: CartoucheKitFolder(there), place: place, fetching: true,
                                                 quiet: { true })
        XCTAssertEqual(moved.sent, 2)
        // Prepared again, for another build, nxnative's work folder there
        // while it writes: nothing goes.
        try prepare("Compass", in: documents)
        try file("mods/Compass/exefs/nxnative/subsdk9.patched.bin", in: documents, "rewritten again, longer")
        try file("mods/Compass/exefs/nxnative.tmp/subsdk9.patched.bin", in: documents, "being rewritten")
        try CartoucheModCode.markPrepared(mod, build: "fedcba987654", nxnative: "fedcba987654")
        moved = try await CartoucheKits.keep(.mods, in: documents, there: CartoucheKitFolder(there), place: place, fetching: true,
                                             quiet: { true })
        XCTAssertFalse(moved.moved)

        // The iPhone takes its romfs and its code, without what the Mac
        // prepared, and refuses it there.
        moved = try await CartoucheKits.keep(.mods, in: iPhone, there: CartoucheKitFolder(there), place: place, fetching: true,
                                             quiet: { true })
        XCTAssertEqual(moved.fetched, 2)
        XCTAssertTrue(exists("mods/Compass/exefs/subsdk9", in: iPhone))
        XCTAssertTrue(exists("mods/Compass/romfs/script/main.blua", in: iPhone))
        XCTAssertFalse(exists("mods/Compass/exefs/nxnative", in: iPhone))
        let mods = CartoucheMods.load(in: iPhone)
        XCTAssertEqual(mods.map(\.problem), [.code])
        XCTAssertEqual(mods.map(\.isOn), [true])
        // And sends nothing back.
        moved = try await CartoucheKits.keep(.mods, in: iPhone, there: CartoucheKitFolder(there), place: place, fetching: true,
                                             quiet: { true })
        XCTAssertFalse(moved.moved)
    }
}
