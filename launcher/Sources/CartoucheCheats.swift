//
//  CartoucheCheats.swift
//  Cartouche
//
//  A game's cheats: Atmosphère's cheat files, as cheat sites share them for
//  a Switch, text files of named cheats, each a few words of code that
//  change the game's memory as it plays (more lives, money, a faster
//  character). nxnative runs them itself (hle_cheats.c; docs/frontends.md,
//  Cheats): from the folder DM_CHEATS names, it takes the file named after
//  the build of the game that runs, <build ID>.txt, the first 16
//  hexadecimal digits of its main module's build ID, and turns on the
//  cheats <build ID>.enabled names beside it, one per line; a file of
//  another build does nothing. Cartouche keeps them with the game, in its
//  folder, where the game reads its saves (its data folder's Documents on
//  the iPhone, its folder of nxnative's on the Mac): cheats/<build ID>.txt,
//  laid flat, and the player's ticks in cheats/<build ID>.enabled, which
//  nxnative's own Cheats panel writes on the Mac too. Before each start,
//  the line of the game's env.txt that names the folder is written again
//  (prepareStart), with the path the game itself sees.
//
//  Cartouche reads a file as nxnative does (parse_file and ins_dec), so
//  that the list a player ticks is the one the game runs: a [Name] is a
//  cheat, a {Name} the master code, always on, an entry without code a
//  label; a line that is not whole code words, or an instruction nxnative
//  does not run (pause, resume, the debug log), keeps its cheat off; and on
//  the iPhone, whose code pages are the game's signed code, a cheat that
//  writes into the game's code, below the end of its code as the rewriter
//  wrote it in main.fixups.tsv (TEXT_END), stays off too: nxnative turns
//  it off at its first write there.
//
//  A file comes from what the player picks: its .txt, or a folder or a ZIP
//  holding the game's files named after a build, at its root or under
//  atmosphere/contents/<title ID>/cheats/ as on a Switch's microSD card. A
//  file of another game, by the title ID in its path, does not come. A
//  .txt not named after a build, picked alone, becomes the installed
//  build's, as nxnative's Cheats panel takes one on the Mac.
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  console on the Mac shows the same page, and Cartouche Builder names the
//  folder before it starts a game there (BuilderKit, MacGames.swift).
//

import Foundation

/// The build of the game's code installed, as nxnative's rewriter wrote it
/// beside the game's main module, in its bundle.
public struct CartoucheGameModule: Hashable, Sendable {
    /// The first 16 hexadecimal digits of the main module's build ID, in
    /// capitals, as cheat files are named.
    public var buildId: String
    /// Where the main module's code ends, from its start: a cheat that
    /// writes below it writes code. nil when the rewriter did not say.
    public var codeEnd: UInt64?

    public init(buildId: String, codeEnd: UInt64? = nil) {
        self.buildId = buildId
        self.codeEnd = codeEnd
    }
}

/// An entry of a cheat file, as nxnative reads it.
public struct CartoucheCheat: Hashable, Identifiable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// [Name]: the player turns it on or off.
        case cheat
        /// {Name}: the master code, always on, which the others may need.
        case master
        /// An entry without code: a credit, or a section's start or end.
        case label
    }

    /// Its place in the file.
    public var index: Int
    public var name: String
    /// What names it in <build ID>.enabled: its name, "Name #2" for the
    /// second entry of the same name, and so on.
    public var key: String
    public var kind: Kind
    /// The section it is in, as EdiZon's [--SectionStart:Name--] marks it.
    public var section: String?
    /// For a label, whether it starts a section or ends one.
    public var marksSection: SectionMark?
    /// What keeps it off, whatever the player ticks.
    public var problem: CartoucheCheatProblem?
    /// Whether it runs at the game's next start, as the game's
    /// <build ID>.enabled says; a master always.
    public var isOn: Bool

    // What its file's meta file says of it (CartoucheCheatsMeta).

    /// Its author's note.
    public var note: String?
    /// Whether the script that made the file for this build found where it
    /// goes with less certainty.
    public var isWeak = false
    /// Whether it runs once while the game plays, from nxnative's Cheats
    /// window ("set"): never ticked.
    public var runsOnce = false
    /// Whether it is nxnative's own, without code: it keeps a value from
    /// going below the highest it reached ("never-decrease").
    public var holdsHighest = false
    /// The value the player types, nil for a cheat that takes none.
    public var value: CartoucheCheatValue?
    /// The other half of its on and off pair, by its place in the file.
    public var pair: Int?
    /// Whether it is the off half of a pair, which puts the game back as
    /// it was: the page shows the pair as its on half.
    public var isOffHalf = false

    /// Whether its entry is a {Name}, as nxnative keeps it.
    var master = false
    /// Its code words.
    var words: [UInt32] = []
    /// The other half the meta file names.
    var pairName: String?

    public enum SectionMark: Hashable, Sendable { case start, end }

    public var id: Int { index }

    /// Whether the page leaves it out: the off half of a pair, whose on
    /// half's row is the pair's switch.
    public var isHidden: Bool { pair != nil && isOffHalf }

    /// Its name on the page: a pair's without its " - on".
    public var shownName: String {
        guard pair != nil, !isOffHalf, let split = CartoucheCheatsMeta.onOff(name) else { return name }
        return split.base
    }

    /// Whether the player can tick it.
    public var canTurn: Bool { kind == .cheat && problem == nil && !runsOnce && !isHidden }

    /// Whether it runs at the game's next start.
    public var runs: Bool { kind != .label && problem == nil && isOn && !runsOnce }
}

/// What keeps a cheat off.
public enum CartoucheCheatProblem: Hashable, Sendable {
    /// An instruction nxnative does not run, or one cut short.
    case unsupported
    /// A line of it that is not whole code words.
    case malformed
    /// On the iPhone: it writes into the game's code, which iOS keeps as
    /// it signed it.
    case code
}

