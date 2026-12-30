//
//  CartoucheLanPlay.swift
//  Cartouche
//
//  LAN play, nxnative's setting that lets a game find the other players on
//  the same Wi-Fi, and the question iOS asks before anything looks around
//  the local network. The setting's line says that the system asks as it is
//  turned on, as nxnative's own app has it do; Cartouche only kept the
//  choice, and left the question to the game. Behind the console, a game is
//  an app extension: iOS keeps one answer for Cartouche and for it, but it
//  may refuse the network to such a process without asking, as long as the
//  player gave none (Apple's technical note TN3179), and the other players
//  never show, without a word. So Cartouche asks from its own screen: as the
//  player turns LAN play on in the game's settings (CartoucheGameSettings),
//  and as a game starts with it behind the console (CartoucheGameHost), for
//  a player who had turned it on before, or whose env file does. The
//  question comes once, whichever part of Cartouche first reaches the
//  network: a player with a shared folder or their Mac answered it already.
//  A game that waits for the answer looks for the others as soon as they
//  allow it (nxnative's lan_discovery.m).
//
//  In Cartouche's place, a game is Cartouche's own process, in front, which
//  iOS asks for; on the Mac, it is an app of its own, for which macOS asks.
//
//  The rule is platform-independent: tested on its own by
//  launcher/Package.swift.
//

import Foundation
#if os(iOS)
import Network
#endif

/// Whether a game looks for other players on the Wi-Fi, and iOS's question
/// before it does.
enum CartoucheLanPlay {
    /// nxnative's setting, LAN play, and what it holds once it is on.
    static let variable = "DM_NETWORK"
    static let on = "lan"

    /// Whether a game starts with LAN play on: by the player's CHOICES, in
    /// the game's preferences, or by what its env files set, FIXED, which
    /// nxnative keeps over them (CartoucheGameSetting.fixedValues).
    static func isOn(choices: CartoucheGameChoices?, fixed: [String: String]) -> Bool {
        (fixed[variable] ?? choices?.string(forKey: "launcher." + variable)) == on
    }

    #if os(iOS)
    /// What nxnative's games announce themselves as on the Wi-Fi, and look
    /// for: one of the Bonjour types Cartouche's Info.plist names, from
    /// LiveContainer's, without which iOS would neither look nor ask.
    static let service = "_http._tcp"

    /// How long Cartouche looks. Nothing is done with what it finds: iOS
    /// asks as it begins.
    private static let patience: TimeInterval = 10

    /// Has iOS ask the player whether Cartouche may find devices on their
    /// local network, unless they answered already: it asks before an app's
    /// first look around it.
    @MainActor static func askForNetwork() {
        #if CARTOUCHE_HARNESS
        HarnessLC.networkQuestions += 1
        #elseif !CARTOUCHE_GALLERY
        let browser = NWBrowser(for: .bonjour(type: service, domain: nil), using: .tcp)
        browser.stateUpdateHandler = { _ in }
        browser.browseResultsChangedHandler = { _, _ in }
        browser.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + patience) { browser.cancel() }
        #endif
    }
    #endif
}
