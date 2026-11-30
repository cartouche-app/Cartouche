//
//  CartoucheConsoleFilesView.swift
//  Cartouche
//
//  The player's own console files, from the System page
//  (CartoucheConsoleFiles.swift): the Mii heads of the Switch and of the
//  Switch 2, and the player's Miis, each said there or missing; Add files,
//  from Files, as the folder or the ZIP copied from the console, or the Mii
//  database alone; what came, and what did not and why; Remove these files;
//  and what to copy from the console. Added once, they are in every game
//  from its next start: on the iPhone, Play copies them into the game's own
//  system folder (CartoucheGameActions.prepareStart); on the Mac, they are
//  in nxnative's own folder of them, which every game reads. The same page
//  in the console on the Mac, its words of a Mac
//  (builder/mac/console/Console.xcstrings).
//

import SwiftUI
import UniformTypeIdentifiers

/// Where Cartouche keeps the player's console files.
enum CartoucheConsoleFilesPlace {
    #if os(iOS)
    /// On the iPhone, in Cartouche's own Application Support, laid out as
    /// nxnative reads its system folder; each game gets a copy as it starts.
    static let store = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Cartouche/ConsoleFiles", isDirectory: true)
    #else
    /// On the Mac, nxnative's own folder of them, beside each game's
    /// (dm/mac/launcher.c sets DM_SYSTEM_DIR there), which every game reads.
    @MainActor
    static var store: URL {
        CartoucheGameActions.shared.dataRoot.appendingPathComponent(CartoucheConsoleFiles.gameFolder, isDirectory: true)
    }
    #endif
}

// MARK: On the System page

@available(iOS 17.0, *)
struct CartoucheConsoleFilesSection: View {
    /// What Cartouche keeps, read as the page shows, and as the files'
    /// page changes them.
    @State private var kept: CartoucheConsoleFilesKept?

    /// The row, which a list can scroll to.
    static let row = "consoleFiles"

    var body: some View {
        CartoucheSection {
            #if os(iOS)
            NavigationLink {
                CartoucheConsoleFilesView(row: $kept)
            } label: {
                label
            }
            .id(Self.row)
            #else
            NavigationLink(value: CartoucheMacConsoleView.Route.consoleFiles) {
                label
            }
            .id(Self.row)
            #endif
        } header: {
            Text(CartoucheText.consoleFilesSection)
        } footer: {
            Text(CartoucheText.consoleFilesSectionFooter)
        }
        .task {
            let store = CartoucheConsoleFilesPlace.store
            kept = await Task.detached(priority: .utility) { CartoucheConsoleFiles.look(in: store) }.value
        }
    }

    private var label: some View {
        LabeledContent {
            Text(kept.map(CartoucheText.consoleFilesSummary) ?? "")
        } label: {
            Label(CartoucheText.consoleFilesTitle, systemImage: "person.crop.circle")
        }
    }
}

// MARK: The page

@available(iOS 17.0, *)
struct CartoucheConsoleFilesView: View {
    /// What Cartouche keeps, as the page shows it: its own, as the page
    /// opens alone too, from the Mac's System page or the gallery.
    @State private var kept: CartoucheConsoleFilesKept?
    /// The same, for the System page's row on the iPhone.
    @Binding private var row: CartoucheConsoleFilesKept?

    @State private var choosing = false
    @State private var working = false
    @State private var confirmsRemoval = false
    /// What the last add brought, or that the files were removed.
    @State private var outcome: String?
    /// Why what was picked, or part of it, did not come: a sentence each.
    @State private var refusals: [String] = []
    /// Why the last step failed, and the report on it.
    @State private var failure: CartoucheReport?

    #if CARTOUCHE_GALLERY
    /// What the gallery picks as the page opens, for its screenshot.
    static var galleryPick: (() async -> URL?)?
    #endif

    init(row: Binding<CartoucheConsoleFilesKept?> = .constant(nil)) {
        self._row = row
    }

