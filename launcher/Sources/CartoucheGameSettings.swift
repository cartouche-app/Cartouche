//
//  CartoucheGameSettings.swift
//  Cartouche
//
//  A game's own settings in Cartouche: the rows nxnative's settings screen
//  shows before the game (its Launcher.swift and LauncherSettings.swift),
//  read from the game's dm/launcher.json (CartoucheGameSettingList.swift),
//  in the reader's language. The choices go where nxnative keeps them, in
//  the game's preferences ("launcher.<variable>", only a choice that
//  differs from the game's default; "cloudSavesBookmark" for the cloud
//  saves folder), which CartoucheGameActions.settings(for:tileKey:) opens.
//  Play starts the game with them, without that screen (DM_LAUNCHER=0:
//  nxnative applies the saved choices), and the game's in-game menu
//  changes the same ones. A setting an env file sets wins over a choice
//  (nxnative's main.m): it shows, but does not change here. The game's
//  language follows the iPhone's until the player chooses one
//  (CartoucheGameLanguage.swift). Among nxnative's rows, the page shows two
//  of Cartouche's own, kept in the game's preferences beside nxnative's
//  choices: Motion (CartoucheMotion.swift), and on the iPhone and the iPad,
//  Stretch the picture (CartoucheStretchedPicture.swift).
//
//  Cartouche's console on the Mac shows the same page for a game's app
//  (builder/mac, ConsoleSettings.swift): the rows of its
//  Contents/Resources/dm/launcher.json, the choices in the app's
//  preferences domain, where nxnative's launcher reads them at every start,
//  from Cartouche, the Finder or the Dock, so that nxnative's own window is
//  no longer needed. The game's language follows the Mac's there. The
//  cloud saves folder is the iPhone's category: on the Mac, the games'
//  saves come with the console's saves page, and the picture keeps its
//  shape: the game is nxnative's own app there, where Cartouche puts no
//  code.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import UniformTypeIdentifiers

/// A game's settings and the player's choices, as nxnative's LauncherModel
/// keeps them.
@MainActor
final class CartoucheGameSettingsModel: ObservableObject, Hashable {
    let name: String
    let tileKey: String
    let settings: [CartoucheGameSetting]
    /// Set by an env file: shown, not changed.
    let fixed: [String: String]
    /// nil when Cartouche cannot reach the game's preferences.
    private let choices: CartoucheGameChoices?
    @Published private(set) var values: [String: String] = [:]
    /// While the game's language follows the iPhone's, the one it starts
    /// in; nil once the player chose one.
    @Published private(set) var iPhoneLanguage: String?
    /// Whether that one is among the iPhone's, not the game's own for want
    /// of one.
    @Published private(set) var iPhoneLanguageFound = false
    @Published private(set) var cloudFolder: String?
    @Published private(set) var cloudNote: String?
    /// The report on the cloud saves folder, when it could not be read or
    /// kept.
    @Published private(set) var cloudReport: CartoucheReport?
    /// Whether the player stretches the game's picture to fill the screen
    /// in landscape: Cartouche's own choice, beside nxnative's
    /// (CartoucheStretchedPicture.swift). On the iPhone and the iPad only.
    @Published private(set) var stretchesPicture = false
    /// What gives the game its motion: Cartouche's own choice too
    /// (CartoucheMotion.swift).
    @Published private(set) var motion = CartoucheMotion.automatic
    /// Whether an env file says it: shown, not changed.
    let isMotionFixed: Bool
    /// The folder of the game's env.txt, where the choice of its motion is
    /// written at once: on the Mac, for a start from the Dock. Nil on the
    /// iPhone, where Play writes it before each start, as it does on the
    /// Mac too.
    let envFolder: URL?

    static let cloudKey = "cloudSavesBookmark"

    #if os(iOS)
    private static let platform = CartoucheGameTexts.Platform.iPhone
    #else
    private static let platform = CartoucheGameTexts.Platform.mac
    #endif

