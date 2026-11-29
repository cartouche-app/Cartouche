//
//  CartoucheConsoleFiles.swift
//  Cartouche
//
//  The player's own console files, which nxnative's games read and Cartouche
//  never has: the Mii heads' model data and the Miis of the player's console.
//  Since nxnative's commit 51492a90 of 13 November 2026, a game reads them in
//  one folder, its DM_SYSTEM_DIR (nxnative's docs/playing.md, Miis and
//  console files; docs/reference/services.md, A console's own Mii database and
//  system data):
//
//  - sysdata/<system data ID>/: a system data archive's files, which the game
//    mounts in place of nxnative's stand-in. 0100000000000802, the Switch's
//    MiiModel, holds the heads of every Mii: Mario Kart 8 Deluxe builds them
//    from it, and without it Miis have no head. 0400000000000849 is the
//    Switch 2's, which a Switch 2 game reads instead (Nintendo Switch Sports
//    Resort).
//  - save/8000000000000030/MiiDatabase.dat: the Mii service's save, the
//    console's own Miis, listed before the six default ones. Only read.
//  - host/: what nxnative writes itself there, the Miis a game asked to make;
//    never Cartouche's.
//
//  Cartouche reads them once, from what the player copied from their own
//  console, a folder or a ZIP archive, laid out as nxnative says or as a
//  console's dumping tools leave them, and keeps them in a folder of its own,
//  laid out as nxnative reads it: on the iPhone, in Cartouche's Application
//  Support, and before each start in the game's own system folder, its data
//  folder's Documents/system, which nxnative's app reads on an iPhone
//  (place(from:into:)); on the Mac, in nxnative's folder of them,
//  ~/Library/Application Support/nxnative/system, which every game of the
//  Mac reads. They stay on the device: Cartouche sends them nowhere, and
//  never offers them (docs/decisions/001.md, 182.md).
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  console on the Mac shows the same page (CartoucheConsoleFilesView.swift).
//

import Foundation

/// One of the player's console files, as Cartouche keeps it.
public enum CartoucheConsolePart: Hashable, Comparable, Sendable {
    /// A system data archive's files, by its ID: sysdata/<id>/.
    case systemData(String)
    /// The Mii service's database: save/8000000000000030/MiiDatabase.dat.
    case miiDatabase

    /// Its path in the system folder.
    public var path: String {
        switch self {
        case .systemData(let id): return CartoucheConsoleFiles.sysdataFolder + "/" + id
        case .miiDatabase: return CartoucheConsoleFiles.databasePath
        }
    }

    /// What the reports' journal and the game measurements call it, never a
    /// file's name: the Mii heads of the Switch or of the Switch 2, another
    /// archive by its ID, or the Miis.
    public var note: String {
        switch self {
        case .systemData(CartoucheConsoleFiles.switchMiiModel): return "the Switch's Mii heads"
        case .systemData(CartoucheConsoleFiles.switch2MiiModel): return "the Switch 2's Mii heads"
        case .systemData(let id): return "system data " + id
        case .miiDatabase: return "the console's Miis"
        }
    }
}

/// What Cartouche keeps of the player's console files.
public struct CartoucheConsoleFilesKept: Equatable, Sendable {
    /// A system data archive kept, by its ID, with its files and their size.
    public struct Archive: Equatable, Sendable {
        public var id: String
        public var files: Int
        public var size: UInt64

        public init(id: String, files: Int, size: UInt64) {
            self.id = id
            self.files = files
            self.size = size
        }
    }

    /// The archives, in the order of their IDs.
    public var archives: [Archive]
    /// How many Miis the console's database holds, nil without it, or with
    /// one nxnative would refuse.
    public var miis: Int?

    public init(archives: [Archive] = [], miis: Int? = nil) {
        self.archives = archives
        self.miis = miis
    }

    public var isEmpty: Bool { archives.isEmpty && miis == nil }

    /// Whether the Mii heads of the Switch are there: the Switch's games
    /// draw them.
    public var hasSwitchHeads: Bool { archives.contains { $0.id == CartoucheConsoleFiles.switchMiiModel } }
    /// Whether those of the Switch 2 are there, which its own games read.
    public var hasSwitch2Heads: Bool { archives.contains { $0.id == CartoucheConsoleFiles.switch2MiiModel } }
    /// The archives that are neither: another system data the player copied.
    public var otherArchives: [Archive] {
        archives.filter { $0.id != CartoucheConsoleFiles.switchMiiModel && $0.id != CartoucheConsoleFiles.switch2MiiModel }
    }

