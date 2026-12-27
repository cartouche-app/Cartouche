//
//  CartoucheStorageSaves.swift
//  Cartouche
//
//  A game's saves kept in step with its folder in the player's saves
//  folder, on a server Cartouche signed in to: the steps CartoucheSaveSync
//  decides, taken there. CartoucheSaveBackups takes them for each game,
//  while it plays and after it, when a game is installed and before it
//  starts; the storage tests take them against real servers
//  (launcher/StorageTests).
//
//  The game's folder holds its copies, "<game> [<title ID>]/<date>.zip",
//  and the newest ones only: after each copy that goes there, the oldest
//  beyond ten go, but for the copy just made, whatever its date, as
//  nxnative keeps the backup it just made. What another copy left half
//  written goes once it is an hour old, since another iPhone may still be
//  writing it. The game's folder is found by its title ID, whatever name is
//  before it, which a Mac gives after the game's app for the Mac.
//
//  Each copy names the version of the game installed here, in its zip's
//  comment: a newer version's copy never comes to an older game, nor is
//  put back on it, nor has the saves here go over it (CartoucheSaveSync).
//
//  Beside the copies, "<game> [<title ID>]/pso_user.tsv" holds the lines of
//  the lists of pipelines the game prepared on each device: those it lacks
//  come into the game's own as it is installed and before it starts, those
//  the game prepared since go there after it (CartoucheSaveSync's
//  keepPipelines). An older Cartouche, which looks at the copies only,
//  leaves it as it is.
//
//  Beside them too, "<game> [<title ID>]/mods", ".../cheats" and
//  ".../amiibo" hold the game's mods, its cheats and the amiibo its sheet
//  chose, which follow the player to their other devices with its saves,
//  when the sync is asked to (CartoucheKits): never from a copy of the
//  saves made while the game plays, which holds none of them. The player's
//  amiibo, every game's, go and come with the first game's of a round, in a
//  folder of their own beside the games', "Amiibo" (CartoucheKit.figures).
//
//  Cartouche Builder keeps the saves of the games played on a Mac in step
//  with the iPhone's saves folder on the same connection by this code too
//  (builder/mac, ConsoleSaves.swift), with what a Mac adds: a game started
//  from the Dock meanwhile keeps the saves it found (quiet), and saves the
//  Mac kept in step with another folder, unchanged since, are no news for
//  this one (leaving, CartoucheSaveSync.afterLeaving). The iPhone passes
//  neither.
//

import Foundation

/// A game's saves on this iPhone, and what to call their copies.
struct CartoucheSaveTarget: Hashable, Identifiable {
    /// What tells the game's saves apart: its bundle ID and data folder.
    let key: String
    let name: String
    let titleId: String?
    /// The game's Documents folder.
    let documents: URL
    /// The version of the game installed here, CFBundleShortVersionString,
    /// which each copy of its saves names: a copy of a newer one never
    /// comes (CartoucheSaveSync.heldBack). Nil when unknown, which holds
    /// nothing back.
    var gameVersion: String? = nil

    var id: String { key }
}

/// The newest copy of a game's saves, which a newer version of the game
/// wrote than the one here, waiting for the game's update: the versions,
/// as the game's sheet says them.
struct CartoucheSaveNewer: Codable, Hashable {
    /// The newest copy's.
    var copy: String
    /// The game's here.
    var game: String
}

/// A copy the player would put back, whose saves a newer version of the
/// game wrote than the one here.
struct CartoucheSaveNewerGame: LocalizedError, Equatable {
    let copy: String
    let game: String

    var errorDescription: String? { CartoucheText.savesPutBackNewer(copy, game) }
}

/// A game started meanwhile, on a Mac, from the Dock or the Finder: the
/// saves it found, or wrote if it was quit already, stay, and the copy that
/// would have come waits for the next sync (CartoucheSavesFolder's quiet).
struct CartoucheSavesBusy: LocalizedError, Equatable {
    var errorDescription: String? { CartoucheText.savesRunning }
}

/// A copy of a game's saves in the saves folder.
struct CartoucheSaveBackup: Hashable, Identifiable {
    let path: String
    let date: Date
    let size: UInt64

    var id: String { path }
}

