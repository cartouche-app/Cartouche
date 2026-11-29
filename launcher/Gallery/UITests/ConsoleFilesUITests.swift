//
//  ConsoleFilesUITests.swift
//  CartoucheGalleryUITests
//
//  The files of the player's console, from the System page (decision
//  182): what Cartouche keeps of them, the Mii heads of the Switch and 12
//  Miis (work console-files, GalleryConsoleFiles.swift), said part by part
//  on their page, then removed after a question, the page and the System
//  page's row saying so.
//

import XCTest

/// The words of the page of the console's files
/// (CartoucheTextConsoleFiles.swift).
extension Words {
    static let consoleFiles = "Your console"                // consoleFiles.title
    static let switchHeads = "Mii heads (Switch)"           // consoleFiles.heads.switch
    static let switch2Heads = "Mii heads (Switch 2)"        // consoleFiles.heads.switch2
    static let headsAdded = "Added"                         // consoleFiles.heads.added
    static let headsMissing = "Missing"                     // consoleFiles.heads.missing
    static let miisMany = "%lld Miis"                       // consoleFiles.miis.many
    static let headsSummary = "Mii heads"                   // consoleFiles.summary.heads
    static let noConsoleFiles = "None"                      // consoleFiles.summary.none
    static let removeConsoleFiles = "Remove these files"    // consoleFiles.remove
    static let consoleFilesRemoved = "Removed: games lose them" // consoleFiles.removed
}

final class ConsoleFilesUITests: ConsoleTestCase {
    /// The page of the console's files, opened from the System page whose
    /// row sums up what Cartouche keeps, shows it part by part: the Switch's
    /// Mii heads added, the Switch 2's missing, 12 Miis: a page that kept
    /// what it read in the System page's binding alone, a constant on the
    /// Mac and in the gallery, showed none of it. Remove these files asks
    /// first, then the page and the row say none is kept.
    @MainActor
    func testTheConsolesFilesShowPartByPartAndGoAfterAQuestion() {
        let app = openConsole(Launch(work: "console-files"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.collectionViews.buttons, beginningWith: Words.consoleFiles)
        scrollTo(row, "Your console's files on the System page", in: app)
        expect(waitUntil(10) { says(row, Words.headsSummary) && says(row, String(format: Words.miisMany, 12)) },
               "The System page's row does not sum up the heads and the 12 Miis: \(row.label)", in: app)
        tap(row, "Your console's files on the System page", in: app)
        let title = app.navigationBars.matching(NSPredicate(format: "identifier BEGINSWITH %@", Words.consoleFiles)).firstMatch
        expect(title.waitForExistence(timeout: 15), "Your console's files did not open", in: app)

        let switchHeads = element(beginningWith: Words.switchHeads, in: app)
        scrollTo(switchHeads, "the Switch's Mii heads on the page", in: app)
        let twelve = String(format: Words.miisMany, 12)
        expect(waitUntil(10) { pageSays(twelve, in: app) }, "The page does not say the 12 Miis kept", in: app)
        expect(pageSays(Words.headsAdded, in: app), "The page does not say the Switch's heads are added", in: app)
        expect(pageSays(Words.headsMissing, in: app), "The page does not say the Switch 2's heads are missing", in: app)

        let remove = element(in: app.buttons, beginningWith: Words.removeConsoleFiles)
        scrollAndTap(remove, "Remove these files", in: app)
        tapButtonOnTop(Words.removeConsoleFiles, "Remove these files, in the question", in: app)
        expect(element(beginningWith: Words.consoleFilesRemoved, in: app).waitForExistence(timeout: 10),
               "Remove these files did not say they were removed", in: app)
        expect(waitUntil(10) { !pageSays(twelve, in: app) }, "The page still says 12 Miis once they were removed", in: app)

        tap(title.buttons.element(boundBy: 0), "Back from Your console's files", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 10),
               "Back from Your console's files did not come back to the System page", in: app)
        expect(waitUntil(10) { says(row, Words.noConsoleFiles) },
               "The System page's row does not say none is kept: \(row.label)", in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// Whether ELEMENT says TEXT, in its label or its value: a row's
    /// LabeledContent may give its content as either.
    @MainActor
    private func says(_ element: XCUIElement, _ text: String) -> Bool {
        element.label.contains(text) || ((element.value as? String) ?? "").contains(text)
    }

    /// Whether the page says TEXT: in a text's or a row's label, or in a
    /// row's value.
    @MainActor
    private func pageSays(_ text: String, in app: XCUIApplication) -> Bool {
        element(in: app.descendants(matching: .any), containing: text).exists
            || app.cells.allElementsBoundByIndex.contains { says($0, text) }
    }
}
