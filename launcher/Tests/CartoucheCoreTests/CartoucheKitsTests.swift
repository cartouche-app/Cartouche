import XCTest
@testable import CartoucheCore

/// A game's mods and cheats following the player to their other devices
/// through their saves folder (CartoucheKits.swift): which way each entry
/// goes, and two devices kept in step with one folder there.
final class CartoucheKitsTests: XCTestCase {
    private let place = "server|/Saves"
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheKitsTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// The game's Documents on the iPhone, and its folder on the Mac.
    private var iPhone: URL { root.appendingPathComponent("iPhone/Documents", isDirectory: true) }
    private var mac: URL { root.appendingPathComponent("Mac/0100F2C0115B6000", isDirectory: true) }
    /// The game's folder of copies in the saves folder.
    private var there: URL { root.appendingPathComponent("Saves/Game [0100F2C0115B6000]", isDirectory: true) }

    private func store(_ kit: CartoucheKit) -> CartoucheKitFolder {
        CartoucheKitFolder(there.appendingPathComponent(kit.folderName, isDirectory: true))
    }

    private func file(_ path: String, in folder: URL, _ text: String = "data") throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func text(_ path: String, in folder: URL) -> String? {
        (try? Data(contentsOf: folder.appendingPathComponent(path))).flatMap { String(data: $0, encoding: .utf8) }
    }

