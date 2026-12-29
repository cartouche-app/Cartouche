//
//  CartoucheGameWorkView.swift
//  Cartouche
//
//  What Cartouche is doing with a game (CartoucheGameActions), over the
//  console: installing the player's copy, from Files or from the player's
//  games folder, starting a game, uninstalling one or copying it to the
//  games folder, how far it has gone, and whether the player can leave
//  Cartouche meanwhile; and an install it asks about first. A game that
//  comes from a server shows how fast, and, from the Mac, how: by cable,
//  through Tailscale or on the local network, with the band of the Mac's
//  Wi-Fi, and what would go faster when it is slow (decision 151). An
//  install or a copy has Stop under it, until the game is in place
//  (CartoucheGameStop.swift).
//

import SwiftUI

/// A step Cartouche takes with a game, and how far it has gone.
struct CartoucheGameWork: Equatable {
    enum Kind: Equatable {
        case installing, starting, uninstalling, exporting
    }

    var kind: Kind
    /// The game's name, or its IPA's until the IPA is read.
    var name: String
    /// What happens now.
    var step: String
    /// From 0 to 1, or nil while there is nothing to measure.
    var fraction: Double?
    /// What happens now, as a key that stays the same in every language,
    /// for the measurements: "unpacking", "signing".
    var stage = ""
    /// The name of the server the game comes from or goes to; nil for a
    /// file on this iPhone.
    var place: String? = nil
    /// Whether iOS goes on with it once the player leaves Cartouche, and
    /// shows how far it has gone on the Lock Screen and in the Dynamic
    /// Island (CartoucheContinuedWork).
    var outside = false
    /// When it started.
    var started = Date()
    /// How the game comes, from the player's Mac, or from a NAS through it
    /// (CartoucheTransferWay); nil from another place.
    var way: CartoucheTransferWay? = nil
    /// Whether it comes from a server of the local network, a NAS, whose
    /// Wi-Fi may be the slow one; not a bucket nor Cartouche Cloud, which
    /// the internet brings.
    var local = false
    /// The bytes a second it comes at now (CartoucheTransferMeter); nil
    /// while nothing is measured.
    var speed: Double? = nil
    /// Whether it comes slowly (CartoucheTransferMeter.isSlow).
    var slow = false
    /// Whether its card asks if the player means to stop it.
    var asksToStop = false
    /// Whether the player stopped it from its card: it ends in a moment.
    var stopping = false

    /// The game's saves syncing with the saves folder on SERVER, before it
    /// starts or once it is installed.
    mutating func syncSaves(with server: String) {
        step = CartoucheText.savesSyncing(server)
        stage = "savesSync"
        fraction = nil
    }

    /// Its mods and cheats coming from the saves folder on SERVER, with its
    /// saves (CartoucheKits): DONE bytes of TOTAL.
    mutating func kitsCome(_ done: UInt64, of total: UInt64, from server: String) {
        guard stage == "savesSync" || stage == "kitsComing", total > 0 else { return }
        step = CartoucheText.kitsComing(server)
        stage = "kitsComing"
        fraction = min(Double(done) / Double(total), 1)
    }

    /// "Installing Mario Kart World".
    var title: String {
        switch kind {
        case .installing: return CartoucheText.installTitle(name)
        case .starting: return CartoucheText.startTitle(name)
        case .uninstalling: return CartoucheText.uninstallTitle(name)
        case .exporting: return CartoucheText.exportTitle(name)
        }
    }

    /// Whether the player can stop it from its card (CartoucheGameActions
    /// stop): an install until the game is in place, being signed, and a
    /// copy to the games folder. A start and an uninstall take seconds.
    var canStop: Bool {
        !stopping && (kind == .installing || kind == .exporting) && Self.stoppable.contains(stage)
    }

    /// The stages a stop ends.
    private static let stoppable: Set<String> = ["checking", "reading", "reconnecting", "unpacking", "gameFiles", "exporting"]

    /// Whether a part of the game was copied, which a stop loses: its card
    /// asks first.
    var losesIfStopped: Bool { (fraction ?? 0) > 0 }

