//
//  StorageView.swift
//  Cartouche Builder
//
//  What the builder keeps on the Mac, by size, and the space of each disk
//  it uses: the games' build folders (their extracted files, shaders and
//  app), the IPA copies that take room besides the games folder, the logs,
//  and the games' apps it put on this Mac. Each can be freed here; only
//  the builder's own folders and files are, and a Mac app goes to the
//  Trash, the game then no longer built for this Mac.
//

import BuilderKit
import SwiftUI

struct StorageView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirm: Confirmation?
    @State private var trash: MacAppCopy?

    struct Confirmation: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let what: String
        let paths: [String]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(title: tr("common.storage", "Storage"), subtitle: subtitle) {
                    Button {
                        Task { await model.loadStorage() }
                    } label: {
                        Label(tr("storage.measureAgain", "Measure again"), systemImage: "arrow.clockwise")
                    }
                    .disabled(model.loadingStorage)
                }
                if let storage = model.storage {
                    disks(storage)
                    freeable(storage)
                    let onMac = storage.folders.filter { !$0.onNAS }
                    if !onMac.isEmpty {
                        folders(tr("common.buildFolders", "Build folders"), onMac)
                    }
                    // Those the NAS keeps between two builds (decision 163).
                    let onNAS = storage.folders.filter(\.onNAS)
                    if !onNAS.isEmpty {
                        folders(tr("storage.buildFoldersOnYourNas", "Build folders on your NAS"), onNAS)
                    }
                    if !storage.apps.isEmpty {
                        macApps(storage)
                    }
                    StorageSettingsCard()
                } else {
                    LoadingCard()
                }
            }
            .padding(28)
        }
        .task {
            if model.storage == nil { await model.loadStorage() }
        }
        .confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), presenting: confirm) { asked in
            Button(tr("storage.free", "Free"), role: .destructive) { model.clean(asked.what, paths: asked.paths) }
        } message: { asked in
            Text(asked.message)
        }
    }

    private func trashMessage(_ app: MacAppCopy) -> String {
        if app.isInstalledCopy {
            return (model.gamesOnShare
                ? tr("storage.itsAppStaysOnThe", "Its app stays on the NAS: it is installed again when you play the game. ")
                : tr("storage.itsAppStaysInThe", "Its app stays in the games folder: it is installed again when you play the game. "))
                + tr("storage.itsSavesStayOnThis", "Its saves stay on this Mac.")
        }
        let alone = !(model.config?.onIOS(app.titleID) ?? true)
        return (alone ? tr("storage.gameIsThenNoLonger", "The game is then no longer built: it was built for this Mac alone. ")
                      : tr("storage.gameIsThenNoLonger2", "The game is then no longer built for this Mac; its IPA still is. "))
            + tr("storage.itsSavesStayOnThis", "Its saves stay on this Mac.")
    }

    private var subtitle: String {
        guard let storage = model.storage else { return tr("storage.measuring", "Measuring…") }
        let kept = storage.buildFolders + storage.total("ipa_copies") + storage.total("logs") + storage.total("mac_apps")
        if storage.onNAS > 0 {
            let nas = Format.size(storage.onNAS)
            return trf("storage.cartoucheKeepsOnThisMac", "Cartouche keeps %@ on this Mac, and %@ of build folders on your NAS", "\(Format.size(kept))", "\(nas)")
        }
        return trf("storage.cartoucheKeepsOnThisMac2", "Cartouche keeps %@ on this Mac", "\(Format.size(kept))")
    }

    private func disks(_ storage: StorageReport) -> some View {
        HStack(alignment: .top, spacing: 16) {
            if let disk = storage.workspaceDisk {
                DiskCard(title: tr("storage.buildDisk", "Build disk"), symbol: "internaldrive", disk: disk,
                         note: trf("storage.keepsGbFreeTheOldest", "Keeps %@ GB free: the oldest build folders go first.", "\(model.config?.minFreeGB ?? 20)"))
            }
            if let disk = storage.shelfDisk {
                DiskCard(title: tr("common.buildFolders", "Build folders"), symbol: "externaldrive.connected.to.line.below", disk: disk,
                         note: tr("storage.onYourNasTheyWait", "On your NAS: they wait there between two builds, which are made on this Mac."))
            }
            if let disk = storage.gamesDisk {
                DiskCard(title: tr("common.gamesFolder2", "Games folder"), symbol: model.library?.folders?.games?.isShare == true ? "externaldrive.connected.to.line.below" : "folder",
                         disk: disk, note: model.library?.folders?.games?.isShare == true ? tr("storage.onYourNas", "On your NAS") : tr("common.onThisMac", "On this Mac"))
            }
        }
    }

    private func freeable(_ storage: StorageReport) -> some View {
        Card(padding: 6) {
            VStack(spacing: 0) {
                StorageRow(symbol: "doc.zipper", title: tr("storage.extractedGameFiles", "Extracted game files"),
                           detail: tr("storage.asBigAsTheGames", "As big as the games; only a faster next build needs them."),
                           size: storage.total("extracted"), action: storage.total("extracted") > 0 ? tr("storage.free", "Free") : nil) {
                    confirm = Confirmation(title: tr("storage.freeTheExtractedFiles", "Free the extracted files?"),
                                           message: tr("storage.nextBuildOfEachGame", "The next build of each game extracts it again."),
                                           what: "extracted", paths: [])
                }
                Divider().padding(.leading, 48)
                let copies = storage.ipaCopies.filter { !$0.sameDisk }
                StorageRow(symbol: "shippingbox", title: tr("storage.ipaCopies", "IPA copies"),
                           detail: copies.isEmpty
                               ? tr("storage.thoseBesideTheGamesFolder", "Those beside the games folder, on the same disk, take no room (APFS clones).")
                               : copies.count == 1
                                   ? tr("storage.copiesOnAnotherDiskThan.one", "1 copy on another disk than the games folder.")
                                   : trf("storage.copiesOnAnotherDiskThan", "%@ copies on another disk than the games folder.", "\(copies.count)"),
                           size: storage.total("ipa_copies_freeable"), action: copies.isEmpty ? nil : tr("storage.free", "Free")) {
                    confirm = Confirmation(title: tr("storage.freeTheIpaCopies", "Free the IPA copies?"),
                                           message: tr("storage.yourGamesFolderKeepsIts", "Your games folder keeps its IPAs."),
                                           what: "ipa_copies", paths: copies.map(\.path))
                }
                Divider().padding(.leading, 48)
                StorageRow(symbol: "sparkles.rectangle.stack", title: tr("storage.shadersAndAppsOfThe", "Shaders and apps of the builds"),
                           detail: tr("storage.makeTheNextBuildsFaster", "Make the next builds faster."),
                           size: storage.total("shaders") + storage.total("app") + storage.total("packages") + storage.total("other"), action: nil) {}
                Divider().padding(.leading, 48)
                StorageRow(symbol: "doc.text", title: tr("storage.logs", "Logs"),
                           detail: tr("storage.thoseOlderThanAWeek", "Those older than a week can go."),
                           size: storage.total("logs"), action: storage.total("logs") > 0 ? tr("storage.clean", "Clean") : nil) {
                    model.clean("logs")
                }
                Divider().padding(.leading, 48)
                StorageRow(symbol: "shippingbox.circle", title: tr("storage.nxnativeAndItsPython", "nxnative and its Python"),
                           detail: tr("storage.neededForEveryBuild", "Needed for every build."),
                           size: storage.total("engine") + storage.total("python"), action: nil) {}
            }
        }
    }

    private func folders(_ title: String, _ list: [BuildFolder]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(list.sorted { $0.size > $1.size }.enumerated()), id: \.element.id) { index, folder in
                        if index > 0 { Divider().padding(.leading, 12) }
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.name.isEmpty ? folder.titleID : folder.name)
                                    .font(.callout.weight(.medium))
                                Text(folderDetail(folder))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Format.size(folder.size))
                                .font(.callout.monospacedDigit())
                            Button {
                                confirm = Confirmation(title: tr("storage.deleteThisBuildFolder", "Delete this build folder?"),
                                                       message: trf("storage.nextBuildOfStartsFrom", "The next build of %@ starts from scratch, and takes longer.", "\(folder.name)"),
                                                       what: "folders", paths: [folder.path])
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .disabled(model.isBuilding)
                            .accessibilityLabel(trf("storage.deleteTheBuildFolderOf", "Delete the build folder of %@",
                                                    "\(folder.name.isEmpty ? folder.titleID : folder.name)"))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
    }

    /// The games' apps the builder put on this Mac, still where it put them.
    private func macApps(_ storage: StorageReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("storage.gamesOnThisMac", "Games on this Mac").uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(storage.apps.enumerated()), id: \.element.id) { index, app in
                        if index > 0 { Divider().padding(.leading, 12) }
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name.isEmpty ? app.titleID : app.name)
                                    .font(.callout.weight(.medium))
                                Text(appDetail(app))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Text(Format.size(app.size))
                                .font(.callout.monospacedDigit())
                            Button {
                                model.reveal(app.path)
                            } label: {
                                Image(systemName: "folder")
                            }
                            .buttonStyle(.borderless)
                            .help(tr("common.showInTheFinder", "Show in the Finder"))
                            Button {
                                trash = app
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .disabled(model.isBuilding)
                            .help(tr("common.moveToTheTrash", "Move to the Trash"))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
        // Its own dialog: the page's frees the builder's folders.
        .confirmationDialog(trf("storage.moveToTheTrash", "Move %@ to the Trash?", "\(trash?.name ?? "")"),
                            isPresented: Binding(get: { trash != nil }, set: { if !$0 { trash = nil } }), presenting: trash) { app in
            Button(tr("common.moveToTheTrash", "Move to the Trash"), role: .destructive) { model.removeMacApp(app) }
        } message: { app in
            Text(trashMessage(app))
        }
    }

    private func appDetail(_ app: MacAppCopy) -> String {
        var parts: [String] = []
        if app.isInstalledCopy {
            parts.append(model.gamesOnShare ? tr("storage.installedFromTheNas", "installed from the NAS") : tr("storage.installedFromTheGamesFolder", "installed from the games folder"))
        }
        if let date = app.date { parts.append(tr("storage.built", "built ") + Format.relative(date)) }
        if !app.on { parts.append(tr("storage.noLongerBuilt", "no longer built")) }
        if app.sharesBuild == true {
            parts.append(tr("storage.itsGameFilesShareTheir", "its game files share their room with its build folder’s extracted files"))
        }
        return parts.joined(separator: " · ")
    }

    private func folderDetail(_ folder: BuildFolder) -> String {
        var parts: [String] = []
        if folder.extracted > 0 { parts.append(tr("storage.extracted", "extracted ") + Format.size(folder.extracted)) }
        if folder.shaders > 0 { parts.append("shaders " + Format.size(folder.shaders)) }
        if let used = folder.used, used > 0 { parts.append(tr("storage.used", "used ") + Format.relative(Date(timeIntervalSince1970: used))) }
        return parts.joined(separator: " · ")
    }
}

