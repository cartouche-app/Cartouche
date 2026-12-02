//
//  CartoucheKits.swift
//  Cartouche
//
//  What follows a game to the player's other devices beside its saves,
//  through their saves folder: its mods (CartoucheMods), with their order
//  and which are on, and its cheats (CartoucheCheats), with their ticks.
//  Each is a kit: a folder of the game's, mods/ or cheats/, where the game
//  keeps its saves (its data folder's Documents on an iPhone, its folder of
//  nxnative's on a Mac), kept in step with a folder of the same name in the
//  game's folder of copies, "<game> [<title ID>]/mods" and ".../cheats",
//  each time its saves are (CartoucheStorageSaves, MacSaves): when the game
//  is installed and before it starts, its newest things come; after a game,
//  and after a change on its sheet, what changed here goes.
//
//  A kit's entries are what its folder holds: a mod's folder, which goes as
//  one ZIP of its files, "<mod>.zip", and the mods' list, mods.json; each
//  cheat file and the ticks beside it, as they are. kit.json, in the folder
//  there, names each entry with what it holds (a SHA-256 of a file's bytes,
//  of a folder's files' paths and sizes), its size, when it last changed
//  and its file there. .kit-base.json, in the folder here, hidden, keeps
//  what each entry held when both sides last had the same, for each saves
//  folder, as a game's saves keep their base (CartoucheSaveSync):
//
//  - an entry that changed on one side only, since then, goes to the other:
//    added, changed or deleted;
//  - one that changed on both, the newest wins; one deleted on one side and
//    changed on the other comes back;
//  - with no base, as on a device that never synced the game with this
//    folder, or once kit.json is gone, nothing is deleted: each side takes
//    what the other has that it lacks, and the newest wins where both have
//    one of the same name.
//
//  Entries go whenever the saves do; they come only when the saves may
//  (FETCHING), and only while the game does not run (QUIET): a mod's files
//  never change under a game. A mod comes whole, into a hidden folder
//  beside the others, then takes its place at once; one this device has no
//  room for stays there, and comes once there is. A mod that changes the
//  game's code comes as any other: an iPhone keeps refusing to turn it on
//  (CartoucheMods.problem), and its switch stays as the Mac set it. What
//  nxnative wrote of its code for a Mac, exefs/nxnative/, never goes, and
//  counts for nothing in what the mod holds: each Mac prepares it for its
//  own build of the game (CartoucheModCode).
//
//  An amiibo chosen for a game can follow it the same way, as a kit of its
//  own (CartoucheAmiibo).
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  iPhone takes it through its connections (CartoucheStorageSaves), the
//  Mac through its saves folder (BuilderKit, MacSaves.swift) or the
//  iPhone's connections (the console, ConsoleConnectionSaves.swift).
//

import CryptoKit
import Foundation

/// A kind of a game's things that follow it to the player's other devices.
public enum CartoucheKit: String, CaseIterable, Codable, Sendable {
    case mods
    case cheats

    /// Its folder: in the game's Documents here, in the game's folder of
    /// copies there.
    public var folderName: String { rawValue }

    /// Whether its entries may be folders, each going as one ZIP: a mod.
    var takesFolders: Bool { self == .mods }

    /// The largest file of its own it takes.
    var largestFile: Int { 4 << 20 }

    /// Whether NAME, a file in its folder here, is one of its entries.
    func takesFile(_ name: String) -> Bool {
        switch self {
        case .mods:
            // The list; a file left beside the mods is no mod.
            return name == "mods.json"
        case .cheats:
            // The cheat files, their ticks, and what nxnative keeps beside
            // them on a Mac.
            return true
        }
    }
}

/// An entry of a kit: a file, or a folder of files.
public struct CartoucheKitEntry: Codable, Hashable, Sendable {
    /// What it holds: the SHA-256 of a file's bytes, or of a folder's
    /// files' paths and sizes.
    public var hash: String
    public var size: UInt64
    public var isFolder: Bool
    /// When it last changed, on the device that has it.
    public var changed: Date
    /// Its file in the kit's folder there; nil here.
    public var file: String?

    public init(hash: String, size: UInt64, isFolder: Bool, changed: Date, file: String? = nil) {
        self.hash = hash
        self.size = size
        self.isFolder = isFolder
        self.changed = changed
        self.file = file
    }
}

