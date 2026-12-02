//
//  CartoucheModCode.swift
//  Cartouche
//
//  A mod's code. A mod that changes the game's code has, beside its romfs
//  folder, an Atmosphère exefs folder of code plugins, subsdk<N>, as mods
//  built on exlaunch have, and the main.npdm that describes them. nxnative
//  runs them on a Mac only: iOS runs only the code signed with the game,
//  and nxnative leaves them out there (dm/host/hle_exl.c). On a Mac, its
//  host loads them once its scripts/prepare_mod.py rewrote them into the
//  mod's exefs/nxnative/, whenever the mod's romfs folder is on the line of
//  the mods (CartoucheMods), before the game's sdk, in the order of the
//  mods and of their numbers. A mod whose exefs holds the game's main, its
//  own code in place of the game's, or any other module, is refused there:
//  nxnative runs none.
//
//  The rewrite does not depend on the game: the script leaves the game's
//  profile out (DM_GAME), so nothing of a game's build reaches a plugin. It
//  depends on nxnative's rewriter, whose output the game's own host reads:
//  Cartouche Builder rewrites a mod with the rewriter of the nxnative that
//  built the game's app, which its Info.plist names (DMCommit), through the
//  builder's engine (builder/cartouche_builder/modcode.py), and again once
//  the game is built anew (BuilderKit, MacModCode.swift). What a mod was
//  prepared for is kept beside what nxnative wrote, hidden, and why it was
//  not, beside the mod, hidden too: neither follows the mod to the player's
//  other devices, nor does anything nxnative wrote (CartoucheKits), as each
//  Mac prepares it for its own build of the game.
//
//  Platform-independent: tested on its own by launcher/Package.swift; the
//  console on the Mac shows it on the game's Mods page.
//

import Foundation

/// Where a game's mods are played: whether a mod's code may run there.
public enum CartoucheModsHost: Hashable, Sendable {
    /// An iPhone or an iPad: no mod's code runs.
    case iOS
    /// A Mac, whose game's app was built by nxnative's commit BUILD
    /// (DMCommit); nil when it does not say.
    case mac(build: String?)

    var runsCode: Bool {
        if case .mac = self { return true }
        return false
    }

    var build: String? {
        if case .mac(let build) = self { return build }
        return nil
    }
}

/// A mod's code, as its exefs folder holds it.
public struct CartoucheModCodeFiles: Hashable, Sendable {
    /// Its plugins, subsdk<N>, in the order nxnative loads them.
    public var plugins: [String]
    /// The code nxnative never runs: main, the game's own replaced, and any
    /// other module.
    public var refused: [String]
}

/// Where a mod's code is on a Mac.
public enum CartoucheModCodeState: Hashable, Sendable {
    /// Prepared for the game's build: its plugins, how many.
    case prepared(Int)
    /// To prepare before the game starts: never prepared, or for another
    /// build of the game.
    case toPrepare(Int)
    /// Not prepared for the game's build: why, as the builder said it.
    case failed(String)

    public var isPrepared: Bool {
        if case .prepared = self { return true }
        return false
    }
}

public enum CartoucheModCode {
    /// The mod's folder of code, beside its romfs.
    static let exefsName = "exefs"
    /// Where nxnative's prepare_mod.py writes the plugins rewritten, in it.
    public static let preparedName = "nxnative"
    /// What the plugins were prepared for, beside them.
    static let stampName = ".cartouche.json"
    /// Why they were not, in the mod's folder.
    static let failureName = ".cartouche-code.json"
    /// The file that describes the plugins, which nxnative does not run.
    static let descriptionName = "main.npdm"

