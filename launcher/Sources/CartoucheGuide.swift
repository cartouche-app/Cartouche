//
//  CartoucheGuide.swift
//  Cartouche
//
//  The way from a new install to the first game, for a player who has never
//  used Cartouche (CartoucheGuideView): LocalDevVPN, or WireGuard since
//  LocalDevVPN left the App Store (CartoucheWireGuard), the Apple ID, the game
//  built on a Mac with Cartouche for Mac, or by Cartouche Cloud for a
//  player with no Mac, the games folder, then the game installed. Signed
//  with the player's own certificate, the certificate takes the place of
//  LocalDevVPN and the Apple ID; for the IPA for an
//  Apple ID that a signing app signed, which cannot sign in, the IPA for
//  the player's own certificate takes it. Each step ticks itself
//  from what Cartouche sees, in any order. The Mac's step is the player's
//  to take: No thanks skips it, for a player whose games are built already
//  or who has no Mac, and the guide goes on without it. Linked to
//  Cartouche Cloud, which builds the player's games and installs them
//  itself, the guide passes over the games folder, and its last step
//  installs the game Cartouche Cloud built. The guide opens by
//  itself once, the first time the console shows before the player has
//  signed in, and stays a card at the top of the home until the first game
//  is installed, unless the player takes the card off the home; from then
//  on it shows there no more, whatever happens later, and the setup banner
//  takes its place. The System page opens it at any time.
//

import Combine
import SwiftUI
import UIKit

@available(iOS 17.0, *)
@MainActor
final class CartoucheGuide: ObservableObject {
    static let shared = CartoucheGuide()

    enum Step: Int, CaseIterable, Identifiable {
        case vpn, account, certificate, build, folder, play

        var id: Int { rawValue }
        var number: Int { rawValue + 1 }
    }

    /// What the steps read: the setup, the player's games folder and games.
    struct Progress: Equatable {
        var vpnConnected = false
        /// The app this iPhone reaches itself through, and whether its
        /// tunnel has worked once on this copy: WireGuard's step stays open
        /// until it has (CartoucheTunnelRule, decision 239).
        var tunnelApp: CartoucheTunnelApp = .localDevVPN
        var tunnelWorked = false
        var hasPairingFile = false
        var signedIn = false
        /// Signed in, with this iPhone left to register, through LocalDevVPN.
        var deviceLeft = false
        /// Signed in, without the certificate: the sign-in stopped before
        /// it, and signing in again, through LocalDevVPN, brings it.
        var signInUnfinished = false
        /// LiveContainer has the certificate, and iOS has not refused it.
        var canPlay = false
        /// A game installed, or one in the games folder.
        var hasGame = false
        var hasGamesFolder = false
        var hasInstalledGame = false
        /// The player said No thanks to building their game on a Mac.
        var buildSkipped = false
        /// This iPhone is linked to Cartouche Cloud, which builds the
        /// player's games and installs them itself: no games folder needed.
        var usesCloud = false
        /// Cartouche signs with an Apple ID: one installed with the player's
        /// own certificate has neither LocalDevVPN's step nor the Apple ID's,
        /// and has the certificate's in their place. So has the IPA for an
        /// Apple ID that a signing app signed without its app group, which
        /// cannot sign in: its certificate's step is the IPA for the
        /// player's own certificate (CartoucheImportedSigning.isSignedElsewhere).
        var requiresAccount = true

        /// The steps this installation has, in their order.
        var steps: [Step] { Step.allCases.filter { !isLeftOut($0) } }

        /// A step this installation does not have.
        private func isLeftOut(_ step: Step) -> Bool {
            requiresAccount ? step == .certificate : step == .vpn || step == .account
        }

        /// STEP's number among them.
        func number(of step: Step) -> Int {
            (steps.firstIndex(of: step) ?? step.rawValue) + 1
        }

        func isDone(_ step: Step) -> Bool {
            switch step {
            // Once signed in, the VPN was on when it counted, unless this
            // iPhone is left to register, or the sign-in stopped before the
            // certificate. Through WireGuard, which Cartouche cannot turn
            // on, once its tunnel has worked too: a sign-in goes through
            // without it when this iPhone is registered already, and
            // Cartouche then cannot renew itself.
            case .vpn:
                return CartoucheTunnelRule.stepIsDone(app: tunnelApp, connected: vpnConnected, worked: tunnelWorked,
                                                      signedIn: signedIn, deviceLeft: deviceLeft,
                                                      signInUnfinished: signInUnfinished)
            case .account: return signedIn && canPlay && !deviceLeft
            // The certificate the player gave, or the Installer handed over.
            case .certificate: return canPlay
            case .build: return hasGame
            // A game imported from Files needs no games folder.
            case .folder: return hasGamesFolder || hasInstalledGame
            case .play: return hasInstalledGame
            }
        }