    /// The parts kept, in their order.
    public var parts: [CartoucheConsolePart] {
        archives.map { .systemData($0.id) } + (miis == nil ? [] : [.miiDatabase])
    }
}

/// Why a console file the player picked does not come.
public enum CartoucheConsoleFilesProblem: Error, Hashable, Sendable {
    /// Nothing in it is a console file Cartouche knows.
    case nothing
    /// Only the console's own encrypted files (.nca): their files must be
    /// taken out of them first, as the console's tools do.
    case encrypted
    /// The Mii heads' archive of this ID lacks these files, or has them
    /// empty: a game would read them whole.
    case incomplete(String, [String])
    /// The heads of the Switch and of the Switch 2 in one folder: which of
    /// them the shapes beside them are cannot be told.
    case mixed
    /// The Mii database is not one nxnative reads.
    case database(CartoucheMiiDatabaseProblem)
    /// Several Mii databases, such as several copies of the same save: one
    /// must be picked.
    case severalDatabases
    /// A link, a path that would land outside, or too many entries.
    case unsafe(String)
}

/// Why nxnative would refuse a Mii database, as hle_mii.c checks it.
public enum CartoucheMiiDatabaseProblem: Error, Hashable, Sendable {
    /// Not 6,808 bytes, or not NFDB first.
    case notADatabase
    /// A version other than 1, or more than 100 Miis.
    case version
    /// Its CRC does not match its bytes: damaged.
    case damaged
}

/// What the player picked, read: the console files found in it, by their
/// paths there, and those that do not come.
public struct CartoucheConsoleFilesPlan: Equatable, Sendable {
    /// A system data archive found: its ID, its folder in what was picked
    /// ("" for what was picked itself), and its files, by their paths under
    /// that folder.
    public struct Archive: Equatable, Sendable {
        public var id: String
        public var root: String
        public var files: [String]
        public var size: UInt64

        public init(id: String, root: String, files: [String], size: UInt64) {
            self.id = id
            self.root = root
            self.files = files
            self.size = size
        }
    }

    public var archives: [Archive]
    /// The path of the Mii database in what was picked.
    public var database: String?
    /// What does not come.
    public var refused: [CartoucheConsoleFilesProblem]

    public init(archives: [Archive] = [], database: String? = nil, refused: [CartoucheConsoleFilesProblem] = []) {
        self.archives = archives
        self.database = database
        self.refused = refused
    }

    /// The parts that come, in their order.
    public var parts: [CartoucheConsolePart] {
        archives.map { .systemData($0.id) }.sorted() + (database == nil ? [] : [.miiDatabase])
    }

    /// The bytes the files that come take.
    public var size: UInt64 {
        archives.reduce(UInt64(0)) { $0 + $1.size } + (database == nil ? 0 : UInt64(CartoucheConsoleFiles.databaseSize))
    }
}

/// What came of an add: the parts that came, what Cartouche now keeps, and
/// what did not come.
public struct CartoucheConsoleFilesAdded: Equatable, Sendable {
    public var came: [CartoucheConsolePart]
    public var kept: CartoucheConsoleFilesKept
    public var refused: [CartoucheConsoleFilesProblem]
    /// How many Miis the database that came holds.
    public var miis: Int?
}

public enum CartoucheConsoleFiles {
    /// The Switch's Mii model archive, MiiModel: the heads of every Mii.
    public static let switchMiiModel = "0100000000000802"
    /// The Switch 2's.
    public static let switch2MiiModel = "0400000000000849"
    /// The files a game reads of each, whole (nxnative's
    /// docs/reference/services.md).
    public static let modelFiles: [String: [String]] = [
        switchMiiModel: ["NXTextureLowLinear.dat", "NXTextureLowSRGB.dat", "NXTextureMidLinear.dat", "NXTextureMidSRGB.dat",
                         "ShapeHigh.dat", "ShapeMid.dat"],
        switch2MiiModel: ["OunceTextureHighLinear.dat", "OunceTextureHighSRGB.dat", "OunceTextureLowLinear.dat",
                          "OunceTextureLowSRGB.dat", "OunceTextureMidLinear.dat", "OunceTextureMidSRGB.dat",
                          "ShapeHigh.dat", "ShapeMid.dat"],
    ]

