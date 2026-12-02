//
//  CartoucheAmiiboView.swift
//  Cartouche
//
//  A game's amiibo, from its sheet (CartoucheAmiibo.swift): the player's
//  amiibo, the files dumped from their own figures, which Cartouche keeps
//  once for every game, Add amiibo, from Files, as .bin files or a folder
//  of them, and the one the game finds on its reader as it starts, to
//  choose, None the first, each with its Remove, which takes it out of
//  Cartouche, for every game, after a question. Nothing changes while the
//  game runs behind the console; the amiibo chosen is on the reader from
//  the game's next start, as Cartouche names it to nxnative before it
//  (CartoucheAmiibo.prepareStart). With a saves folder, the player's
//  amiibo and the game's choice follow them to their other devices
//  (CartoucheKits), which the page says under Add amiibo; leaving it sends
//  what changed. The same page in the console on the Mac, its words of a
//  Mac (builder/mac/console/Console.xcstrings).
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: On the sheet

@available(iOS 17.0, *)
struct CartoucheAmiiboSection: View {
    /// The game, as for its cheats: its Documents, where its choice is,
    /// made when the first choice comes.
    let game: CartoucheSwitchSaveGame
    /// Whether the game runs behind the console: its page places an amiibo
    /// on its reader.
    let isRunning: Bool
    /// The amiibo the game starts with, read as the sheet shows, and as its
    /// page changes it: nil before it is read, the name, or "" for none.
    @State private var chosen: String?

    /// The row, which a list can scroll to.
    static let row = "amiibo"

    #if CARTOUCHE_GALLERY
    /// Where the row is in the window, once the list has laid it out, for
    /// the gallery's screenshot of the sheet at its amiibo.
    static var galleryRowFrame: CGRect?
    #endif

    var body: some View {
        Section {
            NavigationLink {
                CartoucheAmiiboView(game: game, isRunning: isRunning, chosen: $chosen)
            } label: {
                LabeledContent {
                    Text(chosen.map { $0.isEmpty ? CartoucheText.amiiboNone : $0 } ?? "")
                } label: {
                    Label(CartoucheText.amiiboTitle, systemImage: "dot.radiowaves.left.and.right")
                }
            }
            .id(Self.row)
            #if CARTOUCHE_GALLERY
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Self.galleryRowFrame = $0 }
            #endif
        }
        .task(id: game.target?.documents) {
            guard let documents = game.target?.documents else {
                chosen = ""
                return
            }
            chosen = await Task.detached(priority: .utility) {
                CartoucheAmiibo.chosenFigure(store: CartoucheAmiibo.store, documents: documents)?.name ?? ""
            }.value
        }
    }
}

// MARK: The page

@available(iOS 17.0, *)
struct CartoucheAmiiboView: View {
    let game: CartoucheSwitchSaveGame
    let isRunning: Bool
    /// The amiibo the game starts with, for the sheet's row: its name, or
    /// "" for none.
    @Binding var chosenOnSheet: String?

    /// The player's amiibo, in the order of their names.
    @State private var figures: [CartoucheAmiiboFigure] = []
    /// The file of the one the game starts with; nil for none.
    @State private var chosen: String?
    @State private var loaded = false
    @State private var choosing = false
    @State private var working = false
    /// What the last add brought.
    @State private var added: CartoucheAmiiboAdded?
    /// Why the last step did not go through, in a sentence.
    @State private var refusal: String?
    /// Why the last step failed, and the report on it.
    @State private var failure: CartoucheReport?
    /// The amiibo the player asked to remove.
    @State private var removing: CartoucheAmiiboFigure?
    /// The game's Documents, once made for a choice that came before its
    /// first start.
    @State private var made: URL?
    /// Whether the game that runs started with its reader file: an amiibo
    /// can be placed on its reader.
    @State private var canPlace = false
    /// What the last step on the reader did, in a sentence.
    @State private var onReader: String?

    #if CARTOUCHE_GALLERY
    /// What the gallery picks as the page opens, for its screenshot.
    static var galleryPick: (() async -> [URL])?
    #endif