/// What a sync of a kit does with one of its entries.
public enum CartoucheKitStep: Hashable, Sendable {
    /// The same on both sides.
    case same(String)
    /// Goes there.
    case send(String)
    /// Deleted here: deleted there.
    case drop(String)
    /// Comes here.
    case fetch(String)
    /// Deleted there: deleted here.
    case remove(String)
    /// Changed there, while the sync may not bring it: it waits.
    case wait(String)

    var name: String {
        switch self {
        case .same(let name), .send(let name), .drop(let name), .fetch(let name), .remove(let name), .wait(let name): return name
        }
    }
}

/// What a sync of a game's kits moved.
public struct CartoucheKitsMoved: Equatable, Sendable {
    /// Entries that went, and that were deleted there.
    public var sent = 0
    public var dropped = 0
    /// Entries that came, and that were deleted here.
    public var fetched = 0
    public var removed = 0
    /// Entries that could not come, for want of room here.
    public var noRoom = 0
    /// Why a kit did not go through, if one did not.
    public var failure: String?

    public init() {}

    public var moved: Bool { sent + dropped + fetched + removed > 0 }

    mutating func add(_ other: CartoucheKitsMoved) {
        sent += other.sent
        dropped += other.dropped
        fetched += other.fetched
        removed += other.removed
        noRoom += other.noRoom
        failure = failure ?? other.failure
    }
}

/// A kit's folder in the player's saves folder, on a server or on a disk.
public protocol CartoucheKitStore: AnyObject {
    /// The files in the folder, by name, and their sizes; nil when there is
    /// no folder.
    func files() async throws -> [String: UInt64]?
    /// Makes the folder, and the game's folder above it, if missing.
    func makeFolder() async throws
    /// The whole of a small file.
    func read(_ name: String, limit: Int) async throws -> Data
    /// A new file NAME, which takes the place of the one there only once
    /// finished.
    func create(_ name: String, size: UInt64?) async throws -> CartoucheKitUpload
    func open(_ name: String) async throws -> CartoucheByteSource
    func delete(_ name: String) async throws
}

/// A file being written to a kit's folder there.
public protocol CartoucheKitUpload: CartoucheByteSink {
    func finish() async throws
    func cancel() async
}

public enum CartoucheKits {
    /// The list of the entries there.
    static let listName = "kit.json"
    /// The bases here, hidden in the kit's folder.
    static let basesName = ".kit-base.json"
    /// The folder a mod comes into, hidden beside the others.
    static let comingPrefix = ".coming-"

    // MARK: The entries

    private struct Manifest: Codable {
        var schema = 1
        var entries: [String: CartoucheKitEntry]
    }

    private struct Bases: Codable {
        var schema = 1
        /// For each saves folder, as a base of saves names it, what each
        /// entry held when it was last the same on both sides.
        var places: [String: [String: String]]
    }

    public static func folder(of kit: CartoucheKit, in documents: URL) -> URL {
        documents.appendingPathComponent(kit.folderName, isDirectory: true)
    }

    /// Whether NAME is left out of a kit: hidden, or what a Mac or a ZIP
    /// tool adds beside files.
    static func isLeftOut(_ name: Substring) -> Bool {
        name.hasPrefix(".") || name == "__MACOSX"
    }

