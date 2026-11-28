import XCTest
@testable import CartoucheCore

/// A game's cheats (CartoucheCheats.swift): its build, read in its bundle;
/// a cheat file, read as nxnative reads it; what the player picks, read;
/// the files kept in the game's folder with the player's ticks; and the
/// line of its env.txt that hands their folder to nxnative before each
/// start.
final class CartoucheCheatsTests: XCTestCase {
    private let game = "0100F2C0115B6000"
    private let build = "DF154E1D08E39646"
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheCheatsTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var documents: URL { root.appendingPathComponent("Documents", isDirectory: true) }

    private var module: CartoucheGameModule { CartoucheGameModule(buildId: build, codeEnd: 0x6A_3C10) }

    private func file(_ path: String, in folder: URL, _ text: String) throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    /// A file as cheat sites share them: credits, a master code, cheats,
    /// one name twice.
    private let sample = """
    [Cheats by someone]

    {Master Code}
    580F0000 01A2B3C8

    [Max HP]
    04100000 00123456 0000270F

    [Max Gold]
    580F0000 01A2B3C8
    780F0000 00000040
    640F0000 00000000 05F5E0FF
    [Max Gold]
    04100000 00123460 05F5E0FF
    """

    // MARK: The game's build

    func testTheBuildIsReadFromTheRewritersTableOfMain() throws {
        let fixups = "# TEXT_END 0x6a3c10\n# BUILD_ID df154e1d08e396461a2b3c4d5e6f7081\n# PATCH_OFF 0x9c4000\n0x10\tsvc\n"
        XCTAssertEqual(CartoucheCheats.module(inFixups: fixups), CartoucheGameModule(buildId: build, codeEnd: 0x6A_3C10))
        // An iPhone's app keeps it in dm/, a Mac app's Contents in
        // Resources/dm/, a game of several programs in dm/p0/.
        let phone = root.appendingPathComponent("Game.app", isDirectory: true)
        try file("dm/main.fixups.tsv", in: phone, fixups)
        XCTAssertEqual(CartoucheCheats.module(ofBundle: phone)?.buildId, build)
        let mac = root.appendingPathComponent("Game Mac.app/Contents", isDirectory: true)
        try file("Resources/dm/p0/main.fixups.tsv", in: mac, fixups)
        XCTAssertEqual(CartoucheCheats.module(ofBundle: mac)?.codeEnd, 0x6A_3C10)
        // Older rewriters wrote no build.
        XCTAssertNil(CartoucheCheats.module(inFixups: "# TEXT_END 0x4000\n"))
        XCTAssertNil(CartoucheCheats.module(ofBundle: root.appendingPathComponent("Other.app", isDirectory: true)))
    }

    func testAFilesBuildIsItsNameOfSixteenHexadecimalDigits() {
        XCTAssertEqual(CartoucheCheats.buildId(ofFileName: "df154e1d08e39646.TXT"), build)
        XCTAssertNil(CartoucheCheats.buildId(ofFileName: "readme.txt"))
        XCTAssertNil(CartoucheCheats.buildId(ofFileName: "DF154E1D08E39646.enabled"))
        XCTAssertNil(CartoucheCheats.buildId(ofFileName: "DF154E1D08E3964.txt"))
        // Digits of another script are not nxnative's.
        XCTAssertNil(CartoucheCheats.buildId(ofFileName: "DF154E1D08E3964６.txt"))
    }

    // MARK: Reading a file

    func testAFileGivesItsCheatsItsMasterAndItsLabelsAsNxnativeReadsThem() {
        let cheats = CartoucheCheats.parse(sample)
        XCTAssertEqual(cheats.map(\.name), ["Cheats by someone", "Master Code", "Max HP", "Max Gold", "Max Gold"])
        XCTAssertEqual(cheats.map(\.kind), [.label, .master, .cheat, .cheat, .cheat])
        // The second of a name is "Name #2" in <build ID>.enabled.
        XCTAssertEqual(cheats.map(\.key), ["Cheats by someone", "Master Code", "Max HP", "Max Gold", "Max Gold #2"])
        // A master always runs; the others start off.
        XCTAssertEqual(cheats.map(\.isOn), [false, true, false, false, false])
        XCTAssertEqual(cheats.map(\.problem), [nil, nil, nil, nil, nil])
    }

