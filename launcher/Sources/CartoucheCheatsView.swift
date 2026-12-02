//
//  CartoucheCheatsView.swift
//  Cartouche
//
//  A game's cheats, from its sheet (CartoucheCheats.swift): Add cheats,
//  from Files, as the game's .txt, its folder or its ZIP, and the list of
//  the cheats of the version installed, each ticked or not, in the file's
//  order, a section's cheats under its name, the master code always on,
//  and what keeps a cheat off: an instruction nxnative does not run, a line
//  that is not code, and on an iPhone, a cheat that writes the game's code.
//  Untick them all, Delete these cheats, and the files of other versions of
//  the game, which work only with theirs. Nothing changes while the game
//  runs behind the console; what is ticked runs from its next start, as
//  Cartouche names the folder to nxnative before it
//  (CartoucheCheats.prepareStart). The same page in the console on the
//  Mac, its words of a Mac (builder/mac/console/Console.xcstrings), where a
//  cheat of the game's code runs too.
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: On the sheet

@available(iOS 17.0, *)
struct CartoucheCheatsSection: View {
    /// The game, as for its mods: its Documents, where its cheats are, made
    /// when the first file comes, and its bundle, which says its build.
    let game: CartoucheSwitchSaveGame
    /// Whether the game runs behind the console: its cheats stay as they
    /// are.
    let isRunning: Bool
    /// The game's cheats, read as the sheet shows, and as its page changes
    /// them.
    @State private var shelf: CartoucheCheatsShelf?

    /// The row, which a list can scroll to.
    static let row = "cheats"

    #if CARTOUCHE_GALLERY
    /// Where the row is in the window, once the list has laid it out, for
    /// the gallery's screenshot of the sheet at its cheats.
    static var galleryRowFrame: CGRect?
    #endif

    var body: some View {
        Section {
            NavigationLink {
                CartoucheCheatsView(game: game, isRunning: isRunning, shelf: $shelf)
            } label: {
                LabeledContent {
                    Text(shelf.map(CartoucheCheatsView.summary(of:)) ?? "")
                } label: {
                    Label(CartoucheText.cheatsTitle, systemImage: "wand.and.stars")
                }
            }
            .id(Self.row)
            #if CARTOUCHE_GALLERY
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Self.galleryRowFrame = $0 }
            #endif
        }
        .task(id: game.target?.documents) {
            guard let documents = game.target?.documents else {
                shelf = CartoucheCheatsShelf()
                return
            }
            let bundle = game.bundle
            shelf = await Task.detached(priority: .utility) {
                CartoucheCheats.load(in: documents, module: bundle.flatMap(CartoucheCheats.module(ofBundle:)),
                                     refusesCode: CartoucheCheatsView.refusesCode)
            }.value
        }
    }
}

// MARK: The page

@available(iOS 17.0, *)
struct CartoucheCheatsView: View {
    let game: CartoucheSwitchSaveGame
    let isRunning: Bool
    /// The game's cheats, for the sheet's row.
    @Binding var shelfOnSheet: CartoucheCheatsShelf?

    @State private var shelf = CartoucheCheatsShelf()
    /// The build of the game installed, read in its bundle; nil for a build
    /// that does not say it.
    @State private var module: CartoucheGameModule?
    @State private var loaded = false
    @State private var choosing = false
    @State private var working = false
    /// What the last add brought: how many cheats for the version
    /// installed, whether its file came renamed, and whether one came for
    /// another version.
    @State private var added: (count: Int?, renamed: Bool, other: Bool)?
    /// Why what was picked did not come, or a tick did not go through: a
    /// sentence for each.
    @State private var refusals: [String] = []
    /// Why the last step failed, and the report on it.
    @State private var failure: CartoucheReport?
    /// The build whose file the player asked to delete.
    @State private var deleting: String?
    /// The game's Documents, once made for cheats that came before its
    /// first start.
    @State private var made: URL?

    #if CARTOUCHE_GALLERY
    /// What the gallery picks as the page opens, for its screenshot.
    static var galleryPick: (() async -> URL?)?
    #endif

    /// On an iPhone, the game's code is the one iOS signed: a cheat that
    /// writes it stays off, as nxnative turns it off there.
    nonisolated static var refusesCode: Bool {
        #if os(iOS)
        return true
        #else
        return false
        #endif
    }

    init(game: CartoucheSwitchSaveGame, isRunning: Bool, shelf: Binding<CartoucheCheatsShelf?> = .constant(nil)) {
        self.game = game
        self.isRunning = isRunning
        self._shelfOnSheet = shelf
    }

