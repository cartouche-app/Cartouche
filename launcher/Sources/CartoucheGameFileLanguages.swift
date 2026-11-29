//
//  CartoucheGameFileLanguages.swift
//  Cartouche
//
//  The languages a game's own files list, for a game nxnative found no
//  list of languages for. nxnative reads a game's languages from its
//  control data (control.nacp, dm/tools/nacp.py); a game packed without
//  it, as a NUP of a Switch 2 game often is, or a dump, has none, and
//  nxnative's settings list then offers every language it knows, eighteen,
//  with a note that some of them may not be in the game, which may then
//  show another one (dm/games/settings.py, UNKNOWN_LANGUAGES). Cartouche
//  chose among those eighteen as if the game had them all: an iPhone in
//  Polish started a game without Polish in Polish, and the player could
//  pick a language the game did not have.
//
//  Nintendo's games list the languages they were made in, in their own
//  files: System/RegionLangMask.txt, a line of region-language tags
//  ("USen EUfr JPja KRko"), or one text pack per language in Mals/
//  ("USen.Product.100.sarc.zs"). Cartouche reads them where nxnative put
//  the game's files, the image of them (romfs.img, DMROMFS1,
//  dm/tools/romfs_image.py) or their folder (romfs/), beside the settings
//  list: in an iPhone's app, at its root, in a Mac app, in
//  Contents/Resources, and in the game's Documents on the iPhone, where a
//  game built without them keeps them (DM_COPY_ROMFS=NO). Of an image,
//  only its header and a few entries of its index are read, never the
//  game's data, so that a game of 20 GB answers in a moment. The settings
//  list then offers those languages alone, without nxnative's note, and
//  Cartouche chooses among them before each start, on the iPhone and on
//  the Mac (CartoucheGameLanguage.swift), as for a game whose control data
//  lists them.
//
//  A tag Cartouche cannot name, such as the one of a language nxnative
//  added after the Switch's sixteen (Polish, Thai), keeps the languages no
//  tag names; a game whose files list fewer than two languages, or none
//  of nxnative's, keeps nxnative's list. A game whose control data lists
//  its languages is never changed.
//
//  Foundation only: tested on its own by launcher/Package.swift.
//

import Foundation

public enum CartoucheGameFileLanguages {
    /// The Switch's sixteen languages, by nxnative's codes, in the order of
    /// its control data (nacp.py LANGUAGES): every one of them, with a
    /// note, is the list nxnative offers for a game it found no list for.
    static let switchCodes = ["en-US", "en-GB", "ja", "fr", "de", "es-419", "es", "it",
                              "nl", "fr-CA", "pt", "ru", "ko", "zh-Hant", "zh-Hans", "pt-BR"]

    /// Nintendo's region-language tags, as its games name their languages
    /// (System/RegionLangMask.txt, Mals/<tag>.Product.*), by nxnative's
    /// codes: each of the Switch's sixteen languages.
    static let tags: [String: String] = [
        "USen": "en-US", "EUen": "en-GB", "JPja": "ja", "EUfr": "fr",
        "EUde": "de", "USes": "es-419", "EUes": "es", "EUit": "it",
        "EUnl": "nl", "USfr": "fr-CA", "EUpt": "pt", "EUru": "ru",
        "KRko": "ko", "TWzh": "zh-Hant", "CNzh": "zh-Hans", "USpt": "pt-BR",
    ]

    /// Where nxnative puts the game's files: their image, or their folder
    /// (dm/ios/tools/stage_resources.sh, dm/mac/pack_app.py).
    static let imageName = "romfs.img"
    static let folderName = "romfs"
    /// Where the game's files list their languages, in the game's files.
    static let maskPath = ["System", "RegionLangMask.txt"]
    static let packsFolder = "Mals"
    /// How much of the mask is read at most: a line of tags.
    static let maskLimit = 64 << 10
    /// How many of Mals' entries are read at most.
    static let packsLimit = 1_024

    // MARK: The settings list

    /// Whether ROW is the game's language as nxnative lists it for a game
    /// it found no list of languages for: every one of the Switch's
    /// languages, and a note that some may not be in the game. A game that
    /// has them all has no note.
    public static func isUnlisted(_ row: CartoucheGameSetting) -> Bool {
        row.env == CartoucheGameLanguage.variable && row.kind == "choice" && !row.note.isEmpty
            && Set(switchCodes).isSubset(of: row.optionValues)
    }

    /// The languages TAGS name, by nxnative's codes; and whether one of the
    /// tags names none Cartouche knows.
    static func languages(of tags: [String]) -> (codes: Set<String>, unknown: Bool) {
        var codes = Set<String>()
        var unknown = false
        for tag in tags {
            if let code = Self.tags[tag] {
                codes.insert(code)
            } else {
                unknown = true
            }
        }
        return (codes, unknown)
    }