    /// Whether the game is on its way from its server: not once it is in
    /// place, being signed, nor while the connection is made again, nor
    /// once the player stopped it.
    var isComing: Bool {
        kind == .installing && !stopping && ["reading", "unpacking", "gameFiles"].contains(stage)
    }

    /// How the game comes, and how fast: "By cable · 31 MB/s"; nil for
    /// nothing to say.
    var transferLine: String? {
        guard isComing else { return nil }
        let how = way.map(CartoucheText.transferWay)
        let fast = speed.map(CartoucheText.transferSpeed)
        switch (how, fast) {
        case let (how?, fast?): return CartoucheText.transferLine(how, fast)
        case let (how?, nil): return how
        case let (nil, fast?): return fast
        case (nil, nil): return nil
        }
    }

    /// The symbol beside it: the cable, Tailscale's network, the Wi-Fi, a
    /// Wi-Fi with a warning for a Mac on its 2.4 GHz band.
    var transferSymbol: String {
        switch way {
        case .cable, .relayed: return "cable.connector"
        case .tailnet: return "point.3.connected.trianglepath.dotted"
        case .network(let mac):
            if mac?.isSlowBand == true { return "wifi.exclamationmark" }
            return mac?.medium == CartoucheMacNetwork.ethernet ? "network" : "wifi"
        case nil: return "speedometer"
        }
    }

    /// What would go faster: the cable, the 5 GHz Wi-Fi
    /// (CartoucheTransferAdvice); nil for nothing to say.
    var transferAdvice: String? {
        guard isComing else { return nil }
        return CartoucheTransferAdvice.of(way: way, local: local, slow: slow).map(CartoucheText.transferAdvice)
    }

    /// What the player may do meanwhile, for a step that takes minutes:
    /// leave Cartouche, once iOS goes on with it outside, or else keep it
    /// open. Not while they stop it.
    var advice: String? {
        guard !asksToStop, !stopping else { return nil }
        switch kind {
        case .installing, .exporting: return outside ? CartoucheText.workCanLeave : CartoucheText.workKeepOpen
        case .starting, .uninstalling: return nil
        }
    }
}

/// What the player should know once a step is over: why it failed, or what
/// came of it.
struct CartoucheGameNotice: Equatable {
    var title: String
    var message: String
    /// The report on what failed, which the player can copy; nil when
    /// nothing failed.
    var report: CartoucheReport? = nil
    /// The bundle identifier of a game the player may sign again, whole,
    /// and start, from the notice: LiveContainer did not sign it whole, or
    /// iOS refused its signature as it started (CartoucheGameActions
    /// signAgain).
    var signAgain: String? = nil
    /// The bundle identifier of a game the player may start all the same,
    /// from the notice: Cartouche warned that it may close for lack of
    /// space (CartoucheGameActions playAnyway).
    var playAnyway: String? = nil
    /// The install of an IPA built without its game files whose romfs.img
    /// the player may choose in Files, from the notice: Cartouche found
    /// none, or not the one (CartoucheGameInstallFile.swift, decision 238).
    var gameFiles: CartoucheInstallQuestion.Source? = nil
    /// Whether the notice offers How to get a game, the guide: the player
    /// chose a file that is no IPA, their copy of a game or another
    /// (decision 260).
    var leadsToGuide = false
}

/// An install the console asks about before it starts, on an iPhone whose
/// GPU nxnative refuses (CartoucheGameActions.installQuestion).
struct CartoucheInstallQuestion: Equatable {
    enum Source: Equatable {
        /// An IPA on this iPhone, from Files or another app.
        case file(URL)
        /// A game in the player's games folder.
        case stored(CartoucheStoredGame)
        /// A game Cartouche Cloud built for the player.
        case cloud(CartoucheCloudBuilt)
    }

    let source: Source

    /// The game's name, or its IPA's.
    var name: String {
        switch source {
        case .file(let url): return url.deletingPathExtension().lastPathComponent
        case .stored(let game): return game.name
        case .cloud(let game): return game.name
        }
    }
}

