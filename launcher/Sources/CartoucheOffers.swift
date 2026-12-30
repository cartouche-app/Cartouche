//
//  CartoucheOffers.swift
//  Cartouche
//
//  What the console offers a new player on the way to a first game, and
//  what the player made of it, as the game measurements tell it
//  (telemetry/README.md): How to get a game beside Import my copy while
//  the player has no game (#315), the home's banner on Renew every night
//  once the first game is installed, and the question to warn before
//  Cartouche expires (#317, decision 159), Cartouche Cloud and the IPAs
//  the player has already in the guide's Mac step (#307). 0.16.0 brought
//  them with no measure, and its first tour could not tell whether anyone
//  used them. Names a programmer gave only: never a game, a file or what
//  the player wrote.
//
//  Once the player's first game ended, the home offers a saves folder, a
//  banner of its own, while the games' saves are on this device alone
//  (decision 178): 57 of the 135 copies of Cartouche that had a game on
//  November 26 had no saves folder, and an uninstall, a reset or a lost
//  iPhone took their progress with it. When it shows, when the player
//  takes it up or takes it off, and the kind of storage they then chose
//  are measured, never a folder's name or an address.
//
//  A copy that a signing app signed, without the Cartouche Installer, says
//  in its first step what to do with what the player has, the certificate
//  the signing app signed with or none (decision 183,
//  CartoucheWithoutInstaller.swift), or, installed without its profile, to
//  sign it again with that profile (decision 236): when the step first
//  shows, and each of its buttons, are measured, never a file, a
//  certificate nor a password.
//
//  The steps where the audit of December 19 could not tell where new
//  players stop are measured too (decision 231): WireGuard's step, when it
//  first shows with its tunnel down, Get WireGuard, and when the tunnel is
//  first seen up after it, with the minutes in between; the guide's Mac
//  step as it first shows; the page of Cartouche Cloud, as it first shows
//  unlinked, its buttons, and the first link of this iPhone, by its code
//  or by the link of the account's page; and the pairing file asked of the
//  player's own SideStore. Never an address, an account nor a code.
//
//  Add Cartouche's tunnel is measured too (decision 239): each tap, and
//  where the share sheet sent the tunnel, an app, Files or anything else,
//  never which; and the home's banner that brings the player back to
//  WireGuard's tunnel while it has never worked on this copy: when it
//  first shows, each tap, and the tunnel first working after it.
//
//  Each way to a first game is measured to its end too (decision 242):
//  Send the steps to my Mac, with where the share sheet sent the page of
//  Cartouche for Mac, AirDrop, a message, copied or anything else, never
//  which; the guide's games folder step, as it first shows, its button, and
//  the first games folder chosen after it, with the kind of its storage,
//  never which; and, linked to Cartouche Cloud, the account's first game
//  sent, built or failed, as Cartouche reads the account, never which.
//

import Foundation

