//
//  TextSizeUITests.swift
//  CartoucheGalleryUITests
//
//  The cards over the console that nothing but their buttons closes,
//  Cartouche's update's (CartoucheOverlayCard) and What's new: their buttons
//  are whole on the screen, where a finger reaches them, on an iPhone held
//  sideways and in the largest text size of the iPhone's settings.
//

import XCTest

/// The words of an update that Apple's revocation of the certificate stopped,
/// one of the longest the update's card says.
extension Words {
    static let certificateRevoked = "Apple revoked the certificate Cartouche is signed with" // system.signature.renew.revoked
}

final class TextSizeUITests: ConsoleTestCase {
    /// Accessibility > Display & Text Size > Larger Text, at its end.
    private static let largest = "AccessibilityXXXL"

    override func tearDown() async throws {
        // Upright, as the tests after these take the iPhone.
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
        try await super.tearDown()
    }

    /// An iPhone held sideways, at iOS's default text size: the card of the
    /// update that failed was taller than its screen, its last button, the
    /// report's, under the home bar.
    @MainActor
    func testTheUpdatesButtonsAreOnTheScreenOfAnIPhoneHeldSideways() {
        let app = openFailedUpdate()
        turn(app, sideways: true)
        expectOnTheScreen([Words.done, Words.copyReport], "held sideways", in: app)
        closeFailedUpdate(app)
    }

    /// The largest text size, upright then sideways: every button was out of
    /// the screen, and nothing else closes the card.
    @MainActor
    func testTheUpdatesButtonsAreOnTheScreenInTheLargestText() {
        let app = openFailedUpdate(textSize: Self.largest)
        expectOnTheScreen([Words.done, Words.copyReport], "in the largest text", in: app)
        turn(app, sideways: true)
        expectOnTheScreen([Words.done, Words.copyReport], "in the largest text, held sideways", in: app)
        closeFailedUpdate(app)
    }

    /// What's new after an update, in the largest text size, upright then
    /// sideways: Continue was out of the screen, and the console under it.
    @MainActor
    func testWhatsNewsButtonIsOnTheScreenInTheLargestText() {
        let app = launchGallery(Launch(work: "updated", textSize: Self.largest))
        let title = element(labelled: String(format: Words.whatsNewTitle, "0.3.0"), in: app)
        expect(title.waitForExistence(timeout: Self.firstLaunch), "No What's new over the console after the update", in: app)
        expectOnTheScreen([Words.whatsNewContinue], "in the largest text", in: app)
        turn(app, sideways: true)
        expectOnTheScreen([Words.whatsNewContinue], "in the largest text, held sideways", in: app)
        turn(app, sideways: false)
        tap(app.buttons[Words.whatsNewContinue], "Continue, on What's new", in: app)
        expect(waitForGone(title), "Continue did not close What's new", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once What's new closed", in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: The update that failed

    /// The gallery opened on the card of an update that failed, its report
    /// to copy under it.
    @MainActor
    private func openFailedUpdate(textSize: String? = nil) -> XCUIApplication {
        let app = launchGallery(Launch(work: "update-revoked", textSize: textSize))
        expect(element(beginningWith: Words.certificateRevoked, in: app).waitForExistence(timeout: Self.firstLaunch),
               "No card of the update that failed over the console", in: app)
        return app
    }

    /// Copies its report as the iPhone is held, then closes it upright.
    @MainActor
    private func closeFailedUpdate(_ app: XCUIApplication) {
        tap(app.buttons[Words.copyReport], "Copy the report, on the update's card", in: app)
        expect(app.buttons[Words.reportCopied].waitForExistence(timeout: 10), "The report was not copied", in: app)
        turn(app, sideways: false)
        tap(app.buttons[Words.done], "Done, on the update's card", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the update's card closed", in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: The iPhone and its screen

    @MainActor
    private func turn(_ app: XCUIApplication, sideways: Bool, file: StaticString = #filePath, line: UInt = #line) {
        XCUIDevice.shared.orientation = sideways ? .landscapeLeft : .portrait
        expect(waitUntil(15) { (app.frame.width > app.frame.height) == sideways }, "The console did not turn with the iPhone",
               in: app, file: file, line: line)
    }

    /// Fails unless each of BUTTONS is whole on the screen, over the home bar,
    /// which takes the last 21 points of an iPhone held sideways, 34 upright.
    @MainActor
    private func expectOnTheScreen(_ buttons: [String], _ how: String, in app: XCUIApplication,
                                   file: StaticString = #filePath, line: UInt = #line) {
        for label in buttons {
            let button = app.buttons[label].firstMatch
            expect(waitUntil(10) { button.exists && app.frame.insetBy(dx: 0, dy: 20).contains(button.frame) },
                   "\(label) is not whole on the screen, \(how): "
                       + (button.exists ? "\(button.frame) on \(app.frame)" : "there is no such button"),
                   in: app, file: file, line: line)
        }
    }
}
