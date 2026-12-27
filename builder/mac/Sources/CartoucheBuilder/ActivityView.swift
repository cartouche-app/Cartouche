//
//  ActivityView.swift
//  Cartouche Builder
//
//  The builds: the game building now, its step and how far it is, the
//  games waiting their turn, and what the last batch did; what each build
//  makes, for the iPhone, for this Mac or both, and the part it makes now
//  (decision 127). A game asked for while a batch runs waits its turn at
//  the end of it, and each game can be taken out of it, the one building
//  too: the batch goes on with the next. A batch goes on when the window,
//  or the app, is closed; the Mac stays awake for it.
//

import BuilderKit
import CartoucheCore
import SwiftUI

struct ActivityView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showLines: Bool

    /// SHOWINGDETAILS: what the batch said open, as the gallery shows it.
    init(showingDetails: Bool = false) {
        _showLines = State(initialValue: showingDetails)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(title: tr("common.builds", "Builds"), subtitle: subtitle) {
                    if model.isBuilding {
                        HStack(spacing: 10) {
                            if model.status?.running == true, !model.dueOutsideBatch.isEmpty {
                                Button {
                                    model.build()
                                } label: {
                                    Label(tr("activity.addWhatIsDue", "Add what is due"), systemImage: "text.badge.plus")
                                }
                                .controlSize(.large)
                                .disabled(!model.canBuild)
                                .help(tr("activity.gamesNxnativeImprovedThatThis", "The games nxnative improved that this batch does not have, built after the games waiting."))
                            }
                            Button(role: .destructive) {
                                model.stop()
                            } label: {
                                Label(model.stopsSeveral ? tr("common.stopAll", "Stop all") : tr("common.stop", "Stop"), systemImage: "stop.fill")
                            }
                            .controlSize(.large)
                            .help(tr("activity.stopsTheGameBuildingAnd", "Stops the game building and every game waiting."))
                        }
                    } else {
                        Button {
                            model.build()
                        } label: {
                            Label(tr("activity.buildWhatIsDue", "Build what is due"), systemImage: "sparkles")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!model.canBuild || model.dueOutsideBatch.isEmpty)
                    }
                }
                if let status = model.status {
                    if status.running == true {
                        ForEach(status.current, id: \.titleID) { game in
                            CurrentCard(progress: game, alone: status.current.count == 1 && model.waiting.isEmpty)
                        }
                        if status.current.isEmpty {
                            Card {
                                HStack(spacing: 12) {
                                    ProgressView().controlSize(.small)
                                    Text(status.message ?? tr("activity.gettingReadyCheckingNxnativeAnd", "Getting ready: checking nxnative and the games…"))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } else if model.starting != nil {
                        StartingCard()
                    } else {
                        LastBatchCard(status: status)
                    }
                    if status.running == true {
                        if !model.waiting.isEmpty {
                            GameList(title: tr("activity.queue", "Queue"), games: model.waiting) { model.takeOut($0) }
                        }
                    } else if model.starting != nil {
                        if !model.waiting.isEmpty {
                            GameList(title: tr("activity.queue", "Queue"), games: model.waiting)
                        }
                    } else if !status.queued.isEmpty {
                        GameList(title: tr("activity.waitingTheirTurn", "Waiting their turn"), games: status.queued)
                    }
                    if !status.finished.isEmpty {
                        GameList(title: status.running == true ? tr("activity.doneInThisBatch", "Done in this batch") : tr("activity.lastBatch", "Last batch"),
                                 games: status.finished)
                    }
                    if !status.lines.isEmpty {
                        DisclosureGroup(isExpanded: $showLines) {
                            ScrollView {
                                Text(status.lines.suffix(80).joined(separator: "\n"))
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                            }
                            .frame(maxHeight: 260)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))
                        } label: {
                            Text(tr("common.details", "Details"))
                                .font(.callout.weight(.medium))
                        }
                    }
                } else if model.starting != nil {
                    StartingCard()
                    if !model.waiting.isEmpty {
                        GameList(title: tr("activity.queue", "Queue"), games: model.waiting)
                    }
                } else {
                    ContentUnavailableView(tr("activity.noBuildYet", "No build yet"), systemImage: "hammer",
                                           description: Text(tr("activity.buildsShowHereWhileThey", "Builds show here while they run, and what they did after.")))
                        .frame(minHeight: 300)
                }
                NightlyCard()
            }
            .padding(28)
        }
    }

    private var subtitle: String {
        guard let status = model.status else { return tr("activity.nothingRunning", "Nothing running") }
        if status.running == true {
            let left = model.waiting.count + status.current.count
            return (left == 1 ? trf("activity.gamesToGo.one", "%@ game to go", "\(left)") : trf("activity.gamesToGo", "%@ games to go", "\(left)"))
                + tr("activity.macStaysAwake", " · the Mac stays awake")
        }
        if let ended = status.endedDate { return tr("activity.lastBatch2", "Last batch ") + Format.relative(ended) }
        return tr("activity.nothingRunning", "Nothing running")
    }
}