    func testAHeaderGluedToACodeWordStartsItsOwnCheat() {
        let cheats = CartoucheCheats.parse("[One]\n04100000 00123456 00000008[Two] 04100000 00123460 00000001\n")
        XCTAssertEqual(cheats.map(\.name), ["One", "Two"])
        XCTAssertEqual(cheats.map(\.problem), [nil, nil])
        // Glued words are cut every eight digits, as dmnt reads them.
        XCTAssertEqual(CartoucheCheats.parse("[Glued]\n041000000012345600000008\n").first?.problem, nil)
    }

    func testProseIsLeftOutAndALineMixingCodeWithIsMalformed() {
        let cheats = CartoucheCheats.parse("""
        Made for version 1.0.1, enjoy!
        [Prose under it]
        Hold L to use
        04100000 00123456 00000001
        [Mixed]
        04100000 00123456 0x01
        [Odd digits]
        04100000 00123456 0000001
        [Only prose]
        Not code at all
        """)
        XCTAssertEqual(cheats.map(\.name), ["Prose under it", "Mixed", "Odd digits", "Only prose"])
        XCTAssertEqual(cheats.map(\.problem), [nil, .malformed, .malformed, .malformed])
        XCTAssertEqual(cheats.map(\.kind), [.cheat, .cheat, .cheat, .cheat])
        XCTAssertFalse(cheats[1].canTurn)
    }

    func testAnInstructionNxnativeDoesNotRunOrCutShortKeepsItsCheatOff() {
        let cheats = CartoucheCheats.parse("""
        [Logs a value]
        FFF40000 00000000
        [Pauses]
        FF000000
        [Cut short]
        04100000 00123456
        [Width eight]
        08100000 00123456 00000000 00000001
        [Width eight cut short]
        08100000 00123456 00000001
        [Buttons and a loop]
        80000040 30000000 00000004 310F0000 20000000
        [Register compare]
        C0140400 00000063 20000000
        """)
        XCTAssertEqual(cheats.map(\.problem), [.unsupported, .unsupported, .unsupported, nil, .unsupported, nil, nil])
    }

    func testOnTheIPhoneACheatThatWritesTheGamesCodeStaysOff() {
        let text = """
        [Code patch]
        04000000 00123456 52800020
        [Heap value]
        04100000 00123456 0000270F
        [Main data]
        04000000 006A4000 00000001
        [Code by a register store]
        A4F00400 00123456
        """
        // The code ends at 0x6A3C10, sealed to its 16 KB page: 0x6A4000.
        let phone = CartoucheCheats.parse(text, codeEnd: 0x6A_3C10)
        XCTAssertEqual(phone.map(\.problem), [.code, nil, nil, .code])
        // A Mac writes code.
        XCTAssertEqual(CartoucheCheats.parse(text).map(\.problem), [nil, nil, nil, nil])
    }

    func testSectionsAreTheirMarkersLabels() {
        let cheats = CartoucheCheats.parse("""
        [--SectionStart:Items--]
        [Max Gold]
        04100000 00123460 05F5E0FF
        [--SectionEnd:Items--]
        [Max HP]
        04100000 00123456 0000270F
        """)
        XCTAssertEqual(cheats.map(\.kind), [.label, .cheat, .label, .cheat])
        XCTAssertEqual(cheats.map(\.section), ["Items", "Items", "Items", nil])
        XCTAssertEqual(cheats.map(\.marksSection), [.start, nil, .end, nil])
    }