/// Why a cheat file cannot come.
public enum CartoucheCheatsRefusal: Error, Hashable, Sendable {
    /// No .txt named after a build of the game in it.
    case noFile
    /// Its file holds no cheat.
    case noCheats
    /// A file of another game, by the title ID in its path.
    case otherGame(String)
    /// A .txt picked alone whose name does not say its build, for a game
    /// whose build Cartouche cannot read.
    case noBuild
    /// Larger than any cheat file, or not text.
    case notText
    /// A link, or a path that would land outside what was picked.
    case unsafe(String)
}

/// A cheat file found in what the player picked.
public struct CartoucheCheatsFound: Hashable, Sendable {
    /// The build it is for.
    public var buildId: String
    /// Its path in what was picked, "" for the .txt picked itself.
    public var path: String
    /// How many cheats it holds, masters and labels left out.
    public var cheats: Int
    /// Whether it came with another name, taken as the installed build's.
    public var renamed: Bool
}

/// A file in what the player picked that does not come, and why.
public struct CartoucheCheatsRefused: Hashable, Sendable {
    public var name: String
    public var refusal: CartoucheCheatsRefusal
}

/// A file named after a build, in what the player picked.
public struct CartoucheCheatsCandidate: Hashable, Sendable {
    /// Its path in what was picked.
    public var path: String
    public var buildId: String
    /// The path of its meta file beside it, if it has one.
    public var metaPath: String?
}

/// What the player picked, read.
public struct CartoucheCheatsPick: Sendable {
    public var url: URL
    public var isArchive: Bool
    public var found: [CartoucheCheatsFound]
    /// The files that do not come.
    public var refused: [CartoucheCheatsRefused]
    /// The text of each file found, by its build.
    var texts: [String: String]
    /// The text of the meta file of each file found that has one, by its
    /// build.
    var metas: [String: String] = [:]
}

/// A cheat file of the game kept for a build other than the one installed.
public struct CartoucheCheatsOther: Hashable, Identifiable, Sendable {
    public var buildId: String
    public var cheats: Int
    /// The version of the game it is, as a meta file names it.
    public var version: String?
    public var id: String { buildId }
}

/// The game's cheats, as its page shows them.
public struct CartoucheCheatsShelf: Hashable, Sendable {
    /// The installed build's, in the file's order; nil without a file of it.
    public var cheats: [CartoucheCheat]?
    /// The files of other builds.
    public var others: [CartoucheCheatsOther]
    /// The cheats the script left out of the installed build's file.
    public var leftOut: [CartoucheCheatLeftOut]
    /// Whether the ticks are those of another build of the game, as
    /// nxnative takes them for a file made for a new one.
    public var carried: Bool

    public init(cheats: [CartoucheCheat]? = nil, others: [CartoucheCheatsOther] = [],
                leftOut: [CartoucheCheatLeftOut] = [], carried: Bool = false) {
        self.cheats = cheats
        self.others = others
        self.leftOut = leftOut
        self.carried = carried
    }

    /// How many of the installed build's the player turned on.
    public var on: Int { cheats?.filter { $0.kind == .cheat && $0.runs && !$0.isHidden }.count ?? 0 }
}

public enum CartoucheCheats {
    /// The game's folder of cheats, in its Documents.
    public static let folderName = "cheats"
    /// nxnative takes no larger file (FILE_MAX).
    static let largest = 4 << 20
    /// nxnative keeps no more entries of a file (CHEAT_MAX), nor more bytes
    /// of a name (NAME_MAX - 1).
    static let mostEntries = 256
    static let longestName = 127
    /// The page of the iPhone's memory: nxnative seals the game's code to
    /// the end of its last page.
    static let iPhonePage: UInt64 = 0x4000

    public static func folder(in documents: URL) -> URL {
        documents.appendingPathComponent(folderName, isDirectory: true)
    }

    static func file(of buildId: String, in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(buildId + ".txt")
    }

    static func states(of buildId: String, in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(buildId + ".enabled")
    }

    /// The ticks of BUILDID's cheats that this device keeps off, as an
    /// iPhone does those that write code, kept for the player's devices
    /// that run them, a Mac's, where its cheats follow the player
    /// (CartoucheKits): one key a line, as <build ID>.enabled holds them,
    /// which nxnative never reads.
    static func keptStates(of buildId: String, in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(buildId + ".kept")
    }

    // MARK: The game's build

