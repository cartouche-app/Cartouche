//
//  GuidePushResearch.swift
//  CartoucheGalleryUITests
//
//  Research only, never merged (.github/guide-push-research/README.md): the
//  four pages the guide opens, Cartouche Cloud, the setup, Storage and
//  Import signing certificate, each opened then left three times in a
//  launch of the gallery, for the main thread's watch to say each time it
//  was held and where (gallery-main-thread.txt). A test is a round of the
//  four pages, with one way for the guide to open them (ResearchSwitch):
//  asis, a navigationDestination(isPresented:) for each page, as now;
//  item, one navigationDestination(item:) for the four; path, the pages as
//  values of the stack's path; bare, as now in a guide that does not read
//  the environment's openURL. Nothing here fails a test: summary.py reads
//  what the logs say.
//

import XCTest

final class GuidePushResearch: ConsoleTestCase {
    enum Page: String, CaseIterable {
        case cloud, setup, storage, signing
    }

    /// Times each page is opened in a launch of the gallery.
    private static let pushes = 3

    // In this order, as XCTest runs a class's tests: what a job cut short
    // leaves out is a round, never a way of opening the pages.
    @MainActor func test11AsIs() { research(1, "asis") }
    @MainActor func test12Item() { research(1, "item") }
    @MainActor func test13Path() { research(1, "path") }
    @MainActor func test14Bare() { research(1, "bare") }
    @MainActor func test21AsIs() { research(2, "asis") }
    @MainActor func test22Item() { research(2, "item") }
    @MainActor func test23Path() { research(2, "path") }
    @MainActor func test24Bare() { research(2, "bare") }
    @MainActor func test31AsIs() { research(3, "asis") }
    @MainActor func test32Item() { research(3, "item") }
    @MainActor func test33Path() { research(3, "path") }
    @MainActor func test34Bare() { research(3, "bare") }
    @MainActor func test42Item() { research(4, "item") }
    @MainActor func test43Path() { research(4, "path") }
    @MainActor func test52Item() { research(5, "item") }
    @MainActor func test53Path() { research(5, "path") }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter
    }()

    /// A line of the research's log, in xcodebuild's, which summary.py reads.
    private func note(_ text: String) {
        print("RESEARCH-TEST \(Self.clock.string(from: Date())) \(text)")
    }

    /// The four pages, the guide opening them as WAY says.
    @MainActor
    private func research(_ number: Int, _ way: String) {
        continueAfterFailure = true
        for page in Page.allCases {
            let name = "GuidePushResearch.\(page.rawValue).\(way).\(number)"
            let app = XCUIApplication()
            app.launchArguments = launch(for: page).arguments + ["-GalleryTestName", name, "-ResearchGuide", way]
            note("launch \(name)")
            app.launch()
            if openGuide(for: page, in: app) {
                for push in 1...Self.pushes {
                    guard openPage(page, in: app, as: "\(name).\(push)"), leavePage(page, in: app, as: "\(name).\(push)") else { break }
                }
            } else {
                note("no guide \(name)")
            }
            note("end \(name)")
            app.terminate()
        }
    }

    private func launch(for page: Page) -> Launch {
        switch page {
        // As GuideUITests.testTheMacsStepOpensCartoucheCloudForAPlayerWithNoMac.
        case .cloud: return Launch(owned: [], work: "cloud-service")
        // As GuideUITests.testTheAccountStepWithoutThePairingFileOpensTheSetup.
        case .setup: return Launch(setupDone: false, owned: [])
        // As GuideUITests.testNoThanksSkipsTheMacAndTheGuideImportsAnIPA.
        case .storage: return Launch(owned: [])
        // As OwnCertificateUITests.testSignedOnTheIPhoneTheCertificatePickedFromTheGuideComesBack.
        case .signing: return Launch(setupDone: false, owned: [], signing: "iphone")
        }
    }

    /// The guide, by itself on the first launch before the setup is done,
    /// else from the home's card, with the page's button on screen.
    @MainActor
    private func openGuide(for page: Page, in app: XCUIApplication) -> Bool {
        let guide = app.navigationBars[Words.guide]
        switch page {
        case .setup, .signing:
            guard guide.waitForExistence(timeout: Self.firstLaunch) else { return false }
        case .cloud, .storage:
            guard app.buttons[Words.system].waitForExistence(timeout: Self.firstLaunch),
                  press(element(in: app.buttons, containing: Words.guide), "the guide's card"),
                  guide.waitForExistence(timeout: 60) else { return false }
        }
        switch page {
        case .setup: return press(element(labelled: Words.accountStep, in: app), "the account's step")
        case .storage: return press(app.buttons[Words.noThanks], "No thanks")
        case .cloud, .signing: return true
        }
    }

    @MainActor
    private func openPage(_ page: Page, in app: XCUIApplication, as name: String) -> Bool {
        let button = app.buttons[buttonTitle(of: page)].firstMatch
        guard button.waitForExistence(timeout: 60) else {
            note("no button \(name)")
            return false
        }
        // Noted before the tap, which waits for the main thread.
        let started = Date()
        note("pushed \(name)")
        button.tap()
        let shown = app.navigationBars[barTitle(of: page)].waitForExistence(timeout: 300)
        note("\(shown ? "shown" : "never shown") \(name) after \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
        return shown
    }

    @MainActor
    private func leavePage(_ page: Page, in app: XCUIApplication, as name: String) -> Bool {
        let bar = app.navigationBars[barTitle(of: page)]
        guard press(bar.buttons.element(boundBy: 0), "Back from \(page.rawValue)") else { return false }
        let back = waitForGone(bar, timeout: 300) && app.navigationBars[Words.guide].waitForExistence(timeout: 120)
        note("\(back ? "back" : "never back") \(name)")
        return back
    }

    private func buttonTitle(of page: Page) -> String {
        switch page {
        case .cloud: return Words.noMacCloud
        case .setup: return Words.openSetup
        case .storage: return Words.chooseGamesFolder
        case .signing: return Words.importCertificate
        }
    }

    private func barTitle(of page: Page) -> String {
        switch page {
        case .cloud: return Words.cloud
        case .setup: return Words.setup
        case .storage: return Words.storage
        case .signing: return Words.importCertificate
        }
    }

    /// Taps ELEMENT once it is there, without failing the test.
    @MainActor
    private func press(_ element: XCUIElement, _ what: String) -> Bool {
        let element = element.firstMatch
        guard element.waitForExistence(timeout: 60) else {
            note("no \(what)")
            return false
        }
        element.tap()
        return true
    }
}