        /// A step the player passed over without doing it: the Mac's, after
        /// No thanks, until a game of theirs shows anyway; the games
        /// folder's, linked to Cartouche Cloud, until they choose one.
        func isSkipped(_ step: Step) -> Bool {
            if isLeftOut(step) { return true }
            if isDone(step) { return false }
            switch step {
            case .build: return buildSkipped
            case .folder: return usesCloud
            default: return false
            }
        }

        /// The first step left, nil once every step is done or skipped.
        var current: Step? { Step.allCases.first { !isDone($0) && !isSkipped($0) } }
        var isFinished: Bool { current == nil }
    }

    @Published private(set) var vpnConnected = CartoucheVPN.isConnected
    /// The app this iPhone reaches itself through: LocalDevVPN, which
    /// Cartouche connects, or WireGuard, whose tunnel the player adds and
    /// turns on (CartoucheWireGuard).
    @Published private(set) var tunnelApp: CartoucheTunnelApp
    /// Whether the tunnel has worked once on this copy of Cartouche: seen
    /// up, LocalDevVPN's or WireGuard's, or a renewal through it. Until it
    /// has, WireGuard's step stays open, and the home brings the player
    /// back to it (decision 239). Kept across launches.
    @Published private(set) var tunnelWorked: Bool
    /// Whether the player has had a game installed once: the home shows the
    /// guide no more.
    @Published private(set) var isFinishedOnce: Bool
    /// Whether the player said No thanks to the Mac's step.
    @Published private(set) var buildSkipped: Bool
    /// Whether the player took the guide's card off the home.
    @Published private(set) var isCardHidden: Bool
    /// The System page asked for the guide, which opens over the console
    /// once the page has gone (CartoucheGamesView).
    @Published private(set) var isOpenRequested = false { didSet { sayChanged() } }

