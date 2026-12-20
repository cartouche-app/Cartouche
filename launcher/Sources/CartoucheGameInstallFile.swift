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
    /// downloaded from the site, was asked of (26 November).
    func install(_ url: URL, asked: Bool = false) {
        guard work == nil else { return }
        guard asked || CartoucheDevice.supportsBCTextureCompression else {
            work = CartoucheGameWork(kind: .installing, name: url.deletingPathExtension().lastPathComponent,
                                     step: CartoucheText.installChecking, fraction: nil, stage: "checking")
            Task {
                let accessing = url.startAccessingSecurityScopedResource()
                let read = await Self.bcConversion(ofIPA: url)
                if accessing { url.stopAccessingSecurityScopedResource() }
                work = nil
                install(url, converted: read.apis, titleId: read.titleId, asked: false)
            }
            return
        }
        install(url, converted: nil, titleId: nil, asked: asked)
    }

    /// Installs the IPA at URL, whose build converts the BC-compressed
    /// textures of CONVERTED, of the game TITLEID, as read before (startsNow).
    private func install(_ url: URL, converted: CartoucheBCConversion.APIs?, titleId: String?, asked: Bool) {
        guard work == nil, startsNow(CartoucheInstallQuestion(source: .file(url)), converted: converted, titleId: titleId,
                                     answered: asked) else { return }
        installing = ("file", nil)
        facts = [.init("IPA", url.lastPathComponent), .init("From", "a file on this iPhone")]
        let model = DataManager.shared.model
        guard model.multiLCStatus != 2 else {
            fail(.install, CartoucheText.installFailed, message: "lc.appList.manageInPrimaryTip".loc, cause: .notPrimary)
            return
        }
        let accessing = url.startAccessingSecurityScopedResource()
        // Over the console at once, as the picker goes, and checked off the
        // main thread: a file on a USB drive, a server in Files or iCloud
        // Drive takes a moment to answer, and so does iOS to say how much
        // room it can make.
        work = CartoucheGameWork(kind: .installing, name: url.deletingPathExtension().lastPathComponent,
                                 step: CartoucheText.installChecking, fraction: nil, stage: "checking")
        Task {
            guard let size = await Self.readableSize(of: url) else {
                if accessing { url.stopAccessingSecurityScopedResource() }
                fail(.install, CartoucheText.installFailed, message: "lc.appList.ipaAccessError".loc, cause: .fileUnreadable)
                work = nil
                return
            }
            facts.insert(.init("IPA size", CartoucheReport.bytes(size)), at: 1)
            // An IPA built without its game files takes their image from
            // beside it, when Cartouche may read its folder.
            let gameFiles: CartoucheGameFiles
            do {
                gameFiles = try await planLocalGameFiles(ofIPA: url, model: model)
            } catch {
                if accessing { url.stopAccessingSecurityScopedResource() }
                fail(.install, CartoucheText.installFailed, error: error)
                work = nil
                return
            }
            // Unpacking writes about as much as the IPA holds, and the image
            // of its game files as much as it is.
            let needed = size + Int64(clamping: gameFiles.copiedSize) + 512 * 1_048_576
            if let free = await Self.freeSpace(), free < needed {
                if accessing { url.stopAccessingSecurityScopedResource() }
                facts.append(.init("Needed", CartoucheReport.bytes(needed)))
                fail(.install, CartoucheText.installFailed,
                     message: CartoucheText.installNoSpace(needed: CartoucheText.storageAmount(bytes: needed),
                                                           free: CartoucheText.storageAmount(bytes: free)), cause: .noSpace)
                work = nil
                return
            }
            installChecked(url, size: size, accessing: accessing, into: model, gameFiles: gameFiles)
        }
    }

    /// Unpacks the IPA at URL, checked, and installs the game it holds, with
    /// the image of its game files GAMEFILES brings, if it needs one.
    private func installChecked(_ url: URL, size: Int64, accessing: Bool, into model: SharedModel, gameFiles: CartoucheGameFiles) {
        if var unpacking = work {
            unpacking.step = CartoucheText.installUnpacking
            unpacking.fraction = 0
            unpacking.stage = "unpacking"
            work = unpacking
        }
        beginTransfer()
        transfer = Task {
            do {
                let builtAt = await Self.builtAt(ofIPA: url)
                let (app, signing) = try await installUnpacked(into: model, builtAt: builtAt,
                                                               keeping: gameFiles.kept) { folder, whole in
                    // The IPA's part of the progress, and the image's.
                    let (progress, copying) = Self.split(whole, ipa: UInt64(clamping: size), gameFiles: gameFiles.copiedSize)
                    // A stop from outside Cartouche cancels the unpacking,
                    // which ends between two blocks of a file (LiveContainer
                    // patch 0009).
                    let unpacked = await withTaskCancellationHandler {
                        await Self.unpack(url.path, into: folder.path, progress)
                    } onCancel: {
                        progress.cancel()
                    }
                    try Task.checkCancellation()
                    guard unpacked == 0 else {
                        throw CartoucheInstallError(unpacked == 2 ? .damagedIPA : .notAnIPA)
                    }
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
                    fail(.install, CartoucheText.installFailed, error: error)
                }
            }
            if accessing { url.stopAccessingSecurityScopedResource() }
            Self.removeIfInbox(url)
            endTransfer()
        }
    }

    /// The APIs whose BC-compressed textures the build of the IPA at URL, on
    /// this iPhone, converts, and its game's title ID: its executable read in
    /// place, as a game's in the games folder is
    /// (CartoucheStoredGames.readConversions), off the main thread. Nil
    /// APIs when the file is no IPA Cartouche can read.
    nonisolated private static func bcConversion(ofIPA url: URL) async -> (apis: CartoucheBCConversion.APIs?, titleId: String?) {
        guard let source = try? CartoucheFileSource(url), let entries = try? await CartoucheZip.entries(of: source),
              let plist = try? await CartoucheStoredGames.infoPlist(of: source, entries: entries) else { return (nil, nil) }
        // As the games folder's scan reads it (CartoucheStoredGames).
        let titleId = (plist.info["CFBundleIdentifier"] as? String).flatMap(CartoucheStoredGame.titleId(inBundleId:))
            ?? CartoucheNxnativeApp.titleId(in: plist.info)
        let apis = try? await CartoucheBCConversion.conversion(
            ofIPA: source, entries: entries, executable: plist.info["CFBundleExecutable"] as? String ?? "",
            in: FileManager.default.temporaryDirectory)
        return (apis, titleId)
    }

    /// The size of the IPA at URL, if Cartouche can read it, off the main
    /// thread: the file may be on a USB drive, a server in Files or iCloud
    /// Drive.
    nonisolated private static func readableSize(of url: URL) async -> Int64? {
        guard FileManager.default.isReadableFile(atPath: url.path) else { return nil }
        return Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }

    /// When the IPA at URL was built: the time of its Info.plist in it.
    nonisolated private static func builtAt(ofIPA url: URL) async -> CartoucheBuildTime {
        guard let source = try? CartoucheFileSource(url), let entries = try? await CartoucheZip.entries(of: source) else { return CartoucheBuildTime() }
        return CartoucheBuildTime(of: CartoucheStoredGames.infoPlistEntry(in: entries))
    }

    nonisolated private static func unpack(_ path: String, into destination: String, _ progress: Progress) async -> Int32 {
        extract(path, destination, progress)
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
    /// IMAGE opens, once checked. Throws, saying what to do, when none is
    /// the one.
    func planGameFiles(ofIPA source: CartoucheByteSource, entries: [CartoucheZipEntry], model: SharedModel,
                       image: (CartoucheRomfsIdentity) async throws -> CartoucheByteSource?) async throws -> CartoucheGameFiles {
        guard let needed = try await CartoucheRomfs.neededIdentity(ofIPA: source, entries: entries) else { return .init() }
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
            switch try await CartoucheRomfs.plan(needed, installed: app, documents: documents, opening: image) {
            case .installed(let kept):
                facts.append(.init("Game files from", "the installed copy"))
                return CartoucheGameFiles(kept: kept)
            case .documents:
                facts.append(.init("Game files from", "the game's Documents"))
                return .init()
            case .copied(let opened):
                facts.append(.init("Game files from", "beside the IPA"))
                return CartoucheGameFiles(copied: (source: opened, needed: needed))
            }
        } catch CartoucheGameFilesProblem.missing {
            throw CartoucheInstallError(.gameFilesMissing, message: CartoucheText.installGameFilesMissing(name))
        } catch CartoucheGameFilesProblem.mismatch(let size) {
            facts.append(.init("Game files found", CartoucheReport.bytes(Int64(clamping: size))))
            throw CartoucheInstallError(.gameFilesMismatch, message: CartoucheText.installGameFilesMismatch(name))
        }
    }

    /// What the IPA at URL, picked in Files or opened from another app,
    /// needs of its game files: their image from beside it, when Cartouche
    /// may read the folder it is in, as one of its own. Another file than an
    /// IPA needs nothing here: unpacking it says what it is.
    private func planLocalGameFiles(ofIPA url: URL, model: SharedModel) async throws -> CartoucheGameFiles {
        guard let source = try? CartoucheFileSource(url), let entries = try? await CartoucheZip.entries(of: source) else {
            return .init()
        }
        do {
            return try await planGameFiles(ofIPA: source, entries: entries, model: model) { needed in
                guard let beside = CartoucheRomfs.image(beside: url, size: needed.size) else { return nil }
                return try CartoucheFileSource(beside)
            }
        } catch let error as CartoucheInstallError where error.kind == .gameFilesMissing {
            throw CartoucheInstallError(.gameFilesMissing, message: CartoucheText.installGameFilesApart(work?.name ?? ""))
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
        // A stop from outside Cartouche ends it between two blocks.
        try await CartoucheRomfs.copy(copied.source, to: into, needed: copied.needed, progress: progress)
    }

    /// PROGRESS in two parts, as long as what each writes: the IPA's
    /// unpacking, then the copy of the image of its game files, if one
    /// comes.
    nonisolated static func split(_ progress: Progress, ipa: UInt64, gameFiles: UInt64) -> (Progress, Progress?) {
        guard gameFiles > 0 else { return (progress, nil) }
        progress.totalUnitCount = 1000
        let share = Int64(1000 * (Double(ipa) / Double(ipa + gameFiles)))
        return (Progress(totalUnitCount: 1, parent: progress, pendingUnitCount: share),
                Progress(totalUnitCount: 1, parent: progress, pendingUnitCount: 1000 - share))
    }
}
