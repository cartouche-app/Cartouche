//
//  GalleryApp.swift
//  CartoucheGallery
//
//  Shows one scenario of scenarios.json, which capture.sh passes as launch
//  arguments: a launcher screen at the scenario's size, in the top left
//  corner of the screen, with that iPhone's safe area; or, without a size,
//  the whole screen of the simulator it runs on, such as the iPhone Duo's,
//  with its own safe area, size classes and system bars.
//
//  The launch arguments, and what each value means, are in
//  GalleryScenario.swift, which reads them.
//

import Network
import SwiftUI
import UIKit

extension GalleryScenario {
    /// Puts the files the stand-ins read where the launcher looks for them.
    func prepare() {
        GalleryState.setupDone = setupDone
        GalleryState.signing = signing == "iphone" ? .iPhone : signing == "installer" ? .installer
            : signing == "sidestore" ? .sideStore : .account
        GalleryState.sideStoreMemory = signing == "sidestore" ? (setupDone ? .reinstall : .afterSetup) : nil
        GalleryState.ownSignature = ownSignature
        GalleryState.ownProfile = signingTrial != nil && work != "signing-no-own-profile" ? Self.standInProfile : nil
        // errSecAuthFailed, as iOS answers a password that does not open a
        // .p12, or none typed for one that has one.
        GalleryState.pkcs12Status = ["signing-wrong-password", "signing-password-needed"].contains(work ?? "") ? -25293 : nil
        GalleryState.certificateRefused = work == "certificate"
        GalleryState.appGroupMissing = work == "signed-elsewhere"
        GalleryState.liveProcessMissing = work?.hasSuffix("-no-liveprocess") == true
        GalleryState.altStoreInstall = work == "altstore"
        GalleryState.readsBCTextures = !GalleryBCConversion.isWithoutBC(work)
        GalleryState.gameModeLater = work == "game-mode-later"
        // Cartouche's first launch on this iPhone and this iOS: no limit of
        // its own measured before Game Mode comes (CartoucheOwnLimitRecord).
        if GalleryState.gameModeLater {
            UserDefaults.standard.removeObject(forKey: CartoucheOwnLimitRecord.key)
            UserDefaults.standard.removeObject(forKey: CartoucheOwnLimitRecord.systemKey)
        }
        GalleryState.signInUnfinished = work == "sign-in-unfinished"
        GalleryState.signInNotHere = work == "sign-in-not-here"
        GalleryState.sheetSection = screen == "sheet" ? category : nil
        // The home's filter as the scenario chooses it, never as an earlier
        // scenario or test left it in the gallery's preferences.
        let homeFilter = (screen == "games" ? category.flatMap(CartoucheHomeFilter.init(rawValue:)) : nil) ?? .all
        homeFilter.save()
        // LocalDevVPN where Cartouche opened it, or for a player who has
        // it; WireGuard otherwise, as on a new iPhone.
        GalleryState.tunnelApp = ["localdevvpn", "vpn-wait", "tailscale-turned-off"].contains(work ?? "")
            ? .localDevVPN : .wireGuard
        GalleryState.vpnConnected = work.map {
            Self.deviceChecks[$0] != nil || ["sidestore-quit", "no-app-group", "sign-in-no-liveprocess", "altstore"].contains($0)
                || GalleryAppleAnswer(rawValue: $0) != nil
        } ?? false
        GalleryState.tunnelWorked = GalleryState.vpnConnected || (setupDone && work != "tunnel-never")
        let pairing = GalleryState.documents.appendingPathComponent("SideStore/Documents", isDirectory: true)
        try? FileManager.default.removeItem(at: pairing)
        if setupDone || GalleryState.signInUnfinished {
            try? FileManager.default.createDirectory(at: pairing, withIntermediateDirectories: true)
            try? Data("gallery".utf8).write(to: pairing.appendingPathComponent("ALTPairingFile.mobiledevicepairing"))
        }
        // The built-in SideStore's record of its last renewal: six days left,
        // or, as Cartouche renews itself, two and a bit.
        if work == "renewing" || work == "renewal-failed" || work == "renewal-revoked"
            || work == "renewal-unanswered" || work == "renewal-no-liveprocess" || work == "renewal-session-expired" {
            GalleryState.recordSignature(expiringIn: 2 * 86_400 + 5 * 3_600, renewedAgo: 4 * 86_400 + 19 * 3_600)
        } else {
            GalleryState.recordSignature(expiringIn: 6 * 86_400 + 3_600, renewedAgo: 86_400)
        }
        MainActor.assumeIsolated {
            // What an earlier scenario noted of Apple's session stays out of
            // this one.
            UserDefaults.standard.removeObject(forKey: CartoucheRenewals.sessionExpiredKey)
            UserDefaults.standard.removeObject(forKey: CartoucheRenewals.sessionSignInKey)
            showTranslations()
            // The texts that name LocalDevVPN or WireGuard, as the
            // scenario's app.
            CartoucheGuide.shared.refreshVPN()
            if work == "updated" {
                // What an update started from Cartouche leaves as it opens
                // again, before Cartouche reads it: the version it
                // installed, and the version whose notes the player saw.
                UserDefaults.standard.set("0.2.0", forKey: CartoucheWhatsNewRecord.seenKey)
                CartoucheUpdates.leavePendingForGallery(CartoucheUpdates.runningVersion)
                // The UI tests' start decides as Cartouche does already.
                if !GalleryTest.isOn { CartoucheWhatsNew.shared.decideForGallery() }
            }
            CartoucheMacBuildsWatch.galleryScrolls = screen == "sheet-mac"
            // The System page down to the scenario's section, or on the
            // Mac's builds, down to theirs.
            CartoucheSystemView.openingSection = screen == "system" ? category : nil
            CartoucheStorageView.opensOnTailscale = screen == "storage" && category == "tailscale"
            CartoucheNightlyRenewalView.opensOnTailscale = screen == "nightly" && category == "tailscale"
            CartoucheGameShortcutsView.opensOnController = screen == "shortcuts" && category == "controller"
            CartoucheSetupView.opensAtEnd = screen == "setup" && category == "nightly"
            CartoucheNoP12.opensOpen = work == "no-p12"
            // Tailscale as the scenario has it, never as the Mac the
            // simulator runs on does.
            CartoucheStorageReach.shared.showTailscaleForGallery(["mac-tailscale", "tailscale"].contains(work))
            if work == "tailscale-turned-off" {
                CartoucheStorageReach.shared.showTailscaleTurnedOffForGallery()
            }
            CartoucheSystemView.opensMacBuilds = screen == "mac-builds"
            CartoucheMacBuildsPage.openingRow = screen == "mac-builds" && category == "nightly" ? CartoucheMacBuildsPage.nightlyRow : nil
            if work == "renewing" {
                CartoucheRenewals.shared.showRenewingForGallery(at: 0.4)
            }
            if work == "renewal-failed" {
                CartoucheRenewals.shared.showFailedForGallery(URLError(.notConnectedToInternet))
            }
            if work == "renewal-revoked" {
                CartoucheRenewals.shared.showRevokedForGallery()
            }
            if work == "renewal-unanswered" {
                CartoucheRenewals.shared.showUnansweredForGallery()
            }
            if work == "renewal-session-expired" {
                CartoucheRenewals.shared.showSessionExpiredForGallery()
            }
            // The automation of every night as the work has it, never as a
            // scenario before this one left it.
            CartoucheNightly.shared.showForGallery(work)
            // The offer of a saves folder, on its own work only, so that the
            // home of every other scenario stays as it was.
            if work == "saves-offer" {
                CartoucheStorageSettings.shared.showForGallery([], games: [], saves: nil)
            }
            CartoucheSavesOffer.shared.showForGallery(shows: work == "saves-offer")
            // Saves that have waited for days, on their own work only too.
            CartoucheSaveBackups.shared.waits.showForGallery(
                work == "saves-waiting" ? .init(folder: GalleryMac.paired().name, days: 5) : nil)
            CartoucheSetup.shared.refresh()
            if let trial = signingTrial {
                // The import the setup refused, as the player tried it.
                Task { await CartoucheSetup.shared.importSigning(certificate: trial.certificate, password: trial.password, profile: nil) }
            }
            CartoucheGuide.shared.startOverForGallery()
            if work == "build-skipped" { CartoucheGuide.shared.skipBuild() }
            if controller { CartoucheGamepad.shared.showHints() }
            showStats()
            showFound()
            if work == "own-cover", let titleId = sheet ?? ownedTitles.first {
                showOwnCover(of: titleId)
            }
            if work == "in-place" {
                // As the last game behind the console measured it, on an
                // iPhone with 12 GB, where Cartouche's place has 8,192 MiB.
                CartoucheGameKeeping.shared.showForGallery(behindMiB: 6_144)
            }
            if work == "installing" || work == "installing-stop" {
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                // As from iOS 26, which goes on with it outside Cartouche.
                CartoucheGameActions.shared.work = CartoucheGameWork(kind: .installing, name: name,
                                                                     step: CartoucheText.installUnpacking, fraction: 0.42,
                                                                     stage: "unpacking", outside: true,
                                                                     asksToStop: work == "installing-stop")
            }
            if work == "installing-elsewhere" {
                // The checks of a file that is still in iCloud Drive, which
                // iOS brings first (CartoucheGameInstallFile.swift).
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                CartoucheGameActions.shared.work = CartoucheGameWork(
                    kind: .installing, name: name, step: CartoucheText.installElsewhere(CartoucheText.size(bytes: 7_240_000_000)),
                    fraction: nil, stage: "checking")
            }
            if work == "starts-again" {
                // A game behind the console that ended to start the program
                // it asked for, as a collection's menu starts the game the
                // player picked, starts again at once, as Play starts it
                // (CartoucheGameActions.gameDidEnd, decision 244).
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                CartoucheGameActions.shared.work = CartoucheGameWork(kind: .starting, name: name, step: CartoucheText.startSoon,
                                                                     fraction: nil, stage: "starting")
            }
            if work == "installing-cable" || work == "installing-mac" {
                // From the player's Mac, how it comes and how fast
                // (CartoucheTransferSpeed.swift), as from iOS 26.
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                var shown = CartoucheGameWork(kind: .installing, name: name, step: CartoucheText.installFromStorageStep("MacBook Air"),
                                              fraction: 0.42, stage: "unpacking", place: "MacBook Air", outside: true)
                if work == "installing-cable" {
                    shown.way = .cable
                    shown.speed = 31_400_000
                } else {
                    shown.way = .network(mac: CartoucheMacNetwork(medium: CartoucheMacNetwork.wifi, band: "2.4"))
                    shown.speed = 3_140_000
                    shown.slow = true
                }
                CartoucheGameActions.shared.work = shown
            }
            if work == "installing-nas" || work == "installing-relay" {
                // From the player's NAS: on the iPhone's Wi-Fi, or through
                // the Mac it is plugged into (decision 162).
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                var shown = CartoucheGameWork(kind: .installing, name: name, step: CartoucheText.installFromStorageStep("NAS"),
                                              fraction: 0.42, stage: "unpacking", place: "NAS", outside: true)
                shown.local = true
                if work == "installing-relay" {
                    shown.way = .relayed
                    shown.speed = 36_200_000
                } else {
                    shown.speed = 11_300_000
                }
                CartoucheGameActions.shared.work = shown
            }
            if work == "installed-not-a-game" {
                // The first of the other apps, just installed: Cartouche
                // says where it is (CartoucheGameActions.finishInstall).
                CartoucheGameActions.shared.notice = CartoucheGameNotice(
                    title: CartoucheText.installDone, message: CartoucheText.installNotAGame(Self.otherApps[0].name))
            }
            if work == "install-unfinished" {
                // The install Cartouche's end cut short, as it opens again
                // (CartoucheGameActions.tellUnfinished): the game is not
                // on the console.
                let name = CartoucheCatalog.shared.game(titleId: "0400C3F00006E000")?.name ?? "Game"
                let install = CartoucheUnfinishedInstall(name: name, from: "file",
                                                         step: CartoucheText.installTitle(name) + ": " + CartoucheText.installUnpacking,
                                                         stage: "unpacking", fraction: 0.42, started: Date(timeIntervalSinceNow: -400),
                                                         seen: Date(timeIntervalSinceNow: -240), inFront: true, outside: true)
                let message = CartoucheText.installUnfinishedMessage(name)
                let report = CartoucheReports.make(.install, CartoucheText.installUnfinished, message: message, step: install.step,
                                                   fraction: install.fraction, stage: install.stage, seconds: install.seconds,
                                                   failure: install.failure, measures: install.measures)
                CartoucheGameActions.shared.notice = CartoucheGameNotice(title: report.title, message: message, report: report)
            }
            if work == "install-failed" {
                // An install the network dropped halfway, with its report.
                let name = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0)?.name } ?? "Game"
                let error = URLError(.networkConnectionLost)
                let report = CartoucheReports.make(.install, CartoucheText.installFailed, message: error.localizedDescription,
                                                   error: error, step: CartoucheText.installTitle(name) + ": " + CartoucheText.installUnpacking,
                                                   fraction: 0.42, facts: [.init("IPA", name + " [" + (sheet ?? "") + "].ipa")])
                CartoucheGameActions.shared.notice = CartoucheGameNotice(title: report.title, message: report.message, report: report)
            }
            // Cartouche Cloud's answers, never asked of the platform.
            GalleryCloud.show(screen: screen, work: work)
            if let notice = signingNotice() ?? roomNotice() ?? GalleryGameFiles.notice(work: work, sheet: sheet)
                ?? GalleryImportedFile.notice(work: work) {
                CartoucheGameActions.shared.notice = notice
            }
            // Cartouche's own updates, on offer, installed or stopped.
            GalleryUpdates.show(screen: screen, work: work)
            if work == "whats-new" || work == "whats-new-several" {
                let newest = Array(CartoucheWhatsNew.carried.prefix(work == "whats-new" ? 1 : 2))
                // After two versions, scrolled to the last item of the newer
                // one, the older one's name under it.
                let scrolled = work == "whats-new-several" ? max((newest.first?.items.count ?? 0) - 1, 0) : 0
                CartoucheWhatsNew.shared.showForGallery(newest, scrolledTo: scrolled)
            }
            if work == "code" {
                CartoucheAccount.shared.requestCodeForGallery(.init(
                    id: "gallery", mode: .sms, phone: "+33 •• •• •• •• 78", canTextMessage: false, error: nil))
            }
            if work == "too-many" {
                CartoucheAccount.shared.showTooManyRequestsForGallery()
            }
            if work == "vpn-wait" {
                CartoucheAccount.shared.waitForVPNForGallery()
            }
            if work == "iphone-step" {
                CartoucheAccount.shared.showDeviceStepForGallery()
            }
            if let check = work.flatMap({ Self.deviceChecks[$0] }) {
                CartoucheAccount.shared.showDeviceCheckForGallery(kind: check.kind, reason: check.reason, detail: check.detail,
                                                                  pairingKind: check.pairingKind, sentence: check.sentence)
            }
            if work == "sidestore-quit" {
                CartoucheAccount.shared.showSideStoreQuitForGallery()
            }
            if work == "no-app-group" {
                CartoucheAccount.shared.showNoAppGroupForGallery()
            }
            if work == "sign-in-no-liveprocess" {
                CartoucheAccount.shared.showNoLiveProcessForGallery()
            }
            if let answer = work.flatMap(GalleryAppleAnswer.init(rawValue:)) {
                CartoucheAccount.shared.showAppleAnswerForGallery(answer.outcome, message: answer.message)
            }
            if work == "sign-in-unfinished" {
                CartoucheAccount.shared.showUnfinishedForGallery()
            }
            if let titleId = updatedTitle, let game = CartoucheCatalog.shared.game(titleId: titleId) {
                // Cartouche Builder built the game again last night.
                let stored = CartoucheStoredGame(
                    path: "/Jeux/\(game.name) [\(titleId)].ipa", size: 21_474_836_480, modified: Date().addingTimeInterval(-5 * 3_600),
                    bundleId: "org.nxnative." + titleId.lowercased(), displayName: game.name, version: "1.0.0",
                    build: CartoucheGameBuild(version: "1.0.0", commit: "7bddb8c1e2f3", chain: "adec7d81d970",
                                              builtAt: Date().addingTimeInterval(-5 * 3_600 - 120)),
                    titleId: titleId, isGame: true)
                CartoucheStoredGames.shared.showForGallery([stored], server: "NAS")
            }
            if work == "offline" {
                // Away from home: the NAS does not answer, and the saves of
                // two games wait for it.
                let nas = CartoucheStorageServer(kind: .smb, name: "NAS", host: "nas.local", username: "joueur", share: "Partage")
                CartoucheStorageSettings.shared.showForGallery(nas, games: "Jeux", saves: "Sauvegardes")
                CartoucheStorageReach.shared.showOfflineForGallery([nas.id])
                CartoucheSaveBackups.shared.showWaitingForGallery(2)
            }
            // The servers Add a shared folder finds nearby: made-up ones,
            // never those of the network the gallery runs on.
            CartoucheSMBBrowser.gallery = screen == "storage-smb" ? GallerySMB.nearby : []
            if screen == "storage-smb" {
                CartoucheStorageServerForm.gallery = GallerySMB.signIn(work)
            }
            if work == "tailscale" {
                // Away from home: Bonjour finds no Mac, and nothing refuses
                // it the local network.
                CartoucheMacBrowser.gallery = (found: [], refused: false)
            }
            if ["mac-nearby", "mac-code", "mac-refused", "mac-cable"].contains(work) {
                let refused = work == "mac-refused"
                CartoucheMacBrowser.gallery = (found: refused ? [] : work == "mac-cable" ? GalleryMac.cabled : GalleryMac.nearby,
                                               refused: refused)
                if work == "mac-code" {
                    CartoucheMacPairing.gallery = (mac: GalleryMac.nearby[0], code: "482915")
                }
            }
            if work == "start-copies", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId, folder: false)
                GallerySaves.writeStartCopies()
            }
            if work == "saves" || work == "saves-newer", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId)
                if screen == "save-copies" {
                    // Copies in the saves folder, and those nxnative made here.
                    GallerySaves.writeFolderCopies(titleId: titleId)
                    GallerySaves.writeStartCopies()
                }
                if work == "saves-newer" {
                    CartoucheSaveBackups.shared.showNewerForGallery("org.nxnative." + titleId.lowercased() + "|gallery",
                                                                    CartoucheSaveNewer(copy: "1.2.0", game: "1.0.0"))
                }
                if screen == "switch-save" {
                    // The save JKSV exported, picked as the page opens.
                    CartoucheSwitchSaveView.galleryPick = { await GallerySaves.switchExport() }
                }
            }
            // What Cartouche keeps of the player's console: nothing, as
            // an earlier scenario may have left some, or the scenario's.
            GalleryConsoleFiles.clear()
            if work == "console-files" {
                GalleryConsoleFiles.prepare()
            }
            if screen == "console-files" {
                // A ZIP copied from a Switch, picked as the page opens.
                GalleryConsoleFiles.preparePick()
                CartoucheConsoleFilesView.galleryPick = { await GalleryConsoleFiles.pick() }
            }
            if work == "album", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId)
                GalleryMods.prepare()
                GalleryAlbum.prepare(titleId: titleId)
            }
            if work == "mods", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId)
                GalleryMods.prepare()
                if screen == "mods" {
                    // A mod that changes the game's code, picked as the page
                    // opens, which an iPhone refuses.
                    CartoucheModsView.galleryPick = { await GalleryMods.codeMod() }
                }
            }
            if screen == "sheet-saves" {
                GallerySaves.bringingDown = true
                CartoucheGameSheetView.galleryToSaves = { scrollTo in await GallerySaves.bringDown(scrollTo) }
                // The sheet at its mods, just below its saves.
                GallerySaves.toMods = work == "mods"
                CartoucheGameSheetView.galleryToMods = work == "mods"
                // Or at its cheats, below its mods.
                GallerySaves.toCheats = work == "cheats"
                CartoucheGameSheetView.galleryToCheats = work == "cheats"
                // Or at its amiibo, below its cheats.
                GallerySaves.toAmiibo = work == "amiibo"
                CartoucheGameSheetView.galleryToAmiibo = work == "amiibo"
                // Or at its album, below its amiibo.
                GallerySaves.toAlbum = work == "album"
                CartoucheGameSheetView.galleryToAlbum = work == "album"
            }
            if work == "amiibo" || work == "amiibo-running", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId)
                GalleryAmiibo.prepare(running: work == "amiibo-running")
                if screen == "amiibo", work == "amiibo" {
                    // A fourth figure and a file that is no amiibo's,
                    // picked as the page opens.
                    CartoucheAmiiboView.galleryPick = { await GalleryAmiibo.pick() }
                }
            }
            if work == "cheats" || work == "cheats-older", let titleId = sheet ?? ownedTitles.first {
                GallerySaves.prepare(titleId: titleId)
                GalleryCheats.prepare(olderAlone: work == "cheats-older")
            }
            if work == "languages-from-files" || work == "languages-unlisted" {
                GalleryLanguages.prepare(fromFiles: work == "languages-from-files")
            }
            if work == "frame-generation" {
                GallerySettings.generateFrames()
            }
            if work == "microphone" {
                GallerySettings.hearPlayer()
            }
            if work == "stretch" {
                GallerySettings.stretchPicture()
            }
            if work == "motion" {
                GallerySettings.aimWithRightStick()
            }
            if work == "log", let titleId = sheet ?? ownedTitles.first {
                GalleryLogs.prepare(titleId: titleId)
            }
            if work == "erasing" {
                CartoucheReset.shared.showForGallery(.erasing)
            }
            if ["mac", "mac-offline", "mac-builds", "mac-crashing", "mac-too-old", "mac-tailscale", "mac-tailscale-off",
                "mac-gpu-no-bc", "mac-gpu-no-bc-converted", "mac-folder-away", "saves-waiting"].contains(work) {
                // The player's Mac, paired, with the games Cartouche Builder
                // built in its Games folder; offline, away from home, the
                // saves of two games wait for it, and for days with
                // saves-waiting; builds, Cartouche Builder
                // at work, which the games' sheets and System show;
                // crashing, a game it built that nxnative crashes; too
                // old, a Cartouche Builder 0.5.0, which shares no builds;
                // Tailscale, its addresses in the tailnet known; folder
                // away, its games folder on a NAS it lost.
                var mac = GalleryMac.paired()
                if work == "mac-tailscale" || work == "mac-tailscale-off" {
                    mac.tailnet = GalleryMac.tailnet
                }
                CartoucheStorageSettings.shared.showForGallery(mac, games: CartoucheBridge.gamesFolder,
                                                               saves: CartoucheBridge.savesFolder)
                CartoucheStoredGames.shared.showForGallery(storedGames(in: CartoucheBridge.gamesFolder), server: mac.name)
                if ["mac-offline", "mac-tailscale-off", "saves-waiting"].contains(work) {
                    CartoucheStorageReach.shared.showOfflineForGallery([mac.id])
                    CartoucheSaveBackups.shared.showWaitingForGallery(2)
                }
                if work == "mac-folder-away" { GalleryGamesFolders.showAway(on: mac) }
                if work == "mac-builds" {
                    CartoucheMacBuildsWatch.gallery = (mac: mac.name, builds: GalleryMac.builds())
                }
                if work == "mac-crashing" {
                    CartoucheMacBuildsWatch.gallery = (mac: mac.name, builds: GalleryMac.crashing())
                }
                if work == "mac-too-old" {
                    CartoucheMacBuildsWatch.galleryTooOld = mac.name
                }
            }
            if work == "games-folders" {
                let catalog = CartoucheCatalog.shared
                GalleryGamesFolders.prepare(owned: ownedTitles.compactMap { catalog.game(titleId: $0) },
                                            sheet: sheet.flatMap { ownedTitles.contains($0) ? nil : catalog.game(titleId: $0) })
            }
            if work == "folder-gone" {
                GalleryGamesFolders.prepareGone(owned: ownedTitles.compactMap { CartoucheCatalog.shared.game(titleId: $0) })
            }
            if work == "folder-gone-both" {
                GalleryGamesFolders.prepareBothGone()
            }
            if work == "saves-folder-gone" {
                GalleryGamesFolders.prepareSavesGone(owned: ownedTitles.compactMap { CartoucheCatalog.shared.game(titleId: $0) })
            }
            if work == "drive-signed-out" {
                // The player's Google Drive, seven days after the sign-in:
                // Google ended it, and the saves of two games wait for it.
                let drive = CartoucheStorageServer(kind: .drive, name: "Google Drive", host: "joueur@example.com",
                                                   username: "123456789012-cartouchegallery.apps.googleusercontent.com")
                CartoucheStorageSettings.shared.showForGallery(drive, games: "Jeux", saves: "Sauvegardes")
                CartoucheStoredGames.shared.showForGallery(storedGames(in: "Jeux"), server: drive.name)
                CartoucheDriveSessions.shared.end(drive.id)
                CartoucheStorageReach.shared.showOfflineForGallery([drive.id])
                CartoucheSaveBackups.shared.showWaitingForGallery(2)
            }
        }
    }

    /// The notice of the sheet's game, which LiveContainer did not sign
    /// whole, zsign failing on one of its libraries, or whose process ended
    /// as iOS refused its signature, a library it needs was missing or iOS
    /// was too old for it, as CartoucheGameActions shows it (failSigning,
    /// stoppedOnError), with the report to copy.
    @MainActor
    private func signingNotice() -> CartoucheGameNotice? {
        let titleId = sheet ?? ownedTitles.first ?? ""
        let name = CartoucheCatalog.shared.game(titleId: titleId)?.name ?? "Game"
        let bundleId = "org.nxnative." + titleId.lowercased()
        let unsigned = CartoucheGameSigning.Failure(reason: .filesNotSigned, fileKind: "framework", files: 1, signedAnyway: true)
        let title: String
        let message: String
        let failure: CartoucheFailure
        var signAgain = true
        switch work ?? "" {
        case "not-signed-install":
            title = CartoucheText.installSignWarning
            message = CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtInstall
            failure = CartoucheFailure(.notSigned, stage: "signing", details: unsigned.details)
        case "not-signed-start":
            title = CartoucheText.notSignedTitle(name)
            message = CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtStart
            failure = CartoucheFailure(.notSigned, stage: "signing", details: unsigned.details)
        case "start-not-installed":
            // Deleted in Files since Cartouche opened (isStillThere).
            title = CartoucheText.startFailed
            message = CartoucheText.shortcutNotInstalled(name)
            failure = CartoucheFailure(.fileMissing)
            signAgain = false
        case "signature-refused":
            let stopped = CartoucheGameSigning.StartFailure(kind: .codeSignature)
            title = CartoucheText.gameStoppedTitle(name)
            message = CartoucheText.gameSignatureRefused
            failure = CartoucheFailure(stopped.cause, stage: "gameProcess", seconds: 1.4, details: stopped.details)
        case "stopped-on-error":
            let stopped = CartoucheGameSigning.StartFailure(kind: .libraryMissing)
            title = CartoucheText.gameStoppedTitle(name)
            message = CartoucheText.gameStoppedOnError
            failure = CartoucheFailure(stopped.cause, stage: "gameProcess", seconds: 1.4, details: stopped.details)
            signAgain = false
        case "stopped-newer-ios":
            let stopped = CartoucheGameSigning.StartFailure(kind: .symbolMissing, needsNewerSystem: true)
            title = CartoucheText.gameStoppedTitle(name)
            message = CartoucheText.gameNeedsNewerIOS("26.2")
            failure = CartoucheFailure(stopped.cause, stage: "gameProcess", seconds: 0.2, details: stopped.details)
            signAgain = false
        default:
            return nil
        }
        let origin: CartoucheReport.Origin = work == "not-signed-install" ? .install : .start
        let report = CartoucheReports.make(origin, title, message: message, failure: failure)
        return CartoucheGameNotice(title: title, message: message, report: report, signAgain: signAgain ? bundleId : nil)
    }

    /// The notices of the sheet's game whose memory nxnative keeps in
    /// files, as CartoucheGameActions shows them (gameDidEnd, checkRoom):
    /// the game closed with no word of why, as up to 0.16.2 when nxnative
    /// stopped it for lack of room; crashed, with its report
    /// (crashNotice); stopped for lack of room, with what was
    /// free and what iOS counted as available; and, before a start, that
    /// it may close, with Play anyway. The figures are made up: a 9 GB pool
    /// and nxnative's 2 GB minimum.
    @MainActor
    private func roomNotice() -> CartoucheGameNotice? {
        let titleId = sheet ?? ownedTitles.first ?? ""
        let name = CartoucheCatalog.shared.game(titleId: titleId)?.name ?? "Game"
        let free = CartoucheText.storageAmount(bytes: 2_400_000_000)
        let available = CartoucheText.storageAmount(bytes: 47_200_000_000)
        switch work ?? "" {
        case "stopped-closed":
            return CartoucheGameNotice(title: CartoucheText.gameStoppedTitle(name), message: CartoucheText.gameStopped)
        case "crashed":
            let title = CartoucheText.gameCrashedTitle(name)
            let crash = CartoucheGameCrash(outcome: "crash", signal: 11, place: "main+0x1a2b3c")
            let report = CartoucheReports.make(.start, title, message: CartoucheText.gameCrashed,
                                               facts: [.init("Crash", crash.words)], telling: false)
            return CartoucheGameNotice(title: title, message: CartoucheText.gameCrashed, report: report)
        case "stopped-space":
            return CartoucheGameNotice(title: CartoucheText.gameStoppedTitle(name),
                                       message: CartoucheText.gameStoppedSpace(free: free, available: available))
        case "start-space":
            let files = CartoucheGameRoom.Files(poolBytes: 9 << 30, minimumBytes: CartoucheGameRoom.defaultMinimumBytes)
            return CartoucheGameNotice(title: CartoucheText.startSpaceTitle(name),
                                       message: CartoucheText.startSpace(needed: CartoucheText.storageAmount(bytes: files.neededBytes),
                                                                         free: CartoucheText.storageAmount(bytes: 7_500_000_000),
                                                                         available: available),
                                       playAnyway: "org.nxnative." + titleId.lowercased())
        default:
            return nil
        }
    }

    /// The player's games as IPAs in FOLDER, as Cartouche Builder leaves
    /// them there: built last night.
    @MainActor
    private func storedGames(in folder: String) -> [CartoucheStoredGame] {
        // The sheet's game too, when the player has it there alone, with
        // what Cartouche read of its build (GalleryBCConversion).
        let notInstalled = sheet.flatMap { ownedTitles.contains($0) || GalleryBCConversion.storedConversion(work) == nil ? nil : $0 }
        return (ownedTitles + [notInstalled].compactMap { $0 }).compactMap { titleId in
            guard let game = CartoucheCatalog.shared.game(titleId: titleId) else { return nil }
            let built = Date().addingTimeInterval(-9 * 3_600)
            var stored = CartoucheStoredGame(
                path: "/\(folder)/\(game.name) [\(titleId)].ipa", size: 21_474_836_480, modified: built,
                bundleId: "org.nxnative." + titleId.lowercased(), displayName: game.name, version: "1.0.0",
                build: CartoucheGameBuild(version: "1.0.0", commit: "7bddb8c1e2f3", chain: "adec7d81d970",
                                          builtAt: built.addingTimeInterval(-120)),
                titleId: titleId, isGame: true)
            if titleId == notInstalled { stored.bcConversion = GalleryBCConversion.storedConversion(work) }
            return stored
        }
    }

    /// What Cartouche's server would answer about the player's games that
    /// nxnative.json does not have: what IGDB has of the catalogue's game
    /// of the same name, if there is one, as the server finds a game by its
    /// name.
    @MainActor
    private func showFound() {
        let catalog = CartoucheCatalog.shared
        var found: [String: CartoucheFoundGame] = [:]
        for game in unknownGames {
            let platform = CartoucheGameWanted.platform(titleId: game.titleId)
            guard let wanted = CartoucheGameWanted(name: game.name, platform: platform),
                  let known = catalog.titleId(matchingName: game.name), let cover = catalog.cover(titleId: known) else { continue }
            let profile = catalog.game(titleId: known)
            found[wanted.key] = CartoucheFoundGame(
                igdb: cover.igdb, name: profile?.name ?? game.name, cover: cover.cover, artwork: cover.artwork,
                genre: profile.flatMap { $0.genre == "other" ? nil : $0.genre } ?? cover.genre,
                platform: platform ?? profile?.platform, summary: cover.summary)
        }
        catalog.showFoundForGallery(found)
    }

    /// A cover of the player's own for the game of TITLEID, as one drawn by
    /// hand: never a game's own art.
    @MainActor
    private func showOwnCover(of titleId: String) {
        let catalog = CartoucheCatalog.shared
        guard let entry = catalog.entries(for: self.apps()).owned.first(where: { $0.titleId == titleId }),
              let picture = GalleryIcon.cover(name: entry.name, key: titleId).jpegData(compressionQuality: 0.9) else { return }
        do {
            try catalog.setPlayerInfo(nil, cover: CartouchePlayerInfoStore.jpeg(from: picture), for: entry)
        } catch {
            NSLog("[Gallery] cannot keep the player's cover: %@", String(describing: error))
        }
    }

    /// The size and the play time of the player's games: the first played
    /// for hours, until yesterday, the second for a while this morning, the
    /// third not yet.
    @MainActor
    private func showStats() {
        let sizes: [CartoucheGameSize] = [CartoucheGameSize(bundle: 21_474_836_480, data: 327_155_712),
                                          CartoucheGameSize(bundle: 14_173_392_076, data: 48_234_496),
                                          CartoucheGameSize(bundle: 3_113_851_290, data: 6_291_456)]
        let times: [CartouchePlayTime] = [
            CartouchePlayTime(seconds: 45_240, sessions: 23, firstPlayed: Date().addingTimeInterval(-9 * 86_400),
                              lastPlayed: Date().addingTimeInterval(-86_400)),
            CartouchePlayTime(seconds: 2_820, sessions: 2, firstPlayed: Date().addingTimeInterval(-4 * 3_600),
                              lastPlayed: Date().addingTimeInterval(-3 * 3_600)),
        ]
        var shownSizes: [String: CartoucheGameSize] = [:]
        var shownTimes: [String: CartouchePlayTime] = [:]
        for (index, titleId) in ownedTitles.enumerated() {
            let bundleId = "org.nxnative." + titleId.lowercased()
            if index < sizes.count { shownSizes[bundleId] = sizes[index] }
            if index < times.count { shownTimes[bundleId] = times[index] }
        }
        CartoucheGameStats.shared.showForGallery(sizes: shownSizes, playTimes: shownTimes)
    }

    /// The game a newer build is in the games folder of (work: newer-build,
    /// and offline, away from the games folder): the sheet's, or the first
    /// of the player's.
    private var updatedTitle: String? { work == "newer-build" || work == "offline" ? sheet ?? ownedTitles.first : nil }

    /// The sheet's game, or the first of the player's, paused behind the
    /// console (work: paused), or as it lost its last controller (work:
    /// paused-controller), or one that saves before it ends (work:
    /// paused-saves).
    @MainActor
    func pause(among apps: [LCAppModel]) {
        guard let work, ["paused", "paused-controller", "paused-saves", "amiibo-running"].contains(work),
              let titleId = sheet ?? ownedTitles.first,
              let app = apps.first(where: { $0.appInfo.relativeBundlePath == titleId + ".app" }) else { return }
        CartoucheGameActions.shared.savesAsItEnds = work == "paused-saves"
        CartoucheGameActions.shared.showRunningForGallery(app, forController: work == "paused-controller")
    }

    /// The iPhone's translations of what testers wrote on the sheet of the
    /// testers' results, as it makes them in French, which the simulator
    /// cannot; none kept for the other scenarios.
    @MainActor
    private func showTranslations() {
        try? FileManager.default.removeItem(at: CartoucheTranslations.defaultFile)
        guard screen == "sheet", category == "results",
              let language = CartoucheGameSummaryView.language?.minimalIdentifier, language == "fr" else { return }
        for (text, translation) in GalleryTranslations.french {
            CartoucheTranslations.shared.keep(translation, of: text, into: language)
        }
    }

    /// What capture.sh needs to cut the screen out of the simulator's
    /// screenshot, or to turn it the right way up (screenshot.swift).
    struct Ready: Encodable {
        let scale: Double
        /// The size of the window's screen in pixels, upright: on a simulator
        /// with more than one display, such as the iPhone Duo with its outer
        /// and inner ones, capture.sh takes the display of this size.
        let pixels: [Double]
        /// The window's top left corner on the screen, in points.
        let origin: [Double]
        let window: [Double]
        let orientation: String
    }

    /// Turns the gallery sideways if the scenario asks, upright on a
    /// device's simulator otherwise, then, once the layout, the stage's
    /// colours and the cartridges have settled, says so.
    @MainActor
    func settle() {
        let scene = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first
        if landscape, let scene {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { error in
                NSLog("[Gallery] cannot turn sideways: %@", String(describing: error))
            }
        }
        guard let ready else { return }
        // Upright on a device's simulator, for a scenario that does not turn
        // sideways: iOS opens the gallery turned as it was before, after
        // duo-sim-home-landscape too. On Ad's Mac, in run 43536103765, seven
        // scenarios of the iPhone Duo came out sideways, the first of them
        // duo-sim-home, then the next ones white or faded as iOS turned the
        // gallery upright again.
        let upright = !landscape && size == nil
        if upright, let scene {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { error in
                NSLog("[Gallery] cannot turn upright: %@", String(describing: error))
            }
        }
        Task { @MainActor in
            // Turned first, for up to 30 s: on the iPhone Duo of run
            // 43275681933, beside two builds of the app on Ad's Mac, the
            // simulator had not turned the scene by the time the gallery
            // said it had settled, upright.
            if landscape || upright, let scene {
                for _ in 0..<120 {
                    let now = scene.effectiveGeometry.interfaceOrientation
                    if landscape ? now.isLandscape : now == .portrait { break }
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
            try? await Task.sleep(for: .seconds(3))
            // Game Mode, which comes 1.5 s after Cartouche first measured its
            // memory, and the next measurement after, 2 s later at most
            // (work: game-mode-later), for up to 10 s more.
            for _ in 0..<40 where !GalleryState.gameModeSettled {
                try? await Task.sleep(for: .milliseconds(250))
            }
            // The sheet on its way down to its saves, for up to 15 s more.
            for _ in 0..<60 where GallerySaves.bringingDown {
                try? await Task.sleep(for: .milliseconds(250))
            }
            // The covers the screen shows, from IGDB, for up to 20 s more.
            for _ in 0..<40 {
                let pending = await CartoucheCoverStore.shared.pending
                if pending == 0 { break }
                try? await Task.sleep(for: .milliseconds(500))
            }
            // iOS's notification service, for as long as it takes: minutes,
            // on a simulator that has just booted.
            if readyWithIOS { _ = await CartoucheRenewal.alertStatus() }
            guard let scene, let window = scene.windows.first else {
                NSLog("[Gallery] no window to measure")
                return
            }
            let frame = window.convert(window.bounds, to: scene.screen.coordinateSpace)
            let orientation = switch scene.effectiveGeometry.interfaceOrientation {
            case .landscapeLeft: "landscapeLeft"
            case .landscapeRight: "landscapeRight"
            case .portraitUpsideDown: "portraitUpsideDown"
            default: "portrait"
            }
            let pixels = scene.screen.nativeBounds.size
            let report = Ready(scale: Double(scene.screen.scale),
                               pixels: [Double(pixels.width), Double(pixels.height)],
                               origin: [Double(frame.minX), Double(frame.minY)],
                               window: [Double(frame.width), Double(frame.height)],
                               orientation: orientation)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("ready-\(ready).json")
            do {
                try JSONEncoder().encode(report).write(to: url, options: .atomic)
            } catch {
                NSLog("[Gallery] cannot write %@: %@", url.path, String(describing: error))
            }
        }
    }

    /// The apps that are not nxnative games (works other-apps and
    /// installed-not-a-game): a name, a bundle identifier of no nxnative
    /// game, and a key for the colours of their icon.
    static let otherApps: [(name: String, identifier: String)] = [
        ("Pocket Notes", "com.example.pocketnotes"),
        ("Sky Radar", "com.example.skyradar"),
    ]

    func apps() -> [LCAppModel] {
        let others = work == "other-apps" || work == "installed-not-a-game" ? Self.otherApps.map { app in
            LCAppModel(appInfo: LCAppInfo(name: app.name, identifier: app.identifier, folder: app.identifier + ".app",
                                          icon: GalleryIcon.make(name: app.name, key: app.identifier)))
        } : []
        return games() + others
    }

    /// The player's games.
    private func games() -> [LCAppModel] {
        ownedTitles.compactMap { titleId in
            guard let name = name(of: titleId) else { return nil }
            let info = LCAppInfo(name: name, identifier: "org.nxnative." + titleId.lowercased(),
                                 folder: titleId + ".app", icon: GalleryIcon.make(name: name, key: titleId))
            if titleId == sheet {
                GalleryBCConversion.install(info, work: work)
                GalleryCheats.install(info, work: work)
            }
            if titleId == updatedTitle {
                // Installed four days ago, from an older commit of nxnative.
                info.infoPlist = NSMutableDictionary(dictionary: ["CFBundleShortVersionString": "1.0.0", "DMCommit": "52124866a1b2",
                                                                  "DMChain": "844bf1a5ea8f"])
                info.installationDate = Date().addingTimeInterval(-4 * 86_400)
            }
            return LCAppModel(appInfo: info)
        }
    }
}

@main
struct CartoucheGalleryApp: App {
    private let scenario: GalleryScenario
    /// LiveContainer's model, as the gallery stands it in.
    @ObservedObject private var model = DataManager.shared.model

    init() {
        GalleryTest.start()
        scenario = GalleryScenario.fromArguments()
        scenario.prepare()
        // The player's games before any screen, as LiveContainer lists them
        // as it starts: Siri may ask for one before the console shows.
        DataManager.shared.model.apps = scenario.apps()
        MainActor.assumeIsolated {
            GalleryTest.prepared()
            GalleryShortcut.start()
            GalleryOpenedFile.start()
        }
    }

    var body: some Scene {
        WindowGroup {
            content
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .overlay(alignment: .bottomLeading) {
                    if GalleryTest.isOn {
                        GalleryWatchReadout()
                            .frame(width: 2, height: 2)
                            .allowsHitTesting(false)
                    }
                }
                .onAppear {
                    scenario.sizeText()
                    scenario.pause(among: model.apps)
                    scenario.settle()
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let size = scenario.size {
            ZStack(alignment: .topLeading) {
                Color.black
                screen
                    .safeAreaPadding(scenario.insets)
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }
            .ignoresSafeArea()
            .environment(\.horizontalSizeClass, scenario.widthClass ?? (size.width >= 600 ? .regular : .compact))
            .environment(\.verticalSizeClass, size.height >= 600 ? .regular : .compact)
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
        } else {
            screen
        }
    }

    @ViewBuilder
    private var screen: some View {
        let entries = CartoucheCatalog.shared.entries(for: model.apps, stored: CartoucheStoredGames.shared.games,
                                                      cloud: CartoucheCloudLink.shared.builtGames)
        switch scenario.screen {
        case "library":
            // Every game, open over the home as the player opens it, beside
            // the sheet of the game in focus on an iPhone Duo unfolded once
            // the player has a game.
            CartoucheGamesView(showingLibrary: true)
        case "sheet", "sheet-mac", "sheet-saves":
            if let entry = entries.all.first(where: { $0.titleId == scenario.sheet }) {
                GallerySheetScreen(entry: entry, opensOnManagement: scenario.category == "manage",
                                   hasNoGame: entries.owned.isEmpty)
            }
        case "gameinfo":
            if let entry = entries.owned.first(where: { $0.titleId == scenario.sheet }) {
                NavigationStack {
                    CartoucheGameInfoView(entry: entry, onClose: {})
                }
            }
        case "gamelog", "gamelog-answered", "gamelog-sent":
            if let entry = entries.owned.first(where: { $0.titleId == scenario.sheet }), let app = entry.app,
               let folder = CartoucheGameActions.shared.logs(of: app) {
                NavigationStack {
                    if scenario.screen == "gamelog-sent" {
                        CartoucheGameLogSentView(share: GalleryLogs.share(of: folder), tileKey: entry.tileKey)
                    } else {
                        CartoucheGameLogView(folder: folder, tileKey: entry.tileKey,
                                             trouble: scenario.screen == "gamelog-answered" ? .crash : nil)
                    }
                }
            }
        case "shortcuts":
            if let entry = entries.owned.first(where: { $0.titleId == scenario.sheet }),
               let id = entry.app?.appInfo.bundleIdentifier() {
                NavigationStack {
                    CartoucheGameShortcutsView(id: id, name: entry.name)
                }
            }
        case "settings":
            if let entry = entries.all.first(where: { $0.titleId == scenario.sheet }), let app = entry.app {
                NavigationStack {
                    CartoucheGameSettingsView(model: settings(for: app, entry: entry), onNxnativeScreen: {})
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button(CartoucheText.done) {}
                            }
                        }
                }
            }
        case "setup":
            NavigationStack {
                CartoucheSetupView()
            }
        case "signin":
            CartoucheSignInView()
        case "signing":
            NavigationStack {
                CartoucheSigningView(certificate: scenario.signingTrial?.certificate)
            }
        case "guide":
            NavigationStack {
                CartoucheGuideView(entries: entries, onInstall: { _ in }, onInstallCloud: { _ in }, onImport: { _ in },
                                   onPlay: { _ in })
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(CartoucheText.done) {}
                        }
                    }
            }
        case "system", "mac-builds":
            CartoucheSystemView()
        case "tunnel":
            // As the home's banner opens it.
            NavigationStack {
                CartoucheTunnelView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(CartoucheText.done) {}
                        }
                    }
            }
        case "check":
            // As System opens it (decision 243).
            NavigationStack {
                CartoucheInstallCheckView()
            }
        case "controller-pause":
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }) {
                GalleryControllerPause(name: entry.name, tileKey: entry.tileKey)
            }
        case "game-saving":
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }) {
                GalleryGameSaving(name: entry.name, tileKey: entry.tileKey, offers: true)
            }
        case "home-in-place", "home-in-place-paused", "home-in-place-saving":
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }) {
                GalleryHomeInPlace(name: entry.name, tileKey: entry.tileKey, paused: scenario.screen != "home-in-place",
                                   saves: scenario.screen == "home-in-place-saving")
            }
        case "console-files":
            // As System opens it.
            NavigationStack {
                CartoucheConsoleFilesView()
            }
        case "cloud":
            // As System opens it.
            NavigationStack {
                CartoucheCloudPage()
            }
            .preferredColorScheme(.dark)
        case "nightly":
            NavigationStack {
                CartoucheNightlyRenewalView()
            }
        case "storage":
            NavigationStack {
                CartoucheStorageView()
            }
        case "storage-smb":
            // As the Storage page opens it, once the player signed in to
            // list the shared folders of a NAS nearby.
            NavigationStack {
                CartoucheStorageServerForm(server: GallerySMB.server(scenario.work))
            }
        case "storage-mac":
            // As the Storage page opens it, for a Mac not paired yet, or for
            // the player's Mac (work mac-tailscale).
            NavigationStack {
                CartoucheStorageMacForm(server: scenario.work == "mac-tailscale"
                                        ? CartoucheStorageSettings.shared.servers.first(where: { $0.kind == .mac }) ?? GalleryMac.paired()
                                        : CartoucheStorageServer(kind: .mac, name: ""))
            }
        case "storage-drive":
            // As the Storage page opens it, to add a Google Drive.
            NavigationStack {
                CartoucheStorageDriveForm(server: CartoucheStorageServer(kind: .drive, name: ""))
            }
        case "storage-drive-guide":
            NavigationStack {
                CartoucheDriveGuideView()
            }
        case "storage-names":
            // As the Storage page opens it.
            NavigationStack {
                CartoucheNamingView(opening: scenario.category.flatMap(CartoucheNaming.Place.init(rawValue:)))
            }
        case "telemetry":
            NavigationStack {
                CartoucheTelemetryView()
            }
            .preferredColorScheme(.dark)
        case "report":
            NavigationStack {
                CartoucheReportView()
            }
        case "release-notes":
            // As the System page opens it.
            NavigationStack {
                CartoucheReleaseNotesView(notes: Array(CartoucheWhatsNew.carried.prefix(CartoucheWhatsNew.listed)))
            }
            .preferredColorScheme(.dark)
        case "licences":
            // As the System page opens them, or one of them as they do.
            NavigationStack {
                if let licences = scenario.category == nil ? nil : CartoucheLicences.carried(),
                   let work = licences.works.first(where: { $0.name == scenario.category }) {
                    CartoucheLicenceView(page: licences.page(of: work))
                } else {
                    CartoucheLicencesView()
                }
            }
            .preferredColorScheme(.dark)
        case "reset", "reset-end":
            // As the System page opens it, or at its end.
            NavigationStack {
                CartoucheResetView(confirming: scenario.work == "confirm", showsEnd: scenario.screen == "reset-end")
            }
        case "save-copies":
            // Put back a copy, from the game's sheet: the copies of the
            // saves folder, with work: saves, and those on this iPhone.
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }),
               let app = entry.app, let target = GallerySaves.target(of: app) {
                NavigationStack {
                    CartoucheSaveCopiesView(target: target)
                }
            }
        case "switch-save":
            // The game's saves between the Switch and this iPhone, from its
            // sheet: with work: saves, the save JKSV exported, read.
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }),
               let app = entry.app {
                NavigationStack {
                    CartoucheSwitchSaveView(game: CartoucheSwitchSaveGame(name: entry.name, titleId: entry.titleId, version: "1.0.0",
                                                                          isSwitch2: entry.platform == "switch2",
                                                                          target: GallerySaves.target(of: app),
                                                                          makeTarget: { GallerySaves.target(of: app) },
                                                                          isRunningNow: { false }),
                                            isRunning: false)
                }
            }
        case "album", "album-picture":
            // The game's album, from its sheet, or its newest picture open
            // (work: album, GalleryAlbum).
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }) {
                GalleryAlbumScreen(game: entry.name, opensPicture: scenario.screen == "album-picture")
            }
        case "mods":
            // The game's mods, from its sheet: with work: mods, two on, one
            // off made for an older version, one copied in by hand, and a
            // mod that changes the game's code refused (GalleryMods).
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }),
               let app = entry.app {
                NavigationStack {
                    CartoucheModsView(game: CartoucheSwitchSaveGame(name: entry.name, titleId: entry.titleId,
                                                                    version: GalleryMods.gameVersion,
                                                                    isSwitch2: entry.platform == "switch2",
                                                                    target: GallerySaves.target(of: app),
                                                                    makeTarget: { GallerySaves.target(of: app) },
                                                                    isRunningNow: { false }),
                                      isRunning: false)
                }
            }
        case "cheats":
            // The game's cheats, from its sheet: with work: cheats, a file
            // compiled for its build and its meta file, the master code, a
            // value typed, notes, a section of two, an on and off pair, a
            // cheat that runs once, three ticked, one that writes the
            // game's code, which an iPhone keeps off, one left out, and a
            // file of an older build; with work: cheats-older, that file
            // alone (GalleryCheats).
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }),
               let app = entry.app {
                NavigationStack {
                    CartoucheCheatsView(game: CartoucheSwitchSaveGame(name: entry.name, titleId: entry.titleId,
                                                                      version: GalleryCheats.gameVersion,
                                                                      isSwitch2: entry.platform == "switch2",
                                                                      target: GallerySaves.target(of: app),
                                                                      makeTarget: { GallerySaves.target(of: app) },
                                                                      isRunningNow: { false },
                                                                      bundle: app.appInfo.bundlePath().map { URL(fileURLWithPath: $0, isDirectory: true) }),
                                        isRunning: false)
                }
            }
        case "amiibo":
            // The player's amiibo, from the sheet of its game: with work:
            // amiibo, three, the game starting with the second, and two
            // files picked, a fourth added and one refused; amiibo-running,
            // the game running, to place one on its reader (GalleryAmiibo).
            if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }),
               let app = entry.app {
                NavigationStack {
                    CartoucheAmiiboView(game: CartoucheSwitchSaveGame(name: entry.name, titleId: entry.titleId, version: "1.0.0",
                                                                      isSwitch2: entry.platform == "switch2",
                                                                      target: GallerySaves.target(of: app),
                                                                      makeTarget: { GallerySaves.target(of: app) },
                                                                      isRunningNow: { scenario.work == "amiibo-running" }),
                                        isRunning: scenario.work == "amiibo-running")
                }
            }
        case "root":
            CartoucheRootView()
                .overlay { GalleryGameSavingOverConsole() }
        case "tv":
            if #available(iOS 18.0, *) {
                if let entry = entries.owned.first(where: { $0.titleId == (scenario.sheet ?? scenario.ownedTitles.first) }) {
                    CartoucheTVCard(model: tvCard(for: entry))
                }
            }
        default:
            CartoucheGamesView()
        }
    }

    /// The TV's card for ENTRY's game, as the scenario has it: on screen,
    /// paused or starting.
    @available(iOS 18.0, *)
    @MainActor
    private func tvCard(for entry: CartoucheEntry) -> CartoucheTVCardModel {
        let card = CartoucheTVCardModel()
        card.show(name: entry.name, cover: entry.coverArt, backdrop: entry.backdrop, colorKey: entry.tileKey)
        switch scenario.work {
        case "paused": card.status = .paused
        case "starting": card.status = .starting
        default: card.status = .playing
        }
        return card
    }

    /// The game's settings, on the scenario's category.
    private func settings(for app: LCAppModel, entry: CartoucheEntry) -> CartoucheGameSettingsModel {
        let settings = CartoucheGameActions.shared.settings(for: app, tileKey: entry.tileKey)
        settings.category = scenario.category
        return settings
    }
}

