//
//  SettingsView.swift
//  Cartouche Builder
//
//  Every setting, without a Terminal: the folders, what is built and when,
//  what is kept on the disk, the bridge, the updates and the measures, and
//  the app's own (language, menu bar, opening at login).
//

import AppKit
import BuilderKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    var body: some View {
        TabView {
            ForEach(SettingsTab.allCases) { tab in
                tab.content
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
            }
        }
        .frame(width: SettingsTab.size.width, height: Heights.settings)
    }
}

/// The settings' tabs, in order: the Settings scene's toolbar, and the
/// gallery's picture of it (Gallery.swift).
enum SettingsTab: CaseIterable, Identifiable {
    case general, folders, builds, storage, advanced

    static let size = CGSize(width: 600, height: 520)

    var id: Self { self }

    var title: String {
        switch self {
        case .general: return tr("settings.general", "General")
        case .folders: return tr("settings.folders", "Folders")
        case .builds: return tr("common.builds", "Builds")
        case .storage: return tr("common.storage", "Storage")
        case .advanced: return tr("settings.advanced", "Advanced")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .folders: return "folder"
        case .builds: return "hammer"
        case .storage: return "internaldrive"
        case .advanced: return "slider.horizontal.3"
        }
    }

    @MainActor @ViewBuilder
    var content: some View {
        switch self {
        case .general: GeneralSettings()
        case .folders: FolderSettings()
        case .builds: BuildSettings()
        case .storage: StorageSettings()
        case .advanced: AdvancedSettings()
        }
    }
}

/// A setting of the engine, as a binding that saves it.
@MainActor
func setting<Value>(_ model: AppModel, _ key: WritableKeyPath<BuilderConfig, Value>, _ fallback: Value) -> Binding<Value> {
    Binding(get: { model.config?[keyPath: key] ?? fallback },
            set: { value in model.update { $0[keyPath: key] = value } })
}

