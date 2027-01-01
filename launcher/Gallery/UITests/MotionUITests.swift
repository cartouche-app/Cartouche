//
//  MotionUITests.swift
//  CartoucheGalleryUITests
//
//  Motion, Cartouche's own choice among a game's settings
//  (docs/decisions/276.md): in the section Controls, automatic until the
//  player chooses what the game follows as they aim or tilt, kept as the
//  settings open again, and automatic again with Reset to tested defaults.
//  What a start then writes for the game is the harness's (PlayTests).
//

import XCTest

extension Words {
    static let motion = "Motion"                              // settings.motion
    static let motionAutomatic = "Automatic"                  // settings.motion.automatic
    static let motionRightStick = "The right stick"           // settings.motion.rightStick
    static let motionStickNote = "While you play, the right stick" // settings.motion.rightStick.note
}

final class MotionUITests: ConsoleTestCase {
    /// From the sheet of the game in focus, its settings show Motion
    /// automatic; the right stick picked in its menu, a line under it says
    /// what becomes of the camera, and both are there as the settings open
    /// again. Reset to tested defaults brings Automatic back.
    @MainActor
    func testMotionIsAutomaticUntilThePlayerChoosesTheRightStick() {
        let app = openConsole()
        let motion = openMotion(in: app)
        expect(says(motion, Words.motionAutomatic), "Motion says \(said(motion)) before the player chooses", in: app)
        let line = element(beginningWith: Words.motionStickNote, in: app)
        expect(!line.exists, "The right stick's line shows before the player chooses it", in: app)

        tap(motion, "the menu of \(Words.motion)", in: app)
        tap(app.buttons[Words.motionRightStick], "\(Words.motionRightStick) in the menu of \(Words.motion)", in: app)
        expect(waitUntil(10) { says(motion, Words.motionRightStick) },
               "Motion says \(said(motion)) once the right stick was picked", in: app)
        expect(line.waitForExistence(timeout: 10), "Nothing under Motion says what becomes of the camera", in: app)
        tap(app.buttons[Words.done].firstMatch, "Done of the settings", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)

        // Once more: the right stick still, until Reset.
        let again = openMotion(in: app)
        expect(says(again, Words.motionRightStick), "Motion says \(said(again)) again, not the right stick", in: app)
        scrollAndTap(app.buttons[Words.resetSettings], Words.resetSettings, in: app)
        scrollBackTo(again, "\(Words.motion), after \(Words.resetSettings)", in: app)
        expect(waitUntil(10) { says(again, Words.motionAutomatic) }, "\(Words.resetSettings) left Motion on \(said(again))", in: app)
        expect(waitForGone(line), "The right stick's line stayed once Motion was automatic", in: app)
        tap(app.buttons[Words.done].firstMatch, "Done of the settings", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// The sheet of the game in focus, then its settings, on Controls: the
    /// menu of Motion, before nxnative's Game rumble.
    @MainActor
    private func openMotion(in app: XCUIApplication) -> XCUIElement {
        tap(app.buttons[Words.details], "Details of the game in focus", in: app)
        tap(app.buttons[Words.gameSettings], "Game settings on the sheet", in: app)
        tap(element(in: app.buttons, containing: Words.controls), "the Controls category", in: app)
        let menu = element(in: app.buttons, beginningWith: Words.motion)
        scrollTo(menu, "\(Words.motion) in the section Controls", in: app)
        return menu
    }

    /// What the menu of Motion says: its choice is its value, or comes after
    /// its name, as the system reads it.
    @MainActor
    private func said(_ menu: XCUIElement) -> String {
        guard menu.exists else { return "nothing" }
        return [menu.label, menu.value as? String ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    @MainActor
    private func says(_ menu: XCUIElement, _ choice: String) -> Bool { said(menu).hasSuffix(choice) }
}
