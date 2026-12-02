import XCTest
@testable import CartoucheCore

/// The player's amiibo and each game's choice following them to their other
/// devices through their saves folder (CartoucheKits, the kits figures and
/// amiibo; CartoucheAmiibo.chosenFigure): an amiibo added on one device
/// comes to the others and one removed goes from them, two of one name
/// added on two devices are both kept, and a game's choice finds its amiibo
/// by its bytes, under whatever name the device keeps it.
final class CartoucheAmiiboKitsTests: XCTestCase {
    private let place = "server|/Saves"
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheAmiiboKitsTests-" + UUID().uuidString,
                                                                             isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// The player's amiibo on each device (CartoucheAmiibo.store).
    private var iPhoneStore: URL { root.appendingPathComponent("iPhone/Application Support/Cartouche/Amiibo", isDirectory: true) }
    private var macStore: URL { root.appendingPathComponent("Mac/Application Support/Cartouche/Amiibo", isDirectory: true) }
    /// The game's Documents on the iPhone, and its folder on the Mac.
    private var iPhone: URL { root.appendingPathComponent("iPhone/Documents", isDirectory: true) }
    private var mac: URL { root.appendingPathComponent("Mac/nxnative/0100F2C0115B6000", isDirectory: true) }
    /// The saves folder, and the game's folder of copies in it.
    private var saves: URL { root.appendingPathComponent("Saves", isDirectory: true) }
    private var gameThere: URL { saves.appendingPathComponent("Game [0100F2C0115B6000]", isDirectory: true) }
    /// The same Documents, as the game sees them.
    private let gameDocuments = URL(fileURLWithPath: "/private/var/mobile/Containers/Data/Application/GAME/Documents",
                                    isDirectory: true)

    /// A made-up dump, laid out as an NTAG215's: its UID and model from SEED.
    private func dump(_ seed: UInt8) -> Data {
        var bytes = [UInt8](repeating: 0, count: 540)
        bytes[0] = 0x04
        bytes[1] = seed
        bytes[0x0C] = 0xF1
        bytes[0x0D] = 0x10
        bytes[0x0E] = 0xFF
        bytes[0x0F] = 0xEE
        bytes[0x55] = seed
        bytes[0x5B] = 0x02
        return Data(bytes)
    }

    /// The dump of SEED, added to STORE as the player picks a file NAME.bin.
    private func add(_ seed: UInt8, _ name: String, to store: URL) throws {
        let picked = root.appendingPathComponent("Picked-" + UUID().uuidString, isDirectory: true)
            .appendingPathComponent(name + ".bin")
        try FileManager.default.createDirectory(at: picked.deletingLastPathComponent(), withIntermediateDirectories: true)
        try dump(seed).write(to: picked)
        XCTAssertEqual(try CartoucheAmiibo.add([picked], to: store).added.count, 1)
    }

    private func names(_ store: URL) -> [String] {
        CartoucheAmiibo.load(store: store).map(\.name)
    }

    private func bytes(_ name: String, in store: URL) -> Data? {
        try? Data(contentsOf: store.appendingPathComponent(name + ".bin"))
    }

    private func files(_ folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    }

    /// The player's amiibo of STORE kept in step with the saves folder's.
    @discardableResult
    private func syncAmiibo(_ store: URL) async throws -> CartoucheKitsMoved {
        try await CartoucheKits.keep(.figures, folder: store, there: CartoucheKitFolder(saves.appendingPathComponent("Amiibo", isDirectory: true)),
                                     place: place, fetching: true, quiet: { true })
    }

    /// The game's choice in DOCUMENTS kept in step with its folder of copies.
    @discardableResult
    private func syncChoice(_ documents: URL, fetching: Bool = true) async throws -> CartoucheKitsMoved {
        try await CartoucheKits.keep(.amiibo, in: documents, there: CartoucheKitFolder(gameThere.appendingPathComponent("amiibo", isDirectory: true)),
                                     place: place, fetching: fetching, quiet: { true })
    }

    // MARK: The player's amiibo

    func testTheAmiiboAreThePlayersAndTheChoiceIsTheGames() {
        XCTAssertEqual(CartoucheKit.ofGame, [.mods, .cheats, .amiibo])
        XCTAssertEqual(CartoucheKit.figures.folderName, "Amiibo")
        XCTAssertEqual(CartoucheKit.amiibo.folderName, CartoucheAmiibo.folderName)
    }

