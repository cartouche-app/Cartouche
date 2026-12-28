//
//  GameActions.swift
//  Cartouche Builder
//
//  What a game's sheet does first: build the game, add it to the batch
//  running or take it out of it, or stop its build alone; and follow it, so
//  that it is rebuilt when nxnative improves it. Side by side, or one under
//  the other where the words of both do not fit: *Construire à nouveau* in
//  French, or German's words for the queue, are cut beside the switch. The
//  layout check (LayoutCheck.swift) holds each button to the sheet's width.
//

import BuilderKit
import SwiftUI

struct GameActions: View {
    let game: Game

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                GameBuildButton(game: game)
                GameFollowSwitch(game: game)
            }
            VStack(spacing: 10) {
                GameBuildButton(game: game)
                GameFollowSwitch(game: game, across: true)
            }
        }
    }
}

/// What can be done now with a game's build.
struct GameBuildButton: View {
    @EnvironmentObject private var model: AppModel
    let game: Game

    var body: some View {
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
    }
}

/// Whether a game is rebuilt when nxnative improves it.
struct GameFollowSwitch: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    /// On a line of its own, its switch at the line's end, as those of the
    /// platforms under it.
    var across = false

    var body: some View {
        Toggle(isOn: Binding(get: { game.followed }, set: { model.follow(game, $0) })) {
            Text(tr("common.follow", "Follow"))
                .frame(maxWidth: across ? .infinity : nil, alignment: .leading)
        }
        .toggleStyle(.switch)
        .help(tr("gameDetail.followedGameIsRebuiltWhen", "A followed game is rebuilt when nxnative improves it."))
    }
}
