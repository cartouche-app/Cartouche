//
//  HandmadeBuild.swift
//  Cartouche Builder
//
//  What a game's sheet says of a build the player made with nxnative's own
//  commands, in Terminal (decision 209, Handmade.swift): that it was made
//  there, the file beside the game's, which stays as it is, and, while it
//  goes to the games folder, the copy under way, or why it waits.
//

import BuilderKit
import SwiftUI

/// Where a build comes from, made with nxnative's commands: the file beside
/// the game's, which the Finder shows when it is not the one above.
struct HandmadeOrigin: View {
    @EnvironmentObject private var model: AppModel
    let source: String
    var reveal = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(tr("handmade.madeWithNxnativesCommands", "Made with nxnative’s commands, in Terminal"), systemImage: "terminal")
                .font(.callout)
            Text((source as NSString).abbreviatingWithTildeInPath)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            if reveal {
                Button(tr("handmade.showTheOriginal", "Show the original")) { model.reveal(source) }
                    .controlSize(.small)
            }
        }
    }
}

/// A build made with nxnative's commands on its way to the games folder:
/// copied now, or why it waits.
struct HandmadeTakeIn: View {
    let made: GameHandmade.Made
    let copying: Bool
    /// Its Mac app, else its IPA.
    let app: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if copying {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: waits ? "exclamationmark.triangle.fill" : "clock")
                    .foregroundStyle(waits ? Color.orange : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(.callout)
                    .foregroundStyle(waits ? Color.primary : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if failed {
                    ReportButton { BuilderProblem(text, title: tr("handmade.madeWithNxnativesCommands", "Made with nxnative’s commands, in Terminal"),
                                                  step: app ? "copy of a Mac app" : "copy of an IPA") }
                        .controlSize(.small)
                }
            }
        }
    }

    /// The last copy did not end there.
    private var waits: Bool { !copying && made.last != nil }

    /// It failed, not for want of room nor because the game is open, which
    /// the player settles.
    private var failed: Bool { !copying && made.last?.result == "failed" }

    private var text: String {
        if copying {
            return app ? tr("handmade.itsAppGoesToTheGamesFolder", "Its app goes to the games folder now…")
                       : tr("handmade.itsIpaGoesToTheGamesFolder", "Its IPA goes to the games folder now…")
        }
        guard let last = made.last else {
            return tr("handmade.goesToTheGamesFolderInAMoment", "Goes to the games folder in a moment, for your iPhones and this Mac.")
        }
        switch last.result {
        case "no_room":
            let needed = last.needed ?? 0, free = last.free ?? 0
            return trf("handmade.notEnoughRoomInTheGamesFolder", "Not enough room in the games folder: %@ GB needed, %@ GB free. Copied once there is.",
                       "\(needed)", "\(free)")
        case "open":
            return tr("handmade.theGameIsOpenFromItsApp", "The game is open from its app in the games folder: copied once you quit it.")
        default:
            let error = last.error ?? ""
            return trf("handmade.theCopyToTheGamesFolderFailed", "The copy to the games folder failed (%@): tried again at the next look.", "\(error)")
        }
    }
}

/// Its Mac app made with nxnative's commands, not in the games folder yet,
/// nor on this Mac: what it is, where, and the copy.
struct HandmadeApp: View {
    @EnvironmentObject private var model: AppModel
    let made: GameHandmade.Made
    let copying: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Fact(tr("gameDetail.built2", "Built"), made.date.map { Format.date($0) } ?? made.builtAt)
            if !made.commit.isEmpty {
                Fact("nxnative", String(made.commit.prefix(12)), link: model.library?.engine?.page(of: made.commit))
            }
            HandmadeOrigin(source: made.path)
            HandmadeTakeIn(made: made, copying: copying, app: true)
        }
    }
}