/// A game's sheet, with Cartouche's own memory as the console has it
/// (CartoucheGamesView): measured as it opens, and again for a while
/// after (CartoucheOwnMemoryWatch).
struct GallerySheetScreen: View {
    let entry: CartoucheEntry
    let opensOnManagement: Bool
    /// A player with no game: How to get a game beside Import my copy.
    var hasNoGame = false
    @State private var memory = CartoucheMemoryReading.now()

    var body: some View {
        NavigationStack {
            CartoucheGameSheetView(entry: entry, memory: memory, onPlay: { _ in },
                                   onSettings: { _ in }, onImport: {}, onUninstall: { _ in },
                                   onGuide: hasNoGame ? {} : nil,
                                   opensOnManagement: opensOnManagement)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(CartoucheText.done) {}
                    }
                }
        }
        .modifier(CartoucheOwnMemoryWatch(memory: $memory))
    }
}

/// The player's Mac with Cartouche Builder, as the gallery shows it: found
/// by Bonjour beside another Mac of the house, then paired. Made-up names,
/// ID and address.
enum GalleryMac {
    static let id = "6f1c2b9e-4d3a-4c8e-9b71-2a5d8e0f3c47"

    static let nearby = [
        CartoucheNearbyMac(name: "MacBook Air", macID: id, endpoint: service("MacBook Air")),
        CartoucheNearbyMac(name: "Mac mini", macID: "c2e7a4d1-8b5f-4e3a-a6d9-1f4b7c0e9a28", endpoint: service("Mac mini")),
    ]