struct DiskCard: View {
    let title: String
    let symbol: String
    let disk: Disk
    let note: String

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: symbol)
                    .font(.headline)
                let used = disk.total > disk.free ? disk.total - disk.free : 0
                ProgressView(value: disk.total > 0 ? Double(used) / Double(disk.total) : 0)
                    .tint(Double(disk.free) < Double(disk.total) * 0.1 ? .orange : Theme.indigo)
                Text(trf("storage.freeOf", "%@ free of %@", "\(Format.size(disk.free))", "\(Format.size(disk.total))"))
                    .font(.callout.monospacedDigit())
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct StorageRow: View {
    @EnvironmentObject private var model: AppModel
    let symbol: String
    let title: String
    let detail: String
    let size: UInt64
    let action: String?
    let perform: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.indigo)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Text(Format.size(size))
                .font(.callout.monospacedDigit().weight(.semibold))
            if let action {
                Button(action, action: perform)
                    .disabled(model.cleaning || model.isBuilding)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// How much the builder keeps, the same settings as in the Settings.
struct StorageSettingsCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let config = model.config {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: Binding(get: { config.keepExtracted }, set: { on in model.update { $0.keepExtracted = on } })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("storage.keepTheExtractedFiles", "Keep the extracted files"))
                            Text(tr("storage.fasterRebuildsAsMuchRoom", "Faster rebuilds, as much room as the games."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                    Stepper(value: Binding(get: { config.minFreeGB }, set: { value in model.update { $0.minFreeGB = value } }), in: 5...500, step: 5) {
                        Text(trf("common.keepAtLeastGbFree", "Keep at least %@ GB free", "\(config.minFreeGB)"))
                    }
                }
            }
        }
    }
}
