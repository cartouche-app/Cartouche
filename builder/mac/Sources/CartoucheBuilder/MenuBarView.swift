//
//  MenuBarView.swift
//  Cartouche Builder
//
//  The item in the menu bar, there while the window is closed: what is
//  being built and how far it is, the games nxnative improved with the
//  button that rebuilds them, or adds them to the build running, the
//  update that waits, and the way back to the window, on Cartouche's
//  console or on the builder. Its label opens the window again when the
//  app asks for it (a notification clicked while the window is closed).
//

import AppKit
import BuilderKit
import CartoucheCore
import SwiftUI

struct MenuBarLabel: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: model.isBuilding ? "hammer.fill" : "gamecontroller.fill")
            if let percent = buildingPercent {
                Text(percent)
                    .monospacedDigit()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openMainWindow)) { _ in
            openWindow(id: AppModel.mainWindow)
            NSApp.activate()
        }
    }

    private var buildingPercent: String? {
        guard model.isBuilding, let current = model.status?.current.first, let fraction = current.overall ?? current.frac else { return nil }
        return Format.percent(fraction)
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var updater: Updater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if model.isBuilding {
                building
            }
            if !model.dueOutsideBatch.isEmpty {
                improved(model.dueOutsideBatch)
            }
            if model.library?.games.contains(where: { model.canPlay($0) }) == true {
                MacPlayMenu(games: model.macGames)
            }
            if case let .ready(release) = updater.state {
                updateReady(release)
            }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 330)
    }

    private var header: some View {
        HStack(spacing: 10) {
            AppIconView()
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(AppName.name)
                    .font(.headline)
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            if model.checking {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    private var summary: String {
        if model.isBuilding {
            let left = model.waiting.count + (model.status?.current.count ?? 0)
            return left > 1 ? trf("menuBar.buildingGamesToGo", "Building: %@ games to go", "\(left)") : tr("menuBar.buildingAGame", "Building a game")
        }
        if model.engine == nil || !model.setup.ready {
            return tr("menuBar.thisMacsToolsAreNot", "This Mac’s tools are not all there yet")
        }
        let due = model.library?.due.count ?? 0
        if due > 0 {
            return due == 1 ? tr("menuBar.1GameToRebuild", "1 game to rebuild") : trf("menuBar.gamesToRebuild", "%@ games to rebuild", "\(due)")
        }
        if let checked = model.library?.checked.flatMap(ISODate.parse) {
            return tr("menuBar.everythingIsUpToDate", "Everything is up to date, checked ") + Format.relative(checked)
        }
        return tr("menuBar.everythingIsUpToDate2", "Everything is up to date")
    }

    @ViewBuilder private var building: some View {
        if model.status?.running != true {
            // The batch asked for, until it runs.
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(model.checking ? tr("menuBar.checkingNxnativeFirst", "Checking nxnative first…") : tr("common.starting", "Starting…"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else if let status = model.status {
            ForEach(status.current, id: \.titleID) { progress in
                HStack(spacing: 10) {
                    cover(progress.titleID)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(progress.name)
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                        // What it makes, and the part it makes now.
                        if let targets = model.targets(progress) {
                            TargetLabel(targets: targets)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.indigo)
                                .lineLimit(1)
                        }
                        Text(stageText(progress.stage))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        ProgressView(value: progress.overall ?? progress.frac ?? 0)
                            .controlSize(.small)
                    }
                }
            }
        }
        HStack {
            if let eta = model.status?.current.first?.eta, eta > 0 {
                Text(trf("common.aboutLeft", "about %@ left", "\(Format.duration(eta))"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(model.stopsSeveral ? tr("common.stopAll", "Stop all") : tr("common.stop", "Stop")) { model.stop() }
                .controlSize(.small)
        }
    }

    private func improved(_ due: [Game]) -> some View {
        let first = FirstFew.shown(of: due.count, most: 3)
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(due.prefix(first)) { game in
                Button {
                    model.section = .library
                    model.selection = game.titleID
                    show(.builder)
                } label: {
                    HStack(spacing: 10) {
                        cover(game.titleID)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.name)
                                .font(.callout.weight(.medium))
                                .lineLimit(1)
                            let look = GameLook(game, progress: nil)
                            Text(look.text)
                                .font(.caption)
                                .foregroundStyle(look.color)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if due.count > first {
                Text(trf("menuBar.andMore", "and %@ more", "\(due.count - first)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button {
                model.build()
            } label: {
                if model.isBuilding {
                    Label(due.count == 1 ? tr("common.addItToTheQueue", "Add it to the queue") : trf("menuBar.addThemToTheQueue", "Add them to the queue (%@)", "\(due.count)"),
                          systemImage: "text.badge.plus")
                        .frame(maxWidth: .infinity)
                } else {
                    Label(due.count == 1 ? tr("menuBar.rebuildIt", "Rebuild it") : trf("menuBar.rebuildThem", "Rebuild them (%@)", "\(due.count)"),
                          systemImage: "sparkles")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(!model.canBuild)
        }
    }

    private func updateReady(_ release: BuilderRelease) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.indigo)
            Text(trf("menuBar.versionIsReady", "Version %@ is ready", "\(release.version)"))
                .font(.callout)
            Spacer(minLength: 0)
            Button(tr("menuBar.restart", "Restart")) {
                Task { await updater.install(relaunch: true) }
            }
            .controlSize(.small)
            .disabled(model.isBuilding)
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button(tr("menuBar.openTheConsole", "Open the console")) { show(.console) }
                .keyboardShortcut("o")
            Button(AppInterface.builder.title) { show(.builder) }
            Spacer()
            Button {
                Task { await model.refreshLibrary(update: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help(tr("common.checkNxnativeNow", "Check nxnative now"))
            .disabled(model.engine == nil || model.checking)
            SettingsLink {
                Image(systemName: "gearshape")
            }
            .help(tr("menuBar.settings", "Settings"))
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .help(tr("menuBar.quitCartouche", "Quit Cartouche"))
        }
        .buttonStyle(.borderless)
    }

    private func cover(_ titleID: String) -> some View {
        Group {
            if let game = model.game(titleID) {
                CoverView(game: game)
            } else {
                Theme.gradient
            }
        }
        .frame(width: 36, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    /// The window, on INTERFACE.
    private func show(_ interface: AppInterface) {
        model.show(interface)
        openWindow(id: AppModel.mainWindow)
        NSApp.activate()
    }
}

/// The games of this Mac, in the menu bar: the one playing, and a menu to
/// play one.
struct MacPlayMenu: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var games: MacGames

    var body: some View {
        let playable = (model.library?.games ?? []).filter { model.canPlay($0) }.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        HStack(spacing: 8) {
            if let playing = games.playing.values.sorted(by: { $0.started < $1.started }).first {
                Image(systemName: "gamecontroller.fill")
                    .foregroundStyle(Theme.indigo)
                Text(trf("menuBar.playing", "Playing %@", "\(playing.app.name)"))
                    .font(.caption)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else {
                Image(systemName: "macbook")
                    .foregroundStyle(.secondary)
                Text(tr("common.playOnThisMac", "Play on this Mac"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Menu {
                ForEach(playable) { game in
                    Button(game.name) { model.play(game) }
                }
            } label: {
                Label(tr("menuBar.play", "Play"), systemImage: "play.fill")
            }
            .menuStyle(.button)
            .controlSize(.small)
            .fixedSize()
        }
    }
}
