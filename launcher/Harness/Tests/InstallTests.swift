//
//  InstallTests.swift
//  CartoucheHarnessTests
//
//  A game's install from an IPA on the iPhone, as the Files picker or
//  another app hands it to Cartouche (CartoucheGameActions.install), its
//  replacement by another build, and its uninstall: what LiveContainer
//  unpacks, signs and keeps, what the console shows, and what the player
//  reads when it goes wrong.
//

import Combine
import XCTest
@testable import CartoucheHarness

final class InstallTests: HarnessCase {
    // MARK: A game

    func testInstallsAGameFromItsIPA() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)

        XCTAssertTrue(model.apps.contains(app))
        XCTAssertEqual(app.appInfo.bundleIdentifier(), game.bundleIdentifier)
        XCTAssertEqual(app.appInfo.displayName(), game.name)
        XCTAssertEqual(app.appInfo.relativeBundlePath, game.bundleIdentifier + ".app")
        let bundle = try bundle(of: app)
        XCTAssertEqual(bundle.deletingLastPathComponent().standardizedFileURL.path, LCPath.bundlePath.standardizedFileURL.path)

        // The whole game, as nxnative built it, and what LiveContainer
        // added: its record of the app, the signature and the profile.
        let files = listing(of: bundle)
        for expected in ["Info.plist", game.executable, "PkgInfo", "dm/", "dm/launcher.json", "dm/settings.tsv", "romfs.img",
                         "Frameworks/MoltenVK.framework/MoltenVK", "Frameworks/MoltenVK.framework/Info.plist",
                         "LCAppInfo.plist", "_CodeSignature/CodeResources", "embedded.mobileprovision"] {
            XCTAssertTrue(files.contains(expected), "\(expected) is in the installed game: \(files)")
        }
        XCTAssertEqual(try Data(contentsOf: bundle.appendingPathComponent("romfs.img")),
                       HarnessRomFS.image(bytes: game.romfsBytes, seed: game.titleId))
        XCTAssertEqual(try Data(contentsOf: bundle.appendingPathComponent("dm/launcher.json")), game.launcherJSON)
        let attributes = try FileManager.default.attributesOfItem(atPath: bundle.appendingPathComponent(game.executable).path)
        let mode = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? 0
        XCTAssertEqual(mode & 0o111, 0o111, "the executable stays executable")

        // Signed once, with the certificate LiveContainer has, and patched.
        XCTAssertEqual(HarnessLC.signed, [bundle.path])
        XCTAssertTrue(HarnessLC.signatureIsValid(bundle.appendingPathComponent(game.executable).path))
        XCTAssertEqual((app.appInfo.info()?["LCPatchRevision"] as? NSNumber)?.intValue, 7)
        XCTAssertTrue(app.appInfo.spoofSDKVersion)
        let installedAt: Date? = app.appInfo.installationDate
        XCTAssertLessThan(abs(try XCTUnwrap(installedAt).timeIntervalSinceNow), 60)
        // No data folder until it starts.
        XCTAssertNil(app.appInfo.dataUUID)
        XCTAssertTrue(app.uiContainers.isEmpty)

        // Cartouche knows the game, and the console shows it.
        XCTAssertEqual(CartoucheCatalog.shared.gameTitle(of: app), game.titleId.uppercased())
        XCTAssertEqual(CartoucheCatalog.shared.entries(for: [app]).owned.first?.game?.titleId, game.titleId)
        XCTAssertTrue(actions.installed === app)
        XCTAssertFalse(FileManager.default.fileExists(atPath: unpackingFolder.path), "the unpacked IPA is gone")
        XCTAssertTrue(FileManager.default.fileExists(atPath: try HarnessIPA.game(game).path), "the player's IPA stays")
    }

    func testAnInstalledGameIsThereWhenCartoucheStartsAgain() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)
        let spoofed = app.appInfo.info()?["spoofSDKVersion"] as? NSNumber

        // LiveContainer lists its apps again, from its folders.
        HarnessLC.loadApps()
        let again = try XCTUnwrap(self.app(game.bundleIdentifier))
        XCTAssertFalse(again === app)
        XCTAssertEqual(model.apps.count, 1)
        XCTAssertEqual(again.appInfo.relativeBundlePath, app.appInfo.relativeBundlePath)
        XCTAssertEqual(again.appInfo.displayName(), game.name)
        XCTAssertEqual((again.appInfo.info()?["LCPatchRevision"] as? NSNumber)?.intValue, 7)
        XCTAssertEqual(again.appInfo.info()?["spoofSDKVersion"] as? NSNumber, spoofed)
        XCTAssertEqual(CartoucheCatalog.shared.gameTitle(of: again), game.titleId.uppercased())
    }

    func testAnIPAAnotherAppOpenedCartoucheWithGoesOnceInstalled() async throws {
        let game = HarnessGame.plain(1)
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let ipa = inbox.appendingPathComponent("\(game.name).ipa")
        try FileManager.default.moveItem(at: try HarnessIPA.game(game), to: ipa)

        openFromAnotherApp(ipa)
        XCTAssertEqual(actions.work?.kind, .installing)
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(game.bundleIdentifier))
        XCTAssertFalse(FileManager.default.fileExists(atPath: ipa.path), "the copy iOS made in Inbox goes")
    }

    func testTheConsoleFollowsTheInstallStepByStep() async throws {
        let stages = HarnessBox<[String]>([])
        let fractions = HarnessBox<[Double]>([])
        let watching = actions.$work.sink { work in
            guard let work else { return }
            if stages.value.last != work.stage { stages.value.append(work.stage) }
            if let fraction = work.fraction { fractions.value.append(fraction) }
        }
        defer { watching.cancel() }
        HarnessLC.signingTime = 0.5

        _ = try await installed(.plain())
        XCTAssertEqual(stages.value, ["checking", "unpacking", "signing"])
        XCTAssertGreaterThanOrEqual(fractions.value.max() ?? 0, 0.8, "the fraction reaches the signing: \(fractions.value)")
        XCTAssertTrue(fractions.value.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    func testAnInstallUnderWayTakesNoOther() async throws {
        let first = HarnessGame.plain(0)
        let second = HarnessGame.plain(1)
        HarnessLC.signingTime = 1
        actions.install(try HarnessIPA.game(first))
        XCTAssertNotNil(actions.work)
        actions.install(try HarnessIPA.game(second))
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNotNil(app(first.bundleIdentifier))
        XCTAssertNil(app(second.bundleIdentifier))
        XCTAssertEqual(model.apps.count, 1)
    }

    func testAFolderOfTheSameNameThatNoAppUsesIsLeftAlone() async throws {
        let game = HarnessGame.plain()
        let taken = LCPath.bundlePath.appendingPathComponent(game.bundleIdentifier + ".app", isDirectory: true)
        try write("left over", in: taken, at: "leftover.txt")

        let app = try await installed(game)
        let folder = try XCTUnwrap(app.appInfo.relativeBundlePath)
        XCTAssertTrue(folder.hasPrefix(game.bundleIdentifier + "_") && folder.hasSuffix(".app"), folder)
        XCTAssertTrue(exists(taken, "leftover.txt"))
    }

    func testOnlyThePrimaryCartoucheInstalls() async throws {
        HarnessLC.appURLScheme = "cartouche2"
        model.updateMultiLCStatus()
        actions.install(try HarnessIPA.game(.plain()))
        XCTAssertNil(actions.work)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, "lc.appList.manageInPrimaryTip".loc)
        XCTAssertTrue(model.apps.isEmpty)
    }

    // MARK: A GPU nxnative refuses

    func testOnAGPUNxnativeRefusesTheConsoleAsksFirstAndInstallsOnceThePlayerSaysSo() async throws {
        // As an iPhone 13 Pro or 15: no BC-compressed textures
        // (docs/decisions.md, 67).
        HarnessLC.readsBCTextures = false
        let game = HarnessGame.plain()
        let ipa = try HarnessIPA.game(game)
        actions.install(ipa)
        // Its build is read first: nxnative's own, which converts nothing.
        XCTAssertEqual(actions.work?.stage, "checking")
        try await waitUntil("its build is read") { actions.installQuestion != nil }
        XCTAssertNil(actions.work, "nothing starts before the player answers")
        let question = try XCTUnwrap(actions.installQuestion)
        XCTAssertEqual(question.source, .file(ipa))
        XCTAssertEqual(question.name, "\(game.name) [\(game.titleId)]")

        actions.installAnyway(question)
        XCTAssertNil(actions.installQuestion)
        XCTAssertEqual(actions.work?.kind, .installing)
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(game.bundleIdentifier))
        XCTAssertEqual(HarnessLC.signed.count, 1)
    }

    func testOnAGPUNxnativeRefusesCancelInstallsNothing() async throws {
        HarnessLC.readsBCTextures = false
        let ipa = try HarnessIPA.game(.plain())
        actions.install(ipa)
        try await waitUntil("its build is read") { actions.installQuestion != nil }
        let question = try XCTUnwrap(actions.installQuestion)
        actions.dropInstall(question)
        XCTAssertNil(actions.installQuestion)
        try await pause(0.3)
        XCTAssertNil(actions.work)
        XCTAssertNil(actions.notice)
        assertNothingInstalled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipa.path), "the player's IPA stays")
    }

    func testAnInstallAskedForMeanwhileTakesThePlaceOfTheQuestion() async throws {
        HarnessLC.readsBCTextures = false
        // The first from another app, whose copy in Inbox goes unanswered.
        let first = HarnessGame.plain(0)
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let opened = inbox.appendingPathComponent("\(first.name).ipa")
        try FileManager.default.moveItem(at: try HarnessIPA.game(first), to: opened)
        openFromAnotherApp(opened)
        try await waitUntil("its build is read") { actions.installQuestion != nil }
        XCTAssertEqual(actions.installQuestion?.source, .file(opened))

        let second = HarnessGame.plain(1)
        let picked = try HarnessIPA.game(second)
        actions.install(picked)
        try await waitUntil("its build is read") { actions.installQuestion?.source == .file(picked) }
        let question = try XCTUnwrap(actions.installQuestion)
        XCTAssertEqual(question.source, .file(picked), "one question at a time: the newest")
        XCTAssertFalse(FileManager.default.fileExists(atPath: opened.path), "the copy iOS made goes, as after Cancel")

        actions.installAnyway(question)
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNotNil(app(second.bundleIdentifier))
        XCTAssertNil(app(first.bundleIdentifier))
    }

    /// An IPA built by a fork of nxnative that converts the textures, as
    /// Cartouche Cloud builds one from nxnative-nobc for an iPhone 11 to 15
    /// (decision 176): its build read, it installs without the question.
    func testOnAGPUNxnativeRefusesAFileWhoseBuildConvertsInstallsWithoutAsking() async throws {
        HarnessLC.readsBCTextures = false
        var game = HarnessGame.plain(HarnessCatalog.drawnWithNVN[0])
        game.convertsBC = true
        let ipa = try HarnessIPA.game(game)
        actions.install(ipa)
        XCTAssertEqual(actions.work?.stage, "checking")
        try await waitUntil("the install is over") { actions.work == nil && app(game.bundleIdentifier) != nil }
        XCTAssertNil(actions.installQuestion)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, 1)
    }

    func testOnAGPUThatReadsBCTexturesNothingIsAsked() async throws {
        let ipa = try HarnessIPA.game(.plain())
        actions.install(ipa)
        XCTAssertNil(actions.installQuestion)
        XCTAssertEqual(actions.work?.kind, .installing)
        try await waitUntil("the install is over") { actions.work == nil }
    }

    // MARK: Another build of a game installed

    func testAnotherBuildReplacesTheGameWithItsSavesAndSettings() async throws {
        var game = HarnessGame.plain()
        let first = try await installed(game)
        // Its first start made its data folder, where it saved.
        _ = actions.settings(for: first, tileKey: "")
        let folder = try dataFolder(of: first)
        try write("level 12", in: folder, at: "Documents/save/slot1.bin")
        first.appInfo.orientationLock = .landscape
        first.appInfo.selectedLanguage = "fr"
        first.appInfo.doSymlinkInbox = true

        game.version = "1.1.0"
        game.commit = "0d9b6358aa11bb22cc33dd44ee55ff6677889900"
        game.romfsBytes = 256 << 10
        let second = try await installed(game)

        XCTAssertFalse(second === first)
        XCTAssertFalse(model.apps.contains(first))
        XCTAssertEqual(model.apps.filter { $0.appInfo.bundleIdentifier() == game.bundleIdentifier }.count, 1)
        XCTAssertEqual(second.appInfo.relativeBundlePath, first.appInfo.relativeBundlePath)
        XCTAssertEqual(second.appInfo.version(), "1.1.0")
        let bundle = try bundle(of: second)
        XCTAssertEqual(try Data(contentsOf: bundle.appendingPathComponent("romfs.img")).count, 256 << 10)
        XCTAssertEqual((second.appInfo.info()?["LCPatchRevision"] as? NSNumber)?.intValue, 7)

        // Its data folder and settings, as the Apps tab's Replace carries them.
        XCTAssertEqual(try dataFolder(of: second), folder)
        XCTAssertEqual(second.uiContainers.map(\.folderName), [folder.lastPathComponent])
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("Documents/save/slot1.bin"), encoding: .utf8), "level 12")
        XCTAssertEqual(second.appInfo.orientationLock, .landscape)
        XCTAssertEqual(second.appInfo.selectedLanguage, "fr")
        XCTAssertTrue(second.appInfo.doSymlinkInbox)
        XCTAssertEqual(HarnessLC.signed.count, 2, "each build is signed")
        XCTAssertEqual(CartoucheInstalledBuilds.installedBuild(of: second).version, "1.1.0")
        XCTAssertEqual(CartoucheInstalledBuilds.installedBuild(of: second).commit, game.commit)
    }

    /// iOS may end Cartouche, or the player close it, while it signs the new
    /// copy of a game, in place already: opened again, Cartouche lists that
    /// copy as its folder describes it. It has the settings and the saves of
    /// the former one by then, and Play signs it again, whole.
    func testAnUpdateCutShortAsItIsSignedKeepsTheSavesAndSettings() async throws {
        var game = HarnessGame.plain()
        let first = try await installed(game)
        _ = actions.settings(for: first, tileKey: "")
        let folder = try dataFolder(of: first)
        first.appInfo.selectedLanguage = "fr"
        let place = try bundle(of: first)

        game.version = "1.1.0"
        HarnessLC.signingTime = 2
        actions.install(try HarnessIPA.game(game))
        try await waitUntil("the new copy is signed") { actions.work?.stage == "signing" }
        let cut = try XCTUnwrap(LCAppInfo(bundlePath: place.path))
        XCTAssertEqual(cut.version(), "1.1.0")
        XCTAssertEqual(cut.dataUUID, folder.lastPathComponent)
        XCTAssertEqual(LCAppModel(appInfo: cut).uiContainers.map(\.folderName), [folder.lastPathComponent])
        XCTAssertEqual(cut.selectedLanguage, "fr")
        XCTAssertNotNil(cut.installationDate)
        XCTAssertEqual(cut.cartoucheSigningFailure, "crashDuringSign", "Play signs it again, whole")

        try await waitUntil("the install is over") { actions.work == nil }
        let second = try XCTUnwrap(app(game.bundleIdentifier))
        XCTAssertNil(second.appInfo.cartoucheSigningFailure)
        XCTAssertEqual(try dataFolder(of: second), folder)
    }

    // MARK: Uninstall

    func testAnUninstalledGameLeavesItsSavesForItsNextInstall() async throws {
        let game = HarnessGame.plain()
        let first = try await installed(game)
        _ = actions.settings(for: first, tileKey: "")
        let folder = try dataFolder(of: first)
        try write("level 3", in: folder, at: "Documents/save/slot1.bin")
        try write("shaders", in: folder, at: "Library/Caches/shaders.bin")
        try write("upload", in: folder, at: "tmp/upload.bin")
        try write("scratch", in: folder, at: "Documents/temp/scratch.bin")
        let bundlePath = try bundle(of: first).path

        actions.uninstall(first, erasingData: false)
        XCTAssertEqual(actions.work?.kind, .uninstalling)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNil(app(game.bundleIdentifier))
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundlePath))
        XCTAssertTrue(exists(folder, "Documents/save/slot1.bin"), "the saves stay")
        XCTAssertFalse(exists(folder, "Library/Caches"), "what the game makes again goes")
        XCTAssertFalse(exists(folder, "tmp"))
        XCTAssertFalse(exists(folder, "Documents/temp"))
        XCTAssertTrue(HarnessLC.removedKeychains.isEmpty)

        // Installed again, it takes them back.
        let second = try await installed(game)
        XCTAssertEqual(second.appInfo.dataUUID, folder.lastPathComponent)
        XCTAssertEqual(second.uiContainers.map(\.folderName), [folder.lastPathComponent])
        XCTAssertEqual(second.uiSelectedContainer?.folderName, folder.lastPathComponent)
        XCTAssertTrue(exists(folder, "Documents/save/slot1.bin"))
    }

    func testUninstallingWithTheSavesErasesThemAndTheGamesKeychain() async throws {
        let game = HarnessGame.plain()
        let first = try await installed(game)
        _ = actions.settings(for: first, tileKey: "")
        let folder = try dataFolder(of: first)
        try write("level 3", in: folder, at: "Documents/save/slot1.bin")
        // LiveContainer listed it as it started.
        HarnessLC.loadApps()
        let listed = try XCTUnwrap(app(game.bundleIdentifier))
        XCTAssertTrue(model.appDataFolderNames.contains(folder.lastPathComponent))

        actions.uninstall(listed, erasingData: true)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertEqual(HarnessLC.removedKeychains, [folder.lastPathComponent])
        XCTAssertFalse(model.appDataFolderNames.contains(folder.lastPathComponent))
        XCTAssertTrue(model.apps.isEmpty)

        let second = try await installed(game)
        XCTAssertNil(second.appInfo.dataUUID, "nothing left to take back")
        XCTAssertTrue(second.uiContainers.isEmpty)
    }

    // MARK: Deleted in Files

    /// The player deleted the game in Files, to make room, then uninstalls
    /// it: what is left goes too, and nothing says it failed.
    func testAGameDeletedInFilesUninstallsAllTheSame() async throws {
        let game = HarnessGame.plain()
        let deleted = try await installed(game)
        _ = actions.settings(for: deleted, tileKey: "")
        let folder = try dataFolder(of: deleted)
        try write("level 3", in: folder, at: "Documents/save/slot1.bin")
        try FileManager.default.removeItem(at: try bundle(of: deleted))

        actions.uninstall(deleted, erasingData: true)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNil(app(game.bundleIdentifier))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertEqual(HarnessLC.removedKeychains, [folder.lastPathComponent])
    }

    /// The other way round: only the folder of its saves is gone.
    func testAGameWhoseDataFolderIsGoneUninstallsAllTheSame() async throws {
        let game = HarnessGame.plain()
        let listed = try await installed(game)
        _ = actions.settings(for: listed, tileKey: "")
        try FileManager.default.removeItem(at: try dataFolder(of: listed))

        actions.uninstall(listed, erasingData: true)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNil(app(game.bundleIdentifier))
        XCTAssertFalse(FileManager.default.fileExists(atPath: try bundle(of: listed).path))
    }

    /// Back from Files, where the player deleted a game: it leaves the
    /// list, the others stay, and its next install takes its saves back.
    func testAGameDeletedInFilesLeavesTheList() async throws {
        let game = HarnessGame.plain(0)
        let deleted = try await installed(game)
        let kept = try await installed(.plain(1))
        _ = actions.settings(for: deleted, tileKey: "")
        let folder = try dataFolder(of: deleted)
        try write("level 3", in: folder, at: "Documents/save/slot1.bin")

        actions.forgetGamesGone()
        XCTAssertEqual(model.apps, [deleted, kept], "both are there")
        try FileManager.default.removeItem(at: try bundle(of: deleted))
        actions.forgetGamesGone()
        XCTAssertEqual(model.apps, [kept])
        XCTAssertNil(actions.notice)

        let again = try await installed(game)
        XCTAssertEqual(again.appInfo.dataUUID, folder.lastPathComponent)
        XCTAssertTrue(exists(folder, "Documents/save/slot1.bin"))
    }

    // MARK: An app that is no game

    func testAnAppThatIsNoGameInstallsAndCartoucheSaysSo() async throws {
        let notesResult = try await install(try HarnessIPA.app())
        let notes = try XCTUnwrap(notesResult)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installDone)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installNotAGame("Harness Notes"))
        XCTAssertNil(actions.notice?.report, "nothing failed")
        XCTAssertNil(CartoucheCatalog.shared.gameTitle(of: notes))
        XCTAssertTrue(model.apps.contains(notes))
        XCTAssertTrue((UserDefaults.lcShared().stringArray(forKey: "LCGuestURLSchemes") ?? []).contains("harnessnotes"),
                      "LiveContainer answers the app's URL scheme")
    }

    /// An app that is no game is where Cartouche says it is: on the System
    /// page, under Other installed apps, the console showing games only
    /// (decision 154). Up to 0.15.1, Cartouche said it was in Apps,
    /// LiveContainer's tab, which it never shows: nothing listed it.
    func testAnAppThatIsNoGameIsOnTheSystemPageWhereCartoucheSaysItIs() async throws {
        let game = try await installed(.plain())
        let notesResult = try await install(try HarnessIPA.app())
        let notes = try XCTUnwrap(notesResult)
        let message = try XCTUnwrap(actions.notice?.message)
        XCTAssertTrue(message.contains(CartoucheText.systemTab), message)
        XCTAssertTrue(message.contains(CartoucheText.otherAppsTitle), message)
        XCTAssertFalse(message.hasSuffix("Apps."), "Apps, LiveContainer's tab, never shows")
        XCTAssertEqual(CartoucheCatalog.shared.otherApps(among: model.apps), [notes], "the game is not one of them")
        XCTAssertTrue(model.apps.contains(game))
    }

    /// Open, on the System page, starts the app in Cartouche's place, as
    /// LiveContainer's Apps tab did, even with the console kept open: the
    /// console, which shows games only, would have nothing to resume or
    /// quit it from. It says the app opens, not a game.
    func testAnAppThatIsNoGameOpensInCartouchesPlace() async throws {
        XCTAssertTrue(CartoucheGameKeeping.shared.keepsConsoleOpen)
        let notesResult = try await install(try HarnessIPA.app())
        let notes = try XCTUnwrap(notesResult)
        actions.notice = nil
        actions.play(notes)
        XCTAssertEqual(actions.work?.kind, .starting)
        XCTAssertEqual(actions.work?.step, CartoucheText.openSoon)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNil(actions.running, "not behind the console")
        XCTAssertTrue(HarnessScenes.all.isEmpty)
        XCTAssertEqual(HarnessLC.launches.map(\.bundle), [notes.appInfo.relativeBundlePath])
        // No switch of nxnative's in its data folder.
        let folder = try dataFolder(of: notes)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Documents/env.txt").path))
    }

    /// Uninstall, on the System page, takes the app and its data away: the
    /// page no longer lists it.
    func testAnAppThatIsNoGameUninstallsWithItsData() async throws {
        let notesResult = try await install(try HarnessIPA.app())
        let notes = try XCTUnwrap(notesResult)
        actions.notice = nil
        actions.play(notes)
        try await waitUntil("the start is over") { actions.work == nil }
        let folder = try dataFolder(of: notes)
        HarnessLC.loadApps()
        let listed = try XCTUnwrap(app(notes.appInfo.bundleIdentifier() ?? ""))

        actions.uninstall(listed, erasingData: true)
        try await waitUntil("the app is uninstalled") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertTrue(CartoucheCatalog.shared.otherApps(among: model.apps).isEmpty)
    }

    // MARK: Signing

    /// What LiveContainer said as it could not sign the game, in the
    /// report: LiveContainer's words, as the player may send them.
    private func liveContainerSaid() -> String? {
        actions.notice?.report?.facts.first { $0.name == "LiveContainer said" }?.value
    }

    func testAGameTheSignerCannotSignInstallsWithTheReason() async throws {
        HarnessLC.signing = .fails("The signer: the provisioning profile does not match the certificate")
        let appResult = try await install(try HarnessIPA.game(.plain()))
        let app = try XCTUnwrap(appResult)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installSignWarning)
        XCTAssertEqual(actions.notice?.message, CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtInstall)
        XCTAssertNotNil(actions.notice?.report)
        XCTAssertEqual(liveContainerSaid(), "The signer: the provisioning profile does not match the certificate")
        XCTAssertEqual(actions.notice?.signAgain, app.appInfo.bundleIdentifier(), "the player may sign it again and play")
        XCTAssertEqual(app.appInfo.cartoucheSigningFailure, "other", "marked, for Play to sign it again whole")
        XCTAssertTrue(model.apps.contains(app), "installed even so, as the Apps tab leaves it")
    }

    func testAGameSignedButForSomeFilesSaysWhich() async throws {
        HarnessLC.signing = .signsPartly("Frameworks/libharness.dylib: cannot sign")
        let result = try await install(try HarnessIPA.game(.plain()))
        XCTAssertNotNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installSignWarning)
        XCTAssertEqual(actions.notice?.message, CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtInstall)
        XCTAssertEqual(liveContainerSaid(), "lc.appList.signSuccessWithError".loc + "\n\nFrameworks/libharness.dylib: cannot sign")
    }

    /// The signer's own words, a line a file it could not sign, its path,
    /// then why: the player reads that files were not signed, the report
    /// has the signer's words, and the measurements the reason, the kind of
    /// file and how many, never a path.
    func testAFileTheSignerCannotSignIsCountedByItsKind() async throws {
        HarnessLC.signing = .cannotSign(["Frameworks/MoltenVK.framework/MoltenVK"])
        let reported = try await notifications(CartoucheReports.reported) {
            _ = try await install(try HarnessIPA.game(.plain()))
        }
        let app = try XCTUnwrap(actions.installed)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installSignWarning)
        XCTAssertEqual(actions.notice?.message, CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtInstall)
        let said = try XCTUnwrap(liveContainerSaid())
        XCTAssertTrue(said.hasPrefix("/"), said)
        XCTAssertTrue(said.contains("/Frameworks/MoltenVK.framework/MoltenVK: Could not sign the executable ("), said)
        let failure = try XCTUnwrap(reported.compactMap { $0.userInfo?["failure"] as? CartoucheFailure }.last)
        XCTAssertEqual(failure.cause, .notSigned)
        XCTAssertEqual(failure.details["kind"], .text("filesNotSigned"))
        XCTAssertEqual(failure.details["fileKind"], .text("framework"))
        XCTAssertEqual(failure.details["files"], .number(1))
        XCTAssertNil(failure.details["signedAnyway"])
        XCTAssertEqual(app.appInfo.cartoucheSigningFailure, "filesNotSigned")
    }

    /// The Legend of Zelda: Breath of the Wild, from 0.12.0's measurements:
    /// zsign was handed the Metal pipeline archive nxnative bundles, a
    /// Mach-O of Apple's GPU it cannot sign, and every install ended
    /// "Installed, but not signed". It gets the files iOS loads code from
    /// only (CartoucheGameSigning).
    func testAGameWithAMetalPipelineArchiveInstallsSigned() async throws {
        var game = HarnessGame.plain()
        game.pipelineArchive = true
        let app = try await installed(game)
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
        let folder = "/" + (try bundle(of: app)).lastPathComponent + "/"
        let signed = HarnessLC.signedFiles.map { $0.components(separatedBy: folder).last ?? $0 }
        XCTAssertEqual(signed.sorted(), ["Frameworks/MoltenVK.framework/MoltenVK", game.executable].sorted())
        let archive = try bundle(of: app).appendingPathComponent("pso/applegpu_g18p.mtl4a")
        XCTAssertTrue(installedFile(archive, holds: HarnessMachOFile.pipelineArchive()), "the archive as nxnative made it")
        XCTAssertNotNil(HarnessMachO.signerFailure(archive.path), "a file the signer cannot sign")
    }

    /// An IPA made for each of the player's iPhones has the archive of each
    /// one's GPU: this one installs its own alone, with the rest of the
    /// game (decision 278). It neither unpacks the others nor counts their
    /// room: one here says it takes more than the Mac of the test has.
    func testAGameMadeForSeveralIPhonesInstallsTheArchiveOfThisOne() async throws {
        var game = HarnessGame.plain()
        game.pipelineArchive = true
        let first = try await installed(game)
        let alone = listing(of: try bundle(of: first))
        let archives = ["pso/", "pso/applegpu_g18p.mtl4a", "pso/prebuilt.tsv"]
        XCTAssertEqual(alone.filter { $0.hasPrefix("pso/") }, archives)

        game.archivesOfOtherGPUs = true
        let ipa = try HarnessIPA.claiming(1 << 50, for: "pso/applegpu_g19p.mtl4a", of: game, named: "Several iPhones.ipa")
        let result = try await install(ipa)
        XCTAssertNil(actions.notice, "installed without a word: \(String(describing: actions.notice))")
        let app = try XCTUnwrap(result)
        XCTAssertEqual(listing(of: try bundle(of: app)), alone, "the same files as from the IPA made for this iPhone alone")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
    }

    func testWithoutACertificateLiveContainerSignsNothing() async throws {
        HarnessLC.installCertificate(nil)
        _ = try await installed(.plain())
        XCTAssertTrue(HarnessLC.signed.isEmpty)
    }

    func testAnEncryptedAppIsInstalledWithTheAdviceToDecryptIt() async throws {
        var game = HarnessGame.plain()
        game.encrypted = true
        let appResult = try await install(try HarnessIPA.game(game))
        let app = try XCTUnwrap(appResult)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installSignWarning)
        XCTAssertEqual(actions.notice?.message, CartoucheText.notSignedEncrypted)
        XCTAssertEqual(liveContainerSaid(), "The app you tried to install is encrypted. Please provide decrypted app.")
        XCTAssertNil(actions.notice?.signAgain, "signing it again would not help")
        XCTAssertTrue(HarnessLC.signed.isEmpty)
        XCTAssertTrue(model.apps.contains(app))
    }

    // MARK: An iPhone without the room

    /// Why the last step that failed did, among the reports REPORTED.
    private func failure(in reported: [Notification]) throws -> CartoucheFailure {
        try XCTUnwrap(reported.compactMap { $0.userInfo?["failure"] as? CartoucheFailure }.last)
    }

    /// An IPA takes the room of its files, more than its own size, which
    /// is counted before any of them is unpacked. What an install left as
    /// Cartouche was closed in its midst is not in the way, and the copy
    /// iOS made of a file from another app goes with the install: each try
    /// left one more, as large as the game.
    func testAGameLargerThanTheRoomLeftUnpacksNothing() async throws {
        let game = HarnessGame.plain()
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let ipa = inbox.appendingPathComponent("Too Large.ipa")
        // A petabyte, more than the Mac of the test has.
        try FileManager.default.moveItem(at: try HarnessIPA.claiming(1 << 50, for: "romfs.img", of: game, named: "Too Large.ipa"), to: ipa)

        let reported = try await notifications(CartoucheReports.reported) {
            openFromAnotherApp(ipa)
            try await waitUntil("the install is over") { actions.work == nil }
        }
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        let size = Int64(1 << 50) + Int64(game.files.filter { !$0.name.hasSuffix("/romfs.img") }.reduce(0) { $0 + $1.data.count })
        let needed = CartoucheText.storageAmount(bytes: size + 512 << 20)
        let message = actions.notice?.message ?? ""
        XCTAssertTrue(message.contains(needed), "\(needed): \(message)")
        let failure = try failure(in: reported)
        XCTAssertEqual(failure.cause, .noSpace)
        XCTAssertEqual(failure.stage, "checking")
        assertNothingInstalled()
        XCTAssertFalse(FileManager.default.fileExists(atPath: ipa.path), "the copy iOS made in Inbox goes")
    }

    func testWhatAnInstallLeftAsCartoucheWasClosedGoes() async throws {
        try write("half a game", in: unpackingFolder, at: "Payload/Half.app/romfs.img")
        // As Cartouche opens again.
        await CartoucheGameActions.removeLeftover().value
        XCTAssertFalse(FileManager.default.fileExists(atPath: unpackingFolder.path))
    }

    /// iOS counts as free what it could purge, and may not purge it: the
    /// disk is full on the way. Cartouche said that the IPA was damaged,
    /// and the player copied it again, in vain.
    func testADiskThatFillsUpOnTheWayIsNoDamagedIPA() async throws {
        let game = HarnessGame.plain()
        let ipa = try HarnessIPA.game(game)
        HarnessLC.diskRoom = 1 << 14
        HarnessLC.patience = 0.5
        let reported = try await notifications(CartoucheReports.reported) {
            let result = try await install(ipa)
            XCTAssertNil(result)
        }
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        let size = Int64(game.files.reduce(0) { $0 + $1.data.count })
        XCTAssertEqual(actions.notice?.message, CartoucheText.installNoSpace(
            needed: CartoucheText.storageAmount(bytes: size + 512 << 20), free: CartoucheText.storageAmount(bytes: 0)))
        let failure = try failure(in: reported)
        XCTAssertEqual(failure.cause, .noSpace)
        XCTAssertEqual(failure.stage, "unpacking")
        XCTAssertEqual(failure.details["kind"], .text("noSpaceHere"))
        assertNothingInstalled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipa.path), "the player's IPA stays")
    }

    /// iOS purges what it counted as free only once the disk is nearly
    /// full, in a few seconds, and a game unpacks faster.
    func testAnInstallWaitsForTheRoomIOSFrees() async throws {
        let game = HarnessGame.plain()
        HarnessLC.diskRoom = 1 << 14
        actions.install(try HarnessIPA.game(game))
        try await pause(0.8)
        XCTAssertEqual(actions.work?.stage, "unpacking", "it waits")
        HarnessLC.diskRoom = nil
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        let app = try XCTUnwrap(app(game.bundleIdentifier))
        XCTAssertEqual(try Data(contentsOf: try bundle(of: app).appendingPathComponent("romfs.img")),
                       HarnessRomFS.image(bytes: game.romfsBytes, seed: game.titleId), "whole all the same")
    }

    // MARK: Stopped before its end

    /// The player chose the wrong file, or finds it too long. The card of
    /// the install covers the console until it is over, and nothing on it
    /// stopped it: quitting Cartouche did. Stop asks first, once a part of
    /// the game is copied, and Go on goes on; stopped, the install leaves
    /// nothing, says nothing and counts as no error, and the next one starts.
    func testThePlayerStopsAnInstallFromItsCard() async throws {
        let game = HarnessGame.plain()
        let ipa = try HarnessIPA.game(game)
        HarnessLC.diskRoom = 1 << 14
        let reported = try await notifications(CartoucheReports.reported) {
            actions.install(ipa)
            try await pause(0.8)
            XCTAssertEqual(actions.work?.stage, "unpacking", "it waits for the room")
            actions.work?.fraction = 0.42

            actions.stop()
            XCTAssertEqual(actions.work?.asksToStop, true, "the card asks first")
            XCTAssertEqual(actions.work?.stopping, false)
            XCTAssertTrue(actions.isTransferring, "it goes on meanwhile")
            actions.goOn()
            XCTAssertEqual(actions.work?.asksToStop, false)
            XCTAssertTrue(actions.isTransferring)

            actions.stop()
            actions.stop()
            XCTAssertEqual(actions.work?.stopping, true)
            XCTAssertEqual(actions.work?.canStop, false, "it stops already")
            try await waitUntil("the install has stopped") { actions.work == nil }
        }
        XCTAssertNil(actions.notice, "the player knows")
        XCTAssertTrue(reported.isEmpty, "nothing went wrong")
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled, "the iPhone may lock")
        assertNothingInstalled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipa.path), "the player's IPA stays")

        HarnessLC.diskRoom = nil
        let app = try await install(ipa)
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app)
    }

    /// From the Live Activity, or by iOS, with Cartouche in the background:
    /// it says so as the player comes back.
    func testAnInstallStoppedOutsideCartoucheSaysSo() async throws {
        HarnessLC.diskRoom = 1 << 14
        actions.install(try HarnessIPA.game(.plain()))
        try await waitUntil("it unpacks") { actions.work?.stage == "unpacking" }
        actions.stopFromOutside()
        try await waitUntil("the install has stopped") { actions.work == nil }
        XCTAssertEqual(actions.notice?.title, CartoucheText.installStopped)
        XCTAssertEqual(actions.notice?.message, CartoucheText.workStoppedOutside)
        XCTAssertNil(actions.notice?.report)
        assertNothingInstalled()
    }

    /// Once the game is in place, being signed, its install finishes: a
    /// stop would leave a game that does not open.
    func testAGameInPlaceNoLongerStops() async throws {
        let game = HarnessGame.plain()
        HarnessLC.signingTime = 1
        actions.install(try HarnessIPA.game(game))
        try await waitUntil("it is signed") { actions.work?.stage == "signing" }
        XCTAssertEqual(actions.work?.canStop, false, "the card has no Stop left")
        actions.stop()
        actions.stopFromOutside()
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(game.bundleIdentifier))
    }

    /// The size of a file that iCloud Drive still has.
    private static let sizeElsewhere: UInt64 = 7_240_000_000
    private static var elsewhere: String { CartoucheText.installElsewhere(CartoucheText.size(bytes: sizeElsewhere)) }

    /// Files lists a file of iCloud Drive that is not on the iPhone as any
    /// other, and iOS downloads it as Cartouche first reads it: the card,
    /// which said that Cartouche checked it, for minutes, says so.
    func testAFileICloudDriveStillHasInstallsOnceIOSBroughtIt() async throws {
        let steps = HarnessBox<[String]>([])
        let watching = actions.$work.sink { work in
            guard let work, steps.value.last != work.step else { return }
            steps.value.append(work.step)
        }
        defer { watching.cancel() }
        HarnessLC.sizeElsewhere = Self.sizeElsewhere
        let app = try await install(try HarnessIPA.game(.plain()))
        XCTAssertNotNil(app)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(Array(steps.value.prefix(4)), [CartoucheText.installChecking, Self.elsewhere,
                                                      CartoucheText.installChecking, CartoucheText.installUnpacking])
    }

    /// A stop does not wait for iOS to bring such a file, nor for a server
    /// of Files that no longer answers: the console comes back at once, and
    /// what the read says at last changes nothing. The same on a GPU that
    /// nxnative refuses, whose install reads the file before it asks.
    func testTheChecksOfAnInstallStopAtOnce() async throws {
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        for (index, readsBCTextures) in [true, false].enumerated() {
            // A pipe: whoever reads it waits until someone writes to it.
            let file = inbox.appendingPathComponent("Slow.ipa")
            XCTAssertEqual(mkfifo(file.path, 0o600), 0)
            HarnessLC.sizeElsewhere = Self.sizeElsewhere
            HarnessLC.readsBCTextures = readsBCTextures
            openFromAnotherApp(file)
            let checks = try XCTUnwrap(actions.checking)
            try await waitUntil("the card says what it waits for") { actions.work?.step == Self.elsewhere }
            XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled, "the iPhone stays awake meanwhile")

            actions.stop()
            XCTAssertNil(actions.work, "nothing is copied yet: it asks nothing")
            XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)

            HarnessLC.sizeElsewhere = nil
            HarnessLC.readsBCTextures = true
            let app = try await install(try HarnessIPA.game(.plain(index)))
            XCTAssertNotNil(app, "another installs meanwhile")

            let writing = open(file.path, O_WRONLY | O_NONBLOCK)
            XCTAssertGreaterThanOrEqual(writing, 0, "the read still waited")
            close(writing)
            await checks.value
            XCTAssertNil(actions.work)
            XCTAssertNil(actions.notice)
            XCTAssertNil(actions.installQuestion)
            XCTAssertEqual(model.apps.count, index + 1)
            XCTAssertFalse(exists(inbox, "Slow.ipa"), "the copy iOS made in Inbox goes")
        }
    }

    // MARK: Cut short by Cartouche's end

    /// The player closed Cartouche in the middle of an install, or iOS ended
    /// it: it opened again without the game and without a word. What is
    /// under way is written down as it goes, and the next opening tells it,
    /// with its report and as an error of its own. An install in place, or
    /// one that ends, leaves nothing to tell.
    func testAnInstallCartouchesEndCutShortIsToldAsItOpensAgain() async throws {
        let mark = CartoucheUnfinishedMark.standard
        HarnessLC.diskRoom = 1 << 14
        actions.install(try HarnessIPA.game(.plain()))
        let name = try XCTUnwrap(actions.work?.name)
        try await waitUntil("it unpacks") { actions.work?.stage == "unpacking" }
        // As Cartouche's end would leave it: taken here, it is written again
        // two seconds later.
        let left = try XCTUnwrap(mark.take())
        XCTAssertEqual(left.name, name)
        XCTAssertEqual(left.from, "file")
        XCTAssertEqual(left.stage, "unpacking")
        XCTAssertTrue(left.inFront)
        XCTAssertFalse(left.closed)
        XCTAssertFalse(left.isCopy)
        try await waitUntil("it is written down again") { UserDefaults.standard.data(forKey: CartoucheUnfinishedMark.key) != nil }
        CartoucheInstallWatch.shared.closing()
        XCTAssertEqual(mark.take()?.closed, true, "taken out of the app switcher, as iOS says it at once")
        actions.stop()
        try await waitUntil("the install has stopped") { actions.work == nil }
        XCTAssertNil(mark.take(), "stopped, it leaves nothing to tell")

        let reported = await notifications(CartoucheReports.reported) { actions.tell(left) }
        XCTAssertEqual(actions.notice?.title, CartoucheText.installUnfinished)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installUnfinishedMessage(name))
        XCTAssertEqual(actions.notice?.report?.origin, .install)
        XCTAssertEqual(try failure(in: reported).cause, .interrupted)
        XCTAssertEqual(reported.last?.userInfo?["measures"] as? [String: CartoucheTelemetryValue], ["from": .text("file")])

        actions.notice = nil
        HarnessLC.diskRoom = nil
        HarnessLC.signingTime = 1
        actions.install(try HarnessIPA.game(.plain()))
        XCTAssertNotNil(UserDefaults.standard.data(forKey: CartoucheUnfinishedMark.key), "from its checks on")
        try await waitUntil("it is signed") { actions.work?.stage == "signing" }
        XCTAssertNil(mark.take(), "in place, the game is on the console")
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(mark.take())
    }

    // MARK: Files that are no IPA

    func testBytesThatAreNoIPAAreRefused() async throws {
        let result = try await install(try HarnessIPA.notAZip())
        XCTAssertNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installNotAnIPA("Not An Archive.ipa"))
        XCTAssertEqual(actions.notice?.leadsToGuide, true)
        XCTAssertNotNil(actions.notice?.report)
        assertNothingInstalled()
    }

    /// The copy of a game, as the player's console has it, opened from
    /// another app: Cartouche took IPAs alone, and showed nothing at all. Its
    /// name tells it, at once, and the copy iOS made of it goes (decision
    /// 260).
    func testACopyOfAGameSaysWhatItIsAndLeadsToTheGuide() async throws {
        let inbox = LCPath.docPath.appendingPathComponent("Inbox", isDirectory: true)
        try write("No game in it.", in: inbox, at: "Example Quest.nsp")
        let copy = inbox.appendingPathComponent("Example Quest.nsp")

        let reported = await notifications(CartoucheReports.reported) { openFromAnotherApp(copy) }
        XCTAssertNil(actions.work, "nothing of it is read")
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installGameCopy("Example Quest.nsp"))
        XCTAssertEqual(actions.notice?.leadsToGuide, true)
        XCTAssertNotNil(actions.notice?.report)
        let failure = try failure(in: reported)
        XCTAssertEqual(failure.cause, .notAnIPA)
        XCTAssertEqual(failure.details["kind"], .text("gameCopy"))
        assertNothingInstalled()
        XCTAssertFalse(exists(inbox, "Example Quest.nsp"), "the copy iOS made in Inbox goes")
    }

    /// A ZIP that holds an IPA, as the Finder or another app packs one: how
    /// to unpack it, without the guide, as the player has their IPA.
    func testAZipOfAnIPASaysToUnpackIt() async throws {
        let zip = try HarnessIPA.write([.file("Example Quest.ipa", Data("An IPA.".utf8))], named: "Example Quest.zip")
        let result = try await install(zip)
        XCTAssertNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installPackedIPA("Example Quest.zip"))
        XCTAssertEqual(actions.notice?.leadsToGuide, false)
        assertNothingInstalled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: zip.path), "the player's ZIP stays")
    }

    /// An iPhone whose GPU nxnative refuses asks nothing of a file that
    /// holds no game to install.
    func testOnAGPUNxnativeRefusesAFileThatIsNoIPAAsksNothing() async throws {
        HarnessLC.readsBCTextures = false
        let zip = try HarnessIPA.write([.file("Example Quest.xci", Data("No game in it.".utf8))], named: "Example Quest.zip")
        let result = try await install(zip)
        XCTAssertNil(result)
        XCTAssertNil(actions.installQuestion)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installGameCopy("Example Quest.zip"))
        XCTAssertEqual(actions.notice?.leadsToGuide, true)
        assertNothingInstalled()
    }

    /// A file opened while a game installs comes after it: Cartouche forgot
    /// it without a word.
    func testAFileOpenedWhileAGameInstallsComesAfterIt() async throws {
        let first = HarnessGame.plain(0)
        let second = HarnessGame.plain(1)
        let next = try HarnessIPA.game(second)
        openFromAnotherApp(try HarnessIPA.game(first))
        XCTAssertNotNil(actions.work)
        XCTAssertTrue(CartouchePairing.openedFile(next), "Cartouche takes it")
        actions.installOpenedFile()
        XCTAssertEqual(actions.openedFiles.waiting, [next], "it waits for its turn")
        try await waitUntil("the first install is over") { actions.work == nil }

        actions.installOpenedFile()
        XCTAssertEqual(actions.openedFiles.waiting, [])
        try await waitUntil("the second install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(first.bundleIdentifier))
        XCTAssertNotNil(app(second.bundleIdentifier))
    }

    /// And once the player has read what the one before it said.
    func testAFileOpenedWaitsForTheMessageOfTheOneBefore() async throws {
        let game = HarnessGame.plain()
        let copy = try HarnessIPA.write([], named: "Example Quest.nsp")
        let next = try HarnessIPA.game(game)
        XCTAssertTrue(CartouchePairing.openedFile(copy))
        XCTAssertTrue(CartouchePairing.openedFile(next))
        actions.installOpenedFile()
        actions.installOpenedFile()
        XCTAssertEqual(actions.notice?.message, CartoucheText.installGameCopy("Example Quest.nsp"))
        XCTAssertEqual(actions.openedFiles.waiting, [next], "it waits for its turn")

        actions.notice = nil
        actions.installOpenedFile()
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(game.bundleIdentifier))
    }

    // MARK: Damaged IPAs

    func testAnIPACutShortIsRefused() async throws {
        let game = HarnessGame.plain()
        let cut = try HarnessIPA.cut(try HarnessIPA.game(game), inside: "romfs.img", named: "Cut Short.ipa")
        let result = try await install(cut)
        XCTAssertNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installDamagedIPA, "an IPA, damaged, not a file that is none")
        assertNothingInstalled()
    }

    func testAnIPAWhoseFileChangedIsRefused() async throws {
        let game = HarnessGame.plain()
        let damaged = try HarnessIPA.damaged(game, in: "romfs.img", named: "Damaged.ipa")
        let result = try await install(damaged)
        XCTAssertNil(result, "a game missing its files as they were is not installed")
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installDamagedIPA)
        XCTAssertNotNil(actions.notice?.report)
        assertNothingInstalled()
    }

    func testAnIPAWithoutAnAppIsRefused() async throws {
        let ipa = try HarnessIPA.write([.folder("Payload/"), .file("Payload/readme.txt", Data("Put the app here.".utf8))],
                                       named: "No App.ipa")
        let result = try await install(ipa)
        XCTAssertNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installNotAnIPA("No App.ipa"))
        assertNothingInstalled()
    }

    func testAZipWithoutPayloadIsRefused() async throws {
        let ipa = try HarnessIPA.write([
            .folder("Notes.app/"),
            .file("Notes.app/Info.plist", HarnessIPA.plist(["CFBundleIdentifier": "com.example.harness.loose"])),
        ], named: "No Payload.ipa")
        let result = try await install(ipa)
        XCTAssertNil(result)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.installNotAnIPA("No Payload.ipa"),
                       "no app in it, rather than a folder iOS cannot find")
        XCTAssertNotNil(actions.notice?.report)
        assertNothingInstalled()
    }

    func testAnAppWithoutItsInfoPlistIsRefused() async throws {
        let app = "Payload/Nameless.app/"
        let ipa = try HarnessIPA.write([
            .folder("Payload/"), .folder(app),
            .file(app + "Nameless", HarnessMachOFile.executable(sdk: 0x001A_0000), mode: 0o755),
        ], named: "No Info.plist.ipa")
        let result = try await install(ipa)
        XCTAssertNil(result, "not installed as an app named Unknown")
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        XCTAssertEqual(actions.notice?.message, "lc.appList.infoPlistCannotReadError".loc)
        XCTAssertNotNil(actions.notice?.report)
        assertNothingInstalled()
    }

    func testAnAppWhoseInfoPlistIsUnreadableIsRefused() async throws {
        let app = "Payload/Garbled.app/"
        for (label, plist) in [("zeros, as a copy that went wrong leaves them", Data(count: 64)),
                               ("a property list without the app's identifier",
                                HarnessIPA.plist(["CFBundleExecutable": "Garbled", "CFBundleName": "Garbled"]))] {
            let ipa = try HarnessIPA.write([
                .folder("Payload/"), .folder(app),
                .file(app + "Info.plist", plist),
                .file(app + "Garbled", HarnessMachOFile.executable(sdk: 0x001A_0000), mode: 0o755),
            ], named: "Garbled, \(label).ipa")
            let result = try await install(ipa)
            XCTAssertNil(result, label)
            XCTAssertEqual(actions.notice?.message, "lc.appList.infoPlistCannotReadError".loc, label)
            assertNothingInstalled()
        }
    }
}