    /// ROW, nxnative's list for a game it found no list for (isUnlisted),
    /// cut to the languages the game's files name (TAGS), in nxnative's
    /// order, without its note; nil when it stays as it is: the files name
    /// fewer than two languages, or fewer than two of nxnative's. A tag
    /// Cartouche cannot name keeps the languages no tag names, Polish and
    /// Thai among them. A default the game does not have gives the first
    /// language it has, as nxnative's settings.py does.
    public static func narrowed(_ row: CartoucheGameSetting, tags: [String]) -> CartoucheGameSetting? {
        guard isUnlisted(row) else { return nil }
        let (codes, unknown) = languages(of: tags)
        guard codes.count >= 2 else { return nil }
        let named = Set(Self.tags.values)
        let kept = row.choices.filter { codes.contains($0[0]) || (unknown && !named.contains($0[0])) }
        guard kept.count >= 2 else { return nil }
        let value = kept.contains { $0[0] == row.def } ? row.def : kept[0][0]
        return CartoucheGameSetting(row, default: value, options: kept, note: "", fromGameFiles: true)
    }

    /// ROWS, a game's settings list, with nxnative's list of the game's
    /// languages for a game it found no list for cut to those the game's
    /// files name, read beside the list (FOLDER) or in the game's
    /// Documents (HOME, the iPhone's data folder of the game). Nothing is
    /// read for a game whose list nxnative read.
    static func listing(_ rows: [CartoucheGameSetting], gameFiles folder: URL, home: URL?) -> [CartoucheGameSetting] {
        guard let index = rows.firstIndex(where: isUnlisted) else { return rows }
        guard let tags = tags(beside: folder, home: home), let row = narrowed(rows[index], tags: tags) else { return rows }
        var listed = rows
        listed[index] = row
        return listed
    }

    // MARK: The game's files

    /// The tags the game's files list, where nxnative puts them: the image
    /// of them, or their folder, in FOLDER, then in HOME's Documents; the
    /// first that lists any. Nil when none does.
    public static func tags(beside folder: URL, home: URL? = nil) -> [String]? {
        var places = [folder]
        if let home { places.append(home.appendingPathComponent("Documents", isDirectory: true)) }
        for place in places {
            let image = place.appendingPathComponent(imageName)
            let tree = place.appendingPathComponent(folderName, isDirectory: true)
            var isFolder: ObjCBool = false
            if FileManager.default.fileExists(atPath: image.path, isDirectory: &isFolder), !isFolder.boolValue,
               let found = tags(inImage: image), !found.isEmpty {
                return found
            }
            if FileManager.default.fileExists(atPath: tree.path, isDirectory: &isFolder), isFolder.boolValue,
               let found = tags(inFolder: tree), !found.isEmpty {
                return found
            }
        }
        return nil
    }

    /// The tags of a mask's text: the words of its first line that is
    /// neither empty nor a comment, those shaped as a tag (two capitals,
    /// two small letters: "USen").
    static func tags(inMask text: String) -> [String] {
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("/") else { continue }
            return line.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map(String.init).filter(isTag)
        }
        return []
    }

    /// The tags of Mals' entries: the first part of each name, before its
    /// first dot, shaped as a tag ("USen.Product.100.sarc.zs": "USen").
    static func tags(inPacks names: [String]) -> [String] {
        var found: [String] = []
        for name in names {
            let first = String(name.prefix { $0 != "." })
            if isTag(first), !found.contains(first) { found.append(first) }
        }
        return found
    }

    /// Two ASCII capitals, then two small ASCII letters.
    static func isTag(_ word: String) -> Bool {
        let scalars = Array(word.unicodeScalars)
        guard scalars.count == 4 else { return false }
        return scalars[0...1].allSatisfy { ("A"..."Z").contains($0) } && scalars[2...3].allSatisfy { ("a"..."z").contains($0) }
    }

    /// The mask's tags when they name two languages or more, else Mals'.
    static func chosen(mask: [String]?, packs: [String]?) -> [String]? {
        if let mask, languages(of: mask).codes.count >= 2 { return mask }
        if let packs, !packs.isEmpty { return packs }
        return mask.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The tags a folder of the game's files (romfs/) lists.
    static func tags(inFolder tree: URL) -> [String]? {
        var mask: [String]?
        let file = maskPath.reduce(tree) { $0.appendingPathComponent($1) }
        if let size = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? NSNumber,
           size.intValue <= maskLimit, let data = try? Data(contentsOf: file) {
            mask = tags(inMask: String(decoding: data, as: UTF8.self))
        }
        let names = try? FileManager.default.contentsOfDirectory(atPath: tree.appendingPathComponent(packsFolder).path)
        return chosen(mask: mask, packs: names.map { tags(inPacks: Array($0.sorted().prefix(packsLimit))) })
    }

    /// The tags an image of the game's files (DMROMFS1) lists, read from
    /// its header and the few entries of its index on the way to the mask
    /// and to Mals; nil for a file that is no such image.
    static func tags(inImage url: URL) -> [String]? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let image = RomfsIndex(handle) else { return nil }
        var mask: [String]?
        if let system = image.child(named: maskPath[0], of: 0), let entry = image.child(named: maskPath[1], of: system),
           let data = image.contents(of: entry, limit: maskLimit) {
            mask = tags(inMask: String(decoding: data, as: UTF8.self))
        }
        var packs: [String]?
        if let folder = image.child(named: packsFolder, of: 0) {
            packs = tags(inPacks: image.childNames(of: folder, limit: packsLimit))
        }
        return chosen(mask: mask, packs: packs)
    }
}