/// What a sync did with a game's saves.
struct CartoucheSaveOutcome {
    var step: CartoucheSaveStep
    /// What is the same here and in the folder now, as far as this iPhone
    /// knows.
    var base: CartoucheSaveBase?
    /// The copy the saves here went to, as the newest one.
    var sent: String?
    /// The copy the saves here went to under a newer one, kept.
    var kept: String?
    /// The copy that came here.
    var fetched: String?
    /// The version of the game the newest copy names, newer than the
    /// game's here, when it held the copy back (CartoucheSaveSync.heldBack).
    var newer: String?
    /// What moved of the list of pipelines the game prepared, beside the
    /// copies (CartoucheSaveSync.keepPipelines).
    var pipelines = CartouchePipelinesMoved()
    /// What moved of the game's mods, cheats and amiibo, beside the copies
    /// (CartoucheKits).
    var kits = CartoucheKitsMoved()
    /// What moved of the player's amiibo, beside the games, when this sync
    /// was the round's first to keep the game's kits (CartoucheKit.figures).
    var figures = CartoucheKitsMoved()
}

/// The player's saves folder on a server signed in to, for a round of
/// syncs: one game after another.
final class CartoucheSavesFolder {
    let remote: CartoucheRemote
    /// The saves folder's path on the server.
    let path: String
    /// "<server ID>|<path>", the folder a base holds for.
    let place: String
    /// A folder of this iPhone's for the copies that come, unpacked there
    /// first.
    let scratch: URL
    /// The folders in the saves folder, listed once.
    private var gameFolders: Set<String>?
    /// The folder of the player's amiibo here (CartoucheAmiibo.store), which
    /// go and come with the first game's kits of the round; nil leaves them
    /// out, as the storage tests but their own do.
    let amiibo: URL?
    /// Whether the player's amiibo were kept in step in this round.
    private var amiiboKept = false

    init(remote: CartoucheRemote, path: String, place: String, scratch: URL, amiibo: URL? = nil) {
        self.remote = remote
        self.path = path
        self.place = place
        self.scratch = scratch
        self.amiibo = amiibo
    }

    /// The folder of a game's copies: "<game> [<title ID>]".
    static func folderName(_ target: CartoucheSaveTarget) -> String {
        var name = CartoucheStoragePath.fileName(target.name)
        if let titleId = target.titleId { name += " [\(titleId.uppercased())]" }
        return name
    }

    /// The folder of a game's copies: the one whose name ends with the
    /// game's "[<title ID>]", whatever the name before it, which a Mac gives
    /// after the game's app for the Mac, or an iPhone after its own; of two
    /// made before either was seen, the one holding the newest copy, which
    /// the Mac takes too (the Builder's MacSavesFolder.gameFolder); else the
    /// one Cartouche names, to make.
    private func gameFolder(of target: CartoucheSaveTarget) async throws -> String {
        let made = Self.folderName(target)
        guard let titleId = target.titleId else { return CartoucheStoragePath.join(path, made) }
        let found = try await folders().filter { CartoucheNaming.isSavesFolder($0, of: titleId) }.sorted()
        guard found.count > 1 else { return CartoucheStoragePath.join(path, found.first ?? made) }
        var chosen = found[0]
        var newest: Date?
        for name in found {
            let names = try await copyNames(in: CartoucheStoragePath.join(path, name))
            guard let last = names.last.flatMap(CartoucheSaveSync.date(inName:)) else { continue }
            if newest.map({ last > $0 }) ?? true {
                chosen = name
                newest = last
            }
        }
        return CartoucheStoragePath.join(path, chosen)
    }

    // MARK: Syncing

