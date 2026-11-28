import XCTest
@testable import CartoucheCore

/// The player's own console files (CartoucheConsoleFiles.swift): what the
/// player picks, read as a console's tools leave it; what Cartouche keeps,
/// laid out as nxnative reads it; and the copy in each game's own system
/// folder before it starts on the iPhone.
final class CartoucheConsoleFilesTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheConsoleFilesTests-" + UUID().uuidString,
                                                                             isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var store: URL { root.appendingPathComponent("Store", isDirectory: true) }
    private var game: URL { root.appendingPathComponent("Game/Documents/system", isDirectory: true) }

    private let switchHeads = CartoucheConsoleFiles.modelFiles[CartoucheConsoleFiles.switchMiiModel]!
    private let switch2Heads = CartoucheConsoleFiles.modelFiles[CartoucheConsoleFiles.switch2MiiModel]!

    /// A Mii database of MIIS Miis, as a console keeps it.
    static func database(miis: Int, version: UInt8 = 1) -> Data {
        var bytes = [UInt8](repeating: 0, count: CartoucheConsoleFiles.databaseSize)
        bytes.replaceSubrange(0 ..< 4, with: Array("NFDB".utf8))
        for index in 0 ..< min(miis, 100) { bytes[4 + index * 0x44 + 0x1c] = UInt8(65 + index % 26) }
        bytes[0x1a94] = version
        bytes[0x1a95] = UInt8(miis)
        let crc = CartoucheConsoleFiles.crc16(bytes[0 ..< 0x1a96])
        bytes[0x1a96] = UInt8(crc >> 8)
        bytes[0x1a97] = UInt8(crc & 0xff)
        return Data(bytes)
    }

    private func file(_ path: String, in folder: URL, _ data: Data = Data("data".utf8)) throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    private func items(_ paths: [String]) -> [CartoucheModItem] {
        paths.map { path in
            path.hasSuffix("/") ? CartoucheModItem(path: path, isFolder: true) : CartoucheModItem(path: path, size: 10)
        }
    }

    /// A folder the player copied from their console, at PATH, with FILES.
    private func pick(_ files: [String: Data], at path: String = "Picks/" + UUID().uuidString) throws -> URL {
        let folder = root.appendingPathComponent(path, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, data) in files { try file(name, in: folder, data) }
        return folder
    }

    @discardableResult
    private func adding(_ files: [String: Data]) async throws -> CartoucheConsoleFilesAdded {
        let folder = try pick(files)
        let read = try await CartoucheConsoleFiles.read(folder)
        return try await CartoucheConsoleFiles.add(read.plan, from: folder, isArchive: read.isArchive, to: store)
    }

    private func heads(_ names: [String], under folder: String, _ text: String = "head") -> [String: Data] {
        Dictionary(uniqueKeysWithValues: names.map { (folder + "/" + $0, Data(text.utf8)) })
    }

    // MARK: The Mii database

    func testTheCRCIsTheOneNxnativeComputes() {
        // CRC-16/CCITT of polynomial 0x1021 and initial 0 (XMODEM): its
        // check value, as mii_crc16 in nxnative's hle_mii.c gives it.
        XCTAssertEqual(CartoucheConsoleFiles.crc16(Array("123456789".utf8)), 0x31C3)
    }

    func testAMiiDatabaseIsReadAsNxnativeChecksIt() {
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: Self.database(miis: 12)), .success(12))
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: Self.database(miis: 0)), .success(0))
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: Self.database(miis: 3).dropLast()), .failure(.notADatabase))
        var other = Self.database(miis: 3)
        other[0] = UInt8(ascii: "X")
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: other), .failure(.notADatabase))
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: Self.database(miis: 3, version: 2)), .failure(.version))
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: Self.database(miis: 101)), .failure(.version))
        var damaged = Self.database(miis: 3)
        damaged[0x40] ^= 1
        XCTAssertEqual(CartoucheConsoleFiles.miis(inDatabase: damaged), .failure(.damaged))
    }

    // MARK: What the player picked

    func testAnArchivesIDIsReadInTheNameOfItsFolder() {
        XCTAssertEqual(CartoucheConsoleFiles.archiveId(in: "0100000000000802"), "0100000000000802")
        XCTAssertEqual(CartoucheConsoleFiles.archiveId(in: "MiiModel [0100000000000802][v1048576]"), "0100000000000802")
        XCTAssertEqual(CartoucheConsoleFiles.archiveId(in: "0400000000000849 (Mii)"), "0400000000000849")
        XCTAssertEqual(CartoucheConsoleFiles.archiveId(in: "01000000000008AB"), "01000000000008ab")
        // A game, a system program and the Mii service's save are not system data.
        XCTAssertNil(CartoucheConsoleFiles.archiveId(in: "0100152000022000"))
        XCTAssertNil(CartoucheConsoleFiles.archiveId(in: "0100000000000021"))
        XCTAssertNil(CartoucheConsoleFiles.archiveId(in: "8000000000000030"))
        XCTAssertNil(CartoucheConsoleFiles.archiveId(in: "10100000000000802"))
    }

    func testNxnativesOwnLayoutComesWholeAndItsHostFileStays() throws {
        let plan = try CartoucheConsoleFiles.plan(items(
            switchHeads.map { "system/sysdata/0100000000000802/" + $0 }
            + ["system/save/8000000000000030/MiiDatabase.dat", "system/host/MiiDatabase.dat", "system/.DS_Store"]))
        XCTAssertEqual(plan.archives.map(\.id), ["0100000000000802"])
        XCTAssertEqual(plan.archives[0].root, "system/sysdata/0100000000000802")
        XCTAssertEqual(plan.archives[0].files, switchHeads.sorted())
        XCTAssertEqual(plan.database, "system/save/8000000000000030/MiiDatabase.dat")
        XCTAssertEqual(plan.refused, [])
        XCTAssertEqual(plan.parts, [.systemData("0100000000000802"), .miiDatabase])
    }

    func testADumpingToolsFolderNamedByTheIDComesFromItsRomfs() throws {
        let plan = try CartoucheConsoleFiles.plan(items(
            switch2Heads.map { "Dumps/MiiModel [0400000000000849][v0]/romfs/" + $0 } + ["Dumps/MiiModel [0400000000000849][v0]/info.txt"]))
        XCTAssertEqual(plan.archives.map(\.id), ["0400000000000849"])
        XCTAssertEqual(plan.archives[0].root, "Dumps/MiiModel [0400000000000849][v0]/romfs")
        XCTAssertEqual(plan.archives[0].files.count, 8)
        // Another system data comes as it is, whatever its files.
        let other = try CartoucheConsoleFiles.plan(items(["0100000000000806/romfs/words.txt"]))
        XCTAssertEqual(other.archives, [.init(id: "0100000000000806", root: "0100000000000806/romfs", files: ["words.txt"], size: 10)])
    }

    func testLooseHeadsAreTheSwitchsOrTheSwitch2sByTheirTextures() throws {
        let switchOne = try CartoucheConsoleFiles.plan(items(switchHeads.map { "Heads/" + $0 } + ["Heads/readme.txt"]))
        XCTAssertEqual(switchOne.archives.map(\.id), ["0100000000000802"])
        XCTAssertEqual(switchOne.archives[0].files, switchHeads.sorted())
        let switch2 = try CartoucheConsoleFiles.plan(items(switch2Heads))
        XCTAssertEqual(switch2.archives.map(\.id), ["0400000000000849"])
        XCTAssertEqual(switch2.archives[0].root, "")
        // Both textures in one folder: the shapes cannot be told apart.
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items((switchHeads + switch2Heads.filter { $0.hasPrefix("Ounce") })
                                                                    .map { "Mixed/" + $0 }))) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .mixed)
        }
    }

    func testHeadsWithoutAllTheirFilesDoNotComeAndSayWhatIsMissing() throws {
        let some = Array(switchHeads.dropLast(2))
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items(some.map { "sysdata/0100000000000802/" + $0 }))) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .incomplete("0100000000000802", ["ShapeHigh.dat", "ShapeMid.dat"]))
        }
        // An empty file is as good as none; the Miis still come.
        var listed = items(switchHeads.map { "sysdata/0100000000000802/" + $0 } + ["MiiDatabase.dat"])
        listed[0].size = 0
        let plan = try CartoucheConsoleFiles.plan(listed)
        XCTAssertEqual(plan.archives, [])
        XCTAssertEqual(plan.database, "MiiDatabase.dat")
        XCTAssertEqual(plan.refused, [.incomplete("0100000000000802", [switchHeads[0]])])
    }

    func testTheConsolesEncryptedFilesAloneOrNothingKnownAreSaid() {
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items(["Firmware/0a1b2c.nca", "Firmware/3d4e5f.cnmt.nca"]))) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .encrypted)
        }
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items(["Photos/IMG_0001.jpg", "Photos/"]))) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .nothing)
        }
    }

    func testOfSeveralDatabasesTheOneUnderItsSaveWinsElseOneIsAskedFor() throws {
        let under = try CartoucheConsoleFiles.plan(items(["JKSV/backup/MiiDatabase.dat", "save/8000000000000030/MiiDatabase.dat"]))
        XCTAssertEqual(under.database, "save/8000000000000030/MiiDatabase.dat")
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items(["JKSV/2026-11-01/MiiDatabase.dat", "JKSV/2026-11-20/MiiDatabase.dat"]))) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .severalDatabases)
        }
    }

    func testALinkOrAPathOutOfThePickIsRefused() {
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan([CartoucheModItem(path: "sysdata/0100000000000802", isLink: true)])) { error in
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .unsafe("sysdata/0100000000000802"))
        }
        XCTAssertThrowsError(try CartoucheConsoleFiles.plan(items(["../MiiDatabase.dat"])))
    }

    // MARK: What Cartouche keeps

    func testAnAddReplacesThePartsThatCameAndKeepsTheOthers() async throws {
        let first = try await adding(heads(switchHeads, under: "sysdata/0100000000000802", "old"))
        XCTAssertEqual(first.came, [.systemData("0100000000000802")])
        XCTAssertEqual(first.kept, CartoucheConsoleFilesKept(archives: [.init(id: "0100000000000802", files: 6, size: 18)]))
        let second = try await adding(["save/8000000000000030/MiiDatabase.dat": Self.database(miis: 4)])
        XCTAssertEqual(second.came, [.miiDatabase])
        XCTAssertEqual(second.miis, 4)
        XCTAssertEqual(second.kept.miis, 4)
        XCTAssertTrue(second.kept.hasSwitchHeads)
        XCTAssertFalse(second.kept.hasSwitch2Heads)
        // Heads in another letter case take the old ones' place, under the
        // names the game opens.
        let third = try await adding(heads(switchHeads.map { $0.lowercased() }, under: "MiiModel [0100000000000802]/romfs", "newer"))
        XCTAssertEqual(third.came, [.systemData("0100000000000802")])
        let folder = store.appendingPathComponent("sysdata/0100000000000802", isDirectory: true)
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)), Set(switchHeads))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("ShapeMid.dat"), encoding: .utf8), "newer")
        XCTAssertEqual(third.kept.miis, 4)
        // Nothing of the adds is left beside them.
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: store.path)), ["sysdata", "save", ".cartouche.json"])
    }

    func testADatabaseNxnativeWouldRefuseDoesNotComeButTheHeadsDo() async throws {
        var damaged = Self.database(miis: 2)
        damaged[10] ^= 0xff
        let added = try await adding(heads(switchHeads, under: "sysdata/0100000000000802")
                                     .merging(["MiiDatabase.dat": damaged]) { first, _ in first })
        XCTAssertEqual(added.came, [.systemData("0100000000000802")])
        XCTAssertEqual(added.refused, [.database(.damaged)])
        XCTAssertNil(added.kept.miis)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.appendingPathComponent(CartoucheConsoleFiles.databasePath).path))
        // Alone, it says why.
        do {
            _ = try await adding(["MiiDatabase.dat": damaged])
            XCTFail("a damaged database came")
        } catch {
            XCTAssertEqual(error as? CartoucheConsoleFilesProblem, .database(.damaged))
        }
    }

    func testADatabasePickedAloneComes() async throws {
        let folder = try pick(["MiiDatabase.dat": Self.database(miis: 7)])
        let url = folder.appendingPathComponent("MiiDatabase.dat")
        let read = try await CartoucheConsoleFiles.read(url)
        XCTAssertFalse(read.isArchive)
        let added = try await CartoucheConsoleFiles.add(read.plan, from: url, isArchive: false, to: store)
        XCTAssertEqual(added.kept.miis, 7)
    }

    func testRemovingTakesTheConsolesFilesAndLeavesWhatNxnativeWrote() async throws {
        try await adding(heads(switchHeads, under: "sysdata/0100000000000802")
                         .merging(["MiiDatabase.dat": Self.database(miis: 1)]) { first, _ in first })
        try file("host/MiiDatabase.dat", in: store, Data("DMMI".utf8))
        try CartoucheConsoleFiles.remove(from: store)
        XCTAssertTrue(CartoucheConsoleFiles.look(in: store).isEmpty)
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: store.path)), ["host", ".cartouche.json"])
    }

    func testOnlyAFolderNxnativeWouldOpenIsKept() throws {
        try file("sysdata/0100000000000802/ShapeMid.dat", in: store)
        try file("sysdata/0100000000000806/words.txt", in: store)
        try file("sysdata/Notes/a.txt", in: store)
        try FileManager.default.createDirectory(at: store.appendingPathComponent("sysdata/0400000000000849"), withIntermediateDirectories: true)
        try file(CartoucheConsoleFiles.databasePath, in: store, Self.database(miis: 3, version: 9))
        let kept = CartoucheConsoleFiles.look(in: store)
        XCTAssertEqual(kept.archives.map(\.id), ["0100000000000802", "0100000000000806"])
        XCTAssertEqual(kept.otherArchives.map(\.id), ["0100000000000806"])
        XCTAssertNil(kept.miis)
    }

    // MARK: In each game

    func testEachGameGetsTheFilesOnceAndAgainAfterAChange() async throws {
        try await adding(heads(switchHeads, under: "sysdata/0100000000000802", "first"))
        // What the game wrote itself, and a file the player put there by hand.
        try file("host/MiiDatabase.dat", in: game, Data("DMMI".utf8))
        try file("sysdata/0100000000000806/words.txt", in: game)
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .placed([.systemData("0100000000000802")]))
        let heads = game.appendingPathComponent("sysdata/0100000000000802/ShapeMid.dat")
        XCTAssertEqual(try String(contentsOf: heads, encoding: .utf8), "first")
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .unchanged)
        // A part the game lost comes back.
        try FileManager.default.removeItem(at: heads)
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .placed([.systemData("0100000000000802")]))
        // New heads and the Miis: both, the old heads gone.
        try await adding(self.heads(switchHeads, under: "Heads", "second").merging(["MiiDatabase.dat": Self.database(miis: 2)]) { a, _ in a })
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .placed([.systemData("0100000000000802"), .miiDatabase]))
        XCTAssertEqual(try String(contentsOf: heads, encoding: .utf8), "second")
        XCTAssertEqual(CartoucheConsoleFiles.look(in: game).miis, 2)
        // Removed: what Cartouche put there goes, the rest stays.
        try CartoucheConsoleFiles.remove(from: store)
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .placed([]))
        XCTAssertEqual(CartoucheConsoleFiles.look(in: game).archives.map(\.id), ["0100000000000806"])
        XCTAssertNil(CartoucheConsoleFiles.look(in: game).miis)
        XCTAssertTrue(FileManager.default.fileExists(atPath: game.appendingPathComponent("host/MiiDatabase.dat").path))
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .unchanged)
    }

    func testAGameGetsNothingWhileCartoucheKeepsNothing() throws {
        XCTAssertEqual(try CartoucheConsoleFiles.place(from: store, into: game), .unchanged)
        XCTAssertFalse(FileManager.default.fileExists(atPath: game.path))
    }

    // MARK: A ZIP

    func testAZipIsUnpackedForItsConsoleFilesAlone() async throws {
        let zip = root.appendingPathComponent("Console.zip")
        let sink = try CartoucheFileSink(zip)
        let writer = CartoucheZipWriter(sink: sink)
        try await writer.addFolder("system/")
        for name in switch2Heads {
            try await writer.addData("system/sysdata/0400000000000849/" + name, Data(name.utf8))
        }
        try await writer.addData("system/save/8000000000000030/MiiDatabase.dat", Self.database(miis: 5))
        try await writer.addData("system/album/2026112812000000-0.jpg", Data(repeating: 1, count: 2048))
        try await writer.addData("__MACOSX/system/._ShapeMid.dat", Data("junk".utf8))
        try await writer.finish()
        try sink.close()
        let read = try await CartoucheConsoleFiles.read(zip)
        XCTAssertTrue(read.isArchive)
        XCTAssertEqual(read.plan.parts, [.systemData("0400000000000849"), .miiDatabase])
        let added = try await CartoucheConsoleFiles.add(read.plan, from: zip, isArchive: true, to: store)
        XCTAssertEqual(added.kept.archives, [.init(id: "0400000000000849", files: 8,
                                                   size: UInt64(switch2Heads.reduce(0) { $0 + $1.utf8.count }))])
        XCTAssertEqual(added.kept.miis, 5)
        XCTAssertTrue(added.kept.hasSwitch2Heads)
        XCTAssertEqual(try Data(contentsOf: store.appendingPathComponent("sysdata/0400000000000849/ShapeHigh.dat")),
                       Data("ShapeHigh.dat".utf8))
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: store.path)), ["sysdata", "save", ".cartouche.json"])
    }
}