    func testTheTicksTurnOnTheirCheatsByKeyThenByName() {
        let cheats = CartoucheCheats.parse(sample)
        let on = CartoucheCheats.turnedOn(cheats, states: "Max Gold #2\r\nMax HP\nMaster Code\nGone\n")
        XCTAssertEqual(on.map(\.isOn), [false, true, true, false, true])
        // A plain name, as older files have it, turns on the next of that
        // name still off.
        XCTAssertEqual(CartoucheCheats.turnedOn(cheats, states: "Max Gold\nMax Gold\n").map(\.isOn), [false, true, false, true, true])
        XCTAssertEqual(CartoucheCheats.states(of: on), "Max HP\nMax Gold #2\n")
    }

    // MARK: The game's cheats

    func testTicksAreKeptBesideTheFileOfTheBuildAndOtherBuildsAreListedApart() throws {
        let folder = CartoucheCheats.folder(in: documents)
        try file(build + ".txt", in: folder, sample)
        try file("0123456789ABCDEF.txt", in: folder, "[Old]\n04100000 00000010 00000001\n")
        try file("readme.txt", in: folder, "not cheats")
        var shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertEqual(shelf.cheats?.count, 5)
        XCTAssertEqual(shelf.on, 0)
        XCTAssertEqual(shelf.others, [CartoucheCheatsOther(buildId: "0123456789ABCDEF", cheats: 1)])
        shelf = try CartoucheCheats.turn("Max Gold #2", on: true, of: module, refusesCode: true, in: documents)
        shelf = try CartoucheCheats.turn("Max HP", on: true, of: module, refusesCode: true, in: documents)
        XCTAssertEqual(shelf.on, 2)
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent(build + ".enabled"), encoding: .utf8), "Max HP\nMax Gold #2\n")
        // A master cannot be turned off.
        shelf = try CartoucheCheats.turn("Master Code", on: false, of: module, refusesCode: true, in: documents)
        XCTAssertEqual(shelf.cheats?.first { $0.kind == .master }?.isOn, true)
        shelf = try CartoucheCheats.turnAllOff(of: module, refusesCode: true, in: documents)
        XCTAssertEqual(shelf.on, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(build + ".enabled").path))
        // Without the installed build's file, only the others.
        try CartoucheCheats.delete(build, in: documents)
        shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertNil(shelf.cheats)
        XCTAssertEqual(shelf.others.map(\.buildId), ["0123456789ABCDEF"])
    }

    func testACheatTickedThatCannotRunIsNotWrittenAsOn() throws {
        let folder = CartoucheCheats.folder(in: documents)
        try file(build + ".txt", in: folder, "[Code patch]\n04000000 00123456 52800020\n[Heap]\n04100000 00123456 00000001\n")
        // Ticked on a Mac, whose files were copied in.
        try file(build + ".enabled", in: folder, "Code patch\nHeap\n")
        let phone = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertEqual(phone.cheats?.map(\.isOn), [false, true])
        XCTAssertEqual(phone.on, 1)
        XCTAssertEqual(CartoucheCheats.load(in: documents, module: module, refusesCode: false).on, 2)
        _ = try CartoucheCheats.turn("Heap", on: false, of: module, refusesCode: true, in: documents)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(build + ".enabled").path))
    }

    // MARK: What the player picked

    private func items(_ paths: [String]) -> [CartoucheModItem] {
        paths.map { path in
            path.hasSuffix("/") ? CartoucheModItem(path: path, isFolder: true) : CartoucheModItem(path: path, size: 100)
        }
    }

    func testTheGamesFilesAreFoundInTheMicroSDLayoutAndAnotherGamesAreRefused() throws {
        let planned = try CartoucheCheats.plan(items([
            "atmosphere/contents/0100F2C0115B6000/cheats/DF154E1D08E39646.txt",
            "atmosphere/contents/0100F2C0115B6000/cheats/0123456789abcdef.txt",
            "atmosphere/contents/01006A800016E000/cheats/AAAAAAAAAAAAAAAA.txt",
            "__MACOSX/atmosphere/contents/0100F2C0115B6000/cheats/._DF154E1D08E39646.txt",
            "readme.txt",
        ]), titleIds: [game])
        XCTAssertEqual(planned.found.map(\.buildId), ["0123456789ABCDEF", build])
        XCTAssertEqual(planned.refused, [CartoucheCheatsRefused(name: "AAAAAAAAAAAAAAAA.txt", refusal: .otherGame("01006A800016E000"))])
        // The shallowest of a build wins.
        let twice = try CartoucheCheats.plan(items(["cheats/DF154E1D08E39646.txt", "DF154E1D08E39646.txt"]), titleIds: [game])
        XCTAssertEqual(twice.found.map(\.path), ["DF154E1D08E39646.txt"])
        XCTAssertThrowsError(try CartoucheCheats.plan(items(["readme.txt", "cheats/"]), titleIds: [game])) { error in
            XCTAssertEqual(error as? CartoucheCheatsRefusal, .noFile)
        }
        XCTAssertThrowsError(try CartoucheCheats.plan(items(["../DF154E1D08E39646.txt"]), titleIds: [game])) { error in
            XCTAssertEqual(error as? CartoucheCheatsRefusal, .unsafe("../DF154E1D08E39646.txt"))
        }
        // A game Cartouche does not know takes any.
        XCTAssertEqual(try CartoucheCheats.plan(items(["contents/01006A800016E000/cheats/AAAAAAAAAAAAAAAA.txt"]), titleIds: []).found.count, 1)
    }

    func testATxtPickedAloneIsItsBuildsOrTheInstalledOnes() async throws {
        let named = root.appendingPathComponent("0123456789ABCDEF.txt")
        try file(named.lastPathComponent, in: root, sample)
        var pick = try await CartoucheCheats.read(named, titleIds: [game], module: module)
        XCTAssertEqual(pick.found, [CartoucheCheatsFound(buildId: "0123456789ABCDEF", path: "", cheats: 3, renamed: false)])
        let other = root.appendingPathComponent("Super cheats.txt")
        try file(other.lastPathComponent, in: root, sample)
        pick = try await CartoucheCheats.read(other, titleIds: [game], module: module)
        XCTAssertEqual(pick.found, [CartoucheCheatsFound(buildId: build, path: "", cheats: 3, renamed: true)])
        try CartoucheCheats.add(pick, to: documents)
        XCTAssertEqual(CartoucheCheats.load(in: documents, module: module, refusesCode: true).cheats?.count, 5)
        // Without the installed build, its build is unknown.
        do {
            _ = try await CartoucheCheats.read(other, titleIds: [game], module: nil)
            XCTFail("a .txt of no build came")
        } catch {
            XCTAssertEqual(error as? CartoucheCheatsRefusal, .noBuild)
        }
        let empty = root.appendingPathComponent("Empty.txt")
        try file(empty.lastPathComponent, in: root, "Only words here\n[Label]\n")
        do {
            _ = try await CartoucheCheats.read(empty, titleIds: [game], module: module)
            XCTFail("a file without cheats came")
        } catch {
            XCTAssertEqual(error as? CartoucheCheatsRefusal, .noCheats)
        }
    }

    func testAFolderOrAZipBringsTheFilesOfEachBuild() async throws {
        let folder = root.appendingPathComponent("Cheats pack", isDirectory: true)
        try file("atmosphere/contents/0100F2C0115B6000/cheats/" + build + ".txt", in: folder, sample)
        try file("atmosphere/contents/0100F2C0115B6000/cheats/0123456789ABCDEF.txt", in: folder, "Only prose\n")
        var pick = try await CartoucheCheats.read(folder, titleIds: [game], module: module)
        XCTAssertEqual(pick.found.map(\.buildId), [build])
        XCTAssertEqual(pick.refused, [CartoucheCheatsRefused(name: "0123456789ABCDEF.txt", refusal: .noCheats)])

        let zip = root.appendingPathComponent("Cheats.zip")
        let sink = try CartoucheFileSink(zip)
        let writer = CartoucheZipWriter(sink: sink)
        try await writer.addFolder("0100F2C0115B6000/cheats/")
        try await writer.addData("0100F2C0115B6000/cheats/" + build + ".txt", Data(sample.utf8))
        try await writer.addData("0100F2C0115B6000/romfs/Sound/bgm.bfstm", Data(repeating: 7, count: 64))
        try await writer.finish()
        try sink.close()
        pick = try await CartoucheCheats.read(zip, titleIds: [game], module: module)
        XCTAssertTrue(pick.isArchive)
        XCTAssertEqual(pick.found.map(\.cheats), [3])
        // A file of the same build takes the old one's place, its ticks kept.
        try file(build + ".txt", in: CartoucheCheats.folder(in: documents), "[Max HP]\n04100000 00000010 00000001\n")
        try file(build + ".enabled", in: CartoucheCheats.folder(in: documents), "Max HP\n")
        try CartoucheCheats.add(pick, to: documents)
        let shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertEqual(shelf.cheats?.count, 5)
        XCTAssertEqual(shelf.on, 1)
    }

    // MARK: Before a start

    func testTheLineNamesTheFolderAsTheGameSeesItOnlyWithAFile() throws {
        let game = root.appendingPathComponent("Guest/Documents", isDirectory: true)
        try file("env.txt", in: documents, "DM_FPS_TARGET=30\n")
        try CartoucheModsLine.write("/guest/mods/HD/romfs", documents: documents)
        XCTAssertEqual(try CartoucheCheats.prepareStart(documents: documents, gameDocuments: game, module: module, refusesCode: true), 0)
        let env = documents.appendingPathComponent("env.txt")
        XCTAssertFalse(try String(contentsOf: env, encoding: .utf8).contains("DM_CHEATS"))
        XCTAssertFalse(CartoucheCheats.hasFiles(in: documents))
        // The ticks alone are no file.
        try file(build + ".enabled", in: CartoucheCheats.folder(in: documents), "Max HP\n")
        XCTAssertFalse(CartoucheCheats.hasFiles(in: documents))
        try file(build + ".txt", in: CartoucheCheats.folder(in: documents), sample)
        XCTAssertTrue(CartoucheCheats.hasFiles(in: documents))
        XCTAssertEqual(try CartoucheCheats.prepareStart(documents: documents, gameDocuments: game, module: module, refusesCode: true), 1)
        let text = try String(contentsOf: env, encoding: .utf8)
        XCTAssertTrue(text.hasPrefix("DM_FPS_TARGET=30\n"))
        XCTAssertTrue(text.contains("DM_ROMFS_OVERLAY=/guest/mods/HD/romfs\n"))
        XCTAssertTrue(text.hasSuffix("# Cartouche: the game's cheats, ticked in its sheet.\nDM_CHEATS=" + game.path + "/cheats\n"))
        // Once the files are gone, so is the line, and only it.
        try CartoucheCheats.delete(build, in: documents)
        try CartoucheCheats.prepareStart(documents: documents, gameDocuments: game, module: module, refusesCode: true)
        XCTAssertEqual(try String(contentsOf: env, encoding: .utf8),
                       "DM_FPS_TARGET=30\n# Cartouche: the mods turned on in the game's sheet, in their order.\nDM_ROMFS_OVERLAY=/guest/mods/HD/romfs\n")
    }

    func testTheCheatsTheGameRanAreCountedFromNxnativesLine() {
        let line = "[dm] cheats: /var/mobile/Containers/Data/Application/5A3C/Documents/cheats/DF154E1D08E39646.txt: build DF154E1D08E39646: 4 cheats (1 master, 2 on, 0 broken, 4 runnable)"
        XCTAssertEqual(CartoucheCheatsLine.count(inLogLine: line), 2)
        XCTAssertNil(CartoucheCheatsLine.count(inLogLine: line.replacingOccurrences(of: "2 on", with: "0 on")))
        XCTAssertNil(CartoucheCheatsLine.count(inLogLine: "[dm] cheats: /x/cheats: no file for build DF154E1D08E39646"))
        XCTAssertNil(CartoucheCheatsLine.count(inLogLine: "[dm] cheats: off (neither DM_CHEATS nor DM_ROOT is set)"))
    }
}