    init(game: CartoucheSwitchSaveGame, isRunning: Bool, chosen: Binding<String?> = .constant(nil)) {
        self.game = game
        self.isRunning = isRunning
        self._chosenOnSheet = chosen
    }

    private var documents: URL? { made ?? game.target?.documents }

    /// A choice is the next start's: the game may run meanwhile.
    private var isBusy: Bool { working }

    /// Whether the player's amiibo and the game's choice follow them to
    /// their other devices, through the saves folder they chose
    /// (CartoucheKits): on a Mac, not the one the Builder keeps there alone.
    private var follows: Bool {
        let backups = CartoucheSaveBackups.shared
        #if os(macOS)
        return backups.isOn && !backups.keepsOnThisMacAlone
        #else
        return backups.isOn
        #endif
    }

    /// Leaving the page: what changed goes to the saves folder now, the
    /// player's amiibo with the game's choice, rather than after the game's
    /// next start (CartoucheSaveBackups.kitsChanged); nothing while the
    /// game runs, whose kits go after it. A Mac sends it within a minute.
    private func sendChanges() {
        #if os(iOS)
        guard !isRunning, !game.isRunningNow(), let target = game.target ?? (made != nil ? game.makeTarget() : nil) else { return }
        CartoucheSaveBackups.shared.kitsChanged(target)
        #endif
    }