    /// The same Macs with this iPhone plugged into the MacBook Air by a
    /// cable, which Bonjour does not find on this network (work: mac-cable).
    static let cabled = [
        CartoucheNearbyMac(name: "MacBook Air", macID: id, endpoint: nil, cabled: true),
        nearby[1],
    ]

    /// The Mac's addresses in the player's tailnet, as its Cartouche Builder
    /// tells them with Tailscale on: made up, never the project's.
    static let tailnet = ["100.101.102.103", "fd7a:115c:a1e0::1"]

    /// The Mac as Cartouche keeps it once paired, at the address it last
    /// reached it at.
    static func paired() -> CartoucheStorageServer {
        CartoucheStorageServer(kind: .mac, name: "MacBook Air", host: "192.168.1.20", port: Int(CartoucheBridge.port), macID: id)
    }

    /// Cartouche Builder at work on the Mac, as it tells Cartouche (work:
    /// mac-builds): Mario Kart World building, its IPA for the iPhone, then
    /// its app for the Mac; Donkey Kong Bananza waiting its turn, for both;
    /// Link's Awakening built for the iPhone this morning; and games the
    /// player has not installed: one whose last build failed yesterday,
    /// one nxnative improved since its last build, one the Mac does not
    /// follow, one whose app for the Mac failed since its IPA was built,
    /// one whose app for the Mac is to build, its IPA up to date, and one
    /// built for the Mac alone (decision 127). What is due built every
    /// night at 3:30. Its words in the gallery's language, as a Mac in
    /// that language says them (stageText in the Mac's Theme.swift).
    static func builds(now: Date = Date()) -> CartoucheBridgeBuilds {
        let hour: TimeInterval = 3_600
        let language = CartoucheText.bundle.preferredLocalizations.first
        let said = { (en: String, fr: String, es: String, de: String) in
            ["fr": fr, "es": es, "de": de][language ?? "en"] ?? en
        }
        let both = ["ios", "mac"]
        return CartoucheBridgeBuilds(running: true, games: [
            .init(id: "0400C3F00006E000", name: "Mario Kart World", state: "building", reasons: ["changes"],
                  progress: 0.42, step: said("Compiling shaders for the iPhone", "Compilation des shaders pour l’iPhone",
                                                 "Compilando los shaders para el iPhone", "Shader für das iPhone werden kompiliert"),
                  left: 21 * 60, built: now.addingTimeInterval(-3 * 24 * hour), followed: true, stoppable: true, stopping: false,
                  platforms: both, makes: both, now: "ios",
                  mac: CartoucheBridgeBuilds.MacApp(built: now.addingTimeInterval(-3 * 24 * hour + 1_800))),
            .init(id: "040074A01BF12000", name: "Donkey Kong Bananza", state: "queued", reasons: ["changes"], turn: 1,
                  built: now.addingTimeInterval(-6 * 24 * hour), followed: true, stoppable: true, stopping: false,
                  platforms: both, makes: both, mac: CartoucheBridgeBuilds.MacApp(built: now.addingTimeInterval(-6 * 24 * hour + 2_400))),
            .init(id: "01006BB00C6F0000", name: "The Legend of Zelda: Link's Awakening", state: "up_to_date",
                  built: now.addingTimeInterval(-9 * hour), followed: true, platforms: ["ios"]),
            .init(id: "01003FC01670C000", name: "13 Sentinels: Aegis Rim", state: "failed",
                  failed: now.addingTimeInterval(-26 * hour),
                  error: said("Building the app stopped: Xcode found no iOS SDK.",
                              "La construction de l’app s’est arrêtée\u{00A0}: Xcode n’a trouvé aucun SDK iOS.",
                              "La compilación de la app se detuvo: Xcode no encontró ningún SDK de iOS.",
                              "Das Erstellen der App wurde abgebrochen: Xcode hat kein iOS-SDK gefunden."),
                  followed: true, platforms: ["ios"]),
            .init(id: "0100B7C00933A000", name: "Pikmin 4", state: "due", reasons: ["changes"],
                  built: now.addingTimeInterval(-12 * 24 * hour), followed: true,
                  platforms: both, mac: CartoucheBridgeBuilds.MacApp(built: now.addingTimeInterval(-12 * 24 * hour + 1_500))),
            .init(id: "0100000000010000", name: "Super Mario Odyssey", state: "not_followed",
                  built: now.addingTimeInterval(-20 * 24 * hour), followed: false, platforms: ["ios"]),
            .init(id: "01004D300C5AE000", name: "Kirby and the Forgotten Land", state: "up_to_date",
                  built: now.addingTimeInterval(-20 * hour), followed: true, platforms: both,
                  mac: CartoucheBridgeBuilds.MacApp(built: now.addingTimeInterval(-8 * 24 * hour), failed: now.addingTimeInterval(-19 * hour),
                             error: said("The shaders for the Mac could not be compiled: Metal refused a pipeline.",
                                         "Les shaders pour le Mac n’ont pas pu être compilés\u{00A0}: Metal a refusé un pipeline.",
                                         "No se pudieron compilar los shaders para el Mac: Metal rechazó un pipeline.",
                                         "Die Shader für den Mac konnten nicht kompiliert werden: Metal hat eine Pipeline abgelehnt."))),
            .init(id: "010093801237C000", name: "Metroid Dread", state: "up_to_date",
                  built: now.addingTimeInterval(-2 * 24 * hour), followed: true, platforms: both, mac: CartoucheBridgeBuilds.MacApp(due: true)),
            .init(id: "0400380020056000", name: "Splatoon Raiders", state: "up_to_date",
                  built: now.addingTimeInterval(-4 * 24 * hour), followed: true, platforms: ["mac"]),
        ], due: 2, nightly: CartoucheBridgeBuilds.Nightly(on: true, hour: 3, minute: 30))
    }