    /// The entries of KIT in its FOLDER here, by name.
    static func entries(of kit: CartoucheKit, in folder: URL) -> [String: CartoucheKitEntry] {
        let fileManager = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        guard let items = try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: []) else {
            return [:]
        }
        var entries: [String: CartoucheKitEntry] = [:]
        for url in items {
            let name = url.lastPathComponent
            guard !isLeftOut(Substring(name)), let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isSymbolicLink != true else { continue }
            if values.isDirectory == true {
                guard kit.takesFolders, let entry = folderEntry(url) else { continue }
                entries[name] = entry
            } else if values.isRegularFile == true, kit.takesFile(name), (values.fileSize ?? 0) <= kit.largestFile,
                      let data = try? Data(contentsOf: url) {
                entries[name] = CartoucheKitEntry(hash: hash(data), size: UInt64(data.count), isFolder: false,
                                                  changed: values.contentModificationDate ?? Date(timeIntervalSince1970: 0))
            }
        }
        return entries
    }

    /// The files of the folder at URL, by their paths in it, without
    /// links, hidden files and what a Mac adds; with their sizes.
    static func files(in url: URL) -> [(path: String, url: URL, size: UInt64, changed: Date?)] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys, options: []) else { return [] }
        let base = url.standardizedFileURL.path
        var found: [(path: String, url: URL, size: UInt64, changed: Date?)] = []
        for case let item as URL in walker {
            let full = item.standardizedFileURL.path
            guard full.hasPrefix(base + "/") else { continue }
            let path = String(full.dropFirst(base.count + 1))
            let parts = path.split(separator: "/")
            if parts.contains(where: isLeftOut) {
                if isLeftOut(parts.last ?? "") { walker.skipDescendants() }
                continue
            }
            // What nxnative wrote of a mod's code for this Mac.
            if isPreparedCode(parts) {
                if parts.count == 2 { walker.skipDescendants() }
                continue
            }
            guard let values = try? item.resourceValues(forKeys: Set(keys)), values.isSymbolicLink != true,
                  values.isRegularFile == true else { continue }
            found.append((path, item, UInt64(max(values.fileSize ?? 0, 0)), values.contentModificationDate))
        }
        return found.sorted { $0.path < $1.path }
    }

    /// Whether PARTS, a path in a mod's folder, is in what nxnative wrote
    /// there of the mod's code for a Mac's build of the game: exefs/nxnative/,
    /// or exefs/nxnative.tmp/ while it writes it (CartoucheModCode). Each Mac
    /// prepares its own, which never goes to the saves folder.
    static func isPreparedCode(_ parts: [Substring]) -> Bool {
        parts.count >= 2 && parts[0].lowercased() == "exefs"
            && (parts[1] == "nxnative" || parts[1] == "nxnative.tmp")
    }

    /// A folder's entry: its files' paths and sizes, and the newest of their
    /// dates; nil for a folder of no file.
    static func folderEntry(_ url: URL) -> CartoucheKitEntry? {
        let files = files(in: url)
        guard !files.isEmpty else { return nil }
        let lines = files.map { $0.path + "\t" + String($0.size) + "\n" }.joined()
        let changed = files.compactMap(\.changed).max() ?? Date(timeIntervalSince1970: 0)
        return CartoucheKitEntry(hash: hash(Data(lines.utf8)), size: files.reduce(0) { $0 + $1.size }, isFolder: true,
                                 changed: changed)
    }

    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: Which way

    /// What a sync does with each entry, by name: HERE, the entries here;
    /// THERE, those there; BASE, what each held when both sides last had the
    /// same. FETCHING lets what changed there come here.
    public static func plan(here: [String: CartoucheKitEntry], there: [String: CartoucheKitEntry], base: [String: String],
                            fetching: Bool) -> [CartoucheKitStep] {
        let names = Set(here.keys).union(there.keys).sorted()
        return names.map { name -> CartoucheKitStep in
            let mine = here[name]
            let theirs = there[name]
            let was = base[name]
            if let mine, let theirs, mine.hash == theirs.hash { return .same(name) }
            let changedHere = mine?.hash != was
            let changedThere = theirs?.hash != was
            let toHere: CartoucheKitStep = theirs == nil ? .remove(name) : .fetch(name)
            let toThere: CartoucheKitStep = mine == nil ? .drop(name) : .send(name)
            if changedHere && !changedThere { return toThere }
            if changedThere && !changedHere { return fetching ? toHere : .wait(name) }
            // Both changed: a deletion gives way to a change, else the
            // newest wins.
            guard let mine else { return fetching ? toHere : .wait(name) }
            guard let theirs else { return toThere }
            if mine.changed >= theirs.changed { return toThere }
            return fetching ? toHere : .wait(name)
        }
    }

    /// Whether KIT changed here, in DOCUMENTS, since it was last the same as
    /// in the saves folder of PLACE: after a game, its saves unchanged, it
    /// still goes.
    public static func changedHere(_ kit: CartoucheKit, in documents: URL, place: String) -> Bool {
        let folder = folder(of: kit, in: documents)
        let here = entries(of: kit, in: folder)
        let base = bases(in: folder).places[place] ?? [:]
        return here.mapValues(\.hash) != base
    }

    /// Whether any of the game's kits changed here since it was last the
    /// same as in the saves folder of PLACE.
    public static func anyChangedHere(in documents: URL, place: String) -> Bool {
        CartoucheKit.allCases.contains { changedHere($0, in: documents, place: place) }
    }

    private static func bases(in folder: URL) -> Bases {
        (try? Data(contentsOf: folder.appendingPathComponent(basesName)))
            .flatMap { try? JSONDecoder.cartoucheKits.decode(Bases.self, from: $0) } ?? Bases(places: [:])
    }

    // MARK: Keeping them in step

    /// Keeps the game's KITS in DOCUMENTS in step with their folders there,
    /// STORE giving each, for the saves folder of PLACE, one after another:
    /// one that fails leaves the others to go, and says why. FETCHING lets
    /// what changed there come, while the game is QUIET; PROGRESS hears the
    /// bytes that came and those to come.
    public static func keep(_ kits: [CartoucheKit] = CartoucheKit.allCases, in documents: URL, place: String, fetching: Bool,
                            quiet: () -> Bool, progress: ((UInt64, UInt64) -> Void)? = nil,
                            store: (CartoucheKit) -> CartoucheKitStore) async -> CartoucheKitsMoved {
        var moved = CartoucheKitsMoved()
        for kit in kits {
            do {
                moved.add(try await keep(kit, in: documents, there: store(kit), place: place, fetching: fetching, quiet: quiet,
                                         progress: progress))
            } catch {
                moved.failure = moved.failure ?? kit.rawValue + ": " + error.localizedDescription
            }
        }
        return moved
    }

    /// Keeps KIT in DOCUMENTS in step with its folder THERE, for the saves
    /// folder of PLACE.
    public static func keep(_ kit: CartoucheKit, in documents: URL, there store: CartoucheKitStore, place: String,
                            fetching: Bool, quiet: () -> Bool, progress: ((UInt64, UInt64) -> Void)? = nil) async throws
        -> CartoucheKitsMoved {
        let fileManager = FileManager.default
        let folder = folder(of: kit, in: documents)
        let here = entries(of: kit, in: folder)
        let listed = try await store.files()
        // Without a list there, nothing there is known to be deleted.
        var manifest: Manifest?
        if let listed, listed[listName] != nil {
            let data = try await store.read(listName, limit: 16 << 20)
            manifest = try JSONDecoder.cartoucheKits.decode(Manifest.self, from: data)
        }
        guard !here.isEmpty || manifest.map({ !$0.entries.isEmpty }) == true else { return CartoucheKitsMoved() }
        var bases = bases(in: folder)
        var base = manifest == nil ? [:] : bases.places[place] ?? [:]
        var there = manifest?.entries ?? [:]
        // An entry whose file is gone from there is as if never sent, and
        // goes again.
        for (name, entry) in there where entry.file.map({ listed?[$0] == nil }) ?? true {
            there[name] = nil
            base[name] = nil
        }
        let steps = plan(here: here, there: there, base: base, fetching: fetching)
        var moved = CartoucheKitsMoved()
        var newBase: [String: String] = [:]
        var list = there
        var stale: [String] = []
        var taken = Set((listed ?? [:]).keys).union(there.values.compactMap(\.file))
        var hasFolder = listed != nil

        // What goes, then the list there that names it.
        for step in steps {
            switch step {
            case .send(let name):
                guard let entry = here[name] else { continue }
                if !hasFolder {
                    try await store.makeFolder()
                    hasFolder = true
                }
                let old = there[name]?.file
                let file = old.flatMap { Self.fits($0, name: name, isFolder: entry.isFolder) ? $0 : nil }
                    ?? fileName(for: name, isFolder: entry.isFolder, taken: taken)
                taken.insert(file)
                try await send(folder.appendingPathComponent(name, isDirectory: entry.isFolder), isFolder: entry.isFolder,
                               as: file, to: store)
                var sent = entry
                sent.file = file
                list[name] = sent
                newBase[name] = entry.hash
                if let old, old != file { stale.append(old) }
                moved.sent += 1
            case .drop(let name):
                if let file = list[name]?.file { stale.append(file) }
                list[name] = nil
                moved.dropped += 1
            case .same(let name):
                newBase[name] = here[name]?.hash
            case .fetch, .remove, .wait:
                if let was = base[step.name] { newBase[step.name] = was }
            }
        }
        if moved.sent + moved.dropped > 0 {
            let data = try JSONEncoder.cartoucheKits.encode(Manifest(entries: list))
            let upload = try await store.create(listName, size: UInt64(data.count))
            do {
                try await upload.write(data)
                try await upload.finish()
            } catch {
                await upload.cancel()
                throw error
            }
            for file in stale where !list.values.contains(where: { $0.file == file }) {
                try? await store.delete(file)
            }
        }

        // What comes, while the game does not run.
        let coming = steps.compactMap { step -> CartoucheKitEntry? in
            if case .fetch(let name) = step { return there[name] }
            return nil
        }
        let total = coming.reduce(UInt64(0)) { $0 + $1.size }
        var done: UInt64 = 0
        if !coming.isEmpty { progress?(0, total) }
        for step in steps {
            switch step {
            case .fetch(let name):
                guard let entry = there[name], let file = entry.file, quiet() else { continue }
                try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
                #if os(iOS)
                // Gigabytes, which the player has elsewhere: out of iCloud,
                // as the games are (CartoucheBackup).
                CartoucheBackup.leaveOut([folder])
                #endif
                let target = folder.appendingPathComponent(name, isDirectory: entry.isFolder)
                if entry.isFolder {
                    // Room for it, beside what it replaces.
                    if let free = CartoucheFreeSpace.forImportantUsage(at: folder), free >= 0,
                       UInt64(free) < entry.size + (64 << 20) {
                        moved.noRoom += 1
                        continue
                    }
                    let before = done
                    guard try await fetchFolder(file, from: store, to: target, quiet: quiet, read: { read in
                        progress?(before + min(read, entry.size), total)
                    }) else { continue }
                } else {
                    let data = try await store.read(file, limit: kit.largestFile)
                    guard quiet() else { continue }
                    try data.write(to: target, options: .atomic)
                }
                done += entry.size
                progress?(done, total)
                newBase[name] = entry.hash
                moved.fetched += 1
            case .remove(let name):
                guard quiet() else { continue }
                let target = folder.appendingPathComponent(name)
                if fileManager.fileExists(atPath: target.path) { try fileManager.removeItem(at: target) }
                newBase[name] = nil
                moved.removed += 1
            default:
                continue
            }
        }

        // What is now the same on both sides.
        guard fileManager.fileExists(atPath: folder.path) else { return moved }
        bases.places[place] = newBase
        let data = try JSONEncoder.cartoucheKits.encode(bases)
        try data.write(to: folder.appendingPathComponent(basesName), options: .atomic)
        return moved
    }

    /// Whether FILE, an entry's file there, is still its own for NAME.
    private static func fits(_ file: String, name: String, isFolder: Bool) -> Bool {
        file.hasSuffix(".zip") == isFolder
    }

    /// The file there of the entry NAME, among TAKEN: its name, without
    /// what a server's file name cannot hold; ".zip" after a folder's; " 2",
    /// " 3"… before it when taken, in any letter case.
    static func fileName(for name: String, isFolder: Bool, taken: Set<String>) -> String {
        let refused = CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters)
        var cleaned = String(name.unicodeScalars.map { refused.contains($0) ? " " : Character($0) })
            .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        cleaned = String(cleaned.prefix(120))
        if cleaned.isEmpty { cleaned = isFolder ? "Mod" : "File" }
        let used = Set(taken.map { $0.lowercased() } + [listName])
        let ending = isFolder ? ".zip" : ""
        var candidate = cleaned + ending
        var number = 2
        while used.contains(candidate.lowercased()) || (!isFolder && candidate.lowercased().hasSuffix(".zip")) {
            candidate = cleaned + " " + String(number) + ending
            number += 1
        }
        return candidate
    }

    /// Sends the entry at URL, a file as it is, a folder as a ZIP of its
    /// files, as FILE there.
    private static func send(_ url: URL, isFolder: Bool, as file: String, to store: CartoucheKitStore) async throws {
        if !isFolder {
            let data = try Data(contentsOf: url)
            let upload = try await store.create(file, size: UInt64(data.count))
            do {
                try await upload.write(data)
                try await upload.finish()
            } catch {
                await upload.cancel()
                throw error
            }
            return
        }
        let upload = try await store.create(file, size: nil)
        do {
            let writer = CartoucheZipWriter(sink: upload)
            for found in files(in: url) {
                try await writer.addFile(found.path, from: found.url, date: found.changed ?? Date())
            }
            try await writer.finish()
            try await upload.finish()
        } catch {
            await upload.cancel()
            throw error
        }
    }

    /// Brings the folder in the ZIP FILE there to TARGET: unpacked beside
    /// it first, hidden, then in its place at once, while the game is
    /// QUIET: whether it came. READ hears the bytes read.
    private static func fetchFolder(_ file: String, from store: CartoucheKitStore, to target: URL, quiet: () -> Bool,
                                    read: @escaping (UInt64) -> Void) async throws -> Bool {
        let fileManager = FileManager.default
        let parent = target.deletingLastPathComponent()
        let coming = parent.appendingPathComponent(comingPrefix + UUID().uuidString, isDirectory: true)
        defer { try? fileManager.removeItem(at: coming) }
        let source = CartoucheCountingSource(try await store.open(file), read: read)
        let entries = try await CartoucheZip.entries(of: source)
        for entry in entries where entry.isSymlink || CartoucheZip.safePath(entry.name) == nil {
            throw CartoucheZipError("\(entry.name) would land outside the mod")
        }
        try await CartoucheZip.extract(source, entries: entries.filter { !$0.isDirectory }, into: coming)
        guard quiet() else { return false }
        let aside = parent.appendingPathComponent(comingPrefix + UUID().uuidString, isDirectory: true)
        if fileManager.fileExists(atPath: target.path) {
            try fileManager.moveItem(at: target, to: aside)
        }
        try fileManager.moveItem(at: coming, to: target)
        try? fileManager.removeItem(at: aside)
        return true
    }
}

