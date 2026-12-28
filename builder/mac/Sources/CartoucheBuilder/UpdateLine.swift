//
//  UpdateLine.swift
//  Cartouche Builder
//
//  The app's own update once it is ready, on one line at the bottom of the
//  window, under the console as under the builder's pages, for a player who
//  never closes the window, nor looks where alone it was said: the settings,
//  the console's System page and the menu bar (decision 252). It says what
//  the update waits for (UpdateNotice), with what is new in it, Restart, and
//  the way to put it off until the next day.
//

import BuilderKit
import SwiftUI

/// The line, or nothing. Its text takes a second line where the window is
/// narrow, and never sets the window's least size, as a banner's does not
/// (BannerView).
struct UpdateLine: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var updater: Updater

    var body: some View {
        if let notice = updater.notice {
            VStack(spacing: 0) {
                Divider()
                HStack(spacing: 10) {
                    mark(notice)
                    Text(notice.words)
                        .font(.callout)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    buttons(notice)
                }
                .controlSize(.small)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            // No further than the line: the page's column goes on under the
            // sidebar, and a background with it.
            .background(Theme.indigo.opacity(0.12), ignoresSafeAreaEdges: [])
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    @ViewBuilder private func mark(_ notice: UpdateNotice) -> some View {
        switch notice {
        case .ready:
            Image(systemName: "arrow.down.circle.fill")
                .font(.title3)
                .foregroundStyle(Theme.indigo)
        case .installing:
            ProgressView()
        }
    }

    @ViewBuilder private func buttons(_ notice: UpdateNotice) -> some View {
        if case let .ready(release, wait) = notice {
            Link(tr("settings.whatsNew", "What’s new"), destination: release.page)
                .font(.callout)
            Button(tr("updateLine.restartCartouche", "Restart Cartouche")) { restart() }
                .disabled(wait == .build)
            Button { updater.closeLine() } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help(tr("setupAssistant.later", "Later"))
            .accessibilityLabel(tr("setupAssistant.later", "Later"))
        }
    }

    /// The new version in place of this one, which opens again; or why not,
    /// above the page, as the line goes with the update.
    private func restart() {
        Task {
            guard await !updater.install(relaunch: true), case let .failed(reason) = updater.state else { return }
            model.banner = Banner(kind: .error, text: reason, problem: updater.problem)
        }
    }
}