    /// Cartouche Builder with nothing building (work: mac-crashing): Kirby
    /// and the Forgotten Land, which crashes as it starts by the nxnative
    /// it was built from, and runs built again (decision 255); Hollow
    /// Knight: Silksong, which nxnative has not mended yet; and two games
    /// that run, one that nxnative improved since.
    static func crashing(now: Date = Date()) -> CartoucheBridgeBuilds {
        let day: TimeInterval = 86_400
        return CartoucheBridgeBuilds(games: [
            .init(id: "01004D300C5AE000", name: "Kirby and the Forgotten Land", state: "due", reasons: ["crashing"],
                  built: now.addingTimeInterval(-5 * day), followed: true, platforms: ["ios"], crashing: "rebuild"),
            .init(id: "010013C00E930000", name: "Hollow Knight: Silksong", state: "up_to_date", built: now.addingTimeInterval(-2 * day),
                  followed: true, platforms: ["ios"], crashing: "wait"),
            .init(id: "0400C3F00006E000", name: "Mario Kart World", state: "up_to_date", built: now.addingTimeInterval(-3 * day),
                  followed: true, platforms: ["ios"]),
            .init(id: "0100B7C00933A000", name: "Pikmin 4", state: "due", reasons: ["changes"], built: now.addingTimeInterval(-12 * day),
                  followed: true, platforms: ["ios"]),
        ], due: 2, nightly: CartoucheBridgeBuilds.Nightly(on: true, hour: 3, minute: 30))
    }

    private static func service(_ name: String) -> NWEndpoint {
        .service(name: name, type: CartoucheBridge.serviceType, domain: "local.", interface: nil)
    }
}
