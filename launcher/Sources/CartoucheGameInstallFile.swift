//
//  CartoucheGameInstallFile.swift
//  Cartouche
//
//  The install of an IPA on the iPhone, picked in Files or opened with
//  Cartouche from another app, and the image of the game files an IPA built
//  without them needs, wherever it comes from (CartoucheRomfs): steps of the
//  game actions (CartoucheGameActions.swift), in a file of their own, as a
//  file over 1,400 lines grows no longer (decision 198).
//
//  When Cartouche finds no image, or not the one, its message offers Choose
//  the romfs.img: the player picks it in Files, and the install starts again
//  with it, read in place, checked before anything is unpacked (decision
//  238). An IPA picked in Files comes without its folder, which Cartouche
//  may not read, so that the image beside it there was out of reach, and
//  players tried the same IPA again and again.
//
//  A file that is no IPA says what it is, and what to do with it (decision
//  260, CartoucheImportedFile): the player's copy of a game at once, by its
//  name; any other before anything is unpacked. Its message leads to the
//  guide, How to get a game.
//

import Foundation

extension CartoucheGameActions {
    // MARK: Install from a file

    /// Installs the IPA the player picked or opened Cartouche with, read in
    /// place: a game's IPA is too large to copy first, so the access the
    /// picker granted stays open until the end. ASKED: the player said to
    /// install it on an iPhone whose GPU nxnative refuses. On such a GPU, its
    /// build is read first, as the install's first check: one that converts
    /// the BC-compressed textures installs without asking, as a game Cartouche
    /// Cloud built from nxnative-nobc, which a player with an iPhone 13
    /// downloaded from the site, was asked of (26 November). CHOSEN: the
    /// image of its game files the player chose in Files, for an IPA built
    /// without them, read in place too.
    func install(_ url: URL, gameFiles chosen: URL? = nil, asked: Bool = false) {
        guard work == nil else { return }
        if let file = CartoucheImportedFile(name: url.lastPathComponent) {
            refuse(url, CartoucheInstallError(file, name: url.lastPathComponent))
            return
        }
        guard asked || CartoucheDevice.supportsBCTextureCompression else {
            work = CartoucheGameWork(kind: .installing, name: url.deletingPathExtension().lastPathComponent,
                                     step: CartoucheText.installChecking, fraction: nil, stage: "checking")
            checking = Task {
                let accessing = url.startAccessingSecurityScopedResource()
                await bring(url)
                let read = await Self.bcConversion(ofIPA: url)
                if accessing { url.stopAccessingSecurityScopedResource() }
                // Stopped: its card is gone, and another install may be on.
                guard !Task.isCancelled else { return Self.removeIfInbox(url) }
                checking = nil
                work = nil
                // No game to ask about.
                if let refusal = read.refusal { return refuse(url, refusal) }
                install(url, converted: read.apis, titleId: read.titleId, chosen: chosen, asked: false)
            }
            return
        }
        install(url, converted: nil, titleId: nil, chosen: chosen, asked: asked)
    }

    /// Takes the file at URL, which another app opened Cartouche with, as
    /// AirDrop or Files does. The console installs it (installOpenedFile)
    /// once what is over it has gone: the player saw neither the install nor
    /// its message under the guide, a game's sheet or the System page.
    func open(_ url: URL) {
        openedFiles.add(url, installing: work != nil)
    }

    /// Installs the next file another app opened Cartouche with, as one
    /// picked in Files. While something is under way, or its message is
    /// there to read, the file waits: it was forgotten without a word.
    func installOpenedFile() {
        guard work == nil, notice == nil, let url = openedFiles.next() else { return }
        install(url)
    }

    /// Tells the player that the file at URL, chosen for a game, is no IPA,
    /// as ERROR says it: nothing of it is installed, and the copy iOS may
    /// have made of it goes, as after an install.
    private func refuse(_ url: URL, _ error: CartoucheInstallError) {
        installing = ("file", nil)
        facts = Self.facts(of: url)
        Self.removeIfInbox(url)
        fail(.install, CartoucheText.installFailed, error: error)
    }

    /// What the report says of the file at URL the player chose for a game.
    private static func facts(of url: URL) -> [CartoucheReport.Fact] {
        [.init("IPA", url.lastPathComponent), .init("From", "a file on this iPhone")]
    }

