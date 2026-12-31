//
//  SetupAssistant.swift
//  Cartouche Builder
//
//  The setup assistant: at the first start, until it is gone through to
//  its end, and from the settings. A step at a time: what the app does,
//  this Mac's tools, the folder of the dumps, the games folder on this Mac
//  or on a NAS, prod.keys, the builds at night, the iPhone, and what is
//  ready. Nothing is chosen for the player: every folder starts empty, and
//  nothing of another app's is read. Each choice is saved as it is made,
//  so the assistant opens again where the player left it, its steps on
//  the left with what is done and what is missing.
//

import AppKit
import BuilderKit
import SwiftUI

/// A step of the setup assistant, in order.
enum SetupStep: Int, CaseIterable, Identifiable {
    case welcome, tools, sources, games, keys, builds, iphone, done

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .welcome: return tr("setupAssistant.welcome", "Welcome")
        case .tools: return tr("common.thisMacsTools", "This Mac’s tools")
        case .sources: return tr("setupAssistant.yourDumps", "Your dumps")
        case .games: return tr("common.gamesFolder2", "Games folder")
        case .keys: return tr("setupAssistant.keys", "Keys")
        case .builds: return tr("common.atNight", "At night")
        case .iphone: return "iPhone"
        case .done: return tr("setupAssistant.ready", "Ready")
        }
    }

    var symbol: String {
        switch self {
        case .welcome: return "hand.wave.fill"
        case .tools: return "wrench.and.screwdriver.fill"
        case .sources: return "tray.full.fill"
        case .games: return "externaldrive.fill.badge.checkmark"
        case .keys: return "key.fill"
        case .builds: return "moon.stars.fill"
        case .iphone: return "iphone.radiowaves.left.and.right"
        case .done: return "checkmark.seal.fill"
        }
    }

    /// A step a build cannot do without: missing, it is marked on the left.
    var isNeeded: Bool { [.tools, .sources, .games].contains(self) }

    var next: SetupStep? { SetupStep(rawValue: rawValue + 1) }
    var previous: SetupStep? { SetupStep(rawValue: rawValue - 1) }
}

/// Where a folder is: on this Mac (or a disk plugged into it), or on a
/// share of the network.
enum FolderPlace {
    case mac, nas

    /// Where PATH is, as far as the Mac can tell: a folder of a share not
    /// mounted now is under /Volumes too.
    static func of(_ path: String) -> FolderPlace {
        guard !path.isEmpty else { return .mac }
        let url = URL(fileURLWithPath: path)
        if let local = try? url.resourceValues(forKeys: [.volumeIsLocalKey]).volumeIsLocal {
            return local ? .mac : .nas
        }
        return path.hasPrefix("/Volumes/") ? .nas : .mac
    }
}

