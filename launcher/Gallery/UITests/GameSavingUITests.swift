//
//  GameSavingUITests.swift
//  CartoucheGalleryUITests
//
//  A game quit on the console that saves before it ends
//  (docs/decisions/262.md): the card over it that says so, and Quit now,
//  after a few seconds. The gallery stands the game in, which never ends its
//  save (GalleryGameSaving); when the game is asked, how long it has and
//  what ends it are the harness's (GameQuitTests).
//

import XCTest

extension Words {
    static let gameSaves = "The game is saving before it closes." // running.quit.saving
    static let quitNow = "Quit now"                         // running.quit.now
}

final class GameSavingUITests: ConsoleTestCase {
    /// Quit, for a game paused behind the console, then the question's own
    /// button: over the console, the game says that it saves, by its name;
    /// Quit now is not there at first, then comes, and ends the game: the
    /// home no longer offers to resume it.
    @MainActor
    func testAGameThatSavesSaysSoAndMayBeQuitWithoutWaiting() {
        let app = openConsole(Launch(work: "paused-saves"))
        expect(app.buttons[Words.resume].waitForExistence(timeout: 15), "The home does not offer to resume the game paused",
               in: app)
        tapButtonOnTop(Words.quit, "Quit, for the game paused", in: app)
        tap(app.buttons[Words.quitGame], "Quit the game, in the question", in: app)
        let quit = Date()

        let says = element(containing: Words.gameSaves, in: app)
        expect(says.waitForExistence(timeout: 10), "Nothing says that the game saves before it closes", in: app)
        expect(says.label.contains(Games.names[0]), "The game that saves is not named: \(says.label)", in: app)
        // The game has five seconds before the button comes, more than a Mac
        // of the CI takes to look for it, unless it is a slow one.
        let quitNow = app.buttons[Words.quitNow]
        let isThere = quitNow.exists
        if Date().timeIntervalSince(quit) < 4.5 {
            expect(!isThere, "\(Words.quitNow) is there as the game begins to save", in: app)
        }
        tap(quitNow, "\(Words.quitNow), after a few seconds", in: app, timeout: 20)
        expect(waitForGone(says), "\(Words.quitNow) left the game saving", in: app)
        expect(waitForGone(app.buttons[Words.resume]), "The home still offers to resume the game quit", in: app)
        expectMainThreadAnswered(app)
    }
}
