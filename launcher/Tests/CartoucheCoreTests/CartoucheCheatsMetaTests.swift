import XCTest
@testable import CartoucheCore

/// What a game's cheat file says beyond Atmosphère's format, as nxnative
/// reads it (CartoucheCheatsMeta.swift): its lines however they end, an on
/// and off pair as one switch, and the meta file scripts/cheat_anchor.py
/// writes beside a file it compiled: notes, sections, a value the player
/// types, a cheat that runs once, nxnative's own never-decrease, the
/// cheats left out, the versions of the builds, and the ticks a new build
/// takes from the newest of the same source.
final class CartoucheCheatsMetaTests: XCTestCase {
    private let game = "0100F2C0115B6000"
    private let build = "DF154E1D08E39646"
    private let older = "0123456789ABCDEF"
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheCheatsMetaTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var documents: URL { root.appendingPathComponent("Documents", isDirectory: true) }
    private var folder: URL { CartoucheCheats.folder(in: documents) }

    /// The game's code ends at 0x6A3C10: below 0x6A4000, a write is code.
    private var module: CartoucheGameModule { CartoucheGameModule(buildId: build, codeEnd: 0x6A_3C10) }

    private func file(_ path: String, in folder: URL, _ text: String) throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func contents(_ name: String) -> String? {
        try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    /// A file as cheat_anchor.py compiles it: a master, a section of two
    /// values, an on and off pair that writes code, nxnative's own
    /// never-decrease, an empty entry in the file, and a cheat that runs
    /// once.
    private let compiled = """
    {Master}
    580F0000 01A2B3C8

    [--SectionStart:Stats--]

    [Max HP]
    04000000 00712340 000003E7

    [Gil]
    04000000 00712350 0000270F

    [--SectionEnd:Stats--]

    [Fast walk - on]
    04000000 00012340 52800020

    [Fast walk - off]
    04000000 00012340 52800000

    [Highest level]

    [Refill now]
    04000000 00712370 00000063

    """

    private func meta(source: String = "FFCC.cheats.toml", for buildId: String? = nil) -> String {
        let columns = ["name", "kind", "section", "type", "action", "value", "ask", "value_words", "once", "pair", "resolved", "note", "address"]
        let rows = [
            ["Master", "code", "", "", "", "", "", "", "", "", "exact", "", ""],
            ["Max HP", "data", "Stats", "u32", "freeze", "999", "1..9999", "2", "", "", "exact", "Stay below 9999.", "0:0x712340"],
            ["Gil", "data", "Stats", "u32", "freeze", "9999", "", "", "", "", "window: weak", "", "0:0x712350"],
            ["Fast walk - on", "patch", "", "", "", "", "", "", "", "Fast walk - off", "exact", "", ""],
            ["Fast walk - off", "patch-off", "", "", "", "", "", "", "", "Fast walk - on", "exact", "", ""],
            ["Highest level", "data", "", "u16", "never-decrease", "", "", "", "", "", "exact", "", "0:0x712380"],
            ["Refill now", "data", "", "u32", "set", "99", "", "2", "1", "", "exact", "", "0:0x712370"],
            ["Every item", "unresolved", "Items", "", "", "", "", "", "", "", "", "no unique function at 0x1234", ""],
        ]
        return "# cheat_anchor.py: compiled from \(source) for build \(buildId ?? build) on 2026-11-30\n"
            + "# txt sha256 " + String(repeating: "0", count: 64) + "\n"
            + "# build \(build) 1.0.3\n# build \(older) 1.0.2\n"
            + ([columns] + rows).map { $0.joined(separator: "\t") }.joined(separator: "\n") + "\n"
    }

    // MARK: Lines

    func testAFileWhoseLinesEndInCarriageReturnsIsReadLineByLine() {
        // Cheat files made on Windows end their lines with "\r\n", which
        // Swift keeps as one character.
        let cheats = CartoucheCheats.parse("[Max HP]\r\n04100000 00123456 0000270F\r\n\r\n[Max Gold]\r\n04100000 00123460 05F5E0FF\r\n")
        XCTAssertEqual(cheats.map(\.name), ["Max HP", "Max Gold"])
        XCTAssertEqual(cheats.map(\.problem), [nil, nil])
        XCTAssertEqual(cheats.map(\.words.count), [3, 3])
    }

    // MARK: Pairs

    func testOnAndOffHalvesNamedSoAreOneSwitch() {
        XCTAssertEqual(CartoucheCheatsMeta.onOff("Fast walk - on")?.base, "Fast walk")
        XCTAssertEqual(CartoucheCheatsMeta.onOff("Fast walk (OFF)")?.isOff, true)
        XCTAssertEqual(CartoucheCheatsMeta.onOff("Fast walk:off")?.base, "Fast walk")
        XCTAssertNil(CartoucheCheatsMeta.onOff("Moon"))
        XCTAssertNil(CartoucheCheatsMeta.onOff("- on"))
        let cheats = CartoucheCheats.parse("""
        [Moon jump on]
        04100000 00712340 00000001
        [Moon jump off]
        04100000 00712340 00000000
        [Moon]
        04100000 00712350 00000001
        """, meta: nil)
        XCTAssertEqual(cheats.map(\.pair), [1, 0, nil])
        XCTAssertEqual(cheats.map(\.isHidden), [false, true, false])
        XCTAssertEqual(cheats.map(\.shownName), ["Moon jump", "Moon jump off", "Moon"])
        XCTAssertEqual(cheats.map(\.canTurn), [true, false, true])
    }

    func testTickingAPairWritesItsOnHalfAlone() throws {
        try file(build + ".txt", in: folder, "[Inf HP - on]\n04100000 00712340 00000001\n[Inf HP - off]\n04100000 00712340 00000000\n")
        // nxnative's Cheats window may have saved the off half.
        try file(build + ".enabled", in: folder, "Inf HP - off\n")
        var shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertEqual(shelf.on, 0)
        shelf = try CartoucheCheats.turn("Inf HP - on", on: true, of: module, refusesCode: true, in: documents)
        XCTAssertEqual(contents(build + ".enabled"), "Inf HP - on\n")
        XCTAssertEqual(shelf.on, 1)
        // The off half cannot be ticked on its own.
        shelf = try CartoucheCheats.turn("Inf HP - off", on: true, of: module, refusesCode: true, in: documents)
        XCTAssertEqual(contents(build + ".enabled"), "Inf HP - on\n")
    }

    // MARK: The meta file

    func testTheMetaFileIsReadByItsColumnsNames() {
        let read = CartoucheCheatsMeta.parse(meta())
        XCTAssertEqual(read.source, "FFCC.cheats.toml")
        XCTAssertEqual(read.versions, [build: "1.0.3", older: "1.0.2"])
        XCTAssertEqual(read.rows.count, 7)
        XCTAssertEqual(read.leftOut, [CartoucheCheatsMeta.LeftOut(name: "Every item", section: "Items")])
        // Columns in another order, and a header without names: no rows.
        let swapped = CartoucheCheatsMeta.parse("note\tname\tkind\nA note\tMax HP\tdata\n")
        XCTAssertEqual(swapped.rows.first?.name, "Max HP")
        XCTAssertEqual(swapped.rows.first?.note, "A note")
        XCTAssertNil(swapped.source)
        XCTAssertTrue(CartoucheCheatsMeta.parse("kind\tnote\ndata\tA note\n").rows.isEmpty)
    }

    func testTheMetaFileGivesNotesWeakPlacesPairsAndNxnativesOwnCheat() {
        let cheats = CartoucheCheats.parse(compiled, codeEnd: 0x6A_3C10, meta: CartoucheCheatsMeta.parse(meta()))
        let named = Dictionary(cheats.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        XCTAssertEqual(named["Max HP"]?.note, "Stay below 9999.")
        XCTAssertEqual(named["Gil"]?.isWeak, true)
        XCTAssertEqual(named["Max HP"]?.isWeak, false)
        XCTAssertEqual(named["Fast walk - on"]?.pair, named["Fast walk - off"]?.index)
        XCTAssertEqual(named["Fast walk - off"]?.isHidden, true)
        XCTAssertEqual(named["Fast walk - on"]?.shownName, "Fast walk")
        // On an iPhone, the pair writes the game's code.
        XCTAssertEqual(named["Fast walk - on"]?.problem, .code)
        // An empty entry the meta file makes nxnative's own cheat.
        XCTAssertEqual(named["Highest level"]?.kind, .cheat)
        XCTAssertEqual(named["Highest level"]?.holdsHighest, true)
        XCTAssertEqual(named["Highest level"]?.canTurn, true)
        // Without it, it is a label; and one that would write the code
        // stays off on an iPhone.
        XCTAssertEqual(CartoucheCheats.parse(compiled, meta: nil).first { $0.name == "Highest level" }?.kind, .label)
        let low = meta().replacingOccurrences(of: "0:0x712380", with: "0:0x12380")
        XCTAssertEqual(CartoucheCheats.parse(compiled, codeEnd: 0x6A_3C10, meta: CartoucheCheatsMeta.parse(low))
            .first { $0.name == "Highest level" }?.problem, .code)
        let alias = meta().replacingOccurrences(of: "0:0x712380", with: "2:0x12380")
        XCTAssertEqual(CartoucheCheats.parse(compiled, meta: CartoucheCheatsMeta.parse(alias)).first { $0.name == "Highest level" }?.kind, .label)
        // A cheat that runs once is never ticked, even named in the ticks.
        XCTAssertEqual(named["Refill now"]?.runsOnce, true)
        XCTAssertEqual(named["Refill now"]?.canTurn, false)
        let on = CartoucheCheats.turnedOn(cheats, states: "Refill now\nMax HP\n")
        XCTAssertEqual(on.filter(\.isOn).map(\.name), ["Master", "Max HP"])
        XCTAssertEqual(CartoucheCheats.states(of: on.map { var cheat = $0; cheat.isOn = true; return cheat }).contains("Refill now"), false)
    }

    func testTheCheatsLeftOutAndTheVersionsOfTheBuildsAreShown() throws {
        try file(build + ".txt", in: folder, compiled)
        try file(build + ".meta.tsv", in: folder, meta())
        try file(older + ".txt", in: folder, "[Max HP]\n04000000 00712300 000003E7\n")
        let shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: false)
        XCTAssertEqual(shelf.leftOut, [CartoucheCheatLeftOut(index: 0, name: "Every item", section: "Items")])
        XCTAssertEqual(shelf.others, [CartoucheCheatsOther(buildId: older, cheats: 1, version: "1.0.2")])
        // Five to tick: the master, the off half and the labels apart.
        XCTAssertEqual(shelf.cheats?.filter { $0.kind == .cheat && !$0.isHidden }.count, 5)
    }

    // MARK: Values

    func testAValueTheMetaFileAsksForIsTypedForTheNextStart() throws {
        try file(build + ".txt", in: folder, compiled)
        try file(build + ".meta.tsv", in: folder, meta())
        var shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        var value = try XCTUnwrap(shelf.cheats?.first { $0.name == "Max HP" }?.value)
        XCTAssertEqual(value.initial, "999")
        XCTAssertEqual(value.current, "999")
        XCTAssertEqual(value.lowest, 1)
        XCTAssertEqual(value.highest, 9999)
        XCTAssertEqual(value.shownBounds.lowest, "1")
        XCTAssertEqual(value.shownBounds.highest, "9999")
        // Gil asks for none; Refill now neither, without bounds.
        XCTAssertNil(shelf.cheats?.first { $0.name == "Gil" }?.value)
        shelf = try CartoucheCheats.setValue("5000", for: "Max HP", of: module, refusesCode: true, in: documents)
        value = try XCTUnwrap(shelf.cheats?.first { $0.name == "Max HP" }?.value)
        XCTAssertEqual(value.current, "5000")
        XCTAssertEqual(contents(build + ".values"), "Max HP\t5000\n")
        for refused in ["10000", "0", "-5", "abc", "12abc"] {
            XCTAssertThrowsError(try CartoucheCheats.setValue(refused, for: "Max HP", of: module, refusesCode: true, in: documents), refused)
        }
        XCTAssertEqual(contents(build + ".values"), "Max HP\t5000\n")
        // nxnative's Cheats window keeps every value; a line it wrote that
        // no longer fits leaves the file's.
        try file(build + ".values", in: folder, "Max HP\t20000\nGone\t3\n")
        XCTAssertEqual(CartoucheCheats.load(in: documents, module: module, refusesCode: true).cheats?.first { $0.name == "Max HP" }?.value?.current, "999")
        shelf = try CartoucheCheats.setValue("0x10", for: "Max HP", of: module, refusesCode: true, in: documents)
        XCTAssertEqual(contents(build + ".values"), "Gone\t3\nMax HP\t0x10\n")
        // Nothing typed gives back the file's value.
        shelf = try CartoucheCheats.setValue("", for: "Max HP", of: module, refusesCode: true, in: documents)
        XCTAssertEqual(contents(build + ".values"), "Gone\t3\n")
        XCTAssertEqual(shelf.cheats?.first { $0.name == "Max HP" }?.value?.current, "999")
    }

    func testAValueFitsItsTypeAsNxnativeReadsIt() {
        func value(_ type: String, _ lowest: Double? = nil, _ highest: Double? = nil) -> CartoucheCheatValue {
            CartoucheCheatValue(type: type, lowest: lowest, highest: highest, initial: "0", typed: nil, words: [2])
        }
        XCTAssertEqual(CartoucheCheatsMeta.raw("255", for: value("u8")), 255)
        XCTAssertNil(CartoucheCheatsMeta.raw("256", for: value("u8")))
        XCTAssertNil(CartoucheCheatsMeta.raw("-1", for: value("u32")))
        XCTAssertEqual(CartoucheCheatsMeta.raw("0x10", for: value("u32")), 16)
        XCTAssertEqual(CartoucheCheatsMeta.raw("010", for: value("u32")), 10)
        XCTAssertEqual(CartoucheCheatsMeta.raw("-32768", for: value("s16")), 0x8000)
        XCTAssertNil(CartoucheCheatsMeta.raw("-32769", for: value("s16")))
        XCTAssertEqual(CartoucheCheatsMeta.raw("-1", for: value("s64")), UInt64.max)
        XCTAssertEqual(CartoucheCheatsMeta.raw("1.5", for: value("f32")), UInt64(Float(1.5).bitPattern))
        XCTAssertEqual(CartoucheCheatsMeta.raw("1.5", for: value("f64")), Double(1.5).bitPattern)
        XCTAssertNil(CartoucheCheatsMeta.raw("1.5", for: value("u32")))
        XCTAssertNil(CartoucheCheatsMeta.raw("nan", for: value("f32")))
        XCTAssertNil(CartoucheCheatsMeta.raw("2.5", for: value("f32", 0, 2)))
        XCTAssertEqual(CartoucheCheatsMeta.text(of: 0xFFFF, type: "s16"), "-1")
        XCTAssertEqual(CartoucheCheatsMeta.text(of: UInt64(Float(0.5).bitPattern), type: "f32"), "0.5")
        XCTAssertEqual(value("s8").shownBounds.lowest, "-128")
        XCTAssertEqual(value("u16").shownBounds.highest, "65535")
        XCTAssertNil(value("f32").shownBounds.lowest)
    }

    func testAValueIsAskedForOnlyInTheWordsThatHoldOne() {
        // Word 0 is the instruction's own, word 1 its address.
        for words in ["0", "1", "7", ""] {
            let text = meta().replacingOccurrences(of: "1..9999\t2\t", with: "1..9999\t\(words)\t")
            XCTAssertNil(CartoucheCheats.parse(compiled, meta: CartoucheCheatsMeta.parse(text)).first { $0.name == "Max HP" }?.value, words)
        }
        // A type nxnative does not know.
        let text = meta().replacingOccurrences(of: "Stats\tu32\tfreeze\t999", with: "Stats\tq32\tfreeze\t999")
        XCTAssertNotNil(CartoucheCheats.parse(compiled, meta: CartoucheCheatsMeta.parse(text)).first { $0.name == "Max HP" }?.value)
        let unknown = meta().replacingOccurrences(of: "Stats\tu32\tfreeze\t999", with: "Stats\tu24\tfreeze\t999")
        XCTAssertNil(CartoucheCheats.parse(compiled, meta: CartoucheCheatsMeta.parse(unknown)).first { $0.name == "Max HP" }?.value)
    }

    // MARK: Ticks of a new build

    func testAFileMadeForANewBuildTakesTheTicksOfTheNewestOfTheSameSource() throws {
        try file(older + ".txt", in: folder, compiled)
        try file(older + ".meta.tsv", in: folder, meta(for: older))
        try file(older + ".enabled", in: folder, "Max HP\nGil\n")
        try file(build + ".txt", in: folder, compiled)
        try file(build + ".meta.tsv", in: folder, meta())
        var shelf = CartoucheCheats.load(in: documents, module: module, refusesCode: true)
        XCTAssertTrue(shelf.carried)
        XCTAssertEqual(shelf.cheats?.filter { $0.isOn && $0.kind == .cheat }.map(\.name), ["Max HP", "Gil"])
        // Unticked all, they stay unticked: an empty file keeps them.
        shelf = try CartoucheCheats.turnAllOff(of: module, refusesCode: true, in: documents)
        XCTAssertFalse(shelf.carried)
        XCTAssertEqual(shelf.on, 0)
        XCTAssertEqual(contents(build + ".enabled"), "")
        shelf = try CartoucheCheats.turn("Gil", on: true, of: module, refusesCode: true, in: documents)
        shelf = try CartoucheCheats.turn("Gil", on: false, of: module, refusesCode: true, in: documents)
        XCTAssertEqual(contents(build + ".enabled"), "")
        // Another source's ticks, or a file not compiled, take none.
        try FileManager.default.removeItem(at: folder.appendingPathComponent(build + ".enabled"))
        try file(older + ".meta.tsv", in: folder, meta(source: "Other.cheats.toml", for: older))
        XCTAssertFalse(CartoucheCheats.load(in: documents, module: module, refusesCode: true).carried)
        try file(older + ".meta.tsv", in: folder, meta(for: older))
        try FileManager.default.removeItem(at: folder.appendingPathComponent(build + ".meta.tsv"))
        XCTAssertFalse(CartoucheCheats.load(in: documents, module: module, refusesCode: true).carried)
    }

    // MARK: What the player picked

    func testAFolderBringsTheMetaFileBesideItsFileAndAFileWithoutDropsAStaleOne() async throws {
        let pickFolder = root.appendingPathComponent("Pick", isDirectory: true)
        try file("cheats/" + build + ".txt", in: pickFolder, compiled)
        try file("cheats/" + build.lowercased() + ".meta.tsv", in: pickFolder, meta())
        try file("other/" + build + ".meta.tsv", in: pickFolder, "stray")
        var pick = try await CartoucheCheats.read(pickFolder, titleIds: [game], module: module)
        XCTAssertEqual(pick.found.first?.cheats, 5)
        try CartoucheCheats.add(pick, to: documents)
        XCTAssertEqual(contents(build + ".meta.tsv"), meta())
        // The same file alone keeps it.
        let alone = root.appendingPathComponent(build + ".txt")
        try file(alone.lastPathComponent, in: root, compiled)
        pick = try await CartoucheCheats.read(alone, titleIds: [game], module: module)
        try CartoucheCheats.add(pick, to: documents)
        XCTAssertNotNil(contents(build + ".meta.tsv"))
        // Another file of the build, without one, does not take it.
        try file(alone.lastPathComponent, in: root, "[Max HP]\n04000000 00712344 000003E7\n")
        pick = try await CartoucheCheats.read(alone, titleIds: [game], module: module)
        try CartoucheCheats.add(pick, to: documents)
        XCTAssertNil(contents(build + ".meta.tsv"))
    }
}