    var body: some View {
        List {
            addSection
            if added != nil || refusal != nil || failure != nil || onReader != nil {
                outcomeSection
            }
            if loaded, isRunning, !figures.isEmpty {
                readerSection
            }
            if loaded {
                figuresSection
            }
        }
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.amiiboTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .cartoucheConsolePage(CartoucheText.amiiboTitle)
        #endif
        .overlay {
            if working {
                ProgressView()
                    .controlSize(.large)
                    .padding(28)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.data, .folder], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            Task { await add(urls) }
        }
        .confirmationDialog(CartoucheText.amiiboRemoveQuestion, isPresented: Binding(get: { removing != nil },
                                                                                    set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { figure in
            Button(CartoucheText.amiiboRemove, role: .destructive) {
                Task { await remove(figure) }
            }
            Button(CartoucheText.cancel, role: .cancel) {}
        } message: { _ in
            Text(CartoucheText.amiiboRemoveMessage + (follows ? " " + CartoucheText.amiiboRemoveFollows : ""))
        }
        .onDisappear(perform: sendChanges)
        .task {
            await look()
            #if CARTOUCHE_GALLERY
            if let pick = Self.galleryPick {
                let urls = await pick()
                if !urls.isEmpty { await add(urls) }
            }
            #endif
        }
    }

    // MARK: Sections

    private var addSection: some View {
        Section {
            Text(CartoucheText.amiiboIntro)
            Button {
                choosing = true
            } label: {
                Label(CartoucheText.amiiboAdd, systemImage: "plus.circle")
            }
            // The player's amiibo are every game's: one added while the game
            // runs changes nothing of it.
            .disabled(working)
            Text(follows ? CartoucheText.amiiboFollow : CartoucheText.amiiboStay)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// While the game runs: each of the player's amiibo to place on its
    /// reader, and the reader to empty; or, for a game that started
    /// without its reader, how to have it.
    private var readerSection: some View {
        CartoucheSection {
            if canPlace {
                ForEach(figures) { figure in
                    Button {
                        Task { await place(figure) }
                    } label: {
                        Label(CartoucheText.amiiboPlace(figure.name), systemImage: "dot.radiowaves.left.and.right")
                    }
                    .disabled(working)
                }
                Button {
                    Task { await lift() }
                } label: {
                    Label(CartoucheText.amiiboLift, systemImage: "hand.raised")
                }
                .disabled(working)
            } else {
                Text(CartoucheText.amiiboReaderLater)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(CartoucheText.amiiboReaderHeader)
        } footer: {
            Text(CartoucheText.amiiboReaderFooter)
        }
    }

    private var outcomeSection: some View {
        Section {
            if let added {
                if !added.added.isEmpty {
                    Label(CartoucheText.amiiboAdded(added.added.count), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                }
                ForEach(added.known) { figure in
                    Label(CartoucheText.amiiboKnown(figure.name), systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
                ForEach(added.refused, id: \.self) { refused in
                    Label(CartoucheText.amiiboNotAdded(refused.name, Self.text(of: refused.refusal)),
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.orange)
                }
            }
            if let onReader {
                Label(onReader, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.green)
            }
            if let refusal {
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

    /// None, then the player's amiibo, the game's choice ticked.
    private var figuresSection: some View {
        CartoucheSection {
            choiceRow(name: CartoucheText.amiiboNoneRow, file: nil)
            ForEach(figures) { figure in
                HStack(spacing: 12) {
                    choiceRow(name: figure.name, file: figure.file)
                    Button(role: .destructive) {
                        removing = figure
                    } label: {
                        Image(systemName: "trash")
                            .imageScale(.large)
                    }
                    .buttonStyle(.borderless)
                    .disabled(working)
                    .accessibilityLabel(CartoucheText.amiiboRemoveOne(figure.name))
                }
            }
            if figures.isEmpty {
                Text(CartoucheText.amiiboEmpty)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(CartoucheText.amiiboChosenHeader)
        } footer: {
            Text(CartoucheText.amiiboFooter)
        }
    }

    private func choiceRow(name: String, file: String?) -> some View {
        let isChosen = chosen == file
        return Button {
            Task { await choose(file) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                // Said by the row's trait, selected, rather than read out.
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .imageScale(.large)
                    .foregroundStyle(isChosen ? Color.accentColor : Color.secondary)
                    .accessibilityHidden(true)
                Text(verbatim: name)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    // MARK: Steps

    /// Reads the player's amiibo and the game's choice again, off the main
    /// thread.
    private func look() async {
        let documents = documents
        let (figures, chosen, canPlace) = await Task.detached(priority: .userInitiated) { () -> ([CartoucheAmiiboFigure], String?, Bool) in
            let store = CartoucheAmiibo.store
            return (CartoucheAmiibo.load(store: store),
                    documents.flatMap { CartoucheAmiibo.chosenFigure(store: store, documents: $0)?.file },
                    documents.map { CartoucheAmiibo.canPlace(in: $0) } ?? false)
        }.value
        self.figures = figures
        self.chosen = chosen
        self.canPlace = canPlace
        loaded = true
        chosenOnSheet = chosen.flatMap { file in figures.first { $0.file == file }?.name } ?? ""
    }

    private func clear() {
        added = nil
        refusal = nil
        failure = nil
        onReader = nil
    }

    /// Keeps the amiibo in URLS, the files and folders the player picked,
    /// for every game.
    private func add(_ urls: [URL]) async {
        clear()
        working = true
        defer { working = false }
        do {
            let outcome = try await Task.detached(priority: .userInitiated) { () -> CartoucheAmiiboAdded in
                let accessing = urls.map { $0.startAccessingSecurityScopedResource() }
                defer {
                    for (url, accessed) in zip(urls, accessing) where accessed { url.stopAccessingSecurityScopedResource() }
                }
                return try CartoucheAmiibo.add(urls, to: CartoucheAmiibo.store)
            }.value
            added = outcome
            CartoucheReports.note("Amiibo: " + String(outcome.added.count) + " added, " + String(outcome.known.count)
                                  + " already kept" + Self.refusedNote(outcome.refused.map(\.refusal)))
        } catch {
            failure = CartoucheReports.make(.amiibo, CartoucheText.amiiboAddFailed, message: error.localizedDescription,
                                            error: error, step: "Adding amiibo", stage: "amiiboAdd")
        }
        await look()
    }

    /// Makes FILE the amiibo the game starts with; nil for none.
    private func choose(_ file: String?) async {
        clear()
        guard chosen != file else { return }
        working = true
        defer { working = false }
        if documents == nil { made = game.makeTarget()?.documents }
        guard let documents else {
            refusal = CartoucheText.amiiboChooseFailed
            return
        }
        do {
            try await Task.detached(priority: .userInitiated) { try CartoucheAmiibo.choose(file, in: documents) }.value
            CartoucheReports.note(game.name + ": " + (file == nil ? "starts without an amiibo" : "starts with an amiibo"))
        } catch {
            failure = CartoucheReports.make(.amiibo, CartoucheText.amiiboChooseFailed, message: error.localizedDescription,
                                            error: error, step: "Choosing the amiibo of " + game.name, stage: "amiiboChoose")
        }
        await look()
    }

    /// Places FIGURE on the reader of the game that runs, which finds it the
    /// next time it looks for one.
    private func place(_ figure: CartoucheAmiiboFigure) async {
        clear()
        guard let documents else { return }
        working = true
        defer { working = false }
        do {
            try await Task.detached(priority: .userInitiated) {
                try CartoucheAmiibo.place(figure, store: CartoucheAmiibo.store, documents: documents)
            }.value
            onReader = CartoucheText.amiiboPlaced(figure.name)
            CartoucheReports.note(game.name + ": an amiibo placed on the reader while it runs")
        } catch let refused as CartoucheAmiiboRefusal {
            refusal = CartoucheText.amiiboNotPlaced(figure.name, Self.text(of: refused))
        } catch {
            failure = CartoucheReports.make(.amiibo, CartoucheText.amiiboPlaceFailed, message: error.localizedDescription,
                                            error: error, step: "Placing an amiibo on the reader of " + game.name, stage: "amiiboPlace")
        }
    }

    /// Empties the reader of the game that runs.
    private func lift() async {
        clear()
        guard let documents else { return }
        working = true
        defer { working = false }
        do {
            try await Task.detached(priority: .userInitiated) { try CartoucheAmiibo.lift(documents: documents) }.value
            onReader = CartoucheText.amiiboLifted
            CartoucheReports.note(game.name + ": the amiibo taken off the reader while it runs")
        } catch {
            failure = CartoucheReports.make(.amiibo, CartoucheText.amiiboPlaceFailed, message: error.localizedDescription,
                                            error: error, step: "Taking the amiibo off the reader of " + game.name, stage: "amiiboLift")
        }
    }

    /// Takes FIGURE out of Cartouche, for every game.
    private func remove(_ figure: CartoucheAmiiboFigure) async {
        removing = nil
        clear()
        working = true
        defer { working = false }
        do {
            try await Task.detached(priority: .userInitiated) { try CartoucheAmiibo.remove(figure.file, from: CartoucheAmiibo.store) }.value
            CartoucheReports.note("Amiibo: one removed")
        } catch {
            failure = CartoucheReports.make(.amiibo, CartoucheText.amiiboRemoveFailed, message: error.localizedDescription,
                                            error: error, step: "Removing an amiibo", stage: "amiiboRemove")
        }
        await look()
    }

    /// The refusals of the files that did not come, for the journal: their
    /// kinds, never their names.
    private static func refusedNote(_ refusals: [CartoucheAmiiboRefusal]) -> String {
        guard !refusals.isEmpty else { return "" }
        return "; refused: " + refusals.map { refusal -> String in
            switch refusal {
            case .size(let size): return "a file of " + String(size) + " bytes"
            case .notAmiibo: return "not an amiibo"
            case .unsafe: return "a link or too many files"
            case .none: return "a folder without one"
            }
        }.joined(separator: ", ")
    }

    /// What the player reads of REFUSAL.
    static func text(of refusal: CartoucheAmiiboRefusal) -> String {
        switch refusal {
        case .size(let size): return CartoucheText.amiiboWrongSize(Int(clamping: size))
        case .notAmiibo: return CartoucheText.amiiboNotAmiibo
        case .unsafe: return CartoucheText.amiiboUnsafe
        case .none: return CartoucheText.amiiboNoneInFolder
        }
    }
}
