//
//  GalleryCloud.swift
//  CartoucheGallery
//
//  Cartouche Cloud as the gallery shows it (screen cloud, works cloud-*):
//  what the service tells anyone, and the account this iPhone is linked
//  to, with a game at each stage, in place of the platform's answers, which
//  the gallery never asks (CartoucheCloudLink.showForGallery). Made-up IDs
//  and code; the games are nxnative's.
//

import Foundation

enum GalleryCloud {
    /// What the service tells anyone: an account by invitation, builds
    /// under way, from $1.50 to $5.00 a build, by the size of the game.
    static let service = CartoucheCloudService(signup: .invitation, idle: nil, price: 250, prices: prices)

    /// What a build costs, from the cheapest to the dearest, as the
    /// platform says it since prices went by size.
    static let prices = CartoucheCloudPrices(from: 150, to: 500)

    /// The code of the account's page, as its Open in Cartouche gives it.
    static let code = "K7QM4XPA"

    /// The link of the account's page that gives CODE, which opens
    /// Cartouche on it.
    static var pageLink: URL { URL(string: "cartouche://cloud/link?code=" + CartoucheCloudCode.grouped(code))! }

    /// The account, $12.50 of credits, $2.50 of them held for the game
    /// being built: 13 Sentinels built, its IPA there for 45 hours more;
    /// Mario Kart World built yesterday, and installed on this iPhone since,
    /// one of the player's games;
    /// Ocarina of Time being built, at its fifth step of six, 25 minutes
    /// into a build that usually takes 40, its Mac compiling its shaders
    /// for the iPhone, 42% of them, 25 minutes left of it as the builder
    /// says, its files ready in 5 minutes 30; Animal Crossing waiting for it,
    /// one build at a time for an account; and Balatro, which nxnative did
    /// not manage to build, to start again on the site within two days.
    /// 13 Sentinels built from ENGINE: nxnative, unless the work says
    /// nxnative-nobc, for an iPhone 11 to 15 (cloud-gpu-no-bc-converted).
    static func account(now: Date = Date(), engine: String = "nxnative") -> CartoucheCloudAccount {
        let hour: TimeInterval = 3_600
        let games = [
            CartoucheCloudGame(id: "a3f1c9e27b4d4e18a6c05d9f3e7b2c41", title: "0400486024dec000",
                               name: "The Legend of Zelda: Ocarina of Time", state: .building, price: 250,
                               expiresAt: now.addingTimeInterval(47 * hour), stage: 4, usual: 2_400,
                               step: "build", launchedAt: now.addingTimeInterval(-25 * 60),
                               phase: "shaders", phasedAt: now.addingTimeInterval(-12 * 60), phaseDone: 0.42,
                               phaseLeft: 1_520, reportedAt: now.addingTimeInterval(-20), phases: ["files": 330]),
            CartoucheCloudGame(id: "c81e4b07f2a94d3c9e6b5a1d0f8c7e23", title: "01006f8002326000",
                               name: "Animal Crossing: New Horizons", state: .queued, price: 250,
                               expiresAt: now.addingTimeInterval(47 * hour), stage: 0, usual: 1_800, behind: true),
            CartoucheCloudGame(id: "5d2a7f9c1e3b4a6d8c0e2f4a6b8d0c1e", title: "01003fc01670c000",
                               name: "13 Sentinels: Aegis Rim", state: .built, price: 250,
                               expiresAt: now.addingTimeInterval(45 * hour), bytes: 6_812_495_872,
                               file: "13 Sentinels Aegis Rim [01003FC01670C000].ipa", builtAt: now.addingTimeInterval(-3 * hour),
                               engine: engine),
            CartoucheCloudGame(id: "9b4e2c7a0d1f4b8e93a6c5d2e1f0a7b4", title: "0400c3f00006e000",
                               name: "Mario Kart World", state: .built, price: 250,
                               expiresAt: now.addingTimeInterval(20 * hour), bytes: 24_418_369_536,
                               file: "Mario Kart World [0400C3F00006E000].ipa", builtAt: now.addingTimeInterval(-28 * hour)),
            CartoucheCloudGame(id: "e47b0a3d9c2f4e1a8b6d5c3f2a1e0d9b", title: "0100cd801ce5e000",
                               name: "Balatro", state: .failed, price: 250,
                               expiresAt: now.addingTimeInterval(44 * hour), cause: "build", left: "again",
                               until: now.addingTimeInterval(44 * hour)),
        ]
        return CartoucheCloudAccount(games: games,
                                     credits: CartoucheCloudCredits(balance: 1_250, held: 250, available: 1_000, price: 250,
                                                                    prices: prices),
                                     idle: nil)
    }

