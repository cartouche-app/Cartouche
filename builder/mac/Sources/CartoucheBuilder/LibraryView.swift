//
//  LibraryView.swift
//  Cartouche Builder
//
//  Every game: those of the sources folder and those of the games folder
//  that have only their IPA, by their covers, with what nxnative improved
//  and a button that rebuilds them, or adds them to the build running. A
//  game chosen opens its sheet beside them, and chosen again closes it.
//

import BuilderKit
import SwiftUI

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all, due, upToDate, problems

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return tr("library.all", "All")
        case .due: return tr("common.toRebuild", "To rebuild")
        case .upToDate: return tr("common.upToDate", "Up to date")
        case .problems: return tr("library.toLookAt", "To look at")
        }
    }

    func keeps(_ game: Game) -> Bool {
        switch self {
        case .all: return true
        case .due: return game.state == .due || game.state == .building || game.state == .queued
        case .upToDate: return game.state == .upToDate && !game.crashes
        case .problems: return [GameState.failed, .damaged, .noProfile, .notFollowed].contains(game.state) || (game.state == .upToDate && game.crashes)
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var filter: LibraryFilter = .all
    @State private var showBundleIPA = false
    @State private var search = ""

    private var games: [Game] {
        let all = model.library?.games ?? []
        let words = search.trimmingCharacters(in: .whitespaces)
        return all.filter { game in
            filter.keeps(game) && (words.isEmpty || game.name.localizedCaseInsensitiveContains(words) || game.titleID.localizedCaseInsensitiveContains(words))
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    PageHeader(title: tr("common.library", "Library"), subtitle: subtitle) {
                        FilterPicker(filter: $filter)
                    }
                    if let problems = model.library?.problems, !problems.isEmpty {
                        ProblemsCard(problems: problems)
                    }
                    if let shortfall = model.library?.room?.shortfall {
                        RoomCard(title: shortfall.title, text: shortfall.text)
                    }
                    if filter == .all || filter == .problems, let issues = model.library?.issues, !issues.isEmpty {
                        IssuesCard(issues: issues, open: model.library?.games.isEmpty ?? true)
                    }
                    if filter != .upToDate, !model.dueOutsideBatch.isEmpty {
                        DueCard(due: model.dueOutsideBatch)
                    }
                    if model.library == nil {
                        LoadingCard()
                    } else if games.isEmpty {
                        EmptyLibrary(filter: filter, searching: !search.isEmpty)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 22, alignment: .top)], alignment: .leading, spacing: 26) {
                            ForEach(games) { game in
                                GameCard(game: game, selected: model.selection == game.titleID)
                                    .onTapGesture { model.selection = model.selection == game.titleID ? nil : game.titleID }
                                    .contextMenu { GameMenu(game: game) }
                            }
                        }
                    }
                }
                .padding(28)
            }
            // The game's sheet, in a column of its own width (Columns): not
            // the system's inspector, which on macOS 27 made the page wider
            // than the window until AppKit ended the app.
            if let game = model.game(model.selection) {
                Divider()
                GameDetailView(game: game)
                    .frame(width: Columns.sheet)
                    .transition(.move(edge: .trailing))
            }
        }
        .animation(.snappy(duration: 0.25), value: model.selection != nil)
        .searchable(text: $search, placement: .toolbar, prompt: tr("library.searchAGame", "Search a game"))
        .sheet(isPresented: $showBundleIPA) { BundleIPAView() }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showBundleIPA = true
                } label: {
                    Label(tr("library.importIpaRomfs", "Import IPA + ROMFS…"), systemImage: "square.and.arrow.down")
                }
                .disabled(model.engine == nil || model.isBuilding || model.bundling || (model.config?.games.isEmpty ?? true))
                if model.isBuilding {
                    Button {
                        model.section = .activity
                    } label: {
                        Label(tr("common.builds", "Builds"), systemImage: "hammer.fill")
                    }
                } else {
                    Button {
                        model.build()
                    } label: {
                        Label(tr("library.rebuildWhatIsDue", "Rebuild what is due"), systemImage: "sparkles")
                    }
                    .disabled(!model.canBuild || model.dueOutsideBatch.isEmpty)
                    .help(tr("library.buildsEveryGameNxnativeImproved", "Builds every game nxnative improved"))
                }
            }
        }
    }

    private var subtitle: String {
        guard let library = model.library else { return tr("library.readingYourGames", "Reading your games…") }
        let count = library.games.count
        let gamesText = (count == 1 ? trf("library.games.one", "%@ game", "\(count)") : trf("library.games", "%@ games", "\(count)"))
        var parts = [gamesText]
        // While a batch builds: its games, and those still to rebuild.
        let states = library.games.compactMap { model.progress($0.titleID)?.state }
        let building = states.filter { $0 == "building" }.count
        let waiting = states.filter { $0 == "queued" }.count
        if building > 0 { parts.append(trf("library.building", "%@ building", "\(building)")) }
        if waiting > 0 { parts.append(trf("library.waiting", "%@ waiting", "\(waiting)")) }
        let due = model.dueOutsideBatch.count
        if due > 0 { parts.append(trf("library.toRebuild", "%@ to rebuild", "\(due)")) }
        guard parts.count > 1 else { return gamesText + tr("library.allUpToDate", ", all up to date") }
        return parts.joined(separator: " · ")
    }
}

