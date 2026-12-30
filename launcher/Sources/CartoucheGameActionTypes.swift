//
//  CartoucheGameActionTypes.swift
//  Cartouche
//
//  What the game actions (CartoucheGameActions.swift) work with: why an
//  install or a signing failed, the room an install takes, the mark of a
//  game to sign again whole, the game files an install brings, the items of
//  the IPA a copy writes, nxnative's switch for its settings screen, a
//  game's preferences, and a progress let through to the screen once per
//  thousandth.
//

import Foundation

/// Why an IPA could not be installed, as LiveContainer's Apps tab says it,
/// with its kind for the measurements.
struct CartoucheInstallError: LocalizedError, CartoucheDescribedError {
    enum Kind: String {
        case noAppBundle, infoPlistUnreadable, appUnreadable, gameRunning
        /// A file chosen for a game, or opened from another app, that is no
        /// IPA, and what it is instead (CartoucheImportedFile, decision 260).
        case gameCopy, packedIPA, notAnIPA
        /// An IPA picked in Files or opened from another app that Cartouche
        /// may not read.
        case ipaUnreadable
        /// An IPA that ends early, or whose file changed since it was packed
        /// (CartoucheZipError).
        case damagedIPA
        /// An IPA built without its game files, whose image Cartouche did not
        /// find, or found another than the one it was built with.
        case gameFilesMissing, gameFilesMismatch
        /// The file the player chose in Files for its game files, from the
        /// message of one of those: not their image, or another than the
        /// one it was built with; or one Cartouche could not open (decision
        /// 238).
        case chosenGameFilesMismatch, chosenGameFilesUnreadable
    }

    let kind: Kind
    var message: String?
    /// The install whose romfs.img the player may choose in Files, from the
    /// message: one of an IPA built without its game files (decision 238).
    var gameFiles: CartoucheInstallQuestion.Source?
    /// What kept a file from being read, for the report and the
    /// measurements: the error of the one the player chose.
    var underlying: Error?

    init(_ kind: Kind, message: String? = nil, gameFiles: CartoucheInstallQuestion.Source? = nil, underlying: Error? = nil) {
        self.kind = kind
        self.message = message
        self.gameFiles = gameFiles
        self.underlying = underlying
    }

    /// The file NAME is no IPA, but FILE. UNDERLYING says how Cartouche
    /// found out, for the report.
    init(_ file: CartoucheImportedFile, name: String, underlying: Error? = nil) {
        let kind: Kind
        switch file {
        case .gameCopy: kind = .gameCopy
        case .packedIPA: kind = .packedIPA
        case .notAnIPA: kind = .notAnIPA
        }
        self.init(kind, message: file.message(for: name), underlying: underlying)
    }

    /// What CartoucheZip said of the file NAME, which it could not unpack, in
    /// the player's words: ZIP's own are for the report.
    init(_ zip: CartoucheZipError, name: String) {
        if zip.kind == .damaged {
            self.init(.damagedIPA, underlying: zip)
        } else {
            self.init(.notAnIPA, name: name, underlying: zip)
        }
    }

    /// Whether its message offers the guide, How to get a game
    /// (CartoucheImportedFile).
    var leadsToGuide: Bool { CartoucheImportedFile(rawValue: kind.rawValue)?.leadsToGuide == true }

    var errorDescription: String? {
        if let message { return message }
        switch kind {
        case .ipaUnreadable: return "lc.appList.ipaAccessError".loc
        case .damagedIPA: return CartoucheText.installDamagedIPA
        case .noAppBundle: return "lc.appList.bundleNotFondError".loc
        case .infoPlistUnreadable: return "lc.appList.infoPlistCannotReadError".loc
        case .appUnreadable: return "lc.appList.appInfoInitError".loc
        case .gameRunning, .gameCopy, .packedIPA, .notAnIPA, .gameFilesMissing, .gameFilesMismatch, .chosenGameFilesMismatch,
             .chosenGameFilesUnreadable: return nil
        }
    }