/// The game building now, with a button that stops it alone when other
/// games are in the batch.
struct CurrentCard: View {
    @EnvironmentObject private var model: AppModel
    let progress: GameProgress
    /// The batch's only game left: the page's Stop stops it.
    var alone = true

    var body: some View {
        Card(padding: 20) {
            HStack(alignment: .top, spacing: 20) {
                if let game = model.game(progress.titleID) {
                    CoverView(game: game)
                        .frame(width: 110)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(progress.name)
                            .font(.title2.weight(.bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !alone {
                            let stopping = model.stopping(progress.titleID)
                            Button {
                                model.takeOut(progress.titleID)
                            } label: {
                                Label(stopping ? tr("common.stopping", "Stopping…") : tr("activity.stopThisGame", "Stop this game"), systemImage: "stop.circle")
                            }
                            .buttonStyle(.borderless)
                            .disabled(stopping)
                            .help(tr("activity.stopsThisGamesBuildThe", "Stops this game’s build: the games waiting are built after it."))
                        }
                    }
                    // What it makes, and the part it makes now.
                    if let targets = model.targets(progress) {
                        TargetLabel(targets: targets)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Theme.indigo)
                    }
                    Text(stageText(progress.stage) + (progress.k.flatMap { k in progress.n.map { " · \(k)/\($0)" } } ?? ""))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    ProgressView(value: progress.overall ?? progress.frac ?? 0)
                        .progressViewStyle(.linear)
                        .tint(Theme.indigo)
                    HStack {
                        Text(Format.percent(progress.overall ?? progress.frac ?? 0))
                            .font(.callout.monospacedDigit().weight(.semibold))
                        Spacer()
                        if let eta = progress.eta, eta > 0 {
                            Text(trf("common.aboutLeft", "about %@ left", "\(Format.duration(eta))"))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else if let started = progress.startedDate {
                            Text(tr("activity.started", "started ") + Format.relative(started))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let step = progress.step, !step.isEmpty {
                        Text(step)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    if let note = progress.note ?? progress.message, !note.isEmpty {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
        }
    }
}

/// A batch asked for, until it runs: a moment, or as long as the app's look
/// at nxnative, or a clean, holds the batch lock, which the batch waits for.
struct StartingCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Card {
            HStack(spacing: 12) {
                ProgressView().controlSize(.small)
                Text(text)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var text: String {
        if model.checking {
            return tr("activity.checkingNxnativeAndYourGames", "Checking nxnative and your games first: the batch starts as soon as that is done…")
        }
        if model.cleaning {
            return tr("activity.freeingSpaceFirstTheBatch", "Freeing space first: the batch starts as soon as that is done…")
        }
        return tr("common.starting", "Starting…")
    }
}

/// What the last batch did, in one line; when a game of it still waits for
/// other prod.keys, the way to choose them (Refusals.swift).
struct LastBatchCard: View {
    @EnvironmentObject private var model: AppModel
    let status: BatchStatus

    var body: some View {
        let built = status.games.filter { $0.state == "built" }.count
        let failed = status.games.filter { $0.state == "failed" }.count
        let skipped = status.leftAside.count
        // A batch whose games were all stopped one by one stopped too.
        let stopped = status.state == "stopped" || (built == 0 && failed == 0 && status.games.contains { $0.state == "stopped" })
        Card {
            HStack(spacing: 14) {
                Image(systemName: status.wentWrong ? "exclamationmark.triangle.fill" : stopped ? "stop.circle.fill" : "checkmark.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(status.wentWrong ? Color.orange : stopped ? Color.secondary : Color.green)
                VStack(alignment: .leading, spacing: 4) {
                    Text(headline(built: built, failed: failed, skipped: skipped, stopped: stopped))
                        .font(.headline)
                    if let error = status.error, !error.isEmpty {
                        Text(error)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    } else if let ended = status.endedDate {
                        Text(Format.date(ended))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                if status.games.contains(where: { model.game($0.titleID)?.wantsKeys(haveKeys: model.haveKeys) == true }) {
                    Spacer(minLength: 12)
                    Button(tr("gameDetail.chooseProdKeys", "Choose prod.keys…")) { model.chooseKeys() }
                        .controlSize(.large)
                }
            }
        }
    }

    private func headline(built: Int, failed: Int, skipped: Int, stopped: Bool) -> String {
        if status.state == "failed" { return tr("activity.batchCouldNotRun", "The batch could not run") }
        if stopped { return tr("activity.stopped", "Stopped") + (built > 0 ? (built == 1 ? trf("activity.afterGames.one", " after %@ game", "\(built)") : trf("activity.afterGames", " after %@ games", "\(built)")) : "") }
        if built == 0 && failed == 0 && skipped == 0 { return tr("activity.nothingWasDue", "Nothing was due") }
        var parts: [String] = []
        if built > 0 { parts.append((built == 1 ? trf("activity.built.one", "%@ built", "\(built)") : trf("activity.built", "%@ built", "\(built)"))) }
        if failed > 0 { parts.append((failed == 1 ? trf("activity.failed.one", "%@ failed", "\(failed)") : trf("activity.failed", "%@ failed", "\(failed)"))) }
        if skipped > 0 { parts.append((skipped == 1 ? trf("activity.leftAside.one", "%@ skipped", "\(skipped)") : trf("activity.leftAside", "%@ skipped", "\(skipped)"))) }
        return parts.joined(separator: ", ")
    }
}

/// Games of a batch, with how each went, and a button that takes each out
/// of the queue when REMOVE is given.
struct GameList: View {
    @EnvironmentObject private var model: AppModel
    let title: String
    let games: [GameProgress]
    var remove: (@MainActor (String) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(games.enumerated()), id: \.element.titleID) { index, game in
                        if index > 0 { Divider().padding(.leading, 52) }
                        row(game)
                    }
                }
            }
        }
    }

    private func row(_ game: GameProgress) -> some View {
        HStack(spacing: 12) {
            if let found = model.game(game.titleID) {
                CoverView(game: found)
                    .frame(width: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 5).fill(Theme.gradient).frame(width: 32, height: 43)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(game.name)
                    .font(.callout.weight(.medium))
                // Waiting its turn: what its build makes.
                if game.state == "queued", let targets = model.targets(game) {
                    TargetLabel(targets: targets)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                // Why it failed, or was skipped (a full disk, no room, no
                // keys), and what to do, at the end of the longest words.
                if let error = game.shownError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(6)
                }
                // Its IPA built, its app for this Mac not.
                if let error = game.shownMacError {
                    Text(tr("activity.macApp", "Mac app: ") + error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(6)
                }
                if let commit = game.crashingCommit {
                    // This game alone, the others from the newest (decision 255).
                    Text(trf("activity.fromNxnativeTheLastCommitKnown", "From nxnative %@, the last commit known to run it: the newest crashes it as it starts for now", "\(commit.prefix(8))"))
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                } else if let commit = game.splitCommit {
                    // This game alone, the others from the newest (decision 133).
                    Text(trf("activity.fromNxnativeFromBeforeNxnative", "From nxnative %@, from before nxnative changed how it reads shaders: the newest reads this game’s otherwise than its profile for now", "\(commit.prefix(8))"))
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                } else if let commit = game.fallbackCommit {
                    Text(trf("activity.fromNxnativeTheLastCommit", "From nxnative %@, the last commit that built: the newest does not build for now", "\(commit.prefix(8))"))
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
            Spacer()
            Text(stateText(game))
                .font(.callout)
                .foregroundStyle(stateColor(game))
            if let log = game.log, !log.isEmpty, game.state == "failed" {
                Button {
                    model.open(log)
                } label: {
                    Image(systemName: "doc.text.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help(tr("common.openItsLog", "Open its log"))
            } else if let log = game.macLog, !log.isEmpty, game.mac == "failed" {
                Button {
                    model.open(log)
                } label: {
                    Image(systemName: "doc.text.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help(tr("activity.openTheLogOfIts", "Open the log of its Mac app"))
            }
            if let remove, game.state == "queued" {
                Button {
                    remove(game.titleID)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .buttonStyle(.borderless)
                .disabled(!model.canTakeOut(game.titleID))
                .help(tr("common.removeFromTheQueue", "Remove from the queue"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// How it went, and what for (decision 127): its IPA, for the iPhone,
    /// its app for this Mac, or both; the IPA built and its Mac app not, the
    /// line under its name says why.
    private func stateText(_ game: GameProgress) -> String {
        switch game.state {
        case "built" where game.mac == "built":
            // Its IPA and its Mac app, or its Mac app alone.
            let seconds = (game.macOnly == true ? 0 : game.duration ?? 0) + (game.macDuration ?? 0)
            return (game.macOnly == true ? tr("activity.builtForThisMac", "Built for this Mac")
                : tr("activity.builtForTheIphoneAnd", "Built for the iPhone and this Mac"))
                + (seconds > 0 ? " · " + Format.duration(seconds) : "")
        case "built": return tr("activity.builtForTheIphone", "Built for the iPhone") + (game.duration.map { " · " + Format.duration($0) } ?? "")
        // Its IPA, or its app for this Mac alone: its Mac app is built after
        // its IPA, never without it.
        case "failed": return game.macOnly == true ? tr("activity.failedForThisMac", "Failed for this Mac") : tr("activity.failedForTheIphone", "Failed for the iPhone")
        case "stopped": return tr("activity.stopped2", "Stopped")
        case "skipped": return tr("activity.skipped", "Skipped")
        case "queued": return tr("activity.waiting", "Waiting")
        case "building": return tr("common.building", "Building")
        default: return game.state
        }
    }

    private func stateColor(_ game: GameProgress) -> Color {
        switch game.state {
        case "built": return .green
        case "failed": return .red
        default: return .secondary
        }
    }
}

/// The nightly run, on or off, and its hour.
struct NightlyCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let config = model.config {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "moon.stars.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.gradient)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("common.buildAtNight", "Build at night"))
                            .font(.headline)
                        Text(config.schedule
                             ? trf("activity.everyNightAtWhatIs", "Every night at %@, what is due is built, even with the app closed.", "\(Format.time(hour: config.scheduleHour, minute: config.scheduleMinute))")
                             : tr("activity.offGamesAreBuiltWhen", "Off: games are built when you ask."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(get: { config.schedule }, set: { on in model.update { $0.schedule = on } }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
        }
    }
}