/// Which games the library shows: in segments, or in a menu when the page
/// is too narrow for them.
struct FilterPicker: View {
    @Binding var filter: LibraryFilter

    var body: some View {
        ViewThatFits(in: .horizontal) {
            picker
                .pickerStyle(.segmented)
                .fixedSize()
            picker
                .pickerStyle(.menu)
                .fixedSize()
        }
    }

    private var picker: some View {
        Picker(tr("common.show", "Show"), selection: $filter) {
            ForEach(LibraryFilter.allCases) { Text($0.title).tag($0) }
        }
        .labelsHidden()
    }
}

/// A game's cover, its name and how it is.
struct GameCard: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        let progress = model.progress(game.titleID)
        let look = GameLook(game, progress: progress)
        VStack(alignment: .leading, spacing: 8) {
            CoverView(game: game)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: look.symbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white, look.color)
                        .symbolRenderingMode(.palette)
                        .padding(5)
                        .background(Circle().fill(.ultraThinMaterial))
                        .padding(8)
                        .opacity(game.state == .upToDate && game.mac?.failed != true && !game.crashes && progress == nil ? 0 : 1)
                }
                .overlay(alignment: .bottom) {
                    if let progress, progress.state == "building" {
                        ProgressView(value: progress.overall ?? progress.frac ?? 0)
                            .progressViewStyle(.linear)
                            .tint(.white)
                            .padding(10)
                            .background(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(selected ? Theme.indigo : Color.primary.opacity(0.08), lineWidth: selected ? 3 : 1)
                )
                .shadow(color: .black.opacity(hovering ? 0.28 : 0.16), radius: hovering ? 12 : 6, y: hovering ? 6 : 3)
                .scaleEffect(hovering ? 1.025 : 1)
            Text(game.name)
                .font(.callout.weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            HStack(spacing: 5) {
                Circle()
                    .fill(look.color)
                    .frame(width: 7, height: 7)
                Text(look.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(.snappy(duration: 0.18)) { hovering = inside }
        }
    }
}

/// The cover, or the game's icon, or its initials on Cartouche's colours.
struct CoverView: View {
    @EnvironmentObject private var covers: CoverStore
    let game: Game
    var corner: CGFloat = 0

    var body: some View {
        ZStack {
            if let image = covers.image(game.titleID) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Theme.gradient
                Text(initials)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(12)
                    .multilineTextAlignment(.center)
            }
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
        .task(id: game.titleID) {
            await covers.load(game.titleID, icon: game.icon)
        }
    }

    private var initials: String {
        let words = game.name.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).prefix(3)
        return words.compactMap(\.first).map(String.init).joined().uppercased()
    }
}

/// The games that crash as they start, or those nxnative improved, and one
/// button for all that is due, which adds them to the build running if one
/// is: in a row, the button under them when the page is narrower, and the
/// covers above the words when it is narrower still.
struct DueCard: View {
    @EnvironmentObject private var model: AppModel
    let due: [Game]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) {
                covers
                texts
                    .frame(idealWidth: 260, maxWidth: .infinity, alignment: .leading)
                button
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    covers
                    texts
                        .frame(idealWidth: 200, maxWidth: .infinity, alignment: .leading)
                }
                button
            }
            VStack(alignment: .leading, spacing: 12) {
                covers
                texts
                button
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .fill(Theme.gradient)
                .opacity(0.14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Theme.indigo.opacity(0.25))
        )
    }

    private var covers: some View {
        HStack(spacing: -18) {
            ForEach(due.prefix(4)) { game in
                CoverView(game: game)
                    .frame(width: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.background, lineWidth: 2))
                    .shadow(radius: 3)
            }
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(names(crashing.isEmpty ? due : crashing))
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            // Those that crash named above, what else is due.
            if !crashing.isEmpty, crashing.count < due.count {
                let others = due.filter { !$0.dueForCrash }
                Text(others.count == 1 ? trf("library.1MoreToRebuild", "1 more to rebuild: %@", "\(names(others))")
                     : trf("library.moreToRebuild", "%@ more to rebuild: %@", "\(others.count)", "\(names(others))"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    private var crashing: [Game] { due.filter(\.dueForCrash) }

    private var button: some View {
        Button {
            model.build()
        } label: {
            Group {
                if model.isBuilding {
                    Label(due.count == 1 ? tr("common.addItToTheQueue", "Add it to the queue") : tr("library.addThemToTheQueue", "Add them to the queue"),
                          systemImage: "text.badge.plus")
                } else {
                    Label(tr("library.rebuildAll", "Rebuild all"), systemImage: "sparkles")
                }
            }
            .padding(.horizontal, 6)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!model.canBuild)
        .help(model.isBuilding ? tr("library.buildIsRunningTheseGames", "A build is running: these games are built after it, and after the games waiting.") : "")
    }

    private var title: String {
        if !crashing.isEmpty {
            return crashing.count == 1 ? tr("library.1OfYourGamesCrashes", "1 of your games crashes as it starts")
                : trf("common.ofYourGamesCrash", "%@ of your games crash as they start", "\(crashing.count)")
        }
        let improved = due.filter { $0.reasons != ["new"] }.count
        if improved == 0 {
            return due.count == 1 ? tr("library.1GameToBuild", "1 game to build") : trf("library.gamesToBuild", "%@ games to build", "\(due.count)")
        }
        return improved == 1 ? tr("library.nxnativeImproved1OfYour", "nxnative improved 1 of your games")
            : trf("common.nxnativeImprovedOfYourGames", "nxnative improved %@ of your games", "\(improved)")
    }

    private func names(_ games: [Game]) -> String {
        games.prefix(5).map(\.name).joined(separator: ", ") + (games.count > 5 ? "…" : "")
    }
}

/// What keeps the builder from working: folders not chosen or not there.
struct ProblemsCard: View {
    @EnvironmentObject private var model: AppModel
    let problems: [String]

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "folder.badge.questionmark")
                    .font(.title)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("library.cartoucheNeedsYourFolders", "Cartouche needs your folders"))
                        .font(.headline)
                    ForEach(problems, id: \.self) { problem in
                        Text(problem)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack { buttons }
                        VStack(alignment: .leading) { buttons }
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        SettingsLink {
            Text(tr("library.chooseTheFolders", "Choose the folders…"))
        }
        if model.library?.folders?.remote == true {
            Button(tr("library.connectTheNasAgain", "Connect the NAS again")) { model.mountShares() }
        }
    }
}

/// Less room on the build folders' disk than the settings keep free: said
/// before a build is skipped for it, with what makes room (disks.py, room).
struct RoomCard: View {
    @EnvironmentObject private var model: AppModel
    let title: String
    let text: String

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "internaldrive")
                    .font(.title)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack { buttons }
                        VStack(alignment: .leading) { buttons }
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(tr("library.openStorage", "Open Storage")) { model.section = .storage }
        SettingsLink {
            Text(tr("library.settings", "Settings…"))
        }
    }
}

