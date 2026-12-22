//
//  GuidePushResearch.swift
//  CartoucheGalleryUITests
//
//  Research only, never merged (.github/guide-push-research/README.md): each
//  page the guide pushes in its sheet, the setup, Cartouche Cloud, Import
//  signing certificate and Storage, pushed then left, three times a launch
//  of the gallery, two launches, with the page's own title display mode and
//  with ResearchSwitch's other (launcher/Sources/ResearchSwitch.swift), and
//  the setup and Cartouche Cloud with the guide's sheet without its Done,
//  for the main thread's watch to say each time it was held and where
//  (gallery-main-thread.txt). Two tests more run with UIKit's layout
//  feedback loop debugging on. Nothing here fails a test: summary.py reads
//  what the logs say.
//

import XCTest

final class GuidePushResearch: ConsoleTestCase {
    enum Page: String {
        case setup, cloud, signing, storage
    }

    /// Pushes of the page in one launch of the gallery.
    private static let pushes = 3
    /// Launches of the gallery in a test.
    private static let launches = 2

    // In this order, as XCTest runs a class's tests: each page as it is,
    // then with the other title display mode, one after the other.
    @MainActor func test01CloudAsIs() { research(.cloud, "asis") }
    @MainActor func test02CloudAutomatic() { research(.cloud, "automatic") }
    @MainActor func test03SetupAsIs() { research(.setup, "asis") }
    @MainActor func test04SetupAutomatic() { research(.setup, "automatic") }
    @MainActor func test05SigningAsIs() { research(.signing, "asis") }
    @MainActor func test06SigningAutomatic() { research(.signing, "automatic") }
    @MainActor func test07StorageAsIs() { research(.storage, "asis") }
    @MainActor func test08StorageInline() { research(.storage, "inline") }
    @MainActor func test09CloudWithoutTheDone() { research(.cloud, "nodone") }
    @MainActor func test10SetupWithoutTheDone() { research(.setup, "nodone") }
    @MainActor func test11CloudLoopDebugging() { research(.cloud, "loops", launches: 1) }
    @MainActor func test12SetupLoopDebugging() { research(.setup, "loops", launches: 1) }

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

    @MainActor
    private func research(_ page: Page, _ mode: String, launches: Int = GuidePushResearch.launches) {
        continueAfterFailure = true
        for launchNumber in 1...launches {
            let name = "GuidePushResearch.\(page.rawValue).\(mode).\(launchNumber)"
            var arguments = launch(for: page).arguments + ["-GalleryTestName", name]
            switch mode {
            case "automatic", "inline": arguments += ["-ResearchTitleMode", mode]
            case "nodone": arguments += ["-ResearchGuideToolbar", "none"]
            case "loops": arguments += ["-UIViewLayoutFeedbackLoopDebuggingThreshold", "100"]
            default: break
            }
            let app = XCUIApplication()
            app.launchArguments = arguments
            note("launch \(name)")
            app.launch()
            guard openGuide(for: page, in: app) else {
                note("no guide \(name)")
                app.terminate()
                continue
            }
            for push in 1...Self.pushes {
                Thread.sleep(forTimeInterval: 2)
                guard pushPage(page, in: app, as: "\(name).\(push)") else { break }
                Thread.sleep(forTimeInterval: 2)
                guard leavePage(page, in: app, as: "\(name).\(push)") else { break }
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
        // As OwnCertificateUITests.testSignedOnTheIPhoneTheCertificatePickedFromTheGuideComesBack.
        case .signing: return Launch(setupDone: false, owned: [], signing: "iphone")
        // As GuideUITests.testNoThanksSkipsTheMacAndTheGuideImportsAnIPA.
        case .storage: return Launch(owned: [])
        }
    }

    /// The guide, by itself on the first launch before the setup is done,
    /// else from the home's card; for Storage, the Mac's step skipped.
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
        if page == .storage {
            guard press(app.buttons[Words.noThanks], "No thanks") else { return false }
        }
        note("guide open")
        return true
    }

    @MainActor
    private func pushPage(_ page: Page, in app: XCUIApplication, as name: String) -> Bool {
        let button: XCUIElement
        switch page {
        case .setup:
            if !app.buttons[Words.openSetup].waitForExistence(timeout: 3) {
                _ = press(element(labelled: Words.accountStep, in: app), "the account's step")
            }
            button = app.buttons[Words.openSetup]
        case .cloud: button = app.buttons[Words.noMacCloud]
        case .signing: button = app.buttons[Words.importCertificate]
        case .storage: button = app.buttons[Words.chooseGamesFolder]
        }
        let target = button.firstMatch
        guard target.waitForExistence(timeout: 60) else {
            note("no button of \(page.rawValue)")
            return false
        }
        // Noted before the tap, which can wait for the main thread.
        let started = Date()
        note("pushed \(name)")
        target.tap()
        let shown = app.navigationBars[title(of: page)].waitForExistence(timeout: 240)
        note("\(shown ? "shown" : "never shown") \(name) after \(String(format: "%.1f", Date().timeIntervalSince(started))) s")
        // The page as each mode shows it, once a test.
        if shown && name.hasSuffix(".1.1") {
            Thread.sleep(forTimeInterval: 1)
            let screen = XCTAttachment(screenshot: app.screenshot())
            screen.name = name
            screen.lifetime = .keepAlways
            add(screen)
        }
        return shown
    }

    @MainActor
    private func leavePage(_ page: Page, in app: XCUIApplication, as name: String) -> Bool {
        let bar = app.navigationBars[title(of: page)]
        guard press(bar.buttons.element(boundBy: 0), "Back from \(page.rawValue)") else { return false }
        let back = waitForGone(bar, timeout: 120) && app.navigationBars[Words.guide].waitForExistence(timeout: 120)
        note("\(back ? "back" : "never back") \(name)")
        return back
    }

    private func title(of page: Page) -> String {
        switch page {
        case .setup: return Words.setup
        case .cloud: return Words.cloud
        case .signing: return Words.importCertificate
        case .storage: return Words.storage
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