    /// The player chose IMAGE in Files for the romfs.img of SOURCE, from the
    /// message of its install, which found none or not the one: the install
    /// starts again with it, past the question it may have asked first.
    /// Cartouche Cloud builds none apart.
    func install(_ source: CartoucheInstallQuestion.Source, gameFiles image: URL) {
        CartoucheReports.note(CartoucheInstallQuestion(source: source).name + ": its game files chosen in Files")
        switch source {
        case .file(let url): install(url, gameFiles: image, asked: true)
        case .stored(let game): install(stored: game, gameFiles: image, asked: true)
        case .cloud: break
        }
    }

    /// Installs the IPA at URL, whose build converts the BC-compressed
    /// textures of CONVERTED, of the game TITLEID, as read before (startsNow),
    /// with the image of its game files CHOSEN, if the player chose one.
    private func install(_ url: URL, converted: CartoucheBCConversion.APIs?, titleId: String?, chosen: URL?, asked: Bool) {
        guard work == nil, startsNow(CartoucheInstallQuestion(source: .file(url)), converted: converted, titleId: titleId,
                                     answered: asked) else { return }
        installing = ("file", nil)
        facts = Self.facts(of: url)
        let model = DataManager.shared.model
        guard model.multiLCStatus != 2 else {
            fail(.install, CartoucheText.installFailed, message: "lc.appList.manageInPrimaryTip".loc, cause: .notPrimary)
            Self.removeIfInbox(url)
            return
        }
        let accessing = url.startAccessingSecurityScopedResource()
        // Over the console at once, as the picker goes, and checked off the
        // main thread: a file on a USB drive, a server in Files or iCloud
        // Drive takes a moment to answer, and so does iOS to say how much
        // room it can make.
        work = CartoucheGameWork(kind: .installing, name: url.deletingPathExtension().lastPathComponent,
                                 step: CartoucheText.installChecking, fraction: nil, stage: "checking")
        checking = Task {
            do {
                await bring(url)
                try Task.checkCancellation()
                let source = try await Self.source(ofIPA: url)
                try Task.checkCancellation()
                facts.insert(.init("IPA size", CartoucheReport.bytes(Int64(clamping: source.size))), at: 1)
                let entries = try await Self.entries(of: source, name: url.lastPathComponent)
                // An IPA built without its game files takes their image from
                // beside it, when Cartouche may read its folder.
                let gameFiles = try await planLocalGameFiles(ofIPA: url, source, entries: entries, chosen: chosen, model: model)
                let room = CartoucheInstallRoom(for: entries, gameFiles: gameFiles.copiedSize, isImport: true)
                try await check(room)
                try Task.checkCancellation()
                checking = nil
                installChecked(url, source, entries: entries, accessing: accessing, into: model, gameFiles: gameFiles, room: room)
            } catch {
                if accessing { url.stopAccessingSecurityScopedResource() }
                // Stopped: its card is gone, and another install may be on.
                guard !Task.isCancelled else { return Self.removeIfInbox(url) }
                checking = nil
                // The copy iOS made of a file from another app goes here
                // too: each try left one more, as large as the IPA. It stays
                // when the message offers to try it again, with its game
                // files (decision 238).
                if Self.gameFiles(of: error) == nil { Self.removeIfInbox(url) }
                fail(.install, CartoucheText.installFailed, error: Self.inWords(error, name: url.lastPathComponent))
                work = nil
            }
        }
    }

    /// Unpacks the IPA at URL, read from SOURCE and checked, whose ENTRIES
    /// take ROOM, and installs the game it holds, with the image of its game
    /// files GAMEFILES brings, if it needs one.
    private func installChecked(_ url: URL, _ source: CartoucheByteSource, entries: [CartoucheZipEntry], accessing: Bool,
                                into model: SharedModel, gameFiles: CartoucheGameFiles, room: CartoucheInstallRoom) {
        if var unpacking = work {
            unpacking.step = CartoucheText.installUnpacking
            unpacking.fraction = 0
            unpacking.stage = "unpacking"
            work = unpacking
        }
        beginTransfer()
        transfer = Task {
            do {
                let builtAt = CartoucheBuildTime(of: CartoucheStoredGames.infoPlistEntry(in: entries))
                let (app, signing) = try await installUnpacked(into: model, builtAt: builtAt, room: room,
                                                               keeping: gameFiles.kept) { folder, whole in
                    // The IPA's part of the progress, and the image's.
                    let (progress, copying) = Self.split(whole, ipa: CartoucheZip.unpackedSize(of: entries),
                                                         gameFiles: gameFiles.copiedSize)
                    // A stop ends it between two blocks of a file.
                    try await CartoucheZip.extract(source, entries: entries, into: folder, progress: progress,
                                                   patience: CartoucheInstallRoom.patience)
                    if let copied = gameFiles.copied, let copying {
                        try await copyGameFiles(copied, into: folder, progress: copying)
                    }
                }
                await fetchSaves(of: app)
                finishInstall(app, signing: signing, from: "file")
            } catch {
                if stopped {
                    tellStopped()
                } else {
                    fail(.install, CartoucheText.installFailed, error: Self.inWords(error, name: url.lastPathComponent))
                }
            }
            if accessing { url.stopAccessingSecurityScopedResource() }
            Self.removeIfInbox(url)
            endTransfer()
        }
    }

