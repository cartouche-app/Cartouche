//
//  CartoucheGameExport.swift
//  Cartouche
//
//  The copy of an installed game to the player's games folder, as an IPA
//  Cartouche installs again: a step of the game actions
//  (CartoucheGameActions.swift), in a file of its own, as a file over
//  1,400 lines grows no longer (decision 198).
//

import Foundation

extension CartoucheGameActions {
    // MARK: Copy to the games folder

    /// Copies the game, as Cartouche installed it, to the player's games
    /// folder as an IPA, "<game> [<title ID>].ipa", which the library lists
    /// and Cartouche installs again. What LiveContainer added for this
    /// iPhone stays out: its record of the install, the signature and the
    /// provisioning profile, which names the iPhone; the next install signs
    /// the game again. THEN runs once the copy is in place.
    func export(_ app: LCAppModel, titleId: String?, then next: (() -> Void)? = nil) {
        guard work == nil, let bundlePath = app.appInfo.bundlePath(),
              let location = CartoucheStorageSettings.shared.location(.games) else { return }
        let bundle = URL(fileURLWithPath: bundlePath, isDirectory: true)
        let name = CartoucheStoredGame.fileName(game: app.displayName, titleId: titleId)
        let path = CartoucheStoragePath.join(location.path, name)
        // The copy's Info.plist keeps the time the game's IPA gave it, which
        // says when the game was built (CartoucheGameBuild).
        let build = CartoucheInstalledBuilds.shared.build(of: app)
        let builtAt = build.builtAt
        facts = [CartoucheReports.place(.games, as: "To")] + Self.buildFacts(build)
        work = CartoucheGameWork(kind: .exporting, name: app.displayName,
                                 step: CartoucheText.exportStep(location.server.name), fraction: 0, stage: "exporting",
                                 place: location.server.name)
        beginTransfer()
        transfer = Task {
            var remote: CartoucheRemote?
            var copied = false
            do {
                let connected = try await CartoucheStorage.connect(location.server)
                remote = connected
                if await CartoucheStorageSettings.shared.checkAccess(connected, server: location.server.id,
                                                                     path: location.path) == false {
                    throw CartoucheStorageError(.readOnly, CartoucheText.exportReadOnly(location.server.name))
                }
                var items = try await Self.exportedItems(of: bundle)
                let infoPlist = "Payload/\(bundle.lastPathComponent)/Info.plist"
                if let builtAt, let index = items.firstIndex(where: { $0.name == infoPlist }) {
                    let item = items[index]
                    items[index] = CartoucheExportedItem(name: item.name, url: item.url, kind: item.kind, size: item.size,
                                                         mode: item.mode, date: builtAt)
                }
                let total = items.reduce(UInt64(0)) { $0 + $1.size }
                facts.append(.init("IPA size", CartoucheReport.bytes(Int64(clamping: total))))
                if let free = try? await connected.freeSpace(), free < total + 64 << 20 {
                    throw CartoucheStorageError(.noSpaceThere, CartoucheText.exportNoSpace(
                        needed: CartoucheText.storageAmount(bytes: Int64(clamping: total)),
                        server: location.server.name,
                        free: CartoucheText.storageAmount(bytes: Int64(clamping: free))))
                }
                let upload = try await connected.create(path, size: nil)
                do {
                    try await Self.writeIPA(items, to: upload, total: total)
                    try await upload.finish()
                } catch {
                    // Out of the stopped copy's task, whose cancellation
                    // would leave what it wrote there.
                    await Task { await upload.cancel() }.value
                    throw error
                }
                copied = true
            } catch let offline as CartoucheStorageOffline where !stopped {
                tellOffline(offline)
            } catch {
                if stopped {
                    tellStopped()
                } else {
                    fail(.export, CartoucheText.exportFailed, error: error)
                }
            }
            await remote?.disconnect()
            let wasStopped = stopped
            endTransfer()
            if copied {
                await CartoucheStoredGames.shared.reload()
                // A stop as the copy ended stops what came next too.
                if !wasStopped { next?() }
            }
        }
    }