    private let defaults: UserDefaults
    /// The player's storage, for the first games folder chosen after the
    /// guide's step on it showed (decision 242).
    private var folderWatch: AnyCancellable?
    private static let openedKey = "Cartouche.guide.opened"
    private static let finishedKey = "Cartouche.guide.finished"
    private static let buildSkippedKey = "Cartouche.guide.buildSkipped"
    private static let cardHiddenKey = "Cartouche.guide.cardHidden"
    static let tunnelWorkedKey = "Cartouche.tunnel.worked"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tunnelApp = CartoucheWireGuard.refresh()
        tunnelWorked = defaults.bool(forKey: Self.tunnelWorkedKey)
        isFinishedOnce = defaults.bool(forKey: Self.finishedKey)
        buildSkipped = defaults.bool(forKey: Self.buildSkippedKey)
        isCardHidden = defaults.bool(forKey: Self.cardHiddenKey)
        // Read once the folder is in place, after the change that sends it.
        folderWatch = CartoucheStorageSettings.shared.$places.sink { [weak self] _ in
            guard let guide = self else { return }
            Task { @MainActor in guide.noteFolderTaken() }
        }
    }

    /// Reads again whether LocalDevVPN, or WireGuard, is connected, and
    /// which of the two this iPhone goes through.
    func refreshVPN() {
        let connected = CartoucheVPN.isConnected
        if connected != vpnConnected { vpnConnected = connected }
        let app = CartoucheWireGuard.refresh()
        if app != tunnelApp { tunnelApp = app }
        noteWireGuardTaken()
        if connected { noteTunnelWorked() }
        noteTunnelBannerShown()
    }

    // MARK: The tunnel that never worked

    /// The tunnel has worked: seen up, or the built-in SideStore renewed
    /// Cartouche through it (CartoucheRenewal.renew). The first time on this
    /// copy, WireGuard's step is done for good, the home's banner on it
    /// goes, and, had the banner shown, the game measurements hear it once,
    /// with the minutes since it first did (decision 239).
    func noteTunnelWorked() {
        guard !tunnelWorked else { return }
        tunnelWorked = true
        defaults.set(true, forKey: Self.tunnelWorkedKey)
        CartoucheReports.note("The tunnel worked, the first time on this copy")
        let offer = CartoucheOffer.tunnelBanner
        guard let fields = offer.takenFields(shown: defaults.object(forKey: offer.shownKey) as? Date,
                                             taken: defaults.bool(forKey: offer.takenKey), done: true, at: Date())
        else { return }
        defaults.set(true, forKey: offer.takenKey)
        CartoucheTelemetry.shared.event(CartoucheOffer.takenEvent, fields: fields)
    }

    /// The home's banner on the tunnel shows (CartoucheSetup.tunnelLeft),
    /// once the guide's card no longer does: the game measurements hear it
    /// the first time on this copy, as Cartouche comes to the front with it.
    private func noteTunnelBannerShown() {
        guard CartoucheSetup.shared.tunnelLeft, isFinishedOnce || isCardHidden else { return }
        CartoucheOffer.tunnelBanner.noteShown(at: .home, defaults: defaults)
    }

    // MARK: Measures of WireGuard's step

    /// WireGuard's step came on screen at PLACE, in the guide, the setup or
    /// the sign-in, with its tunnel down: the game measurements hear it the
    /// first time on this copy of Cartouche (decision 231). A player who
    /// goes through LocalDevVPN, or whose tunnel is up, was asked nothing.
    func noteWireGuardShown(at place: CartoucheOffer.Place) {
        guard tunnelApp == .wireGuard, !vpnConnected else { return }
        CartoucheOffer.wireGuardGet.noteShown(at: place, defaults: defaults)
    }

    /// WireGuard's tunnel up for the first time since its step showed: the
    /// game measurements hear it once, with the minutes in between. Read
    /// each time Cartouche comes to the front, as the console's setup
    /// refreshes then (CartoucheSetupRefresh), and while the guide waits
    /// for the tunnel.
    private func noteWireGuardTaken() {
        let offer = CartoucheOffer.wireGuardGet
        guard let shown = defaults.object(forKey: offer.shownKey) as? Date, !defaults.bool(forKey: offer.takenKey),
              let fields = offer.takenFields(shown: shown, taken: false, done: CartoucheWireGuard.tunnelIsUp, at: Date())
        else { return }
        defaults.set(true, forKey: offer.takenKey)
        CartoucheReports.note("WireGuard's tunnel up, the first time since its step showed")
        CartoucheTelemetry.shared.event(CartoucheOffer.takenEvent, fields: fields)
    }

    // MARK: Measures of the games folder's step

    /// The guide's step on the games folder came on screen, with none
    /// chosen yet: the game measurements hear it the first time on this
    /// copy (decision 242).
    func noteFolderShown() {
        guard CartoucheStorageSettings.shared.location(.games) == nil else { return }
        CartoucheOffer.folderChoose.noteShown(at: .guide, defaults: defaults)
    }

    /// The first games folder chosen since that step showed, in the guide,
    /// on the Storage page or from the player's Mac: the game measurements
    /// hear it once, with the kind of its storage, never which, and the
    /// minutes in between.
    private func noteFolderTaken() {
        let offer = CartoucheOffer.folderChoose
        guard let shown = defaults.object(forKey: offer.shownKey) as? Date, !defaults.bool(forKey: offer.takenKey),
              let place = CartoucheStorageSettings.shared.location(.games) else { return }
        defaults.set(true, forKey: offer.takenKey)
        CartoucheReports.note("A games folder chosen, the first time since the guide's step on it showed")
        CartoucheTelemetry.shared.event(CartoucheOffer.takenEvent,
                                        fields: offer.takenFields(kind: place.server.kind.rawValue, shown: shown, at: Date()))
    }

    /// Where the player stands, with these games.
    func progress(_ entries: CartoucheCatalog.Entries) -> Progress {
        let setup = CartoucheSetup.shared
        return Progress(
            vpnConnected: vpnConnected,
            tunnelApp: tunnelApp,
            tunnelWorked: tunnelWorked,
            hasPairingFile: setup.hasPairingFile,
            signedIn: setup.appleID != nil,
            deviceLeft: setup.needsDevice,
            signInUnfinished: setup.signInStep == .unfinished,
            canPlay: setup.canPlay,
            hasGame: !entries.owned.isEmpty,
            hasGamesFolder: CartoucheStorageSettings.shared.location(.games) != nil
                || CartoucheStoredGames.shared.serverName != nil,
            hasInstalledGame: entries.owned.contains { $0.app != nil },
            buildSkipped: buildSkipped,
            usesCloud: CartoucheCloudLink.shared.isLinked,
            requiresAccount: !setup.usesImportedSigning && !CartoucheImportedSigning.isSignedElsewhere)
    }

    /// Whether the home shows the guide's card, in place of the setup banner:
    /// until the player's first game is installed, unless they took the
    /// card off the home.
    func showsCard(_ progress: Progress) -> Bool {
        !isFinishedOnce && !isCardHidden && !progress.hasInstalledGame
    }

    /// Whether the guide opens by itself: once, the first time the console
    /// shows to a player who has not signed in yet, which a new install is.
    func opensByItself(_ progress: Progress) -> Bool {
        !isFinishedOnce && !isCardHidden && !progress.signedIn && !progress.hasInstalledGame
            && !defaults.bool(forKey: Self.openedKey)
    }

    /// The guide has been on screen: it opens by itself no more.
    func noteOpened() {
        defaults.set(true, forKey: Self.openedKey)
    }

    /// No thanks to the Mac's step: the guide goes on to the games folder,
    /// or to the game Cartouche Cloud builds, and the home's card with it.
    /// The step stays in the guide, closed, for a player who wants it after
    /// all.
    func skipBuild() {
        guard !buildSkipped else { return }
        buildSkipped = true
        defaults.set(true, forKey: Self.buildSkippedKey)
    }

    /// Takes the guide's card off the home, for good: the System page still
    /// opens the guide, and the setup banner says what the setup lacks.
    func hideCard() {
        guard !isCardHidden else { return }
        isCardHidden = true
        defaults.set(true, forKey: Self.cardHiddenKey)
    }

    /// Opens the guide over the console, from the System page.
    func requestOpen() {
        isOpenRequested = true
    }

    /// The console has the request, and opens the guide.
    func noteOpenRequestTaken() {
        isOpenRequested = false
    }

    /// Keeps that the player has had their first game installed, once they
    /// have: from then on, the setup banner says what may be missing, the
    /// automation of every night among it (CartoucheSetup.nightlyLeft).
    /// Whether this was that moment.
    @discardableResult
    func note(_ progress: Progress) -> Bool {
        guard progress.hasInstalledGame, !isFinishedOnce else { return false }
        isFinishedOnce = true
        defaults.set(true, forKey: Self.finishedKey)
        return true
    }

    #if CARTOUCHE_GALLERY
    /// A guide never opened nor finished, as on a new install, for each
    /// scenario of the launcher's gallery (launcher/Gallery): they run one
    /// after the other, and a scenario with a game installed finishes it.
    func startOverForGallery() {
        for key in [Self.openedKey, Self.finishedKey, Self.buildSkippedKey, Self.cardHiddenKey, Self.tunnelWorkedKey] {
            defaults.removeObject(forKey: key)
        }
        isFinishedOnce = false
        buildSkipped = false
        isCardHidden = false
        // The tunnel as the scenario has it: worked once set up, unless
        // it never did (work: tunnel-never).
        tunnelWorked = GalleryState.tunnelWorked
    }
    #endif

    #if CARTOUCHE_HARNESS
    /// A copy on which the tunnel has never worked, for the harness's tests
    /// of what says it did (LocalDevVPNTests).
    func forgetTunnelForHarness() {
        defaults.removeObject(forKey: Self.tunnelWorkedKey)
        for key in [CartoucheOffer.tunnelBanner.shownKey, CartoucheOffer.tunnelBanner.takenKey] {
            defaults.removeObject(forKey: key)
        }
        tunnelWorked = false
    }
    #endif

    // MARK: Cartouche Builder

    /// What the Mac's step sends the Mac, by AirDrop or Messages: Cartouche
    /// Builder's part of Cartouche's site, in the language of the Mac's
    /// browser, with its disk image.
    static let builderPage = URL(string: "https://cartouche.cloud/#builder")!

    // MARK: LocalDevVPN or WireGuard

    /// Has LocalDevVPN connect, then open Cartouche again by Cartouche's own
    /// URL scheme, as SideStore's onboarding has it come back to SideStore;
    /// opens WireGuard's page of the App Store when LocalDevVPN is not
    /// installed, as it can no longer be had (CartoucheLocalDevVPN).
    func connectVPN() {
        CartoucheLocalDevVPN.shared.connectForPlayer()
    }
}

@available(iOS 17.0, *)
extension CartoucheOffer {
    /// Tells the game measurements it came on screen at PLACE, the first
    /// time on this copy of Cartouche (`offer.shown`), and keeps when, for
    /// the minutes until it is taken (takenFields(shown:taken:done:at:)).
    @MainActor
    func noteShown(at place: Place, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: shownKey) == nil else { return }
        defaults.set(Date(), forKey: shownKey)
        CartoucheReports.note("Offered on the way to a first game: \(rawValue), at \(place.rawValue)")
        CartoucheTelemetry.shared.event(Self.shownEvent, fields: fields(at: place))
    }

    /// The player went on with the offer to KIND, a kind of place the share
    /// sheet sent what it shares to, or how far the account of Cartouche
    /// Cloud went: `offer.taken`, the first time on this copy for each kind
    /// (decisions 239 and 242).
    @MainActor
    func noteTaken(kind: String, defaults: UserDefaults = .standard) {
        let key = takenKey(kind: kind)
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        CartoucheReports.note("Taken on the way to a first game: \(rawValue), \(kind), the first time on this copy")
        CartoucheTelemetry.shared.event(Self.takenEvent, fields: takenFields(kind: kind))
    }
}
