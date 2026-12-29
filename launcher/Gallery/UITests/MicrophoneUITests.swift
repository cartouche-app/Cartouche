//
//  MicrophoneUITests.swift
//  CartoucheGalleryUITests
//
//  Microphone, nxnative's setting that lets a game hear the player: behind
//  the console, iOS lets no game hear them, so one with it on starts in
//  Cartouche's place (docs/decisions/264.md), which its sheet says as soon
//  as the player comes back from its settings. Where Play then starts it is
//  the harness's (BehindConsoleTests).
//

import XCTest

extension Words {
    static let microphone = "Microphone"                    // setting.microphone
    static let cannotHearBehind = "Behind Cartouche, iOS does not let a game hear you" // sheet.inPlace.microphone
}

final class MicrophoneUITests: ConsoleTestCase {
    /// The game in focus starts behind the console, and its sheet says
    /// nothing of where. Its Microphone turned on, the sheet says under Play
    /// that it starts in Cartouche's place and how to come back, and further
    /// down why, without Try behind Cartouche again, which would change
    /// nothing. Turned off again, it says nothing more.
    @MainActor
    func testTheSheetSaysThatAGameThatHearsThePlayerStartsInCartouchesPlace() {
        let app = openConsole()
        openSheet(of: Games.inFocus, in: app)
        let inPlace = element(beginningWith: Words.startsInPlace, in: app)
        expect(!inPlace.exists, "The sheet says that a game which hears nobody starts in Cartouche's place", in: app)

        turnMicrophone(from: "0", to: "1", in: app)
        expect(inPlace.waitForExistence(timeout: 15),
               "The sheet does not say that a game which hears the player starts in Cartouche's place", in: app)
        scrollTo(element(beginningWith: Words.cannotHearBehind, in: app), "why the game starts in Cartouche's place", in: app)
        expect(!app.buttons[Words.tryBehindAgain].exists,
               "The sheet offers to try behind the console again, where the game would hear nobody", in: app)

        scrollBackTo(app.buttons[Words.gameSettings], "\(Words.gameSettings) on the sheet", in: app)
        turnMicrophone(from: "1", to: "0", in: app)
        expect(waitForGone(inPlace), "The sheet still says Cartouche's place once the microphone is off", in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// From the game's sheet, its settings, on Controls: Microphone, which
    /// is BEFORE, turned to AFTER, then back to the sheet.
    @MainActor
    private func turnMicrophone(from before: String, to after: String, in app: XCUIApplication,
                                file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons[Words.gameSettings], "\(Words.gameSettings) on the sheet", in: app, file: file, line: line)
        tap(element(in: app.buttons, containing: Words.controls), "the Controls category", in: app, file: file, line: line)
        let microphone = element(in: app.switches, beginningWith: Words.microphone)
        scrollTo(microphone, "\(Words.microphone) in the section Controls", in: app, file: file, line: line)
        expect((microphone.value as? String) == before,
               "\(Words.microphone) is \(microphone.value as? String ?? "no value"), not \(before)", in: app, file: file, line: line)
        // The switch, at the end of its row.
        microphone.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        expect(waitUntil(5) { (microphone.value as? String) == after },
               "\(Words.microphone) did not go to \(after): \(microphone.value as? String ?? "no value")", in: app,
               file: file, line: line)
        back(from: Words.gameSettings, in: app, file: file, line: line)
    }
}