/// What the engine left aside in the sources folder, and why, as it says it
/// (library.py): a file whose name does not say its game while prod.keys
/// are not chosen, a file cut short, a second copy of a game. Open when no
/// game was found, as the reasons are then what the player needs; one line
/// to open otherwise, as a copy the player keeps on purpose is no news.
struct IssuesCard: View {
    @EnvironmentObject private var model: AppModel
    let issues: [String]
    let open: Bool
    @State private var expanded = false
    @State private var all = false

    private static let shown = 4

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "questionmark.folder")
                    .font(.title)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 6) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline) {
                            heading
                            Spacer(minLength: 12)
                            toggle
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            heading
                            toggle
                        }
                    }
                    if open || expanded {
                        ForEach(all ? issues : Array(issues.prefix(IssuesCard.shown)), id: \.self) { issue in
                            Text(issue)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !all && issues.count > IssuesCard.shown {
                            Button(trf("library.showTheOthers", "Show the %@ others", "\(issues.count - IssuesCard.shown)")) { all = true }
                                .buttonStyle(.link)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack { buttons }
                            VStack(alignment: .leading) { buttons }
                        }
                        .padding(.top, 4)
                    }
                }
            }
        }
    }

    private var heading: some View {
        Text(issues.count == 1 ? tr("library.1FileOrFolderLeft", "1 file or folder left aside in your dumps")
             : trf("library.filesOrFoldersLeftAside", "%@ files or folders left aside in your dumps", "\(issues.count)"))
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var toggle: some View {
        if !open {
            Button(expanded ? tr("library.hide", "Hide") : tr("library.seeWhy", "See why")) { expanded.toggle() }
                .buttonStyle(.link)
        }
    }

    @ViewBuilder private var buttons: some View {
        if let sources = model.config?.sources, !sources.isEmpty {
            Button(tr("library.showTheDumpsFolder", "Show the dumps folder")) { model.open(sources) }
        }
        NamingHelpButton(title: NamingHelpButton.dumps, onDumps: true)
        SettingsLink {
            Text(tr("library.settings", "Settings…"))
        }
    }
}