    /// ERROR, in the player's words when it is CartoucheZip's, of the file
    /// NAME, which it could not unpack.
    nonisolated private static func inWords(_ error: Error, name: String) -> Error {
        (error as? CartoucheZipError).map { CartoucheInstallError($0, name: name) } ?? error
    }

    /// The entries of the IPA NAME, open in SOURCE, that an install unpacks
    /// (CartouchePipelineArchive); throws for an archive that is none,
    /// before anything of it is unpacked.
    nonisolated private static func entries(of source: CartoucheByteSource, name: String) async throws -> [CartoucheZipEntry] {
        let entries = try await CartoucheZip.entries(of: source)
        if let file = CartoucheImportedFile(entries: entries) { throw CartoucheInstallError(file, name: name) }
        return CartouchePipelineArchive.entries(entries, for: CartoucheDevice.gpuArchitecture)
    }

    /// The APIs whose BC-compressed textures the build of the IPA at URL, on
    /// this iPhone, converts, and its game's title ID: its executable read in
    /// place, as a game's in the games folder is
    /// (CartoucheStoredGames.readConversions), off the main thread. Nil
    /// APIs when Cartouche cannot read it, with the REFUSAL of a file that is
    /// no IPA.
    nonisolated private static func bcConversion(ofIPA url: URL) async
        -> (apis: CartoucheBCConversion.APIs?, titleId: String?, refusal: CartoucheInstallError?) {
        guard !Task.isCancelled, let source = try? CartoucheFileSource(url) else { return (nil, nil, nil) }
        let entries: [CartoucheZipEntry]
        do {
            entries = try await Self.entries(of: source, name: url.lastPathComponent)
        } catch {
            let said = Self.inWords(error, name: url.lastPathComponent) as? CartoucheInstallError
            return (nil, nil, said?.failureCause == .notAnIPA ? said : nil)
        }
        guard let plist = try? await CartoucheStoredGames.infoPlist(of: source, entries: entries) else { return (nil, nil, nil) }
        // As the games folder's scan reads it (CartoucheStoredGames).
        let titleId = (plist.info["CFBundleIdentifier"] as? String).flatMap(CartoucheStoredGame.titleId(inBundleId:))
            ?? CartoucheNxnativeApp.titleId(in: plist.info)
        let apis = try? await CartoucheBCConversion.conversion(
            ofIPA: source, entries: entries, executable: plist.info["CFBundleExecutable"] as? String ?? "",
            in: FileManager.default.temporaryDirectory)
        return (apis, titleId, nil)
    }

