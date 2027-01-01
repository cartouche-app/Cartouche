//
//  PlayTests.swift
//  CartoucheHarnessTests
//
//  Play, in Cartouche's place, as LiveContainer's Run does
//  (CartoucheGameActions.play, LCAppModel.runApp): the game's data folder
//  on its first start, nxnative's switch for its settings screen, the
//  game's language, what gives it its motion, other apps' sound, the
//  stretch of its picture, nxnative's texts in Cartouche's language, the
//  pause for its controller, the signature, and what the player reads when
//  the game cannot start.
//  LiveContainer then quits Cartouche for the game: the harness records
//  what it would open (HarnessLC.launches). And what the player reads as
//  Cartouche opens again after a game that took its place.
//

import XCTest
@testable import CartoucheHarness

final class PlayTests: HarnessCase {
    override func setUp() async throws {
        try await super.setUp()
        // Every game starts in Cartouche's place.
        CartoucheGameKeeping.shared.keepsConsoleOpen = false
    }

    private func play(_ app: LCAppModel, showingSettings: Bool = false,
                      file: StaticString = #filePath, line: UInt = #line) async throws {
        actions.play(app, showingSettings: showingSettings)
        XCTAssertEqual(actions.work?.kind, .starting, file: file, line: line)
        try await waitUntil("the start is over", file: file, line: line) { actions.work == nil }
    }

    /// The lines that name nxnative's file of session events, which every
    /// start writes last in env.txt (CartoucheSessionEvents).
    private let events = CartoucheSessionEvents.note + "\n" + CartoucheSessionEvents.key + "="
        + CartoucheSessionEvents.fromDocuments + "\n"

    private func env(of app: LCAppModel) throws -> String? {
        try? String(contentsOf: try dataFolder(of: app).appendingPathComponent("Documents/env.txt"), encoding: .utf8)
    }