    var body: some View {
        List {
            addSection
            if outcome != nil || !refusals.isEmpty || failure != nil {
                outcomeSection
            }
            if let kept {
                keptSection(kept)
            }
            whatSection
        }
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.consoleFilesTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .overlay {
            if working {
                ProgressView()
                    .controlSize(.large)
                    .padding(28)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.folder, .zip, .data]) { result in
            guard case .success(let url) = result else { return }
            Task { await add(url) }
        }
        .confirmationDialog(CartoucheText.consoleFilesRemoveQuestion, isPresented: $confirmsRemoval, titleVisibility: .visible) {
            Button(CartoucheText.consoleFilesRemove, role: .destructive) {
                Task { await remove() }
            }
            Button(CartoucheText.cancel, role: .cancel) {}
        } message: {
            Text(CartoucheText.consoleFilesRemoveMessage)
        }
        .task {
            await look()
            #if CARTOUCHE_GALLERY
            if let pick = Self.galleryPick, let url = await pick() { await add(url) }
            #endif
        }
    }

    // MARK: Sections

    private var addSection: some View {
        Section {
            Text(CartoucheText.consoleFilesIntro)
            Button {
                choosing = true
            } label: {
                Label(CartoucheText.consoleFilesAdd, systemImage: "plus.circle")
            }
            .disabled(working)
        }
    }

