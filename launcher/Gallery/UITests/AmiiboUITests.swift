//
//  AmiiboUITests.swift
//  CartoucheGalleryUITests
//
//  The amiibo a game finds as it starts, one of the player's, chosen from
//  its sheet: the player's three, made up in the gallery's own folder, the
//  game starting with the second (GalleryAmiibo). The choice and the
//  removal are Cartouche's own, on real files (CartoucheAmiibo). And, the
//  game paused behind the console, an amiibo placed on its reader, then
//  taken off: written to the file nxnative reads while the game runs.
//

import XCTest

extension Words {
    static let amiibo = "Amiibo"                            // amiibo.title
    static let amiiboNone = "None"                          // amiibo.summary.none
    static let noAmiibo = "No amiibo"                       // amiibo.none
    static let removeAmiibo = "Remove %@"                   // amiibo.remove.one
    static let remove = "Remove"                            // amiibo.remove
    static let placeAmiibo = "Place %@"                     // amiibo.reader.place
    static let placedAmiibo = "%@ is on the reader"         // amiibo.reader.placed
    static let liftAmiibo = "Take it off the reader"        // amiibo.reader.lift
    static let readerEmpty = "The reader is empty."         // amiibo.reader.lifted
}

extension GalleryWords {
    /// The amiibo the game starts with, and another of the player's
    /// (GalleryAmiibo.figures).
    static let amiiboChosen = "Racer"
    static let amiiboOther = "Wolf"
}

final class AmiiboUITests: ConsoleTestCase {
    /// From the sheet of the game, its row says the amiibo it starts with;
    /// on its page, another is chosen, which the row says once back; that
    /// one removed after a question, the game starts with none, all
    /// without an error, the console answering throughout. The game is the
    /// first of the player's, whose saves the gallery has (work: amiibo).
    @MainActor
    func testAnAmiiboChosenThenRemovedLeavesTheGameWithNone() {
        let app = openConsole(Launch(work: "amiibo"))
        openSheet(of: Games.names[0], in: app)

        let row = element(in: app.buttons, beginningWith: Words.amiibo)
        scrollTo(row, "\(Words.amiibo), on the sheet", in: app)
        expect(waitUntil(10) { says(row, GalleryWords.amiiboChosen) },
               "The sheet's \(Words.amiibo) says \(said(by: row)), not \(GalleryWords.amiiboChosen)", in: app)

        // Another one chosen.
        scrollAndTap(row, "\(Words.amiibo), on the sheet", in: app)
        expect(app.navigationBars[Words.amiibo].waitForExistence(timeout: 15), "\(Words.amiibo) did not open", in: app)
        let chosen = app.buttons[GalleryWords.amiiboChosen].firstMatch
        let other = app.buttons[GalleryWords.amiiboOther].firstMatch
        expect(other.waitForExistence(timeout: 15), "\(Words.amiibo) lists no \(GalleryWords.amiiboOther)", in: app)
        expect(chosen.isSelected, "\(GalleryWords.amiiboChosen), which the game starts with, is not ticked", in: app)
        scrollAndTap(other, GalleryWords.amiiboOther, in: app)
        expect(waitUntil(10) { other.isSelected && !chosen.isSelected },
               "\(GalleryWords.amiiboOther) is not the one ticked once chosen", in: app)
        back(from: Words.amiibo, in: app)
        expect(waitUntil(10) { says(row, GalleryWords.amiiboOther) },
               "The sheet's \(Words.amiibo) says \(said(by: row)) once \(GalleryWords.amiiboOther) was chosen", in: app)

        // That one removed, after a question: none.
        scrollAndTap(row, "\(Words.amiibo), on the sheet", in: app)
        expect(app.navigationBars[Words.amiibo].waitForExistence(timeout: 15), "\(Words.amiibo) did not open again", in: app)
        let removeOther = String(format: Words.removeAmiibo, GalleryWords.amiiboOther)
        scrollAndTap(app.buttons[removeOther], removeOther, in: app)
        tap(app.buttons[Words.remove].firstMatch, "\(Words.remove), in the question", in: app)
        expect(waitForGone(other), "\(GalleryWords.amiiboOther) is still listed once removed", in: app)
        expect(waitUntil(10) { app.buttons[Words.noAmiibo].firstMatch.isSelected },
               "\(Words.noAmiibo) is not ticked once the game's amiibo was removed", in: app)
        expect(chosen.exists, "\(GalleryWords.amiiboChosen) went with \(GalleryWords.amiiboOther)", in: app)
        expect(app.alerts.count == 0, "The amiibo's page showed an error: \(app.alerts.firstMatch.debugDescription)", in: app)
        back(from: Words.amiibo, in: app)
        expect(waitUntil(10) { says(row, Words.amiiboNone) },
               "The sheet's \(Words.amiibo) says \(said(by: row)) once its amiibo was removed", in: app)

        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// The game paused behind the console, started with its reader (work:
    /// amiibo-running): its amiibo's page offers each of the player's to
    /// place on its reader now; one placed says so, and the reader emptied
    /// says so, without an error, the console answering throughout.
    @MainActor
    func testAnAmiiboIsPlacedOnTheReaderOfTheGamePaused() {
        let app = openConsole(Launch(work: "amiibo-running"))
        openSheet(of: Games.names[0], in: app)
        let row = element(in: app.buttons, beginningWith: Words.amiibo)
        scrollAndTap(row, "\(Words.amiibo), on the sheet", in: app)
        expect(app.navigationBars[Words.amiibo].waitForExistence(timeout: 15), "\(Words.amiibo) did not open", in: app)

        let place = String(format: Words.placeAmiibo, GalleryWords.amiiboOther)
        expect(app.buttons[place].waitForExistence(timeout: 15), "\(Words.amiibo) offers no \(place) while the game runs", in: app)
        scrollAndTap(app.buttons[place], place, in: app)
        let placed = String(format: Words.placedAmiibo, GalleryWords.amiiboOther)
        expect(element(beginningWith: placed, in: app).waitForExistence(timeout: 15),
               "\(Words.amiibo) does not say \(GalleryWords.amiiboOther) is on the reader once placed", in: app)

        scrollAndTap(app.buttons[Words.liftAmiibo], Words.liftAmiibo, in: app)
        expect(element(labelled: Words.readerEmpty, in: app).waitForExistence(timeout: 15),
               "\(Words.amiibo) does not say the reader is empty once \(Words.liftAmiibo) was tapped", in: app)
        expect(app.alerts.count == 0, "The amiibo's page showed an error: \(app.alerts.firstMatch.debugDescription)", in: app)

        back(from: Words.amiibo, in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }

    /// What ROW says: its label and its value, which a row with a summary
    /// gives apart.
    @MainActor
    private func said(by row: XCUIElement) -> String {
        guard row.exists else { return "nothing" }
        return [row.label, row.value as? String].compactMap { $0 }.joined(separator: ", ")
    }

    /// Whether ROW says TEXT, after its title.
    @MainActor
    private func says(_ row: XCUIElement, _ text: String) -> Bool {
        said(by: row).dropFirst(Words.amiibo.count).contains(text)
    }
}