/// A button of the way to a first game the player tapped: an
/// `offer.tapped` event, on the iPhone and on the Mac's console, whose home
/// and game sheet are the iPhone's.
enum CartoucheOffer: String, CaseIterable, Sendable {
    /// How to get a game, beside Import my copy while the player has no
    /// game, or in the message of a file chosen for a game that is no IPA
    /// (decision 260): it opens the guide.
    case howToGetGame
    /// The home's banner on Renew every night: the setup, at its last step.
    case nightlyBanner
    /// The banner's ×, which takes it off the home for good.
    case nightlyHidden
    /// The guide's Mac step: No Mac: Cartouche Cloud, its page. The step
    /// showing, with this button, I have my own IPAs already and No
    /// thanks, is its `offer.shown` (decision 231). Linked to Cartouche
    /// Cloud, the account's first game sent, built or failed, as Cartouche
    /// reads the account, is its `offer.taken`, once for each
    /// (CartoucheCloudAccount.progress, decision 242).
    case buildCloud
    /// The guide's Mac step: I have my own IPAs already, the Files picker.
    case buildHaveIPA
    /// The guide's Mac step: No thanks.
    case buildSkip
    /// The guide's Mac step, Send the steps to my Mac: the share sheet with
    /// the page of Cartouche for Mac. Where the sheet sent it, AirDrop, a
    /// message, copied or anything else, is its `offer.taken`, once for each
    /// (CartoucheLinkShare, decision 242). The iPhone's alone.
    case buildSend
    /// The guide's games folder step, Choose the games folder: the storage
    /// page. The step showing is its `offer.shown`, and the first games
    /// folder chosen after it its `offer.taken`, with the kind of its
    /// storage and the minutes since the step showed (decision 242). The
    /// iPhone's alone.
    case folderChoose
    /// The home's banner on a saves folder, once the first game ended with
    /// the saves on this device alone (decision 178): the Storage page.
    case savesBanner
    /// Its ×, which takes it off the home for good.
    case savesHidden
    /// Signed on the iPhone by a signing app, from the IPA for the
    /// player's own certificate, the first step's Import signing
    /// certificate: the import's screen (decision 183).
    case importCertificate
    /// The IPA for an Apple ID that a signing app signed, the first step's
    /// Download Cartouche <version>: the IPA for the player's own
    /// certificate, to sign with the same certificate.
    case ownCertificateIPA
    /// The IPA for the player's own certificate, installed without its
    /// profile, the first step's Download Cartouche <version>: the same
    /// IPA, to sign again with its profile (decision 236).
    case signWithProfile
    /// Either one's I have no .p12 file: what to do without one.
    case noP12
    /// Then Get the Cartouche Installer: the Install section of
    /// Cartouche's site. Also the first step of the IPA for the player's
    /// own SideStore that AltStore installed, which gives Cartouche neither
    /// the pairing file nor the certificate (decision 219).
    case getInstaller
    /// The IPA for an Apple ID, or for SideStore, that a signing app or
    /// AltStore signed without its app group, the first step's Get the
    /// Cartouche Installer, which now leads it, before the IPA for the
    /// player's own certificate (decision 241). The iPhone's alone.
    case installerFirst
    /// Installed by the player's own SideStore without LiveProcess, or with
    /// a certificate the built-in SideStore does not find in the app,
    /// Install again from SideStore: that SideStore installs Cartouche
    /// again (decision 219). The iPhone's alone.
    case sideStoreReinstall
    /// WireGuard's step, since LocalDevVPN left the App Store (decision
    /// 224), Get WireGuard: its page of the App Store. Its step showing
    /// with the tunnel down is its `offer.shown`, and the tunnel first seen
    /// up after it its `offer.taken` (decision 231). The iPhone's alone.
    case wireGuardGet
    /// The page of Cartouche Cloud, unlinked, Make an account on the site,
    /// or Sign in on the site while the service takes invitations only.
    /// The page showing unlinked is its `offer.shown`, and the first link
    /// of this iPhone its `offer.taken` (decision 231). The iPhone's alone.
    case cloudSignUp
    /// The same page's Get a code on the site: the account's page.
    case cloudGetCode
    /// The same page's Link, or the keyboard's Go, with a code typed.
    case cloudLink
    /// Installed by the player's own SideStore, without its pairing file,
    /// Ask SideStore: that SideStore hands it over. The iPhone's alone.
    case sideStorePairing
    /// WireGuard's step, Add Cartouche's tunnel: the share sheet with the
    /// tunnel, from which the player chooses WireGuard. Where the sheet
    /// sent it, an app, Files or anything else, is its `offer.taken`, once
    /// for each (decision 239). The iPhone's alone.
    case wireGuardAdd
    /// The home's banner on WireGuard's tunnel, which has never worked on
    /// this copy: the page of the tunnel. The banner showing is its
    /// `offer.shown`, and the tunnel first working after it its
    /// `offer.taken` (decision 239). The iPhone's alone.
    case tunnelBanner

    /// Where the player tapped it.
    enum Place: String, CaseIterable, Sendable {
        case home, sheet, guide
        /// System › Setup.
        case setup
        /// The sign-in, under what stopped it.
        case signIn
        /// The System page, under the signature.
        case system
        /// System › Cartouche Cloud, its page.
        case cloud
        /// The page of the tunnel this iPhone reaches itself through, which
        /// the home's banner opens (decision 239).
        case tunnel
        /// The message of a file chosen for a game that is no IPA (decision
        /// 260).
        case message
    }

    static let event = "offer.tapped"
    /// An `offer.shown` event: the offer came on screen, once for each copy
    /// of Cartouche, as the home's banner on a saves folder tells it.
    static let shownEvent = "offer.shown"
    /// An `offer.taken` event: what the player chose once the offer showed,
    /// as the kind of storage of the saves folder chosen after the home's
    /// banner on one.
    static let takenEvent = "offer.taken"

    /// The fields of its event, tapped at PLACE, or shown there.
    func fields(at place: Place) -> [String: CartoucheTelemetryValue] {
        ["offer": .text(rawValue), "place": .text(place.rawValue)]
    }