    var failureKind: String { kind.rawValue }
    var failureCause: CartoucheFailure.Cause {
        switch kind {
        case .gameRunning: return .gameRunning
        case .gameFilesMissing, .gameFilesMismatch, .chosenGameFilesMismatch: return .fileMissing
        case .ipaUnreadable, .damagedIPA, .chosenGameFilesUnreadable: return .fileUnreadable
        case .gameCopy, .packedIPA, .notAnIPA: return .notAnIPA
        default: return .notAnApp
        }
    }
    var underlyingError: Error? { underlying }
}

/// The room an install takes on this iPhone.
struct CartoucheInstallRoom {
    /// What the game's signature and iOS take meanwhile, besides.
    private static let margin: UInt64 = 512 << 20
    /// How long an install waits, each time the disk is full, for iOS to
    /// free what it counted as free (CartouchePatientFile).
    #if CARTOUCHE_HARNESS
    /// In the launcher's harness, as a test sets it.
    static var patience: TimeInterval { HarnessLC.patience }
    #else
    static let patience: TimeInterval = 10
    #endif

    /// What it writes: the files of the IPA, which take more than the IPA
    /// itself, and the image of the game files, when one comes.
    let bytes: UInt64
    /// The IPA was picked in Files or opened from another app, rather than
    /// taken from the player's storage or from Cartouche Cloud.
    let isImport: Bool

    init(for entries: [CartoucheZipEntry], gameFiles: UInt64 = 0, isImport: Bool = false) {
        let (sum, overflow) = CartoucheZip.unpackedSize(of: entries).addingReportingOverflow(gameFiles)
        bytes = overflow ? .max : sum
        self.isImport = isImport
    }

    var needed: Int64 { Int64(clamping: min(bytes, .max - Self.margin) + Self.margin) }

    /// This iPhone has FREE bytes, fewer than the install takes.
    func shortage(free: Int64, underlying error: Error? = nil) -> CartoucheStorageError {
        let needed = CartoucheText.storageAmount(bytes: needed)
        let free = CartoucheText.storageAmount(bytes: free)
        return CartoucheStorageError(.noSpaceHere, isImport ? CartoucheText.installNoSpace(needed: needed, free: free)
            : CartoucheText.installFromStorageNoSpace(needed: needed, free: free), underlying: error)
    }

    /// The disk was full, with ERROR, once the install had written FRACTION
    /// of its files: this iPhone has that much room, and no more, whatever
    /// iOS counted as free.
    func shortage(written fraction: Double, underlying error: Error) -> CartoucheStorageError {
        shortage(free: Int64(min(max(fraction, 0), 1) * Double(min(bytes, 1 << 60))), underlying: error)
    }
}

/// LiveContainer did not sign a game whole: its words, as it said them in
/// the player's language, for the report, and why, in names
/// (CartoucheGameSigning).
struct CartoucheSigningError: LocalizedError, CartoucheDescribedError {
    let message: String
    let failure: CartoucheGameSigning.Failure

    init(_ message: String, failure: CartoucheGameSigning.Failure) {
        self.message = message
        self.failure = failure
    }

    var errorDescription: String? { message }
    var failureKind: String { failure.reason.rawValue }
    var failureCause: CartoucheFailure.Cause { failure.reason.cause }
    var underlyingError: Error? { nil }
}

extension LCAppInfo {
    /// Why this copy of the game is to be signed again, whole, as it starts
    /// next, in LCAppInfo.plist with LiveContainer's own settings of the
    /// game: LiveContainer did not sign it whole as it was installed or as
    /// it started (the reason's name, CartoucheGameSigning.Reason), iOS
    /// refused its signature as it started ("codeSignature"), or the player
    /// asked to ("asked"). Play signs it again, whole, once, and the mark
    /// goes (CartoucheGameActions.signWhole). A new install of the game has
    /// none, unless its own signing failed.
    var cartoucheSigningFailure: String? {
        get { info()?["CartoucheSigningFailure"] as? String }
        set {
            guard let info = info(), info["CartoucheSigningFailure"] as? String != newValue else { return }
            info["CartoucheSigningFailure"] = newValue
            save()
        }
    }
}