    /// The account of cloud-late, as the platform says it while no Mac
    /// takes its games (decision 274): Animal Crossing in the queue, at its
    /// place, which may wait 41 hours more for one; and Mario Kart World,
    /// built the day before, on this iPhone since. None is being built, nor
    /// left to install: System says what waits. In cloud-queued, the same
    /// while the service is on: the game's turn comes by itself.
    static func queuedAccount(late: Bool, now: Date = Date()) -> CartoucheCloudAccount {
        let hour: TimeInterval = 3_600
        let games = [
            CartoucheCloudGame(id: "c81e4b07f2a94d3c9e6b5a1d0f8c7e23", title: "01006f8002326000",
                               name: "Animal Crossing: New Horizons", state: .queued, price: 250,
                               expiresAt: now.addingTimeInterval(47 * hour), stage: 0, usual: 1_800, behind: false,
                               place: 1, until: late ? now.addingTimeInterval(41 * hour) : nil),
            CartoucheCloudGame(id: "9b4e2c7a0d1f4b8e93a6c5d2e1f0a7b4", title: "0400c3f00006e000",
                               name: "Mario Kart World", state: .built, price: 250,
                               expiresAt: now.addingTimeInterval(20 * hour), bytes: 24_418_369_536,
                               file: "Mario Kart World [0400C3F00006E000].ipa", builtAt: now.addingTimeInterval(-28 * hour)),
        ]
        return CartoucheCloudAccount(games: games,
                                     credits: CartoucheCloudCredits(balance: 1_250, held: 250, available: 1_000, price: 250,
                                                                    prices: prices),
                                     idle: nil, state: CartoucheCloudState(state: late ? "late" : "on"))
    }

    /// The account of cloud-failed, as the platform says its games not
    /// built since 6 December 2026, each with what its player reads of it,
    /// the latest first: Mario Kart 8 Deluxe, sent without its update, its
    /// base game a 32-bit program, which nxnative cannot port, to send again
    /// with its update, the versions nxnative's profile of it is made for
    /// named; Balatro, which nxnative did not manage to build, with what
    /// the build ended with, to build again on the site now that Cartouche
    /// Cloud builds with another version of nxnative; Pikmin 4, whose NUP
    /// is damaged, to copy again from the console.
    static func failedAccount(now: Date = Date()) -> CartoucheCloudAccount {
        let hour: TimeInterval = 3_600
        let games = [
            CartoucheCloudGame(id: "f2c8a61d0b9e4f37a5d1c3e7b9f0a2d4", title: "0100152000022000",
                               name: "Mario Kart 8 Deluxe", state: .failed, price: 250,
                               expiresAt: now.addingTimeInterval(46 * hour), cause: "build", left: "held",
                               advice: "bits", program: 0, versions: "4.0.0, 4.0.1",
                               error: "0100152000022000 v0 is a 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear)"),
            CartoucheCloudGame(id: "d58c1b4e0a3f4c2b9e7d6a5c4b3a2f10", title: "0100cd801ce5e000",
                               name: "Balatro", state: .failed, price: 150,
                               expiresAt: now.addingTimeInterval(44 * hour), cause: "build", left: "mended",
                               until: now.addingTimeInterval(41 * hour), versions: "",
                               error: "shader_split.py exit code 1"),
            CartoucheCloudGame(id: "7a9c3e5b1d2f4a6c8e0b2d4f6a8c0e1b", title: "0100b7c00933a000",
                               name: "Pikmin 4", state: .failed, price: 350,
                               expiresAt: now.addingTimeInterval(40 * hour), cause: "damaged", left: "held",
                               versions: ""),
        ]
        return CartoucheCloudAccount(games: games,
                                     credits: CartoucheCloudCredits(balance: 1_250, held: 0, available: 1_250, price: 250,
                                                                    prices: prices),
                                     idle: nil)
    }