/// A file read from the saves folder that says how much of it was read.
private final class CartoucheCountingSource: CartoucheByteSource {
    private let source: CartoucheByteSource
    private let heard: (UInt64) -> Void
    private var furthest: UInt64 = 0

    init(_ source: CartoucheByteSource, read heard: @escaping (UInt64) -> Void) {
        self.source = source
        self.heard = heard
    }

    var size: UInt64 { source.size }

    func read(at offset: UInt64, count: Int) async throws -> Data {
        let data = try await source.read(at: offset, count: count)
        let end = offset + UInt64(data.count)
        if end > furthest {
            furthest = end
            heard(furthest)
        }
        return data
    }
}

/// A kit's folder in a saves folder on this device's disks: a Mac's, or a
/// NAS's share mounted there.
public final class CartoucheKitFolder: CartoucheKitStore {
    public let url: URL

    public init(_ url: URL) {
        self.url = url
    }

    public func files() async throws -> [String: UInt64]? {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        var files: [String: UInt64] = [:]
        for item in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: []) {
            let name = item.lastPathComponent
            guard !name.hasPrefix("."), let values = try? item.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else { continue }
            files[name] = UInt64(max(values.fileSize ?? 0, 0))
        }
        return files
    }

    public func makeFolder() async throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    public func read(_ name: String, limit: Int) async throws -> Data {
        let file = url.appendingPathComponent(name)
        let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? 0
        guard size <= limit else { throw CartoucheZipError("\(name) is too large") }
        return try Data(contentsOf: file)
    }

    public func create(_ name: String, size: UInt64?) async throws -> CartoucheKitUpload {
        try CartoucheKitFolderUpload(url.appendingPathComponent(name))
    }

    public func open(_ name: String) async throws -> CartoucheByteSource {
        try CartoucheFileSource(url.appendingPathComponent(name))
    }

    public func delete(_ name: String) async throws {
        try FileManager.default.removeItem(at: url.appendingPathComponent(name))
    }
}

/// A file written beside its place, hidden, then put in it once finished.
private final class CartoucheKitFolderUpload: CartoucheKitUpload {
    private let target: URL
    private let partial: URL
    private let sink: CartoucheFileSink

    init(_ target: URL) throws {
        self.target = target
        partial = target.deletingLastPathComponent().appendingPathComponent("." + target.lastPathComponent + ".partial")
        try? FileManager.default.removeItem(at: partial)
        sink = try CartoucheFileSink(partial)
    }

    func write(_ data: Data) async throws {
        try await sink.write(data)
    }

    func finish() async throws {
        try sink.close()
        // In its place at once, the one it replaces with it.
        guard rename(partial.path, target.path) == 0 else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: target.path])
        }
    }

    func cancel() async {
        try? sink.close()
        try? FileManager.default.removeItem(at: partial)
    }
}

private extension JSONEncoder {
    static var cartoucheKits: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    static var cartoucheKits: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