    /// Keeps TARGET's saves in step with the folder, from BASE, the last time
    /// both were the same (CartoucheSaveSync.step). FETCHING lets the newest
    /// copy come here, when the game is installed or about to start.
    /// On a Mac: LEAVING, for a BASE of another saves folder, has the saves
    /// unchanged since be no news here (CartoucheSaveSync.afterLeaving),
    /// saying whether their copy is still in the folder left, and a sync
    /// that moves nothing keeps that base for the next one; QUIET says, just
    /// before a copy takes the place of the saves, that the game still does
    /// not run (CartoucheSavesBusy). The iPhone passes neither. Saves a game
    /// wrote while the copy came, started from the Mac's Dock and quit in
    /// that time, stay too (CartoucheSavesBusy).
    /// REPLACING: the copy the saves here went to earlier in the same game,
    /// while it played, which the copy that goes now takes the place of
    /// when it is still the newest one there: one copy for each game.
    /// KITS: the game's mods, cheats and amiibo are kept in step too, from
    /// TARGET's Documents, never a copy of its saves (CartoucheKits), and,
    /// once a round, the player's amiibo (amiibo); KITPROGRESS hears the
    /// bytes of the game's that came, and of those to come.
    func sync(_ target: CartoucheSaveTarget, base given: CartoucheSaveBase?, fetching: Bool,
              leaving: (() -> Bool)? = nil, quiet: () -> Bool = { true },
              replacing: String? = nil, kits: Bool = false,
              kitProgress: ((UInt64, UInt64) -> Void)? = nil) async throws -> CartoucheSaveOutcome {
        let base = given?.place == place ? given : nil
        // The saves folder a Mac kept the game in step with before this one.
        let left = leaving != nil && given?.place != place ? given : nil
        let folder = try await gameFolder(of: target)
        let listed = try await files(in: folder)
        let names = Self.copyNames(in: listed)
        var here = CartoucheSaveSync.saves(in: target.documents)
        var newest = names.last.flatMap { name in
            CartoucheSaveSync.date(inName: name).map { CartoucheSaveCopy(name: name, date: $0) }
        }
        // What the base says of either side, read already.
        if let base, let content = base.content {
            if here?.look == base.look { here?.content = content }
            if newest?.name == base.copy { newest?.content = content }
        }
        var baseIsThere = base.map { names.contains($0.copy) } ?? false
        var step = CartoucheSaveSync.step(here: here, newest: newest, base: base, baseIsThere: baseIsThere, fetching: fetching)
        if step == .compare {
            if here != nil, here?.content == nil {
                here?.content = try CartoucheSaveSync.content(ofSavesIn: target.documents)
            }
            if let copy = newest, copy.content == nil {
                let archive = try await archive(of: CartoucheStoragePath.join(folder, copy.name))
                newest?.content = CartoucheSaveSync.content(of: archive.entries)
                newest?.comment = archive.comment
            }
            // The copy the saves here are those of is gone: they are kept
            // there first, unless the game that sent it only went on, on
            // another device, its next copy in the place of that one.
            if fetching, !baseIsThere, let base, let here, CartoucheSaveSync.unchanged(here, since: base) {
                baseIsThere = await CartoucheSaveSync.wentOn(base, newest: newest, names: names) { name in
                    try? await archive(of: CartoucheStoragePath.join(folder, name)).comment
                }
            }
            step = CartoucheSaveSync.step(here: here, newest: newest, base: base, baseIsThere: baseIsThere, fetching: fetching)
        }
        if let left, let leaving {
            step = CartoucheSaveSync.afterLeaving(step, left: left, here: here, newest: newest, fetching: fetching, leftThere: leaving)
        }
        // A game older than the newest copy's never takes it, nor puts its
        // saves over it: they go as a copy under it instead. The copy's
        // version is the base's when it is the base's copy, else its zip's
        // comment, read from its end.
        var held: String?
        if CartoucheSaveSync.needsCopyVersion(step), target.gameVersion != nil, let copy = newest, copy.content != "" {
            if let base, base.copy == copy.name {
                newest?.gameVersion = base.gameVersion
            } else {
                var comment = copy.comment
                if comment == nil {
                    let archive = try await archive(of: CartoucheStoragePath.join(folder, copy.name))
                    comment = archive.comment
                    if newest?.content == nil { newest?.content = CartoucheSaveSync.content(of: archive.entries) }
                }
                newest?.gameVersion = comment.flatMap(CartoucheSaveSync.gameVersion(inComment:))
            }
            let checked = CartoucheSaveSync.heldBack(step, copy: newest?.gameVersion, game: target.gameVersion)
            if checked != step {
                held = newest?.gameVersion
                step = checked
            }
        }

        // A sync that moves nothing keeps what a Mac knew of the folder it
        // left, for the next one.
        var outcome = CartoucheSaveOutcome(step: step, base: base ?? left)
        outcome.newer = held
        switch step {
        case .none, .compare:
            // Saves written again as they were: the base takes their look,
            // not to read them again next time.
            if let here, var same = base, here.look != same.look, here.content != nil, here.content == same.content {
                same.look = here.look
                outcome.base = same
            }
        case .same:
            if let here, let newest {
                outcome.base = CartoucheSaveBase(place: place, copy: newest.name, content: here.content ?? newest.content,
                                                 look: here.look, gameVersion: newest.gameVersion)
            }
        case .send:
            if let here {
                let name = CartoucheSaveSync.sendName(written: here.written, after: newest?.date)
                outcome.base = try await send(target, here, as: name, to: folder,
                                              replacing: replacing != nil && replacing == newest?.name ? replacing : nil, base: base)
                outcome.sent = name
            }
        case .keep:
            if let here {
                let (name, kept) = try await keep(target, here, under: newest, in: folder, names: names)
                outcome.base = kept
                outcome.kept = name
            }
        case .fetch, .keepAndFetch:
            guard let newest else { break }
            if step == .keepAndFetch, let here {
                outcome.kept = try await keep(target, here, under: newest, in: folder, names: names).name
            }
            outcome.base = try await fetch(newest, of: target, over: here, from: folder, quiet: quiet)
            outcome.fetched = newest.name
        }
        // The list of pipelines the game prepared, beside its copies, once
        // the game has a folder there: not from the copy of the saves made
        // while it plays, which holds none.
        if (try? await hasFolder(folder)) == true {
            let path = CartoucheStoragePath.join(folder, CartoucheSaveSync.pipelinesFile)
            let there = listed.first { $0.name == CartoucheSaveSync.pipelinesFile }?.size
            let remote = self.remote
            outcome.pipelines = await CartoucheSaveSync.keepPipelines(
                in: target.documents, there: there, fetching: fetching, quiet: quiet,
                read: { try await remote.read(path, limit: CartoucheSaveSync.pipelinesLimit) },
                write: { try await remote.write($0, to: path) })
        }
        if kits {
            let remote = self.remote
            do {
                // The kits' folders there, listed once.
                let there = try await hasFolder(folder) ? Set(try await remote.list(folder).filter(\.isFolder).map(\.name)) : []
                outcome.kits = await CartoucheKits.keep(in: target.documents, place: place, fetching: fetching, quiet: quiet,
                                                        progress: kitProgress) { kit in
                    CartoucheRemoteKit(remote: remote, path: CartoucheStoragePath.join(folder, kit.folderName),
                                       isThere: there.contains(kit.folderName))
                }
            } catch {
                outcome.kits.failure = error.localizedDescription
            }
            if outcome.kits.moved || outcome.kits.failure != nil {
                NSLog("[Cartouche] mods, cheats and amiibo of %@: %ld sent, %ld deleted there, %ld came, %ld deleted here, %ld without room%@",
                      target.name, outcome.kits.sent, outcome.kits.dropped, outcome.kits.fetched, outcome.kits.removed,
                      outcome.kits.noRoom, outcome.kits.failure.map { "; not through: " + $0 } ?? "")
            }
            if let amiibo, !amiiboKept {
                amiiboKept = true
                outcome.figures = await keepFigures(amiibo)
            }
        }
        return outcome
    }