    init(name: String, tileKey: String, settings: [CartoucheGameSetting], fixed: [String: String], choices: CartoucheGameChoices?,
         envFolder: URL? = nil) {
        self.name = name
        self.tileKey = tileKey
        self.settings = settings
        self.fixed = fixed
        self.choices = choices
        self.envFolder = envFolder
        let fixedMotion = CartoucheMotion.fixed(by: fixed, on: Self.platform)
        isMotionFixed = fixedMotion != nil
        for setting in settings {
            if let value = fixed[setting.env] {
                values[setting.env] = value
                continue
            }
            // A saved choice the game no longer offers: its default.
            let saved = choices?.string(forKey: "launcher." + setting.env)
            values[setting.env] = saved.flatMap { setting.accepts($0) ? $0 : nil } ?? setting.def
        }
        if let row = languageRow, let choices {
            // As Play will find it; nothing changes before the player does.
            showLanguage(CartoucheGameLanguage.beforeStart(choices.languageRecord, preferred: Locale.preferredLanguages,
                                                           offered: row.optionValues, gameDefault: row.def), of: row)
        }
        readCloudFolder()
        #if os(iOS)
        stretchesPicture = choices.map { CartoucheStretchedPicture.isChosen(in: $0) } ?? false
        #endif
        if motionSection != nil {
            motion = fixedMotion ?? choices.map { CartoucheMotion.chosen(in: $0, on: Self.platform) } ?? .automatic
        }
    }

