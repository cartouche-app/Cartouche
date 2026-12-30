//
//  LicencesUITests.swift
//  CartoucheGalleryUITests
//
//  The System page's Licences (CartoucheLicencesView.swift): Cartouche's
//  own, with the page of its source code, whose text opens and is read, and
//  the works Cartouche is built with under it, then the way back.
//

import XCTest

/// The licences' words (CartoucheTextLicences.swift).
extension Words {
    static let licences = "Licences"                        // licences.title
    static let sourceCode = "Source code"                   // licences.source
    static let builtWith = "What Cartouche is built with"   // licences.works
    static let projectPage = "Project page"                 // licences.page
}

final class LicencesUITests: ConsoleTestCase {
    /// The gallery carries those of the built-in SideStore's crates and a few
    /// more (app/licences/works.json), some 180: a page of as many as the
    /// app's, whose list and texts must not hold the main thread.
    @MainActor
    func testALicenceIsReadFromTheSystemPage() {
        let app = openConsole()
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = app.buttons[Words.licences]
        scrollTo(row, "Licences on the System page", in: app)
        tap(row, "Licences on the System page", in: app)
        expect(app.navigationBars[Words.licences].waitForExistence(timeout: 15), "The licences did not open", in: app)
        expect(element(labelled: Words.sourceCode, in: app).waitForExistence(timeout: 15),
               "The licences do not say where Cartouche's source code is", in: app)
        // A list's header, however iOS writes it.
        let works = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", Words.builtWith)).firstMatch
        expect(works.waitForExistence(timeout: 5), "The licences do not list what Cartouche is built with", in: app)

        let own = element(in: app.collectionViews.buttons, beginningWith: "Cartouche, AGPL-3.0")
        tap(own, "Cartouche's own licence", in: app)
        expect(app.navigationBars["Cartouche"].waitForExistence(timeout: 15), "Cartouche's own licence did not open", in: app)
        expect(element(labelled: Words.projectPage, in: app).waitForExistence(timeout: 5),
               "The licence does not say where the project's page is", in: app)
        expect(element(beginningWith: "GNU AFFERO GENERAL PUBLIC LICENSE", in: app).waitForExistence(timeout: 5),
               "The licence's text does not show", in: app)
        // Its lines, which the file cuts to a page's width, in one paragraph.
        let paragraph = element(beginningWith: "The licenses for most software and other practical works are designed to take away your freedom to share and change the works.", in: app)
        scrollTo(paragraph, "The second paragraph of the licence's preamble", in: app)

        back(from: "Cartouche", in: app)
        back(from: Words.licences, in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 10),
               "Back from the licences did not come back to the System page", in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }
}