    /// What WORK shows of Cartouche Cloud, or the page of SCREEN cloud: the
    /// account's games (cloud-games), one in the queue (cloud-queued), which
    /// waits for a Mac while none builds (cloud-late), or its games not
    /// built (cloud-failed), on an iPhone whose GPU reads no BC-compressed
    /// texture (cloud-gpu-no-bc), 13 Sentinels built from nxnative-nobc
    /// there (cloud-gpu-no-bc-converted), one of them being installed from
    /// it (cloud-installing), the code of the account's page linking this
    /// iPhone (cloud-linking) or refused (cloud-refused); the link of
    /// another account's page, opened while this iPhone is linked, which
    /// asks first (cloud-replacing), said yes to (cloud-replace-linking),
    /// or whose code was refused (cloud-replace-refused); what the service
    /// tells an iPhone not linked yet, on the page, or wherever the page
    /// opens from (cloud-service), as from the guide.
    @MainActor
    static func show(screen: String, work: String?) {
        let link = CartoucheCloudLink.shared
        switch work {
        case "cloud-games", "cloud-installing", "cloud-gpu-no-bc":
            link.showForGallery(linked: true, service: service, account: account())
        case "cloud-gpu-no-bc-converted":
            link.showForGallery(linked: true, service: service, account: account(engine: "nxnative-nobc"))
        case "cloud-failed":
            link.showForGallery(linked: true, service: service, account: failedAccount())
        case "cloud-late":
            link.showForGallery(linked: true, service: service, account: queuedAccount(late: true))
        case "cloud-queued":
            link.showForGallery(linked: true, service: service, account: queuedAccount(late: false))
        case "cloud-linking":
            link.showForGallery(linked: false, service: service, account: nil, pendingCode: code, busy: .linking)
        case "cloud-refused":
            link.showForGallery(linked: false, service: service, account: nil, pendingCode: code,
                                refusal: CartoucheCloudError(.code))
        case "cloud-replacing":
            link.showForGallery(linked: true, service: service, account: account())
            // As LiveContainer hands Cartouche the link (patch 0017): System
            // shows, on Cartouche Cloud, which asks.
            if CartoucheCloudLink.opened(pageLink) {
                DataManager.shared.model.selectedTab = .system
            }
        case "cloud-replace-linking":
            link.showForGallery(linked: true, service: service, account: account(), busy: .linking)
        case "cloud-replace-refused":
            link.showForGallery(linked: true, service: service, account: account(), refusal: CartoucheCloudError(.code))
        case "cloud-service":
            link.showForGallery(linked: false, service: service, account: nil)
        default:
            guard screen == "cloud" else { return }
            link.showForGallery(linked: false, service: service, account: nil)
        }
        if work == "cloud-installing", let built = link.builtGames.first {
            // As from iOS 26, which goes on with it outside Cartouche.
            let place = CartoucheText.cloudName
            CartoucheGameActions.shared.work = CartoucheGameWork(kind: .installing, name: built.name,
                                                                 step: CartoucheText.installFromStorageStep(place),
                                                                 fraction: 0.42, stage: "unpacking", place: place,
                                                                 outside: true)
        }
    }
}
