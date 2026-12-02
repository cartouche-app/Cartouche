//
//  CartoucheAmiibo.swift
//  Cartouche
//
//  The player's amiibo: the files they dumped from their own figures, a raw
//  copy of a figure's NFC tag (an NTAG215, a .bin of 520 to 572 bytes),
//  which nxnative's games read since its commit 5c8e97be of 30 November
//  2026 (its docs/development.md, Amiibo). DM_AMIIBO=<file> puts one on the
//  game's virtual reader as it starts, and the first time the game looks
//  for a figure, it finds it; the detection that found it ends with it, as
//  a figure lifted off, so one start serves one use. nxnative reads the
//  figure's model from the file, which unlocks what a game gives for it,
//  but not what the figure keeps encrypted, its owner, its nickname and the
//  game's own data on it: the game sees it new.
//
//  Cartouche keeps the player's amiibo once, for every game, in a folder of
//  its own (store, CartoucheAmiiboPlace); each game's sheet chooses one for
//  its starts, kept in the game's folder, where it keeps its saves
//  (amiibo/amiibo.json in its Documents on the iPhone, in its folder of
//  nxnative's on the Mac). Before each start, the chosen file is copied
//  beside the choice, where the game reads it, and the line of the game's
//  env.txt that names it is written again, with the path the game itself
//  sees (prepareStart); without a choice, the copy and the line go.
//
//  While the game runs, its console places one of the player's amiibo on
//  the game's reader again, or takes it off, as a game asks for a figure at
//  each use: through the file of commands nxnative reads every 100 ms while
//  a game runs (DM_CTL, its dm/host/hle_hid.c), whose "amiibo <file>" and
//  "amiibo-remove" do what the Mac window's Amiibo menu does (place, lift).
//  Each start of a player who keeps an amiibo names that file in the game's
//  env.txt, empty but for the game's amiibo folder as the game sees it.
//
//  The player's amiibo and each game's choice follow them to their other
//  iPhones, iPads and Macs through their saves folder (CartoucheKits): the
//  choice with the game's saves, its amiibo/amiibo.json in the game's
//  folder of copies; the amiibo in a folder of the player's beside the
//  games', "<saves folder>/Amiibo". The choice names the amiibo by its file
//  and by its bytes: a device that keeps it under another name, as two
//  amiibo of one name added on two devices are both kept, one renamed,
//  finds it all the same (chosenFigure).
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  console on the Mac shows the same page (CartoucheAmiiboView.swift), and
//  Cartouche Builder writes the line before it starts a game there
//  (BuilderKit, MacGames.swift).
//

import Foundation

/// One of the player's amiibo, as Cartouche keeps it.
public struct CartoucheAmiiboFigure: Hashable, Identifiable, Sendable {
    /// Its file in the store: its name, then .bin.
    public var file: String
    /// The name the player sees: that of the file they picked.
    public var name: String

    public var id: String { file }

    public init(file: String) {
        self.file = file
        self.name = (file as NSString).deletingPathExtension
    }
}

/// Why a file the player picked does not come.
public enum CartoucheAmiiboRefusal: Error, Hashable, Sendable {
    /// Not the size of an amiibo's dump: its size.
    case size(UInt64)
    /// The size of one, but not the start of an amiibo's tag.
    case notAmiibo
    /// A link, or a folder that holds too many files.
    case unsafe
    /// No .bin in the folder picked.
    case none
}

/// A file the player picked that did not come, and why.
public struct CartoucheAmiiboRefused: Hashable, Sendable {
    public var name: String
    public var refusal: CartoucheAmiiboRefusal
}

/// What came of what the player picked.
public struct CartoucheAmiiboAdded: Sendable {
    /// The amiibo kept now.
    public var added: [CartoucheAmiiboFigure] = []
    /// Those the player had added already, by their content.
    public var known: [CartoucheAmiiboFigure] = []
    public var refused: [CartoucheAmiiboRefused] = []
}