    private func exists(_ path: String, in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(path).path)
    }

    @discardableResult
    private func sync(_ documents: URL, _ kit: CartoucheKit = .mods, fetching: Bool = true, quiet: Bool = true) async throws
        -> CartoucheKitsMoved {
        try await CartoucheKits.keep(kit, in: documents, there: store(kit), place: place, fetching: fetching, quiet: { quiet })
    }

    /// A mod added to the game's mods, as its page adds one.
    private func addMod(_ name: String, files: [String: String], in documents: URL, on: Bool = true, at date: Date = Date()) throws {
        for (path, content) in files {
            try file("mods/" + name + "/romfs/" + path, in: documents, content)
        }
        var mods = CartoucheMods.load(in: documents)
        if let index = mods.firstIndex(where: { $0.folder == name }) {
            mods[index].isOn = on
        }
        mods.sort { $0.folder == name && $1.folder != name }
        try CartoucheMods.save(mods, in: documents)
        try touch("mods/mods.json", in: documents, date)
        for path in files.keys {
            try touch("mods/" + name + "/romfs/" + path, in: documents, date)
        }
    }

    private func touch(_ path: String, in folder: URL, _ date: Date) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: folder.appendingPathComponent(path).path)
    }

    private func entry(_ hash: String, _ changed: TimeInterval = 0, folder: Bool = false) -> CartoucheKitEntry {
        CartoucheKitEntry(hash: hash, size: 1, isFolder: folder, changed: Date(timeIntervalSince1970: changed))
    }

    // MARK: Which way

    func testWhatChangedOnOneSideGoesToTheOther() {
        let steps = CartoucheKits.plan(
            here: ["new here": entry("a"), "changed here": entry("b2"), "same": entry("c"), "changed there": entry("d")],
            there: ["new there": entry("e"), "changed here": entry("b"), "same": entry("c"), "changed there": entry("d2"),
                    "deleted here": entry("f")],
            base: ["changed here": "b", "same": "c", "changed there": "d", "deleted here": "f", "deleted there": "g"],
            fetching: true)
        XCTAssertEqual(steps, [.send("changed here"), .fetch("changed there"), .drop("deleted here"), .send("new here"),
                               .fetch("new there"), .same("same")])
    }

    func testWhatChangedThereWaitsForASyncThatBringsIt() {
        let steps = CartoucheKits.plan(here: ["mine": entry("a2"), "theirs": entry("b")],
                                       there: ["mine": entry("a"), "theirs": entry("b2"), "new": entry("c")],
                                       base: ["mine": "a", "theirs": "b"], fetching: false)
        XCTAssertEqual(steps, [.send("mine"), .wait("new"), .wait("theirs")])
    }

    func testWhenBothChangedTheNewestWinsAndADeletionGivesWayToAChange() {
        let steps = CartoucheKits.plan(here: ["newer here": entry("a2", 20), "newer there": entry("b2", 10), "changed here": entry("c2")],
                                       there: ["newer here": entry("a3", 10), "newer there": entry("b3", 20), "changed there": entry("d2")],
                                       base: ["newer here": "a", "newer there": "b", "changed here": "c", "changed there": "d"],
                                       fetching: true)
        XCTAssertEqual(steps, [.send("changed here"), .fetch("changed there"), .send("newer here"), .fetch("newer there")])
    }

    func testWithoutABaseNothingIsDeleted() {
        let steps = CartoucheKits.plan(here: ["mine": entry("a"), "both": entry("b", 10)],
                                       there: ["theirs": entry("c"), "both": entry("b2", 20)], base: [:], fetching: true)
        XCTAssertEqual(steps, [.fetch("both"), .send("mine"), .fetch("theirs")])
    }

    func testAFileThereTakesAServersNameAndNoOtherEntrysFile() {
        XCTAssertEqual(CartoucheKits.fileName(for: "Better: HUD?", isFolder: true, taken: []), "Better HUD.zip")
        XCTAssertEqual(CartoucheKits.fileName(for: "Better HUD", isFolder: true, taken: ["better hud.zip"]), "Better HUD 2.zip")
        XCTAssertEqual(CartoucheKits.fileName(for: "kit.json", isFolder: false, taken: []), "kit.json 2")
        XCTAssertEqual(CartoucheKits.fileName(for: "..", isFolder: true, taken: []), "Mod.zip")
        XCTAssertEqual(CartoucheKits.fileName(for: "0100ABCD00000000.txt", isFolder: false, taken: []), "0100ABCD00000000.txt")
    }

    // MARK: Two devices

    func testAModAddedOnTheMacComesToTheIPhoneWithItsOrderAndItsSwitch() async throws {
        try addMod("Music", files: ["Sound/bgm.bfstm": "music"], in: mac, on: false)
        try addMod("Better HUD", files: ["UI/hud.bntx": "hud", "UI/font.bfttf": "font"], in: mac)
        let sent = try await sync(mac)
        XCTAssertEqual(sent.sent, 3)
        XCTAssertTrue(exists("mods/kit.json", in: there))
        XCTAssertTrue(exists("mods/Better HUD.zip", in: there))
        XCTAssertTrue(exists("mods/mods.json", in: there))

        let came = try await sync(iPhone)
        XCTAssertEqual(came.fetched, 3)
        let mods = CartoucheMods.load(in: iPhone)
        XCTAssertEqual(mods.map(\.folder), ["Better HUD", "Music"])
        XCTAssertEqual(mods.map(\.isOn), [true, false])
        XCTAssertEqual(mods.map(\.files), [2, 1])
        XCTAssertEqual(text("mods/Better HUD/romfs/UI/hud.bntx", in: iPhone), "hud")
        // Nothing moves once both are the same.
        let again = try await sync(iPhone)
        XCTAssertFalse(again.moved)
        XCTAssertFalse(CartoucheKits.changedHere(.mods, in: iPhone, place: place))
        let mine = try await sync(mac)
        XCTAssertFalse(mine.moved)
    }

    func testASwitchOrAnOrderChangedOnTheIPhoneGoesBackToTheMac() async throws {
        try addMod("A", files: ["a": "a"], in: mac)
        try addMod("B", files: ["b": "b"], in: mac)
        try await sync(mac)
        try await sync(iPhone)
        try CartoucheMods.move("A", by: -1, in: iPhone)
        try CartoucheMods.turn("B", on: false, in: iPhone)
        XCTAssertTrue(CartoucheKits.changedHere(.mods, in: iPhone, place: place))
        let sent = try await sync(iPhone, fetching: false)
        XCTAssertEqual(sent.sent, 1, "only the list goes")
        try await sync(mac)
        XCTAssertEqual(CartoucheMods.load(in: mac).map(\.folder), ["A", "B"])
        XCTAssertEqual(CartoucheMods.load(in: mac).map(\.isOn), [true, false])
    }

    func testAModDeletedOnOneDeviceGoesFromTheOthers() async throws {
        try addMod("A", files: ["a": "a"], in: mac)
        try addMod("B", files: ["b": "b"], in: mac)
        try await sync(mac)
        try await sync(iPhone)
        try CartoucheMods.delete("A", in: iPhone)
        let sent = try await sync(iPhone)
        XCTAssertEqual(sent.dropped, 1)
        XCTAssertFalse(exists("mods/A.zip", in: there))
        let came = try await sync(mac)
        XCTAssertEqual(came.removed, 1)
        XCTAssertEqual(CartoucheMods.load(in: mac).map(\.folder), ["B"])
    }

    func testWithoutTheListThereNothingIsDeletedAndAllGoesAgain() async throws {
        try addMod("A", files: ["a": "a"], in: mac)
        try await sync(mac)
        try await sync(iPhone)
        // The player emptied the folder there by hand.
        try FileManager.default.removeItem(at: there.appendingPathComponent("mods"))
        let again = try await sync(iPhone)
        XCTAssertEqual(again.removed, 0)
        XCTAssertEqual(again.sent, 2)
        XCTAssertEqual(CartoucheMods.load(in: iPhone).map(\.folder), ["A"])
        XCTAssertTrue(exists("mods/A.zip", in: there))
    }

    func testAnEntryWhoseFileIsGoneFromThereGoesAgain() async throws {
        try addMod("A", files: ["a": "a"], in: mac)
        try await sync(mac)
        try FileManager.default.removeItem(at: there.appendingPathComponent("mods/A.zip"))
        let again = try await sync(mac)
        XCTAssertEqual(again.sent, 1)
        XCTAssertEqual(again.removed, 0)
        XCTAssertTrue(exists("mods/A.zip", in: there))
    }

    /// A list there that names a path, not a file or a folder of the kit's,
    /// writes nothing outside it: the game's saves are beside its mods.
    func testAListThatNamesAPathBringsNothingOutsideTheFolder() async throws {
        try file("save/game.dat", in: iPhone, "the save")
        try file("cheats/good.txt", in: there, "good")
        for names in [["../save/game.dat", "../new.txt"], ["..", ".", "", "in/a/folder.txt", ".kit-base.json"]] {
            let lines = (names + ["good.txt"]).map {
                "\"\($0)\": {\"hash\": \"\($0)\", \"size\": 4, \"isFolder\": false, \"changed\": \"2027-01-01T00:00:00Z\", \"file\": \"good.txt\"}"
            }
            try file("cheats/kit.json", in: there, "{\"schema\": 1, \"entries\": {" + lines.joined(separator: ", ") + "}}")
            try await sync(iPhone, .cheats)
            XCTAssertEqual(text("save/game.dat", in: iPhone), "the save")
            XCTAssertEqual(text("cheats/good.txt", in: iPhone), "good")
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: iPhone.path).sorted(), ["cheats", "save"])
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: iPhone.appendingPathComponent("cheats").path).sorted(),
                           [".kit-base.json", "good.txt"])
        }

        // A mod, which takes the place of the folder of its name.
        try addMod("A", files: ["a": "a"], in: mac)
        try await sync(mac)
        let list = try XCTUnwrap(text("mods/kit.json", in: there))
        XCTAssertTrue(list.contains("\"A\" :"))
        try file("mods/kit.json", in: there, list.replacingOccurrences(of: "\"A\" :", with: "\"../save\" :"))
        try await sync(iPhone)
        XCTAssertEqual(text("save/game.dat", in: iPhone), "the save")
        XCTAssertFalse(exists("save/romfs", in: iPhone))
    }

    func testNothingComesWhileTheGameRunsOrWhenTheSyncMayNotBringIt() async throws {
        try addMod("A", files: ["a": "a"], in: mac)
        try await sync(mac)
        let running = try await sync(iPhone, quiet: false)
        XCTAssertEqual(running.fetched, 0)
        XCTAssertFalse(exists("mods/A", in: iPhone))
        let after = try await sync(iPhone, fetching: false)
        XCTAssertEqual(after.fetched, 0)
        XCTAssertFalse(exists("mods/A", in: iPhone))
        let before = try await sync(iPhone)
        XCTAssertEqual(before.fetched, 2)
        XCTAssertEqual(CartoucheMods.load(in: iPhone).map(\.folder), ["A"])
    }

    func testAModThatChangedOnBothDevicesIsTheNewestOnes() async throws {
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        try addMod("A", files: ["a": "mac"], in: mac, at: old)
        try addMod("A", files: ["a": "iPhone, newer", "b": "b"], in: iPhone, at: old.addingTimeInterval(60))
        try await sync(mac)
        try await sync(iPhone)
        try await sync(mac)
        XCTAssertEqual(text("mods/A/romfs/a", in: mac), "iPhone, newer")
        XCTAssertEqual(text("mods/A/romfs/b", in: mac), "b")
    }

    func testAModStillToComeKeepsItsPlaceAndItsSwitchInTheList() throws {
        try addMod("A", files: ["a": "a"], in: iPhone)
        try addMod("B", files: ["b": "b"], in: iPhone)
        try addMod("C", files: ["c": "c"], in: iPhone)
        // B has yet to come here, as on a device without room for it.
        try FileManager.default.removeItem(at: iPhone.appendingPathComponent("mods/B"))
        XCTAssertEqual(CartoucheMods.load(in: iPhone).map(\.folder), ["C", "A"])
        try CartoucheMods.turn("A", on: false, in: iPhone)
        try file("mods/B/romfs/b", in: iPhone, "b")
        let mods = CartoucheMods.load(in: iPhone)
        XCTAssertEqual(mods.map(\.folder), ["C", "B", "A"])
        XCTAssertEqual(mods.map(\.isOn), [true, true, false])
        // One deleted goes from the list.
        try CartoucheMods.delete("B", in: iPhone)
        try file("mods/B/romfs/b", in: iPhone, "b")
        XCTAssertEqual(CartoucheMods.load(in: iPhone).first { $0.folder == "B" }?.isOn, false)
    }

    func testAFolderAddedByHandOnlyHiddenOrEmptyIsNoMod() async throws {
        try file("mods/.adding-1/romfs/a", in: mac)
        try FileManager.default.createDirectory(at: mac.appendingPathComponent("mods/Empty"), withIntermediateDirectories: true)
        try file("mods/readme.txt", in: mac)
        try file("mods/A/romfs/a", in: mac)
        try file("mods/A/romfs/.DS_Store", in: mac)
        try file("mods/A/__MACOSX/._a", in: mac)
        XCTAssertEqual(Set(CartoucheKits.entries(of: .mods, in: mac.appendingPathComponent("mods")).keys), ["A"])
        try await sync(mac)
        try await sync(iPhone)
        XCTAssertTrue(exists("mods/A/romfs/a", in: iPhone))
        XCTAssertFalse(exists("mods/A/romfs/.DS_Store", in: iPhone))
        XCTAssertFalse(exists("mods/A/__MACOSX", in: iPhone))
    }

    // MARK: Cheats

    private let build = "0123456789ABCDEF"
    /// A cheat that writes the main module's code, below its end, and one
    /// that writes its data.
    private var cheatFile: String {
        "[Code]\n04000000 00000010 D503201F\n[Data]\n04000000 00200000 00000063\n"
    }

    func testTheCheatsAndTheirTicksComeToTheOtherDevice() async throws {
        let module = CartoucheGameModule(buildId: build, codeEnd: 0x100000)
        try file("cheats/" + build + ".txt", in: mac, cheatFile)
        try CartoucheCheats.turn("Data", on: true, of: module, refusesCode: false, in: mac)
        try await sync(mac, .cheats)
        try await sync(iPhone, .cheats)
        let shelf = CartoucheCheats.load(in: iPhone, module: module, refusesCode: true)
        XCTAssertEqual(shelf.cheats?.filter(\.runs).map(\.name), ["Data"])
    }

    func testAValueTypedAndTheMetaFileComeToTheOtherDevice() async throws {
        // A file nxnative's cheat_anchor.py compiled, its meta file beside
        // it, and a value typed on the Mac (decision 214).
        let module = CartoucheGameModule(buildId: build, codeEnd: 0x100000)
        try file("cheats/" + build + ".txt", in: mac, cheatFile)
        try file("cheats/" + build + ".meta.tsv", in: mac,
                 "# cheat_anchor.py: compiled from Game.cheats.toml for build \(build) on 2026-12-02\n"
                    + "name\tkind\ttype\taction\tvalue\task\tvalue_words\tnote\n"
                    + "Data\tdata\tu32\tfreeze\t99\t0..999\t2\tCoins.\n")
        try CartoucheCheats.setValue("500", for: "Data", of: module, refusesCode: false, in: mac)
        try await sync(mac, .cheats)
        try await sync(iPhone, .cheats)
        XCTAssertEqual(text("cheats/" + build + ".values", in: iPhone), "Data\t500\n")
        let data = CartoucheCheats.load(in: iPhone, module: module, refusesCode: true).cheats?.first { $0.name == "Data" }
        XCTAssertEqual(data?.value?.current, "500")
        XCTAssertEqual(data?.value?.highest, 999)
        XCTAssertEqual(data?.note, "Coins.")
    }

    func testAnIPhoneKeepsTheMacsTickOfACheatThatWritesCodeForTheMac() async throws {
        let module = CartoucheGameModule(buildId: build, codeEnd: 0x100000)
        try file("cheats/" + build + ".txt", in: mac, cheatFile)
        try CartoucheCheats.turn("Code", on: true, of: module, refusesCode: false, in: mac)
        try await sync(mac, .cheats)
        try await sync(iPhone, .cheats)
        // Before the game starts on the iPhone, its nxnative never reads it.
        try CartoucheCheats.prepareStart(documents: iPhone, gameDocuments: iPhone, module: module, refusesCode: true)
        XCTAssertNil(text("cheats/" + build + ".enabled", in: iPhone))
        XCTAssertEqual(text("cheats/" + build + ".kept", in: iPhone), "Code\n")
        // Ticking another there keeps it too.
        try CartoucheCheats.turn("Data", on: true, of: module, refusesCode: true, in: iPhone)
        XCTAssertEqual(text("cheats/" + build + ".enabled", in: iPhone), "Data\n")
        XCTAssertEqual(text("cheats/" + build + ".kept", in: iPhone), "Code\n")
        XCTAssertEqual(CartoucheCheats.load(in: iPhone, module: module, refusesCode: true).on, 1)
        try await sync(iPhone, .cheats)
        try await sync(mac, .cheats)
        // The Mac runs both, from where its nxnative reads them.
        XCTAssertEqual(CartoucheCheats.load(in: mac, module: module, refusesCode: false).on, 2)
        try CartoucheCheats.prepareStart(documents: mac, gameDocuments: mac, module: nil, refusesCode: false)
        XCTAssertEqual(Set((text("cheats/" + build + ".enabled", in: mac) ?? "").split(separator: "\n")), ["Code", "Data"])
        XCTAssertFalse(exists("cheats/" + build + ".kept", in: mac))
    }

    func testUntickingThemAllOnTheIPhoneUnticksTheMacsToo() throws {
        let module = CartoucheGameModule(buildId: build, codeEnd: 0x100000)
        try file("cheats/" + build + ".txt", in: iPhone, cheatFile)
        try file("cheats/" + build + ".enabled", in: iPhone, "Code\nData\n")
        try CartoucheCheats.prepareStart(documents: iPhone, gameDocuments: iPhone, module: module, refusesCode: true)
        XCTAssertEqual(text("cheats/" + build + ".kept", in: iPhone), "Code\n")
        try CartoucheCheats.turnAllOff(of: module, refusesCode: true, in: iPhone)
        XCTAssertFalse(exists("cheats/" + build + ".kept", in: iPhone))
        XCTAssertFalse(exists("cheats/" + build + ".enabled", in: iPhone))
    }
}