/// The image of its game files an install brings, for an IPA nxnative built
/// without them (CartoucheRomfs): none for an IPA that holds them, or when
/// the game's Documents holds the image.
struct CartoucheGameFiles {
    /// The image the installed copy of the game holds in its app, which
    /// goes over to the new one.
    var kept: URL?
    /// The image copied into the app after the IPA, and the one it must be.
    var copied: (source: CartoucheByteSource, needed: CartoucheRomfsIdentity)?

    var copiedSize: UInt64 { copied?.source.size ?? 0 }
}

/// A folder, file or link of an installed game's bundle, as it goes into the
/// IPA Cartouche copies to the games folder.
struct CartoucheExportedItem: Hashable {
    enum Kind: Hashable { case folder, file, link }

    /// Its path in the IPA; a folder's ends with "/".
    let name: String
    let url: URL
    let kind: Kind
    let size: UInt64
    let mode: UInt32
    let date: Date
}

/// nxnative's switch for its settings screen, in a game's Documents/env.txt
/// (main.m reads it before the game starts). Cartouche keeps every other
/// line of the file.
enum CartoucheStartSwitch {
    static let key = "DM_LAUNCHER"
    static let note = "# Cartouche: Play starts the game at once; Game settings shows the settings screen first."

    static func write(showingSettings: Bool, home: URL) throws {
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let file = documents.appendingPathComponent("env.txt")
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        var lines = old.components(separatedBy: .newlines).filter { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return !trimmed.hasPrefix(key + "=") && trimmed != note
        }
        while lines.last?.isEmpty == true {
            lines.removeLast()
        }
        if !showingSettings {
            lines += [note, key + "=0"]
        }
        let text = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        guard text != old else { return }
        if text.isEmpty {
            try? FileManager.default.removeItem(at: file)
            return
        }
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
    }
}

/// A game's preferences, opened as LiveContainer's own Preferences page for
/// a data folder opens them (LCAppPreferenceView.swift): the game's domain
/// in its data folder, through cfprefsd, where the game's standard defaults
/// point (LiveContainer's NSUserDefaults.m). Going through cfprefsd as the
/// game does, neither side reads a stale copy.
final class CartoucheGamePreferences: CartoucheGameChoices, CartouchePrewarmChoices {
    private let defaults: UserDefaults

    init?(domain: String, home: URL) {
        // cfprefsd writes the game's file there; the game makes it at its
        // first start.
        try? FileManager.default.createDirectory(at: home.appendingPathComponent("Library/Preferences", isDirectory: true),
                                                 withIntermediateDirectories: true)
        guard let defaults = UserDefaults()._init(withSuiteName: domain, container: home) else { return nil }
        self.defaults = defaults
    }

    func string(forKey key: String) -> String? {
        defaults.object(forKey: key) as? String
    }

    func data(forKey key: String) -> Data? {
        defaults.data(forKey: key)
    }

    func set(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
        // Play quits Cartouche for the game at once: the change reaches
        // cfprefsd first.
        defaults.synchronize()
    }

    func flag(forKey key: String) -> Bool? {
        defaults.object(forKey: key) as? Bool
    }

    func setFlag(_ value: Bool?, forKey key: String) {
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
        defaults.synchronize()
    }
}

/// Lets a progress through to the screen once per thousandth: unpacking
/// reports every block it writes, from another thread.
final class CartoucheProgressRelay: @unchecked Sendable {
    private let lock = NSLock()
    private var last = -1

    func changed(_ fraction: Double) -> Bool {
        let step = Int(fraction * 1000)
        lock.lock()
        defer { lock.unlock() }
        guard step != last else { return false }
        last = step
        return true
    }
}