    private var outcomeSection: some View {
        Section {
            if let outcome {
                Label(outcome, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.green)
            }
            ForEach(refusals, id: \.self) { refusal in
                Label(refusal, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
            }
            if let failure {
                Label(failure.title, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                Text(failure.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                CartoucheReportButton(report: failure)
            }
        }
    }

    private func keptSection(_ kept: CartoucheConsoleFilesKept) -> some View {
        Section {
            state(CartoucheText.consoleFilesSwitchHeads, kept.hasSwitchHeads,
                  kept.hasSwitchHeads ? CartoucheText.consoleFilesHeadsAdded : CartoucheText.consoleFilesHeadsMissing)
            state(CartoucheText.consoleFilesSwitch2Heads, kept.hasSwitch2Heads,
                  kept.hasSwitch2Heads ? CartoucheText.consoleFilesHeadsAdded : CartoucheText.consoleFilesHeadsMissing)
            state(CartoucheText.consoleFilesYourMiis, kept.miis != nil,
                  kept.miis.map(CartoucheText.consoleFilesMiis) ?? CartoucheText.consoleFilesMiisNone)
            if !kept.otherArchives.isEmpty {
                state(CartoucheText.consoleFilesOtherData, true, CartoucheText.consoleFilesOther(kept.otherArchives.count))
            }
            if !kept.isEmpty {
                Button(role: .destructive) {
                    confirmsRemoval = true
                } label: {
                    Label(CartoucheText.consoleFilesRemove, systemImage: "trash")
                }
                .disabled(working)
            }
        }
    }

    /// A row of what is kept: its name, and there or missing.
    private func state(_ name: String, _ isThere: Bool, _ value: String) -> some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(isThere ? Color.primary : Color.secondary)
        } label: {
            Label {
                Text(name)
            } icon: {
                Image(systemName: isThere ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(isThere ? Color.green : Color.secondary)
            }
        }
    }

    private var whatSection: some View {
        CartoucheSection {
            Label(CartoucheText.consoleFilesWhatHeads, systemImage: "face.smiling")
            Label(CartoucheText.consoleFilesWhatMiis, systemImage: "person.2")
        } header: {
            Text(CartoucheText.consoleFilesWhatTitle)
        } footer: {
            Text(CartoucheText.consoleFilesWhatFooter)
        }
    }

    // MARK: Steps

    /// Reads again what Cartouche keeps, off the main thread.
    private func look() async {
        let store = CartoucheConsoleFilesPlace.store
        let read = await Task.detached(priority: .userInitiated) { CartoucheConsoleFiles.look(in: store) }.value
        kept = read
        row = read
    }

    private func clear() {
        outcome = nil
        refusals = []
        failure = nil
    }

    /// Adds the console files in URL, the folder, the ZIP or the file the
    /// player picked.
    private func add(_ url: URL) async {
        clear()
        working = true
        defer { working = false }
        let store = CartoucheConsoleFilesPlace.store
        do {
            let added = try await Task.detached(priority: .userInitiated) { () -> CartoucheConsoleFilesAdded in
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let read = try await CartoucheConsoleFiles.read(url)
                return try await CartoucheConsoleFiles.add(read.plan, from: url, isArchive: read.isArchive, to: store)
            }.value
            outcome = CartoucheText.consoleFilesAdded(CartoucheText.consoleFilesCame(added))
            refusals = added.refused.map(Self.text(of:))
            CartoucheReports.note("Console files: " + added.came.map(\.note).joined(separator: ", ") + " added"
                                  + (added.miis.map { ", " + String($0) + ($0 == 1 ? " Mii" : " Miis") } ?? "")
                                  + Self.refusedNote(added.refused))
        } catch let problem as CartoucheConsoleFilesProblem {
            refusals = [Self.text(of: problem)]
            CartoucheReports.note("Console files refused:" + Self.refusedNote([problem]))
        } catch is CartoucheZipError {
            refusals = [CartoucheText.modsUnreadable]
            CartoucheReports.note("Console files: not an archive Cartouche can read")
        } catch {
            failure = CartoucheReports.make(.consoleFiles, CartoucheText.consoleFilesAddFailed, message: error.localizedDescription,
                                            error: error, step: "Adding the console's files", stage: "consoleFilesAdd")
        }
        await look()
    }

    private func remove() async {
        clear()
        working = true
        defer { working = false }
        let store = CartoucheConsoleFilesPlace.store
        do {
            try await Task.detached(priority: .userInitiated) { try CartoucheConsoleFiles.remove(from: store) }.value
            outcome = CartoucheText.consoleFilesRemoved
            CartoucheReports.note("Console files removed")
        } catch {
            failure = CartoucheReports.make(.consoleFiles, CartoucheText.consoleFilesRemoveFailed, message: error.localizedDescription,
                                            error: error, step: "Removing the console's files", stage: "consoleFilesRemove")
        }
        await look()
    }

    /// The problems of what did not come, for the journal: their kinds,
    /// never a name the player gave.
    private static func refusedNote(_ problems: [CartoucheConsoleFilesProblem]) -> String {
        guard !problems.isEmpty else { return "" }
        return "; refused: " + problems.map { problem -> String in
            switch problem {
            case .nothing: return "nothing known"
            case .encrypted: return "encrypted files"
            case .incomplete(let id, let missing): return "system data " + id + " without " + missing.joined(separator: ", ")
            case .mixed: return "both consoles' heads in one folder"
            case .database(let why): return "a Mii database " + String(describing: why)
            case .severalDatabases: return "several Mii databases"
            case .unsafe: return "a link, a path out of it or too many files"
            }
        }.joined(separator: "; ")
    }

    /// What the player reads of PROBLEM.
    static func text(of problem: CartoucheConsoleFilesProblem) -> String {
        switch problem {
        case .nothing: return CartoucheText.consoleFilesNothing
        case .encrypted: return CartoucheText.consoleFilesEncrypted
        case .incomplete(let id, let missing):
            let heads = id == CartoucheConsoleFiles.switch2MiiModel ? CartoucheText.consoleFilesSwitch2Heads
                : id == CartoucheConsoleFiles.switchMiiModel ? CartoucheText.consoleFilesSwitchHeads : id
            return CartoucheText.consoleFilesIncomplete(heads, missing.joined(separator: ", "))
        case .mixed: return CartoucheText.consoleFilesMixed
        case .database(.notADatabase): return CartoucheText.consoleFilesNotADatabase
        case .database(.version): return CartoucheText.consoleFilesDatabaseVersion
        case .database(.damaged): return CartoucheText.consoleFilesDatabaseDamaged
        case .severalDatabases: return CartoucheText.consoleFilesSeveralDatabases
        case .unsafe: return CartoucheText.consoleFilesUnsafe
        }
    }
}