    /// The build of the game in BUNDLE, as the rewriter wrote it in
    /// main.fixups.tsv: dm/ of an iPhone's app, Resources/dm/ of a Mac
    /// app's Contents; dm/p0/ for a game of several programs, the first
    /// program's. nil for a build that does not say, or no nxnative game.
    public static func module(ofBundle bundle: URL) -> CartoucheGameModule? {
        for folder in ["dm", "dm/p0", "Resources/dm", "Resources/dm/p0"] {
            let file = bundle.appendingPathComponent(folder, isDirectory: true).appendingPathComponent("main.fixups.tsv")
            guard let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8) else { continue }
            return module(inFixups: text)
        }
        return nil
    }

    /// The build in the header of a main.fixups.tsv: "# BUILD_ID <hex>"
    /// and "# TEXT_END 0x…" lines.
    static func module(inFixups text: String) -> CartoucheGameModule? {
        var buildId: String?
        var codeEnd: UInt64?
        for line in text.split(whereSeparator: \.isNewline) where line.hasPrefix("# ") {
            let fields = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard fields.count >= 3 else { continue }
            if fields[1] == "BUILD_ID", fields[2].count >= 16, fields[2].prefix(16).allSatisfy(isHex) {
                buildId = fields[2].prefix(16).uppercased()
            } else if fields[1] == "TEXT_END" {
                let value = fields[2].lowercased()
                codeEnd = value.hasPrefix("0x") ? UInt64(value.dropFirst(2), radix: 16) : UInt64(value)
            }
        }
        return buildId.map { CartoucheGameModule(buildId: $0, codeEnd: codeEnd) }
    }

    /// An ASCII hexadecimal digit, as nxnative reads one (isxdigit).
    static func isHex(_ character: Character) -> Bool { character.isASCII && character.isHexDigit }

    /// The build a file's NAME is for: 16 hexadecimal digits, then .txt,
    /// in any letter case; in capitals.
    static func buildId(ofFileName name: String) -> String? {
        guard name.lowercased().hasSuffix(".txt") else { return nil }
        let stem = name.dropLast(4)
        return stem.count == 16 && stem.allSatisfy(isHex) ? stem.uppercased() : nil
    }

    // MARK: Reading a file

    /// The entries of a cheat file's TEXT, as nxnative reads them; a cheat
    /// that writes below CODEEND, from the main module's start, keeps
    /// the problem code (the iPhone's; nil on the Mac, which writes code).
    public static func parse(_ text: String, codeEnd: UInt64? = nil) -> [CartoucheCheat] {
        struct Entry {
            var name: String
            var master: Bool
            var section: String?
            var mark: CartoucheCheat.SectionMark?
            var dup = 0
            var words: [UInt32] = []
            var malformed = false
            var prose = false
        }
        var entries: [Entry] = []
        var current: Int?
        var section: String?
        for piece in pieces(of: text) {
            var rest = piece.drop { $0 == " " || $0 == "\t" }
            if let open = rest.first, open == "[" || open == "{" {
                let close: Character = open == "[" ? "]" : "}"
                guard let end = rest.dropFirst().firstIndex(of: close), end > rest.index(after: rest.startIndex),
                      entries.count < mostEntries else {
                    current = nil
                    continue
                }
                let name = cut(String(rest[rest.index(after: rest.startIndex)..<end]))
                var entry = Entry(name: name, master: open == "{")
                if let (mark, named) = sectionMarker(name) {
                    entry.mark = mark
                    if mark == .start { section = named }
                    entry.section = mark == .start ? named : section
                    if mark == .end { section = nil }
                } else {
                    entry.section = section
                }
                entry.dup = entries.filter { $0.name == name }.count
                entries.append(entry)
                current = entries.count - 1
                rest = rest[rest.index(after: end)...].drop { $0 == " " || $0 == "\t" || $0 == "\r" }
                if rest.isEmpty { continue }
            }
            guard let index = current else { continue }
            var words: [UInt32] = []
            var prose = false
            var oddHex = false
            for token in rest.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\r" }) {
                guard token.allSatisfy(isHex) else {
                    prose = true
                    continue
                }
                guard token.count % 8 == 0 else {
                    oddHex = true
                    continue
                }
                var start = token.startIndex
                while start < token.endIndex {
                    let end = token.index(start, offsetBy: 8)
                    words.append(UInt32(token[start..<end], radix: 16) ?? 0)
                    start = end
                }
            }
            if words.isEmpty && !prose && !oddHex { continue }
            if prose && words.isEmpty && !oddHex {
                // Prose, which the file format leaves out.
                entries[index].prose = true
                continue
            }
            if prose || oddHex {
                entries[index].malformed = true
                continue
            }
            entries[index].words += words
        }
        return entries.enumerated().map { index, entry in
            let kind: CartoucheCheat.Kind
            var problem: CartoucheCheatProblem?
            if entry.malformed {
                kind = entry.master ? .master : .cheat
                problem = .malformed
            } else if entry.words.isEmpty {
                // Its lines all prose: a cheat with a typo, not a label.
                kind = entry.prose ? (entry.master ? .master : .cheat) : .label
                problem = entry.prose ? .malformed : nil
            } else {
                kind = entry.master ? .master : .cheat
                problem = verdict(entry.words, codeEnd: codeEnd)
            }
            var cheat = CartoucheCheat(index: index, name: entry.name,
                                       key: entry.dup > 0 ? entry.name + " #" + String(entry.dup + 1) : entry.name,
                                       kind: kind, section: entry.section, marksSection: kind == .label ? entry.mark : nil,
                                       problem: problem, isOn: kind == .master)
            cheat.master = entry.master
            cheat.words = entry.words
            return cheat
        }
    }

    /// The entries of a cheat file's TEXT, as nxnative reads it with its
    /// META file, if it has one, and its on and off pairs linked.
    public static func parse(_ text: String, codeEnd: UInt64? = nil, meta: CartoucheCheatsMeta?) -> [CartoucheCheat] {
        var cheats = parse(text, codeEnd: codeEnd)
        if let meta { cheats = CartoucheCheatsMeta.apply(meta, to: cheats, codeEnd: codeEnd) }
        return CartoucheCheatsMeta.pairs(cheats)
    }

    /// TEXT in pieces: its lines, and a header glued to the code word
    /// before it ("00000008[Next]") in a piece of its own, as nxnative
    /// splits them (read_text). A line ends at "\n", its "\r" before it
    /// too, which Swift's characters would keep together.
    private static func pieces(of text: String) -> [Substring] {
        var pieces: [Substring] = []
        for line in text.components(separatedBy: "\n").map({ Substring($0) }) {
            var start = line.startIndex
            var index = line.startIndex
            while index < line.endIndex {
                let character = line[index]
                if character == "[" || character == "{", line.distance(from: start, to: index) >= 8 {
                    let word = line.index(index, offsetBy: -8)
                    let glued = line[word..<index].allSatisfy(isHex)
                        && (word == line.startIndex || [" ", "\t", "\r"].contains(line[line.index(before: word)]))
                    if glued {
                        pieces.append(line[start..<index])
                        start = index
                    }
                }
                index = line.index(after: index)
            }
            pieces.append(line[start...])
        }
        return pieces
    }

    /// NAME kept to what nxnative keeps of it, on a character's end.
    private static func cut(_ name: String) -> String {
        guard name.utf8.count > longestName else { return name }
        var kept = ""
        for character in name {
            guard kept.utf8.count + String(character).utf8.count <= longestName else { break }
            kept.append(character)
        }
        return kept
    }

    /// EdiZon's markers: [--SectionStart:Name--] and [--SectionEnd:Name--].
    private static func sectionMarker(_ name: String) -> (CartoucheCheat.SectionMark, String)? {
        guard name.hasSuffix("--") else { return nil }
        for (prefix, mark) in [("--SectionStart:", CartoucheCheat.SectionMark.start), ("--SectionEnd:", .end)]
        where name.hasPrefix(prefix) && name.count >= prefix.count + 2 {
            return (mark, String(name.dropFirst(prefix.count).dropLast(2)))
        }
        return nil
    }

    /// What keeps a cheat of WORDS off: an instruction nxnative does not
    /// run, or cut short, as ins_dec decodes them; else, with CODEEND, a
    /// write into the main module's code.
    static func verdict(_ words: [UInt32], codeEnd: UInt64?) -> CartoucheCheatProblem? {
        // nxnative seals the code to the end of its last page.
        let sealed = codeEnd.map(sealed)
        var writesCode = false
        var at = 0
        while at < words.count {
            guard let instruction = instruction(words, at: at) else { return .unsupported }
            if let sealed, let offset = instruction.writesMain, offset < sealed { writesCode = true }
            at += instruction.length
        }
        return writesCode ? .code : nil
    }

    /// Where nxnative seals the game's code, from CODEEND: the end of its
    /// last page.
    static func sealed(_ codeEnd: UInt64) -> UInt64 { (codeEnd + iPhonePage - 1) / iPhonePage * iPhonePage }

    /// The instruction of WORDS at AT, as nxnative's ins_dec decodes it: its
    /// length in words, the first of its words that holds its value, if it
    /// has one (value_word), and the offset into the main module it writes
    /// to, when it writes there at a fixed offset; nil for one nxnative does
    /// not run, or cut short.
    static func instruction(_ words: [UInt32], at: Int) -> (length: Int, value: Int?, writesMain: UInt64?)? {
        let left = words.count - at
        guard left > 0 else { return nil }
        let word = words[at]
        let width = (word >> 24) & 0xF
        let widthOK = [1, 2, 4, 8].contains(width)
        // Memory types 0 and 5 to F are the main module's.
        func isMain(_ type: UInt32) -> Bool { type == 0 || type >= 5 }
        var length = 1
        var value: Int?
        var writesMain: UInt64?
        switch kind(of: word) {
        case 0x0:
            guard widthOK, left >= 2 else { return nil }
            length = width == 8 ? 4 : 3
            value = at + 2
            if isMain((word >> 20) & 0xF) { writesMain = UInt64(word & 0xFF) << 32 | UInt64(words[at + 1]) }
        case 0x1:
            let condition = (word >> 16) & 0xF
            guard widthOK, (1...6).contains(condition) else { return nil }
            length = width == 8 ? 4 : 3
            value = at + 2
        case 0x2, 0x8, 0xC1, 0xC2, 0xC3:
            length = 1
        case 0x3:
            length = (word >> 24) & 0xF == 0 ? 2 : 1
        case 0x4:
            length = 3
            value = at + 1
        case 0xC4:
            length = 3
        case 0x5:
            guard widthOK, (word >> 12) & 0xF <= 3 else { return nil }
            length = 2
        case 0x6:
            guard widthOK else { return nil }
            length = 3
            value = at + 1
        case 0x7:
            guard widthOK, (word >> 12) & 0xF <= 4 else { return nil }
            length = 2
            value = at + 1
        case 0x9:
            guard widthOK else { return nil }
            if (word >> 8) & 0xF != 0 {
                length = width == 8 ? 3 : 2
                value = at + 1
            }
        case 0xA:
            let operand = (word >> 8) & 0xF
            guard widthOK, operand <= 5 else { return nil }
            length = [2, 4, 5].contains(operand) ? 2 : 1
            if operand == 4, length <= left, isMain((word >> 4) & 0xF) {
                writesMain = UInt64(word & 0xF) << 32 | UInt64(words[at + 1])
            }
        case 0xC0:
            let condition = (word >> 16) & 0xF
            guard [1, 2, 4, 8].contains((word >> 20) & 0xF), (1...6).contains(condition) else { return nil }
            switch (word >> 8) & 0xF {
            case 0, 2: length = 2
            case 1, 3, 5: length = 1
            case 4:
                length = (word >> 20) & 0xF == 8 ? 3 : 2
                value = at + 1
            default: return nil
            }
        default:
            // B, C5 to CF, D, E and F: pause, resume, the debug log.
            return nil
        }
        guard length <= left else { return nil }
        return (length, value, writesMain)
    }

    /// An instruction's kind: its first digit, its first two from C, its
    /// first three from FF.
    private static func kind(of word: UInt32) -> UInt32 {
        var kind = word >> 28
        if kind >= 0xC { kind = kind << 4 | (word >> 24) & 0xF }
        if kind >= 0xF0 { kind = kind << 4 | (word >> 20) & 0xF }
        return kind
    }

    /// CHEATS with those named in STATES, the text of a <build ID>.enabled,
    /// turned on, as nxnative reads it (states_read): a key turns on its
    /// entry; a plain name the next of that name still off.
    static func turnedOn(_ cheats: [CartoucheCheat], states: String) -> [CartoucheCheat] {
        var cheats = cheats
        for line in states.components(separatedBy: .newlines) {
            let name = line.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            guard !name.isEmpty else { continue }
            let free = cheats.indices.filter { cheats[$0].kind == .cheat && !cheats[$0].isOn }
            if let hit = free.first(where: { cheats[$0].key == name }) ?? free.first(where: { cheats[$0].name == name }) {
                cheats[hit].isOn = true
            }
        }
        // What cannot run stays off, and a cheat that runs once runs from
        // nxnative's Cheats window alone, never from the start.
        for index in cheats.indices where (cheats[index].problem != nil || cheats[index].runsOnce) && cheats[index].kind == .cheat {
            cheats[index].isOn = false
        }
        return cheats
    }

    /// The text of a <build ID>.enabled for CHEATS: the keys of those on.
    static func states(of cheats: [CartoucheCheat]) -> String {
        cheats.filter { $0.kind == .cheat && $0.isOn && $0.problem == nil && !$0.runsOnce }.map { $0.key + "\n" }.joined()
    }

    // MARK: The game's cheats

    /// The builds of the cheat files in DOCUMENTS, in their order.
    static func builds(in documents: URL) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder(in: documents).path)) ?? []
        return Array(Set(names.compactMap(buildId(ofFileName:)))).sorted()
    }

    /// Whether DOCUMENTS hold a cheat file, of any build: the game's start
    /// then names the folder to nxnative.
    public static func hasFiles(in documents: URL) -> Bool { !builds(in: documents).isEmpty }

    /// The game's cheats in DOCUMENTS: those of MODULE's build, the one
    /// installed, with the player's ticks and values and what its meta file
    /// says, and the files of other builds; a cheat that writes code kept
    /// off when REFUSESCODE, as on the iPhone.
    public static func load(in documents: URL, module: CartoucheGameModule?, refusesCode: Bool) -> CartoucheCheatsShelf {
        var shelf = CartoucheCheatsShelf()
        let builds = builds(in: documents)
        var metas: [String: CartoucheCheatsMeta] = [:]
        for build in builds { metas[build] = meta(of: build, in: documents) }
        // The versions the meta files name: a file's own first.
        var versions: [String: String] = [:]
        for (build, meta) in metas {
            for (named, version) in meta.versions where versions[named] == nil || named == build { versions[named] = version }
        }
        for build in builds {
            guard let written = text(of: file(of: build, in: documents)) else { continue }
            if build == module?.buildId {
                let meta = metas[build]
                let cheats = parse(written, codeEnd: refusesCode ? module?.codeEnd : nil, meta: meta)
                let carried = carriedTicks(of: build, in: documents)
                shelf.cheats = withValues(turnedOn(cheats, states: ticks(of: build, in: documents)), of: build, in: documents)
                shelf.carried = carried != nil
                shelf.leftOut = (meta?.leftOut ?? []).enumerated().map {
                    CartoucheCheatLeftOut(index: $0.offset, name: $0.element.name, section: $0.element.section.isEmpty ? nil : $0.element.section)
                }
            } else {
                let count = parse(written, meta: metas[build]).filter { $0.kind == .cheat && !$0.isHidden }.count
                shelf.others.append(CartoucheCheatsOther(buildId: build, cheats: count, version: versions[build]))
            }
        }
        return shelf
    }

    /// The cheats of BUILD's file in DOCUMENTS, as nxnative reads it with
    /// its meta file, before the ticks; nil without a file.
    static func entries(of build: String, codeEnd: UInt64?, in documents: URL) -> [CartoucheCheat]? {
        guard let written = text(of: file(of: build, in: documents)) else { return nil }
        return parse(written, codeEnd: codeEnd, meta: meta(of: build, in: documents))
    }

    /// The meta file of BUILD's file in DOCUMENTS, if it has one.
    static func meta(of build: String, in documents: URL) -> CartoucheCheatsMeta? {
        text(of: CartoucheCheatsMeta.file(of: build, in: folder(in: documents))).map(CartoucheCheatsMeta.parse)
    }

    /// The text of FILE, nil when it is not a cheat file nxnative reads.
    static func text(of file: URL) -> String? {
        let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? 0
        guard size <= largest, let data = try? Data(contentsOf: file) else { return nil }
        return text(of: data)
    }

    /// DATA as text, nil when it is not: a cheat file is ASCII, its names
    /// in UTF-8 most often.
    static func text(of data: Data) -> String? {
        guard data.count <= largest, !data.contains(0) else { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    /// The ticks of BUILD's cheats: those nxnative reads, else those it
    /// takes from another build for a file made for a new one, then those
    /// this device keeps for another, but for those it reads already.
    static func ticks(of build: String, in documents: URL) -> String {
        let read = text(of: states(of: build, in: documents)) ?? carriedTicks(of: build, in: documents) ?? ""
        let lines = Set(read.components(separatedBy: .newlines))
        let kept = (text(of: keptStates(of: build, in: documents)) ?? "").components(separatedBy: .newlines)
            .filter { !$0.isEmpty && !lines.contains($0) }
        return kept.isEmpty ? read : read + (read.isEmpty || read.hasSuffix("\n") ? "" : "\n") + kept.map { $0 + "\n" }.joined()
    }

    /// The ticks nxnative takes for BUILD's file in DOCUMENTS when it has
    /// none of its own (newest_other_enabled): a file the script compiled
    /// takes those of the newest other build compiled from the same source;
    /// nil for any other file, or none to take.
    static func carriedTicks(of build: String, in documents: URL) -> String? {
        let fileManager = FileManager.default
        let folder = folder(in: documents)
        guard !fileManager.fileExists(atPath: states(of: build, in: documents).path),
              let source = meta(of: build, in: documents)?.source, !source.isEmpty else { return nil }
        var newest: (date: Date, name: String)?
        for name in (try? fileManager.contentsOfDirectory(atPath: folder.path)) ?? []
        where name.utf8.count == 24 && name.lowercased().hasSuffix(".enabled") {
            let other = String(name.prefix(16))
            guard other.uppercased() != build.uppercased(),
                  let otherMeta = text(of: folder.appendingPathComponent(other + ".meta.tsv")).map(CartoucheCheatsMeta.parse),
                  otherMeta.source == source,
                  let date = (try? fileManager.attributesOfItem(atPath: folder.appendingPathComponent(name).path))?[.modificationDate] as? Date
            else { continue }
            if newest == nil || date >= newest!.date { newest = (date, name) }
        }
        return newest.flatMap { text(of: folder.appendingPathComponent($0.name)) }
    }

    /// Whether BUILD's file is one the script compiled: its ticks are then
    /// kept in a file even when none is ticked, so that nxnative does not
    /// take another build's.
    static func isCompiled(_ build: String, in documents: URL) -> Bool {
        meta(of: build, in: documents)?.source.map { !$0.isEmpty } ?? false
    }

    // MARK: Values

    /// The file of the values the player typed for BUILD's cheats,
    /// <build ID>.values, which nxnative reads as the game starts and its
    /// Cheats window writes: "key<TAB>value" a line.
    static func values(of buildId: String, in documents: URL) -> URL {
        folder(in: documents).appendingPathComponent(buildId + ".values")
    }

    /// CHEATS with the values typed for BUILD's, as nxnative applies them
    /// (values_load): each line to the cheat of its key, a value that does
    /// not fit it leaving the file's own.
    static func withValues(_ cheats: [CartoucheCheat], of build: String, in documents: URL) -> [CartoucheCheat] {
        guard let text = text(of: values(of: build, in: documents)) else { return cheats }
        var cheats = cheats
        for line in text.components(separatedBy: "\n") {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let key = String(line[..<tab])
            let typed = line[line.index(after: tab)...].trimmingCharacters(in: .whitespacesAndNewlines)
            guard let index = cheats.firstIndex(where: { $0.key == key }), let value = cheats[index].value else { continue }
            if CartoucheCheatsMeta.raw(typed, for: value) != nil { cheats[index].value?.typed = typed }
        }
        return cheats
    }

    /// Keeps TEXT as the value of the cheat KEY of MODULE's build, in
    /// DOCUMENTS, for the game's next start; nil or nothing typed gives it
    /// back the file's. Throws CartoucheCheatsValueRefusal for a value it
    /// does not take.
    @discardableResult
    public static func setValue(_ text: String?, for key: String, of module: CartoucheGameModule, refusesCode: Bool,
                                in documents: URL) throws -> CartoucheCheatsShelf {
        let shelf = load(in: documents, module: module, refusesCode: refusesCode)
        guard let cheat = shelf.cheats?.first(where: { $0.key == key }), let value = cheat.value else { return shelf }
        let typed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty, CartoucheCheatsMeta.raw(typed, for: value) == nil { throw CartoucheCheatsValueRefusal(value: value) }
        let file = values(of: module.buildId, in: documents)
        var lines = (self.text(of: file) ?? "").components(separatedBy: "\n").filter { !$0.isEmpty }
        lines.removeAll { $0.hasPrefix(key + "\t") }
        if !typed.isEmpty { lines.append(key + "\t" + typed) }
        if lines.isEmpty {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        } else {
            try Data(lines.map { $0 + "\n" }.joined().utf8).write(to: file, options: .atomic)
        }
        return load(in: documents, module: module, refusesCode: refusesCode)
    }

    /// The keys of CHEATS, read with TICKS, that are ticked but write code,
    /// which this device keeps off: one a line.
    static func keptTicks(_ cheats: [CartoucheCheat], ticks: String) -> String {
        var runnable = cheats
        for index in runnable.indices {
            runnable[index].isOn = false
            if runnable[index].problem == .code { runnable[index].problem = nil }
        }
        let on = turnedOn(runnable, states: ticks)
        return cheats.indices.filter { cheats[$0].problem == .code && on[$0].isOn }.map { cheats[$0].key + "\n" }.joined()
    }

    /// Ticks the cheat KEY of BUILD's file, or takes its tick off, in
    /// DOCUMENTS: what the game runs at its next start.
    @discardableResult
    public static func turn(_ key: String, on: Bool, of module: CartoucheGameModule, refusesCode: Bool,
                            in documents: URL) throws -> CartoucheCheatsShelf {
        let shelf = load(in: documents, module: module, refusesCode: refusesCode)
        guard var cheats = shelf.cheats, let index = cheats.firstIndex(where: { $0.key == key }), cheats[index].canTurn
        else { return shelf }
        cheats[index].isOn = on
        // A pair is one switch: its off half, which puts the game back as
        // it was while it plays, has nothing to put back at its start.
        if let pair = cheats[index].pair { cheats[pair].isOn = false }
        try writeStates(cheats, of: module.buildId, in: documents)
        return load(in: documents, module: module, refusesCode: refusesCode)
    }

    /// Writes the ticks of MODULE's build again as this device takes them,
    /// when they came from another: those of the cheats that write code,
    /// which an iPhone keeps off, kept for the others, never read by its
    /// nxnative; those a Mac kept so, ticked again for its own. Whether
    /// they changed.
    @discardableResult
    static func settle(_ module: CartoucheGameModule, refusesCode: Bool, in documents: URL) throws -> Bool {
        let build = module.buildId
        guard let parsed = entries(of: build, codeEnd: refusesCode ? module.codeEnd : nil, in: documents) else { return false }
        let read = text(of: states(of: build, in: documents)) ?? ""
        let kept = text(of: keptStates(of: build, in: documents)) ?? ""
        let cheats = turnedOn(parsed, states: ticks(of: build, in: documents))
        guard states(of: cheats) != read || keptTicks(parsed, ticks: ticks(of: build, in: documents)) != kept else { return false }
        try writeStates(cheats, of: build, in: documents)
        return true
    }

    /// On a device that runs every cheat, a Mac: the ticks another device
    /// kept off, as an iPhone does those that write code, ticked again
    /// where nxnative reads them, for every build.
    static func takeKept(in documents: URL) throws {
        let fileManager = FileManager.default
        for build in builds(in: documents) {
            let kept = keptStates(of: build, in: documents)
            guard fileManager.fileExists(atPath: kept.path) else { continue }
            let ticks = ticks(of: build, in: documents)
            if !ticks.isEmpty { try Data(ticks.utf8).write(to: states(of: build, in: documents), options: .atomic) }
            try fileManager.removeItem(at: kept)
        }
    }

    /// Takes every tick of BUILD's file off.
    @discardableResult
    public static func turnAllOff(of module: CartoucheGameModule, refusesCode: Bool, in documents: URL) throws -> CartoucheCheatsShelf {
        let compiled = isCompiled(module.buildId, in: documents)
        for file in [states(of: module.buildId, in: documents), keptStates(of: module.buildId, in: documents)]
        where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
        if compiled { try Data().write(to: states(of: module.buildId, in: documents), options: .atomic) }
        return load(in: documents, module: module, refusesCode: refusesCode)
    }

    /// Writes the ticks of CHEATS, as BUILDID's file reads here: those
    /// nxnative runs in <build ID>.enabled, and those this device keeps off
    /// in <build ID>.kept, from the ticks they had.
    private static func writeStates(_ cheats: [CartoucheCheat], of buildId: String, in documents: URL) throws {
        let kept = keptTicks(cheats, ticks: ticks(of: buildId, in: documents))
        let compiled = isCompiled(buildId, in: documents)
        for (file, text) in [(states(of: buildId, in: documents), states(of: cheats)), (keptStates(of: buildId, in: documents), kept)] {
            // A compiled file keeps its ticks, none too: without them,
            // nxnative would take another build's.
            if text.isEmpty, !(compiled && file == states(of: buildId, in: documents)) {
                if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
                continue
            }
            if (try? Data(contentsOf: file)) == Data(text.utf8) { continue }
            try Data(text.utf8).write(to: file, options: .atomic)
        }
    }

    /// Deletes the file of BUILDID, with the ticks and what nxnative keeps
    /// beside it.
    public static func delete(_ buildId: String, in documents: URL) throws {
        for suffix in [".txt", ".enabled", ".kept", ".values", ".meta.tsv"] {
            let url = folder(in: documents).appendingPathComponent(buildId + suffix)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }

    // MARK: What the player picked

    /// The cheat files in ITEMS, what the player picked, a folder or an
    /// archive: those named after a build, the shallowest of each build,
    /// those of another game than TITLEIDS (the game's, its regions' too;
    /// none for a game Cartouche does not know) refused. Throws when none
    /// comes.
    public static func plan(_ items: [CartoucheModItem], titleIds: [String]) throws
        -> (found: [CartoucheCheatsCandidate], refused: [CartoucheCheatsRefused]) {
        var found: [CartoucheCheatsCandidate] = []
        var refused: [CartoucheCheatsRefused] = []
        let gameIds = Set(titleIds.compactMap(CartoucheMods.application))
        var seen = Set<String>()
        let depth = { (item: CartoucheModItem) in item.path.split(separator: "/").count }
        for item in items.sorted(by: { depth($0) != depth($1) ? depth($0) < depth($1) : $0.path < $1.path }) {
            let parts = item.path.split(separator: "/", omittingEmptySubsequences: true)
            guard !item.path.hasPrefix("/"), !item.path.contains("\\"), !parts.isEmpty,
                  !parts.contains(where: { $0 == ".." || $0 == "." }) else { throw CartoucheCheatsRefusal.unsafe(item.path) }
            guard !CartoucheMods.isJunk(parts), !item.isFolder, let name = parts.last,
                  let build = buildId(ofFileName: String(name)) else { continue }
            if item.isLink { throw CartoucheCheatsRefusal.unsafe(item.path) }
            if let other = parts.dropLast().compactMap(CartoucheMods.titleId(in:)).first, !gameIds.isEmpty,
               let id = CartoucheMods.application(other), !gameIds.contains(id) {
                refused.append(CartoucheCheatsRefused(name: String(name), refusal: .otherGame(other)))
                continue
            }
            guard item.size <= UInt64(largest) else {
                refused.append(CartoucheCheatsRefused(name: String(name), refusal: .notText))
                continue
            }
            guard seen.insert(build).inserted else { continue }
            // The meta file the script wrote beside a file it compiled.
            let folder = parts.dropLast().joined(separator: "/")
            let meta = items.first { other in
                let otherParts = other.path.split(separator: "/", omittingEmptySubsequences: true)
                return !other.isFolder && !other.isLink && other.size <= UInt64(largest)
                    && otherParts.dropLast().joined(separator: "/") == folder
                    && otherParts.last?.lowercased() == build.lowercased() + ".meta.tsv"
            }
            found.append(CartoucheCheatsCandidate(path: item.path, buildId: build, metaPath: meta?.path))
        }
        if found.isEmpty {
            throw refused.first?.refusal ?? CartoucheCheatsRefusal.noFile
        }
        return (found, refused)
    }

    /// Reads URL, the .txt, the folder or the ZIP the player picked, with
    /// access to it granted: the cheat files in it, for the game of
    /// TITLEIDS whose build MODULE is installed.
    public static func read(_ url: URL, titleIds: [String], module: CartoucheGameModule?) async throws -> CartoucheCheatsPick {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        var pick = CartoucheCheatsPick(url: url, isArchive: false, found: [], refused: [], texts: [:])
        // Each file's path, build, text, whether it came renamed, and its
        // meta file's text.
        var read: [(path: String, buildId: String, text: String?, renamed: Bool, meta: String?)] = []
        if isFolder.boolValue {
            let planned = try plan(try CartoucheMods.items(inFolder: url), titleIds: titleIds)
            pick.refused = planned.refused
            read = planned.found.map {
                ($0.path, $0.buildId, text(of: url.appendingPathComponent($0.path)), false,
                 $0.metaPath.flatMap { text(of: url.appendingPathComponent($0)) })
            }
        } else if url.pathExtension.lowercased() == "zip" {
            let source = try CartoucheFileSource(url)
            let entries = try await CartoucheZip.entries(of: source)
            let planned = try plan(entries.map(CartoucheMods.item), titleIds: titleIds)
            pick.isArchive = true
            pick.refused = planned.refused
            for file in planned.found {
                guard let entry = entries.first(where: { $0.name == file.path }) else { continue }
                let data = try await CartoucheZip.data(of: entry, in: source, limit: largest)
                var meta: String?
                if let path = file.metaPath, let metaEntry = entries.first(where: { $0.name == path }) {
                    meta = text(of: try await CartoucheZip.data(of: metaEntry, in: source, limit: largest))
                }
                read.append((file.path, file.buildId, text(of: data), false, meta))
            }
        } else {
            // A .txt picked alone: of its build, else of the installed one.
            guard let text = text(of: url) else { throw CartoucheCheatsRefusal.notText }
            if let build = buildId(ofFileName: url.lastPathComponent) {
                read = [("", build, text, false, nil)]
            } else if let build = module?.buildId {
                read = [("", build, text, true, nil)]
            } else {
                throw CartoucheCheatsRefusal.noBuild
            }
        }
        for file in read {
            let name = file.path.isEmpty ? url.lastPathComponent : String(file.path.split(separator: "/").last ?? "")
            guard let text = file.text else {
                pick.refused.append(CartoucheCheatsRefused(name: name, refusal: .notText))
                continue
            }
            let count = parse(text, meta: file.meta.map(CartoucheCheatsMeta.parse)).filter { $0.kind == .cheat && !$0.isHidden }.count
            guard count > 0 else {
                pick.refused.append(CartoucheCheatsRefused(name: name, refusal: .noCheats))
                continue
            }
            pick.found.append(CartoucheCheatsFound(buildId: file.buildId, path: file.path, cheats: count, renamed: file.renamed))
            pick.texts[file.buildId] = text
            if let meta = file.meta { pick.metas[file.buildId] = meta }
        }
        if pick.found.isEmpty, let first = pick.refused.first { throw first.refusal }
        return pick
    }

    /// Keeps the files PICK found in the game's cheats, in DOCUMENTS, laid
    /// flat: each in place of the one of its build, if there was one, the
    /// player's ticks and values kept, by name; with its meta file, which
    /// one that came without, and changed, no longer has.
    public static func add(_ pick: CartoucheCheatsPick, to documents: URL) throws {
        try FileManager.default.createDirectory(at: folder(in: documents), withIntermediateDirectories: true)
        for found in pick.found {
            guard let text = pick.texts[found.buildId] else { continue }
            let file = file(of: found.buildId, in: documents)
            let meta = CartoucheCheatsMeta.file(of: found.buildId, in: folder(in: documents))
            if let metaText = pick.metas[found.buildId] {
                try Data(metaText.utf8).write(to: meta, options: .atomic)
            } else if FileManager.default.fileExists(atPath: meta.path), (try? Data(contentsOf: file)) != Data(text.utf8) {
                try FileManager.default.removeItem(at: meta)
            }
            try Data(text.utf8).write(to: file, options: .atomic)
        }
    }

    // MARK: Before a start

    /// Before the game starts: the line of its env.txt that names its
    /// folder of cheats, written again, in DOCUMENTS, its Documents as
    /// Cartouche reaches them, with the path of GAMEDOCUMENTS, the same as
    /// the game sees them; none without a cheat file. How many cheats of
    /// BUILDID's file run.
    @discardableResult
    public static func prepareStart(documents: URL, gameDocuments: URL, module: CartoucheGameModule?, refusesCode: Bool) throws -> Int {
        let value = hasFiles(in: documents) ? folder(in: gameDocuments).path : nil
        try CartoucheEnvLine.write(value, key: CartoucheCheatsLine.key, note: CartoucheCheatsLine.note, documents: documents)
        guard value != nil else { return 0 }
        // Ticks that came from another device, as this one runs them.
        if !refusesCode {
            try takeKept(in: documents)
        } else if let module {
            try settle(module, refusesCode: refusesCode, in: documents)
        }
        return load(in: documents, module: module, refusesCode: refusesCode).on
    }
}

/// The line of a game's env.txt that names its folder of cheats, which
/// nxnative reads before the game starts: Cartouche's.
public enum CartoucheCheatsLine {
    public static let key = "DM_CHEATS"
    static let note = "# Cartouche: the game's cheats, ticked in its sheet."

    /// How many cheats the game ran, from the line nxnative writes in its
    /// log once it read the file of its build: "cheats: <file>: build <ID>:
    /// N cheats (M master, K on, B broken, R runnable)"; nil for another
    /// line, and for one without a cheat on.
    static func count(inLogLine line: String) -> Int? {
        guard line.contains("cheats: "), let build = line.range(of: ": build "),
              let master = line.range(of: " master, ", range: build.upperBound..<line.endIndex) else { return nil }
        let digits = line[master.upperBound...].prefix { $0.isNumber }
        guard !digits.isEmpty, line[master.upperBound...].dropFirst(digits.count).hasPrefix(" on"),
              let on = Int(digits), on > 0 else { return nil }
        return on
    }
}