    func testPlayStartsTheGameInCartouchesPlace() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)
        try await play(app)

        XCTAssertNil(actions.notice)
        let folder = try dataFolder(of: app)
        XCTAssertEqual(HarnessLC.launches, [HarnessLC.Launch(bundle: app.appInfo.relativeBundlePath,
                                                             container: folder.lastPathComponent, classicMode: 0)])
        XCTAssertNil(actions.running)
        XCTAssertTrue(HarnessScenes.all.isEmpty)
        let launched: Date? = app.appInfo.lastLaunched
        XCTAssertNotNil(launched)

        // Its data folder, as LiveContainer makes it on a first start.
        let info = try XCTUnwrap(NSDictionary(contentsOf: folder.appendingPathComponent("LCContainerInfo.plist")))
        XCTAssertEqual(info["appIdentifier"] as? String, game.bundleIdentifier)
        XCTAssertEqual(app.uiContainers.map(\.folderName), [folder.lastPathComponent])
        XCTAssertEqual(app.uiSelectedContainer?.folderName, folder.lastPathComponent)

        // nxnative skips its settings screen.
        XCTAssertEqual(try env(of: app), CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events)
        // It starts in the iPhone's first language that it has, else its own.
        let language = CartoucheGameLanguage.best(for: Locale.preferredLanguages, among: game.languages) ?? game.languages[0]
        XCTAssertEqual(try preference(CartoucheGameLanguage.savedKey, of: app), language)
        XCTAssertEqual(try preference(CartoucheGameLanguage.sourceKey, of: app), "iPhone")
        // Signed at its install: not again.
        XCTAssertEqual(HarnessLC.signed.count, 1)
    }

    func testTheSecondStartUsesTheSameDataFolder() async throws {
        let app = try await installed(.plain())
        try await play(app)
        let folder = try dataFolder(of: app)
        try await play(app)
        XCTAssertEqual(HarnessLC.launches.map(\.container), [folder.lastPathComponent, folder.lastPathComponent])
        XCTAssertEqual(app.uiContainers.count, 1)
        XCTAssertEqual(try env(of: app), CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events)
    }

    func testStartingOnNxnativesScreenTakesTheLineOut() async throws {
        let app = try await installed(.plain())
        try await play(app)
        try await play(app, showingSettings: true)
        XCTAssertEqual(try env(of: app), events, "the line goes, the session events' stay")
        XCTAssertEqual(HarnessLC.launches.count, 2)
        try await play(app)
        XCTAssertEqual(try env(of: app), CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events)
    }

    func testTheLinesThePlayerWroteInEnvStay() async throws {
        let app = try await installed(.plain())
        _ = actions.settings(for: app, tileKey: "")
        try write("DM_RES_SCALE=1.50\n# mine\n", in: try dataFolder(of: app), at: "Documents/env.txt")
        try await play(app)
        XCTAssertEqual(try env(of: app), "DM_RES_SCALE=1.50\n# mine\n" + CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events)
        try await play(app, showingSettings: true)
        XCTAssertEqual(try env(of: app), "DM_RES_SCALE=1.50\n# mine\n" + events)
    }

    func testALanguageThePlayerChoseStays() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)
        _ = actions.settings(for: app, tileKey: "")
        let folder = try dataFolder(of: app)
        let home = URL(fileURLWithPath: NSHomeDirectory() + "/Documents/Data/Application/" + folder.lastPathComponent,
                       isDirectory: true)
        let choices = try XCTUnwrap(CartoucheGamePreferences(domain: game.bundleIdentifier, home: home))
        choices.keepLanguage(CartoucheGameLanguage.chosen("fr"))

        try await play(app)
        XCTAssertEqual(try preference(CartoucheGameLanguage.savedKey, of: app), "fr")
        XCTAssertEqual(try preference(CartoucheGameLanguage.sourceKey, of: app), "player")
    }

    /// Keep other apps' sound (System › While a game runs): Play tells the
    /// game in its data folder, where Cartouche's code in the game's process
    /// reads it (launcher/Guest/CartoucheOtherAudioSession.m). Off, as
    /// until the player turns it on, nothing is left there.
    func testPlayTellsTheGameWhetherItKeepsOtherAppsSound() async throws {
        let app = try await installed(.plain())
        try await play(app)
        let folder = try dataFolder(of: app)
        let file = folder.appendingPathComponent(CartoucheOtherAudio.file)
        XCTAssertEqual(CartoucheOtherAudio.file, HarnessOtherAudio.file, "the file the game's process reads")
        XCTAssertFalse(CartoucheOtherAudioSetting.shared.keeps, "off until the player turns it on")
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(HarnessOtherAudio.isKept(home: folder))

        CartoucheOtherAudioSetting.shared.keeps = true
        try await play(app)
        XCTAssertTrue(HarnessOtherAudio.isKept(home: folder), "the game's process reads what Play wrote")
        XCTAssertTrue(CartoucheOtherAudio.isKept(home: folder), "and so do the game measurements")
        XCTAssertEqual(UserDefaults.standard.object(forKey: CartoucheOtherAudioSetting.defaultsKey) as? Bool, true)

        CartoucheOtherAudioSetting.shared.keeps = false
        try await play(app)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(HarnessOtherAudio.isKept(home: folder))
        XCTAssertEqual(HarnessLC.launches.count, 3)
    }

    /// Stretch the picture, among the game's settings (docs/decisions/229.md):
    /// kept in the game's preferences, off until the player turns it on,
    /// and Play tells the game in its data folder, where Cartouche's code in
    /// the game's process reads it (launcher/Guest/CartoucheStretchedPicture.m,
    /// StretchedPictureTests). Off, nothing is left there; Reset turns it
    /// off with nxnative's settings.
    func testPlayTellsTheGameWhetherItsPictureIsStretched() async throws {
        let app = try await installed(.plain())
        let settings = actions.settings(for: app, tileKey: "")
        XCTAssertFalse(settings.stretchesPicture, "off until the player turns it on")
        XCTAssertFalse(settings.changed)
        // In the Game section, after nxnative's rows: the harness's game
        // has no Custom viewport to show it before. Nor has it Controls,
        // where Motion shows, which then comes last there.
        XCTAssertEqual(settings.stretchSection, "Game")
        XCTAssertEqual(settings.items(in: "Game").map(\.id),
                       settings.rows(in: "Game").map(\.env) + ["cartouche.stretchPicture", "cartouche.motion"])
        XCTAssertEqual(settings.items(in: "Graphics").map(\.id), settings.rows(in: "Graphics").map(\.env), "once")
        try await play(app)
        let folder = try dataFolder(of: app)
        let file = folder.appendingPathComponent(CartoucheStretchedPicture.file)
        XCTAssertEqual(CartoucheStretchedPicture.file, HarnessStretchedPicture.file, "the file the game's process reads")
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(HarnessStretchedPicture.isOn(home: folder))

        settings.stretchPicture(true)
        XCTAssertTrue(settings.changed, "Reset can turn it off")
        XCTAssertTrue(actions.settings(for: app, tileKey: "").stretchesPicture, "kept in the game's preferences")
        try await play(app)
        XCTAssertTrue(HarnessStretchedPicture.isOn(home: folder), "the game's process reads what Play wrote")
        XCTAssertTrue(CartoucheStretchedPicture.isStretched(home: folder), "and so do the game measurements")

        settings.reset()
        XCTAssertFalse(settings.stretchesPicture)
        XCTAssertFalse(actions.settings(for: app, tileKey: "").stretchesPicture)
        try await play(app)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(HarnessStretchedPicture.isOn(home: folder))
        XCTAssertEqual(HarnessLC.launches.count, 3)
    }

    /// Motion, among the game's settings (docs/decisions/276.md): automatic
    /// until the player chooses, and kept in the game's preferences. Play
    /// writes the choice in the game's env.txt, where nxnative reads it, and
    /// the game measurements say it among its settings; automatic, nothing
    /// is written or said. Reset brings it back with nxnative's settings.
    func testPlayTellsTheGameWhatGivesItsMotion() async throws {
        var game = HarnessGame.plain()
        game.hasLANPlay = true
        let app = try await installed(game)
        let settings = actions.settings(for: app, tileKey: "")
        XCTAssertEqual(settings.motion, .automatic, "until the player chooses")
        XCTAssertFalse(settings.changed)
        XCTAssertEqual(settings.motions, CartoucheMotion.allCases, "the iPhone moves too")
        XCTAssertEqual(settings.items(in: "Controls").map(\.id), ["DM_NETWORK", "cartouche.motion"], "with what the player holds")
        XCTAssertFalse(settings.items(in: "Game").map(\.id).contains("cartouche.motion"), "once")
        try await play(app)
        let started = CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events
        XCTAssertEqual(try env(of: app), started, "automatic is nxnative's own")
        XCTAssertEqual(settings.measured, settings.values)

        settings.chooseMotion(.controller)
        XCTAssertTrue(settings.changed, "Reset can bring it back")
        XCTAssertEqual(try env(of: app), started, "the game takes it at its next start")
        try await play(app)
        XCTAssertEqual(try env(of: app), started + CartoucheMotion.note + "\nDM_PHONE_MOTION=0\nDM_SHAKE_G=1000\n")
        let again = actions.settings(for: app, tileKey: "")
        XCTAssertEqual(again.motion, .controller, "kept in the game's preferences")
        XCTAssertFalse(again.isMotionFixed, "what Play wrote leaves the choice to the player")
        XCTAssertEqual(again.measured, again.values.merging(["DM_PHONE_MOTION": "0"]) { _, new in new })
        XCTAssertNil(again.values["DM_PHONE_MOTION"], "no setting of nxnative's list")

        again.reset()
        XCTAssertEqual(again.motion, .automatic)
        XCTAssertFalse(again.changed)
        XCTAssertEqual(actions.settings(for: app, tileKey: "").motion, .automatic)
        try await play(app)
        XCTAssertEqual(try env(of: app), started)
        XCTAssertEqual(HarnessLC.launches.count, 3)
    }

    /// A line the player wrote in env.txt wins over the choice, as over
    /// nxnative's settings: the page shows what it gives, fixed, and Play
    /// writes nothing beside it.
    func testAMotionThePlayerWroteInEnvIsShownFixedAndStays() async throws {
        let app = try await installed(.plain())
        actions.settings(for: app, tileKey: "").chooseMotion(.off)
        try write("DM_PHONE_MOTION=1\n", in: try dataFolder(of: app), at: "Documents/env.txt")
        let settings = actions.settings(for: app, tileKey: "")
        XCTAssertTrue(settings.isMotionFixed)
        XCTAssertEqual(settings.motion, .iPhone)
        XCTAssertFalse(settings.changed, "nothing Reset could change")
        settings.chooseMotion(.rightStick)
        XCTAssertEqual(settings.motion, .iPhone)
        try await play(app)
        XCTAssertEqual(try env(of: app), "DM_PHONE_MOTION=1\n" + CartoucheStartSwitch.note + "\nDM_LAUNCHER=0\n" + events)

        // The line gone, the choice made before it holds again.
        try write("", in: try dataFolder(of: app), at: "Documents/env.txt")
        XCTAssertEqual(actions.settings(for: app, tileKey: "").motion, .off)
    }

    /// The pause as the game's last controller disconnects, in Cartouche's
    /// place (docs/decisions/207.md): Play tells the game in its data
    /// folder whether the player's switch is on, System › While a game
    /// runs, and the words of Cartouche's screen, in Cartouche's language,
    /// where Cartouche's code in the game's process reads them
    /// (launcher/Guest/CartoucheControllerPauseScreen.m, InPlacePauseTests).
    func testPlayTellsTheGameWhetherItPausesForItsControllerAndTheScreensWords() async throws {
        let app = try await installed(.plain())
        try await play(app)
        let folder = try dataFolder(of: app)
        XCTAssertEqual(CartoucheControllerPauseInPlace.file, HarnessControllerPause.file, "the file the game's process reads")
        XCTAssertEqual(CartoucheControllerPauseInPlace.recordFile, HarnessControllerPause.recordFile, "and the record it writes")
        XCTAssertEqual(HarnessControllerPause.delay, CartoucheControllerLoss.delay, "the same 3 seconds as behind the console")
        let written = try XCTUnwrap(CartoucheControllerPauseInPlace.written(home: folder))
        XCTAssertEqual(written["pauses"] as? Bool, true, "on until the player turns it off")
        XCTAssertEqual(written["game"] as? String, app.displayName)
        XCTAssertEqual(written["message"] as? String, CartoucheText.pausedForController)
        XCTAssertEqual(written["resume"] as? String, CartoucheText.resume)

        UserDefaults.standard.set(false, forKey: CartoucheControllerLoss.settingKey)
        try await play(app)
        XCTAssertEqual(CartoucheControllerPauseInPlace.written(home: folder)?["pauses"] as? Bool, false)
        XCTAssertEqual(HarnessLC.launches.count, 2)
    }

    /// The game's Home button in Cartouche's place (docs/decisions/247.md):
    /// Play writes in its data folder the words of the button and of the
    /// screen it pauses the game under, in Cartouche's language, where
    /// Cartouche's code in the game's process reads them
    /// (launcher/Guest/CartoucheInPlaceHome.m, InPlaceHomeTests); how to
    /// bring the button back once it has faded away, until a start told it.
    func testPlayTellsTheGameTheWordsOfItsHomeButton() async throws {
        let app = try await installed(.plain())
        try await play(app)
        let folder = try dataFolder(of: app)
        XCTAssertEqual(CartoucheHomeInPlace.file, HarnessHomeInPlace.file, "the file the game's process reads")
        XCTAssertEqual(CartoucheHomeInPlace.recordFile, HarnessHomeInPlace.recordFile, "and the record it writes")
        XCTAssertEqual(HarnessHomeInPlace.holdDelay, CartoucheHomeHold.delay, "the sticks held as long as behind the console")
        if #available(iOS 18.0, *) {
            XCTAssertEqual(CartoucheGameScreen.homeStays, .seconds(HarnessHomeInPlace.stays), "the button stays as long")
        }
        XCTAssertEqual(TimeInterval(CartoucheInPlaceHomeAnswer), CartoucheGameSaving.answer, "a quit waits as long for the game")
        XCTAssertEqual(Int(CartoucheInPlaceHomePatience), CartoucheGameSaving.patience)
        XCTAssertEqual(TimeInterval(CartoucheInPlaceHomeOffersToLeave), CartoucheGameSaving.offersToQuit)
        let written = try XCTUnwrap(CartoucheHomeInPlace.written(home: folder))
        XCTAssertEqual(written["game"] as? String, app.displayName)
        XCTAssertEqual(written["back"] as? String, CartoucheText.backToCartouche)
        XCTAssertEqual(written["message"] as? String, CartoucheText.pausedInPlace)
        XCTAssertEqual(written["resume"] as? String, CartoucheText.resume)
        XCTAssertEqual(written["leaving"] as? String, CartoucheText.openingCartouche)
        XCTAssertEqual(written["saving"] as? String, CartoucheText.gameSaves)
        XCTAssertEqual(written["sticks"] as? String, CartoucheText.sticksHoldHint)
        XCTAssertEqual(written["fades"] as? String, CartoucheText.homeFadesHint, "the first time")

        try await play(app)
        XCTAssertNil(try XCTUnwrap(CartoucheHomeInPlace.written(home: folder))["fades"], "told once, by the start before")
        XCTAssertEqual(HarnessLC.launches.count, 2)
    }

    /// nxnative's prompt that waits for more players and its gear menu over
    /// the game, in the language Cartouche speaks, the Mac's words: Play
    /// writes them in the game's data folder, and Cartouche's code in the
    /// game's process puts them in its environment, but those its env.txt
    /// or its start set (launcher/Guest/CartoucheGameTextsEnvironment.m).
    /// Up to 0.16.2, both were in English whatever Cartouche spoke.
    func testPlayGivesTheGameNxnativesTextsInCartouchesLanguage() async throws {
        let app = try await installed(.plain())
        try await play(app)
        let folder = try dataFolder(of: app)
        XCTAssertEqual(CartoucheGameTexts.file, HarnessGameTexts.file, "the file the game's process reads")
        XCTAssertEqual(HarnessGameTexts.variables, CartoucheGameTexts.variables(on: .iPhone), "and the variables it may set")
        let language = CartoucheGameTexts.language(of: CartoucheText.bundle.preferredLocalizations.first)
        let given = CartoucheGameTexts.environment(game: app.displayName, language: language, on: .iPhone)
        XCTAssertFalse(given.isEmpty)
        XCTAssertEqual(CartoucheGameTexts.written(home: folder), given)

        // In the game's process.
        let variables = CartoucheGameTexts.variables(on: .iPhone)
        func value(_ variable: String) -> String? { getenv(variable).map { String(cString: $0) } }
        variables.forEach { unsetenv($0) }
        defer { variables.forEach { unsetenv($0) } }
        // A text the game's env.txt sets stays its own.
        setenv(CartoucheGameTexts.playersVariable, "Players wanted", 1)
        XCTAssertEqual(HarnessGameTexts.apply(home: folder), [CartoucheGameTexts.menuVariable])
        XCTAssertEqual(value(CartoucheGameTexts.playersVariable), "Players wanted")
        XCTAssertEqual(value(CartoucheGameTexts.menuVariable), given[CartoucheGameTexts.menuVariable])

        // Cartouche in French: both in French at the game's next start.
        variables.forEach { unsetenv($0) }
        try CartoucheGameTexts.write(game: app.displayName, language: "fr", home: folder)
        XCTAssertEqual(HarnessGameTexts.apply(home: folder), variables)
        XCTAssertEqual(value(CartoucheGameTexts.playersVariable)?.components(separatedBy: "\n"),
                       ["{min} joueurs attendus", "Appuyez sur un bouton de chaque manette pour la faire rejoindre.",
                        "Joueurs : {joined} sur {min}", "Terminé", "Annuler"])
        XCTAssertEqual(value(CartoucheGameTexts.menuVariable)?.components(separatedBy: "\n").count, 7)

        // No file, nothing set: nxnative's English.
        variables.forEach { unsetenv($0) }
        try FileManager.default.removeItem(at: folder.appendingPathComponent(CartoucheGameTexts.file))
        XCTAssertEqual(HarnessGameTexts.apply(home: folder), [])
        XCTAssertNil(value(CartoucheGameTexts.playersVariable))
    }

    func testAGameInClassicModeStartsAsLiveContainerRunsIt() async throws {
        let app = try await installed(.plain())
        app.appInfo.classicMode = true
        try await play(app)
        XCTAssertEqual(HarnessLC.launches.count, 1)
        XCTAssertEqual(HarnessLC.launches.first?.classicMode, app.appInfo.defaultClassicMode)
        XCTAssertNotEqual(HarnessLC.launches.first?.classicMode, 0)
    }

    // MARK: A game that cannot start

    func testACertificateIOSNoLongerAcceptsStopsTheStartAndSaysSo() async throws {
        let app = try await installed(.plain())
        HarnessLC.iOSRefusesCertificate = true
        try await play(app)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        XCTAssertEqual(actions.notice?.title, CartoucheText.startFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.startCertificateRefused)
        XCTAssertNotNil(actions.notice?.report)
        XCTAssertEqual(CartoucheSetup.shared.certificateWorks, false, "the setup knows the certificate no longer works")
        XCTAssertEqual(HarnessLC.signed.count, 2, "LiveContainer signed it again first")
        XCTAssertNil(CartoucheInPlaceStart.take(), "no game took Cartouche's place")
    }

    /// Deleted in Files, where the player made room: LiveContainer would
    /// sign what is not there, and the certificate, which works, would be
    /// blamed.
    func testAGameDeletedInFilesSaysItIsNoLongerInstalled() async throws {
        let game = HarnessGame.plain()
        let deleted = try await installed(game)
        // As Cartouche knows it by then: a certificate that works.
        let setup = CartoucheSetup.shared
        setup.refresh()
        try await waitUntil("Cartouche knows whether the certificate works") { setup.certificateWorks != nil }
        XCTAssertEqual(setup.certificateWorks, true)

        try FileManager.default.removeItem(at: try bundle(of: deleted))
        actions.play(deleted)
        XCTAssertNil(actions.work, "nothing starts")
        XCTAssertEqual(actions.notice?.title, CartoucheText.startFailed)
        XCTAssertEqual(actions.notice?.message, CartoucheText.shortcutNotInstalled(deleted.displayName))
        XCTAssertNotNil(actions.notice?.report)
        XCTAssertNil(app(game.bundleIdentifier), "it leaves the list")
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        XCTAssertEqual(HarnessLC.signed.count, 1, "signed at its install, not again")
        XCTAssertEqual(setup.certificateWorks, true, "the certificate, which works, is not blamed")
    }

    func testAGameSignedWithAnOldCertificateIsSignedAgainAtItsStart() async throws {
        let app = try await installed(.plain())
        HarnessLC.installCertificate(HarnessCertificate(team: "HARNESS001", password: "harness", serial: 77))
        try await play(app)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, 2)
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    func testTheSignerFailingAtTheStartSaysWhy() async throws {
        let app = try await installed(.plain())
        HarnessLC.installCertificate(HarnessCertificate(team: "HARNESS001", password: "harness", serial: 78))
        HarnessLC.signing = .fails("The signer: the certificate's private key does not open")
        try await play(app)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        XCTAssertEqual(actions.notice?.title, CartoucheText.startFailed)
        XCTAssertEqual(actions.notice?.message, "The signer: the certificate's private key does not open")
    }

    // MARK: A game LiveContainer did not sign whole

    /// A game the signer did not sign whole as it was installed, its executable
    /// signed all the same, as Breath of the Wild's were: LiveContainer
    /// would start it as it is, iOS running its executable. Play signs it
    /// again, whole, once, then starts it.
    func testAGameNotSignedWholeAtItsInstallIsSignedAgainWholeAtItsStart() async throws {
        HarnessLC.signing = .cannotSign(["Frameworks/MoltenVK.framework/MoltenVK"])
        let result = try await install(try HarnessIPA.game(.plain()))
        let app = try XCTUnwrap(result)
        XCTAssertEqual(app.appInfo.cartoucheSigningFailure, "filesNotSigned")
        XCTAssertEqual(HarnessLC.signed.count, 1)

        HarnessLC.signing = .signs
        actions.notice = nil
        try await play(app)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, 2, "signed again, whole")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure, "the mark goes")
        XCTAssertEqual(HarnessLC.launches.count, 1)

        // Signed whole: not again at the next start.
        try await waitUntil("LiveContainer let go of the game") { !app.isAppRunning }
        try await play(app)
        XCTAssertEqual(HarnessLC.signed.count, 2)
        XCTAssertEqual(HarnessLC.launches.count, 2)
    }

    /// A game LiveContainer must sign again at its start, and cannot: the
    /// player reads why, and may sign it again and play from the notice,
    /// which signs it whole, once, then starts it.
    func testAGameThatDoesNotSignAtItsStartSaysWhyAndOffersToSignItAgain() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)
        HarnessLC.installCertificate(HarnessCertificate(team: "HARNESS001", password: "harness", serial: 79))
        HarnessLC.signing = .cannotSign([game.executable])
        try await play(app)
        XCTAssertTrue(HarnessLC.launches.isEmpty)
        XCTAssertEqual(actions.notice?.title, CartoucheText.notSignedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.notSignedFiles + " " + CartoucheText.notSignedAtStart)
        XCTAssertEqual(actions.notice?.signAgain, game.bundleIdentifier)
        XCTAssertEqual(app.appInfo.cartoucheSigningFailure, "filesNotSigned")
        let said = actions.notice?.report?.facts.first { $0.name == "LiveContainer said" }?.value ?? ""
        XCTAssertTrue(said.hasPrefix("/") && said.contains("/" + game.executable + ": Could not sign the executable ("), said)

        HarnessLC.signing = .signs
        let signed = HarnessLC.signed.count
        try await waitUntil("LiveContainer let go of the game") { !app.isAppRunning }
        actions.signAgain(game.bundleIdentifier)
        XCTAssertEqual(actions.work?.kind, .starting)
        try await waitUntil("the start is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, signed + 1, "signed again, whole, once")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
        XCTAssertEqual(HarnessLC.launches.count, 1)
    }

    /// Signing it again whole at its start fails: the start goes on, as
    /// LiveContainer starts a game iOS runs the executable of, and the
    /// mark goes, so that it is not signed again at each start for nothing.
    func testAGameThatStillDoesNotSignWholeStartsAllTheSame() async throws {
        HarnessLC.signing = .cannotSign(["Frameworks/MoltenVK.framework/MoltenVK"])
        let result = try await install(try HarnessIPA.game(.plain()))
        let app = try XCTUnwrap(result)
        actions.notice = nil
        try await play(app)
        XCTAssertNil(actions.notice)
        XCTAssertEqual(HarnessLC.signed.count, 2, "signed again, whole, once")
        XCTAssertNil(app.appInfo.cartoucheSigningFailure)
        XCTAssertEqual(HarnessLC.launches.count, 1)
        XCTAssertTrue(CartoucheReports.journal(last: 40).contains {
            $0.contains("not signed again whole (filesNotSigned): notSigned; fileKind framework, files 1, kind filesNotSigned")
        }, "the journal says why, in names")
    }

    // MARK: How the game ended, as Cartouche opens again

    // The game's process is Cartouche's own: whatever stopped it, the player
    // was back on the Home Screen, and Cartouche opened again without a word
    // (CartoucheGameEndedInPlace.swift). The harness's Cartouche stays: it
    // starts the game, writes what the game and LiveContainer leave, then
    // does what the next opening does.

    /// Cartouche opens again after APP, the last game that took its place.
    private func openAgain(after app: LCAppModel, file: StaticString = #filePath, line: UInt = #line) throws {
        let start = try XCTUnwrap(CartoucheInPlaceStart.take(), "the start is written down", file: file, line: line)
        XCTAssertEqual(start.dataFolder, try dataFolder(of: app).lastPathComponent, file: file, line: line)
        XCTAssertNil(CartoucheInPlaceStart.take(), "it is read once", file: file, line: line)
        actions.tellEnd(of: app, inPlaceSince: start)
    }

    func testAGameThatCrashedInCartouchesPlaceSaysSoAsItOpensAgain() async throws {
        let app = try await installed(.plain())
        try await play(app)
        try recordEnd(of: app, Self.crashEvent, log: Self.crashLine)
        let reported = try await notifications(CartoucheReports.reported) { try openAgain(after: app) }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameCrashedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameCrashed)
        let report = try XCTUnwrap(actions.notice?.report, "the player can copy a report")
        XCTAssertEqual(report.facts.first { $0.name == "Crash" }?.value, "signal 11 at main+0x1a2b3c")
        let after = report.facts.first { $0.name == "After" }?.value ?? ""
        XCTAssertTrue(after.hasSuffix(" s, in Cartouche's place"), after)
        XCTAssertTrue(reported.isEmpty, "the session's measurements tell the crash already")
    }

    func testAGameThatRanOutOfRoomInCartouchesPlaceSaysSoAsItOpensAgain() async throws {
        let app = try await installed(.plain())
        try await play(app)
        try recordEnd(of: app, "\"outcome\":\"crash\",\"exit_code\":87",
                      log: "[dm] [RED] [mem] guest file: 2.4 GB free on its disk (47.2 with what the system can purge), "
                          + "1.8 GB of it still to be taken by dirty pages: under 2.0 GB left, stopping the game\n")
        try openAgain(after: app)
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        let amount = { (gigabytes: Double) in CartoucheText.storageAmount(bytes: Int64((gigabytes * 1_073_741_824).rounded())) }
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameStoppedSpace(free: amount(2.4), available: amount(47.2)))
    }

    /// LiveContainer keeps why a game did not open for its own page, which
    /// shows dyld's words alone: Cartouche takes them, says what to do, and
    /// gives them in the report.
    func testAGameThatDidNotOpenInCartouchesPlaceSaysWhyAsItOpensAgain() async throws {
        let game = HarnessGame.plain()
        let app = try await installed(game)
        try await play(app)
        let dyld = "dlopen(/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game, 0x0009): "
            + "tried: '/private/var/mobile/Containers/Data/Application/5D2C/Documents/Applications/Game.app/Game' "
            + "(code signature invalid in <8E1F2A3B-0C4D-3E5F-9A6B-7C8D9E0F1A2B>)"
        UserDefaults.standard.set(dyld, forKey: CartoucheGameActions.lastErrorKey)
        let reported = try await notifications(CartoucheReports.reported) { try openAgain(after: app) }
        XCTAssertEqual(actions.notice?.title, CartoucheText.gameStoppedTitle(app.displayName))
        XCTAssertEqual(actions.notice?.message, CartoucheText.gameSignatureRefused)
        XCTAssertEqual(actions.notice?.signAgain, game.bundleIdentifier)
        XCTAssertEqual(actions.notice?.report?.facts.first { $0.name == "LiveContainer said" }?.value, dyld)
        XCTAssertNil(UserDefaults.standard.string(forKey: CartoucheGameActions.lastErrorKey), "LiveContainer's page has nothing to show")
        let failure = try XCTUnwrap(reported.compactMap { $0.userInfo?["failure"] as? CartoucheFailure }.last)
        XCTAssertEqual(failure.cause, .notSigned)
        XCTAssertEqual(failure.stage, "gameProcess")
        XCTAssertNil(failure.seconds, "no one knows when it stopped")
    }

    /// Nothing to tell of a game the player quit, whatever its process left
    /// as it ended, nor of one that says nothing: iOS stopped it, or the
    /// player closed it. The session before, which crashed, is not this one.
    func testAGameThatDidNotStopOnAnErrorLeavesNothingToTell() async throws {
        let app = try await installed(.plain())
        try await play(app)
        try recordEnd(of: app, Self.crashEvent, log: Self.crashLine)
        try await waitUntil("LiveContainer let go of the game") { !app.isAppRunning }
        try await play(app)
        try openAgain(after: app)
        XCTAssertNil(actions.notice, "the session before had crashed, and was told")

        try await waitUntil("LiveContainer let go of the game") { !app.isAppRunning }
        try await play(app)
        try recordQuit(of: app, why: "in-game quit")
        UserDefaults.standard.set("App returned from its main function with code 0.", forKey: CartoucheGameActions.lastErrorKey)
        try openAgain(after: app)
        XCTAssertNil(actions.notice, "the player quit it")
        XCTAssertNil(UserDefaults.standard.string(forKey: CartoucheGameActions.lastErrorKey))
    }
}