struct GeneralSettings: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var updater: Updater
    @EnvironmentObject private var telemetry: BuilderTelemetry
    @AppStorage(AppSettings.menuBarKey) private var menuBar = true
    @State private var askErase = false
    @State private var erased: Bool?

    var body: some View {
        Form {
            Section {
                Picker(tr("settings.language", "Language"), selection: setting(model, \.language, "")) {
                    Text(tr("settings.macs", "The Mac’s")).tag("")
                    Text("Français").tag("fr")
                    Text("English").tag("en")
                    Text("Español").tag("es")
                    Text("Deutsch").tag("de")
                }
                Toggle(tr("settings.notificationsWhenABuildEnds", "Notifications when a build ends or nxnative improves a game"),
                       isOn: setting(model, \.notifications, true))
                Toggle(tr("settings.iconInTheMenuBar", "Icon in the menu bar"), isOn: $menuBar)
                Toggle(tr("settings.openAtLogin", "Open at login"), isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
            }
            Section(tr("settings.updates", "Updates")) {
                Toggle(tr("settings.installUpdatesByItself", "Install updates by itself"), isOn: Binding(get: { updater.automatic }, set: { updater.automatic = $0 }))
                LabeledContent(tr("common.version", "Version")) {
                    HStack {
                        Text(updater.current)
                        UpdateStateText()
                    }
                }
                HStack {
                    Button(tr("settings.checkForAnUpdate", "Check for an update")) {
                        Task { await updater.check(force: true) }
                    }
                    .disabled(updater.busy || !updater.enabled)
                    Spacer()
                    UpdateActions()
                }
            }
            Section {
                Toggle(tr("settings.sendUsageMeasures", "Send usage measures"), isOn: Binding(get: { telemetry.isOn }, set: { telemetry.setOn($0) }))
                Text(tr("settings.buildsTheirTimesAndFailures", "Builds, their times and failures, this Mac’s model and tools: never a file name, a path, a game’s content or your Apple account."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Link(tr("settings.whatIsSent", "What is sent"), destination: BuilderTelemetry.privacy)
                    Spacer()
                    if let erased {
                        Text(erased ? tr("settings.erased", "Erased.") : tr("settings.serverDidNotAnswerTry", "The server did not answer: try again later."))
                            .foregroundStyle(.secondary)
                    }
                    Button(tr("settings.eraseWhatThisMacSent", "Erase what this Mac sent…")) { askErase = true }
                        .disabled(telemetry.isErasing)
                }
                .font(.caption)
            } header: {
                Text(tr("settings.measures", "Measures"))
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(tr("settings.eraseWhatThisMacSent2", "Erase what this Mac sent?"), isPresented: $askErase) {
            Button(tr("settings.erase", "Erase"), role: .destructive) {
                Task { erased = await telemetry.erase() }
            }
        } message: {
            Text(tr("settings.serverDeletesEveryReportOf", "The server deletes every report of this Mac; the app then takes a new number."))
        }
    }
}

/// What can be done with the update found: download it, or restart for it.
struct UpdateActions: View {
    @EnvironmentObject private var updater: Updater

    var body: some View {
        switch updater.state {
        case let .available(release):
            Link(tr("settings.whatsNew", "What’s new"), destination: release.page)
            Button(trf("settings.download", "Download %@", "\(release.version)")) {
                Task { await updater.download(release) }
            }
            .buttonStyle(.borderedProminent)
        case let .ready(release):
            Link(tr("settings.whatsNew", "What’s new"), destination: release.page)
            Button(tr("settings.restartToUpdate", "Restart to update")) {
                Task { await updater.install(relaunch: true) }
            }
            .buttonStyle(.borderedProminent)
        default:
            EmptyView()
        }
    }
}

struct UpdateStateText: View {
    @EnvironmentObject private var updater: Updater

    var body: some View {
        switch updater.state {
        case .idle:
            EmptyView()
        case .upToDate:
            Text(tr("settings.upToDate", "up to date"))
                .foregroundStyle(.secondary)
        case .checking:
            ProgressView().controlSize(.small)
        case let .available(release):
            Text(trf("settings.available", "%@ available", "\(release.version)"))
                .foregroundStyle(Theme.indigo)
        case let .downloading(release):
            Text(trf("settings.downloading", "downloading %@…", "\(release.version)"))
                .foregroundStyle(.secondary)
        case let .ready(release):
            Text(trf("settings.readyItInstallsWhenThe", "%@ ready: it installs when the app quits", "\(release.version)"))
                .foregroundStyle(Theme.indigo)
        case .installing:
            Text(tr("common.installing", "installing…"))
                .foregroundStyle(.secondary)
        case let .failed(text):
            Text(text)
                .foregroundStyle(.orange)
                .lineLimit(2)
            if let problem = updater.problem {
                ReportButton { problem }
                    .controlSize(.small)
            }
        }
    }
}

struct FolderSettings: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                FolderField(title: tr("settings.gameSources", "Game sources"),
                            help: tr("settings.yourGamesPackagesNupFiles", "Your games: packages, .nup files, dumps or zipped dumps, loose or in folders."),
                            path: model.config?.sources ?? "") { path in model.update { $0.sources = path } }
                FolderField(title: tr("common.gamesFolder2", "Games folder"),
                            help: tr("settings.whereTheIpasGoThe", "Where the IPAs go: the folder Cartouche reads, on this Mac or on your NAS."),
                            path: model.config?.games ?? "") { path in model.update { $0.games = path } }
                KeysField()
                NamingField()
            } header: {
                Text(tr("settings.yourGames", "Your games"))
            } footer: {
                Text(tr("settings.folderOnYourNasWorks", "A folder on your NAS works: connect its share in the Finder once; Cartouche connects it again by itself."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(tr("common.builds", "Builds")) {
                FolderField(title: tr("common.buildFolders", "Build folders"),
                            help: tr("settings.whereGamesAreBuiltEmpty", "Where games are built; empty for Cartouche’s own folder. On a NAS, it keeps their build folders between two builds: the games are built on this Mac."),
                            path: model.config?.workspace ?? "", clearable: true) { path in model.update { $0.workspace = path } }
            }
        }
        .formStyle(.grouped)
    }
}

struct FolderField: View {
    let title: String
    let help: String
    let path: String
    var clearable = false
    /// What an empty PATH stands for, when it stands for a folder.
    var placeholder: String?
    let choose: (String) -> Void

    var body: some View {
        LabeledContent {
            HStack {
                Text(path.isEmpty ? placeholder ?? tr("common.notChosen", "Not chosen") : (path as NSString).abbreviatingWithTildeInPath)
                    .foregroundStyle(path.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 260, alignment: .trailing)
                if clearable && !path.isEmpty {
                    Button {
                        choose("")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(tr("settings.forgetThisFolder", "Forget this folder"))
                }
                Button(tr("common.choose", "Choose…")) {
                    if let url = FolderPicker.choose(title: title, directory: path.isEmpty ? nil : URL(fileURLWithPath: path)) {
                        choose(url.path)
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(help)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// How to name what the folders hold, the dumps, the games' IPAs and their
/// saves: the help Cartouche shows under its Storage page (NamingHelp.swift).
struct NamingField: View {
    var body: some View {
        LabeledContent {
            NamingHelpButton(title: tr("settings.show", "Show…"))
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(NamingHelp.title)
                Text(tr("settings.whatCartoucheFindsInEach", "What Cartouche finds in each folder, on this Mac and on the iPhone, with examples."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// prod.keys: whether it is chosen, never where it is.
struct KeysField: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let chosen = !(model.config?.keys ?? "").isEmpty
        let present = model.library?.folders?.keys?.present ?? chosen
        LabeledContent {
            HStack {
                Label(chosen ? (present ? tr("common.chosen", "Chosen") : tr("settings.notFound", "Not found")) : tr("common.notChosen", "Not chosen"),
                      systemImage: chosen && present ? "checkmark.seal.fill" : "key")
                    .foregroundStyle(chosen && present ? Color.green : Color.secondary)
                Button(tr("common.choose", "Choose…")) { model.chooseKeys() }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("prod.keys")
                Text(tr("settings.yourConsolesKeysForGames", "Your console’s keys, for games given as packages. They stay on this Mac."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct BuildSettings: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            platforms
            Section {
                Picker(tr("settings.whenNxnativesSharedCodeChanges", "When nxnative’s shared code changes"), selection: setting(model, \.enginePolicy, "weekly")) {
                    Text(tr("settings.rebuildAtMostEveryFew", "Rebuild, at most every few days")).tag("weekly")
                    Text(tr("settings.rebuildEachTime", "Rebuild each time")).tag("always")
                    Text(tr("settings.doNotRebuild", "Do not rebuild")).tag("never")
                }
                if model.config?.enginePolicy == "weekly" {
                    Stepper(value: setting(model, \.refreshDays, 7), in: 1...60) {
                        let days = model.config?.refreshDays ?? 7
                        Text(days == 1 ? tr("settings.atMostEveryDays.one", "At most once a day")
                             : trf("settings.atMostEveryDays", "At most every %@ days", "\(days)"))
                    }
                }
            } header: {
                Text(tr("settings.rebuilds", "Rebuilds"))
            } footer: {
                Text(tr("settings.changeToAGamesOwn", "A change to a game’s own profile, or a fix that names it, always rebuilds it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(tr("common.atNight", "At night")) {
                Toggle(tr("settings.buildWhatIsDueEvery", "Build what is due every night"), isOn: setting(model, \.schedule, false))
                DatePicker(tr("common.at", "At"), selection: Binding(get: { nightlyDate }, set: { date in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    model.update {
                        $0.scheduleHour = parts.hour ?? 3
                        $0.scheduleMinute = parts.minute ?? 30
                    }
                }), displayedComponents: .hourAndMinute)
                .disabled(!(model.config?.schedule ?? false))
            }
            Section {
                Picker(tr("settings.gamesBuiltAtOnce", "Games built at once"), selection: setting(model, \.jobs, 1)) {
                    ForEach(1...4, id: \.self) { Text("\($0)").tag($0) }
                }
                Picker(tr("settings.languageOfTheGames", "Language of the games"), selection: setting(model, \.gameLanguage, "")) {
                    ForEach(GameLanguages.all, id: \.code) { language in
                        Text(language.name).tag(language.code)
                    }
                }
                Toggle(tr("settings.alsoBuildGamesNxnativeHas", "Also build games nxnative has no profile for (they may not start)"),
                       isOn: setting(model, \.unprofiled, false))
            } header: {
                Text(tr("common.games", "Games"))
            } footer: {
                Text(tr("settings.cartoucheStartsEachGameIn", "Cartouche starts each game in the language of the iPhone or of this Mac when the game has it; this one otherwise."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// Each game built for the iPhone and for this Mac, unless one of the
    /// two is turned off, for every game here or for one on its sheet; one
    /// of the two stays on.
    private var platforms: some View {
        let ios = model.config?.ios ?? true
        let mac = model.config?.mac ?? true
        let defaultFolder = ((model.info?.defaultMacApps ?? "~/Applications") as NSString).abbreviatingWithTildeInPath
        return Section {
            Toggle(isOn: setting(model, \.ios, true)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("iPhone")
                    Text(tr("settings.eachGamesIpaInThe", "Each game’s IPA, in the games folder, for Cartouche."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(ios && !mac)
            if ios {
                BuildForPicker()
            }
            Toggle(isOn: setting(model, \.mac, true)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("common.thisMac", "This Mac"))
                    Text(tr("settings.eachGamesAppBesideIts", "Each game’s app, beside its IPA, to play it on this Mac."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(mac && !ios)
            if mac {
                FolderField(title: tr("settings.installedFromANasIn", "Installed from a NAS in"),
                            help: tr("settings.gamesFolderOnANas", "A games folder on a NAS keeps each game’s app in one file: it is installed here when you play the game. Empty for the Applications folder of your session, where Launchpad finds them."),
                            path: model.config?.macApps ?? "", clearable: true, placeholder: defaultFolder) { path in model.update { $0.macApps = path } }
            }
        } header: {
            Text(tr("settings.builtFor", "Built for"))
        } footer: {
            Text(tr("settings.gamesSheetTurnsOneOf", "A game’s sheet turns one of the two off for that game alone. One of the two stays on."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var nightlyDate: Date {
        let config = model.config
        return Calendar.current.date(bySettingHour: config?.scheduleHour ?? 3, minute: config?.scheduleMinute ?? 30, second: 0, of: Date()) ?? Date()
    }
}

/// The languages nxnative's -l takes (its nacp.py's codes).
enum GameLanguages {
    struct Language {
        let code: String
        let name: String
    }

    static var all: [Language] {
        [
            Language(code: "", name: tr("settings.nxnativesEnglish", "nxnative’s (English)")),
            Language(code: "fr", name: "Français"),
            Language(code: "fr-CA", name: "Français (Canada)"),
            Language(code: "en-US", name: "English (US)"),
            Language(code: "en-GB", name: "English (UK)"),
            Language(code: "de", name: "Deutsch"),
            Language(code: "it", name: "Italiano"),
            Language(code: "es", name: "Español"),
            Language(code: "es-419", name: "Español (Latinoamérica)"),
            Language(code: "nl", name: "Nederlands"),
            Language(code: "pt", name: "Português"),
            Language(code: "pt-BR", name: "Português (Brasil)"),
            Language(code: "ja", name: "日本語"),
            Language(code: "ko", name: "한국어"),
            Language(code: "zh-Hans", name: "简体中文"),
            Language(code: "zh-Hant", name: "繁體中文"),
            Language(code: "ru", name: "Русский"),
        ]
    }
}

struct StorageSettings: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                Stepper(value: setting(model, \.minFreeGB, 20), in: 0...500, step: 5) {
                    Text(trf("common.keepAtLeastGbFree", "Keep at least %@ GB free", "\(model.config?.minFreeGB ?? 20)"))
                }
                Stepper(value: setting(model, \.workspaceLimitGB, 0), in: 0...2000, step: 10) {
                    let limit = model.config?.workspaceLimitGB ?? 0
                    Text(limit == 0 ? tr("settings.noLimitToTheBuild", "No limit to the build folders")
                                    : trf("settings.buildFoldersAtMostGb", "Build folders: at most %@ GB", "\(limit)"))
                }
            } footer: {
                Text(tr("settings.whenTheDiskFillsThe", "When the disk fills, the build folders used the longest ago go first."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle(tr("settings.keepTheExtractedGameFiles", "Keep the extracted game files"), isOn: setting(model, \.keepExtracted, false))
                Toggle(tr("settings.keepEachIpaInIts", "Keep each IPA in its build folder, even on another disk"),
                       isOn: setting(model, \.keepIPA, false))
            } footer: {
                Text(tr("settings.keptTheExtractedFilesMake", "Kept, the extracted files make the next build faster but take as much room as the game. On the games folder’s disk, an IPA copy takes no room."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// Whom the games are built for: the paired iPhones, or a model chosen.
/// For one whose GPU reads no BC texture, which nxnative refuses, they are
/// built from nxnative-nobc, a separate fork (BuildFor), and the iPhone's games
/// are built again.
struct BuildForPicker: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bridge: BridgeController

    var body: some View {
        let config = model.config ?? BuilderConfig()
        let choice = BuildFor.choice(config, devices: bridge.devices)
        VStack(alignment: .leading, spacing: 4) {
            Picker(tr("settings.buildFor", "Build for"), selection: setting(model, \.buildFor, "")) {
                Text(paired).tag("")
                Divider()
                ForEach(BuildFor.models) { Text($0.name).tag($0.id) }
                if !config.buildFor.isEmpty, BuildFor.name(of: config.buildFor) == nil {
                    Text(config.buildFor).tag(config.buildFor)
                }
            }
            Text(BuildForPicker.explanation(choice, chosen: config.buildFor, unknown: unknown(config)))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if choice.kind == .noBC {
                Link(tr("settings.nxnativeNobcOnGithub", "nxnative-nobc on GitHub"), destination: BuildFor.forkPage)
                    .font(.caption)
            }
        }
    }

    /// The paired iPhones, as the first choice says them.
    private var paired: String {
        let devices = bridge.devices
        guard let only = devices.first else { return tr("settings.pairedIphoneNoneYet", "The paired iPhone (none yet)") }
        guard devices.count == 1 else { return trf("settings.pairedIphones", "The %@ paired iPhones", "\(devices.count)") }
        if let identifier = only.model, let name = BuildFor.name(of: identifier) {
            return trf("settings.pairedIphone", "The paired iPhone (%@)", "\(name)")
        }
        return trf("settings.pairedIphone2", "The paired iPhone (“%@”)", "\(only.name)")
    }

    /// A paired iPhone that has not said its model yet, while the paired
    /// iPhones decide: an older Cartouche, or one not opened since.
    private func unknown(_ config: BuilderConfig) -> String? {
        guard config.buildFor.isEmpty, !BuildFor.custom(config) else { return nil }
        return bridge.devices.first { BuildFor.readsBC($0) == nil }?.name
    }

    /// Which nxnative builds the games, and why, in the player's words.
    static func explanation(_ choice: BuildFor.Choice, chosen: String, unknown: String?) -> String {
        var text: String
        switch choice.kind {
        case .custom:
            return tr("settings.gamesAreBuiltFromThe", "The games are built from the repository chosen under Advanced.")
        case .nxnative:
            text = tr("settings.gamesAreBuiltFromNxnative", "The games are built from nxnative.")
        case .noBC:
            let who: String
            if chosen.isEmpty, let device = choice.device {
                who = trf("settings.readsNoBcTexture", "“%@” reads no BC texture", "\(device)")
            } else {
                let name = choice.model.flatMap(BuildFor.name(of:)) ?? choice.model ?? "iPhone"
                who = trf("settings.readsNoBcTexture2", "The %@ reads no BC texture", "\(name)")
            }
            text = trf("settings.soNxnativeRefusesItThe", "%@, so nxnative refuses it: the games are built from nxnative-nobc, a separate fork of nxnative by mianmuhammadse, which converts those textures for its GPU. On an iPhone that reads them, and on this Mac, it does as nxnative does.", "\(who)")
        }
        if let unknown {
            text += " " + trf("settings.hasNotSaidItsModel", "“%@” has not said its model yet: open Cartouche on it with this Mac on.", "\(unknown)")
        }
        return text + " " + tr("settings.changingItBuildsTheIphones", "Changing it builds the iPhone’s games again.")
    }
}

struct AdvancedSettings: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                EngineRepositoryFields()
            } header: {
                Text("nxnative")
            } footer: {
                Text(tr("settings.nxnativeGamesAreBuiltFrom", "The nxnative games are built from. Change it only to try a fork. While it is nxnative’s, an iPhone whose GPU reads no BC texture has its games built from nxnative-nobc, a separate fork (Builds, Build for)."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(AppName.name) {
                LabeledContent(tr("common.version", "Version"), value: model.info?.version ?? "—")
                LabeledContent("Python", value: model.engine?.python.path ?? "—")
                Button(tr("settings.showItsFolderInThe", "Show its folder in the Finder")) { model.reveal(model.home.root.path) }
                Button(tr("settings.openTheSetupAssistant", "Open the setup assistant")) {
                    model.showMainWindow()
                    model.openSetup()
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// The repository and branch nxnative is fetched from: under Advanced, as
/// rows of its form, and on the setup assistant's tools step, LABELED
/// beside their fields, before nxnative is downloaded.
struct EngineRepositoryFields: View {
    @EnvironmentObject private var model: AppModel
    var labeled = false
    @State private var url = ""
    @State private var branch = ""

    var body: some View {
        if labeled {
            VStack(alignment: .leading, spacing: 8) {
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text(tr("settings.repository", "Repository"))
                            .gridColumnAlignment(.trailing)
                        TextField(tr("settings.repository", "Repository"), text: $url)
                            .labelsHidden()
                            .onSubmit { save() }
                    }
                    GridRow {
                        Text(tr("settings.branch", "Branch"))
                        TextField(tr("settings.branch", "Branch"), text: $branch)
                            .labelsHidden()
                            .onSubmit { save() }
                    }
                }
                buttons
            }
            .onAppear { load() }
        } else {
            Group {
                TextField(tr("settings.repository", "Repository"), text: $url)
                    .onSubmit { save() }
                TextField(tr("settings.branch", "Branch"), text: $branch)
                    .onSubmit { save() }
                buttons
            }
            .onAppear { load() }
        }
    }

    private var buttons: some View {
        HStack {
            Button(tr("settings.backToNxnatives", "Back to nxnative’s")) {
                url = BuilderConfig.engineURL
                branch = BuilderConfig.engineBranch
                save()
            }
            Spacer()
            Button(tr("common.save", "Save")) { save() }
                .disabled(url == model.config?.engineURL && branch == model.config?.engineBranch)
        }
    }

    private func load() {
        url = model.config?.engineURL ?? BuilderConfig.engineURL
        branch = model.config?.engineBranch ?? BuilderConfig.engineBranch
    }

    private func save() {
        let url = url.trimmingCharacters(in: .whitespaces)
        let branch = branch.trimmingCharacters(in: .whitespaces)
        guard !url.isEmpty, !branch.isEmpty else { return }
        model.update {
            $0.engineURL = url
            $0.engineBranch = branch
        }
    }
}

/// The Finder's panel, to choose a folder or a file.
@MainActor
enum FolderPicker {
    static func choose(title: String, directory: URL?) -> URL? {
        let panel = NSOpenPanel()
        panel.message = title
        panel.prompt = tr("settings.choose", "Choose")
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if let directory { panel.directoryURL = directory }
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseFile(title: String) -> URL? {
        let panel = NSOpenPanel()
        panel.message = title
        panel.prompt = tr("settings.choose", "Choose")
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}