    /// Whether NAME is a plugin nxnative runs: subsdk and its number, in
    /// fewer than 16 characters (hle_exl.c, prepare_mod.py).
    public static func isPlugin(_ name: String) -> Bool {
        guard name.hasPrefix("subsdk"), name.count < 16 else { return false }
        let number = name.dropFirst(6)
        return !number.isEmpty && number.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// The order nxnative loads PLUGINS in: by their numbers.
    static func ordered(_ plugins: [String]) -> [String] {
        plugins.sorted { left, right in
            let a = Int(left.dropFirst(6)) ?? 0
            let b = Int(right.dropFirst(6)) ?? 0
            return a == b ? left < right : a < b
        }
    }

    /// The code in an exefs folder of NAMES, the files at its top: nil when
    /// there is none, as in one that holds only main.npdm.
    public static func classify(_ names: [String]) -> CartoucheModCodeFiles? {
        var plugins: [String] = []
        var refused: [String] = []
        for name in Set(names) where !name.hasPrefix(".") && !CartoucheMods.isJunk([Substring(name)]) {
            if isPlugin(name) {
                plugins.append(name)
            } else if name.lowercased() != descriptionName {
                refused.append(name)
            }
        }
        guard !plugins.isEmpty || !refused.isEmpty else { return nil }
        return CartoucheModCodeFiles(plugins: ordered(plugins), refused: refused.sorted())
    }

    /// The exefs folder of the mod in MOD, in any letter case.
    static func exefs(of mod: URL) -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: mod.path)) ?? []
        guard let found = names.first(where: { $0 == exefsName }) ?? names.first(where: { $0.lowercased() == exefsName }) else {
            return nil
        }
        var isFolder: ObjCBool = false
        let url = mod.appendingPathComponent(found, isDirectory: true)
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue ? url : nil
    }

    /// The code of the mod in MOD: nil without any.
    public static func files(of mod: URL) -> CartoucheModCodeFiles? {
        guard let exefs = exefs(of: mod) else { return nil }
        let fileManager = FileManager.default
        let names = ((try? fileManager.contentsOfDirectory(atPath: exefs.path)) ?? []).filter { name in
            var isFolder: ObjCBool = false
            return fileManager.fileExists(atPath: exefs.appendingPathComponent(name).path, isDirectory: &isFolder) && !isFolder.boolValue
        }
        return classify(names)
    }

    /// Whether PARTS, a path in a mod's folder, is in what nxnative wrote
    /// there for this Mac: exefs/nxnative/, or exefs/nxnative.tmp/ while it
    /// writes it.
    public static func isPrepared(_ parts: [Substring]) -> Bool {
        parts.count >= 2 && parts[0].lowercased() == exefsName
            && (parts[1] == Substring(preparedName) || parts[1] == Substring(preparedName + ".tmp"))
    }

    // MARK: Prepared, or not

    private struct Stamp: Codable {
        var schema = 1
        /// The game's build it was prepared for, its app's DMCommit.
        var build: String?
        /// The nxnative whose rewriter prepared it.
        var nxnative: String?
        /// Each plugin, by name: the SHA-256 of its bytes.
        var plugins: [String: String]
        var prepared: Date
    }

    private struct Failure: Codable {
        var schema = 1
        var build: String?
        var message: String
        var failed: Date
    }

    /// Where the mod in MOD's code is, for the game's BUILD: nil for a mod
    /// with no plugin.
    public static func state(of mod: URL, build: String?) -> CartoucheModCodeState? {
        guard let code = files(of: mod), !code.plugins.isEmpty, let exefs = exefs(of: mod) else { return nil }
        let prepared = exefs.appendingPathComponent(preparedName, isDirectory: true)
        if let data = try? Data(contentsOf: prepared.appendingPathComponent(stampName)),
           let stamp = try? JSONDecoder.cartoucheModCode.decode(Stamp.self, from: data), stamp.build == build,
           stamp.plugins == hashes(code.plugins, in: exefs),
           code.plugins.allSatisfy({ hasOutput($0, in: prepared) }) {
            return .prepared(code.plugins.count)
        }
        if let data = try? Data(contentsOf: mod.appendingPathComponent(failureName)),
           let failure = try? JSONDecoder.cartoucheModCode.decode(Failure.self, from: data), failure.build == build {
            return .failed(failure.message)
        }
        return .toPrepare(code.plugins.count)
    }

    /// What the host reads of a plugin NAME rewritten, in PREPARED
    /// (hle_exl.c): its image and its table of fixups.
    static func hasOutput(_ name: String, in prepared: URL) -> Bool {
        let fileManager = FileManager.default
        return fileManager.isReadableFile(atPath: prepared.appendingPathComponent(name + ".patched.bin").path)
            && fileManager.isReadableFile(atPath: prepared.appendingPathComponent(name + ".fixups.tsv").path)
    }

    /// The SHA-256 of each of PLUGINS, in EXEFS, by name.
    static func hashes(_ plugins: [String], in exefs: URL) -> [String: String] {
        var hashes: [String: String] = [:]
        for plugin in plugins {
            guard let data = try? Data(contentsOf: exefs.appendingPathComponent(plugin)) else { continue }
            hashes[plugin] = CartoucheKits.hash(data)
        }
        return hashes
    }

    /// Notes that the mod in MOD's plugins were prepared for the game's
    /// BUILD, by the rewriter of nxnative's NXNATIVE: once nxnative wrote
    /// them.
    public static func markPrepared(_ mod: URL, build: String?, nxnative: String?, now: Date = Date()) throws {
        guard let code = files(of: mod), let exefs = exefs(of: mod) else { return }
        let prepared = exefs.appendingPathComponent(preparedName, isDirectory: true)
        let stamp = Stamp(build: build, nxnative: nxnative, plugins: hashes(code.plugins, in: exefs), prepared: now)
        try JSONEncoder.cartoucheModCode.encode(stamp).write(to: prepared.appendingPathComponent(stampName), options: .atomic)
        try? FileManager.default.removeItem(at: mod.appendingPathComponent(failureName))
    }

    /// Notes why the mod in MOD's plugins were not prepared for the game's
    /// BUILD: MESSAGE, which the Mods page shows.
    public static func markFailed(_ mod: URL, build: String?, message: String, now: Date = Date()) throws {
        let failure = Failure(build: build, message: message, failed: now)
        try JSONEncoder.cartoucheModCode.encode(failure).write(to: mod.appendingPathComponent(failureName), options: .atomic)
    }

    // MARK: The game's build

    /// The nxnative commit that built the Mac app at APP, as its Info.plist
    /// says it (DMCommit, dm/mac/pack_app.py): nil when it does not.
    public static func build(ofApp app: URL) -> String? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let info = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              let commit = info["DMCommit"] as? String else { return nil }
        let trimmed = commit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private extension JSONEncoder {
    static var cartoucheModCode: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    static var cartoucheModCode: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