@available(iOS 17.0, *)
struct CartoucheGameWorkView: View {
    let work: CartoucheGameWork
    /// Whether the card takes the controller: nothing is over it, such as
    /// the guide, which answers the same buttons.
    var takesController = false
    /// What its buttons do, while the player can stop it
    /// (CartoucheGameWork.canStop).
    var onStop: () -> Void = {}
    var onGoOn: () -> Void = {}
    @ObservedObject private var gamepad = CartoucheGamepad.shared
    /// VoiceOver goes to the question as the card asks it.
    @AccessibilityFocusState private var hearsQuestion: Bool

    /// A button of the card, and the controller's button for it.
    private struct Choice {
        let title: String
        let input: CartoucheGamepad.Input
        let action: () -> Void
    }

    private var symbol: String {
        switch work.kind {
        case .installing: return "square.and.arrow.down.fill"
        case .starting: return "play.fill"
        case .uninstalling: return "trash.fill"
        case .exporting: return "externaldrive.fill.badge.plus"
        }
    }

    private var asks: Bool { work.asksToStop && work.canStop }

    /// What happens now, and how far it has gone: nothing to measure once
    /// the player stopped it.
    private var step: String { work.stopping ? CartoucheText.workStopping : work.step }
    private var fraction: Double? { work.stopping ? nil : work.fraction }

    /// Stop, and Go on before it once the card asks, which takes a
    /// controller's B: pressed twice, it changes nothing.
    private var choices: [Choice] {
        guard work.canStop else { return [] }
        guard asks else { return [Choice(title: CartoucheText.workStop, input: .b, action: onStop)] }
        return [Choice(title: CartoucheText.workGoOn, input: .b, action: onGoOn),
                Choice(title: CartoucheText.workStop, input: .a, action: onStop)]
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
            CartoucheOverlayCard(symbol: symbol, pulses: fraction == nil, title: work.title, readsAsOne: true) {
                Text(step)
                    .font(.subheadline)
                    .foregroundStyle(CartoucheTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let line = work.transferLine {
                    Label(line, systemImage: work.transferSymbol)
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                if let advice = work.transferAdvice {
                    Label(advice, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                if let advice = work.advice {
                    Label(advice, systemImage: work.outside ? "lock.iphone" : "iphone")
                        .font(.footnote)
                        .foregroundStyle(work.outside ? Color.white : CartoucheTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
            } controls: {
                progress
                if asks {
                    Text(work.kind == .exporting ? CartoucheText.stopExportQuestion : CartoucheText.stopInstallQuestion)
                        .font(.subheadline)
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityFocused($hearsQuestion)
                }
                buttons
            }
        }
        .accessibilityElement(children: .contain)
        .animation(.easeInOut(duration: 0.2), value: asks)
        .onChange(of: asks) { _, asks in
            if asks { hearsQuestion = true }
        }
        .onReceive(CartoucheGamepad.shared.inputs) { input in
            guard takesController else { return }
            choices.first { $0.input == input }?.action()
        }
    }

    private var progress: some View {
        Group {
            if let fraction {
                VStack(spacing: 6) {
                    ProgressView(value: min(max(fraction, 0), 1))
                        .tint(Color.white)
                    Text(CartoucheText.percent(min(max(fraction, 0), 1)))
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(CartoucheTheme.secondaryText)
                }
            } else {
                ProgressView()
                    .tint(Color.white)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder
    private var buttons: some View {
        let choices = choices
        if !choices.isEmpty {
            VStack(spacing: 10) {
                ForEach(Array(choices.enumerated()), id: \.offset) { index, choice in
                    if asks && index == 0 {
                        Button(action: choice.action) {
                            label(choice, font: .headline)
                        }
                        .controlSize(.large)
                        .cartouchePrimaryButton()
                    } else {
                        Button(action: choice.action) {
                            label(choice, font: .subheadline.weight(.semibold))
                        }
                        .controlSize(.regular)
                        .cartoucheSecondaryButton()
                    }
                }
            }
        }
    }

    private func label(_ choice: Choice, font: Font) -> some View {
        HStack(spacing: 8) {
            if gamepad.isConnected && takesController {
                Image(systemName: gamepad.symbol(for: choice.input))
            }
            Text(choice.title)
        }
        .font(font)
        // Its own white, as the sheet's buttons have: macOS dims the words of
        // a glass button once its window is behind another, as the player
        // does something else while a game installs, and Stop would look
        // switched off.
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, minHeight: 30)
    }
}