struct LoadingCard: View {
    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            Text(tr("library.readingYourGames", "Reading your games…"))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }
}

struct EmptyLibrary: View {
    @EnvironmentObject private var model: AppModel
    let filter: LibraryFilter
    let searching: Bool

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: searching ? "magnifyingglass" : filter == .due ? "checkmark.seal" : "gamecontroller")
        } description: {
            Text(text)
        } actions: {
            if !searching && filter == .all && model.foldersMissing {
                Button(tr("library.chooseMyFolders", "Choose my folders")) {
                    model.openSetup(at: (model.config?.sources ?? "").isEmpty ? .sources : .games)
                }
                .buttonStyle(.borderedProminent)
            } else if !searching && filter == .all && (model.library?.issues.isEmpty ?? true) {
                // No game in the dumps folder, and nothing left aside, which
                // the card above opens the help from: how the Builder finds them.
                NamingHelpButton(title: NamingHelpButton.dumps, onDumps: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 280)
    }

    private var title: String {
        if searching { return tr("library.noGameByThatName", "No game by that name") }
        switch filter {
        case .due: return tr("library.nothingToRebuild", "Nothing to rebuild")
        case .upToDate: return tr("library.noGameUpToDate", "No game up to date yet")
        case .problems: return tr("library.nothingToLookAt", "Nothing to look at")
        case .all: return tr("library.noGameYet", "No game yet")
        }
    }

    private var text: String {
        if searching { return "" }
        switch filter {
        case .due: return tr("library.everyGameIsBuiltFrom", "Every game is built from nxnative’s latest improvements.")
        case .all:
            if !(model.library?.issues.isEmpty ?? true) {
                return tr("library.aboveWhatCartoucheLeftAside", "Above, what Cartouche left aside in your dumps folder, and why.")
            }
            return tr("library.putYourDumpsInYour", "Put your dumps in your dumps folder: loose, or each in a folder.")
        default: return ""
        }
    }
}

/// What can be done to a game, from its card.
struct GameMenu: View {
    @EnvironmentObject private var model: AppModel
    let game: Game

    var body: some View {
        if model.canPlay(game) {
            MacPlayItems(game: game, games: model.macGames)
            Divider()
        }
        if game.canBuild {
            if let progress = model.progress(game.titleID) {
                // In the build running: this game alone, the others go on.
                if progress.state == "building" {
                    Button(tr("library.stopItsBuild", "Stop its build")) { model.stopBuild(game.titleID) }
                        .disabled(model.stopping(game.titleID))
                } else {
                    Button(tr("common.removeFromTheQueue", "Remove from the queue")) { model.takeOut(game.titleID) }
                        .disabled(!model.canTakeOut(game.titleID))
                }
            } else if model.isBuilding {
                Button(tr("common.addToTheQueue", "Add to the queue")) {
                    model.build([game.titleID], force: game.state != .due)
                }
                .disabled(!model.canBuild)
            } else {
                Button(game.state == .due ? tr("library.rebuildNow", "Rebuild now") : tr("common.buildAgain", "Build again")) {
                    model.build([game.titleID], force: game.state != .due)
                }
                .disabled(!model.canBuild)
            }
            Button(game.followed ? tr("library.stopFollowing", "Stop following") : tr("common.follow", "Follow")) {
                model.follow(game, !game.followed)
            }
        }
        if let ipa = game.ipa, ipa.present {
            Divider()
            Button(tr("library.showTheIpaInThe", "Show the IPA in the Finder")) { model.reveal(ipa.path) }
        }
        if let app = game.mac?.app, app.present {
            Button(tr("library.showItsMacAppIn", "Show its Mac app in the Finder")) { model.reveal(app.path) }
        }
        if let source = game.source, !source.isEmpty {
            Button(tr("library.showItsSourcesInThe", "Show its sources in the Finder")) { model.reveal(source) }
        }
    }
}

/// Play and Game settings in a game's menu, as the game is now: Play
/// brings a game playing to the front.
struct MacPlayItems: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    @ObservedObject var games: MacGames

    var body: some View {
        let playing = games.isPlaying(game.titleID)
        let installing = model.installing == game.titleID
        Button(playing ? tr("common.showTheGame", "Show the game") : installing ? tr("common.installing2", "Installing…") : tr("common.playOnThisMac", "Play on this Mac")) {
            model.play(game)
        }
        .disabled(installing)
        Button(tr("common.gameSettings", "Game settings")) { model.play(game, settings: true) }
            .disabled(playing || installing || games.preparing.contains(game.titleID))
    }
}
