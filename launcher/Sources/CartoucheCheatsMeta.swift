//
//  CartoucheCheatsMeta.swift
//  Cartouche
//
//  What a game's cheat file says beyond Atmosphère's format, as nxnative
//  reads it (hle_cheats.c; docs/frontends.md, Cheats), for the list the
//  player ticks (CartoucheCheats): an on and off pair is one switch, named
//  by its file ("X - on" and "X - off") or by its meta file; and a file
//  that nxnative's scripts/cheat_anchor.py compiled for a build of the game
//  has its <build ID>.meta.tsv beside it, which gives a cheat a note, a
//  value the player types (kept in <build ID>.values, which nxnative
//  writes into the cheat's code as the game starts), a cheat that runs
//  once while the game plays (from nxnative's Cheats window, on a Mac), a
//  value that never goes below the highest it reached (a cheat of
//  nxnative's own, without code), the cheats the script left out of the
//  file, the versions of the game its builds are, and the source it was
//  compiled from: a file of a new build, without ticks yet, takes those
//  of the newest other build compiled from the same source.
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  console on the Mac reads the same files.
//

import Foundation

/// The value of a cheat the player types, as its meta file asks for it.
public struct CartoucheCheatValue: Hashable, Sendable {
    /// Its type: u8 to u64, s8 to s64, f32 or f64.
    public var type: String
    /// The lowest and the highest it takes, nil for no bound.
    public var lowest: Double?
    public var highest: Double?
    /// Its value in the file, as nxnative shows it.
    public var initial: String
    /// The value the player typed, from <build ID>.values; nil for the
    /// file's.
    public var typed: String?
    /// The indexes of the cheat's words that hold it, as nxnative writes it.
    var words: [Int]

    /// The value the game starts with.
    public var current: String { typed ?? initial }

    /// Whether it is a whole number, signed or not.
    public var isWhole: Bool { !type.hasPrefix("f") }

    /// The bounds the page says: the meta file's, else those of its type
    /// (0 to 255 for a u8); a float has none of its own.
    public var shownBounds: (lowest: String?, highest: String?) {
        let width = CartoucheCheatsMeta.width(of: type)
        var lowest = lowest.map(CartoucheCheatsMeta.text(of:))
        var highest = highest.map(CartoucheCheatsMeta.text(of:))
        if isWhole, width > 0, width < 8 {
            let bits = UInt64(8 * width)
            if type.hasPrefix("s") {
                lowest = lowest ?? String(-(Int64(1) << (bits - 1)))
                highest = highest ?? String((Int64(1) << (bits - 1)) - 1)
            } else {
                lowest = lowest ?? "0"
                highest = highest ?? String((UInt64(1) << bits) - 1)
            }
        } else if isWhole, width == 8, !type.hasPrefix("s") {
            lowest = lowest ?? "0"
        }
        return (lowest, highest)
    }
}

/// A cheat the script left out of a file it compiled for the build.
public struct CartoucheCheatLeftOut: Hashable, Identifiable, Sendable {
    public var index: Int
    public var name: String
    public var section: String?
    public var id: Int { index }
}

/// A file's <build ID>.meta.tsv, as nxnative reads it (meta_load).
public struct CartoucheCheatsMeta: Hashable, Sendable {
    /// A row: what it says of the file's entry of its name.
    public struct Row: Hashable, Sendable {
        public var name = ""
        public var kind = ""
        public var section = ""
        public var type = ""
        public var action = ""
        public var ask = ""
        public var valueWords = ""
        public var once = false
        public var pair = ""
        public var resolved = ""
        public var note = ""
        public var address = ""
    }

    /// A cheat left out of the file, by its name, with its section.
    public struct LeftOut: Hashable, Sendable {
        public var name: String
        public var section: String
    }

    /// The source it was compiled from, from its first line, "#
    /// cheat_anchor.py: compiled from <source> for build <ID> on <date>".
    public var source: String?
    /// The versions of the game the builds its header names are, "# build
    /// <ID> <version>", by build.
    public var versions: [String: String] = [:]
    /// Its rows of the file's entries, in its order.
    public var rows: [Row] = []
    /// The cheats left out of the file.
    public var leftOut: [LeftOut] = []

    static let firstLine = "# cheat_anchor.py: compiled from "

    /// The meta file of BUILDID's cheat file in FOLDER.
    static func file(of buildId: String, in folder: URL) -> URL {
        folder.appendingPathComponent(buildId + ".meta.tsv")
    }