    private var documents: URL? { made ?? game.target?.documents }

    /// The game's title IDs, its regions' too: a file of any is the game's.
    private var titleIds: [String] {
        guard let titleId = game.titleId, !titleId.isEmpty else { return [] }
        return CartoucheCatalog.shared.game(titleId: titleId)?.titleIds ?? [titleId]
    }

    private var isBusy: Bool { isRunning || working }

    /// Whether the game's cheats follow the player to their other devices,
    /// through the saves folder they chose (CartoucheKits): on a Mac, not
    /// the one the Builder keeps there alone.
    private var follows: Bool {
        let backups = CartoucheSaveBackups.shared
        #if os(macOS)
        return backups.isOn && !backups.keepsOnThisMacAlone
        #else
        return backups.isOn
        #endif
    }

    /// Leaving the page: what changed goes to the saves folder now, rather
    /// than after the game's next start (CartoucheSaveBackups.kitsChanged);
    /// a Mac sends it within a minute.
    private func sendChanges() {
        #if os(iOS)
        guard !isRunning, !game.isRunningNow(), let target = game.target ?? (made != nil ? game.makeTarget() : nil) else { return }
        CartoucheSaveBackups.shared.kitsChanged(target)
        #endif
    }

    /// What the sheet's row says of SHELF: none for the version installed,
    /// all off, or how many are ticked.
    static func summary(of shelf: CartoucheCheatsShelf) -> String {
        guard shelf.cheats != nil else { return CartoucheText.cheatsNone }
        return shelf.on == 0 ? CartoucheText.cheatsAllOff : CartoucheText.cheatsOn(shelf.on)
    }