    /// Keeps the player's amiibo, in STORE here, in step with the folder of
    /// them beside the games' there, "<saves folder>/Amiibo": what was added
    /// or removed on one side goes to the other, whatever game it is for,
    /// as amiibo never come under a game, but by a copy of their own
    /// (CartoucheKit.figures). Their names are never said: the journal
    /// hears how many moved, and why they did not, without a path.
    private func keepFigures(_ store: URL) async -> CartoucheKitsMoved {
        let kit = CartoucheKit.figures
        var moved = CartoucheKitsMoved()
        do {
            let there = CartoucheRemoteKit(remote: remote, path: CartoucheStoragePath.join(path, kit.folderName),
                                           isThere: try await folders().contains(kit.folderName))
            moved = try await CartoucheKits.keep(kit, folder: store, there: there, place: place, fetching: true, quiet: { true })
        } catch {
            let failed = error as NSError
            moved.failure = failed.domain + " " + String(failed.code)
        }
        if moved.moved || moved.failure != nil {
            NSLog("[Cartouche] the player's amiibo: %ld sent, %ld deleted there, %ld came, %ld deleted here%@",
                  moved.sent, moved.dropped, moved.fetched, moved.removed, moved.failure.map { "; not through: " + $0 } ?? "")
        }
        return moved
    }

