//
//  StretchedPictureUITests.swift
//  CartoucheGalleryUITests
//
//  Stretch the picture, Cartouche's own choice among a game's settings
//  (docs/decisions/229.md): in the section Game, off until the player turns
//  it on, kept as the settings open again, and turned off by Reset to
//  tested defaults with nxnative's settings. What it does in the game is
//  the harness's (StretchedPictureTests, PlayTests).
//

import XCTest

extension Words {
    static let stretchPicture = "Stretch the picture"      // settings.stretch
    static let resetSettings = "Reset to tested defaults"  // settings.reset
}

final class StretchedPictureUITests: ConsoleTestCase {
    /// From the sheet of the game in focus, its settings show Stretch the
    /// picture off; turned on, it is on again as they open again, and Reset
    /// to tested defaults turns it off.
    @MainActor
    func testStretchThePictureIsOffUntilThePlayerTurnsItOn() {
        let app = openConsole()
        let stretch = openStretchPicture(in: app)
        let before = stretch.value as? String
        expect(before == "0", "\(Words.stretchPicture) is \(before ?? "no value"), not off, before the player turns it on",
               in: app)
        // The switch, at the end of its row.
        stretch.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        expect(waitUntil(5) { (stretch.value as? String) == "1" },
               "\(Words.stretchPicture) did not turn on: \(stretch.value as? String ?? "no value")", in: app)
        tap(app.buttons[Words.done].firstMatch, "Done of the settings", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)

        // Once more: on still, until Reset turns it off.
        let again = openStretchPicture(in: app)
        expect((again.value as? String) == "1",
               "\(Words.stretchPicture) is \(again.value as? String ?? "no value") again, not on", in: app)
        scrollAndTap(app.buttons[Words.resetSettings], Words.resetSettings, in: app)
        scrollBackTo(again, "\(Words.stretchPicture), after \(Words.resetSettings)", in: app)
        expect(waitUntil(5) { (again.value as? String) == "0" },
               "\(Words.resetSettings) left \(Words.stretchPicture) \(again.value as? String ?? "with no value")", in: app)
        tap(app.buttons[Words.done].firstMatch, "Done of the settings", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// The sheet of the game in focus, then its settings, on Game, the
    /// first category: the switch of Stretch the picture, under nxnative's
    /// rows of the picture and the language.
    @MainActor
    private func openStretchPicture(in app: XCUIApplication) -> XCUIElement {
        tap(app.buttons[Words.details], "Details of the game in focus", in: app)
        tap(app.buttons[Words.gameSettings], "Game settings on the sheet", in: app)
        let toggle = element(in: app.switches, beginningWith: Words.stretchPicture)
        scrollTo(toggle, "\(Words.stretchPicture) in the section Game", in: app)
        return toggle
    }
}
