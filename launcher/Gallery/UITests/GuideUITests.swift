//
//  GuideUITests.swift
//  CartoucheGalleryUITests
//
//  The first game's guide, as a player new to Cartouche follows it: it
//  opens by itself on the first launch, before the Apple ID is signed in,
//  on its first step, WireGuard with Cartouche's tunnel, since LocalDevVPN
//  left the App Store, or LocalDevVPN for a player who has it; the
//  account's step sends a player without the pairing file to the setup;
//  once signed in, No thanks skips the Mac's step, and the games folder's
//  step opens the Storage page, or the Files picker, whose IPA closes the
//  guide for the install. A player with IPAs already opens the Files picker
//  from the Mac's step, and one with no Mac goes from there to Cartouche
//  Cloud; linked to it, the guide passes over the games folder and installs
//  the game Cartouche Cloud built. The card at the top of the home says the
//  step left and opens the guide again; its × leaves the guide to the
//  System page. Signed in through WireGuard, whose tunnel has never worked,
//  the first step stays open, and once a game is installed, the home's
//  banner brings the player back to the tunnel's page.
//

import XCTest

/// The words of these tests, as enum Words has the others
/// (ConsoleTestCase.swift): each is the English of the key beside it, or
/// its beginning, which app/tests/test_launcher_ui_tests.py checks.
extension Words {
    static let altStoreHow = "AltStore installed Cartouche, and gives it neither" // altStore.how
    static let askSideStore = "Ask SideStore"                // sideStore.pairing.ask
    static let sideStoreAppleIDHow = "Sign in once, with the Apple ID your SideStore uses" // sideStore.appleID.how
    static let tunnelNever = "Cartouche renews itself through WireGuard’s tunnel" // tunnel.never
}

final class GuideUITests: ConsoleTestCase {
    /// A new install: no game, the setup not done.
    private let newPlayer = Launch(setupDone: false, owned: [])
    /// Signed in, with no game yet.
    private let signedIn = Launch(owned: [])