struct SetupAssistant: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var setup: MacSetup
    @EnvironmentObject private var bridge: BridgeController
    @State private var step: SetupStep
    /// The furthest step shown: the steps after it wait their turn.
    @State private var reached: SetupStep
    /// The place chosen for the dumps and for the games, before a folder is.
    @State private var places: [SetupStep: FolderPlace] = [:]
    @State private var sourcesCount: Int?
    /// Whether the dumps folder, with no game in it, holds what nxnative
    /// built already: IPAs, or images of game files (romfs.img).
    @State private var sourcesBuilt = false
    @State private var problem: BuilderProblem?

    nonisolated static let size = CGSize(width: 820, height: 580)
    /// Its height while it is open: `size`'s, or less on a low screen, where
    /// its pages scroll.
    @State private var height: CGFloat

    init(start: SetupStep = .welcome, height: CGFloat) {
        _step = State(initialValue: start)
        _reached = State(initialValue: start)
        _height = State(initialValue: height)
    }

    var body: some View {
        HStack(spacing: 0) {
            StepRail(step: step, reached: reached, mark: railMark) { chosen in go(chosen) }
                .frame(width: 214)
            Divider()
            VStack(spacing: 0) {
                // One page at a time, the next over the one leaving.
                ZStack(alignment: .topLeading) {
                    wholePage
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .id(step)
                        .transition(AnyTransition.opacity.combined(with: AnyTransition.offset(x: 24)))
                }
                .padding(.horizontal, 32)
                .padding(.top, 30)
                .padding(.bottom, 12)
                .clipped()
                // What went wrong, which the window shows above its page,
                // under the assistant.
                if let banner = model.banner, banner.kind == .error {
                    HStack(spacing: 12) {
                        Label(banner.text, systemImage: "exclamationmark.triangle.fill")
                            .font(.callout)
                            .foregroundStyle(.orange)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let problem = banner.problem {
                            ReportButton { problem }
                                .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 10)
                }
                Divider()
                footer
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: Self.size.width, height: height)
        .interactiveDismissDisabled()
        .task(id: config.sources) { await countSources() }
    }

    private var config: BuilderConfig { model.config ?? BuilderConfig() }

    // MARK: Moving between the steps

    private func go(_ target: SetupStep) {
        problem = nil
        if model.banner?.kind == .error { model.banner = nil }
        withAnimation(.snappy(duration: 0.28)) {
            step = target
            if target.rawValue > reached.rawValue { reached = target }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if step != .done {
                Button(config.setupDone ? tr("common.close", "Close") : tr("setupAssistant.later", "Later")) { model.showSetup = false }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let previous = step.previous {
                Button(tr("setupAssistant.back", "Back")) { go(previous) }
                    .controlSize(.large)
            }
            Button(primaryTitle) {
                if let next = step.next { go(next) } else { model.finishSetup() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(typesAddress ? nil : .defaultAction)
            .disabled(step == .games && gamesProblem != nil)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    /// The page has the NAS's address field: Return connects the share
    /// typed, rather than going on.
    private var typesAddress: Bool {
        switch step {
        case .sources: return place(.sources, path: config.sources).wrappedValue == .nas
        case .games: return place(.games, path: config.games).wrappedValue == .nas
        default: return false
        }
    }

    private var primaryTitle: String {
        switch step {
        case .welcome: return tr("setupAssistant.start", "Start")
        case .done: return tr("setupAssistant.done", "Done")
        case .sources where config.sources.isEmpty, .games where config.games.isEmpty, .keys where config.keys.isEmpty:
            return tr("setupAssistant.skip", "Skip")
        default: return tr("setupAssistant.continue", "Continue")
        }
    }

    /// How each step shows on the left.
    private func railMark(_ item: SetupStep) -> StepRail.Mark {
        if item == step { return .current }
        if item.rawValue > reached.rawValue { return .ahead }
        switch item {
        case .tools: return setup.ready ? .done : .missing
        case .sources: return config.sources.isEmpty ? .missing : .done
        case .games: return config.games.isEmpty ? .missing : .done
        default: return .done
        }
    }

    // MARK: The pages

    /// The step's page, down to its end. The tools' list scrolls by itself.
    @ViewBuilder private var wholePage: some View {
        if height < Self.size.height, step != .tools {
            ScrollView {
                page.frame(maxWidth: .infinity, alignment: .topLeading)
            }
        } else {
            page
        }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .welcome: welcome
        case .tools: tools
        case .sources: sources
        case .games: games
        case .keys: keys
        case .builds: builds
        case .iphone: iphone
        case .done: done
        }
    }

    private var welcome: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            AppIconView()
                .frame(width: 112, height: 112)
                .shadow(color: Theme.indigo.opacity(0.25), radius: 16, y: 6)
            Text(tr("setupAssistant.welcomeToCartouche", "Welcome to Cartouche"))
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
            Text(tr("setupAssistant.itBuildsYourGamesFor", "It builds your games for Cartouche on the iPhone, from your own files, and builds them again each time nxnative makes them better."))
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 13) {
                Feature(symbol: "sparkles", text: tr("setupAssistant.followsEachOfYourGames", "Follows each of your games, and says when nxnative improved one."))
                Feature(symbol: "externaldrive.connected.to.line.below", text: tr("setupAssistant.yourGamesOnThisMac", "Your games on this Mac or on your NAS, without filling the disk."))
                Feature(symbol: "iphone.radiowaves.left.and.right", text: tr("setupAssistant.cartoucheInstallsThemFromThis", "Cartouche installs them from this Mac, over your Wi-Fi."))
            }
            .padding(.top, 4)
            Spacer(minLength: 0)
            Text(tr("setupAssistant.fewShortStepsAndNothing", "A few short steps, and nothing is chosen for you: each folder starts empty."))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var tools: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                StepHeader(step: .tools, title: tr("setupAssistant.thisMacsTools", "This Mac’s tools"),
                           text: tr("setupAssistant.whatNxnativeBuildsWithInstalled", "What nxnative builds with, installed for you. macOS may ask for your password, and Xcode comes from the App Store: the next steps can be done while it downloads."))
                SetupButtons()
                    .padding(.top, 4)
            }
            ScrollView {
                SetupList()
                    .padding(.bottom, 4)
            }
        }
        .task { await setup.refresh() }
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(step: .sources, title: tr("setupAssistant.whereAreYourDumps", "Where are your dumps?"),
                       text: tr("setupAssistant.folderYourGamesAreIn", "The folder your games are in: packages (.nsp, .xci, .nsz, .xcz), .nup files, dumps or zipped dumps, loose or in folders. Cartouche only reads it."))
            PlaceChoice(place: place(.sources, path: config.sources),
                        mac: tr("setupAssistant.folderOfThisMacOr", "A folder of this Mac, or of a disk plugged into it."),
                        nas: tr("setupAssistant.sharedFolderOnYourNetwork", "A shared folder on your network, connected again by itself."))
            if place(.sources, path: config.sources).wrappedValue == .nas {
                ShareConnect { share in chooseFolder(.sources, from: share) }
            }
            ChosenFolder(title: tr("setupAssistant.dumpsFolder", "Dumps folder"), path: config.sources, detail: sourcesDetail) {
                chooseFolder(.sources, from: nil)
            }
            NamingHelpButton(title: NamingHelpButton.dumps, onDumps: true, link: true)
        }
    }

    private var sourcesDetail: String? {
        guard !config.sources.isEmpty, let count = sourcesCount else { return nil }
        switch count {
        case 0 where sourcesBuilt:
            return tr("setupAssistant.noDumpInItBut", "No dump in it, but games nxnative built: their IPAs, with the romfs.img of those built without their game files, go in your games folder, the next step.")
        case 0: return tr("setupAssistant.noGameInItFor", "No game in it for now.")
        case 1: return tr("setupAssistant.1GameFound", "1 game found")
        default: return trf("setupAssistant.gamesFound", "%@ games found", "\(count)")
        }
    }

    private var games: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(step: .games, title: tr("setupAssistant.whereDoYourGamesGo", "Where do your games go?"),
                       text: tr("setupAssistant.folderWhereCartouchePutsEach", "The folder where Cartouche puts each game’s IPA, and that Cartouche reads on the iPhone too."))
            PlaceChoice(place: place(.games, path: config.games),
                        mac: tr("setupAssistant.cartoucheInstallsThemFromThis2", "Cartouche installs them from this Mac, over the Wi-Fi."),
                        nas: tr("setupAssistant.cartoucheReadsThemOnThe", "Cartouche reads them on the NAS, even while this Mac sleeps."))
            if place(.games, path: config.games).wrappedValue == .nas {
                ShareConnect { share in chooseFolder(.games, from: share) }
            } else if config.games.isEmpty {
                Button {
                    createGamesFolder()
                } label: {
                    Label(trf("setupAssistant.createInYourHomeFolder", "Create “%@” in your home folder", "\(SetupAssistant.gamesFolderName)"),
                          systemImage: "folder.badge.plus")
                }
                .controlSize(.large)
            }
            ChosenFolder(title: tr("common.gamesFolder2", "Games folder"), path: config.games, detail: nil) {
                chooseFolder(.games, from: nil)
            }
            NamingHelpButton(title: NamingHelpButton.games, link: true)
            if let text = gamesProblem ?? problem?.message {
                Label(text, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                if gamesProblem == nil, let problem {
                    ReportButton { problem }
                        .controlSize(.small)
                }
            }
        }
    }

    /// The games folder's name the assistant offers in the home folder.
    static var gamesFolderName: String { tr("setupAssistant.cartoucheGames", "Cartouche Games") }

    /// What keeps the games folder chosen from working, as the engine says
    /// it (config.py, problems).
    private var gamesProblem: String? {
        let sources = config.sources, games = config.games
        guard !sources.isEmpty, !games.isEmpty else { return nil }
        let a = URL(fileURLWithPath: sources).standardizedFileURL.path
        let b = URL(fileURLWithPath: games).standardizedFileURL.path
        if a == b {
            return tr("setupAssistant.chooseAFolderOtherThan", "Choose a folder other than the dumps’ one.")
        }
        if b.hasPrefix(a.hasSuffix("/") ? a : a + "/") {
            return tr("setupAssistant.gamesFolderCannotBeInside", "The games folder cannot be inside the dumps folder.")
        }
        return nil
    }

    private var keys: some View {
        let chosen = !config.keys.isEmpty
        let present = model.library?.folders?.keys?.present ?? chosen
        return VStack(alignment: .leading, spacing: 18) {
            StepHeader(step: .keys, title: tr("setupAssistant.yourConsolesKeys", "Your console’s keys"),
                       text: tr("setupAssistant.prodKeysForGamesGiven", "prod.keys, for games given as packages (.nsp, .xci, .nsz, .xcz). A dump or a .nup needs none."))
            Card(padding: 14) {
                HStack(spacing: 12) {
                    Image(systemName: chosen && present ? "checkmark.seal.fill" : "key.fill")
                        .font(.title2)
                        .foregroundStyle(chosen && present ? Color.green : Color.secondary)
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("prod.keys")
                            .font(.callout.weight(.semibold))
                        Text(chosen ? (present ? tr("common.chosen", "Chosen") : tr("setupAssistant.notFoundWhereItWas", "Not found where it was chosen"))
                                    : tr("common.notChosen", "Not chosen"))
                            .font(.callout)
                            .foregroundStyle(chosen && !present ? Color.orange : Color.secondary)
                    }
                    Spacer(minLength: 8)
                    Button(chosen ? tr("common.change", "Change…") : tr("setupAssistant.chooseTheFile", "Choose the file…")) { model.chooseKeys() }
                        .controlSize(.large)
                }
            }
            Label(tr("setupAssistant.theyStayOnThisMac", "They stay on this Mac: Cartouche hands them to nxnative for your builds and sends them nowhere."),
                  systemImage: "lock.fill")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var builds: some View {
        VStack(alignment: .leading, spacing: 18) {
            StepHeader(step: .builds, title: tr("common.buildAtNight", "Build at night"),
                       text: tr("setupAssistant.cartoucheFollowsEveryGameOf", "Cartouche follows every game of your dumps folder and says when nxnative improves one. It can also build them at night, while you sleep."))
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    SwitchRow(title: tr("setupAssistant.buildWhatIsDueEvery", "Build what is due every night"), symbol: "moon.stars",
                              isOn: setting(model, \.schedule, false))
                    DatePicker(tr("common.at", "At"), selection: Binding(get: { nightly }, set: { date in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                        model.update {
                            $0.scheduleHour = parts.hour ?? 3
                            $0.scheduleMinute = parts.minute ?? 30
                        }
                    }), displayedComponents: .hourAndMinute)
                    .disabled(!config.schedule)
                    Text(tr("setupAssistant.macStaysAwakeWhileIt", "The Mac stays awake while it builds; asleep at that time, it builds when it wakes."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Card(padding: 16) {
                SwitchRow(title: tr("setupAssistant.tellMeWhenABuild", "Tell me when a build ends or nxnative improves a game"),
                          symbol: "bell.badge", isOn: setting(model, \.notifications, true))
            }
        }
    }

    private var nightly: Date {
        Calendar.current.date(bySettingHour: config.scheduleHour, minute: config.scheduleMinute, second: 0, of: Date()) ?? Date()
    }

    private var iphone: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(step: .iphone, title: tr("setupAssistant.cartoucheOnTheIphone", "Cartouche on the iPhone"),
                       text: tr("setupAssistant.thisMacCanBeOne", "This Mac can be one of Cartouche’s storage places: the iPhone installs your games from it and keeps your saves on it, encrypted on the way."))
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    SwitchRow(title: tr("common.shareWithCartoucheOnThe", "Share with Cartouche on the iPhone"), symbol: "iphone.radiowaves.left.and.right",
                              isOn: Binding(get: { bridge.enabled }, set: { bridge.setEnabled($0) }))
                    if bridge.enabled {
                        Divider()
                        HowTo(number: 1, text: tr("setupAssistant.onTheIphoneInCartouche", "On the iPhone, in Cartouche: System › Storage › Add your Mac."))
                        HowTo(number: 2, text: trf("setupAssistant.chooseUnderMacsNearby", "Choose “%@” under Macs nearby.", "\(bridge.name)"))
                        HowTo(number: 3, text: tr("setupAssistant.bothScreensShowSixDigits", "Both screens show six digits: when they match, click Allow here."))
                    }
                }
            }
            // Until an iPhone is paired, the games are built from nxnative,
            // which such an iPhone refuses (BuildFor, decision 268).
            if bridge.devices.isEmpty {
                Label(tr("setupAssistant.olderIphonePairItBefore", "An iPhone 15, 15 Plus or older needs games built for it. Pair it before you build one: Cartouche then does it by itself."),
                      systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    SwitchRow(title: tr("setupAssistant.openCartoucheAtLogin", "Open Cartouche at login"), symbol: "power",
                              isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
                    Text(tr("setupAssistant.iphoneFindsThisMacWhile", "The iPhone finds this Mac while the app is open, in the menu bar too."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if FolderPlace.of(config.games) == .nas, !config.games.isEmpty {
                Label(tr("setupAssistant.yourGamesFolderIsOn", "Your games folder is on a NAS: Cartouche can also read it there (System › Storage), even while this Mac sleeps."),
                      systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var done: some View {
        let complete = setup.ready && !config.sources.isEmpty && !config.games.isEmpty
        return VStack(alignment: .leading, spacing: 16) {
            StepHeader(step: .done, title: complete ? tr("setupAssistant.allSet", "All set") : tr("setupAssistant.almostThere", "Almost there"),
                       text: complete
                           ? tr("setupAssistant.yourGamesShowInThe", "Your games show in the library. Build one now, or let the night do it.")
                           : tr("setupAssistant.whatIsMissingCanBe", "What is missing can be finished later, from the library or here."))
            Card(padding: 6) {
                VStack(spacing: 0) {
                    SummaryRow(step: .tools, value: toolsSummary, ok: setup.ready) { go(.tools) }
                    Divider().padding(.leading, 48)
                    SummaryRow(step: .sources, value: folderSummary(config.sources), ok: !config.sources.isEmpty) { go(.sources) }
                    Divider().padding(.leading, 48)
                    SummaryRow(step: .games, value: folderSummary(config.games), ok: !config.games.isEmpty) { go(.games) }
                    Divider().padding(.leading, 48)
                    SummaryRow(step: .keys, value: config.keys.isEmpty ? tr("common.notChosen", "Not chosen") : tr("common.chosen", "Chosen"), ok: true) { go(.keys) }
                    Divider().padding(.leading, 48)
                    SummaryRow(step: .builds, value: config.schedule
                        ? trf("setupAssistant.everyNightAt", "Every night at %@", "\(clock)")
                        : tr("setupAssistant.onlyWhenYouAsk", "Only when you ask"), ok: true) { go(.builds) }
                    Divider().padding(.leading, 48)
                    SummaryRow(step: .iphone, value: bridge.enabled ? tr("setupAssistant.sharedWithCartouche", "Shared with Cartouche") : tr("setupAssistant.notShared", "Not shared"),
                               ok: true) { go(.iphone) }
                }
            }
        }
    }

    private var toolsSummary: String {
        if setup.ready { return tr("setupAssistant.ready2", "Ready") }
        if setup.running { return tr("setupAssistant.installing", "Installing…") }
        let missing = setup.missingCount
        return missing == 1 ? tr("setupAssistant.1ToInstall", "1 to install") : trf("setupAssistant.toInstall", "%@ to install", "\(missing)")
    }

    private func folderSummary(_ path: String) -> String {
        path.isEmpty ? tr("setupAssistant.toChoose", "To choose") : (path as NSString).abbreviatingWithTildeInPath
    }

    private var clock: String {
        String(format: "%02d:%02d", config.scheduleHour, config.scheduleMinute)
    }

    // MARK: Folders

    /// Where the folder of STEP is chosen to be: as the player said, or
    /// where it is.
    private func place(_ step: SetupStep, path: String) -> Binding<FolderPlace> {
        Binding(get: { places[step] ?? FolderPlace.of(path) },
                set: { places[step] = $0 })
    }

    /// The Finder's panel for the folder of STEP, at SHARE when given.
    private func chooseFolder(_ step: SetupStep, from share: URL?) {
        problem = nil
        let current = step == .sources ? config.sources : config.games
        let start = share ?? (current.isEmpty ? nil : URL(fileURLWithPath: current))
        let title = step == .sources ? tr("setupAssistant.folderYourDumpsAreIn", "The folder your dumps are in")
                                     : tr("setupAssistant.whereYourGamesGo", "Where your games go")
        guard let url = FolderPicker.choose(title: title, directory: start) else { return }
        model.update {
            if step == .sources { $0.sources = url.path } else { $0.games = url.path }
        }
    }

    private func createGamesFolder() {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(SetupAssistant.gamesFolderName, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            model.update { $0.games = url.path }
        } catch {
            problem = BuilderProblem(error, message: error.localizedDescription, step: "setup")
        }
    }

    private func countSources() async {
        sourcesCount = nil
        sourcesBuilt = false
        let path = config.sources
        guard !path.isEmpty else { return }
        if model.sample {
            sourcesCount = model.library?.games.filter { $0.source != nil }.count
        } else {
            let count = await SetupFiles.countGames(at: path)
            if count == 0 { sourcesBuilt = await SetupFiles.holdsBuilt(at: path) }
            sourcesCount = count
        }
    }
}

// MARK: The parts of the assistant

/// The steps, on the left: each with its number, a tick once done, and a
/// mark when a step a build needs was left without its choice.
struct StepRail: View {
    enum Mark { case current, done, missing, ahead }

    let step: SetupStep
    let reached: SetupStep
    let mark: (SetupStep) -> Mark
    let go: (SetupStep) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                AppIconView()
                    .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(AppName.name)
                        .font(.headline)
                    Text(tr("setupAssistant.setup", "Setup"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 20)
            ForEach(SetupStep.allCases) { item in
                Button {
                    go(item)
                } label: {
                    row(item, mark(item))
                }
                .buttonStyle(.plain)
                .disabled(item.rawValue > reached.rawValue)
            }
            Spacer(minLength: 0)
            Text(tr("setupAssistant.everythingHereCanBeChanged", "Everything here can be changed later in the settings."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            LinearGradient(colors: [Theme.indigo.opacity(0.11), Theme.pink.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
    }

    private func row(_ item: SetupStep, _ state: Mark) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(fill(state))
                    .frame(width: 22, height: 22)
                switch state {
                case .done:
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.white)
                case .missing:
                    Image(systemName: "exclamationmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.white)
                case .current:
                    Text(verbatim: "\(item.rawValue + 1)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.white)
                case .ahead:
                    Text(verbatim: "\(item.rawValue + 1)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                }
            }
            Text(item.title)
                .font(.callout.weight(state == .current ? .semibold : .regular))
                .foregroundStyle(state == .ahead ? Color.secondary : Color.primary)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(state == .current ? Theme.indigo.opacity(0.16) : Color.clear)
        )
        .contentShape(Rectangle())
    }

    private func fill(_ state: Mark) -> Color {
        switch state {
        case .current: return Theme.indigo
        case .done: return Color.green
        case .missing: return Color.orange
        case .ahead: return Color.secondary.opacity(0.18)
        }
    }
}

/// A step's symbol, title and what it is about.
struct StepHeader: View {
    let step: SetupStep
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: step.symbol)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.gradient))
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.title.weight(.bold))
                Text(text)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

/// On this Mac, or on a NAS: two cards, one chosen.
struct PlaceChoice: View {
    @Binding var place: FolderPlace
    let mac: String
    let nas: String

    var body: some View {
        HStack(spacing: 12) {
            card(.mac, symbol: "laptopcomputer", title: tr("common.onThisMac", "On this Mac"), text: mac)
            card(.nas, symbol: "server.rack", title: tr("setupAssistant.onANas", "On a NAS"), text: nas)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card(_ value: FolderPlace, symbol: String, title: String, text: String) -> some View {
        let chosen = place == value
        return Button {
            withAnimation(.snappy) { place = value }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(chosen ? Theme.indigo : Color.secondary)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                    Text(text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(chosen ? Theme.indigo : Color.secondary.opacity(0.5))
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(chosen ? Theme.indigo : Color.primary.opacity(0.1), lineWidth: chosen ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// A folder chosen, or not yet, and the button that opens the Finder's panel.
struct ChosenFolder: View {
    let title: String
    let path: String
    let detail: String?
    let choose: () -> Void

    var body: some View {
        Card(padding: 14) {
            HStack(spacing: 12) {
                Image(systemName: path.isEmpty ? "folder.badge.questionmark" : "folder.fill")
                    .font(.title2)
                    .foregroundStyle(path.isEmpty ? Color.secondary : Theme.indigo)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.callout.weight(.semibold))
                    Text(path.isEmpty ? tr("common.notChosenYet", "Not chosen yet") : (path as NSString).abbreviatingWithTildeInPath)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let detail {
                        Text(detail)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.indigo)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Button(path.isEmpty ? tr("common.choose", "Choose…") : tr("common.change", "Change…"), action: choose)
                    .controlSize(.large)
            }
        }
    }
}

/// A NAS's share: its address to connect it, and the shares connected now,
/// to choose a folder in.
struct ShareConnect: View {
    @EnvironmentObject private var model: AppModel
    let choose: (URL) -> Void
    @State private var address = ""
    @State private var shares: [NetworkShare] = []
    @State private var refused = false

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("setupAssistant.connectYourNassShareMacos", "Connect your NAS’s share: macOS asks for its password once and keeps it in the keychain, and Cartouche connects it again by itself, at night too."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    TextField(tr("setupAssistant.address", "Address"), text: $address, prompt: Text(verbatim: "smb://nas.local/" + tr("common.games", "Games")))
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(connect)
                    Button(tr("setupAssistant.connect", "Connect"), action: connect)
                        .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if refused {
                    Text(tr("setupAssistant.addressSuchAsSmbNas", "An address such as smb://nas.local/Games."))
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if !shares.isEmpty {
                    Text(tr("setupAssistant.connectedNowChooseTheFolder", "Connected now: choose the folder in one"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(shares) { share in
                        Button {
                            choose(share.url)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "server.rack")
                                    .foregroundStyle(Theme.indigo)
                                Text(share.name)
                                    .font(.callout.weight(.medium))
                                if !share.address.isEmpty {
                                    Text(share.address)
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 10)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.05)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .onAppear(perform: refresh)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in refresh() }
    }

    private func refresh() {
        shares = model.sample ? NetworkShare.samples : NetworkShare.mounted()
    }

    /// Asks macOS to connect the share typed: the Finder asks for its
    /// password, and the share shows above once it is mounted.
    private func connect() {
        guard let url = NetworkShare.address(address) else {
            refused = true
            return
        }
        refused = false
        NSWorkspace.shared.open(url)
    }
}

/// A share of the network mounted now: a NAS's, as the Finder shows it.
struct NetworkShare: Identifiable, Hashable {
    /// Where it is mounted.
    let url: URL
    let name: String
    /// Its address, without the user's name.
    let address: String

    var id: URL { url }

    /// The gallery's NAS.
    static let samples = [NetworkShare(url: URL(fileURLWithPath: "/Volumes/Jeux", isDirectory: true), name: "Jeux", address: "smb://nas.local/Jeux")]

    static func mounted() -> [NetworkShare] {
        let keys: [URLResourceKey] = [.volumeIsLocalKey, .volumeNameKey, .volumeURLForRemountingKey]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return volumes.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.volumeIsLocal == false else { return nil }
            var address = ""
            if let remount = values.volumeURLForRemounting, var parts = URLComponents(url: remount, resolvingAgainstBaseURL: false) {
                parts.user = nil
                parts.password = nil
                address = parts.string ?? ""
            }
            return NetworkShare(url: url, name: values.volumeName ?? url.lastPathComponent, address: address)
        }
    }

    /// The address TYPED as the Finder connects it: smb:// when it says no
    /// scheme; nil when it is not a share's.
    static func address(_ typed: String) -> URL? {
        var text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") { text = "smb://" + text }
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(), ["smb", "afp", "nfs", "cifs"].contains(scheme),
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}

/// A setting turned on or off: its symbol and title, its switch at the
/// end of the row.
struct SwitchRow: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

/// A numbered line of a how-to.
struct HowTo: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: "\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Theme.indigo))
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A line of the last step: what a step chose, and a button back to it.
struct SummaryRow: View {
    let step: SetupStep
    let value: String
    let ok: Bool
    let change: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: step.symbol)
                .font(.callout)
                .foregroundStyle(ok ? Theme.indigo : Color.orange)
                .frame(width: 26)
            Text(step.title)
                .font(.callout.weight(.semibold))
            Spacer(minLength: 12)
            Text(value)
                .font(.callout)
                .foregroundStyle(ok ? Color.secondary : Color.orange)
                .lineLimit(1)
                .truncationMode(.middle)
            Button(tr("setupAssistant.change", "Change"), action: change)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

struct Feature: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Theme.gradient)
                .frame(width: 32)
            Text(text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The app's icon, as the Finder shows it.
struct AppIconView: View {
    var body: some View {
        Image(nsImage: NSApp.applicationIconImage ?? NSImage())
            .resizable()
            .aspectRatio(contentMode: .fit)
    }
}
