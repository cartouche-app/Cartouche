//
//  BridgeView.swift
//  Cartouche Builder
//
//  The bridge to Cartouche on the iPhone: on, this Mac is a storage place
//  Cartouche can add, its games folder (on the Mac or the NAS) and a saves
//  folder. An iPhone pairs once, with a code shown on both screens. The
//  games played on this Mac keep their saves in step with the iPhone's in
//  that saves folder, or in Cartouche's saves folder on a share, which the
//  page finds on the shares mounted here; or in the saves folder the player
//  chose on the iPhone, when it is on one of their connections, which the
//  page then shows in its place. The games folder chosen on the iPhone,
//  when it is on one of their connections, the page shows too: the
//  Builder sends its games there (IPhoneGames.swift), how many went, the
//  one going, or why none goes. With Tailscale, which the player
//  installs apart on this Mac and on the iPhone, the paired iPhones reach
//  this Mac away from home too: the page says whether it is on, and this
//  Mac's address there, by which an iPhone pairs when Bonjour cannot see
//  the Mac (CartoucheTailscale.swift). Under the switch, whether the
//  bridge is on or not, this Mac renews Cartouche on the iPhones it
//  reaches (RenewalView.swift, decision 165).
//

import BuilderKit
import CartoucheCore
import SwiftUI

