//
//  CartoucheImportedFile.swift
//  Cartouche
//
//  What a file chosen for a game is when it is no IPA (decision 260): the
//  player's own copy of a game, as their console has it, which nxnative has
//  yet to build; an archive that holds an IPA; or neither. The Files picker
//  took IPAs alone and showed every other file greyed out, which told a
//  player who had only the copy of their game nothing. It takes any file,
//  and the message of its install says what the one chosen is, and what to
//  do with it.
//
//  A copy of a game is told by its name, before anything of it is read: it
//  may be tens of gigabytes on a server or in iCloud Drive. An archive is
//  told by the names of what it holds, before anything of it is unpacked.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

/// What a file chosen for a game is, when it is no IPA.
enum CartoucheImportedFile: String, CaseIterable, Sendable {
    /// The player's own copy of a game, as their console has it, or an
    /// archive of one: what Cartouche Builder and Cartouche Cloud build an
    /// IPA from.
    case gameCopy
    /// An archive that holds an IPA, as the Finder or another app packs a
    /// file.
    case packedIPA
    /// Neither.
    case notAnIPA

    /// The files the Builder finds the player's games in
    /// (PACKAGE_SUFFIXES and NUP_SUFFIX in
    /// builder/cartouche_builder/identify.py): a game's packages, and the
    /// container of a Switch 2 game.
    static let copies: Set<String> = ["nsp", "xci", "nsz", "xcz", "nup"]
    /// An IPA's, and the one some signing apps give it.
    static let apps: Set<String> = ["ipa", "tipa"]
    /// Archives, which may hold an IPA or a copy of a game.
    static let archives: Set<String> = ["zip", "7z", "rar"]

    /// Whether its message offers the guide, How to get a game: the player
    /// has no IPA there yet.
    var leadsToGuide: Bool { self != .packedIPA }

    /// Whether the file NAME, which another app opened Cartouche with, goes
    /// to the install, which says what it is when it is no IPA.
    static func isForAGame(_ name: String) -> Bool {
        let suffix = suffix(of: name)
        return apps.contains(suffix) || copies.contains(suffix) || archives.contains(suffix)
    }

    /// The file NAME, by its name alone: a copy of a game, or nil for any
    /// other, which what it holds tells.
    init?(name: String) {
        guard Self.copies.contains(Self.suffix(of: name)) else { return nil }
        self = .gameCopy
    }

    /// The archive that holds ENTRIES; nil for an IPA, which holds an app in
    /// its Payload folder, where the install takes it
    /// (CartoucheGameActions.installUnpacked).
    init?(entries: [CartoucheZipEntry]) {
        var found = Self.notAnIPA
        for entry in entries {
            let path = entry.name.split(separator: "/").filter { $0 != "." }
            if path.count > 1, path[0] == "Payload", path[1].hasSuffix(".app") { return nil }
            // Beside each file, the Finder packs what macOS keeps of it,
            // under the same name, in a folder of its own.
            guard let last = path.last, path[0] != "__MACOSX", !entry.isDirectory else { continue }
            let suffix = Self.suffix(of: String(last))
            if Self.apps.contains(suffix) {
                found = .packedIPA
            } else if found == .notAnIPA, Self.copies.contains(suffix) || path.suffix(2) == ["exefs", "main"] {
                // A package, or a dump, whose program is there (DUMP_MAIN in
                // the Builder's cheats.py): a mod that adds code of its own
                // keeps its files beside it, not the program.
                found = .gameCopy
            }
        }
        self = found
    }

    /// "nsp", of "Example Quest.NSP".
    private static func suffix(of name: String) -> String {
        (name as NSString).pathExtension.lowercased()
    }
}

/// The files another app opened Cartouche with, which the console installs
/// one at a time, in the order they came.
struct CartoucheOpenedFiles: Equatable {
    /// Those whose turn has yet to come.
    private(set) var waiting: [URL] = []
    /// The last one whose turn came.
    private var taken: URL?

    /// Takes the file at URL. Not twice: the player may open the same one
    /// again while it waits, or while Cartouche is INSTALLING it.
    mutating func add(_ url: URL, installing: Bool) {
        guard !waiting.contains(url), !installing || url != taken else { return }
        waiting.append(url)
    }

    /// The one whose turn it is, which waits no more.
    mutating func next() -> URL? {
        guard !waiting.isEmpty else { return nil }
        taken = waiting.removeFirst()
        return taken
    }
}