    /// Puts the copy NAME back as TARGET's saves, as the player chose it: the
    /// saves here go to the folder first, unless it has them already, and
    /// the copy put back then goes there as the newest one, which the
    /// player's other iPhones take at their next start, rather than the one
    /// that was the newest. QUIET, on a Mac, as for a sync.
    func putBack(_ name: String, of target: CartoucheSaveTarget, base given: CartoucheSaveBase?,
                 quiet: () -> Bool = { true }) async throws -> CartoucheSaveOutcome {
        let base = given?.place == place ? given : nil
        let folder = try await gameFolder(of: target)
        var names = try await copyNames(in: folder)
        guard names.contains(name), let date = CartoucheSaveSync.date(inName: name) else {
            throw CartoucheStorageError(.copyUnreadable, CartoucheText.savesCopyUnreadable)
        }
        // A copy a newer version of the game wrote stays where it is, and so
        // do the saves here.
        if let game = target.gameVersion {
            let copy = try await archive(of: CartoucheStoragePath.join(folder, name))
            if let version = CartoucheSaveSync.gameVersion(inComment: copy.comment), CartoucheSaveSync.isNewer(version, than: game) {
                throw CartoucheSaveNewerGame(copy: version, game: game)
            }
        }
        var outcome = CartoucheSaveOutcome(step: .fetch, base: base)
        let replaced = CartoucheSaveSync.saves(in: target.documents)
        if let here = replaced, !(base.map { $0.look == here.look && names.contains($0.copy) } ?? false) {
            let sent = CartoucheSaveSync.sendName(written: here.written, after: names.last.flatMap(CartoucheSaveSync.date(inName:)))
            // The copy to put back stays, even the oldest one.
            _ = try await send(target, here, as: sent, to: folder, sparing: name)
            names = try await copyNames(in: folder)
            outcome.kept = sent
        }
        let fetched = try await fetch(CartoucheSaveCopy(name: name, date: date), of: target, over: replaced, from: folder, quiet: quiet)
        outcome.fetched = name
        outcome.base = fetched
        // The newest one already, or a copy of no save.
        guard name != names.last, let here = CartoucheSaveSync.saves(in: target.documents) else { return outcome }
        var put = here
        put.content = fetched.content
        let newest = CartoucheSaveSync.sendName(written: here.written, after: names.last.flatMap(CartoucheSaveSync.date(inName:)))
        outcome.base = try await send(target, put, as: newest, to: folder)
        outcome.sent = newest
        return outcome
    }

    /// TARGET's copies, the newest first.
    func copies(of target: CartoucheSaveTarget) async throws -> [CartoucheSaveBackup] {
        let folder = try await gameFolder(of: target)
        guard try await hasFolder(folder) else { return [] }
        return try await remote.list(folder).compactMap { item in
            guard !item.isFolder, let date = CartoucheSaveSync.date(inName: item.name) else { return nil }
            return CartoucheSaveBackup(path: CartoucheStoragePath.join(folder, item.name), date: date, size: item.size)
        }
        .sorted { $0.date > $1.date }
    }

    // MARK: Steps

    /// The names of the game's copies in FOLDER, the oldest first; none when
    /// the game has no folder yet.
    private func copyNames(in folder: String) async throws -> [String] {
        Self.copyNames(in: try await files(in: folder))
    }

    /// The names of the copies among FILES, the oldest first.
    private static func copyNames(in files: [CartoucheRemoteItem]) -> [String] {
        files.filter { CartoucheSaveSync.date(inName: $0.name) != nil }.map(\.name).sorted()
    }

    /// The files in the game's FOLDER; none when it has no folder yet.
    private func files(in folder: String) async throws -> [CartoucheRemoteItem] {
        guard try await hasFolder(folder) else { return [] }
        return try await remote.list(folder).filter { !$0.isFolder }
    }

    /// Whether the game's FOLDER is there: a game never copied has none, and
    /// some servers refuse to list a folder that is not.
    private func hasFolder(_ folder: String) async throws -> Bool {
        try await folders().contains(CartoucheStoragePath.name(folder))
    }

    /// The folders in the saves folder, listed once for the round.
    private func folders() async throws -> Set<String> {
        if let gameFolders { return gameFolders }
        let items = try await remote.list(path)
        let listed = Set(items.filter(\.isFolder).map(\.name))
        gameFolders = listed
        return listed
    }

