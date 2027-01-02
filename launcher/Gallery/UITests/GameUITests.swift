//
//  GameUITests.swift
//  CartoucheGalleryUITests
//
//  A game of the player's beyond its settings: its info, which the player
//  changes from its sheet and puts back to Cartouche's; its log, which the
//  player shares from its sheet as the game wrote it, or sends to
//  Cartouche cleaned; the game paused behind the console, which the home
//  offers to resume or to quit, Quit asking first; an install, under way
//  over the console, or failed, with the report to copy; its builds on
//  the player's Mac, from its sheet; the memory its sheet counts once
//  Game Mode came; and what its sheet says when it starts in Cartouche's
//  place. The gallery stands in for the games, their logs, their
//  install and their process (GalleryStubs.swift), for Cartouche's own
//  memory (GalleryState.ownLimitMiB), for the last game's behind the
//  console (work: in-place), and for the Mac (GalleryMac).
//

import XCTest

/// The words of a game's log, from its sheet (CartoucheGameLogView).
extension Words {
    static let shareLog = "Share the log"                   // gameLog.row
    static let gameLog = "Game log"                         // gameLog.title
    static let lastSession = "Last session"                 // gameLog.last
    static let endedInACrash = "Ended in a crash"           // gameLog.crashed
    static let sendTheLog = "Send the log…"                 // gameLog.share
    static let wentWrongCrash = "Crash"                     // gameLog.trouble.crash
    static let wentWrongFreeze = "Freeze or endless loading" // gameLog.trouble.freeze
    static let sendToCartouche = "Send to Cartouche"        // report.sendToCartouche
    static let whatCartoucheReceives = "What Cartouche receives" // gameLog.whatIsSent
}

/// The words of a game's build on the player's Mac, on its sheet, and of
/// the page of all the Mac's builds it opens (decision 96).
extension Words {
    static let macUpToDate = "Up to date on the Mac"        // mac.build.upToDate.built
    static let macBuilding = "Building on the Mac"          // mac.build.building
    static let macWaitingAfterOne = "Waiting its turn on the Mac, after 1 game" // mac.build.waiting.one
    static let addToMacQueue = "Add to the Mac’s queue"     // mac.build.action.queue
    static let macBuilds = "All the Mac’s builds"           // mac.builds.all
    static let macImproved = "nxnative improved it"         // mac.build.improved
    static let macCrashing = "Its last build on the Mac crashes as it starts" // mac.build.crashing
    static let rebuildOnTheMac = "Rebuild on the Mac"       // mac.build.action.rebuild
    static let stopItsBuild = "Stop its build"              // mac.build.stop
    static let removeFromQueue = "Remove from the queue"    // mac.build.remove
    static let macBuildsPage = "Builds"                     // mac.builds.page
    static let removeGameFromQueue = "Remove %@ from the queue" // mac.builds.remove
}

/// The words of what a game needs, on its sheet: the line that says this
/// iPhone has it all, which shows only when the game's memory fits too.
extension Words {
    static let requirementsMet = "This iPhone has what it needs" // sheet.requirements.met
}

/// The words of a game that starts in Cartouche's place, on its sheet: how
/// to come back from it, why, and the button for one that may start behind
/// the console after all.
extension Words {
    static let startsInPlace = "This game starts in Cartouche’s place. Its Home button pauses it" // sheet.inPlace.back
    static let shortOfMemoryBehind = "Behind Cartouche, this game would run short of memory" // sheet.inPlace
    static let tryBehindAgain = "Try behind Cartouche again" // sheet.inPlace.retry
}

/// The words of an install the player stops, on its card
/// (CartoucheGameWorkView).
extension Words {
    static let stop = "Stop"                                // work.stop
    static let goOn = "Go on"                               // work.stop.goOn
    static let stopThisInstall = "Stop this install?"       // work.stop.install.question
}

