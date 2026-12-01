import XCTest
@testable import CartoucheCore

/// The player's amiibo (CartoucheAmiibo.swift): a dump, read as nxnative
/// reads one; the files and folders the player picks, kept once, each under
/// the name of its file; a game's choice, in its folder; and before each
/// start, the copy of the chosen dump the game reads and the line of its
/// env.txt that names it to nxnative.
final class CartoucheAmiiboTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheAmiiboTests-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var store: URL { root.appendingPathComponent("Store", isDirectory: true) }
    private var documents: URL { root.appendingPathComponent("Documents", isDirectory: true) }
    /// The same Documents, as the game sees them: elsewhere on an iPhone.
    private let gameDocuments = URL(fileURLWithPath: "/private/var/mobile/Containers/Data/Application/GAME/Documents", isDirectory: true)

    /// A made-up dump: the tag's UID and the figure's model from SEED,
    /// laid out as an NTAG215's, SIZE bytes.
    private func dump(_ seed: UInt8, size: Int = 540) -> Data {
        var bytes = [UInt8](repeating: 0, count: size)
        bytes[0] = 0x04
        bytes[1] = seed
        bytes[2] = 0x12
        for index in 4..<8 { bytes[index] = seed &+ UInt8(index) }
        // The capability container of an NTAG215.
        bytes[0x0C] = 0xF1
        bytes[0x0D] = 0x10
        bytes[0x0E] = 0xFF
        bytes[0x0F] = 0xEE
        if size > 0x5B {
            // The model: a character, a variant, a figure type, a number,
            // a series, then 02.
            bytes[0x54] = 0x01
            bytes[0x55] = seed
            bytes[0x58] = 0x00
            bytes[0x59] = seed
            bytes[0x5A] = 0x05
            bytes[0x5B] = 0x02
        }
        return Data(bytes)
    }

    @discardableResult
    private func write(_ data: Data, _ path: String) throws -> URL {
        let url = root.appendingPathComponent("Picked", isDirectory: true).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    private var envText: String? { try? String(contentsOf: documents.appendingPathComponent("env.txt"), encoding: .utf8) }

    // MARK: A dump

    func testADumpIsReadAsNxnativeReadsOne() {
        // As most tools write one, and the sizes nxnative takes around it.
        XCTAssertNil(CartoucheAmiibo.refusal(of: dump(1)))
        XCTAssertNil(CartoucheAmiibo.refusal(of: dump(1, size: 520)))
        XCTAssertNil(CartoucheAmiibo.refusal(of: dump(1, size: 572)))
        XCTAssertEqual(CartoucheAmiibo.refusal(of: dump(1, size: 519)), .size(519))
        XCTAssertEqual(CartoucheAmiibo.refusal(of: dump(1, size: 573)), .size(573))
        XCTAssertEqual(CartoucheAmiibo.refusal(of: Data()), .size(0))
        // Another tag's capability container, or no amiibo's model.
        var other = [UInt8](dump(1))
        other[0x0D] = 0x3E
        XCTAssertEqual(CartoucheAmiibo.refusal(of: Data(other)), .notAmiibo)
        var noModel = [UInt8](dump(1))
        noModel[0x5B] = 0x00
        XCTAssertEqual(CartoucheAmiibo.refusal(of: Data(noModel)), .notAmiibo)
        XCTAssertEqual(CartoucheAmiibo.refusal(of: Data(repeating: 0, count: 540)), .notAmiibo)
    }

    func testANameComesFromTheFilePicked() {
        XCTAssertEqual(CartoucheAmiibo.name(from: "Wolf.bin"), "Wolf")
        XCTAssertEqual(CartoucheAmiibo.name(from: "Racer (red).BIN"), "Racer (red)")
        // What a path cannot hold, and what hides a file.
        XCTAssertEqual(CartoucheAmiibo.name(from: "a/b:c\\d.bin"), "a-b-c-d")
        XCTAssertEqual(CartoucheAmiibo.name(from: "..hidden.bin"), "hidden")
        XCTAssertEqual(CartoucheAmiibo.name(from: "Line\nbreak.bin"), "Line-break")
        XCTAssertEqual(CartoucheAmiibo.name(from: ".bin"), "Amiibo")
        XCTAssertEqual(CartoucheAmiibo.name(from: "   .bin"), "Amiibo")
        XCTAssertEqual(CartoucheAmiibo.name(from: String(repeating: "x", count: 200) + ".bin").count, CartoucheAmiibo.longestName)
        XCTAssertEqual(CartoucheAmiibo.name(from: "dump.nfc"), "dump.nfc")
    }

    // MARK: The player's amiibo

    func testEachDumpIsKeptOnceUnderTheNameOfItsFile() throws {
        let knight = try write(dump(1), "Knight.bin")
        var outcome = try CartoucheAmiibo.add([knight], to: store)
        XCTAssertEqual(outcome.added.map(\.name), ["Knight"])
        XCTAssertEqual(try Data(contentsOf: store.appendingPathComponent("Knight.bin")), dump(1))

        // Another figure under the same name takes a number; the same
        // figure again, under any name, stays as it was.
        let otherKnight = try write(dump(2), "Other/knight.bin")
        let again = try write(dump(1), "Knight copy.bin")
        let small = try write(dump(3, size: 300), "Small.bin")
        let wolf = try write(dump(4), "Wolf.bin")
        outcome = try CartoucheAmiibo.add([otherKnight, again, small, wolf, wolf], to: store)
        XCTAssertEqual(outcome.added.map(\.name), ["knight 2", "Wolf"])
        XCTAssertEqual(outcome.known.map(\.name), ["Knight"])
        XCTAssertEqual(outcome.refused, [CartoucheAmiiboRefused(name: "Small.bin", refusal: .size(300))])
        XCTAssertEqual(CartoucheAmiibo.load(store: store).map(\.name), ["Knight", "knight 2", "Wolf"])
        XCTAssertEqual(CartoucheAmiibo.load(store: store).map(\.file), ["Knight.bin", "knight 2.bin", "Wolf.bin"])
    }

    func testAFolderGivesItsDumpsAndLeavesTheRestOut() throws {
        try write(dump(1), "Figures/Knight.bin")
        try write(dump(2), "Figures/Series 2/Racer.BIN")
        try write(Data("notes".utf8), "Figures/readme.txt")
        try write(dump(3), "Figures/.hidden.bin")
        try write(dump(4, size: 600), "Figures/Too big.bin")
        let folder = root.appendingPathComponent("Picked/Figures", isDirectory: true)
        let outcome = try CartoucheAmiibo.add([folder], to: store)
        XCTAssertEqual(Set(outcome.added.map(\.name)), ["Knight", "Racer"])
        XCTAssertEqual(outcome.refused, [CartoucheAmiiboRefused(name: "Too big.bin", refusal: .size(600))])

        try write(Data("notes".utf8), "Empty/readme.txt")
        let empty = try CartoucheAmiibo.add([root.appendingPathComponent("Picked/Empty", isDirectory: true)], to: store)
        XCTAssertEqual(empty.refused, [CartoucheAmiiboRefused(name: "Empty", refusal: CartoucheAmiiboRefusal.none)])
        XCTAssertTrue(empty.added.isEmpty)
    }

    func testAFigureRemovedLeavesTheGamesThatChoseIt() throws {
        _ = try CartoucheAmiibo.add([try write(dump(1), "Knight.bin"), try write(dump(2), "Wolf.bin")], to: store)
        try CartoucheAmiibo.choose("Wolf.bin", in: documents)
        XCTAssertEqual(CartoucheAmiibo.chosen(in: documents), "Wolf.bin")
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: store, documents: documents)?.name, "Wolf")

        try CartoucheAmiibo.remove("Wolf.bin", from: store)
        XCTAssertEqual(CartoucheAmiibo.load(store: store).map(\.name), ["Knight"])
        XCTAssertNil(CartoucheAmiibo.chosenFigure(store: store, documents: documents))
        // Removing it again does nothing.
        XCTAssertNoThrow(try CartoucheAmiibo.remove("Wolf.bin", from: store))

        try CartoucheAmiibo.choose(nil, in: documents)
        XCTAssertNil(CartoucheAmiibo.chosen(in: documents))
    }

    // MARK: Before a start

    func testTheChosenAmiiboIsCopiedAndNamedInEnvTxtBeforeAStart() throws {
        _ = try CartoucheAmiibo.add([try write(dump(1), "Knight.bin"), try write(dump(2), "Wolf.bin")], to: store)
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try "DM_NICK=Lou\n# Cartouche: the mods turned on in the game's sheet, in their order.\nDM_ROMFS_OVERLAY=/a/romfs\n"
            .write(to: documents.appendingPathComponent("env.txt"), atomically: true, encoding: .utf8)

        // Without a choice, no amiibo: only the reader the console can
        // place one on while the game runs.
        XCTAssertNil(try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments))
        XCTAssertEqual(envText, "DM_NICK=Lou\n# Cartouche: the mods turned on in the game's sheet, in their order.\nDM_ROMFS_OVERLAY=/a/romfs\n"
                       + readerLines)

        try CartoucheAmiibo.choose("Knight.bin", in: documents)
        XCTAssertEqual(try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)?.name, "Knight")
        XCTAssertEqual(try Data(contentsOf: documents.appendingPathComponent("amiibo/Knight.bin")), dump(1))
        XCTAssertEqual(envText, """
            DM_NICK=Lou
            # Cartouche: the mods turned on in the game's sheet, in their order.
            DM_ROMFS_OVERLAY=/a/romfs
            # Cartouche: the file through which its console places an amiibo on the game's reader while it runs.
            DM_CTL=/private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/reader.txt
            # Cartouche: the amiibo chosen in the game's sheet, on the reader as the game starts.
            DM_AMIIBO=/private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/Knight.bin

            """)
        XCTAssertEqual(CartoucheAmiibo.copy(of: CartoucheAmiiboFigure(file: "Knight.bin"), in: documents),
                       documents.appendingPathComponent("amiibo/Knight.bin"))

        // Another choice: the copy before goes, the line names the new one.
        try CartoucheAmiibo.choose("Wolf.bin", in: documents)
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.appendingPathComponent("amiibo/Knight.bin").path))
        XCTAssertEqual(try Data(contentsOf: documents.appendingPathComponent("amiibo/Wolf.bin")), dump(2))
        XCTAssertEqual(envText?.components(separatedBy: "\n").filter { $0.hasPrefix("DM_AMIIBO=") },
                       ["DM_AMIIBO=/private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/Wolf.bin"])

        // None: the copy and the line go, the other lines stay.
        try CartoucheAmiibo.choose(nil, in: documents)
        XCTAssertNil(try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments))
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.appendingPathComponent("amiibo/Wolf.bin").path))
        XCTAssertEqual(envText, "DM_NICK=Lou\n# Cartouche: the mods turned on in the game's sheet, in their order.\nDM_ROMFS_OVERLAY=/a/romfs\n"
                       + readerLines)
    }

    /// The lines of env.txt that name the game's reader file, as the game
    /// sees it.
    private let readerLines = "# Cartouche: the file through which its console places an amiibo on the game's reader while it runs.\n"
        + "DM_CTL=/private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/reader.txt\n"

    private var readerText: String? {
        try? String(contentsOf: documents.appendingPathComponent("amiibo/reader.txt"), encoding: .utf8)
    }

    func testAnAmiiboIsPlacedOnTheReaderWhileTheGameRuns() throws {
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try "DM_NICK=Lou\n".write(to: documents.appendingPathComponent("env.txt"), atomically: true, encoding: .utf8)

        // A player who keeps no amiibo: no reader, nothing to place.
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)
        XCTAssertEqual(envText, "DM_NICK=Lou\n")
        XCTAssertNil(readerText)
        XCTAssertFalse(CartoucheAmiibo.canPlace(in: documents))
        XCTAssertThrowsError(try CartoucheAmiibo.lift(documents: documents))

        // Once they keep some, each start makes the reader, which names
        // the game's amiibo folder as the game sees it.
        _ = try CartoucheAmiibo.add([try write(dump(1), "Knight.bin"), try write(dump(2), "Wolf.bin")], to: store)
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)
        XCTAssertEqual(envText, "DM_NICK=Lou\n" + readerLines)
        XCTAssertEqual(readerText, "# folder /private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo\n")
        XCTAssertTrue(CartoucheAmiibo.canPlace(in: documents))
        XCTAssertEqual(CartoucheAmiibo.reader(in: documents), documents.appendingPathComponent("amiibo/reader.txt"))

        // Placed while the game runs: copied where the game reads it, and
        // named on a whole line nxnative reads; then taken off.
        try CartoucheAmiibo.place(CartoucheAmiiboFigure(file: "Wolf.bin"), store: store, documents: documents)
        XCTAssertEqual(try Data(contentsOf: documents.appendingPathComponent("amiibo/Wolf.bin")), dump(2))
        try CartoucheAmiibo.lift(documents: documents)
        try CartoucheAmiibo.place(CartoucheAmiiboFigure(file: "Knight.bin"), store: store, documents: documents)
        XCTAssertEqual(readerText, """
            # folder /private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo
            amiibo /private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/Wolf.bin
            amiibo-remove
            amiibo /private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo/Knight.bin

            """)

        // A file of the store that is no dump is not placed.
        try Data(count: 540).write(to: store.appendingPathComponent("Broken.bin"))
        XCTAssertThrowsError(try CartoucheAmiibo.place(CartoucheAmiiboFigure(file: "Broken.bin"), store: store, documents: documents))
        XCTAssertFalse(readerText?.contains("Broken") ?? true)

        // The next start: the commands of the last session go, and so do
        // the copies the game no longer reads.
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)
        XCTAssertEqual(readerText, "# folder /private/var/mobile/Containers/Data/Application/GAME/Documents/amiibo\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.appendingPathComponent("amiibo/Wolf.bin").path))

        // None kept any more: the reader and its line go.
        for file in ["Knight.bin", "Wolf.bin", "Broken.bin"] {
            try CartoucheAmiibo.remove(file, from: store)
        }
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: gameDocuments)
        XCTAssertEqual(envText, "DM_NICK=Lou\n")
        XCTAssertNil(readerText)
        XCTAssertFalse(CartoucheAmiibo.canPlace(in: documents))
    }

    func testAChoiceTheStoreNoLongerHoldsStartsWithoutAnAmiibo() throws {
        _ = try CartoucheAmiibo.add([try write(dump(1), "Knight.bin")], to: store)
        try CartoucheAmiibo.choose("Knight.bin", in: documents)
        try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: documents)
        XCTAssertEqual(envText?.contains("DM_AMIIBO="), true)

        // Taken out of Cartouche: the game no longer gets it.
        try CartoucheAmiibo.remove("Knight.bin", from: store)
        XCTAssertNil(try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: documents))
        XCTAssertNil(envText)
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.appendingPathComponent("amiibo/Knight.bin").path))

        // A file of the store that is no dump any more: none either.
        try Data("not a dump".utf8).write(to: store.appendingPathComponent("Knight.bin"))
        XCTAssertNil(try CartoucheAmiibo.prepareStart(store: store, documents: documents, gameDocuments: documents))
        XCTAssertEqual(envText?.contains("DM_AMIIBO="), false)
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.appendingPathComponent("amiibo/Knight.bin").path))
    }
}
