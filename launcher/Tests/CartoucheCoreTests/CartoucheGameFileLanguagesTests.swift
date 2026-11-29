//
//  CartoucheGameFileLanguagesTests.swift
//  CartoucheCoreTests
//
//  The languages a game's own files list, for a game nxnative found no list
//  of languages for (CartoucheGameFileLanguages.swift): the tags of its
//  mask or of its text packs, read from an image of its files as
//  nxnative's romfs_image.py writes one, or from their folder; nxnative's
//  list of eighteen cut to them, and the language Cartouche then chooses.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheGameFileLanguagesTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("file-languages-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// nxnative's eighteen languages, as nacp.py LANGUAGES names them.
    static let eighteen: [[String]] = [
        ["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"], ["fr", "French"], ["de", "German"],
        ["es-419", "Latin American Spanish"], ["es", "Spanish"], ["it", "Italian"], ["nl", "Dutch"], ["fr-CA", "Canadian French"],
        ["pt", "Portuguese"], ["ru", "Russian"], ["ko", "Korean"], ["zh-Hant", "Traditional Chinese"], ["zh-Hans", "Simplified Chinese"],
        ["pt-BR", "Brazilian Portuguese"], ["pl", "Polish"], ["th", "Thai"],
    ]

    static let unknownNote = "This game's files do not list its languages, so some of these may not be in the game. It may then show another one."

    /// A settings list as nxnative's settings.py writes it, for a game whose
    /// control data lists no language (UNKNOWN), or this one's (LISTED).
    static func list(languages: [[String]] = eighteen, note: String = unknownNote, default value: String = "en-US") -> String {
        let options = languages.map { "[\"\($0[0])\", \"\($0[1])\"]" }.joined(separator: ", ")
        return """
        {"schema": 1, "game": "0400486024DEC000", "settings": [
          {"env": "DM_FPS_TARGET", "kind": "choice", "section": "Game", "label": "Frame rate", "note": "", "default": "60",
           "options": [["30", "30 fps"], ["60", "60 fps"]], "level": "basic"},
          {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "note": "\(note.replacingOccurrences(of: "'", with: "\\u0027"))",
           "default": "\(value)", "options": [\(options)], "level": "basic"},
          {"env": "DM_RUMBLE", "kind": "toggle", "section": "Controls", "label": "Game rumble", "note": "", "default": "1"}
        ]}
        """
    }

    static func languageRow(_ list: String) throws -> CartoucheGameSetting {
        let rows = try XCTUnwrap(CartoucheGameSetting.rows(in: Data(list.utf8)))
        return try XCTUnwrap(rows.first { $0.env == "DM_LANG" })
    }

    // MARK: An image of the game's files

    /// A file or a folder of a game's files.
    indirect enum Node {
        case file([UInt8])
        case folder([String: Node])
    }

    /// An image of TREE as nxnative's romfs_image.py writes it: the
    /// header, the files' data, then the index, entries of 24 bytes
    /// numbered breadth-first, each folder's children one run sorted by
    /// name, then the names; MORE bytes after the index, as a Mac app's
    /// shader libraries.
    static func image(_ tree: [String: Node], more: [UInt8] = []) -> Data {
        var entries: [(name: [UInt8], node: Node, a: UInt64, b: UInt64)] = [([], .folder(tree), 0, 0)]
        var i = 0
        while i < entries.count {
            if case .folder(let children) = entries[i].node {
                let sorted = children.map { (Array($0.key.utf8), $0.value) }.sorted { $0.0.lexicographicallyPrecedes($1.0) }
                entries[i].a = UInt64(entries.count)
                entries[i].b = UInt64(sorted.count)
                entries.append(contentsOf: sorted.map { ($0.0, $0.1, 0, 0) })
            }
            i += 1
        }
        var data: [UInt8] = []
        for index in entries.indices {
            if case .file(let bytes) = entries[index].node {
                entries[index].a = UInt64(32 + data.count)
                entries[index].b = UInt64(bytes.count)
                data += bytes
            }
        }
        var names: [UInt8] = []
        var index: [UInt8] = []
        func put(_ value: UInt64, _ width: Int) {
            for byte in 0..<width { index.append(UInt8((value >> (8 * UInt64(byte))) & 0xFF)) }
        }
        for entry in entries {
            put(entry.a, 8)
            put(entry.b, 8)
            put(UInt64(names.count), 4)
            put(UInt64(entry.name.count), 2)
            if case .file = entry.node { index.append(1) } else { index.append(0) }
            index.append(0)
            names += entry.name
        }
        index += names
        var header = Array("DMROMFS1".utf8)
        for value in [UInt64(32 + data.count), UInt64(index.count), UInt64(entries.count)] {
            for byte in 0..<8 { header.append(UInt8((value >> (8 * UInt64(byte))) & 0xFF)) }
        }
        return Data(header + data + index + more)
    }

    static func mask(_ text: String) -> [String: Node] {
        ["System": .folder(["RegionLangMask.txt": .file(Array(text.utf8)), "Region.txt": .file([1, 2, 3])]),
         "Model": .folder(["Mario.bfres.zs": .file(Array(repeating: 7, count: 64))]),
         "Pack": .file([9, 9])]
    }

    static func packs(_ names: [String]) -> [String: Node] {
        ["Mals": .folder(Dictionary(uniqueKeysWithValues: names.map { ($0, Node.file([0x5A])) })),
         "System": .folder(["Version.txt": .file(Array("1.0.0".utf8))])]
    }

    private func write(_ data: Data, to path: String) throws -> URL {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    /// TREE written as a folder of files at PATH.
    private func folder(_ tree: [String: Node], at path: String) throws {
        for (name, node) in tree {
            switch node {
            case .file(let bytes): _ = try write(Data(bytes), to: path + "/" + name)
            case .folder(let children):
                try FileManager.default.createDirectory(at: root.appendingPathComponent(path + "/" + name), withIntermediateDirectories: true)
                try folder(children, at: path + "/" + name)
            }
        }
    }

    func testTheMaskOfAnImageNamesTheGamesLanguages() throws {
        let image = try write(Self.image(Self.mask("USen EUen JPja KRko TWzh CNzh\n")), to: "Ocarina.app/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(inImage: image), ["USen", "EUen", "JPja", "KRko", "TWzh", "CNzh"])
        // Its first line of tags, after a comment, whatever ends its lines;
        // the line under it is not read as tags.
        let commented = try write(Self.image(Self.mask("# languages\r\n\r\nJPja\tUSen EUfr\r\n0111\r\n")), to: "Other.app/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(inImage: commented), ["JPja", "USen", "EUfr"])
    }

    func testWithoutAMaskTheTextPacksNameThem() throws {
        let image = try write(Self.image(Self.packs(["USen.Product.100.sarc.zs", "JPja.Product.100.sarc.zs", "EUfr.Product.100.sarc.zs",
                                                     "USen.Product.110.sarc.zs", "Readme.txt"])), to: "Game.app/romfs.img")
        // In the image's order, by name; each tag once, never a file that is
        // no pack.
        XCTAssertEqual(CartoucheGameFileLanguages.tags(inImage: image), ["EUfr", "JPja", "USen"])
        // A mask that names one language gives way to the packs.
        var tree = Self.packs(["USen.Product.100.sarc.zs", "KRko.Product.100.sarc.zs"])
        tree["System"] = .folder(["RegionLangMask.txt": .file(Array("USen\n".utf8))])
        let both = try write(Self.image(tree), to: "Both.app/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(inImage: both), ["KRko", "USen"])
    }

    func testAnImageWithMoreAfterItsIndexIsRead() throws {
        // A Mac app's image carries its shader libraries after its index.
        let image = try write(Self.image(Self.mask("USen JPja\n"), more: Array(repeating: 0xEE, count: 4_096)), to: "Mac.app/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(inImage: image), ["USen", "JPja"])
    }

    func testAFileThatIsNoImageListsNothing() throws {
        var data = Self.image(Self.mask("USen JPja\n"))
        data[0] = UInt8(ascii: "X")
        XCTAssertNil(CartoucheGameFileLanguages.tags(inImage: try write(data, to: "bad/romfs.img")))
        // Cut off before the end of its index.
        let whole = Self.image(Self.mask("USen JPja\n"))
        XCTAssertNil(CartoucheGameFileLanguages.tags(inImage: try write(whole.prefix(whole.count - 10), to: "cut/romfs.img")))
        XCTAssertNil(CartoucheGameFileLanguages.tags(inImage: try write(Data("DMROMFS1".utf8), to: "short/romfs.img")))
        // An image without either lists nothing.
        let other = try write(Self.image(["Model": .folder(["a.bin": .file([1])])]), to: "none/romfs.img")
        XCTAssertNil(CartoucheGameFileLanguages.tags(inImage: other))
    }

    func testAFolderOfTheGamesFilesListsThemToo() throws {
        try folder(Self.mask("USen EUfr KRko\n"), at: "Game.app/romfs")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(beside: root.appendingPathComponent("Game.app")), ["USen", "EUfr", "KRko"])
        try folder(Self.packs(["JPja.Product.100.sarc.zs", "USen.Product.100.sarc.zs"]), at: "Packs.app/romfs")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(beside: root.appendingPathComponent("Packs.app")), ["JPja", "USen"])
    }

    func testTheAppsFilesFirstThenTheGamesDocuments() throws {
        let app = root.appendingPathComponent("Game.app", isDirectory: true)
        let home = root.appendingPathComponent("Data/Application/1234", isDirectory: true)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        XCTAssertNil(CartoucheGameFileLanguages.tags(beside: app, home: home))
        // A game built without its files keeps them in its Documents.
        _ = try write(Self.image(Self.mask("USen KRko\n")), to: "Data/Application/1234/Documents/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(beside: app, home: home), ["USen", "KRko"])
        XCTAssertNil(CartoucheGameFileLanguages.tags(beside: app))
        _ = try write(Self.image(Self.mask("JPja EUde\n")), to: "Game.app/romfs.img")
        XCTAssertEqual(CartoucheGameFileLanguages.tags(beside: app, home: home), ["JPja", "EUde"])
    }

    // MARK: nxnative's list, cut

    func testNxnativesEighteenAreCutToThoseTheFilesName() throws {
        let row = try Self.languageRow(Self.list())
        XCTAssertTrue(CartoucheGameFileLanguages.isUnlisted(row))
        let cut = try XCTUnwrap(CartoucheGameFileLanguages.narrowed(row, tags: ["KRko", "USen", "JPja", "EUen", "CNzh", "TWzh"]))
        // nxnative's order and names, without its note.
        XCTAssertEqual(cut.choices, [["en-US", "American English"], ["en-GB", "British English"], ["ja", "Japanese"],
                                     ["ko", "Korean"], ["zh-Hant", "Traditional Chinese"], ["zh-Hans", "Simplified Chinese"]])
        XCTAssertEqual(cut.note, "")
        XCTAssertEqual(cut.def, "en-US")
        XCTAssertTrue(cut.fromGameFiles)
        XCTAssertFalse(row.fromGameFiles)
        XCTAssertEqual(cut.label, row.label)
        XCTAssertEqual(cut.sectionTitle, row.sectionTitle)
        XCTAssertFalse(cut.accepts("fr"), "a language the game does not have")
        XCTAssertTrue(cut.accepts("ko"))
    }

    func testADefaultTheGameLacksIsItsFirstLanguage() throws {
        let row = try Self.languageRow(Self.list(default: "fr"))
        let cut = try XCTUnwrap(CartoucheGameFileLanguages.narrowed(row, tags: ["JPja", "KRko"]))
        XCTAssertEqual(cut.optionValues, ["ja", "ko"])
        XCTAssertEqual(cut.def, "ja")
    }

    func testATagCartoucheCannotNameKeepsPolishAndThai() throws {
        let row = try Self.languageRow(Self.list())
        // Every tag known: neither Polish nor Thai is in the game.
        XCTAssertEqual(CartoucheGameFileLanguages.narrowed(row, tags: ["USen", "EUfr"])?.optionValues, ["en-US", "fr"])
        // A tag Cartouche cannot name may be one of them.
        XCTAssertEqual(CartoucheGameFileLanguages.narrowed(row, tags: ["USen", "EUfr", "EUpl"])?.optionValues, ["en-US", "fr", "pl", "th"])
    }

    func testTooFewLanguagesLeaveNxnativesList() throws {
        let row = try Self.languageRow(Self.list())
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(row, tags: ["USen"]))
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(row, tags: []))
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(row, tags: ["ZZxx", "QQqq"]))
        // Two tags of one language.
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(row, tags: ["USen", "USen"]))
    }

    func testAListNxnativeReadIsNeverCut() throws {
        // The game's control data lists them: no note.
        let all16 = Array(Self.eighteen.prefix(16))
        let listed = try Self.languageRow(Self.list(languages: all16, note: ""))
        XCTAssertFalse(CartoucheGameFileLanguages.isUnlisted(listed))
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(listed, tags: ["USen", "JPja"]))
        // A note on a list of some languages.
        let some = try Self.languageRow(Self.list(languages: [["en-US", "American English"], ["ja", "Japanese"], ["fr", "French"]]))
        XCTAssertFalse(CartoucheGameFileLanguages.isUnlisted(some))
        XCTAssertNil(CartoucheGameFileLanguages.narrowed(some, tags: ["USen", "JPja"]))
    }

    // MARK: The settings list read from the game

    func testTheSettingsListOffersTheLanguagesOfTheGamesFiles() throws {
        let app = root.appendingPathComponent("Ocarina.app", isDirectory: true)
        _ = try write(Data(Self.list().utf8), to: "Ocarina.app/dm/launcher.json")
        // Without its files: nxnative's list, as it was.
        XCTAssertEqual(try XCTUnwrap(CartoucheGameSetting.rows(inBundle: app)?[1]).optionValues.count, 18)
        _ = try write(Self.image(Self.mask("USen EUen JPja KRko TWzh CNzh\n")), to: "Ocarina.app/romfs.img")
        let rows = try XCTUnwrap(CartoucheGameSetting.rows(inBundle: app))
        XCTAssertEqual(rows.map(\.env), ["DM_FPS_TARGET", "DM_LANG", "DM_RUMBLE"])
        XCTAssertEqual(rows[1].optionValues, ["en-US", "en-GB", "ja", "ko", "zh-Hant", "zh-Hans"])
        XCTAssertEqual(rows[1].note, "")
        XCTAssertEqual(rows[0].optionValues, ["30", "60"], "the other rows as they are")
        // A game whose control data lists its languages keeps them.
        let listed = root.appendingPathComponent("Listed.app", isDirectory: true)
        _ = try write(Data(Self.list(languages: Self.eighteen, note: "").utf8), to: "Listed.app/dm/launcher.json")
        _ = try write(Self.image(Self.mask("USen JPja\n")), to: "Listed.app/romfs.img")
        XCTAssertEqual(try XCTUnwrap(CartoucheGameSetting.rows(inBundle: listed)?[1]).optionValues.count, 18)
    }

    func testAGameOfSeveralProgramsReadsItsFirstProgramsFiles() throws {
        // Contents/Resources of a Mac app: dm/p0 and p0/romfs.img.
        let resources = root.appendingPathComponent("Game.app/Contents/Resources", isDirectory: true)
        _ = try write(Data(Self.list().utf8), to: "Game.app/Contents/Resources/dm/p0/launcher.json")
        _ = try write(Self.image(Self.packs(["USen.Product.100.sarc.zs", "EUfr.Product.100.sarc.zs"])),
                      to: "Game.app/Contents/Resources/p0/romfs.img")
        XCTAssertEqual(try XCTUnwrap(CartoucheGameSetting.rows(inBundle: resources)?[1]).optionValues, ["en-US", "fr"])
    }

    func testTheGamesDocumentsOnTheIPhone() throws {
        let app = root.appendingPathComponent("Game.app", isDirectory: true)
        let home = root.appendingPathComponent("Data/1234", isDirectory: true)
        _ = try write(Data(Self.list().utf8), to: "Game.app/dm/launcher.json")
        _ = try write(Self.image(Self.mask("USen EUde\n")), to: "Data/1234/Documents/romfs.img")
        XCTAssertEqual(try XCTUnwrap(CartoucheGameSetting.rows(inBundle: app, home: home)?[1]).optionValues, ["en-US", "de"])
        XCTAssertEqual(try XCTUnwrap(CartoucheGameSetting.rows(inBundle: app)?[1]).optionValues.count, 18)
    }

    // MARK: The language Cartouche chooses

    func testAnIPhoneInALanguageTheGameLacksStartsItInTheNextOne() throws {
        let app = root.appendingPathComponent("Ocarina.app", isDirectory: true)
        _ = try write(Data(Self.list().utf8), to: "Ocarina.app/dm/launcher.json")
        _ = try write(Self.image(Self.mask("USen EUen JPja EUfr USfr EUde KRko TWzh CNzh\n")), to: "Ocarina.app/romfs.img")
        let row = try XCTUnwrap(CartoucheGameSetting.rows(inBundle: app)?[1])
        // Polish first, then French: the game has no Polish.
        let preferred = ["pl-PL", "fr-FR"]
        XCTAssertEqual(CartoucheGameLanguage.following(preferred, offered: row.optionValues, gameDefault: row.def).saved, "fr")
        // Portuguese alone: none of the iPhone's, the game's own.
        XCTAssertNil(CartoucheGameLanguage.best(for: ["pt-BR"], among: row.optionValues))
        XCTAssertEqual(CartoucheGameLanguage.following(["pt-BR"], offered: row.optionValues, gameDefault: row.def).saved, "en-US")
        // Korean, which the game has.
        XCTAssertEqual(CartoucheGameLanguage.following(["ko-KR"], offered: row.optionValues, gameDefault: row.def).saved, "ko")
        // A language the player chose on nxnative's screen of eighteen,
        // which the game does not have: the game starts in its own.
        let record = CartoucheGameLanguage.Record(saved: "pl", source: .player)
        XCTAssertEqual(CartoucheGameLanguage.language(of: record, offered: row.optionValues, gameDefault: row.def), "en-US")
    }
}