    nonisolated static func == (lhs: CartoucheGameSettingsModel, rhs: CartoucheGameSettingsModel) -> Bool { lhs === rhs }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }

    var canChange: Bool { choices != nil }

    func value(_ setting: CartoucheGameSetting) -> String {
        values[setting.env] ?? setting.def
    }

    func isFixed(_ setting: CartoucheGameSetting) -> Bool {
        fixed[setting.env] != nil
    }

    /// Saved at once, as nxnative's Play saves it: a default leaves no
    /// choice. A language the player chooses is saved even when it is the
    /// game's own: the game no longer follows the iPhone's.
    func choose(_ setting: CartoucheGameSetting, _ value: String) {
        guard let choices, !isFixed(setting), setting.accepts(value) else { return }
        if setting.env == languageRow?.env {
            guard values[setting.env] != value || iPhoneLanguage != nil else { return }
            let record = CartoucheGameLanguage.chosen(value)
            choices.keepLanguage(record)
            showLanguage(record, of: setting)
            return
        }
        guard values[setting.env] != value else { return }
        values[setting.env] = value
        choices.set(setting.isDefault(value) ? nil : value, forKey: "launcher." + setting.env)
        #if os(iOS)
        // As its line says: iOS asks now, Cartouche in front, rather than
        // never for a game behind the console.
        if setting.env == CartoucheLanPlay.variable, value == CartoucheLanPlay.on { CartoucheLanPlay.askForNetwork() }
        #endif
    }

    // MARK: The game's language

    /// The game's language, when the player chooses it here: Cartouche
    /// picks it from the iPhone's languages until they do.
    var languageRow: CartoucheGameSetting? {
        guard canChange else { return nil }
        return settings.first { $0.env == CartoucheGameLanguage.variable && $0.kind == "choice" && !isFixed($0) }
    }

    /// The game's language follows the iPhone's again.
    func followIPhoneLanguage() {
        guard let choices, let row = languageRow else { return }
        let record = CartoucheGameLanguage.following(Locale.preferredLanguages, offered: row.optionValues, gameDefault: row.def)
        choices.keepLanguage(record)
        showLanguage(record, of: row)
    }

    private func showLanguage(_ record: CartoucheGameLanguage.Record, of row: CartoucheGameSetting) {
        let language = CartoucheGameLanguage.language(of: record, offered: row.optionValues, gameDefault: row.def)
        values[row.env] = language
        iPhoneLanguage = record.source == .iPhone ? language : nil
        iPhoneLanguageFound = CartoucheGameLanguage.best(for: Locale.preferredLanguages, among: row.optionValues) != nil
    }

    var sections: [String] {
        settings.reduce(into: []) { if !$0.contains($1.sectionTitle) { $0.append($1.sectionTitle) } }
    }

    /// A sub-setting shows only while the setting it needs has that value.
    func visible(_ setting: CartoucheGameSetting) -> Bool {
        guard let needs = setting.needs, let equal = needs.firstIndex(of: "=") else { return true }
        let key = String(needs[..<equal])
        guard let current = values[key] else { return true }
        return current == String(needs[needs.index(after: equal)...])
    }

    func rows(in section: String) -> [CartoucheGameSetting] {
        settings.filter { $0.sectionTitle == section && visible($0) }
    }

    // MARK: Categories

    /// The cloud saves, the page's last category after nxnative's sections.
    static let savesCategory = "cartouche.saves"

    /// Whether the page offers nxnative's own cloud saves, through a folder
    /// of iCloud Drive: on the iPhone. On the Mac, the games' saves come
    /// with the console's saves page.
    #if os(iOS)
    static let offersCloudSaves = true
    #else
    static let offersCloudSaves = false
    #endif

    /// The category the player picked; nil for the first.
    @Published var category: String?

    var categories: [String] {
        let own = [stretchSection, motionSection]
        return sections.filter { !rows(in: $0).isEmpty || own.contains($0) }
            + (canChange && Self.offersCloudSaves ? [Self.savesCategory] : [])
    }

    /// The category on screen: the one picked, else the first.
    var currentCategory: String? {
        let all = categories
        if let category, all.contains(category) { return category }
        return all.first
    }

    /// The previous or the next category, as L and R move between them.
    func moveCategory(by step: Int) {
        let all = categories
        guard !all.isEmpty else { return }
        let index = currentCategory.flatMap { all.firstIndex(of: $0) } ?? 0
        category = all[min(max(index + step, 0), all.count - 1)]
    }

    /// An end of a range, as a percentage.
    static func rangeBound(_ value: Double) -> String {
        CartoucheText.percent(value)
    }

    /// A range: its percentage, and the 3D size in pixels for the console
    /// mode chosen when the list gives it.
    func rangeLabel(_ setting: CartoucheGameSetting, _ value: Double) -> String {
        let percent = CartoucheText.percent(value)
        guard let base = setting.base else { return percent }
        let size = (values["DM_OPMODE"] ?? "1") == "0" ? base.handheld : base.docked
        guard size.count == 2 else { return percent }
        return "\(Int((Double(size[0]) * value).rounded())) × \(Int((Double(size[1]) * value).rounded())) (\(percent))"
    }

    var changed: Bool {
        if stretchesPicture { return true }
        if motion != .automatic && !isMotionFixed { return true }
        let language = languageRow?.env
        return settings.contains { setting in
            guard !isFixed(setting) else { return false }
            // The language changed once the player chose one.
            if setting.env == language { return iPhoneLanguage == nil }
            return !setting.isDefault(value(setting))
        }
    }

    /// Every choice back to the settings the game was tested with, and its
    /// language to the iPhone's.
    func reset() {
        guard let choices else { return }
        let language = languageRow?.env
        for setting in settings where !isFixed(setting) && setting.env != language {
            values[setting.env] = setting.def
            choices.set(nil, forKey: "launcher." + setting.env)
        }
        followIPhoneLanguage()
        chooseMotion(.automatic)
        stretchPicture(false)
    }

    // MARK: Stretch the picture

    /// The section of nxnative's settings that Stretch the picture shows
    /// in, on the iPhone and the iPad: Game, else the first; none on the
    /// Mac, and for a game without settings.
    var stretchSection: String? {
        #if os(iOS)
        return CartoucheStretchedPicture.section(among: sections)
        #else
        return nil
        #endif
    }

    /// The rows of a category on screen: nxnative's, and in their sections,
    /// Cartouche's own among them: Motion before Game rumble, Stretch the
    /// picture before Custom viewport.
    func items(in category: String) -> [CartoucheGameSettingsItem] {
        let rows = rows(in: category)
        var items = rows.map { CartoucheGameSettingsItem.setting($0) }
        if category == motionSection {
            items.insert(.motion, at: CartoucheMotion.index(among: rows))
        }
        #if os(iOS)
        if category == stretchSection {
            items.insert(.stretch, at: CartoucheStretchedPicture.index(among: rows))
        }
        #endif
        return items
    }

    /// Saved at once, in the game's preferences; the game takes it at its
    /// next start, as Play writes it in its data folder.
    func stretchPicture(_ stretching: Bool) {
        #if os(iOS)
        guard let choices, stretching != stretchesPicture else { return }
        stretchesPicture = stretching
        CartoucheStretchedPicture.choose(stretching, in: choices)
        #endif
    }

    // MARK: Motion

    /// The section of nxnative's settings that Motion shows in: Controls,
    /// else the first; none for a game without settings, nor for one whose
    /// list has a row of nxnative's own for it.
    var motionSection: String? { CartoucheMotion.section(among: settings) }

    /// What can give this game its motion: on the Mac, neither the iPhone
    /// nor a choice without it.
    var motions: [CartoucheMotion] { CartoucheMotion.offered(on: Self.platform) }

    /// Saved at once, in the game's preferences; the game takes it at its
    /// next start, as Play writes it in its env.txt. A file that cannot be
    /// written here is written then.
    func chooseMotion(_ motion: CartoucheMotion) {
        guard let choices, motionSection != nil, !isMotionFixed, motion != self.motion else { return }
        self.motion = motion
        CartoucheMotion.choose(motion, in: choices)
        if let envFolder { try? motion.write(documents: envFolder, on: Self.platform) }
    }

    /// The settings the game has, by nxnative's variables, as the game
    /// measurements say them: its rows', and that of the motion, which has
    /// no row, unless it is automatic.
    var measured: [String: String] {
        guard let source = motion.variables(on: Self.platform).first else { return values }
        return values.merging([source.name: source.value]) { value, _ in value }
    }

    // MARK: Cloud saves

    /// The folder the game brings its save in from and sends it to, kept as
    /// a bookmark the game resolves (nxnative's CloudSaves.m). Cartouche is
    /// the same app as the game it starts, so the game resolves it too.
    private func readCloudFolder() {
        cloudFolder = nil
        guard let bookmark = choices?.data(forKey: Self.cloudKey), !bookmark.isEmpty else { return }
        var stale = false
        do {
            let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            cloudFolder = url.lastPathComponent
        } catch {
            cloudNote = CartoucheText.cloudStale
            // Read each time the page opens: the report is not kept.
            cloudReport = CartoucheReports.make(.cloud, CartoucheText.cloudFailedTitle, message: CartoucheText.cloudStale,
                                                error: error, step: "Reading the cloud saves folder of " + name, stage: "cloudFolder",
                                                inBackground: true)
        }
    }

    func chooseCloudFolder(_ url: URL) {
        guard let choices else { return }
        // Written while the picker's access is held: a bookmark written
        // without it resolves to nothing from the next start on.
        let accessing = url.startAccessingSecurityScopedResource()
        let made = Result { try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) }
        if accessing { url.stopAccessingSecurityScopedResource() }
        var stale = false
        let bookmark: Data
        do {
            bookmark = try made.get()
            _ = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        } catch {
            cloudNote = CartoucheText.cloudFailed
            cloudReport = CartoucheReports.make(.cloud, CartoucheText.cloudFailedTitle, message: CartoucheText.cloudFailed,
                                                error: error, step: "Keeping the cloud saves folder of " + name,
                                                stage: "cloudFolderChoice")
            return
        }
        cloudReport = nil
        choices.set(bookmark, forKey: Self.cloudKey)
        readCloudFolder()
        cloudNote = CartoucheText.cloudSaved
    }

    func turnOffCloudSaves() {
        choices?.set(nil, forKey: Self.cloudKey)
        cloudNote = nil
        cloudReport = nil
        readCloudFolder()
    }
}