    /// The system folder's parts, as nxnative reads them.
    public static let sysdataFolder = "sysdata"
    public static let databaseSave = "8000000000000030"
    public static let databaseName = "MiiDatabase.dat"
    public static let databasePath = "save/" + databaseSave + "/" + databaseName
    /// What nxnative writes there itself, which Cartouche never touches.
    public static let hostFolder = "host"
    /// The folder a game of the iPhone reads, in its Documents.
    public static let gameFolder = "system"
    /// Cartouche's own note in a system folder: when what it keeps last
    /// changed, and, in a game's, the parts it put there.
    static let markName = ".cartouche.json"

    /// The size of a Mii database, as hle_mii.c checks it.
    public static let databaseSize = 0x1a98
    /// The most Miis a database holds.
    static let databaseMost = 100
    /// The most entries read in what was picked.
    static let itemLimit = 200_000

    // MARK: The Mii database

    /// How many Miis DATA holds, a Mii database as nxnative reads it: 6,808
    /// bytes, NFDB first, version 1 at 0x1a94, the count at 0x1a95, and at
    /// 0x1a96 a big-endian CRC-16/CCITT (polynomial 0x1021, initial 0) of the
    /// bytes before it (hle_mii.c, mii_db_parse).
    public static func miis(inDatabase data: Data) -> Result<Int, CartoucheMiiDatabaseProblem> {
        let bytes = [UInt8](data)
        guard bytes.count == databaseSize, bytes.prefix(4).elementsEqual("NFDB".utf8) else { return .failure(.notADatabase) }
        guard bytes[0x1a94] == 1, Int(bytes[0x1a95]) <= databaseMost else { return .failure(.version) }
        guard crc16(bytes[0 ..< 0x1a96]) == UInt16(bytes[0x1a96]) << 8 | UInt16(bytes[0x1a97]) else { return .failure(.damaged) }
        return .success(Int(bytes[0x1a95]))
    }

    /// CRC-16/CCITT, polynomial 0x1021, initial 0, as hle_mii.c computes it.
    public static func crc16<C: Collection>(_ bytes: C) -> UInt16 where C.Element == UInt8 {
        var crc: UInt16 = 0
        for byte in bytes {
            crc ^= UInt16(byte) << 8
            for _ in 0 ..< 8 {
                crc = crc & 0x8000 != 0 ? (crc << 1) ^ 0x1021 : crc << 1
            }
        }
        return crc
    }

    // MARK: What the player picked

    /// A system data archive's ID in NAME, a folder's name: 16 hexadecimal
    /// digits, alone or among other words ("MiiModel [0100000000000802]"),
    /// of the system data the Switch numbers 0100000000000800 to …0FFF, and
    /// the Switch 2 0400000000000800 to …0FFF. Lowercase, as nxnative names
    /// the folder.
    static func archiveId(in name: String) -> String? {
        let hex = Set("0123456789abcdefABCDEF")
        let characters = Array(name)
        var index = 0
        var found: String?
        while index < characters.count {
            guard hex.contains(characters[index]) else {
                index += 1
                continue
            }
            var end = index
            while end < characters.count, hex.contains(characters[end]) { end += 1 }
            if end - index == 16 {
                let run = String(characters[index ..< end]).lowercased()
                if isSystemData(run) { found = run }
            }
            index = end
        }
        return found
    }

    static func isSystemData(_ id: String) -> Bool {
        guard id.count == 16, id.hasPrefix("0100000000000") || id.hasPrefix("0400000000000"),
              let digit = id.dropFirst(13).first, let value = Int(String(digit), radix: 16) else { return false }
        return value >= 8
    }

    /// What a Mac or a ZIP tool adds beside files, which no game reads.
    static func isJunk(_ parts: [Substring]) -> Bool {
        parts.contains { $0 == "__MACOSX" || $0.hasPrefix("._") || $0 == ".DS_Store" }
    }