    /// The zip's entries and comment of the copy at PATH, read from its end,
    /// without the rest of it.
    private func archive(of path: String) async throws -> CartoucheZipArchive {
        let source = try await remote.open(path)
        return try await CartoucheZip.archive(of: source)
    }

    /// Writes the saves HERE to NAME in FOLDER, then removes REPLACING, the
    /// copy it takes the place of, which it names with those that one took
    /// the place of, as BASE says, and the copies past the newest ones, but
    /// for this one and SPARING; the base it makes.
    private func send(_ target: CartoucheSaveTarget, _ here: CartoucheLocalSaves, as name: String, to folder: String,
                      sparing: String? = nil, replacing: String? = nil, base: CartoucheSaveBase? = nil) async throws -> CartoucheSaveBase {
        let content = try here.content ?? CartoucheSaveSync.content(ofSavesIn: target.documents)
        let replaced = replacing.map { CartoucheSaveSync.replaced($0, base: base) }
        let hasIt = try await hasFolder(folder)
        if !hasIt {
            try await remote.makeFolders(folder)
            gameFolders?.insert(CartoucheStoragePath.name(folder))
        }
        let upload = try await remote.create(CartoucheStoragePath.join(folder, name), size: nil)
        do {
            try await CartoucheSaveSync.writeZip(ofSavesIn: target.documents, to: upload, gameVersion: target.gameVersion,
                                                 replaced: replaced ?? [])
            try await upload.finish()
        } catch {
            await upload.cancel()
            throw error
        }
        if let replacing, replacing != name, replacing != sparing {
            do {
                try await remote.delete(CartoucheStoragePath.join(folder, replacing))
            } catch {
                NSLog("[Cartouche] cannot remove the copy %@ of %@ the new one replaces: %@", replacing, target.name,
                      error.localizedDescription)
            }
        }
        do {
            try await prune(folder, made: name, sparing: sparing)
        } catch {
            NSLog("[Cartouche] cannot remove old copies of %@: %@", target.name, error.localizedDescription)
        }
        return CartoucheSaveBase(place: place, copy: name, content: content, look: here.look, gameVersion: target.gameVersion,
                                 replaced: replaced)
    }

    /// Keeps the saves HERE in FOLDER as a copy of their own date, under
    /// NEWEST, the newer one there: the name it has, and the base it makes.
    /// A copy of that name there already is left as it is when it holds the
    /// same saves; else the copy takes the second before.
    private func keep(_ target: CartoucheSaveTarget, _ here: CartoucheLocalSaves, under newest: CartoucheSaveCopy?,
                      in folder: String, names: [String]) async throws -> (name: String, base: CartoucheSaveBase) {
        var saves = here
        let content = try here.content ?? CartoucheSaveSync.content(ofSavesIn: target.documents)
        saves.content = content
        var name = CartoucheSaveSync.keepName(written: here.written, under: newest?.date)
        var date = CartoucheSaveSync.date(inName: name) ?? here.written
        while names.contains(name) {
            let there = try await archive(of: CartoucheStoragePath.join(folder, name))
            if CartoucheSaveSync.content(of: there.entries) == content {
                return (name, CartoucheSaveBase(place: place, copy: name, content: content, look: here.look,
                                                gameVersion: CartoucheSaveSync.gameVersion(inComment: there.comment)))
            }
            date = date.addingTimeInterval(-1)
            name = CartoucheSaveSync.fileName(date)
        }
        let base = try await send(target, saves, as: name, to: folder)
        return (name, base)
    }

