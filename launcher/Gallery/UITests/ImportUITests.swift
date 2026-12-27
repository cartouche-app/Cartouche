//
//  ImportUITests.swift
//  CartoucheGalleryUITests
//
//  Importing a game: the Files picker from the dock's Import and from the
//  sheet of a game the player does not have yet. It must come, close, and
//  hand over the IPA picked, once, with the console answering throughout.
//  A player with no game, who may have no IPA to import, finds How to get
//  a game beside Import my copy, on the home and on a game's sheet: the
//  guide, over the console.
//  An IPA built without its game files, whose romfs.img Cartouche did not
//  find, takes the one the player chooses in Files from its message.
//  The gallery's install says which IPA it was given (GalleryTesting.swift);
//  the real one, which unpacks and signs the game with LiveContainer, is not
//  in the gallery.
//

import XCTest

/// The words of the message of an IPA built without its game files
/// (decision 238).
extension Words {
    static let chooseRomfs = "Choose the romfs.img"         // work.install.gameFiles.choose
}

/// The image of a game's files the gallery writes beside its IPA, and
/// uitests.sh in On My iPhone (GalleryTest.romfsName).
extension GalleryWords {
    static let romfs = "romfs.img"
}

final class ImportUITests: ConsoleTestCase {
    /// Import shows the Files picker; Cancel closes it, and the console
    /// answers again.
    @MainActor
    func testImportShowsTheFilesPickerAndCancelGivesTheConsoleBack() {
        let app = openConsole()
        tap(app.buttons[Words.importGame], "Import in the dock", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show within a minute of Import", in: app)
        picker.close()
        expect(picker.waitForItToGo(), "The Files picker did not close", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the picker closed", in: app)

        // The console answers: the System page opens, and closes.
        tap(app.buttons[Words.system], "System in the dock", in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)

        // And Import shows the picker again.
        tap(app.buttons[Words.importGame], "Import in the dock, again", in: app)
        expect(picker.waitForIt(), "The Files picker did not show again", in: app)
        picker.close()
        expect(picker.waitForItToGo(), "The Files picker did not close again", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back", in: app)
        expectMainThreadAnswered(app)
    }

    /// The IPA picked goes to the install, once the picker has gone.
    @MainActor
    func testImportInstallsTheIPAPicked() {
        let app = openConsole()
        tap(app.buttons[Words.importGame], "Import in the dock", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show within a minute of Import", in: app)
        picker.pick(GalleryWords.ipa)
        expect(picker.waitForItToGo(), "The Files picker stayed once the IPA was picked", in: app)
        expectInstall(of: GalleryWords.ipa, in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the install", in: app)
        expectMainThreadAnswered(app)
    }

    /// From the sheet of a game the player does not have, Import my copy
    /// shows the picker over the sheet; the IPA picked closes the sheet and
    /// goes to the install.
    @MainActor
    func testImportFromTheSheetOfAGameNotThePlayers() {
        let app = openConsole(Launch(typing: true))
        tap(element(in: app.buttons, beginningWith: Words.allGames), "All games", in: app)
        type("Sentinels", into: app.searchFields.firstMatch, "the search of every game (\(Words.search))", in: app)
        tap(element(in: app.buttons, containing: Games.other), "the cover of \(Games.other)", in: app)
        expect(app.buttons[Words.importCopy].waitForExistence(timeout: 15), "No Import my copy on the sheet", in: app)
        expect(!app.buttons[Words.howToGetGame].exists, "The sheet offers the guide to a player with games", in: app)
        tap(app.buttons[Words.importCopy], "Import my copy on the sheet", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show over the sheet", in: app)
        picker.pick(GalleryWords.ipa)
        expect(picker.waitForItToGo(), "The Files picker stayed once the IPA was picked", in: app)
        expectInstall(of: GalleryWords.ipa, in: app)
        // The sheet went, every game is still there.
        expect(!app.buttons[Words.importCopy].exists, "The sheet stayed over every game after the import", in: app)
        expect(app.searchFields.firstMatch.exists, "Every game went with the sheet", in: app)
        expectMainThreadAnswered(app)
    }

    /// No game yet: Import a game, on the home, offers How to get a game
    /// beside Import my copy, which opens the guide over the console.
    @MainActor
    func testWithNoGameTheHomeOffersTheGuideBesideImport() {
        let app = openConsole(Launch(owned: []))
        let howTo = app.buttons[Words.howToGetGame]
        expect(howTo.waitForExistence(timeout: 15), "Import a game offers no \(Words.howToGetGame) to a player with no game",
               in: app)
        expect(app.buttons[Words.importCopy].exists, "Import a game lost Import my copy", in: app)
        tap(howTo, "\(Words.howToGetGame), on the home", in: app)
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: 15), "\(Words.howToGetGame) did not open the guide", in: app)
        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        expectMainThreadAnswered(app)
    }

    /// No game yet: the sheet of a game the player does not have offers
    /// How to get a game beside Import my copy; the sheet goes, and the
    /// guide opens over every game.
    @MainActor
    func testWithNoGameTheSheetOfAGameOffersTheGuide() {
        let app = openConsole(Launch(owned: [], typing: true))
        tap(element(in: app.buttons, beginningWith: Words.allGames), "All games", in: app)
        type("Sentinels", into: app.searchFields.firstMatch, "the search of every game (\(Words.search))", in: app)
        tap(element(in: app.buttons, containing: Games.other), "the cover of \(Games.other)", in: app)
        tap(app.buttons[Words.howToGetGame], "\(Words.howToGetGame), on the sheet", in: app)
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: 15), "\(Words.howToGetGame) did not open the guide", in: app)
        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitUntil(10) { !guide.exists }, "The guide did not close", in: app)
        expectMainThreadAnswered(app)
    }

    /// An IPA built without its game files, picked in Files with no
    /// romfs.img Cartouche can read beside it: its message offers Choose the
    /// romfs.img beside its report, which shows the Files picker; the image
    /// picked goes to the install, with the IPA, once the picker has gone
    /// (decision 238).
    @MainActor
    func testAnIPAWithoutItsGameFilesTakesTheRomfsChosenFromItsMessage() {
        let app = launchGallery(Launch(work: "game-files-apart"))
        let alert = app.alerts[Words.installFailed]
        expect(alert.waitForExistence(timeout: Self.firstLaunch), "No message of the IPA without its game files", in: app)
        expect(alert.buttons[Words.copyReport].exists, "The message offers no report to copy", in: app)
        tap(alert.buttons[Words.chooseRomfs], "\(Words.chooseRomfs), on the message", in: app)
        expect(waitForGone(alert), "The message stayed once \(Words.chooseRomfs) was tapped", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show within a minute of \(Words.chooseRomfs)", in: app)
        picker.pick(GalleryWords.romfs)
        expect(picker.waitForItToGo(), "The Files picker stayed once the romfs.img was picked", in: app)
        expectInstall(of: GalleryWords.ipa + " with " + GalleryWords.romfs, in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the install", in: app)
        expectMainThreadAnswered(app)
    }
}