    /// The files and folders in FOLDER, by their paths in it.
    public static func items(inFolder folder: URL) throws -> [CartoucheModItem] {
        guard let walker = FileManager.default.enumerator(atPath: folder.path) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: folder.path])
        }
        var items: [CartoucheModItem] = []
        while let path = walker.nextObject() as? String {
            let attributes = walker.fileAttributes ?? [:]
            let type = attributes[.type] as? FileAttributeType
            let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
            items.append(CartoucheModItem(path: path, size: size, isFolder: type == .typeDirectory,
                                          isLink: type == .typeSymbolicLink))
            guard items.count <= itemLimit else { throw CartoucheConsoleFilesProblem.unsafe(path) }
        }
        return items
    }

    /// The console files in ITEMS, what the player picked: each archive
    /// under a folder named by its ID (nxnative's sysdata/<id>/, or a
    /// dumping tool's folder, its romfs folder in it if it has one), the
    /// Mii heads' files where they lie loose, by their names, and the Mii
    /// database, by its name. Throws when nothing comes, with what tells
    /// most why.
    public static func plan(_ items: [CartoucheModItem]) throws -> CartoucheConsoleFilesPlan {
        var archives: [String: (root: String, files: [String: UInt64])] = [:]
        var loose: [String: [(name: String, size: UInt64)]] = [:]
        var databases: [String] = []
        var encrypted = false
        var refused: [CartoucheConsoleFilesProblem] = []
        for item in items {
            let parts = item.path.split(separator: "/", omittingEmptySubsequences: true)
            guard !item.path.hasPrefix("/"), !item.path.contains("\\"), !parts.isEmpty,
                  !parts.contains(where: { $0 == ".." || $0 == "." }) else { throw CartoucheConsoleFilesProblem.unsafe(item.path) }
            guard !isJunk(parts) else { continue }
            // A link may point anywhere.
            if item.isLink { throw CartoucheConsoleFilesProblem.unsafe(item.path) }
            guard !item.isFolder, let name = parts.last.map(String.init) else { continue }
            let folders = parts.dropLast().map(String.init)
            if name.lowercased().hasSuffix(".nca") {
                encrypted = true
                continue
            }
            // Under a folder named by an archive's ID, the innermost.
            if let at = folders.lastIndex(where: { archiveId(in: $0) != nil }), let id = archiveId(in: folders[at]) {
                var rootEnd = at + 1
                if rootEnd < folders.count, folders[rootEnd].lowercased() == "romfs" { rootEnd += 1 }
                let root = folders[..<rootEnd].joined(separator: "/")
                let inside = (folders[rootEnd...] + [name]).joined(separator: "/")
                var archive = archives[id] ?? (root, [:])
                // A second folder of the same archive: the first wins.
                guard archive.root == root else { continue }
                archive.files[inside] = item.size
                archives[id] = archive
                continue
            }
            if name.lowercased() == databaseName.lowercased() {
                // host/MiiDatabase.dat, in a system folder copied whole, is
                // nxnative's own file of the Miis a game made.
                if folders.last?.lowercased() != hostFolder { databases.append(item.path) }
                continue
            }
            if isModelFile(name) {
                loose[folders.joined(separator: "/"), default: []].append((name, item.size))
            }
        }
        // Loose heads: their folder's textures say whose.
        for (folder, files) in loose.sorted(by: { $0.key < $1.key }) {
            let names = files.map { $0.name.lowercased() }
            let switchOne = names.contains { $0.hasPrefix("nxtexture") }
            let switch2 = names.contains { $0.hasPrefix("ouncetexture") }
            guard switchOne != switch2 else {
                if switchOne { refused.append(.mixed) }
                continue
            }
            let id = switchOne ? switchMiiModel : switch2MiiModel
            guard archives[id] == nil else { continue }
            let wanted = Set(modelFiles[id]!.map { $0.lowercased() })
            archives[id] = (folder, Dictionary(files.filter { wanted.contains($0.name.lowercased()) }.map { ($0.name, $0.size) },
                                               uniquingKeysWith: { first, _ in first }))
        }
        var plan = CartoucheConsoleFilesPlan()
        for (id, archive) in archives.sorted(by: { $0.key < $1.key }) {
            if let required = modelFiles[id] {
                let present = Dictionary(archive.files.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
                let missing = required.filter { (present[$0.lowercased()] ?? 0) == 0 }
                guard missing.isEmpty else {
                    refused.append(.incomplete(id, missing))
                    continue
                }
            }
            guard !archive.files.isEmpty else { continue }
            let files = archive.files.keys.sorted()
            plan.archives.append(.init(id: id, root: archive.root, files: files,
                                       size: archive.files.values.reduce(UInt64(0), +)))
        }
        // Several copies of the database, as a save tool keeps one a day:
        // that under the Mii service's own save ID wins, if it alone is.
        let underItsSave = databases.filter { $0.split(separator: "/").contains { $0 == Substring(databaseSave) } }
        if databases.count == 1 {
            plan.database = databases[0]
        } else if underItsSave.count == 1 {
            plan.database = underItsSave[0]
        } else if databases.count > 1 {
            refused.append(.severalDatabases)
        }
        plan.refused = refused
        guard plan.archives.isEmpty, plan.database == nil else { return plan }
        if let first = refused.first { throw first }
        throw encrypted ? CartoucheConsoleFilesProblem.encrypted : CartoucheConsoleFilesProblem.nothing
    }

    /// Whether NAME is one of the Mii heads' files.
    static func isModelFile(_ name: String) -> Bool {
        let lower = name.lowercased()
        return modelFiles.values.contains { $0.contains { $0.lowercased() == lower } }
    }

    /// Reads URL, a folder or a ZIP archive the player picked, with access
    /// to it granted: the console files in it, and whether it is an archive.
    public static func read(_ url: URL) async throws -> (plan: CartoucheConsoleFilesPlan, isArchive: Bool) {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        if isFolder.boolValue {
            return (try plan(try items(inFolder: url)), false)
        }
        // A file alone: the database, or one of the heads' files, which
        // come with the folder they are in only.
        if url.lastPathComponent.lowercased() == databaseName.lowercased() {
            return (try plan([CartoucheModItem(path: url.lastPathComponent, size: 0)]), false)
        }
        let entries = try await CartoucheZip.entries(of: try CartoucheFileSource(url))
        guard entries.count <= itemLimit else { throw CartoucheConsoleFilesProblem.unsafe(url.lastPathComponent) }
        return (try plan(entries.map(CartoucheMods.item)), true)
    }

    /// Adds PLAN, read from URL, to STORE: unpacked first when URL is an
    /// archive; access to it granted.
    public static func add(_ plan: CartoucheConsoleFilesPlan, from url: URL, isArchive: Bool, to store: URL) async throws
        -> CartoucheConsoleFilesAdded {
        guard isArchive else {
            var isFolder: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            // A database picked alone is the file itself.
            return try add(plan, from: isFolder.boolValue ? url : url.deletingLastPathComponent(), to: store)
        }
        let source = try CartoucheFileSource(url)
        let entries = try await CartoucheZip.entries(of: source)
        let wanted = Set(plan.archives.flatMap { archive in archive.files.map { archive.root.isEmpty ? $0 : archive.root + "/" + $0 } }
                         + (plan.database.map { [$0] } ?? []))
        let taken = entries.filter { !$0.isDirectory && wanted.contains(normalized($0.name)) }
        try FileManager.default.createDirectory(at: store, withIntermediateDirectories: true)
        let unpacked = store.appendingPathComponent(".unpacking-" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: unpacked) }
        try await CartoucheZip.extract(source, entries: taken, into: unpacked)
        let names = Dictionary(taken.map { (normalized($0.name), $0.name) }, uniquingKeysWith: { first, _ in first })
        return try add(plan, to: store) { path, destination in
            try FileManager.default.moveItem(at: unpacked.appendingPathComponent(names[path] ?? path), to: destination)
        }
    }

    /// An archive entry's path as plan(_:) splits it.
    static func normalized(_ path: String) -> String {
        path.split(separator: "/", omittingEmptySubsequences: true).joined(separator: "/")
    }

    // MARK: What Cartouche keeps

    /// What FOLDER holds, a system folder as nxnative reads it: its
    /// archives, and the Miis of its database when nxnative would read it.
    public static func look(in folder: URL) -> CartoucheConsoleFilesKept {
        let fileManager = FileManager.default
        let sysdata = folder.appendingPathComponent(sysdataFolder, isDirectory: true)
        var kept = CartoucheConsoleFilesKept()
        for name in ((try? fileManager.contentsOfDirectory(atPath: sysdata.path)) ?? []).sorted() {
            // nxnative opens the folder its 16 digits name, in lowercase.
            guard name.count == 16, name == name.lowercased(), UInt64(name, radix: 16) != nil else { continue }
            let counted = count(sysdata.appendingPathComponent(name, isDirectory: true))
            guard counted.files > 0 else { continue }
            kept.archives.append(.init(id: name, files: counted.files, size: counted.size))
        }
        if let data = try? Data(contentsOf: folder.appendingPathComponent(databasePath)), case .success(let miis) = miis(inDatabase: data) {
            kept.miis = miis
        }
        return kept
    }

    /// The files under FOLDER, and their size.
    static func count(_ folder: URL) -> (files: Int, size: UInt64) {
        guard let walker = FileManager.default.enumerator(atPath: folder.path) else { return (0, 0) }
        var files = 0
        var size: UInt64 = 0
        while walker.nextObject() is String {
            let attributes = walker.fileAttributes ?? [:]
            guard attributes[.type] as? FileAttributeType == .typeRegular else { continue }
            files += 1
            size += (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        }
        return (files, size)
    }

    /// Adds PLAN, of the folder PICKED, to the system folder STORE, with
    /// access to it granted: each part that came takes the place of the
    /// same part there, the others stay. Its files are copied beside the
    /// store first, then moved in at once: an add cut short leaves no half
    /// an archive. A database nxnative would refuse does not come.
    public static func add(_ plan: CartoucheConsoleFilesPlan, from picked: URL, to store: URL) throws -> CartoucheConsoleFilesAdded {
        try add(plan, to: store) { path, destination in
            try FileManager.default.copyItem(at: path.isEmpty ? picked : picked.appendingPathComponent(path), to: destination)
        }
    }

    /// Adds PLAN to STORE, BRING putting the file or the folder of a path
    /// in what was picked at a place of the store's staging folder.
    static func add(_ plan: CartoucheConsoleFilesPlan, to store: URL,
                    bring: (_ path: String, _ destination: URL) throws -> Void) throws -> CartoucheConsoleFilesAdded {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: store, withIntermediateDirectories: true)
        let staging = store.appendingPathComponent(".adding-" + UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: staging) }
        var came: [(CartoucheConsolePart, URL)] = []
        var refused = plan.refused
        var databaseMiis: Int?
        for archive in plan.archives {
            try Task.checkCancellation()
            let made = staging.appendingPathComponent(sysdataFolder + "/" + archive.id, isDirectory: true)
            for file in archive.files {
                let destination = made.appendingPathComponent(file)
                try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try bring(archive.root.isEmpty ? file : archive.root + "/" + file, destination)
            }
            // The Mii heads under the names the game opens, whatever the
            // letter case they came in.
            if let names = modelFiles[archive.id] {
                for name in names {
                    guard let found = archive.files.first(where: { $0.lowercased() == name.lowercased() }), found != name else { continue }
                    let temporary = made.appendingPathComponent(".renaming-" + name)
                    try fileManager.moveItem(at: made.appendingPathComponent(found), to: temporary)
                    try fileManager.moveItem(at: temporary, to: made.appendingPathComponent(name))
                }
            }
            came.append((.systemData(archive.id), made))
        }
        if let database = plan.database {
            let made = staging.appendingPathComponent(databasePath)
            try fileManager.createDirectory(at: made.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bring(database, made)
            switch miis(inDatabase: (try? Data(contentsOf: made)) ?? Data()) {
            case .success(let count):
                databaseMiis = count
                came.append((.miiDatabase, made))
            case .failure(let problem):
                refused.append(.database(problem))
            }
        }
        guard !came.isEmpty else { throw refused.first ?? CartoucheConsoleFilesProblem.nothing }
        for (part, made) in came {
            let destination = store.appendingPathComponent(part.path)
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: made, to: destination)
        }
        try mark(store)
        return CartoucheConsoleFilesAdded(came: came.map(\.0), kept: look(in: store), refused: refused, miis: databaseMiis)
    }

    /// Takes every console file out of STORE: its archives and its Mii
    /// database. What nxnative wrote there itself stays.
    public static func remove(from store: URL) throws {
        let fileManager = FileManager.default
        for path in [sysdataFolder, databasePath] {
            let url = store.appendingPathComponent(path)
            if fileManager.fileExists(atPath: url.path) {
                try fileManager.removeItem(at: url)
            }
        }
        for folder in ["save/" + databaseSave, "save"] {
            let url = store.appendingPathComponent(folder, isDirectory: true)
            if ((try? fileManager.contentsOfDirectory(atPath: url.path)) ?? ["?"]).isEmpty {
                try? fileManager.removeItem(at: url)
            }
        }
        if fileManager.fileExists(atPath: store.path) {
            try mark(store)
        }
    }

    // MARK: In each game

    /// Cartouche's note in a system folder.
    private struct Mark: Codable, Equatable {
        var schema = 1
        /// Changes with every add or removal in the store.
        var stamp: String
        /// In a game's folder, the parts Cartouche put there.
        var parts: [String]?
    }

    private static func mark(_ store: URL) throws {
        let data = try JSONEncoder().encode(Mark(stamp: UUID().uuidString))
        try data.write(to: store.appendingPathComponent(markName), options: .atomic)
    }

    private static func readMark(_ folder: URL) -> Mark? {
        (try? Data(contentsOf: folder.appendingPathComponent(markName))).flatMap { try? JSONDecoder().decode(Mark.self, from: $0) }
    }

    /// What place(from:into:) did.
    public enum Placed: Equatable, Sendable {
        /// The game's folder had what the store has already.
        case unchanged
        /// These parts are in the game's folder now, none when the store
        /// has none any more.
        case placed([CartoucheConsolePart])
    }

    /// Whether FOLDER holds the parts of KEPT whole: each archive's files
    /// and their size, and the database.
    static func holds(_ folder: URL, _ kept: CartoucheConsoleFilesKept) -> Bool {
        kept.archives.allSatisfy { archive in
            let counted = count(folder.appendingPathComponent(CartoucheConsolePart.systemData(archive.id).path, isDirectory: true))
            return counted.files == archive.files && counted.size == archive.size
        } && (kept.miis == nil || FileManager.default.fileExists(atPath: folder.appendingPathComponent(databasePath).path))
    }

    /// Before a start on the iPhone: what STORE keeps, in the game's own
    /// system folder, GAMEFOLDER (its Documents/system), which its app
    /// reads. Copied whole when the store changed since the last start, as
    /// its stamp says, or when a part there is not whole: on an iPhone's
    /// disk, a copy shares the original's blocks. The parts Cartouche put
    /// there before and no longer keeps go; what the game wrote itself
    /// (host/) stays, and so does a part the store does not have that the
    /// player put there by hand.
    @discardableResult
    public static func place(from store: URL, into gameFolder: URL) throws -> Placed {
        let fileManager = FileManager.default
        let kept = look(in: store)
        let stamp = readMark(store)?.stamp
        let before = readMark(gameFolder)
        if kept.isEmpty, before == nil { return .unchanged }
        let wanted = kept.parts.map(\.path)
        if let before, before.stamp == stamp, before.parts == wanted, holds(gameFolder, kept) {
            return .unchanged
        }
        for path in Set((before?.parts ?? []) + wanted) {
            let url = gameFolder.appendingPathComponent(path)
            if fileManager.fileExists(atPath: url.path) {
                try fileManager.removeItem(at: url)
            }
        }
        guard !kept.isEmpty else {
            try? fileManager.removeItem(at: gameFolder.appendingPathComponent(markName))
            return .placed([])
        }
        for path in wanted {
            let destination = gameFolder.appendingPathComponent(path)
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fileManager.copyItem(at: store.appendingPathComponent(path), to: destination)
        }
        let data = try JSONEncoder().encode(Mark(stamp: stamp ?? "", parts: wanted))
        try data.write(to: gameFolder.appendingPathComponent(markName), options: .atomic)
        return .placed(kept.parts)
    }
}