public enum CartoucheAmiibo {
    /// Where Cartouche keeps the player's amiibo, for every game: in its
    /// own Application Support, on the iPhone in its container, which a
    /// reset of Cartouche erases, on the Mac in the player's Library, beside
    /// its measurements (CartoucheTelemetry.file). The galleries' own
    /// folder for their made-up ones.
    nonisolated(unsafe) public static var store = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Cartouche/Amiibo", isDirectory: true)
    /// The folder of the game's amiibo, in its Documents: the choice, and
    /// the copy of the chosen file the game reads.
    public static let folderName = "amiibo"
    /// The game's choice, in that folder.
    static let choiceName = "amiibo.json"
    /// The file the console writes to while the game runs, in that folder,
    /// which nxnative reads every 100 ms (readerName's line, DM_CTL).
    static let readerName = "reader.txt"
    /// The first line of that file: the game's amiibo folder, as the game
    /// sees it, which the lines that follow name a file in.
    static let readerFolderMark = "# folder "
    /// An amiibo's file.
    public static let fileExtension = "bin"
    /// The sizes of an NTAG215's dump: 540 bytes, as most tools write it;
    /// 520 without the tag's last pages, 532 and 572 with a tool's own
    /// bytes after them (nxnative's docs/development.md).
    public static let sizes: ClosedRange<UInt64> = 520...572
    /// The most files read in a folder picked.
    static let itemLimit = 10_000
    /// The longest name kept, in characters.
    static let longestName = 80

    // MARK: A file

    /// What stops DATA as an amiibo's dump, as nxnative reads one
    /// (dm_amiibo_scan, hle_sdk16.c): its size, the tag's capability
    /// container at byte 12 (F1 10 FF EE), and byte 91, the end of the
    /// figure's model, always 02. Nil for a dump.
    public static func refusal(of data: Data) -> CartoucheAmiiboRefusal? {
        guard sizes.contains(UInt64(data.count)) else { return .size(UInt64(data.count)) }
        let bytes = [UInt8](data.prefix(0x60))
        guard bytes[0x0C] == 0xF1, bytes[0x0D] == 0x10, bytes[0x0E] == 0xFF, bytes[0x0F] == 0xEE, bytes[0x5B] == 0x02 else {
            return .notAmiibo
        }
        return nil
    }

    /// The name a figure is kept under, from that of the file picked: what
    /// a path cannot hold and what hides a file left out, at most
    /// longestName characters, "Amiibo" when nothing is left.
    static func name(from fileName: String) -> String {
        var base = fileName
        if base.lowercased().hasSuffix("." + fileExtension) {
            base = String(base.dropLast(fileExtension.count + 1))
        }
        let cleaned = String(base.unicodeScalars.map { scalar -> Character in
            scalar == "/" || scalar == ":" || scalar == "\\" || CharacterSet.controlCharacters.contains(scalar) ? "-" : Character(scalar)
        })
        var name = cleaned.trimmingCharacters(in: .whitespaces)
        while name.hasPrefix(".") { name.removeFirst() }
        name = String(name.prefix(longestName)).trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Amiibo" : name
    }

    // MARK: The player's amiibo