/// The words of a game that crashed behind the console.
extension Words {
    static let gameCrashed = "%@ crashed"                   // running.crashed.title
}

final class GameUITests: ConsoleTestCase {
    /// The first of the player's games, the one work: paused pauses; the
    /// console opens with another in focus, the first by name.
    private var game: String { Games.names[0] }

    /// The game's info, from its sheet: a new name shows on the sheet and
    /// on the home; Back to Cartouche's info puts the old one back.
    @MainActor
    func testTheInfoOfAGameChangesAndGoesBack() {
        let app = openConsole(Launch(typing: true))
        let name = "My Kart"
        editInfo(of: game, in: app)
        replaceText(in: app.textFields.firstMatch, with: name, "the game's name", in: app)
        saveInfo(in: app)
        expect(sheetShows(name, in: app), "The sheet does not show the new name, \(name)", in: app)
        closeSheet(in: app)
        expect(app.buttons[name].waitForExistence(timeout: 10), "The home does not show the new name, \(name)", in: app)
        expect(!app.buttons[game].exists, "The home still shows \(game) under its new name", in: app)

        // Back to Cartouche's info.
        editInfo(of: name, in: app)
        scrollAndTap(app.buttons[Words.backToCartouchesInfo], "Back to Cartouche's info", in: app)
        saveInfo(in: app)
        expect(sheetShows(game, in: app), "The sheet does not show \(game) again", in: app)
        closeSheet(in: app)
        expect(app.buttons[game].waitForExistence(timeout: 10), "The home does not show \(game) again", in: app)
        expect(!app.buttons[name].exists, "The home still shows \(name)", in: app)
        expectMainThreadAnswered(app)
    }

    /// Game Mode gives Cartouche 8,192 MiB a moment after the console
    /// opens, which measures 6,144 at first (work: game-mode-later), and a
    /// game in Cartouche's place has the 8,192: Mario Kart World's sheet,
    /// up to 8,183 MiB, says this iPhone has what the game needs. Measured
    /// once, as the console opened, the sheet said a game may use 6,144 MiB,
    /// and listed what the game needs, its memory short.
    @MainActor
    func testTheSheetCountsTheMemoryGameModeGivesAMomentLater() {
        let app = openConsole(Launch(work: "game-mode-later"))
        openSheet(of: game, in: app)
        let met = element(beginningWith: Words.requirementsMet, in: app)
        scrollTo(met, "\(Words.requirementsMet) on the sheet of \(game)", in: app)
        expectMainThreadAnswered(app)
    }