struct BridgeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var bridge: BridgeController
    /// Cartouche's saves folders on the shares mounted on this Mac.
    @State private var found: [URL] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(title: "iPhone", subtitle: tr("bridge.cartoucheReadsItsGamesFrom", "Cartouche reads its games from this Mac"))
                switchCard
                // On or off, the bridge: the cable or the Wi-Fi is enough.
                RenewalSection(renewals: model.renewals)
                if bridge.enabled {
                    howTo
                    tailscale
                    folders
                    devices
                }
                macSaves
                IPhoneGamesSection(games: model.iPhoneGames)
            }
            .padding(28)
        }
        .task {
            guard !model.sample else { return }
            // A share that does not answer must not hold the window.
            found = await Task.detached(priority: .utility) { MacSavesFolder.found() }.value
        }
    }

    /// The saves of the games played on this Mac: kept in step with the
    /// iPhone's, or not, and where.
    private var macSaves: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("bridge.gamesPlayedOnThisMac", "Games played on this Mac").uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    Toggle(isOn: Binding(get: { AppSettings.macSaves }, set: { model.setMacSaves($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("bridge.keepTheirSavesWithThe", "Keep their saves with the iPhone’s"))
                                .font(.callout.weight(.medium))
                            Text(tr("bridge.beforeEachGameTheNewest", "Before each game, the newest copy comes from the saves folder; this Mac’s go there a few seconds after the game saves, as Cartouche does on the iPhone."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .toggleStyle(.switch)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 12)
                    if let place = model.macGames.folder, let connection = place.connection {
                        // The iPhone's, on one of the player's connections:
                        // chosen there, or on the console's Storage page.
                        let name = ConsoleLink.connectionName(connection) ?? tr("bridge.itsConnection", "its connection")
                        FolderRow(symbol: "externaldrive.connected.to.line.below", title: tr("bridge.savesFolder", "Saves folder"),
                                  path: place.path.isEmpty ? name : name + " › " + place.path.split(separator: "/").joined(separator: " › "),
                                  note: trf("bridge.iphonesChosenOnItOr", "The iPhone’s, chosen on it or on the console’s Storage page: this Mac reaches it through the same connection, “%@”.", "\(name)")) {
                            EmptyView()
                        }
                    } else {
                        FolderRow(symbol: "externaldrive.badge.icloud", title: tr("bridge.savesFolder", "Saves folder"), path: bridge.saves.path,
                                  note: bridge.savesIsDefault ? tr("bridge.inCartouchesFolder", "In Cartouche’s folder") : nil) {
                            Button(tr("common.change", "Change…")) {
                                if let url = FolderPicker.choose(title: tr("bridge.whereTheSavesGo", "Where the saves go"), directory: bridge.saves) {
                                    bridge.setSaves(url)
                                }
                            }
                            .controlSize(.small)
                        }
                    }
                    if model.macGames.folder?.connection == nil,
                       let share = found.first(where: { $0.standardizedFileURL != bridge.saves.standardizedFileURL }) {
                        Divider().padding(.leading, 48)
                        let volume = share.pathComponents.count > 2 ? share.pathComponents[2] : share.lastPathComponent
                        FolderRow(symbol: "server.rack", title: trf("bridge.cartouchesSavesFoundOn", "Cartouche’s saves found on “%@”", "\(volume)"),
                                  path: share.path,
                                  note: tr("bridge.iphoneKeepsItsCopiesThere", "The iPhone keeps its copies there: use it, for this Mac’s saves to meet them.")) {
                            Button(tr("bridge.useIt", "Use it")) { bridge.setSaves(share) }
                                .controlSize(.small)
                        }
                    }
                }
            }
        }
    }

    private var switchCard: some View {
        Card(padding: 20) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Theme.gradient)
                        .frame(width: 52, height: 52)
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("common.shareWithCartoucheOnThe", "Share with Cartouche on the iPhone"))
                        .font(.headline)
                    Text(stateText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if bridge.enabled, let problem = bridge.problem {
                        ReportButton { problem }
                            .controlSize(.small)
                    }
                }
                Spacer()
                Toggle("", isOn: Binding(get: { bridge.enabled }, set: { bridge.setEnabled($0) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.large)
            }
        }
    }

    private var stateText: String {
        guard bridge.enabled else {
            return tr("bridge.offOnTheIphoneFinds", "Off. On, the iPhone finds this Mac on your Wi-Fi or through its cable, and installs games from it, encrypted on the way, once paired.")
        }
        switch bridge.state {
        case .stopped, .starting: return tr("common.starting", "Starting…")
        case .running:
            return trf("bridge.visibleOnYourNetworkAs", "Visible on your network as “%@”, and to an iPhone plugged into this Mac.", "\(bridge.name)")
                + (bridge.connected.isEmpty ? "" : tr("bridge.iphoneIsConnectedTheMac", " An iPhone is connected: the Mac stays awake."))
        case let .failed(error):
            return tr("bridge.couldNotStart", "Could not start: ") + error
        }
    }

    private var howTo: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("bridge.onTheIphone", "On the iPhone"))
                    .font(.headline)
                Step(number: 1, text: tr("bridge.openCartoucheThenSystemStorage", "Open Cartouche, then System › Storage › Add your Mac."))
                Step(number: 2, text: trf("bridge.chooseUnderMacsNearbyWith", "Choose “%@” under Macs nearby, with the iPhone plugged into this Mac by a cable, or on the same Wi-Fi.", "\(bridge.name)"))
                Step(number: 3, text: tr("bridge.codeShowsOnBothScreens", "A code shows on both screens: allow the iPhone here if they are the same."))
            }
        }
    }

    /// Tailscale on this Mac: on, its address in the player's tailnet,
    /// which the paired iPhones learn and try away from home, and by which
    /// one pairs from afar; off, where to get it.
    private var tailscale: some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "network")
                    .font(.title3)
                    .frame(width: 24)
                    .foregroundStyle(bridge.tailnet.isEmpty ? Theme.indigo : Color.green)
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("bridge.awayFromHomeWithTailscale", "Away from home, with Tailscale"))
                        .font(.headline)
                    if let address = bridge.tailnet.first {
                        Text(tr("bridge.tailscaleIsOnHereThe", "Tailscale is on here: the paired iPhones learn this Mac’s Tailscale address, and reach it there away from home when Tailscale is on. An iPhone away from home pairs by this address, under Add your Mac."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(address)
                            .font(.callout.monospaced().weight(.medium))
                            .textSelection(.enabled)
                    } else {
                        Text(tr("bridge.installTailscaleOnThisMac", "Install Tailscale on this Mac and on the iPhone, signed in to the same account: the iPhone then reaches this Mac away from home too."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Link(tr("bridge.downloadTailscaleForMac", "Download Tailscale for Mac"), destination: CartoucheTailscale.macDownload)
                            .font(.callout)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var folders: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("bridge.whatTheIphoneSees", "What the iPhone sees").uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                VStack(spacing: 0) {
                    FolderRow(symbol: "gamecontroller", title: tr("common.games", "Games"),
                              path: bridge.games?.path ?? tr("bridge.chooseAGamesFolderIn", "Choose a games folder in the settings"),
                              note: model.library?.folders?.games?.isShare == true ? tr("bridge.onYourNasThroughThis", "On your NAS, through this Mac") : nil) {
                        EmptyView()
                    }
                    Divider().padding(.leading, 48)
                    FolderRow(symbol: "externaldrive.badge.icloud", title: tr("bridge.saves", "Saves"), path: bridge.saves.path,
                              note: bridge.savesIsDefault ? tr("bridge.inCartouchesFolder", "In Cartouche’s folder") : nil) {
                        Button(tr("common.change", "Change…")) {
                            if let url = FolderPicker.choose(title: tr("bridge.whereTheIphonesSavesGo", "Where the iPhone’s saves go"), directory: bridge.saves) {
                                bridge.setSaves(url)
                            }
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private var devices: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("bridge.pairedIphones", "Paired iPhones").uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Card(padding: 6) {
                if bridge.devices.isEmpty {
                    Text(tr("bridge.noneYet", "None yet."))
                        .foregroundStyle(.secondary)
                        .padding(12)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(bridge.devices.enumerated()), id: \.element.id) { index, device in
                            if index > 0 { Divider().padding(.leading, 48) }
                            HStack(spacing: 14) {
                                Image(systemName: "iphone")
                                    .font(.title3)
                                    .frame(width: 24)
                                    .foregroundStyle(bridge.connected.contains(device.id) ? Color.green : Theme.indigo)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device.name)
                                        .font(.callout.weight(.medium))
                                    if let sending = bridge.sending[device.id] {
                                        // A game on its way, how fast and how
                                        // (BridgeSendingWords).
                                        let words = BridgeSendingWords(sending, slow: bridge.slow.contains(device.id))
                                        Text(words.line)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        if let advice = words.advice {
                                            Label(advice, systemImage: "exclamationmark.triangle.fill")
                                                .font(.caption)
                                                .foregroundStyle(.orange)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                    } else {
                                        Text(bridge.cabled.contains(device.id)
                                             ? tr("bridge.connectedNowByCable", "Connected now, by cable")
                                             : bridge.connected.contains(device.id)
                                             ? tr("bridge.connectedNow", "Connected now")
                                             : tr("bridge.paired", "Paired ") + Format.relative(device.paired) + (device.seen.map { tr("bridge.seen", ", seen ") + Format.relative($0) } ?? ""))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button(tr("bridge.remove", "Remove"), role: .destructive) { bridge.forget(device) }
                                    .controlSize(.small)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                        }
                    }
                }
            }
        }
    }
}

struct Step: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Theme.indigo))
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The iPhone's games folder, on one of the player's connections: the
/// Builder sends its games there, the file going, how many went, or why
/// none goes; nothing when the iPhone chose none there.
private struct IPhoneGamesSection: View {
    @ObservedObject var games: IPhoneGames

    var body: some View {
        if let folder = games.folder {
            let name = ConsoleLink.connectionName(folder.connection) ?? tr("bridge.itsConnection", "its connection")
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("bridge.iphonesGamesFolder", "The iPhone’s games folder").uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Card(padding: 6) {
                    VStack(alignment: .leading, spacing: 0) {
                        FolderRow(symbol: "externaldrive.connected.to.line.below", title: tr("common.gamesFolder2", "Games folder"),
                                  path: folder.path.isEmpty ? name : name + " › " + folder.path.split(separator: "/").joined(separator: " › "),
                                  note: trf("bridge.iphonesChosenOnItOr2", "The iPhone’s, chosen on it or on the console’s Storage page: this Mac sends its IPAs and its Mac apps there too, through the same connection, “%@”, the newest first, and never removes anything there.", "\(name)")) {
                            Button(tr("bridge.sendNow", "Send now")) { games.round() }
                                .controlSize(.small)
                                .disabled(games.progress != nil)
                        }
                        Divider().padding(.leading, 48)
                        status(name: name)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                        if !games.offers.isEmpty {
                            Divider().padding(.leading, 48)
                            line(symbol: "arrow.down.circle",
                                 games.offers.count == 1
                                     ? tr("bridge.1MacAppAnotherMac", "1 Mac app another Mac sent there: install it from the console’s library.")
                                     : trf("bridge.macAppsAnotherMacSent", "%@ Mac apps another Mac sent there: install them from the console’s library.", "\(games.offers.count)"))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                        }
                    }
                }
            }
        }
    }

    /// The file going, why none goes, or how many went.
    @ViewBuilder
    private func status(name: String) -> some View {
        if let going = games.progress {
            VStack(alignment: .leading, spacing: 6) {
                line(symbol: "arrow.up.circle",
                     going.packing
                         ? trf("bridge.packingTheMacAppOf", "Packing the Mac app of “%@” in one file, as a NAS keeps it (%@ of %@)…", "\(going.game)", "\(going.index)", "\(going.count)")
                         : trf("bridge.sendingOfOf", "Sending “%@” (%@ of %@): %@ of %@", "\(going.game)", "\(going.index)", "\(going.count)", "\(Format.size(going.done))", "\(Format.size(going.total))"))
                if going.packing {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .padding(.leading, 38)
                } else {
                    ProgressView(value: Double(min(going.done, going.total)), total: Double(max(going.total, 1)))
                        .padding(.leading, 38)
                }
            }
        } else if let stopped = games.stopped {
            switch stopped {
            case .offline:
                line(symbol: "wifi.slash", trf("bridge.doesNotAnswerFromThis", "“%@” does not answer from this Mac: its games go there once it does.", "\(name)"), warning: true)
            case .readOnly:
                line(symbol: "lock", tr("bridge.yourAccountMayOnlyRead", "Your account may only read this folder: this Mac’s games cannot go there."), warning: true)
            case let .noRoom(needed, free):
                line(symbol: "externaldrive.badge.exclamationmark",
                     trf("bridge.notEnoughRoomThereFor", "Not enough room there for the next game: %@ needed, %@ left.", "\(Format.size(needed))", "\(Format.size(free))"), warning: true)
            }
        } else if let failure = games.failure {
            VStack(alignment: .leading, spacing: 8) {
                line(symbol: "exclamationmark.triangle", trf("bridge.lastSendingStoppedAndStarts", "The last sending stopped, and starts again at the next look: %@", "\(failure)"), warning: true)
                ReportButton { games.problem }
                    .controlSize(.small)
                    .padding(.leading, 38)
            }
        } else if let checked = games.lastRound {
            line(symbol: games.sentCount == games.total ? "checkmark.circle" : "arrow.up.circle",
                 games.total == 0
                     ? trf("bridge.noGameOfThisMac", "No game of this Mac to send yet · looked %@", "\(Format.relative(checked))")
                     : trf("bridge.ofThisMacsFilesAre", "%@ of this Mac’s %@ files are there · looked %@", "\(games.sentCount)", "\(games.total)", "\(Format.relative(checked))"))
        } else {
            line(symbol: "clock", tr("bridge.lookingAtTheFolder", "Looking at the folder…"))
        }
    }

    private func line(symbol: String, _ text: String, warning: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol)
                .foregroundStyle(warning ? Color.orange : Theme.indigo)
                .frame(width: 24)
            Text(text)
                .font(.callout)
                .foregroundStyle(warning ? Color.orange : Color.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct FolderRow<Accessory: View>: View {
    let symbol: String
    let title: String
    let path: String
    let note: String?
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.indigo)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))
                Text(path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let note {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 12)
            accessory
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