    /// The amiibo kept in STORE, in the order of their names.
    public static func load(store: URL) -> [CartoucheAmiiboFigure] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: store.path)) ?? []
        return names.filter { !$0.hasPrefix(".") && ($0 as NSString).pathExtension == fileExtension }
            .map(CartoucheAmiiboFigure.init(file:))
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Keeps the amiibo in URLS, files or folders the player picked, in
    /// STORE: each dump under the name of its file, another number after it
    /// when a different one has it; one the store holds already, by its
    /// bytes, stays as it was. In a folder, its .bin files, those in its
    /// folders too; what is not one stays out unsaid.
    public static func add(_ urls: [URL], to store: URL) throws -> CartoucheAmiiboAdded {
        var outcome = CartoucheAmiiboAdded()
        let figures = load(store: store)
        var kept: [Data: CartoucheAmiiboFigure] = [:]
        for figure in figures {
            if let data = try? Data(contentsOf: store.appendingPathComponent(figure.file)) { kept[data] = figure }
        }
        var taken = Set(figures.map { $0.name.lowercased() })
        for url in urls {
            let files: [URL]
            do {
                files = try dumps(in: url)
            } catch let refusal as CartoucheAmiiboRefusal {
                outcome.refused.append(CartoucheAmiiboRefused(name: url.lastPathComponent, refusal: refusal))
                continue
            }
            for file in files {
                let data: Data
                switch read(file) {
                case .failure(let refusal):
                    outcome.refused.append(CartoucheAmiiboRefused(name: file.lastPathComponent, refusal: refusal))
                    continue
                case .success(let read):
                    data = read
                }
                if let known = kept[data] {
                    if !outcome.added.contains(known), !outcome.known.contains(known) { outcome.known.append(known) }
                    continue
                }
                let base = name(from: file.lastPathComponent)
                var name = base
                var number = 2
                while taken.contains(name.lowercased()) {
                    name = base + " " + String(number)
                    number += 1
                }
                let figure = CartoucheAmiiboFigure(file: name + "." + fileExtension)
                try FileManager.default.createDirectory(at: store, withIntermediateDirectories: true)
                try data.write(to: store.appendingPathComponent(figure.file), options: .atomic)
                taken.insert(name.lowercased())
                kept[data] = figure
                outcome.added.append(figure)
            }
        }
        return outcome
    }

    /// The files of URL to read: URL itself, a file; in a folder, its .bin
    /// files, in the order of their paths.
    static func dumps(in url: URL) throws -> [URL] {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        if values?.isSymbolicLink == true { throw CartoucheAmiiboRefusal.unsafe }
        guard values?.isDirectory == true else { return [url] }
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                                          options: [.skipsHiddenFiles]) else { return [] }
        var files: [URL] = []
        var seen = 0
        for case let file as URL in walker {
            seen += 1
            guard seen <= itemLimit else { throw CartoucheAmiiboRefusal.unsafe }
            guard file.pathExtension.lowercased() == fileExtension,
                  (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { continue }
            files.append(file)
        }
        guard !files.isEmpty else { throw CartoucheAmiiboRefusal.none }
        return files.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    /// The bytes of FILE, when it is an amiibo's dump: read only when its
    /// size is one's.
    static func read(_ file: URL) -> Result<Data, CartoucheAmiiboRefusal> {
        let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isSymbolicLinkKey])
        if values?.isSymbolicLink == true { return .failure(.unsafe) }
        let size = UInt64(max(values?.fileSize ?? 0, 0))
        guard sizes.contains(size) else { return .failure(.size(size)) }
        guard let data = try? Data(contentsOf: file) else { return .failure(.notAmiibo) }
        if let refusal = refusal(of: data) { return .failure(refusal) }
        return .success(data)
    }

    /// Takes FILE out of STORE: the games that chose it start without it.
    public static func remove(_ file: String, from store: URL) throws {
        let url = store.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    // MARK: A game's choice

    private struct Choice: Codable {
        var schema = 1
        var file: String
        /// The SHA-256 of the amiibo's bytes, as its kit names it
        /// (CartoucheKits.hash): the same amiibo under another name, on
        /// another device. Nil in a choice made before it was written.
        var hash: String?
    }

    private static func choice(in documents: URL) -> Choice? {
        guard let data = try? Data(contentsOf: folder(in: documents).appendingPathComponent(choiceName)),
              let choice = try? JSONDecoder().decode(Choice.self, from: data), !choice.file.isEmpty else { return nil }
        return choice
    }

    public static func folder(in documents: URL) -> URL {
        documents.appendingPathComponent(folderName, isDirectory: true)
    }

    /// The file of the amiibo the game in DOCUMENTS starts with, as its
    /// sheet chose it; nil for none.
    public static func chosen(in documents: URL) -> String? {
        choice(in: documents)?.file
    }

    /// The amiibo of STORE the game in DOCUMENTS starts with: its choice,
    /// while the store keeps it, by its file when it holds the bytes chosen,
    /// else by those bytes under another name, as another device may keep
    /// it; by its file alone for a choice that does not name its bytes, or
    /// whose bytes the store no longer has, as when the player put another
    /// file of its name in its place.
    public static func chosenFigure(store: URL, documents: URL) -> CartoucheAmiiboFigure? {
        guard let choice = choice(in: documents) else { return nil }
        let figures = load(store: store)
        let named = figures.first { $0.file == choice.file }
        guard let hash = choice.hash else { return named }
        func holds(_ figure: CartoucheAmiiboFigure) -> Bool {
            (try? Data(contentsOf: store.appendingPathComponent(figure.file))).map(CartoucheKits.hash) == hash
        }
        if let named, holds(named) { return named }
        return figures.first(where: holds) ?? named
    }

    /// Makes FILE, one of the amiibo of STORE, the game's choice, in
    /// DOCUMENTS, with its bytes' SHA-256; nil for none.
    public static func choose(_ file: String?, in documents: URL, store: URL = CartoucheAmiibo.store) throws {
        let url = folder(in: documents).appendingPathComponent(choiceName)
        guard let file else {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            return
        }
        try FileManager.default.createDirectory(at: folder(in: documents), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let hash = (try? Data(contentsOf: store.appendingPathComponent(file))).map(CartoucheKits.hash)
        try encoder.encode(Choice(file: file, hash: hash)).write(to: url, options: .atomic)
    }

    // MARK: Before a start

    /// Before the game starts: the amiibo it chose, from STORE, copied into
    /// its amiibo folder in DOCUMENTS, its Documents as Cartouche reaches
    /// them, and the line of its env.txt that names it written again, with
    /// the path of GAMEDOCUMENTS, the same as the game sees them; without a
    /// choice, or with one the store no longer keeps, or that is no dump,
    /// the copies and the line go. The amiibo it starts with.
    @discardableResult
    public static func prepareStart(store: URL, documents: URL, gameDocuments: URL) throws -> CartoucheAmiiboFigure? {
        let folder = folder(in: documents)
        var figure = chosenFigure(store: store, documents: documents)
        var data: Data?
        if let chosen = figure {
            let read = try? Data(contentsOf: store.appendingPathComponent(chosen.file))
            if let read, refusal(of: read) == nil {
                data = read
            } else {
                figure = nil
            }
        }
        // The copies of choices before, which the game no longer reads.
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            where (name as NSString).pathExtension == fileExtension && name != figure?.file {
            try FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
        // The reader the console places one on while the game runs, for a
        // player who keeps an amiibo.
        try prepareReader(on: !load(store: store).isEmpty, documents: documents, gameDocuments: gameDocuments)
        guard let figure, let data else {
            try CartoucheAmiiboLine.write(nil, documents: documents)
            return nil
        }
        let copy = folder.appendingPathComponent(figure.file)
        if (try? Data(contentsOf: copy)) != data {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: copy, options: .atomic)
        }
        try CartoucheAmiiboLine.write(self.folder(in: gameDocuments).appendingPathComponent(figure.file).path, documents: documents)
        return figure
    }

    /// The copy of FIGURE the game in DOCUMENTS reads, once prepareStart
    /// put it there: for a start's environment on the Mac
    /// (MacPlayEnvironment).
    public static func copy(of figure: CartoucheAmiiboFigure, in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(figure.file)
    }

    /// Before the game starts, ON for a player who keeps an amiibo: its
    /// reader file in DOCUMENTS made again, the earlier commands gone, with
    /// the game's amiibo folder as GAMEDOCUMENTS have it, and the line of
    /// its env.txt that names it, as the game sees it; otherwise the file
    /// and the line go.
    static func prepareReader(on: Bool, documents: URL, gameDocuments: URL) throws {
        let file = reader(in: documents)
        guard on else {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            try CartoucheAmiiboReaderLine.write(nil, documents: documents)
            return
        }
        try FileManager.default.createDirectory(at: folder(in: documents), withIntermediateDirectories: true)
        try Data((readerFolderMark + folder(in: gameDocuments).path + "\n").utf8).write(to: file, options: .atomic)
        try CartoucheAmiiboReaderLine.write(self.reader(in: gameDocuments).path, documents: documents)
    }

    // MARK: While the game runs

    /// The reader file of the game in DOCUMENTS, whatever it holds: for a
    /// start's environment on the Mac (MacPlayEnvironment).
    public static func reader(in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(readerName)
    }

    /// The game's amiibo folder as the game in DOCUMENTS sees it, from its
    /// reader file: nil when it started without one, before the player
    /// kept an amiibo, or from an older Cartouche.
    static func readerFolder(in documents: URL) -> String? {
        guard let text = try? String(contentsOf: reader(in: documents), encoding: .utf8),
              let first = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first,
              first.hasPrefix(readerFolderMark) else { return nil }
        let folder = String(first.dropFirst(readerFolderMark.count))
        return folder.hasPrefix("/") ? folder : nil
    }

    /// Whether an amiibo can be placed on the reader of the game in
    /// DOCUMENTS while it runs: it started with its reader file.
    public static func canPlace(in documents: URL) -> Bool {
        readerFolder(in: documents) != nil
    }

    /// Places FIGURE, one of the player's in STORE, on the reader of the
    /// game running from DOCUMENTS: copied beside its choice, then named on
    /// a line of its reader file, which nxnative reads within 100 ms.
    public static func place(_ figure: CartoucheAmiiboFigure, store: URL, documents: URL) throws {
        guard let gameFolder = readerFolder(in: documents) else { throw CartoucheAmiiboReaderError.noReader }
        let data = try Data(contentsOf: store.appendingPathComponent(figure.file))
        if let refusal = refusal(of: data) { throw refusal }
        let placed = copy(of: figure, in: documents)
        if (try? Data(contentsOf: placed)) != data {
            try data.write(to: placed, options: .atomic)
        }
        try command("amiibo " + gameFolder + "/" + figure.file, documents: documents)
    }

    /// Takes the amiibo off the reader of the game running from DOCUMENTS,
    /// which the game sees lifted if it was reading it.
    public static func lift(documents: URL) throws {
        guard canPlace(in: documents) else { throw CartoucheAmiiboReaderError.noReader }
        try command("amiibo-remove", documents: documents)
    }

    /// Adds COMMAND, a whole line, to the end of the reader file: nxnative
    /// reads a line once it ends.
    private static func command(_ command: String, documents: URL) throws {
        let handle = try FileHandle(forWritingTo: reader(in: documents))
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((command + "\n").utf8))
    }
}

