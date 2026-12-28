//
//  GameDetailView.swift
//  Cartouche Builder
//
//  A game's sheet, beside the library: why it is due, nxnative's commits
//  that touched it since its build, its build and its IPA, its app for this
//  Mac, and what can be done: rebuild it, follow it or not, build it for
//  the iPhone, for this Mac or for both, name it as nxnative's commits do,
//  play it on this Mac, its saves kept in step with the iPhone's; its NUP's
//  check, read whole before it is built; why its last build did not go
//  through, with other prod.keys to choose when nxnative refused the
//  player's (Refusals.swift); a build the player made with nxnative's
//  commands, in Terminal, and its copy to the games folder
//  (HandmadeBuild.swift).
//  nxnative writes its commits in English, a paragraph each: the sheet says
//  why in the player's words, and shows each commit's first lines, the
//  rest when asked.
//

import BuilderKit
import CartoucheCore
import SwiftUI

struct GameDetailView: View {
    @EnvironmentObject private var model: AppModel
    let game: Game

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if let check = game.check, check.state == .damaged {
                    NupCheckCard(game: game, check: check)
                }
                // Before its Build button: it crashes as it starts, or
                // would (Crashing.swift); no Mac built it (Unbuilt.swift).
                if let title = game.crashingTitle, let text = game.crashingText {
                    WarningCard(title: title, text: text, color: game.crashes ? .red : .orange)
                }
                if game.canBuild, game.build == nil, let never = model.unbuilt[game.titleID] {
                    WarningCard(title: tr("gameDetail.noMacHasBuiltThis", "No Mac has built this game yet"),
                                text: UnbuiltGames.words(never, named: { stageText($0) }))
                }
                actions
                if model.canPlay(game) {
                    MacPlayCard(game: game, games: model.macGames)
                }
                if game.canBuild {
                    platforms
                }
                // Its NUP found damaged says why, above; its keys or its
                // files refused, its last attempt, below.
                if !whyLines.isEmpty, game.check?.state != .damaged, !game.refused {
                    why
                }
                // Its NUP, read whole before it is built (NupCheckCard.swift);
                // found damaged, first.
                if let check = game.check, check.state != .damaged {
                    NupCheckCard(game: game, check: check)
                }
                if let progress = model.progress(game.titleID) {
                    ProgressCard(progress: progress)
                }
                if let attempt = game.attempt, game.onIOS, game.state == .failed || ["failed", "skipped"].contains(attempt.result) {
                    failure(attempt)
                }
                // Skipped, of a game built for this Mac alone: said nowhere else.
                if let attempt = game.mac?.attempt, game.onMac, attempt.result == "failed" || (attempt.result == "skipped" && !game.onIOS) {
                    failure(attempt, mac: true)
                }
                if !game.changes.isEmpty {
                    changes
                }
                build
                if game.onMac || game.mac?.build != nil {
                    macApp
                }
                if game.canBuild {
                    AliasesEditor(game: game)
                }
            }
            .padding(20)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            CoverView(game: game)
                .frame(width: 76)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
            VStack(alignment: .leading, spacing: 6) {
                Text(game.name)
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(game.titleID)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                let look = GameLook(game, progress: model.progress(game.titleID))
                Label(look.text, systemImage: look.symbol)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(look.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                model.selection = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(tr("gameDetail.closeItsSheet", "Close its sheet"))
        }
    }

    @ViewBuilder private var actions: some View {
        if game.canBuild {
            HStack(spacing: 10) {
                if let progress = model.progress(game.titleID) {
                    if progress.state == "building" {
                        // This game alone: the batch goes on with the next.
                        let stopping = model.stopping(game.titleID)
                        Button(role: .destructive) {
                            model.stopBuild(game.titleID)
                        } label: {
                            Label(stopping ? tr("common.stopping", "Stopping…") : tr("common.stop", "Stop"), systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .controlSize(.large)
                        .disabled(stopping)
                        .help(tr("gameDetail.stopsThisGamesBuildThe", "Stops this game’s build; the games waiting are built after it."))
                    } else {
                        Button {
                            model.takeOut(game.titleID)
                        } label: {
                            Label(tr("common.removeFromTheQueue", "Remove from the queue"), systemImage: "minus.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .controlSize(.large)
                        .disabled(!model.canTakeOut(game.titleID))
                    }
                } else if model.isBuilding {
                    // A build is running, or starting: this one waits its turn.
                    Button {
                        model.build([game.titleID], force: game.state != .due)
                    } label: {
                        Label(tr("common.addToTheQueue", "Add to the queue"), systemImage: "text.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!model.canBuild)
                    .help(tr("gameDetail.buildIsRunningThisGame", "A build is running: this game is built after it, and after the games waiting."))
                } else {
                    // A game never built, with no IPA yet, is built for the
                    // first time; one nxnative improved, rebuilt.
                    let first = game.build == nil && !game.hasIPA
                    Button {
                        model.build([game.titleID], force: game.state != .due)
                    } label: {
                        Label(first ? tr("gameDetail.build", "Build") : game.state == .due ? tr("gameDetail.rebuild", "Rebuild") : tr("common.buildAgain", "Build again"),
                              systemImage: first ? "hammer.fill" : game.state == .due ? "sparkles" : "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!model.canBuild)
                }
                Toggle(tr("common.follow", "Follow"), isOn: Binding(get: { game.followed }, set: { model.follow(game, $0) }))
                    .toggleStyle(.switch)
                    .help(tr("gameDetail.followedGameIsRebuiltWhen", "A followed game is rebuilt when nxnative improves it."))
            }
        } else {
            Card(padding: 14) {
                Label(tr("gameDetail.onlyItsIpaIsHere", "Only its IPA is here: put its dump in the sources folder to rebuild it."),
                      systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// What the game is built for: its IPA for the iPhone, its app for this
    /// Mac, or both; never neither (the engine refuses it: a game built
    /// for neither is one no longer followed). One turned off for every
    /// game in the settings cannot be turned on here.
    private var platforms: some View {
        let config = model.config
        let ios = config?.ios ?? true
        let mac = config?.mac ?? true
        return SheetPart(title: tr("gameDetail.builtFor", "Built for")) {
            VStack(alignment: .leading, spacing: 10) {
                PlatformToggle(title: "iPhone", symbol: "iphone", detail: iosDetail, on: game.onIOS,
                               locked: !ios ? tr("gameDetail.turnedOffForEveryGame", "Turned off for every game in the settings.")
                                            : game.onIOS && !game.onMac ? lastOne : nil) { model.setPlatform(game, "ios", $0) }
                Divider()
                PlatformToggle(title: tr("common.thisMac", "This Mac"), symbol: "macbook", detail: macDetail, on: game.onMac,
                               locked: !mac ? tr("gameDetail.turnedOffForEveryGame", "Turned off for every game in the settings.")
                                            : game.onMac && !game.onIOS ? lastOne : nil) { model.setPlatform(game, "mac", $0) }
            }
        }
    }

    private var lastOne: String {
        tr("gameDetail.gameIsBuiltForAt", "A game is built for at least one of the two: to build it for neither, stop following it.")
    }

    private var iosDetail: String {
        guard game.onIOS else { return tr("gameDetail.itsIpaIsNoLonger", "Its IPA is no longer built.") }
        return tr("gameDetail.itsIpaInTheGames", "Its IPA, in the games folder, for Cartouche.")
    }

    /// Its Mac app as the engine says it (the next batch builds it, after
    /// its IPA or alone, or it is up to date), else where it goes.
    private var macDetail: String {
        guard game.onMac else {
            if game.hasMacApp { return tr("gameDetail.noLongerBuiltItsApp", "No longer built: its app stays on this Mac.") }
            if let mac = game.mac, mac.packed, mac.kept {
                return model.gamesOnShare ? tr("gameDetail.noLongerBuiltItsApp2", "No longer built: its app stays on the NAS.")
                                          : tr("gameDetail.noLongerBuiltItsApp3", "No longer built: its app stays in the games folder.")
            }
            return tr("gameDetail.itsAppForThisMac", "Its app for this Mac is not built.")
        }
        if let detail = game.mac?.detail, !detail.isEmpty, !game.refused { return detail }
        return tr("gameDetail.itsAppToPlayIt", "Its app, to play it on this Mac.")
    }

    private var why: some View {
        SheetPart(title: tr("gameDetail.why", "Why")) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(whyLines, id: \.self) { line in
                    Label {
                        Text(line)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "smallcircle.filled.circle")
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                }
            }
        }
    }

    /// Why the game is as it is, a line each. For a game to build, its
    /// reasons in the player's words: the engine's sentence quotes nxnative's
    /// commits, in English and cut short, which the list below shows whole.
    /// For a game up to date, the engine's sentence, which quotes none and
    /// says when nxnative's shared changes are due. That it crashes as it
    /// starts, or would, its card says above.
    private var whyLines: [String] {
        let reasons = game.reasons.filter { $0 != "up_to_date" && !Game.crashReasons.contains($0) }
        // Built with nxnative's commands from a profile of the player's own: the engine's words.
        if reasons == ["no_profile"], game.build?.handmadeSource != nil, !game.detail.isEmpty { return [game.detail] }
        if reasons.isEmpty {
            guard game.crashing == nil else { return [] }
            return game.detail.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        return reasons.map { whyText($0, counts: game.changeCounts) }
    }

    private func failure(_ attempt: GameAttempt, mac: Bool = false) -> some View {
        SheetPart(title: mac ? tr("gameDetail.lastAttemptOfItsMac", "Last attempt of its Mac app") : tr("gameDetail.lastAttempt", "Last attempt")) {
            VStack(alignment: .leading, spacing: 8) {
                Text(attempt.error ?? tr("gameDetail.buildFailed", "The build failed."))
                    .font(.callout)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if game.wantsKeys(after: attempt, mac: mac, haveKeys: model.haveKeys) {
                    Button(tr("gameDetail.chooseProdKeys", "Choose prod.keys…")) { model.chooseKeys() }
                }
                // On a line of its own: beside the log's button, in a sheet
                // this narrow (Columns), the words of both are cut.
                ReportButton { [game] in game.problem(after: attempt, mac: mac, in: model.status, library: model.library) }
                    .controlSize(.small)
                HStack {
                    if let date = attempt.date {
                        Text(Format.relative(date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let log = attempt.log, !log.isEmpty {
                        Button(tr("common.openItsLog", "Open its log")) { model.open(log) }
                            .controlSize(.small)
                    }
                }
                Text(game.triedAgain(after: attempt, mac: mac).words)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var changes: some View {
        SheetPart(title: tr("gameDetail.nxnativeSinceItsBuild", "nxnative since its build"), trailing: counts) {
            ChangeList(changes: Array(game.changes.prefix(30)), engine: model.library?.engine)
                .id(game.titleID)
        }
    }

    private var counts: String {
        guard let counts = game.changeCounts else { return "" }
        return trf("gameDetail.forItShared", "%@ for it, %@ shared", "\(counts.own)", "\(counts.shared)")
    }

    private var build: some View {
        SheetPart(title: tr("gameDetail.itsBuild", "Its build")) {
            VStack(alignment: .leading, spacing: 8) {
                if let build = game.build {
                    Fact(tr("gameDetail.built", "Built"), build.date.map { Format.date($0) } ?? build.builtAt)
                    Fact("nxnative", String(build.commit.prefix(12)), link: model.library?.engine?.page(of: build.commit))
                    if let duration = build.duration, duration > 0 { Fact(tr("gameDetail.took", "Took"), Format.duration(duration)) }
                    if let version = build.version, !version.isEmpty { Fact(tr("common.version", "Version"), version) }
                    if let toolchain = build.toolchain, !toolchain.isEmpty { Fact(tr("gameDetail.with", "With"), toolchain) }
                    if let source = build.handmadeSource { HandmadeOrigin(source: source, reveal: game.ipa?.path != source) }
                } else {
                    Text(tr("gameDetail.neverBuiltByCartouche", "Never built by Cartouche."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if let ipa = game.ipa {
                    Divider()
                    Fact("IPA", ipa.present ? Format.size(ipa.size) : tr("gameDetail.missing", "missing"))
                    Text(ipa.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    if ipa.present {
                        Button(tr("common.showInTheFinder", "Show in the Finder")) { model.reveal(ipa.path) }
                            .controlSize(.small)
                    }
                }
                // Made with nxnative's commands, on its way to the games folder (HandmadeBuild.swift).
                if let made = game.handmade?.ipaDue { HandmadeTakeIn(made: made, copying: game.handmade?.now == "ipa", app: false) }
                if let size = game.sourceSize, size > 0 {
                    Fact(tr("gameDetail.itsDump", "Its dump"), Format.size(size))
                }
            }
        }
    }

    /// Its app for this Mac: where it is, its build, or why it is not
    /// there (the engine's words). Kept in one file in a games folder on a
    /// NAS, it is played from this Mac's copy, installed from there.
    private var macApp: some View {
        SheetPart(title: tr("gameDetail.itsMacApp", "Its Mac app")) {
            VStack(alignment: .leading, spacing: 8) {
                if let made = game.handmade?.appDue, !(game.mac?.playable ?? false) {
                    // Made with nxnative's commands, not in the games folder yet.
                    HandmadeApp(made: made, copying: game.handmade?.now == "app")
                } else if let mac = game.mac, mac.packed {
                    packedMacApp(mac)
                } else if let app = game.mac?.app, app.present {
                    if let build = game.mac?.build {
                        Fact(tr("gameDetail.built2", "Built"), build.date.map { Format.date($0) } ?? build.builtAt)
                        Fact("nxnative", String(build.commit.prefix(12)), link: model.library?.engine?.page(of: build.commit))
                        if let duration = build.duration, duration > 0 { Fact(tr("gameDetail.took", "Took"), Format.duration(duration)) }
                        if let source = build.handmadeSource { HandmadeOrigin(source: source) }
                    }
                    Fact(tr("gameDetail.size", "Size"), Format.size(app.size))
                    Text(app.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Button(tr("common.showInTheFinder", "Show in the Finder")) { model.reveal(app.path) }
                        .controlSize(.small)
                } else if let app = game.mac?.app, !app.name.isEmpty {
                    Text(trf("gameDetail.isNoLongerInIts", "%@ is no longer in its folder: it is built again.", "\(app.name)"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(tr("gameDetail.notBuiltYet", "Not built yet."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                if let made = game.handmade?.appDue, game.mac?.playable ?? false {
                    HandmadeTakeIn(made: made, copying: game.handmade?.now == "app", app: true)
                }
                if let folder = game.mac?.folder, !folder.isEmpty {
                    Fact(tr("gameDetail.folder", "Folder"), (folder as NSString).abbreviatingWithTildeInPath)
                }
            }
        }
    }

    /// The app the games folder keeps in one file (a NAS's), and this
    /// Mac's copy of it: installed or not, of the newest build or not.
    @ViewBuilder
    private func packedMacApp(_ mac: GameMac) -> some View {
        if let kept = mac.library, kept.present {
            if let build = mac.build {
                Fact(tr("gameDetail.built2", "Built"), build.date.map { Format.date($0) } ?? build.builtAt)
                Fact("nxnative", String(build.commit.prefix(12)), link: model.library?.engine?.page(of: build.commit))
                if let source = build.handmadeSource { HandmadeOrigin(source: source) }
            }
            Fact(model.gamesOnShare ? tr("gameDetail.onTheNas", "On the NAS") : tr("gameDetail.inTheGamesFolder", "In the games folder"), Format.size(kept.size))
            Text(kept.name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Button(tr("common.showInTheFinder", "Show in the Finder")) { model.reveal(kept.path) }
                .controlSize(.small)
            Divider()
            let installing = model.installing == game.titleID
            if let app = mac.app, app.present {
                Fact(tr("common.onThisMac", "On this Mac"), Format.size(app.size))
                Text(installing ? model.installMessage
                     : mac.behind ? tr("gameDetail.ofAnOlderBuildThe", "Of an older build: the newest takes its place when you play.")
                     : tr("gameDetail.ofTheNewestBuild", "Of the newest build."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    if mac.behind {
                        Button(tr("gameDetail.update", "Update")) { model.installOnThisMac(game) }
                            .disabled(model.installing != nil)
                    }
                    Button(tr("common.showInTheFinder", "Show in the Finder")) { model.reveal(app.path) }
                    Button(tr("gameDetail.removeFromThisMac", "Remove from this Mac"), role: .destructive) {
                        model.removeMacApp(MacAppCopy(path: app.path, titleID: game.titleID, name: game.name, size: app.size, on: game.onMac, packed: true))
                    }
                    .disabled(installing)
                }
                .controlSize(.small)
            } else {
                Fact(tr("common.onThisMac", "On this Mac"), installing ? tr("common.installing", "installing…") : tr("gameDetail.notInstalled", "not installed"))
                Text(installing ? model.installMessage
                     : trf("gameDetail.installedWhenYouPlayIt", "Installed when you play it, or now: about %@ on this Mac.", "\(Format.size(kept.size))"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(tr("gameDetail.installOnThisMac", "Install on this Mac")) { model.installOnThisMac(game) }
                    .controlSize(.small)
                    .disabled(model.installing != nil)
            }
            if !mac.installs.isEmpty {
                Fact(tr("gameDetail.installedIn", "Installed in"), (mac.installs as NSString).abbreviatingWithTildeInPath)
            }
        } else if let kept = mac.library, !kept.name.isEmpty {
            Text(trf("gameDetail.isNoLongerInIts", "%@ is no longer in its folder: it is built again.", "\(kept.name)"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(tr("gameDetail.notBuiltYet", "Not built yet."))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    /// A titled part of the sheet.
    struct SheetPart<Content: View>: View {
        let title: String
        var trailing: String = ""
        @ViewBuilder var content: Content

        var body: some View {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !trailing.isEmpty {
                        Text(trailing)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                Card(padding: 14) { content }
            }
        }
    }
}

struct Fact: View {
    let label: String
    let value: String
    var link: URL?

    init(_ label: String, _ value: String, link: URL? = nil) {
        self.label = label
        self.value = value
        self.link = link
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            if let link {
                Link(value, destination: link)
                    .font(.callout.monospaced())
            } else {
                Text(value)
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
        }
        .font(.callout)
    }
}

/// nxnative's commits since the game's build, the newest first: the first
/// few, the others when asked.
struct ChangeList: View {
    static let shown = 4
    let changes: [Change]
    let engine: EngineCommit?
    @State private var all = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(all ? changes : Array(changes.prefix(ChangeList.shown))) { change in
                ChangeRow(change: change, link: engine?.page(of: change.sha))
            }
            if changes.count > ChangeList.shown {
                Button(all ? tr("gameDetail.showFewer", "Show fewer")
                           : trf("gameDetail.showTheOthers", "Show the %@ others", "\(changes.count - ChangeList.shown)")) {
                    withAnimation(.snappy) { all.toggle() }
                }
                .buttonStyle(.link)
                .font(.callout)
            }
        }
    }
}

/// A commit of nxnative: its first lines, all of it when asked, its kind,
/// its link and when it was made.
struct ChangeRow: View {
    /// Longer than this, a commit's text is cut to its first lines.
    static let long = 80
    let change: Change
    let link: URL?
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(change.subject)
                .font(.callout)
                .lineLimit(open ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            HStack(spacing: 6) {
                Text(changeKindText(change.kind))
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(change.kind == "shared" ? Color.secondary.opacity(0.15) : Theme.indigo.opacity(0.15)))
                if let link {
                    Link(change.short.prefix(7), destination: link)
                        .font(.caption.monospaced())
                } else {
                    Text(change.short.prefix(7))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Text(Format.relative(change.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if change.subject.count > ChangeRow.long {
                    Button(open ? tr("gameDetail.less", "Less") : tr("gameDetail.more", "More")) {
                        withAnimation(.snappy) { open.toggle() }
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
        }
    }
}

/// The names nxnative's commits give the game, besides its own.
struct AliasesEditor: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    @State private var text = ""
    @State private var editing = false

    var body: some View {
        DisclosureGroup(isExpanded: $editing) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("gameDetail.otherNamesOfTheGame", "Other names of the game in nxnative’s commits, one per line: a fix that names it rebuilds it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                TextEditor(text: $text)
                    .font(.callout)
                    .frame(minHeight: 60)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
                HStack {
                    Spacer()
                    Button(tr("common.save", "Save")) {
                        let names = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        model.update { config in
                            if names.isEmpty {
                                config.aliases.removeValue(forKey: game.titleID)
                            } else {
                                config.aliases[game.titleID] = names
                            }
                        }
                    }
                    .controlSize(.small)
                }
            }
            .padding(.top, 6)
        } label: {
            Text(tr("gameDetail.namesInNxnativesCommits", "Names in nxnative’s commits"))
                .font(.callout.weight(.medium))
        }
        .onAppear { text = (model.config?.aliases[game.titleID] ?? game.aliases).joined(separator: "\n") }
        .onChange(of: game.titleID) { _, _ in
            text = (model.config?.aliases[game.titleID] ?? game.aliases).joined(separator: "\n")
        }
    }
}

/// A game's app on this Mac: Play, straight into the game, or Game
/// settings, nxnative's own window first; the game playing comes to the
/// front. Below, what its saves did last.
struct MacPlayCard: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    @ObservedObject var games: MacGames

    var body: some View {
        let playing = games.playing[game.titleID]
        let preparing = games.preparing.contains(game.titleID)
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                // Play above Game settings, both as wide as the card, as on
                // the iPhone's sheet (CartoucheGameSheetView).
                VStack(spacing: 8) {
                    playButton(playing: playing, preparing: preparing)
                    settingsButton(playing: playing, preparing: preparing)
                }
                if let line = installLine(playing: playing) {
                    Label {
                        Text(line)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "arrow.down.app")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Label {
                    Text(savesLine(playing: playing))
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: savesSymbol)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func playButton(playing: MacGameRun?, preparing: Bool) -> some View {
        let installing = model.installing == game.titleID
        return Button {
            model.play(game)
        } label: {
            Label(playing != nil ? tr("common.showTheGame", "Show the game")
                                 : installing ? tr("common.installing2", "Installing…")
                                 : preparing ? tr("gameDetail.gettingItsSaves", "Getting its saves…") : tr("common.playOnThisMac", "Play on this Mac"),
                  systemImage: playing != nil ? "macwindow" : installing ? "arrow.down.app" : "play.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(preparing || installing)
    }

    /// The app the games folder keeps in one file (a NAS's): installed on
    /// this Mac before the game starts, or how far that is.
    private func installLine(playing: MacGameRun?) -> String? {
        guard let mac = game.mac, mac.packed, playing == nil else { return nil }
        if model.installing == game.titleID { return model.installMessage }
        guard mac.needsInstall, let kept = mac.library else { return nil }
        if mac.hasApp {
            return model.gamesOnShare
                ? tr("gameDetail.newerBuildIsOnThe", "A newer build is on the NAS: Play puts it in place of this Mac’s copy first.")
                : tr("gameDetail.newerBuildIsInThe", "A newer build is in the games folder: Play puts it in place of this Mac’s copy first.")
        }
        return model.gamesOnShare
            ? trf("gameDetail.itsAppIsOnThe", "Its app is on the NAS: Play installs it on this Mac first (%@).", "\(Format.size(kept.size))")
            : trf("gameDetail.itsAppIsKeptIn", "Its app is kept in one file in the games folder: Play installs it on this Mac first (%@).", "\(Format.size(kept.size))")
    }

    private func settingsButton(playing: MacGameRun?, preparing: Bool) -> some View {
        Button {
            model.play(game, settings: true)
        } label: {
            Label(tr("common.gameSettings", "Game settings"), systemImage: "slider.horizontal.3")
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .disabled(playing != nil || preparing || model.installing == game.titleID)
        .help(tr("gameDetail.startsTheGameWithNxnatives", "Starts the game with nxnative’s own window first: graphics, controls, performance."))
    }

    private var savesSymbol: String {
        let event = games.last[game.titleID]
        if games.cloud[game.titleID] != nil { return "icloud" }
        if event?.failed == true || event?.offline == true, games.keepsSaves(game.titleID) { return "exclamationmark.triangle" }
        if event?.step == MacSaveEvent.heldBack, games.keepsSaves(game.titleID) { return "arrow.up.circle" }
        return "arrow.triangle.2.circlepath"
    }

    /// Where its saves are and what they did last, in the player's words.
    private func savesLine(playing: MacGameRun?) -> String {
        if games.cloud[game.titleID] != nil {
            return tr("gameDetail.itsSavesGoThroughNxnatives", "Its saves go through nxnative’s own cloud saves, chosen in its settings: Cartouche leaves them to it.")
        }
        guard games.folder != nil else {
            return tr("gameDetail.itsSavesStayOnThis", "Its saves stay on this Mac: keeping them with the iPhone’s is off (iPhone page).")
        }
        if let playing {
            // What went since it started, as it saved.
            if let event = games.last[game.titleID], event.when == .during, event.at >= playing.started,
               event.step == "send" || event.step == "keep" {
                return trf("gameDetail.playingSinceItsSavesWent", "Playing since %@. Its saves went to the saves folder %@, a few seconds after it saved.", "\(Format.clock(playing.started))", "\(Format.relative(event.at))")
            }
            return trf("gameDetail.playingSinceItsSavesGo", "Playing since %@. Its saves go to the saves folder a few seconds after it saves.", "\(Format.clock(playing.started))")
        }
        guard let event = games.last[game.titleID] else {
            // Whichever device played last, an iPhone, an iPad or another
            // Mac, the newest copy comes: none is named.
            return tr("gameDetail.itsSavesAreKeptIn", "Its saves are kept in step through the saves folder, before each game and as it saves.")
        }
        let when = Format.relative(event.at)
        switch event.step {
        case "send":
            return trf("gameDetail.thisMacsSavesWentTo", "This Mac’s saves went to the saves folder %@.", "\(when)")
        case "keep":
            return trf("gameDetail.thisMacsSavesWentTo2", "This Mac’s saves went to the saves folder %@, under a newer copy, which comes to this Mac next.", "\(when)")
        case "fetch":
            return trf("gameDetail.newestSavesCameFromThe", "The newest saves came from the saves folder %@.", "\(when)")
        case "keepAndFetch":
            return trf("gameDetail.newerSavesCameFromThe", "Newer saves came from the saves folder %@; this Mac’s were kept as a copy.", "\(when)")
        case MacSaveEvent.heldBack:
            let copy = event.newer ?? "?", app = event.game ?? "?"
            return trf("gameDetail.newestCopyInTheSaves", "The newest copy in the saves folder comes from version %@ of the game, newer than this Mac’s (%@): it comes once the game is updated here. Meanwhile, this Mac’s saves go there as a copy of their own.", "\(copy)", "\(app)")
        case MacSaveEvent.putBack:
            return trf("gameDetail.copyWasPutBackFrom", "A copy was put back %@, from Cartouche’s console: it is the newest one in the saves folder now.", "\(when)")
        case "offline":
            return trf("gameDetail.savesFolderCouldNotBe", "The saves folder could not be reached %@: this Mac’s saves stay as they are until it can be.", "\(when)")
        default:
            return event.failure ?? trf("gameDetail.itsSavesCouldNotBe", "Its saves could not be kept in step %@.", "\(when)")
        }
    }
}

/// A platform of a game's sheet: built for it, or not.
struct PlatformToggle: View {
    let title: String
    let symbol: String
    let detail: String
    let on: Bool
    /// Why it cannot be changed here, when it cannot.
    let locked: String?
    let change: (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { on }, set: { change($0) })) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(on ? Theme.indigo : .secondary)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.callout.weight(.medium))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // The whole width, so that each platform's switch is at the
            // card's edge, under the other's, whatever its words' length.
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .disabled(locked != nil)
        .help(locked ?? "")
    }
}

/// What to know of a game before it is built: that it crashes as it starts,
/// and what a build of it changes; or that no Mac built it yet, and that
/// building it may keep the Mac busy for nothing.
struct WarningCard: View {
    let title: String
    let text: String
    var color: Color = .orange

    var body: some View {
        Card(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.callout.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A game building now, or waiting its turn: what its build makes, its
/// IPA, for the iPhone, then its app for this Mac, or one of the two, and
/// the part it makes now (decision 127).
struct ProgressCard: View {
    @EnvironmentObject private var model: AppModel
    let progress: GameProgress

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                if let targets = model.targets(progress) {
                    TargetLabel(targets: targets)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(progress.state == "building" ? stageText(progress.stage) : tr("gameDetail.waitingItsTurn", "Waiting its turn"))
                        .font(.callout.weight(.medium))
                    Spacer()
                    if let eta = progress.eta, eta > 0 {
                        Text(trf("common.aboutLeft", "about %@ left", "\(Format.duration(eta))"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if progress.state == "building" {
                    ProgressView(value: progress.overall ?? progress.frac ?? 0)
                    if let step = progress.step, !step.isEmpty {
                        Text(step)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