    /// What LiveContainer writes into a bundle for this iPhone: left out of
    /// a copy.
    nonisolated static func isLeftOut(_ relativePath: String) -> Bool {
        let parts = relativePath.split(separator: "/")
        guard let last = parts.last else { return false }
        if parts.contains("_CodeSignature") { return true }
        if parts.count == 1, last == "LCAppInfo.plist" || last == "embedded.mobileprovision" { return true }
        return last.hasSuffix("_LiveContainerPatchBackUp")
    }

    /// The bundle's folders, files and links under Payload/<bundle>/, in a
    /// steady order, without what isLeftOut names. Links stay links.
    nonisolated static func exportedItems(of bundle: URL) async throws -> [CartoucheExportedItem] {
        let top = "Payload/" + bundle.lastPathComponent
        guard let root = status(of: bundle), root.type == S_IFDIR,
              let walker = FileManager.default.enumerator(atPath: bundle.path) else {
            throw CartoucheStorageError(.gameUnreadable, CartoucheText.exportUnreadable)
        }
        var items = [CartoucheExportedItem(name: top + "/", url: bundle, kind: .folder, size: 0, mode: root.mode, date: root.date)]
        while let relative = walker.nextObject() as? String {
            try Task.checkCancellation()
            if isLeftOut(relative) {
                walker.skipDescendants()
                continue
            }
            let url = bundle.appendingPathComponent(relative)
            guard let found = status(of: url) else { throw CartoucheStorageError(.gameUnreadable, CartoucheText.exportUnreadable) }
            let name = top + "/" + relative
            switch found.type {
            case S_IFDIR:
                items.append(CartoucheExportedItem(name: name + "/", url: url, kind: .folder, size: 0, mode: found.mode, date: found.date))
            case S_IFLNK:
                items.append(CartoucheExportedItem(name: name, url: url, kind: .link, size: 0, mode: found.mode, date: found.date))
            case S_IFREG:
                items.append(CartoucheExportedItem(name: name, url: url, kind: .file, size: found.size, mode: found.mode, date: found.date))
            default:
                continue
            }
        }
        return items.sorted { $0.name < $1.name }
    }

    /// The type, permissions, size and date of the item at URL itself, a
    /// link's own and not its target's.
    nonisolated private static func status(of url: URL) -> (type: mode_t, mode: UInt32, size: UInt64, date: Date)? {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec))
        return (info.st_mode & S_IFMT, UInt32(info.st_mode & 0o7777), UInt64(max(info.st_size, 0)), date)
    }

    /// Writes ITEMS to UPLOAD as a zip, off the main thread, and shows how
    /// far it is.
    nonisolated private static func writeIPA(_ items: [CartoucheExportedItem], to upload: CartoucheRemoteUpload,
                                             total: UInt64) async throws {
        let writer = CartoucheZipWriter(sink: upload)
        let relay = CartoucheProgressRelay()
        var done: UInt64 = 0
        let report: (UInt64) -> Void = { added in
            done += added
            let fraction = total == 0 ? 1 : Double(done) / Double(total)
            guard relay.changed(fraction) else { return }
            Task { @MainActor in
                CartoucheGameActions.shared.work?.fraction = fraction
            }
        }
        for item in items {
            try Task.checkCancellation()
            switch item.kind {
            case .folder:
                try await writer.addFolder(item.name, mode: item.mode, date: item.date)
            case .link:
                let target = try FileManager.default.destinationOfSymbolicLink(atPath: item.url.path)
                try await writer.addSymlink(item.name, target: target, date: item.date)
            case .file:
                try await writer.addFile(item.name, from: item.url, mode: item.mode, date: item.date, after: report)
            }
        }
        try await writer.finish()
    }
}