/// The game's settings page, from its sheet.
@available(iOS 17.0, *)
struct CartoucheGameSettingsView: View {
    @ObservedObject var model: CartoucheGameSettingsModel
    /// Starts the game on nxnative's own settings screen.
    let onNxnativeScreen: () -> Void
    @State private var choosingFolder = false

    // Written out: before Swift 6.4 (SE-0502), the private state above made
    // the synthesized initializer private.
    init(model: CartoucheGameSettingsModel, onNxnativeScreen: @escaping () -> Void) {
        self.model = model
        self.onNxnativeScreen = onNxnativeScreen
    }

    var body: some View {
        List {
            Section {
                if model.settings.isEmpty {
                    Text(CartoucheText.settingsNone)
                } else if !model.canChange {
                    Label(CartoucheText.settingsUnreachable, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.orange)
                } else {
                    Text(CartoucheText.settingsIntro)
                }
            }
            .foregroundStyle(CartoucheTheme.secondaryText)
            .font(.subheadline)
            .listRowBackground(Color.clear)

            if let category = model.currentCategory {
                // One section for every category, so that the bar over it
                // stays put as the player moves between them.
                CartoucheSection {
                    #if os(iOS)
                    if category == CartoucheGameSettingsModel.savesCategory {
                        cloudSaves
                    } else {
                        rows(in: category)
                    }
                    #else
                    rows(in: category)
                    #endif
                } header: {
                    categoryHeader(category)
                } footer: {
                    if category == CartoucheGameSettingsModel.savesCategory {
                        footer(model.cloudNote ?? CartoucheText.cloudFooter)
                    }
                }
            }
            if model.canChange {
                if !model.settings.isEmpty {
                    CartoucheSection {
                        Button(CartoucheText.settingsReset) { model.reset() }
                            .disabled(!model.changed)
                    } footer: {
                        footer(CartoucheText.settingsResetFooter)
                    }
                }
            }
            if !model.settings.isEmpty {
                CartoucheSection {
                    Button(CartoucheText.settingsNxnativeScreen, action: onNxnativeScreen)
                } footer: {
                    footer(CartoucheText.settingsNxnativeScreenFooter)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CartoucheStage(key: model.tileKey))
        .navigationTitle(CartoucheText.gameSettings)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $choosingFolder) {
            CartoucheFolderPicker { url in
                choosingFolder = false
                if let url { model.chooseCloudFolder(url) }
            }
            .ignoresSafeArea()
        }
        #endif
    }

    /// The rows of a category: nxnative's settings, and Cartouche's own.
    private func rows(in category: String) -> some View {
        ForEach(model.items(in: category)) { item in
            switch item {
            case .setting(let setting):
                CartoucheGameSettingRow(setting: setting, model: model)
            case .stretch:
                CartoucheStretchedPictureRow(model: model)
            case .motion:
                CartoucheMotionRow(model: model)
            }
        }
    }

    /// A section's footer, on as many lines as it takes.
    private func footer(_ text: String) -> some View {
        Text(text)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Over the category's rows: the bar of the categories when there are
    /// several, the category's name otherwise. The bar is the header of the
    /// rows, not a row of its own: a list clips a row to the rounded corners
    /// of its section, which iOS 26 makes rounder than the bar's buttons,
    /// and they cut into the buttons at both ends of the bar.
    @ViewBuilder
    private func categoryHeader(_ category: String) -> some View {
        if model.categories.count > 1 {
            CartoucheSettingsCategoryBar(model: model)
                .textCase(nil)
                .padding(.bottom, 4)
                // As wide as the rows under it.
                .listRowInsets(EdgeInsets())
        } else {
            Text(CartoucheSettingsCategoryBar.title(category))
        }
    }

    #if os(iOS)
    /// The rows of the cloud saves, the page's last category.
    @ViewBuilder
    private var cloudSaves: some View {
        LabeledContent(CartoucheText.cloudTitle) {
            Text(model.cloudFolder ?? CartoucheText.cloudOff)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        Button(model.cloudFolder == nil ? CartoucheText.cloudChoose : CartoucheText.cloudChange) {
            choosingFolder = true
        }
        if model.cloudFolder != nil {
            Button(CartoucheText.cloudTurnOff, role: .destructive) { model.turnOffCloudSaves() }
        }
        if let report = model.cloudReport {
            CartoucheReportButton(report: report)
        }
    }
    #endif
}

/// One setting: a menu, a slider with its value, or a switch. What it
/// does, when nxnative says, is behind an info button beside its name, so
/// that the page stays a list of settings; a setting that cannot change
/// says it under its name, with what it does.
@available(iOS 17.0, *)
struct CartoucheGameSettingRow: View {
    let setting: CartoucheGameSetting
    @ObservedObject var model: CartoucheGameSettingsModel

    private var title: String { CartoucheText.gameSettingText(setting.label) }

    private var note: String { CartoucheText.gameSettingText(setting.note) }

    /// The row is off, its info button with it: an env.txt file sets it,
    /// or the game's settings are out of reach.
    private var isLocked: Bool { model.isFixed(setting) || !model.canChange }

    /// What shows under the name of a setting that cannot change.
    private var lockedNote: String {
        guard model.isFixed(setting) else { return note }
        return note.isEmpty ? CartoucheText.settingFixed : note + " · " + CartoucheText.settingFixed
    }

    /// The game's language, which can follow the iPhone's.
    private var isLanguage: Bool { setting.env == model.languageRow?.env }

    /// The language option's own value: the iPhone's languages.
    static let iPhoneOption = "cartouche.iPhone"

    /// What the language says under its row while it follows the
    /// iPhone's: the one the game starts in.
    private var languageLine: String? {
        guard isLanguage, !isLocked, let language = model.iPhoneLanguage else { return nil }
        let english = setting.choices.first(where: { $0[0] == language })?[1] ?? language
        let name = CartoucheText.languageNameInText(language, english: english)
        return model.iPhoneLanguageFound ? CartoucheText.languageIPhoneStarts(name) : CartoucheText.languageIPhoneMissing(name)
    }

    /// A choice's options; the game's language starts with the iPhone's.
    @ViewBuilder private var options: some View {
        if isLanguage {
            Text(CartoucheText.languageIPhone).tag(Self.iPhoneOption)
        }
        ForEach(setting.choices, id: \.self) { option in
            Text(optionName(option)).tag(option[0])
        }
    }

    private var label: some View {
        CartoucheSettingLabel(title: title, note: note, lockedNote: isLocked ? lockedNote : nil)
    }

    /// An option's name; a language's, from its code, in the reader's
    /// language (nxnative lists the game's languages by code).
    private func optionName(_ option: [String]) -> String {
        setting.env == "DM_LANG" ? CartoucheText.languageName(option[0], english: option[1])
            : CartoucheText.gameSettingText(option[1])
    }

    private var choice: Binding<String> {
        Binding(get: { isLanguage && model.iPhoneLanguage != nil ? Self.iPhoneOption : model.value(setting) },
                set: { $0 == Self.iPhoneOption ? model.followIPhoneLanguage() : model.choose(setting, $0) })
    }

    private var range: Binding<Double> {
        Binding(get: { Double(model.value(setting)) ?? setting.max ?? 1 },
                set: { model.choose(setting, String(format: "%.2f", $0)) })
    }

    var body: some View {
        Group {
            switch setting.kind {
            case "choice":
                if isLanguage {
                    CartoucheSettingMenu(title: title, selection: choice, line: languageLine) {
                        options
                    } label: {
                        label
                    }
                } else {
                    Picker(selection: choice) {
                        options
                    } label: {
                        label
                    }
                    .pickerStyle(.menu)
                }
            case "range":
                let low = setting.min ?? 0
                let high = Swift.max(setting.max ?? 1, low)
                VStack(alignment: .leading, spacing: 6) {
                    label
                    Slider(value: range, in: low...high, step: setting.step ?? 0.05)
                        .accessibilityLabel(CartoucheText.gameSettingText(setting.label))
                        .accessibilityValue(model.rangeLabel(setting, range.wrappedValue))
                    // The value, large, between the ends of the range.
                    HStack(alignment: .firstTextBaseline) {
                        Text(CartoucheGameSettingsModel.rangeBound(low))
                        Spacer(minLength: 8)
                        Text(model.rangeLabel(setting, range.wrappedValue))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(Color.accentColor)
                        Spacer(minLength: 8)
                        Text(CartoucheGameSettingsModel.rangeBound(high))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(CartoucheTheme.tertiaryText)
                    .accessibilityHidden(true)
                }
            default:
                Toggle(isOn: Binding(get: { model.value(setting) == setting.onValue },
                                     set: { model.choose(setting, $0 ? setting.onValue : setting.offValue) })) {
                    label
                }
            }
        }
        .disabled(isLocked)
    }
}

/// A setting's menu beside its name, as the other settings' are, and under
/// both, a line on what is chosen: under the name, that line would push the
/// menu onto a line of its own.
@available(iOS 17.0, *)
struct CartoucheSettingMenu<Value: Hashable, Options: View, Name: View>: View {
    let title: String
    let selection: Binding<Value>
    /// What the choice made means, when it needs saying.
    let line: String?
    @ViewBuilder let options: () -> Options
    @ViewBuilder let label: () -> Name

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // The menu takes its width first, then the name, then the space
            // between them: an equal share each put "iPhone language" on
            // two lines.
            HStack(alignment: .firstTextBaseline) {
                label()
                    .layoutPriority(1)
                Spacer(minLength: 8)
                Picker(title, selection: selection) {
                    options()
                }
                .labelsHidden()
                .pickerStyle(.menu)
                #if os(iOS)
                // A menu's button keeps 7 points over and under its words,
                // which made this row higher than the menus around it, the
                // list's own. With a line under it, they set the two apart.
                .padding(.vertical, line == nil ? -7 : 0)
                #endif
                .layoutPriority(2)
            }
            if let line {
                Text(line)
                    .font(.footnote)
                    .foregroundStyle(CartoucheTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A setting's name, and what it does behind an info button beside it; for a
/// setting that cannot change, what it does and why, under its name.
@available(iOS 17.0, *)
struct CartoucheSettingLabel: View {
    let title: String
    let note: String
    /// What shows under the name of a setting that cannot change; nil for
    /// one that can.
    let lockedNote: String?
    @State private var showsNote = false

    // Written out: before Swift 6.4 (SE-0502), the private state above made
    // the synthesized initializer private.
    init(title: String, note: String, lockedNote: String?) {
        self.title = title
        self.note = note
        self.lockedNote = lockedNote
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(title)
                if !note.isEmpty && lockedNote == nil {
                    noteButton
                }
            }
            if let lockedNote, !lockedNote.isEmpty {
                Text(lockedNote)
                    .font(.footnote)
                    .foregroundStyle(CartoucheTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// What the setting does, in a popover, on the iPhone too.
    private var noteButton: some View {
        Button {
            showsNote = true
        } label: {
            Image(systemName: "info.circle")
                .font(.subheadline)
                .foregroundStyle(CartoucheTheme.secondaryText)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(CartoucheText.settingAbout))
        .accessibilityHint(Text(note))
        .popover(isPresented: $showsNote) {
            Text(note)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 280, alignment: .leading)
                .padding()
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// A row of a game's settings page: one of nxnative's settings, or one of
/// Cartouche's own, Stretch the picture and Motion.
enum CartoucheGameSettingsItem: Identifiable {
    case setting(CartoucheGameSetting)
    case stretch
    case motion

    var id: String {
        switch self {
        case .setting(let setting): return setting.env
        case .stretch: return "cartouche.stretchPicture"
        case .motion: return CartoucheMotion.choiceKey
        }
    }
}

/// Stretch the picture, among nxnative's settings, a switch as theirs: in
/// landscape, the game's picture fills the screen, stretched, from its next
/// start (CartoucheStretchedPicture.swift).
@available(iOS 17.0, *)
struct CartoucheStretchedPictureRow: View {
    @ObservedObject var model: CartoucheGameSettingsModel

    var body: some View {
        Toggle(isOn: Binding(get: { model.stretchesPicture }, set: { model.stretchPicture($0) })) {
            CartoucheSettingLabel(title: CartoucheText.stretchPicture, note: CartoucheText.stretchPictureNote,
                                  lockedNote: model.canChange ? nil : CartoucheText.stretchPictureNote)
        }
        .disabled(!model.canChange)
    }
}

/// Motion, among nxnative's settings, a menu as theirs: what the game
/// follows as the player aims or tilts, from its next start
/// (CartoucheMotion.swift). With the right stick, a line under it says what
/// becomes of the camera.
@available(iOS 17.0, *)
struct CartoucheMotionRow: View {
    @ObservedObject var model: CartoucheGameSettingsModel

    /// What shows under the name while the choice cannot change.
    private var lockedNote: String? {
        if model.isMotionFixed { return CartoucheText.motionNote + " · " + CartoucheText.settingFixed }
        return model.canChange ? nil : CartoucheText.motionNote
    }

    var body: some View {
        CartoucheSettingMenu(title: CartoucheText.motion,
                             selection: Binding(get: { model.motion }, set: { model.chooseMotion($0) }),
                             line: model.motion == .rightStick && lockedNote == nil ? CartoucheText.motionRightStickNote : nil) {
            ForEach(model.motions, id: \.self) { motion in
                Text(CartoucheText.motionName(motion)).tag(motion)
            }
        } label: {
            CartoucheSettingLabel(title: CartoucheText.motion, note: CartoucheText.motionNote, lockedNote: lockedNote)
        }
        .disabled(lockedNote != nil)
    }
}

/// The page's categories, as buttons in a row: one shows at a time, and L
/// and R move between them.
@available(iOS 17.0, *)
struct CartoucheSettingsCategoryBar: View {
    @ObservedObject var model: CartoucheGameSettingsModel

    var body: some View {
        // Every category across the width when their names fit, the
        // buttons sharing it; a row that scrolls otherwise.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                ForEach(model.categories, id: \.self) { category in
                    button(category, selected: category == model.currentCategory, fills: true)
                }
            }
            .padding(.vertical, 4)
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(model.categories, id: \.self) { category in
                            button(category, selected: category == model.currentCategory, fills: false)
                                .id(category)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
                .onChange(of: model.currentCategory) { _, category in
                    guard let category else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        reader.scrollTo(category, anchor: .center)
                    }
                }
            }
        }
    }

    private func button(_ category: String, selected: Bool, fills: Bool) -> some View {
        Button {
            model.category = category
        } label: {
            VStack(spacing: 6) {
                Image(systemName: Self.symbol(category))
                    .font(.system(size: 17, weight: selected ? .semibold : .regular))
                // Sharing the width, the buttons are as wide as each other:
                // a long name shrinks a little rather than being cut.
                Text(Self.title(category))
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(fills ? 0.8 : 1)
            }
            .foregroundStyle(selected ? Color.white : CartoucheTheme.secondaryText)
            .padding(.horizontal, fills ? 4 : 8)
            .frame(minWidth: 64, maxWidth: fills ? CGFloat.infinity : nil, minHeight: 58)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? CartoucheTheme.indigo.opacity(0.5) : Color.white.opacity(0.06)))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(selected ? 0.35 : 0.08), lineWidth: 1))
            .animation(.bouncy(duration: 0.3), value: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    static func symbol(_ category: String) -> String {
        switch category {
        case CartoucheGameSettingsModel.savesCategory: return "icloud.fill"
        case "Game": return "gamecontroller.fill"
        case "Controls": return "dpad.fill"
        case "Performance": return "speedometer"
        default: return "slider.horizontal.3"
        }
    }

    static func title(_ category: String) -> String {
        category == CartoucheGameSettingsModel.savesCategory ? CartoucheText.settingsSaves
            : CartoucheText.gameSettingText(category)
    }
}

#if os(iOS)
/// The Files picker for a folder, which stays where it is: the game keeps
/// a bookmark to it.
struct CartoucheFolderPicker: UIViewControllerRepresentable {
    let onPick: (URL?) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL?) -> Void

        init(onPick: @escaping (URL?) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls.first)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(nil)
        }
    }
}
#endif
