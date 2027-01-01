//
//  CloudUITests.swift
//  CartoucheGalleryUITests
//
//  The link of a Cartouche Cloud account's page, opened while this iPhone
//  is linked to an account (docs/decisions/237.md): System comes up on
//  Cartouche Cloud and asks before it links the iPhone to the other
//  account; Keep the current account leaves it linked as it was, and asks
//  no more; Link to the other account links it. The gallery opens the link
//  as LiveContainer hands it to Cartouche (GalleryCloud, cloud-replacing),
//  and never asks the platform.
//
//  And what the player reads while no Mac builds their game
//  (docs/decisions/274.md): System says that it is in the queue, and the
//  page of Cartouche Cloud why, and until when it may wait.
//

import XCTest

extension Words {
    static let cloudReplaceQuestion = "Link this iPhone to another account?" // cloud.replace.question
    static let cloudReplaceConfirm = "Link to the other account"  // cloud.replace.confirm
    static let cloudReplaceKeep = "Keep the current account"      // cloud.replace.keep
    static let cloudReplaceLinking = "Linking this iPhone to the other account" // cloud.replace.linking
    static let cloudCredits = "Credits"                           // cloud.credits
    static let cloudQueued = "In the queue"                       // cloud.game.state.queued
    static let cloudLate = "No Mac is available to build for now" // cloud.idle.late
    static let cloudWaits = "It waits for a Mac until"            // cloud.game.waits
}

final class CloudUITests: ConsoleTestCase {
    /// The link of another account's page asks first, over the page of
    /// Cartouche Cloud; kept, the account stays as it was, and the page
    /// opened again does not ask again.
    @MainActor
    func testTheLinkOfAnotherAccountsPageAsksBeforeItChangesTheAccount() {
        let app = launchGallery(Launch(work: "cloud-replacing"))
        let question = app.alerts[Words.cloudReplaceQuestion]
        expect(question.waitForExistence(timeout: Self.firstLaunch),
               "The link of another account's page did not ask before it changed the account this iPhone is linked to",
               in: app)
        expect(question.buttons[Words.cloudReplaceConfirm].exists && question.buttons[Words.cloudReplaceKeep].exists,
               "The question does not offer both answers: \(question.debugDescription)", in: app)
        tap(question.buttons[Words.cloudReplaceKeep], Words.cloudReplaceKeep, in: app)
        expect(waitForGone(question), "The question stayed once the player kept the account", in: app)

        // Over the page of Cartouche Cloud, which an alert hides from the
        // accessibility tree while it shows; linked as it was: its
        // account's credits, nothing linking.
        expect(app.navigationBars[Words.cloud].waitForExistence(timeout: 10),
               "The question was not over the page of Cartouche Cloud", in: app)
        expect(element(beginningWith: Words.cloudCredits, in: app).waitForExistence(timeout: 10),
               "The page no longer shows the account this iPhone is linked to", in: app)
        expect(!linking(in: app).waitForExistence(timeout: 2),
               "\(Words.cloudReplaceKeep) linked this iPhone to the other account all the same", in: app)

        // Answered once: opened again, the page asks no more.
        back(from: Words.cloud, in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 10),
               "Back from Cartouche Cloud did not come back to System", in: app)
        let row = element(in: app.collectionViews.buttons, beginningWith: Words.cloud)
        scrollTo(row, "Cartouche Cloud in System", in: app)
        tap(row, "Cartouche Cloud in System", in: app)
        expect(app.navigationBars[Words.cloud].waitForExistence(timeout: 15),
               "Cartouche Cloud in System did not open its page", in: app)
        expect(!question.waitForExistence(timeout: 3), "The page asked again once the player had answered", in: app)
        closeSystem(from: Words.cloud, in: app)
        expectMainThreadAnswered(app)
    }

    /// Said yes to, the link of another account's page links this iPhone
    /// to that account, which the page says while it does.
    @MainActor
    func testTheLinkOfAnotherAccountsPageSaidYesToLinksTheIPhoneToThatAccount() {
        let app = launchGallery(Launch(work: "cloud-replacing"))
        let question = app.alerts[Words.cloudReplaceQuestion]
        expect(question.waitForExistence(timeout: Self.firstLaunch),
               "The link of another account's page did not ask before it changed the account this iPhone is linked to",
               in: app)
        tap(question.buttons[Words.cloudReplaceConfirm], Words.cloudReplaceConfirm, in: app)
        expect(waitForGone(question), "The question stayed once the player said yes", in: app)
        expect(app.navigationBars[Words.cloud].waitForExistence(timeout: 10),
               "The question was not over the page of Cartouche Cloud", in: app)
        expect(linking(in: app).waitForExistence(timeout: 10),
               "\(Words.cloudReplaceConfirm) did not link this iPhone to the other account", in: app)
        closeSystem(from: Words.cloud, in: app)
        expectMainThreadAnswered(app)
    }

    /// While no Mac builds the account's game, System says that it is in
    /// the queue, not that it is being built, and the page of Cartouche
    /// Cloud says why, and until when the game may wait for a Mac.
    @MainActor
    func testWhileNoMacBuildsThePageSaysSoAndUntilWhenTheGameMayWait() {
        let app = openConsole(Launch(work: "cloud-late"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "System did not open", in: app)
        let row = element(in: app.collectionViews.buttons, beginningWith: Words.cloud)
        scrollTo(row, "Cartouche Cloud in System", in: app)
        let said = [row.label, (row.value as? String) ?? ""].joined(separator: " ")
        expect(said.contains(Words.cloudQueued), "System says of a game that no Mac builds: \(said)", in: app)
        tap(row, "Cartouche Cloud in System", in: app)
        expect(app.navigationBars[Words.cloud].waitForExistence(timeout: 15),
               "Cartouche Cloud in System did not open its page", in: app)
        expect(element(beginningWith: Words.cloudLate, in: app).waitForExistence(timeout: 10),
               "The page does not say that no Mac builds", in: app)
        expect(element(beginningWith: Words.cloudWaits, in: app).waitForExistence(timeout: 10),
               "The game in the queue does not say until when it may wait", in: app)
        closeSystem(from: Words.cloud, in: app)
        expectMainThreadAnswered(app)
    }

    /// What the page says while it links this iPhone to the other account,
    /// beside its spinner.
    @MainActor
    private func linking(in app: XCUIApplication) -> XCUIElement {
        element(in: app.descendants(matching: .any), containing: Words.cloudReplaceLinking)
    }

    /// Back from the page titled TITLE, then Done of System: the console.
    @MainActor
    private func closeSystem(from title: String, in app: XCUIApplication, file: StaticString = #filePath,
                             line: UInt = #line) {
        back(from: title, in: app, file: file, line: line)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 10), "Back from \(title) did not come back to System",
               in: app, file: file, line: line)
        tap(app.buttons[Words.done].firstMatch, "Done of the System page", in: app, file: file, line: line)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app, file: file, line: line)
    }
}