    /// Mario Kart World, which needs more memory than a game has behind the
    /// console on an iPhone with 12 GB, starts in Cartouche's place, where
    /// going back to Cartouche closes it (work: in-place): its sheet says so
    /// under Play, and further down why, without Try behind Cartouche again,
    /// which would change nothing. Link's Awakening, which starts behind the
    /// console, says nothing of it.
    @MainActor
    func testTheSheetOfAGameInCartouchesPlaceSaysHowToComeBack() {
        let app = openConsole(Launch(work: "in-place"))
        openSheet(of: game, in: app)
        expect(element(beginningWith: Words.startsInPlace, in: app).waitForExistence(timeout: 15),
               "The sheet of \(game) does not say that it starts in Cartouche's place, nor how to come back", in: app)
        scrollTo(element(beginningWith: Words.shortOfMemoryBehind, in: app), "why \(game) starts in Cartouche's place", in: app)
        expect(!app.buttons[Words.tryBehindAgain].exists,
               "The sheet of \(game) offers to try behind the console again, which would change nothing", in: app)
        closeSheet(in: app)

        let behind = Games.names[2]
        openSheet(of: behind, in: app)
        expect(!element(beginningWith: Words.startsInPlace, in: app).exists,
               "The sheet of \(behind), which starts behind the console, says that it starts in Cartouche's place", in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// The screen that such a game's Home button pauses it under
    /// (docs/decisions/247.md), over one held upright, in French, whose
    /// words are longer: Resume and Back to Cartouche, one above the other,
    /// each as large as the other, its words on one line. Back to Cartouche
    /// took two here, in a button as narrow as its longest word.
    @MainActor
    func testInFrenchThePauseOfAGameInCartouchesPlaceKeepsEachButtonOnOneLine() {
        var launch = Launch()
        launch.screen = "home-in-place-paused"
        launch.language = "fr"
        let app = launchGallery(launch)
        let resume = app.buttons[FrenchWords.resume]
        let back = app.buttons[FrenchWords.backToCartouche]
        expect(resume.waitForExistence(timeout: Self.firstLaunch), "The pause did not come up in French", in: app)
        expect(back.exists, "The pause does not offer to go back to Cartouche", in: app)
        let frames = [resume.frame, back.frame]
        print("== \(name): \(frames)")
        expect(frames[0].maxY < frames[1].minY, "Resume is not above Back to Cartouche: \(frames)", in: app)
        expect(abs(frames[0].width - frames[1].width) < 1, "One button is wider than the other: \(frames)", in: app)
        // 51 points high with one line, 71 with two.
        expect(frames.allSatisfy { $0.height < 60 }, "A button's words take two lines: \(frames)", in: app)
    }

    /// A game's log, from its sheet: its page shows the game's last
    /// session, which ended in a crash, offers to send the log as the game
    /// wrote it, once the zip is made, or to Cartouche, which waits for the
    /// player to touch what went wrong, one answer at a time, and shows
    /// what Cartouche would receive: that answer, and the log cleaned, the
    /// device's paths taken out.
    @MainActor
    func testAGamesLogIsSharedFromItsSheet() {
        let app = openConsole(Launch(work: "log"))
        openSheet(of: game, in: app)
        scrollAndTap(app.buttons[Words.shareLog], "Share the log", in: app)
        expect(app.navigationBars[Words.gameLog].waitForExistence(timeout: 15), "No page \(Words.gameLog)", in: app)
        let last = element(beginningWith: Words.lastSession, in: app)
        expect(last.waitForExistence(timeout: 15), "The log's page does not show the last session", in: app)
        expect(last.label.contains(Words.endedInACrash), "The last session does not say it ended in a crash: \(last.label)",
               in: app)
        expect(app.buttons[Words.sendTheLog].waitForExistence(timeout: 15), "The log's page does not offer to send the log",
               in: app)
        // Down to the last row: Send to Cartouche, just over it, is on the
        // screen with the answers.
        let received = app.buttons[Words.whatCartoucheReceives]
        scrollTo(received, "\(Words.whatCartoucheReceives) on the log's page", in: app)
        let send = app.buttons[Words.sendToCartouche]
        expect(send.exists, "The log's page does not offer to send it to Cartouche", in: app)
        expect(!send.isEnabled, "Send to Cartouche does not wait for what went wrong", in: app)
        let freeze = app.buttons[Words.wentWrongFreeze], crash = app.buttons[Words.wentWrongCrash]
        scrollAndTap(freeze, Words.wentWrongFreeze, in: app)
        expect(waitUntil(10) { freeze.isSelected && send.isEnabled },
               "\(Words.wentWrongFreeze) is touched, and Send to Cartouche still waits", in: app)
        scrollAndTap(crash, Words.wentWrongCrash, in: app)
        expect(waitUntil(10) { crash.isSelected && !freeze.isSelected },
               "\(Words.wentWrongCrash) did not take the place of \(Words.wentWrongFreeze)", in: app)
        expect(send.isEnabled, "Send to Cartouche waits again once the answer changed", in: app)

        scrollAndTap(received, Words.whatCartoucheReceives, in: app)
        let sent = element(containing: "Cartouche game log", in: app)
        expect(sent.waitForExistence(timeout: 15), "No page of what Cartouche receives", in: app)
        expect(sent.label.contains("What went wrong: crash"), "What Cartouche receives does not say what went wrong: "
               + "\(sent.label.prefix(300))", in: app)
        expect(element(containing: "boot: game files <container>/", in: app).exists,
               "What Cartouche receives does not show the log cleaned: \(sent.label.prefix(300))", in: app)
        expect(!element(containing: "/private/var", in: app).exists, "What Cartouche receives holds the device's paths",
               in: app)
        expectMainThreadAnswered(app)
    }

    /// The game paused behind the console: the home offers Resume and
    /// Quit, and so does its sheet, which says it is paused; Quit asks
    /// first, and the game stays paused until the player says so.
    @MainActor
    func testAGamePausedBehindTheConsoleAsksBeforeQuitting() {
        let app = openConsole(Launch(work: "paused"))
        expect(app.buttons[Words.resume].waitForExistence(timeout: 15), "The home does not offer to resume the game paused",
               in: app)
        let question = String(format: Words.quitQuestion, game)
        askToQuit(question, in: app)
        expect(app.buttons[Words.resume].waitForExistence(timeout: 10), "The game paused went once the question was answered",
               in: app)

        openSheet(of: game, in: app)
        expect(element(beginningWith: Words.paused, in: app).waitForExistence(timeout: 15),
               "The sheet does not say the game is paused behind Cartouche", in: app)
        expect(buttonOnTop(Words.resume, in: app, timeout: 5) != nil, "The sheet does not offer to resume the game paused",
               in: app)
        askToQuit(question, in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// A game being installed: over the console, its name, the step under
    /// way, and that the player can leave Cartouche meanwhile, as iOS goes
    /// on with it; the console answers throughout. The install reads as one
    /// element, whose label joins its lines.
    @MainActor
    func testAnInstallUnderWayShowsOverTheConsole() {
        let app = launchGallery(Launch(work: "installing", sheet: Games.owned[0]))
        let title = String(format: Words.installing, game)
        let install = element(containing: title, in: app)
        expect(install.waitForExistence(timeout: Self.firstLaunch), "No \(title) over the console", in: app)
        expect(install.label.contains(Words.unpacking), "The install does not say what it does now: \(install.label)", in: app)
        expect(install.label.contains(Words.canLeave), "The install does not say the player can leave Cartouche: \(install.label)",
               in: app)
        // A few seconds of it, as a player would watch it.
        Thread.sleep(forTimeInterval: 3)
        expectMainThreadAnswered(app)
    }

    /// Stop, on the card of an install a part of which is copied: the card
    /// asks first, Go on goes on, and Stop, said again, brings the console
    /// back.
    @MainActor
    func testAnInstallStopsOnceThePlayerSaysItTwice() {
        let app = launchGallery(Launch(work: "installing", sheet: Games.owned[0]))
        let install = element(containing: String(format: Words.installing, game), in: app)
        expect(install.waitForExistence(timeout: Self.firstLaunch), "No install over the console", in: app)
        let question = element(beginningWith: Words.stopThisInstall, in: app)

        tap(app.buttons[Words.stop], "Stop, on the card of the install", in: app)
        expect(question.waitForExistence(timeout: 10), "The card does not ask before it stops the install", in: app)
        tap(app.buttons[Words.goOn], "Go on, on the question", in: app)
        expect(waitForGone(question), "Go on did not close the question", in: app)
        expect(install.exists, "The install went though the player let it go on", in: app)

        tap(app.buttons[Words.stop], "Stop, on the card of the install", in: app)
        expect(question.waitForExistence(timeout: 10), "The card does not ask again", in: app)
        tap(app.buttons[Words.stop], "Stop, on the question", in: app)
        expect(waitForGone(install), "The install is still over the console", in: app)
        expect(isOnConsole(app), "The console did not come back", in: app)
        expectMainThreadAnswered(app)
    }

    /// An install the network dropped halfway: the alert says the game was
    /// not installed and offers its report, which Copy the report copies,
    /// as a banner says for a moment, and the console comes back.
    @MainActor
    func testAFailedInstallGivesItsReport() {
        let app = launchGallery(Launch(work: "install-failed", sheet: Games.owned[0]))
        let alert = app.alerts[Words.installFailed]
        expect(alert.waitForExistence(timeout: Self.firstLaunch), "No alert of the install that failed", in: app)
        copyTheReport(of: alert, in: app)
    }

    /// A game that crashed behind the console: the alert says so by its
    /// name, where it said only that the game had closed on its own, and
    /// offers its report in the same way.
    @MainActor
    func testAGameThatCrashedGivesItsReport() {
        let app = launchGallery(Launch(work: "crashed", sheet: Games.owned[0]))
        let alert = app.alerts[String(format: Words.gameCrashed, game)]
        expect(alert.waitForExistence(timeout: Self.firstLaunch), "No alert of the game that crashed", in: app)
        copyTheReport(of: alert, in: app)
    }

    /// Copy the report, on ALERT: a banner says for a moment that it is
    /// copied, the alert closes, and the console comes back.
    @MainActor
    private func copyTheReport(of alert: XCUIElement, in app: XCUIApplication) {
        tap(alert.buttons[Words.copyReport], "Copy the report, on the alert", in: app)
        // The banner reads as one element, and goes after two seconds and a
        // half of the main thread's time (CartoucheMoment): looked for at
        // once, as waitForExistence does only a second after it begins.
        let copied = element(containing: Words.reportCopied, in: app)
        expect(waitUntil(5) { copied.exists }, "No word that the report was copied", in: app)
        expect(waitForGone(alert), "Copy the report did not close the alert", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the report", in: app)
        expectMainThreadAnswered(app)
    }

    /// A game's builds on the player's Mac, from its sheet, while Cartouche
    /// Builder builds another: the game up to date there, added to the
    /// Mac's queue, waits its turn after the game waiting, and can leave
    /// the queue; the Mac's builds, which the sheet opens, list the game
    /// building and those waiting, the next first, and take the game out
    /// of the queue; the game building says so on its sheet, with nothing
    /// to ask but Stop its build, after which the Mac goes on with the
    /// next.
    @MainActor
    func testAGameAddedToTheMacsQueueWaitsItsTurn() {
        let app = openConsole(Launch(work: "mac-builds"))
        // Mario Kart World builds on the Mac, Donkey Kong Bananza waits its
        // turn, Link's Awakening is up to date there (GalleryMac.builds).
        let building = Games.names[0], waiting = Games.names[1], upToDate = Games.names[2]
        openSheet(of: upToDate, in: app)
        scrollTo(element(beginningWith: Words.macUpToDate, in: app), "the game up to date on the Mac", in: app)
        scrollAndTap(app.buttons[Words.addToMacQueue], "Add to the Mac's queue", in: app)
        expect(element(beginningWith: Words.macWaitingAfterOne, in: app).waitForExistence(timeout: 10),
               "The game added to the Mac's queue does not wait its turn after the game waiting", in: app)
        expect(!app.buttons[Words.addToMacQueue].exists, "The sheet still offers to add the game to the Mac's queue", in: app)
        expect(app.buttons[Words.removeFromQueue].exists, "The game waiting its turn cannot leave the Mac's queue", in: app)

        scrollAndTap(app.buttons[Words.macBuilds], "The Mac's builds", in: app)
        expect(app.navigationBars[Words.macBuildsPage].waitForExistence(timeout: 15), "The Mac's builds did not open", in: app)
        // In the order the page shows them, top to bottom.
        let list = app.collectionViews.descendants(matching: .any)
        for (words, what) in [(building, "the game building"),
                              ("1. " + waiting, "the game waiting, first"),
                              ("2. " + upToDate, "the game added to the queue, second")] {
            scrollTo(element(in: list, beginningWith: words), what + " in the Mac's builds", in: app)
        }
        let remove = app.buttons[String(format: Words.removeGameFromQueue, upToDate)]
        scrollAndTap(remove, "Remove, for the game added to the queue", in: app)
        expect(waitForGone(element(in: list, beginningWith: "2. " + upToDate)), "The game removed from the queue still waits its turn",
               in: app)
        back(from: Words.macBuildsPage, in: app)
        scrollTo(app.buttons[Words.addToMacQueue], "Add to the Mac's queue, once the game left the queue", in: app)
        closeSheet(in: app)

        openSheet(of: building, in: app)
        scrollTo(element(beginningWith: Words.macBuilding, in: app), "the game building on the Mac", in: app)
        expect(!app.buttons[Words.addToMacQueue].exists, "The sheet offers to add the game building to the Mac's queue",
               in: app)
        scrollAndTap(app.buttons[Words.stopItsBuild], "Stop its build, for the game building", in: app)
        // nxnative improved it: due again, after the game that now builds.
        expect(element(beginningWith: Words.macImproved, in: app).waitForExistence(timeout: 10),
               "The game whose build stopped does not say it is due again", in: app)
        expect(app.buttons[Words.addToMacQueue].exists, "The game whose build stopped cannot be asked for again", in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// A game whose last build on the player's Mac crashes as it starts, by
    /// the nxnative it was built from (decision 255): its sheet says so,
    /// and offers to rebuild it, which the Mac starts at once.
    @MainActor
    func testAGameThatCrashesAsItStartsIsRebuiltOnTheMac() {
        // The one the gallery's Mac says crashes, and runs once built again
        // (GalleryMac.crashing).
        let crashing = (titleId: "01004D300C5AE000", name: "Kirby and the Forgotten Land")
        let app = openConsole(Launch(owned: [crashing.titleId], work: "mac-crashing"))
        openSheet(of: crashing.name, in: app)
        scrollTo(element(beginningWith: Words.macCrashing, in: app), "the game that crashes as it starts", in: app)
        scrollAndTap(app.buttons[Words.rebuildOnTheMac], "Rebuild on the Mac", in: app)
        expect(element(beginningWith: Words.macBuilding, in: app).waitForExistence(timeout: 10),
               "The game asked for again does not build on the Mac", in: app)
        expect(!element(beginningWith: Words.macCrashing, in: app).exists, "The game building still says it crashes", in: app)
        expect(app.buttons[Words.stopItsBuild].exists, "The build asked for cannot be stopped", in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: Steps

    /// From the home, the sheet of the game named NAME, then its info.
    @MainActor
    private func editInfo(of name: String, in app: XCUIApplication) {
        openSheet(of: name, in: app)
        scrollAndTap(app.buttons[Words.editInfo], "Edit the game's info on the sheet", in: app)
        expect(app.navigationBars[Words.gameInfo].waitForExistence(timeout: 15), "The game's info did not open", in: app)
    }

    /// Save of the game's info, which closes it, back on the sheet.
    @MainActor
    private func saveInfo(in app: XCUIApplication) {
        let bar = app.navigationBars[Words.gameInfo]
        tap(bar.buttons[Words.save], "Save of the game's info", in: app)
        expect(waitForGone(bar), "Save did not close the game's info", in: app)
    }

    /// Quit, on top, the home's or the sheet's, then the question,
    /// QUESTION: the game stays paused until Quit the game, which the
    /// gallery's stand-in answers by closing the question.
    @MainActor
    private func askToQuit(_ question: String, in app: XCUIApplication) {
        tapButtonOnTop(Words.quit, "Quit, for the game paused", in: app)
        let asked = element(labelled: question, in: app)
        expect(asked.waitForExistence(timeout: 10), "Quit did not ask \(question)", in: app)
        tap(app.buttons[Words.quitGame], "Quit the game, in the question", in: app)
        expect(waitForGone(asked), "The question stayed once answered", in: app)
    }
}