/// The index of an image of a game's files, as nxnative's romfs_image.py
/// writes it (little-endian): a header of 32 bytes ("DMROMFS1", the index's
/// offset, its size, its number of entries), the files' data, then the
/// index, entries of 24 bytes (a, b, the name's offset in the names that
/// follow the entries, its length, its type: 0 a folder, whose children
/// are the b entries from a, sorted by name; 1 a file, of b bytes at a),
/// entry 0 the root. A Mac app's image may carry more after its index (its
/// shader libraries): only the index is read.
private struct RomfsIndex {
    struct Entry {
        let a: UInt64
        let b: UInt64
        let nameOffset: UInt64
        let nameLength: UInt64
        let type: UInt8
    }

    let handle: FileHandle
    let indexOffset: UInt64
    let indexSize: UInt64
    let count: UInt64

    init?(_ handle: FileHandle) {
        self.handle = handle
        guard let size = try? handle.seekToEnd(), size >= 32, (try? handle.seek(toOffset: 0)) != nil,
              let header = try? handle.read(upToCount: 32), header.count == 32,
              header.prefix(8) == Data("DMROMFS1".utf8) else { return nil }
        let offset = Self.number(header, at: 8, width: 8)
        let length = Self.number(header, at: 16, width: 8)
        let entries = Self.number(header, at: 24, width: 8)
        guard offset >= 32, offset <= size, length <= size - offset,
              entries >= 1, entries <= 0xFFFF_FFFF, entries <= length / 24 else { return nil }
        indexOffset = offset
        indexSize = length
        count = entries
    }

    static func number(_ data: Data, at offset: Int, width: Int) -> UInt64 {
        var value: UInt64 = 0
        for i in 0..<width {
            value |= UInt64(data[data.startIndex + offset + i]) << (8 * UInt64(i))
        }
        return value
    }

    func read(_ length: Int, at offset: UInt64) -> Data? {
        guard (try? handle.seek(toOffset: offset)) != nil,
              let data = try? handle.read(upToCount: length), data.count == length else { return nil }
        return data
    }

    func entry(_ index: UInt64) -> Entry? {
        guard index < count, let data = read(24, at: indexOffset + index * 24) else { return nil }
        return Entry(a: Self.number(data, at: 0, width: 8), b: Self.number(data, at: 8, width: 8),
                     nameOffset: Self.number(data, at: 16, width: 4), nameLength: Self.number(data, at: 20, width: 2),
                     type: data[data.startIndex + 22])
    }

    func name(of entry: Entry) -> [UInt8]? {
        let names = count * 24
        guard entry.nameOffset <= indexSize - names, entry.nameLength <= indexSize - names - entry.nameOffset else { return nil }
        guard entry.nameLength > 0 else { return [] }
        return read(Int(entry.nameLength), at: indexOffset + names + entry.nameOffset).map { [UInt8]($0) }
    }

    /// The entries of FOLDER's children, nil for an entry that is no folder.
    func children(of folder: UInt64) -> Range<UInt64>? {
        guard let entry = entry(folder), entry.type == 0, entry.a <= count, entry.b <= count - entry.a else { return nil }
        return entry.a..<(entry.a + entry.b)
    }

    /// FOLDER's child named NAME: a search among the children, which the
    /// image keeps sorted by name.
    func child(named name: String, of folder: UInt64) -> UInt64? {
        guard var range = children(of: folder) else { return nil }
        let wanted = Array(name.utf8)
        while !range.isEmpty {
            let middle = range.lowerBound + UInt64(range.count) / 2
            guard let entry = entry(middle), let found = self.name(of: entry) else { return nil }
            if found == wanted { return middle }
            if found.lexicographicallyPrecedes(wanted) {
                range = (middle + 1)..<range.upperBound
            } else {
                range = range.lowerBound..<middle
            }
        }
        return nil
    }

    /// The names of FOLDER's children, LIMIT at most.
    func childNames(of folder: UInt64, limit: Int) -> [String] {
        guard let range = children(of: folder) else { return [] }
        return range.prefix(limit).compactMap { index in
            entry(index).flatMap { name(of: $0) }.map { String(decoding: $0, as: UTF8.self) }
        }
    }

    /// The contents of the file at INDEX, LIMIT bytes at most; nil for a
    /// folder, or a file larger than that.
    func contents(of index: UInt64, limit: Int) -> Data? {
        guard let entry = entry(index), entry.type == 1, entry.b <= UInt64(limit),
              entry.a >= 32, entry.a <= indexOffset, entry.b <= indexOffset - entry.a else { return nil }
        return entry.b == 0 ? Data() : read(Int(entry.b), at: entry.a)
    }
}
