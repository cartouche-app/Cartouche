//
//  NupCheckCard.swift
//  Cartouche Builder
//
//  A NUP's check on its game's sheet (decision 202): read whole in the
//  background before it is built, each of its files against its size and
//  SHA-256, by nxnative's pack_nup.py. Waiting, being read, sound, damaged
//  (not built until the file changes: what to do, how many files, its log
//  and the file in the Finder) or not told (built anyway, read again
//  later). Of a game split over several (decision 277), the one that
//  matters most, named: each is read on its own.
//

import BuilderKit
import SwiftUI

struct NupCheckCard: View {
    @EnvironmentObject private var model: AppModel
    let game: Game
    let check: NupCheck

    var body: some View {
        GameDetailView.SheetPart(title: game.inSeveralNups ? tr("nupCheckCard.itsNups", "Its NUPs") : tr("nupCheckCard.itsNup", "Its NUP"),
                                 trailing: check.date.map { Format.relative($0) } ?? "") {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(headline)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    if check.state == .checking {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: symbol).foregroundStyle(color)
                    }
                }
                .font(.callout.weight(.medium))
                // Which one it is of: the headline of a damaged one says it.
                if let name = check.nupName, check.state != .damaged, check.state != .sound {
                    Text(name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !explanation.isEmpty {
                    Text(explanation)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if check.state == .damaged || check.state == .sound {
                    Divider()
                    if check.files > 0 {
                        Fact(tr("nupCheckCard.files", "Files"), "\(check.files)")
                    }
                    if check.state == .damaged {
                        Fact(tr("nupCheckCard.damaged", "Damaged"), check.files > 0 ? "\(check.damaged)" : tr("nupCheckCard.itsTableOfContents", "its table of contents"))
                    }
                    if let date = check.date {
                        Fact(tr("nupCheckCard.checked", "Checked"), Format.date(date))
                    }
                    if let commit = check.commit, !commit.isEmpty {
                        Fact("nxnative", String(commit.prefix(12)), link: model.library?.engine?.page(of: commit))
                    }
                }
                // Side by side, or one under the other in a narrow sheet,
                // never cut.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Spacer()
                        buttons
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        buttons
                    }
                }
                .controlSize(.small)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if let log = check.log, !log.isEmpty, !check.pending {
            Button(tr("common.openItsLog", "Open its log")) { model.open(log) }
                .fixedSize()
        }
        if check.state == .damaged, let file = [check.nup, game.source].compactMap({ $0 }).first(where: { !$0.isEmpty }) {
            Button(tr("common.showInTheFinder", "Show in the Finder")) { model.reveal(file) }
                .fixedSize()
        }
    }

    private var headline: String {
        switch check.state {
        case .waiting: return tr("nupCheckCard.readBeforeItIsBuilt", "Read before it is built")
        case .checking: return tr("nupCheckCard.beingReadNow", "Being read now…")
        case .sound: return tr("nupCheckCard.everyFileMatches", "Every file matches")
        case .damaged:
            guard let name = check.nupName else { return reasonText("damaged") }
            return trf("nupCheckCard.copyItAgain", "Damaged file: copy %@ again or make it again", "\(name)")
        case .unknown: return tr("nupCheckCard.couldNotBeChecked", "Could not be checked")
        }
    }

    private var explanation: String {
        switch check.state {
        case .waiting, .checking:
            return tr("nupCheckCard.inTheBackgroundEachOf", "In the background, each of its files against its size and SHA-256, while no build runs. A damaged NUP is not built.")
        case .sound:
            return ""
        case .damaged:
            let again = tr("nupCheckCard.itIsCheckedAgainOnce", "It is checked again once the file changes, then built.")
            guard check.files > 0, check.damaged > 0 else {
                guard check.nupName == nil else {
                    return tr("nupCheckCard.itIsCutShort", "It is cut short, or its table of contents does not match it (copied or downloaded partly?), and nxnative would stop on it. ") + again
                }
                return tr("nupCheckCard.itsNupIsCutShort", "Its NUP is cut short, or its table of contents does not match it (copied or downloaded partly?), and nxnative would stop on it. ") + again
            }
            guard check.damaged > 1 else {
                return trf("nupCheckCard.ofItsFilesAreNot.one", "1 of its %@ files is not the one it says it holds, and nxnative would stop on it. ", "\(check.files)") + again
            }
            return trf("nupCheckCard.ofItsFilesAreNot", "%@ of its %@ files are not the ones it says it holds, and nxnative would stop on them. ", "\(check.damaged)", "\(check.files)") + again
        case .unknown:
            return tr("nupCheckCard.itIsBuiltAnywayAnd", "It is built anyway, and read again later.")
        }
    }

    private var symbol: String {
        switch check.state {
        case .waiting: return "clock"
        case .checking: return "magnifyingglass"
        case .sound: return "checkmark.seal.fill"
        case .damaged: return "exclamationmark.triangle.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    private var color: Color {
        switch check.state {
        case .sound: return .green
        case .damaged: return .red
        default: return .secondary
        }
    }
}