    /// TEXT, a <build ID>.meta.tsv, read as nxnative reads it (meta_load):
    /// comment lines, the first of which names its source; the first other
    /// line names the columns, without which no row is read; then a row an
    /// entry, a cheat left out of the file a row of kind "unresolved".
    public static func parse(_ text: String) -> CartoucheCheatsMeta {
        var meta = CartoucheCheatsMeta()
        var columns: [String: Int]?
        // Lines end at "\n", their "\r" before it too, which Swift's
        // characters would keep together.
        var lines = text.components(separatedBy: "\n")
        if lines.last?.isEmpty == true { lines.removeLast() }
        for (number, raw) in lines.enumerated() {
            let line = raw.hasSuffix("\r") ? Substring(raw.dropLast()) : Substring(raw)
            if line.hasPrefix("#") {
                if number == 0, line.hasPrefix(firstLine), let end = line.range(of: " for build ") {
                    meta.source = String(line[line.index(line.startIndex, offsetBy: firstLine.count)..<end.lowerBound])
                }
                let words = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: false)
                if words.count == 4, words[0] == "#", words[1] == "build", words[2].count == 16,
                   words[2].allSatisfy(CartoucheCheats.isHex) {
                    let build = words[2].uppercased()
                    if meta.versions[build] == nil { meta.versions[build] = String(words[3]) }
                }
                continue
            }
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard let at = columns else {
                var found: [String: Int] = [:]
                for (index, name) in fields.enumerated() where found[name] == nil { found[name] = index }
                // A file whose header names no column "name" has no row.
                guard found["name"] != nil else { break }
                columns = found
                continue
            }
            if line.isEmpty { continue }
            func column(_ name: String) -> String {
                guard let index = at[name], index < fields.count else { return "" }
                return fields[index]
            }
            if column("kind") == "unresolved" {
                meta.leftOut.append(LeftOut(name: column("name"), section: column("section")))
                continue
            }
            meta.rows.append(Row(name: column("name"), kind: column("kind"), section: column("section"),
                                 type: column("type"), action: column("action"), ask: column("ask"),
                                 valueWords: column("value_words"), once: column("once") == "1", pair: column("pair"),
                                 resolved: column("resolved"), note: column("note"), address: column("address")))
        }
        return meta
    }

    // MARK: Applied to a file's cheats

    /// CHEATS, a file's entries as CartoucheCheats.parse reads them, with
    /// what META says of each, as nxnative applies it (meta_load): its rows
    /// go to the entries of their name in the file's order. A cheat
    /// nxnative runs on its own, without code, that writes below CODEEND
    /// stays off, as one of the file's does on an iPhone.
    static func apply(_ meta: CartoucheCheatsMeta, to cheats: [CartoucheCheat], codeEnd: UInt64?) -> [CartoucheCheat] {
        var cheats = cheats
        var cursor = 0
        for row in meta.rows {
            guard let index = cheats[cursor...].firstIndex(where: { $0.name == row.name }) else { continue }
            cursor = index + 1
            var cheat = cheats[index]
            if cheat.section == nil, !row.section.isEmpty { cheat.section = row.section }
            if row.once { cheat.runsOnce = true }
            if row.kind == "patch-off" { cheat.isOffHalf = true }
            cheat.pairName = row.pair.isEmpty ? nil : row.pair
            if row.resolved.contains("weak") { cheat.isWeak = true }
            if !row.note.isEmpty { cheat.note = row.note }
            if !row.ask.isEmpty, let value = value(row, of: cheat) { cheat.value = value }
            if row.action == "never-decrease", cheat.words.isEmpty, width(of: row.type) > 0,
               let (region, offset) = address(row.address), region <= 1 {
                // A cheat of nxnative's own: an empty entry of the file,
                // which nxnative runs from the row.
                cheat.kind = cheat.master ? .master : .cheat
                cheat.marksSection = nil
                cheat.holdsHighest = true
                if region == 0, let codeEnd, offset < CartoucheCheats.sealed(codeEnd) { cheat.problem = .code }
            }
            cheats[index] = cheat
        }
        return cheats
    }

    /// The value of CHEAT that ROW asks for, nil when nxnative would not
    /// ask for it: a type it does not know, no word or a word that holds no
    /// value of the cheat's instructions, or a cheat that does not run.
    private static func value(_ row: Row, of cheat: CartoucheCheat) -> CartoucheCheatValue? {
        let width = width(of: row.type)
        var bounds: (Double?, Double?) = (nil, nil)
        if let dots = row.ask.range(of: "..") {
            bounds.0 = number(row.ask[..<dots.lowerBound])
            bounds.1 = number(row.ask[dots.upperBound...])
        }
        var words: [Int] = []
        for piece in row.valueWords.split(separator: ",", omittingEmptySubsequences: false) {
            guard let index = Int(piece.trimmingCharacters(in: .whitespaces)) else { break }
            if index >= 0, index < cheat.words.count { words.append(index) }
        }
        guard width > 0, !words.isEmpty, words.count % (width == 8 ? 2 : 1) == 0,
              cheat.problem != .malformed, cheat.problem != .unsupported,
              words.allSatisfy({ holdsValue(cheat.words, at: $0) }) else { return nil }
        let raw = width == 8 ? UInt64(cheat.words[words[0]]) << 32 | UInt64(cheat.words[words[1]])
            : UInt64(cheat.words[words[0]]) & mask(width)
        return CartoucheCheatValue(type: row.type, lowest: bounds.0, highest: bounds.1,
                                   initial: text(of: raw, type: row.type), typed: nil, words: words)
    }

    /// A bound of the meta file, as strtod reads it: its longest leading
    /// number, if any.
    private static func number(_ text: Substring) -> Double? {
        var prefix = String(text.drop { $0 == " " || $0 == "\t" })
        while !prefix.isEmpty {
            if let value = Double(prefix) { return value }
            prefix.removeLast()
        }
        return nil
    }

    /// Where a cheat of nxnative's own reads and writes, "region:0xOFFSET".
    private static func address(_ text: String) -> (UInt64, UInt64)? {
        guard let colon = text.firstIndex(of: ":") else { return nil }
        let region = UInt64(text[..<colon].prefix { $0.isNumber }) ?? 0
        let offset = text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces).lowercased()
        let value = offset.hasPrefix("0x") ? UInt64(offset.dropFirst(2), radix: 16) : UInt64(offset)
        return value.map { (region, $0) }
    }

    /// Whether word K of WORDS is a value of its instruction: the value of
    /// 0, 1, 4, 6 and 7, 9's operand and C0's static value (value_word).
    static func holdsValue(_ words: [UInt32], at k: Int) -> Bool {
        var at = 0
        while at < words.count {
            guard let instruction = CartoucheCheats.instruction(words, at: at) else { return false }
            if let first = instruction.value, k >= first, k < at + instruction.length { return true }
            at += instruction.length
        }
        return false
    }

    // MARK: Values

    /// The width in bytes of a meta TYPE, 0 when nxnative does not know it
    /// (type_width).
    static func width(of type: String) -> Int {
        let digits = type.dropFirst().prefix { $0.isNumber }
        switch Int(digits) {
        case 8: return 1
        case 16: return 2
        case 32: return 4
        case 64: return 8
        default: return 0
        }
    }

    static func mask(_ width: Int) -> UInt64 { width >= 8 ? .max : (UInt64(1) << (8 * width)) - 1 }

    /// RAW, the bits of a value of TYPE, as nxnative writes it (value_get).
    static func text(of raw: UInt64, type: String) -> String {
        let width = width(of: type)
        if type.hasPrefix("f") {
            let value = width == 4 ? Double(Float(bitPattern: UInt32(truncatingIfNeeded: raw))) : Double(bitPattern: raw)
            return String(format: "%g", value)
        }
        if type.hasPrefix("s"), width > 0 {
            let shift = UInt64(64 - 8 * width)
            return String(Int64(bitPattern: raw << shift) >> Int64(shift))
        }
        return String(raw & mask(width))
    }

    /// A bound as the page says it.
    static func text(of bound: Double) -> String {
        bound == bound.rounded() && abs(bound) < 1e15 ? String(Int64(bound)) : String(format: "%g", bound)
    }

    /// The bits of TEXT, a value the player typed for VALUE, as nxnative
    /// reads it (value_set_locked): a whole number for a whole type, in
    /// decimal or with 0x in hexadecimal, of its width, never negative for
    /// an unsigned one; a number for a float; within its bounds. nil when
    /// it does not fit.
    public static func raw(_ text: String, for value: CartoucheCheatValue) -> UInt64? {
        let width = width(of: value.type)
        let typed = text.trimmingCharacters(in: .whitespaces)
        guard width > 0, !typed.isEmpty else { return nil }
        let raw: UInt64
        let number: Double
        if value.type.hasPrefix("f") {
            guard let double = Double(typed), double.isFinite else { return nil }
            raw = width == 4 ? UInt64(Float(double).bitPattern) : double.bitPattern
            number = double
        } else {
            var digits = Substring(typed)
            var negative = false
            if let sign = digits.first, sign == "-" || sign == "+" {
                negative = sign == "-"
                digits = digits.dropFirst()
            }
            var radix = 10
            if digits.lowercased().hasPrefix("0x") {
                radix = 16
                digits = digits.dropFirst(2)
            }
            guard !digits.isEmpty, let magnitude = UInt64(digits, radix: radix) else { return nil }
            if value.type.hasPrefix("s") {
                let limit = width == 8 ? UInt64(Int64.max) : UInt64(1) << (8 * width - 1) - 1
                guard magnitude <= limit + (negative ? 1 : 0) else { return nil }
                let signed = negative ? (magnitude == limit + 1 ? Int64.min >> Int64(64 - 8 * width) : -Int64(magnitude)) : Int64(magnitude)
                raw = UInt64(bitPattern: signed) & mask(width)
                number = Double(signed)
            } else {
                guard !negative, magnitude <= mask(width) else { return nil }
                raw = magnitude
                number = Double(magnitude)
            }
        }
        if let lowest = value.lowest, number < lowest { return nil }
        if let highest = value.highest, number > highest { return nil }
        return raw
    }

    // MARK: On and off pairs

    /// "X - on" and "X - off" (also "X on", "X: off", "X (off)"…): its base
    /// name and whether it is the off half, as nxnative splits it
    /// (onoff_split); nil for a name of another form.
    static func onOff(_ name: String) -> (base: String, isOff: Bool)? {
        var characters = Array(name)
        while let last = characters.last, last == " " || last == "\t" { characters.removeLast() }
        if let last = characters.last, last == ")" || last == "]" { characters.removeLast() }
        let isOff: Bool
        if characters.count >= 3, String(characters.suffix(3)).lowercased() == "off" {
            isOff = true
            characters.removeLast(3)
        } else if characters.count >= 2, String(characters.suffix(2)).lowercased() == "on" {
            isOff = false
            characters.removeLast(2)
        } else {
            return nil
        }
        var separated = false
        while let last = characters.last, " -:_([".contains(last) {
            characters.removeLast()
            separated = true
        }
        guard separated, !characters.isEmpty else { return nil }
        return (String(characters), isOff)
    }

    /// CHEATS with their on and off pairs linked, as nxnative links them
    /// (pairs_link): those the meta file names first, then the halves named
    /// "X - on" and "X - off"; never a master, a label, a cheat of
    /// nxnative's own, nor, by the meta file's names, a cheat that cannot
    /// run.
    static func pairs(_ cheats: [CartoucheCheat]) -> [CartoucheCheat] {
        var cheats = cheats
        func pairable(_ cheat: CartoucheCheat) -> Bool {
            cheat.pair == nil && !cheat.master && cheat.kind != .label && !cheat.holdsHighest
        }
        func broken(_ cheat: CartoucheCheat) -> Bool { cheat.problem == .malformed || cheat.problem == .unsupported }
        for i in cheats.indices {
            guard let name = cheats[i].pairName, pairable(cheats[i]), !broken(cheats[i]) else { continue }
            if let j = cheats.indices.first(where: { $0 != i && pairable(cheats[$0]) && !broken(cheats[$0]) && cheats[$0].name == name }) {
                cheats[i].pair = j
                cheats[j].pair = i
            }
        }
        for i in cheats.indices {
            guard pairable(cheats[i]), let a = onOff(cheats[i].name) else { continue }
            for j in cheats.indices where j > i {
                guard pairable(cheats[j]), let b = onOff(cheats[j].name), a.isOff != b.isOff,
                      a.base.lowercased() == b.base.lowercased() else { continue }
                cheats[i].pair = j
                cheats[j].pair = i
                cheats[i].isOffHalf = a.isOff
                cheats[j].isOffHalf = b.isOff
                break
            }
        }
        return cheats
    }
}

/// A value typed for a cheat that it does not take.
public struct CartoucheCheatsValueRefusal: Error, Hashable, Sendable {
    public var value: CartoucheCheatValue
}