    /// The IPA at URL, open, off the main thread: the file may be on a USB
    /// drive, a server in Files or iCloud Drive.
    nonisolated private static func source(ofIPA url: URL) async throws -> CartoucheByteSource {
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw CartoucheInstallError(.ipaUnreadable) }
        return try CartoucheFileSource(url)
    }

    /// Has iOS bring the file at URL to this iPhone, if it is not here yet:
    /// iCloud Drive, or another app of Files, lists a file it keeps
    /// elsewhere, and its first read waits until iOS has downloaded it
    /// (Apple's technical note TN3150), minutes for a game. The card said
    /// all that time that Cartouche checked it; it now says what it waits
    /// for.
    private func bring(_ url: URL) async {
        guard let size = await Self.sizeElsewhere(url), !Task.isCancelled else { return }
        work?.step = CartoucheText.installElsewhere(CartoucheText.size(bytes: size))
        await Self.firstRead(of: url)
        guard !Task.isCancelled else { return }
        work?.step = CartoucheText.installChecking
    }

    /// The size of the file at URL when it is not on this iPhone, nil for
    /// one that is: told by its flags, which download nothing, off the main
    /// thread.
    nonisolated private static func sizeElsewhere(_ url: URL) async -> UInt64? {
        #if CARTOUCHE_HARNESS
        if let size = HarnessLC.sizeElsewhere { return size }
        #endif
        var info = stat()
        guard stat(url.path, &info) == 0, info.st_flags & UInt32(SF_DATALESS) != 0 else { return nil }
        return UInt64(max(info.st_size, 0))
    }

    /// Reads the first byte of the file at URL, which comes with the others,
    /// on a thread that may wait: none of those the app's tasks share. A
    /// file iOS cannot bring fails in the checks too, which say so.
    nonisolated private static func firstRead(of url: URL) async {
        await withCheckedContinuation { (read: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let file = try? FileHandle(forReadingFrom: url)
                _ = try? file?.read(upToCount: 1)
                try? file?.close()
                read.resume()
            }
        }
    }

    /// The copy iOS makes in Documents/Inbox of a file opened from another
    /// app goes once installed, as the Apps tab deletes it.
    static func removeIfInbox(_ url: URL) {
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true).standardizedFileURL
        if url.deletingLastPathComponent().standardizedFileURL == inbox {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: Game files apart

    /// What an IPA built without its game files needs of them, and where
    /// they come from (CartoucheRomfs.plan): nothing, for an IPA that holds
    /// them; the image the installed copy of the game holds in its app, when
    /// it is the one this build needs; nothing again when the game's
    /// Documents holds that one, where nxnative looks first; else the image
    /// IMAGE opens, or the one the player CHOSE in Files, once checked.
    /// Throws, saying what to do, when none is the one, with INSTALL, whose
    /// message then offers to choose it in Files.
    func planGameFiles(ofIPA source: CartoucheByteSource, entries: [CartoucheZipEntry], model: SharedModel, chosen: URL? = nil,
                       for install: CartoucheInstallQuestion.Source? = nil,
                       image: (CartoucheRomfsIdentity) async throws -> CartoucheByteSource?) async throws -> CartoucheGameFiles {
        guard let needed = try await CartoucheRomfs.neededIdentity(ofIPA: source, entries: entries) else { return .init() }
        try Task.checkCancellation()
        let name = work?.name ?? ""
        facts.append(.init("Game files", "apart from the IPA, \(CartoucheReport.bytes(Int64(clamping: needed.size)))"))
        let bundleId = (try? await CartoucheStoredGames.infoPlist(of: source, entries: entries))?.info["CFBundleIdentifier"] as? String
        let installed = bundleId.flatMap { id in model.apps.first { $0.appInfo.bundleIdentifier() == id } }
        var app: URL?
        if let bundle = installed?.appInfo.bundlePath() {
            app = URL(fileURLWithPath: bundle, isDirectory: true)
        }
        // Where nxnative reads them before the app: in the Documents of the
        // data folder the game starts with, or of the one an uninstalled
        // copy left, which it takes back.
        let container = installed.flatMap { $0.uiSelectedContainer ?? $0.uiContainers.first }
            ?? bundleId.flatMap { Self.leftData(of: $0, model: model) }
        let documents = container?.containerURL.appendingPathComponent("Documents", isDirectory: true)
        do {
            // The one the player chose, in place of the one IMAGE finds.
            let plan = try await CartoucheRomfs.plan(needed, installed: app, documents: documents) { needed in
                guard let chosen else { return try await image(needed) }
                return try Self.open(chosen: chosen, for: install, name: name)
            }
            try Task.checkCancellation()
            switch plan {
            case .installed(let kept):
                facts.append(.init("Game files from", "the installed copy"))
                return CartoucheGameFiles(kept: kept)
            case .documents:
                facts.append(.init("Game files from", "the game's Documents"))
                return .init()
            case .copied(let opened):
                facts.append(.init("Game files from", chosen == nil ? "beside the IPA" : "chosen in Files"))
                return CartoucheGameFiles(copied: (source: opened, needed: needed))
            }
        } catch CartoucheGameFilesProblem.missing {
            throw CartoucheInstallError(.gameFilesMissing, message: CartoucheText.installGameFilesMissing(name), gameFiles: install)
        } catch CartoucheGameFilesProblem.mismatch(let size) {
            try Task.checkCancellation()
            facts.append(.init("Game files found", CartoucheReport.bytes(Int64(clamping: size))))
            guard chosen == nil else {
                throw CartoucheInstallError(.chosenGameFilesMismatch, message: CartoucheText.installGameFilesChosenWrong(name),
                                            gameFiles: install)
            }
            throw CartoucheInstallError(.gameFilesMismatch, message: CartoucheText.installGameFilesMismatch(name), gameFiles: install)
        }
    }

    /// The image the player CHOSE in Files, for INSTALL, NAME's: one
    /// Cartouche cannot open says so, and may be chosen again.
    nonisolated private static func open(chosen url: URL, for install: CartoucheInstallQuestion.Source?,
                                         name: String) throws -> CartoucheByteSource {
        do {
            return try CartoucheChosenFile(url)
        } catch {
            throw CartoucheInstallError(.chosenGameFilesUnreadable, message: CartoucheText.installGameFilesChosenUnreadable(name),
                                        gameFiles: install, underlying: error)
        }
    }

    /// The install whose romfs.img the player may choose in Files, from the
    /// message of ERROR: one of an IPA built without its game files (fail).
    nonisolated static func gameFiles(of error: Error?) -> CartoucheInstallQuestion.Source? {
        (error as? CartoucheInstallError)?.gameFiles
    }

    /// What the IPA at URL, picked in Files or opened from another app, open
    /// in SOURCE with its ENTRIES, needs of its game files: their image from
    /// beside it, when Cartouche may read the folder it is in, as one of its
    /// own, or the one the player CHOSE in Files.
    private func planLocalGameFiles(ofIPA url: URL, _ source: CartoucheByteSource, entries: [CartoucheZipEntry], chosen: URL?,
                                    model: SharedModel) async throws -> CartoucheGameFiles {
        do {
            return try await planGameFiles(ofIPA: source, entries: entries, model: model, chosen: chosen, for: .file(url)) { needed in
                guard let beside = CartoucheRomfs.image(beside: url, size: needed.size) else { return nil }
                return try CartoucheFileSource(beside)
            }
        } catch let error as CartoucheInstallError where error.kind == .gameFilesMissing {
            throw CartoucheInstallError(.gameFilesMissing, message: CartoucheText.installGameFilesApart(work?.name ?? ""),
                                        gameFiles: .file(url))
        }
    }

    /// Copies the image of the game's files into the app the IPA unpacked
    /// into FOLDER, where nxnative reads it, and where a game built whole
    /// carries it.
    func copyGameFiles(_ copied: (source: CartoucheByteSource, needed: CartoucheRomfsIdentity), into folder: URL,
                       progress: Progress) async throws {
        let payload = folder.appendingPathComponent("Payload", isDirectory: true)
        guard let bundle = try FileManager.default.contentsOfDirectory(atPath: payload.path).first(where: { $0.hasSuffix(".app") }) else {
            throw CartoucheInstallError(.noAppBundle)
        }
        work?.step = CartoucheText.installGameFiles
        work?.stage = "gameFiles"
        let into = payload.appendingPathComponent(bundle, isDirectory: true).appendingPathComponent(CartoucheRomfs.bundledName)
        // A stop ends it between two blocks.
        try await CartoucheRomfs.copy(copied.source, to: into, needed: copied.needed, progress: progress,
                                      patience: CartoucheInstallRoom.patience)
    }

    /// PROGRESS in two parts, as long as what each writes: the IPA's
    /// unpacking, then the copy of the image of its game files, if one
    /// comes.
    nonisolated static func split(_ progress: Progress, ipa: UInt64, gameFiles: UInt64) -> (Progress, Progress?) {
        guard gameFiles > 0 else { return (progress, nil) }
        progress.totalUnitCount = 1000
        let share = Int64(1000 * (Double(ipa) / (Double(ipa) + Double(gameFiles))))
        return (Progress(totalUnitCount: 1, parent: progress, pendingUnitCount: share),
                Progress(totalUnitCount: 1, parent: progress, pendingUnitCount: 1000 - share))
    }
}

/// A file the player chose in Files, read in place, as the image of a game's
/// files: the access the picker granted stays open as long as Cartouche
/// reads it, until the install is over (decision 238).
private final class CartoucheChosenFile: CartoucheByteSource {
    let size: UInt64
    private let url: URL
    private let file: CartoucheFileSource
    private let accessing: Bool

    init(_ url: URL) throws {
        let accessing = url.startAccessingSecurityScopedResource()
        let file: CartoucheFileSource
        do {
            file = try CartoucheFileSource(url)
        } catch {
            if accessing { url.stopAccessingSecurityScopedResource() }
            throw error
        }
        self.url = url
        self.file = file
        self.accessing = accessing
        size = file.size
    }

    deinit {
        if accessing { url.stopAccessingSecurityScopedResource() }
    }

    func read(at offset: UInt64, count: Int) async throws -> Data {
        try await file.read(at: offset, count: count)
    }
}