/// Why an amiibo cannot be placed on the reader of a game that runs.
public enum CartoucheAmiiboReaderError: Error, Sendable {
    /// The game started without its reader file.
    case noReader
}

/// The line of a game's env.txt that names its reader file, the file of
/// commands nxnative reads every 100 ms while the game runs (DM_CTL, its
/// dm/host/hle_hid.c), on the iPhone too, as Cartouche's builds of the
/// games are not nxnative's player builds, which leave it out: Cartouche's,
/// for a player who keeps an amiibo. Every other line of the file stays.
public enum CartoucheAmiiboReaderLine {
    public static let key = "DM_CTL"
    static let note = "# Cartouche: the file through which its console places an amiibo on the game's reader while it runs."

    public static func write(_ value: String?, documents: URL) throws {
        try CartoucheEnvLine.write(value, key: key, note: note, documents: documents)
    }
}

/// The line of a game's env.txt that names the amiibo it starts with, which
/// nxnative reads before the game starts (dm/ios/Sources/main.m on the
/// iPhone, dm/mac/launcher.c on the Mac): Cartouche's, as the sheet's
/// choice sets it. Every other line of the file stays.
public enum CartoucheAmiiboLine {
    public static let key = "DM_AMIIBO"
    static let note = "# Cartouche: the amiibo chosen in the game's sheet, on the reader as the game starts."

    public static func write(_ value: String?, documents: URL) throws {
        try CartoucheEnvLine.write(value, key: key, note: note, documents: documents)
    }
}