    func testAnAmiiboAddedOnOneDeviceComesToTheOthersAndOneRemovedGoesFromThem() async throws {
        try add(1, "Knight", to: macStore)
        try add(2, "Wolf", to: macStore)
        // One the iPhone had before it ever synced stays, and goes.
        try add(3, "Racer", to: iPhoneStore)
        let sent = try await syncAmiibo(macStore)
        XCTAssertEqual(sent.sent, 2)
        XCTAssertEqual(files(saves.appendingPathComponent("Amiibo")), ["Knight.bin", "Wolf.bin", "kit.json"])

        let came = try await syncAmiibo(iPhoneStore)
        XCTAssertEqual(came.fetched, 2)
        XCTAssertEqual(came.sent, 1)
        XCTAssertEqual(came.removed, 0)
        XCTAssertEqual(names(iPhoneStore), ["Knight", "Racer", "Wolf"])
        XCTAssertEqual(bytes("Wolf", in: iPhoneStore), dump(2))
        try await syncAmiibo(macStore)
        XCTAssertEqual(names(macStore), ["Knight", "Racer", "Wolf"])
        // Nothing moves once both are the same.
        let again = try await syncAmiibo(iPhoneStore)
        XCTAssertFalse(again.moved)
        XCTAssertFalse(CartoucheKits.changedHere(.figures, folder: iPhoneStore, place: place))

        try CartoucheAmiibo.remove("Wolf.bin", from: iPhoneStore)
        XCTAssertTrue(CartoucheKits.changedHere(.figures, folder: iPhoneStore, place: place))
        let dropped = try await syncAmiibo(iPhoneStore)
        XCTAssertEqual(dropped.dropped, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: saves.appendingPathComponent("Amiibo/Wolf.bin").path))
        let removed = try await syncAmiibo(macStore)
        XCTAssertEqual(removed.removed, 1)
        XCTAssertEqual(names(macStore), ["Knight", "Racer"])
    }

    func testTwoAmiiboOfOneNameAddedOnTwoDevicesAreBothKept() async throws {
        try add(1, "Mario", to: macStore)
        try add(2, "Mario", to: iPhoneStore)
        try await syncAmiibo(macStore)
        let both = try await syncAmiibo(iPhoneStore)
        XCTAssertEqual(both.fetched, 1)
        XCTAssertEqual(both.sent, 1)
        XCTAssertEqual(names(iPhoneStore), ["Mario", "Mario 2"])
        XCTAssertEqual(bytes("Mario", in: iPhoneStore), dump(1))
        XCTAssertEqual(bytes("Mario 2", in: iPhoneStore), dump(2))
        try await syncAmiibo(macStore)
        XCTAssertEqual(names(macStore), ["Mario", "Mario 2"])
        XCTAssertEqual(bytes("Mario 2", in: macStore), dump(2))
        let again = try await syncAmiibo(iPhoneStore)
        XCTAssertFalse(again.moved)
    }

    func testAnAmiiboRemovedThenAddedUnderItsNameTakesItsPlaceOnTheOthers() async throws {
        try add(1, "Mario", to: macStore)
        try await syncAmiibo(macStore)
        try await syncAmiibo(iPhoneStore)
        // Another dump of the figure, in place of the first, on the iPhone.
        try CartoucheAmiibo.remove("Mario.bin", from: iPhoneStore)
        try add(4, "Mario", to: iPhoneStore)
        try await syncAmiibo(iPhoneStore)
        let came = try await syncAmiibo(macStore)
        XCTAssertEqual(came.fetched, 1)
        XCTAssertEqual(names(macStore), ["Mario"])
        XCTAssertEqual(bytes("Mario", in: macStore), dump(4))
    }

    func testANameBesideAnotherOfItsNameTakesTheFirstNumberFree() {
        XCTAssertEqual(CartoucheKits.otherName(for: "Mario.bin", taken: ["mario.bin"]), "Mario 2.bin")
        XCTAssertEqual(CartoucheKits.otherName(for: "Mario.bin", taken: ["mario.bin", "mario 2.bin"]), "Mario 3.bin")
        XCTAssertEqual(CartoucheKits.otherName(for: "Mario", taken: []), "Mario 2")
    }

    // MARK: A game's choice

    func testAGamesChoiceFollowsItWithoutTheCopyItsStartMade() async throws {
        try add(1, "Knight", to: macStore)
        try CartoucheAmiibo.choose("Knight.bin", in: mac, store: macStore)
        XCTAssertTrue(CartoucheKits.anyChangedHere(in: mac, place: place))
        // A start made the copy the game reads, and the reader's file.
        XCTAssertEqual(try CartoucheAmiibo.prepareStart(store: macStore, documents: mac, gameDocuments: mac)?.name, "Knight")
        XCTAssertEqual(files(mac.appendingPathComponent("amiibo")), ["Knight.bin", "amiibo.json", "reader.txt"])
        XCTAssertEqual(Set(CartoucheKits.entries(of: .amiibo, in: mac.appendingPathComponent("amiibo")).keys), ["amiibo.json"])
        let sent = try await syncChoice(mac)
        XCTAssertEqual(sent.sent, 1)
        XCTAssertEqual(files(gameThere.appendingPathComponent("amiibo")), ["amiibo.json", "kit.json"])
        XCTAssertFalse(CartoucheKits.anyChangedHere(in: mac, place: place))

        try await syncAmiibo(macStore)
        try await syncAmiibo(iPhoneStore)
        let came = try await syncChoice(iPhone)
        XCTAssertEqual(came.fetched, 1)
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: iPhoneStore, documents: iPhone)?.name, "Knight")
        XCTAssertEqual(try CartoucheAmiibo.prepareStart(store: iPhoneStore, documents: iPhone, gameDocuments: gameDocuments)?.name,
                       "Knight")
        XCTAssertEqual(try Data(contentsOf: iPhone.appendingPathComponent("amiibo/Knight.bin")), dump(1))

        // None, on the iPhone: the Mac's game starts without one too.
        try CartoucheAmiibo.choose(nil, in: iPhone, store: iPhoneStore)
        let dropped = try await syncChoice(iPhone, fetching: false)
        XCTAssertEqual(dropped.dropped, 1)
        let removed = try await syncChoice(mac)
        XCTAssertEqual(removed.removed, 1)
        XCTAssertNil(CartoucheAmiibo.chosenFigure(store: macStore, documents: mac))
    }

    func testAChoiceFindsItsAmiiboByItsBytesUnderAnotherName() async throws {
        // The iPhone's Mario, chosen there, and another Mario on the Mac.
        try add(2, "Mario", to: iPhoneStore)
        try CartoucheAmiibo.choose("Mario.bin", in: iPhone, store: iPhoneStore)
        try add(1, "Mario", to: macStore)
        try await syncAmiibo(macStore)
        // The iPhone's takes another name, as the Mac's comes under its own:
        // the game there still starts with the iPhone's.
        try await syncAmiibo(iPhoneStore)
        XCTAssertEqual(names(iPhoneStore), ["Mario", "Mario 2"])
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: iPhoneStore, documents: iPhone)?.file, "Mario 2.bin")
        XCTAssertEqual(try CartoucheAmiibo.prepareStart(store: iPhoneStore, documents: iPhone, gameDocuments: gameDocuments)?.file,
                       "Mario 2.bin")
        XCTAssertEqual(try Data(contentsOf: iPhone.appendingPathComponent("amiibo/Mario 2.bin")), dump(2))

        // On the Mac, the same: its own Mario is another figure.
        try await syncChoice(iPhone)
        try await syncAmiibo(macStore)
        try await syncChoice(mac)
        XCTAssertEqual(CartoucheAmiibo.chosen(in: mac), "Mario.bin")
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: macStore, documents: mac)?.file, "Mario 2.bin")
    }

    func testAChoiceWithoutItsBytesFindsItsAmiiboByItsName() throws {
        try add(1, "Knight", to: iPhoneStore)
        // As a version before amiibo followed the player wrote it.
        let folder = iPhone.appendingPathComponent("amiibo", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"{"file":"Knight.bin","schema":1}"#.utf8).write(to: folder.appendingPathComponent("amiibo.json"))
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: iPhoneStore, documents: iPhone)?.name, "Knight")
        // And a choice whose bytes the store no longer has, as when another
        // file of its name took its place: by its name.
        try CartoucheAmiibo.choose("Knight.bin", in: iPhone, store: iPhoneStore)
        try CartoucheAmiibo.remove("Knight.bin", from: iPhoneStore)
        try add(5, "Knight", to: iPhoneStore)
        XCTAssertEqual(CartoucheAmiibo.chosenFigure(store: iPhoneStore, documents: iPhone)?.name, "Knight")
    }
}