    /// The fields of its `offer.taken` event: the player chose a folder on
    /// a storage of KIND (CartoucheStorageKind: smb, folder, s3, ftp, sftp,
    /// mac, drive), never which; linked this iPhone to Cartouche Cloud by
    /// its code or its link (`code`, `link`); sent what the offer shares to
    /// a kind of place (CartoucheTunnelShare, CartoucheLinkShare); or the
    /// account linked to Cartouche Cloud first had a game `sent`, `built`
    /// or `failed`.
    func takenFields(kind: String) -> [String: CartoucheTelemetryValue] {
        ["offer": .text(rawValue), "kind": .text(kind)]
    }

    /// The fields of its `offer.taken` event for a choice of KIND made
    /// after the offer showed (SHOWN, when it first did), at NOW: with the
    /// whole minutes in between, none when it is not known or the clock
    /// went back meanwhile; the games folder's step (decision 242).
    func takenFields(kind: String, shown: Date?, at now: Date) -> [String: CartoucheTelemetryValue] {
        var fields = takenFields(kind: kind)
        if let shown, now >= shown {
            fields["minutes"] = .number((now.timeIntervalSince(shown) / 60).rounded(.down))
        }
        return fields
    }

    /// The fields of its `offer.taken` event for an offer whose end
    /// Cartouche sees by itself, as WireGuard's tunnel up: nil unless it
    /// showed (SHOWN, when it first did), was never taken (TAKEN) and is
    /// DONE now, at NOW. With the whole minutes since it showed, none when
    /// the clock went back meanwhile.
    func takenFields(shown: Date?, taken: Bool, done: Bool, at now: Date) -> [String: CartoucheTelemetryValue]? {
        guard let shown, !taken, done else { return nil }
        let minutes = max(0, now.timeIntervalSince(shown) / 60).rounded(.down)
        return ["offer": .text(rawValue), "minutes": .number(minutes)]
    }

    /// Where a copy keeps when it first came on screen, as `offer.shown`
    /// tells it once, and that it was taken, as `offer.taken` does.
    var shownKey: String { "Cartouche.offer.shown." + rawValue }
    var takenKey: String { "Cartouche.offer.taken." + rawValue }

    /// Where a copy keeps that it was taken as KIND, once for each: where
    /// the share sheet sent Cartouche's tunnel (CartoucheTunnelShare).
    func takenKey(kind: String) -> String { takenKey + "." + kind }
}

/// When the home offers a saves folder (decision 178): once the player's
/// first game is over, back on the console, while the games' saves are on
/// this device alone and the player never chose where they go, until the
/// player takes the offer off, for good. On the iPhone, with no saves
/// folder, none ever chosen nor stopped (CartoucheStorageSettings.chosen);
/// on the Mac, with the saves of its games in the folder the Builder took
/// by itself, in its own folder on this Mac's disk (Mac/ConsoleSaves.swift).
/// Its banner leads to the Storage page, where the player chooses one as
/// before: iCloud Drive in Files, their Mac, their NAS or another storage.
enum CartoucheSavesOfferRule {
    /// How long the player's games must have been played, every game's
    /// time together, for their first game to be over: a minute, so that a
    /// game that stopped as it started is not one.
    static let playedSeconds: Double = 60

    /// Whether the home offers it: PLAYED seconds of play on this device,
    /// no game PLAYING (behind the console, or its app on the Mac), the
    /// saves without a folder of their own (NEEDSFOLDER), and the offer
    /// not taken off (HIDDEN).
    static func shows(played: Double, playing: Bool, needsFolder: Bool, hidden: Bool) -> Bool {
        played >= playedSeconds && !playing && needsFolder && !hidden
    }

    /// On the iPhone: the saves have no folder (HASFOLDER), and the player
    /// never chose one, nor stopped using one (CHOSEONCE), which they did
    /// knowing what it does.
    static func needsFolder(hasFolder: Bool, choseOnce: Bool) -> Bool {
        !hasFolder && !choseOnce
    }
}

/// Cartouche asked for the permission to warn before its signature
/// expires: an `alerts.asked` event, with what the player answered.
enum CartoucheAlertsAsk: String, CaseIterable, Sendable {
    /// By itself, right after the first game was installed (decision 159).
    case firstGame
    /// The player's Turn on, on the System page.
    case system

    static let event = "alerts.asked"

    /// The fields of its event: whether the player allowed them.
    func fields(granted: Bool) -> [String: CartoucheTelemetryValue] {
        ["place": .text(rawValue), "granted": .flag(granted)]
    }
}