    /// The guide opens by itself over the console, its first step open;
    /// Done closes it, and the card at the top of the home says that step
    /// and opens the guide again.
    @MainActor
    func testTheGuideOpensByItselfOnTheFirstLaunch() {
        let app = launchGallery(newPlayer)
        expect(guideBar(in: app).waitForExistence(timeout: Self.firstLaunch),
               "The guide did not open by itself on the first launch", in: app)
        expect(app.buttons[Words.getVPN].waitForExistence(timeout: 10), "The guide's first step, WireGuard, is not open",
               in: app)
        expect(app.buttons[Words.addTunnel].exists, "WireGuard's step does not hand Cartouche's tunnel to WireGuard", in: app)
        expect(!element(labelled: Words.localDevVPNStep, in: app).exists,
               "The guide asks for LocalDevVPN, which the App Store no longer has", in: app)
        for step in [Words.accountStep, Words.buildStep, Words.folderStep, Words.playStep] {
            expect(element(labelled: step, in: app).exists, "The guide shows no step \(step)", in: app)
        }
        closeGuide(in: app)

        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 10), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 1, 5, Words.vpnStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        closeGuide(in: app)
        expectMainThreadAnswered(app)
    }

    /// A player who has LocalDevVPN, which left the App Store on December
    /// 9, 2026, goes on with it: the guide's first step connects it, as
    /// before, and says nothing of WireGuard. The setup offers WireGuard
    /// all the same, should LocalDevVPN stop working, as it can no longer
    /// be installed again.
    @MainActor
    func testWithLocalDevVPNTheGuideConnectsIt() {
        var launch = newPlayer
        launch.work = "localdevvpn"
        let app = launchGallery(launch)
        expect(guideBar(in: app).waitForExistence(timeout: Self.firstLaunch),
               "The guide did not open by itself on the first launch", in: app)
        expect(element(labelled: Words.localDevVPNStep, in: app).waitForExistence(timeout: 10),
               "The guide's first step is not LocalDevVPN's", in: app)
        expect(app.buttons[Words.localDevVPNStep].exists, "LocalDevVPN's step does not connect it", in: app)
        expect(!app.buttons[Words.getVPN].exists && !element(labelled: Words.vpnStep, in: app).exists,
               "The guide sends a player who has LocalDevVPN to WireGuard", in: app)
        closeGuide(in: app)

        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        scrollTo(app.buttons[Words.openLocalDevVPN], "Open LocalDevVPN, in the setup", in: app)
        scrollTo(app.buttons[Words.addTunnel], "WireGuard in LocalDevVPN's place, in the setup", in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// Without the pairing file, which the Cartouche Installer alone puts
    /// in place, the account's step says so and opens the setup, which
    /// comes back to the guide.
    @MainActor
    func testTheAccountStepWithoutThePairingFileOpensTheSetup() {
        let app = launchGallery(newPlayer)
        expect(guideBar(in: app).waitForExistence(timeout: Self.firstLaunch),
               "The guide did not open by itself on the first launch", in: app)
        // A later step opens with a tap.
        tap(element(labelled: Words.accountStep, in: app), "the guide's account step", in: app)
        expect(element(beginningWith: Words.noPairingFile, in: app).waitForExistence(timeout: 10),
               "The account's step does not say the pairing file is missing", in: app)
        tap(app.buttons[Words.openSetup], "Open the setup, in the account's step", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Open the setup did not open the setup",
               in: app)
        back(from: Words.setup, in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 10), "Back from the setup did not come back to the guide", in: app)
        closeGuide(in: app)
        expectMainThreadAnswered(app)
    }

    /// The IPA for the player's own SideStore, installed by AltStore, which
    /// has no pairing file on the iPhone and leaves no certificate in the
    /// apps it signs: on 4 December 2026, of the 6 copies AltStore had
    /// installed, 3 had asked a SideStore for the pairing file in vain. The
    /// account's step and the setup send to the Cartouche Installer, and
    /// ask no SideStore.
    @MainActor
    func testInstalledByAltStoreTheAccountStepSendsToTheInstaller() {
        var launch = newPlayer
        launch.work = "altstore"
        launch.signing = "sidestore"
        let app = launchGallery(launch)
        expect(guideBar(in: app).waitForExistence(timeout: Self.firstLaunch),
               "The guide did not open by itself on the first launch", in: app)
        // WireGuard connected (work altstore): the account's step is the
        // step left, open by itself.
        expect(element(beginningWith: Words.altStoreHow, in: app).waitForExistence(timeout: 10),
               "The account's step does not say that AltStore gives no pairing file", in: app)
        expect(app.buttons[Words.getInstaller].exists, "The account's step does not offer the Cartouche Installer", in: app)
        expect(!app.buttons[Words.askSideStore].exists, "The account's step asks a SideStore the player may not have", in: app)
        closeGuide(in: app)

        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        expect(app.buttons[Words.getInstaller].waitForExistence(timeout: 10),
               "The setup does not offer the Cartouche Installer", in: app)
        expect(element(beginningWith: Words.altStoreHow, in: app).exists, "The setup does not say why", in: app)
        expect(!app.buttons[Words.askSideStore].exists, "The setup asks a SideStore the player may not have", in: app)
        expect(!element(beginningWith: Words.sideStoreAppleIDHow, in: app).exists,
               "The setup asks for the Apple ID of a SideStore the player may not have", in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// Signed in, with no game: the card says the Mac's step, the guide has
    /// the steps before it done; No thanks skips it, the games folder's
    /// step opens the Storage page, and its Import an IPA instead the Files
    /// picker, whose IPA closes the guide and goes to the install.
    @MainActor
    func testNoThanksSkipsTheMacAndTheGuideImportsAnIPA() {
        let app = openConsole(signedIn)
        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 15), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 3, 5, Words.buildStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        for done in [Words.vpnStep, Words.accountStep] {
            let label = String(format: Words.stepDone, done)
            expect(element(labelled: label, in: app).exists, "The guide does not say \(label)", in: app)
        }
        tap(app.buttons[Words.noThanks], "No thanks, in the Mac's step", in: app)
        let skipped = String(format: Words.stepSkipped, Words.buildStep)
        expect(element(labelled: skipped, in: app).waitForExistence(timeout: 10), "No thanks did not skip the Mac's step",
               in: app)

        // The games folder's step: the Storage page, and back.
        tap(app.buttons[Words.chooseGamesFolder], "Choose the games folder, in the guide", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15),
               "Choose the games folder did not open the Storage page", in: app)
        back(from: Words.storage, in: app)

        // An IPA instead: the picker over the guide, which closes for the
        // install.
        tap(app.buttons[Words.importInstead], "Import an IPA instead, in the guide", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show over the guide", in: app)
        picker.pick(GalleryWords.ipa)
        expect(picker.waitForItToGo(), "The Files picker stayed once the IPA was picked", in: app)
        expectInstall(of: GalleryWords.ipa, in: app)
        expect(!guideBar(in: app).exists, "The guide stayed over the install", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the install", in: app)
        expectMainThreadAnswered(app)
    }

    /// A player with no Mac: the Mac's step opens the page of Cartouche
    /// Cloud, which builds their game for them, and comes back to the guide.
    @MainActor
    func testTheMacsStepOpensCartoucheCloudForAPlayerWithNoMac() {
        var launch = signedIn
        launch.work = "cloud-service"
        let app = openConsole(launch)
        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 15), "No guide's card on the home", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        tap(app.buttons[Words.noMacCloud], "No Mac: Cartouche Cloud, in the Mac's step", in: app)
        expect(app.navigationBars[Words.cloud].waitForExistence(timeout: 15),
               "No Mac: Cartouche Cloud did not open the page of Cartouche Cloud", in: app)
        back(from: Words.cloud, in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 10), "Back from Cartouche Cloud did not come back to the guide",
               in: app)
        closeGuide(in: app)
        expectMainThreadAnswered(app)
    }

    /// A player whose games are IPAs already: the Mac's step opens the
    /// Files picker, whose IPA closes the guide and goes to the install.
    @MainActor
    func testTheMacsStepImportsTheIPAsAPlayerHasAlready() {
        let app = openConsole(signedIn)
        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 15), "No guide's card on the home", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        tap(app.buttons[Words.haveIPAs], "I have my own IPAs already, in the Mac's step", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show over the guide", in: app)
        picker.pick(GalleryWords.ipa)
        expect(picker.waitForItToGo(), "The Files picker stayed once the IPA was picked", in: app)
        expectInstall(of: GalleryWords.ipa, in: app)
        expect(!guideBar(in: app).exists, "The guide stayed over the install", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the install", in: app)
        expectMainThreadAnswered(app)
    }

    /// Linked to Cartouche Cloud, which built a game: the Mac's step is
    /// done, the games folder's passed over, and the last step installs the
    /// game built, closing the guide for the install.
    @MainActor
    func testLinkedToCartoucheCloudTheGuideInstallsTheGameItBuilt() {
        var launch = signedIn
        launch.work = "cloud-games"
        let app = openConsole(launch)
        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 15), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 5, 5, Words.playStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        let built = String(format: Words.stepDone, Words.buildStep)
        expect(element(labelled: built, in: app).exists, "The guide does not say \(built)", in: app)
        let skipped = String(format: Words.stepSkipped, Words.folderStep)
        expect(element(labelled: skipped, in: app).exists, "The guide does not say \(skipped)", in: app)
        let install = app.buttons[String(format: Words.installGame, Games.other)]
        expect(install.waitForExistence(timeout: 10), "The guide offers no install of the game Cartouche Cloud built",
               in: app)
        tap(install, "Install, in the guide's last step", in: app)
        expect(waitForGone(guideBar(in: app)), "The guide stayed over the install", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back for the install", in: app)
        expectMainThreadAnswered(app)
    }

    /// The card's × takes the guide off the home, for good; the System page
    /// opens it then, over the console.
    @MainActor
    func testTheGuideTakenOffTheHomeOpensFromTheSystemPage() {
        let app = openConsole(signedIn)
        tap(app.buttons[Words.guideHide], "the × of the guide's card", in: app)
        expect(waitForGone(guideCard(in: app)), "The guide's card stayed on the home", in: app)
        tap(app.buttons[Words.system], "System in the dock", in: app)
        tap(element(in: app.buttons, beginningWith: Words.guide), "the guide, on the System page", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The System page did not open the guide", in: app)
        closeGuide(in: app)
        expect(!guideCard(in: app).exists, "The guide's card came back on the home", in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: WireGuard's tunnel, until it has worked

    /// Signed in through WireGuard, its tunnel never up on this copy, as the
    /// Cartouche Installer registered the iPhone: Cartouche could not renew
    /// itself, as the new copies of December 10 to 19, 2026 found out a week
    /// later. The guide's first step stays open, and says why (decision
    /// 239).
    @MainActor
    func testATunnelThatNeverWorkedKeepsTheFirstStepOpen() {
        var launch = signedIn
        launch.work = "tunnel-never"
        let app = openConsole(launch)
        let card = guideCard(in: app)
        expect(card.waitForExistence(timeout: 15), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 1, 5, Words.vpnStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)
        tap(card, "the guide's card", in: app)
        expect(guideBar(in: app).waitForExistence(timeout: 15), "The guide's card did not open the guide", in: app)
        expect(element(beginningWith: Words.tunnelNever, in: app).waitForExistence(timeout: 10),
               "WireGuard's step does not say that its tunnel has never worked", in: app)
        expect(app.buttons[Words.addTunnel].exists, "WireGuard's step does not hand Cartouche's tunnel to WireGuard", in: app)
        let account = String(format: Words.stepDone, Words.accountStep)
        expect(element(labelled: account, in: app).exists, "The guide does not say \(account)", in: app)
        closeGuide(in: app)
        expectMainThreadAnswered(app)
    }

    /// The same player once a game is installed: the home's banner brings
    /// them back to the tunnel, before Renew every night, and opens the
    /// tunnel's page, rather than the setup (decision 239).
    @MainActor
    func testATunnelThatNeverWorkedBringsThePlayerBackToIt() {
        var launch = Launch()
        launch.work = "tunnel-never"
        let app = openConsole(launch)
        let banner = element(in: app.buttons, beginningWith: Words.vpnStep)
        expect(banner.waitForExistence(timeout: 15), "The home does not bring the player back to WireGuard's tunnel", in: app)
        expect(!element(in: app.buttons, beginningWith: Words.renewEveryNight).exists,
               "The home says Renew every night before the tunnel", in: app)
        tap(banner, "Set up WireGuard, on the home", in: app)
        expect(app.buttons[Words.addTunnel].waitForExistence(timeout: 15),
               "The banner did not open the tunnel's page, with Cartouche's tunnel to add", in: app)
        expect(app.buttons[Words.getVPN].exists, "The tunnel's page does not offer WireGuard", in: app)
        expect(!app.navigationBars[Words.setup].exists, "The banner opened the setup, not the tunnel's page", in: app)
        tap(app.buttons[Words.done], "Done of the tunnel's page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: The guide

    /// The guide's navigation bar, over the console.
    @MainActor
    private func guideBar(in app: XCUIApplication) -> XCUIElement {
        app.navigationBars[Words.guide]
    }

    /// The card at the top of the home, whose label may begin with its
    /// flag's.
    @MainActor
    private func guideCard(in app: XCUIApplication) -> XCUIElement {
        element(in: app.buttons, containing: Words.guide)
    }

    /// Done of the guide: the console, with nothing over it.
    @MainActor
    private func closeGuide(in app: XCUIApplication) {
        let bar = guideBar(in: app)
        tap(bar.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(bar), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
    }
}