    var body: some View {
        List {
            addSection
            if added != nil || !refusals.isEmpty || failure != nil {
                outcomeSection
            }
            if loaded {
                installedSection
                if !shelf.others.isEmpty {
                    othersSection
                }
            }
        }
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.cheatsTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .cartoucheConsolePage(CartoucheText.cheatsTitle)
        #endif
        .overlay {
            if working {
                ProgressView()
                    .controlSize(.large)
                    .padding(28)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.plainText, .zip, .folder]) { result in
            guard case .success(let url) = result else { return }
            Task { await add(url) }
        }
        .confirmationDialog(CartoucheText.cheatsDeleteQuestion, isPresented: Binding(get: { deleting != nil },
                                                                                  set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { build in
            Button(CartoucheText.cheatsDeleteOne, role: .destructive) {
                Task { await delete(build) }
            }
            Button(CartoucheText.cancel, role: .cancel) {}
        } message: { _ in
            Text(CartoucheText.cheatsDeleteMessage + (follows ? " " + CartoucheText.cheatsDeleteFollows : ""))
        }
        .onDisappear(perform: sendChanges)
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
            Text(CartoucheText.cheatsIntro)
            Button {
                choosing = true
            } label: {
                Label(CartoucheText.cheatsAdd, systemImage: "plus.circle")
            }
            .disabled(isBusy)
            if Self.refusesCode {
                Text(CartoucheText.cheatsDataOnly)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text(follows ? CartoucheText.cheatsFollow : CartoucheText.cheatsStay)
                .font(.footnote)
                .foregroundStyle(.secondary)
            if isRunning {
                Text(CartoucheText.cheatsRunning)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var outcomeSection: some View {
        Section {
            if let added {
                if let count = added.count {
                    Label(CartoucheText.cheatsAdded(count), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                    if added.renamed {
                        Text(CartoucheText.cheatsAddedRenamed)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if added.other {
                    Label(CartoucheText.cheatsAddedOther, systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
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

    /// The cheats of the version installed, in the file's order: a
    /// section's end, which says nothing, left out.
    private var installedSection: some View {
        CartoucheSection {
            if module == nil {
                Text(CartoucheText.cheatsNoBuild)
                    .foregroundStyle(.secondary)
            } else if let cheats = shelf.cheats {
                ForEach(cheats.filter { $0.marksSection != .end }) { cheat in
                    row(cheat)
                }
                if cheats.contains(where: { $0.kind == .cheat && $0.runs }) {
                    Button {
                        Task { await turnAllOff() }
                    } label: {
                        Label(CartoucheText.cheatsTurnAllOff, systemImage: "circle.dashed")
                    }
                    .disabled(isBusy)
                }
                Button(role: .destructive) {
                    deleting = module?.buildId
                } label: {
                    Label(CartoucheText.cheatsDelete, systemImage: "trash")
                }
                .disabled(isBusy)
            } else {
                Text(CartoucheText.cheatsEmpty)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(game.version.map(CartoucheText.cheatsVersionHeader) ?? CartoucheText.cheatsInstalledHeader)
        } footer: {
            if shelf.cheats != nil {
                Text(CartoucheText.cheatsFooter)
            }
        }
    }

    @ViewBuilder
    private func row(_ cheat: CartoucheCheat) -> some View {
        let indent: CGFloat = cheat.section != nil && cheat.marksSection == nil ? 22 : 0
        switch cheat.kind {
        case .label:
            // A section's name, or a line of the file that names what
            // follows.
            Text(verbatim: cheat.marksSection == .start ? (cheat.section ?? cheat.name) : cheat.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, indent)
        case .master, .cheat:
            if let problem = cheat.problem {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "circle.slash")
                        .imageScale(.large)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: cheat.name)
                            .foregroundStyle(.secondary)
                        Label(Self.text(of: problem), systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(Color.orange)
                    }
                }
                .padding(.leading, indent)
                .accessibilityElement(children: .combine)
            } else if cheat.kind == .master {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .imageScale(.large)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: cheat.name)
                        Text(CartoucheText.cheatsMaster)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, indent)
                .accessibilityElement(children: .combine)
            } else {
                Button {
                    Task { await turn(cheat, on: !cheat.isOn) }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: cheat.isOn ? "checkmark.circle.fill" : "circle")
                            .imageScale(.large)
                            .foregroundStyle(cheat.isOn ? Color.accentColor : Color.secondary)
                        Text(verbatim: cheat.name)
                            .foregroundStyle(Color.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
                .padding(.leading, indent)
                .accessibilityAddTraits(.isToggle)
                .accessibilityAddTraits(cheat.isOn ? .isSelected : [])
            }
        }
    }

    private var othersSection: some View {
        CartoucheSection {
            ForEach(shelf.others) { other in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CartoucheText.cheatsBuild(other.buildId))
                            .font(.body.monospacedDigit())
                        Text(CartoucheText.cheatsCount(other.cheats))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button(role: .destructive) {
                        deleting = other.buildId
                    } label: {
                        Image(systemName: "trash")
                            .imageScale(.large)
                    }
                    .buttonStyle(.borderless)
                    .disabled(isBusy)
                    .accessibilityLabel(CartoucheText.cheatsDeleteOne)
                }
            }
        } header: {
            Text(CartoucheText.cheatsOthersHeader)
        } footer: {
            Text(CartoucheText.cheatsOthersFooter)
        }
    }

    // MARK: Steps

    /// Reads the game's build and its cheats again, off the main thread.
    private func look() async {
        let bundle = game.bundle
        let documents = documents
        let (module, shelf) = await Task.detached(priority: .userInitiated) { () -> (CartoucheGameModule?, CartoucheCheatsShelf) in
            let module = bundle.flatMap(CartoucheCheats.module(ofBundle:))
            guard let documents else { return (module, CartoucheCheatsShelf()) }
            return (module, CartoucheCheats.load(in: documents, module: module, refusesCode: Self.refusesCode))
        }.value
        self.module = module
        show(shelf)
    }

    private func show(_ shelf: CartoucheCheatsShelf) {
        self.shelf = shelf
        loaded = true
        shelfOnSheet = shelf
    }

    private func clear() {
        added = nil
        refusals = []
        failure = nil
    }

    /// Adds the cheat files in URL, the .txt, the folder or the ZIP the
    /// player picked, each in place of the one of its build: the player's
    /// ticks kept, a new file's cheats all off.
    private func add(_ url: URL) async {
        clear()
        guard !game.isRunningNow() else {
            refusals = [CartoucheText.cheatsRunning]
            return
        }
        working = true
        defer { working = false }
        if documents == nil { made = game.makeTarget()?.documents }
        guard let documents else {
            refusals = [CartoucheText.cheatsAddFailed]
            return
        }
        let titleIds = titleIds
        let module = module
        do {
            let pick = try await Task.detached(priority: .userInitiated) { () -> CartoucheCheatsPick in
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                let pick = try await CartoucheCheats.read(url, titleIds: titleIds, module: module)
                try CartoucheCheats.add(pick, to: documents)
                return pick
            }.value
            let installed = pick.found.first { $0.buildId == module?.buildId }
            added = (installed?.cheats, installed?.renamed ?? false, pick.found.contains { $0.buildId != module?.buildId })
            refusals = pick.refused.map { CartoucheText.cheatsNotAdded($0.name, Self.text(of: $0.refusal)) }
            CartoucheReports.note("Cheats of " + game.name + ": " + String(pick.found.count)
                                  + (pick.found.count == 1 ? " file" : " files") + " added from a "
                                  + (pick.isArchive ? "ZIP" : url.hasDirectoryPath ? "folder" : "text file")
                                  + (installed == nil ? ", none for the build installed" : "")
                                  + Self.refusedNote(pick.refused.map(\.refusal)))
        } catch let refusal as CartoucheCheatsRefusal {
            refusals = [Self.text(of: refusal)]
            CartoucheReports.note("Cheats for " + game.name + " refused:" + Self.refusedNote([refusal]))
        } catch is CartoucheZipError {
            refusals = [CartoucheText.cheatsUnreadable]
            CartoucheReports.note("Cheats for " + game.name + ": not an archive Cartouche can read")
        } catch {
            failure = CartoucheReports.make(.cheats, CartoucheText.cheatsAddFailed, message: error.localizedDescription,
                                            error: error, step: "Adding cheats to " + game.name, stage: "cheatsAdd")
        }
        await look()
    }

    private func turn(_ cheat: CartoucheCheat, on: Bool) async {
        guard let module else { return }
        let key = cheat.key
        await change(CartoucheText.cheatsChangeFailed, step: "Ticking a cheat of " + game.name + (on ? " on" : " off"),
                     stage: "cheatsTurn") { documents in
            try CartoucheCheats.turn(key, on: on, of: module, refusesCode: Self.refusesCode, in: documents)
        }
    }

    private func turnAllOff() async {
        guard let module else { return }
        await change(CartoucheText.cheatsChangeFailed, step: "Unticking the cheats of " + game.name,
                     stage: "cheatsTurnAllOff") { documents in
            try CartoucheCheats.turnAllOff(of: module, refusesCode: Self.refusesCode, in: documents)
        }
    }

    private func delete(_ build: String) async {
        deleting = nil
        let module = module
        await change(CartoucheText.cheatsDeleteFailed, step: "Deleting cheats of " + game.name, stage: "cheatsDelete") { documents in
            try CartoucheCheats.delete(build, in: documents)
            return CartoucheCheats.load(in: documents, module: module, refusesCode: Self.refusesCode)
        }
    }

    /// Makes a change to the game's cheats, off the main thread, unless the
    /// game runs: what fails reported as TITLE.
    private func change(_ title: String, step: String, stage: String,
                        _ work: @escaping @Sendable (URL) throws -> CartoucheCheatsShelf) async {
        clear()
        guard let documents else { return }
        guard !game.isRunningNow() else {
            refusals = [CartoucheText.cheatsRunning]
            return
        }
        working = true
        defer { working = false }
        do {
            show(try await Task.detached(priority: .userInitiated) { try work(documents) }.value)
        } catch {
            failure = CartoucheReports.make(.cheats, title, message: error.localizedDescription, error: error, step: step,
                                            stage: stage)
            await look()
        }
    }

    /// The refusals of the files that did not come, for the journal: their
    /// kinds, never their names.
    private static func refusedNote(_ refusals: [CartoucheCheatsRefusal]) -> String {
        guard !refusals.isEmpty else { return "" }
        return "; refused: " + refusals.map { refusal -> String in
            switch refusal {
            case .noFile: return "no cheat file"
            case .noCheats: return "no cheat"
            case .otherGame(let titleId): return "another game, " + titleId
            case .noBuild: return "no build"
            case .notText: return "not text"
            case .unsafe: return "a link or a path out of it"
            }
        }.joined(separator: ", ")
    }

    /// What the player reads of REFUSAL.
    static func text(of refusal: CartoucheCheatsRefusal) -> String {
        switch refusal {
        case .noFile: return CartoucheText.cheatsNoFile
        case .noCheats: return CartoucheText.cheatsNoCheats
        case .otherGame(let titleId):
            return CartoucheText.cheatsOtherGame(CartoucheCatalog.shared.game(titleId: titleId)?.name ?? titleId)
        case .noBuild: return CartoucheText.cheatsUnknownBuild
        case .notText: return CartoucheText.cheatsNotText
        case .unsafe: return CartoucheText.cheatsUnsafe
        }
    }

    /// What the player reads of PROBLEM, which keeps a cheat off.
    static func text(of problem: CartoucheCheatProblem) -> String {
        switch problem {
        case .unsupported: return CartoucheText.cheatsUnsupported
        case .malformed: return CartoucheText.cheatsMalformed
        case .code: return CartoucheText.cheatsCode
        }
    }
}