    /// Brings COPY here in place of TARGET's saves, HERE when the sync began,
    /// once it has come whole and reads as a copy of saves, and while the
    /// game is QUIET; the base it makes.
    private func fetch(_ copy: CartoucheSaveCopy, of target: CartoucheSaveTarget, over here: CartoucheLocalSaves?,
                       from folder: String, quiet: () -> Bool) async throws -> CartoucheSaveBase {
        let fileManager = FileManager.default
        let work = scratch.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: work) }
        let local = work.appendingPathComponent("copy.zip")
        let source = try await remote.open(CartoucheStoragePath.join(folder, copy.name))
        let sink = try CartoucheFileSink(local)
        var offset: UInt64 = 0
        while offset < source.size {
            let part = try await source.read(at: offset, count: Int(min(source.size - offset, 8 << 20)))
            guard !part.isEmpty else { throw CartoucheStorageError(.copyUnreadable, CartoucheText.savesCopyUnreadable) }
            try await sink.write(part)
            offset += UInt64(part.count)
        }
        try sink.close()

        // Every file of the copy, checked, before the saves here change.
        let file = try CartoucheFileSource(local)
        let archive = try await CartoucheZip.archive(of: file)
        let entries = archive.entries
        guard CartoucheSaveSync.holdsSavesOnly(entries) else {
            throw CartoucheStorageError(.copyUnreadable, CartoucheText.savesCopyUnreadable)
        }
        let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
        try await CartoucheZip.extract(file, entries: entries, into: unpacked, progress: nil)
        // The copy took its time: on a Mac, the game may have started, or
        // have been played and quit, its saves newer than the copy's.
        guard quiet(), CartoucheSaveSync.saves(in: target.documents)?.look == here?.look else { throw CartoucheSavesBusy() }
        try CartoucheSaveSync.replaceSaves(in: target.documents, with: unpacked,
                                           aside: work.appendingPathComponent("replaced", isDirectory: true))
        return CartoucheSaveBase(place: place, copy: copy.name, content: CartoucheSaveSync.content(of: entries),
                                 look: CartoucheSaveSync.saves(in: target.documents)?.look ?? "",
                                 gameVersion: CartoucheSaveSync.gameVersion(inComment: archive.comment))
    }

    /// Keeps the newest copies in FOLDER, MADE among them whatever its date,
    /// and SPARING too, and removes what a copy given up left over an hour
    /// ago.
    private func prune(_ folder: String, made: String, sparing: String?) async throws {
        let items = try await remote.list(folder).filter { !$0.isFolder }
        let stale = Date().addingTimeInterval(-3600)
        for item in items where item.name.hasSuffix(".partial") && (item.modified ?? .distantPast) < stale {
            try await remote.delete(CartoucheStoragePath.join(folder, item.name))
        }
        let others = items.map(\.name).filter { $0 != made && CartoucheSaveSync.date(inName: $0) != nil }.sorted(by: >)
        for name in others.dropFirst(CartoucheSaveSync.kept - 1) where name != sparing {
            try await remote.delete(CartoucheStoragePath.join(folder, name))
        }
    }
}

/// A game's mods, cheats or amiibo beside its copies, or the player's amiibo
/// beside the games, in the saves folder on a server Cartouche signed in to
/// (CartoucheKits).
final class CartoucheRemoteKit: CartoucheKitStore {
    let remote: CartoucheRemote
    /// The kit's folder there.
    let path: String
    /// Whether it is there: some servers refuse to list a folder that is
    /// not.
    private var isThere: Bool

    init(remote: CartoucheRemote, path: String, isThere: Bool) {
        self.remote = remote
        self.path = path
        self.isThere = isThere
    }

    func files() async throws -> [String: UInt64]? {
        guard isThere else { return nil }
        var files: [String: UInt64] = [:]
        for item in try await remote.list(path) where !item.isFolder {
            files[item.name] = item.size
        }
        return files
    }

    func makeFolder() async throws {
        try await remote.makeFolders(path)
        isThere = true
    }

    func read(_ name: String, limit: Int) async throws -> Data {
        try await remote.read(CartoucheStoragePath.join(path, name), limit: limit)
    }

    func create(_ name: String, size: UInt64?) async throws -> CartoucheKitUpload {
        CartoucheRemoteKitUpload(try await remote.create(CartoucheStoragePath.join(path, name), size: size))
    }

    func open(_ name: String) async throws -> CartoucheByteSource {
        try await remote.open(CartoucheStoragePath.join(path, name))
    }

    func delete(_ name: String) async throws {
        try await remote.delete(CartoucheStoragePath.join(path, name))
    }
}

/// A file being written beside a game's copies, for its mods or cheats.
private final class CartoucheRemoteKitUpload: CartoucheKitUpload {
    let upload: CartoucheRemoteUpload

    init(_ upload: CartoucheRemoteUpload) {
        self.upload = upload
    }

    func write(_ data: Data) async throws {
        try await upload.write(data)
    }

    func finish() async throws {
        try await upload.finish()
    }

    func cancel() async {
        await upload.cancel()
    }
}
