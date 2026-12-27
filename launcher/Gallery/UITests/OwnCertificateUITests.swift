//
//  OwnCertificateUITests.swift
//  CartoucheGalleryUITests
//
//  Cartouche signed with the player's own certificate
//  (docs/imported-signing.md). Signed on the iPhone by a signing app: the
//  guide's first step is the certificate, whose import asks for the
//  certificate and its password, never a profile; the setup says what the
//  signature lacks; a new version is one to download, never to install from
//  Cartouche. Signed by the Cartouche Installer: a new version is one to
//  install from the Installer. The IPA for an Apple ID, signed by a signing
//  app without its app group, which cannot sign in: the guide and the setup
//  lead with the Cartouche Installer, on a computer (decision 241), then
//  offer the IPA for the player's own certificate in the place of the
//  Apple ID, step by step. Signed by a signing app, the first step says
//  what to do without a .p12: the Cartouche Installer (decision 183).
//  Installed without its profile, the IPA for the player's own certificate
//  takes no certificate: its first step says to sign it again with its
//  profile, and no import is offered; a certificate refused says why, and
//  where the right file is (decision 236).
//

import XCTest

/// The words of these tests, as enum Words has the others
/// (ConsoleTestCase.swift): each is the English of the key beside it, or
/// its beginning, which app/tests/test_launcher_ui_tests.py checks.
extension Words {
    static let importCertificate = "Import signing certificate" // signing.title
    static let certificateStep = "Import your certificate"  // guide.certificate.title
    static let howOnIPhone = "Choose the certificate (.p12) your signing app signed Cartouche with" // signing.howOnIPhone
    static let chooseCertificate = "Choose the certificate (.p12)" // signing.chooseCertificate
    static let chooseProfile = "Choose its profile (.mobileprovision)" // signing.chooseProfile
    static let certificatePassword = "Certificate password" // signing.password
    static let useCertificate = "Use this certificate"      // signing.use
    static let signature = "Your signature"                 // signature.check.title
    static let memoryLeftOut = "Your signing app left out Increased Memory Limit" // signature.memory.leftOut
    static let keychainsLeftOut = "Your signing app did not sign in the games’ keychain groups" // signature.keychains.leftOut
    static let download = "Download"                        // updates.download
    static let offerOnIPhone = "You have version %@. Download the new one" // updates.offer.onIPhone
    static let offerOnComputer = "You have version %@. Install the new one from the Cartouche Installer" // updates.offer.onComputer
    static let installerStep = "Use the Cartouche Installer" // signing.elsewhere.installer.title
    static let setupInstallerFirst = "One step: the Cartouche Installer, on a computer." // setup.intro.installerFirst
    static let signedElsewhere = "A signing app signed the IPA of Cartouche made for an Apple ID" // signing.elsewhere
    static let signedElsewhereSideStore = "The IPA of Cartouche made for SideStore was installed without the app group" // signing.elsewhere.sideStore
    static let otherIPA = "Your signing app signed the IPA of Cartouche made for an Apple ID" // start.otherIPA
    static let otherIPAInstaller = "Your signing app signed the IPA of Cartouche made for an Apple ID, which cannot sign in here. Install Cartouche with the Cartouche Installer instead" // start.otherIPA.installer
    static let otherIPASideStoreInstaller = "The IPA of Cartouche made for SideStore was installed without the app group its sign-in needs. Install Cartouche with the Cartouche Installer instead" // start.otherIPA.sideStore.installer
    static let noComputer = "Without a computer, with your signing app and your certificate:" // start.otherIPA.noComputer
    static let signOwnCertificateIPA = "Sign it in your signing app, then install it over this one." // start.otherIPA.sign
    static let noP12 = "I have no .p12 file"               // start.noP12
    static let noP12How = "The .p12 is your certificate’s file" // start.noP12.how
    static let getInstaller = "Get the Cartouche Installer" // start.getInstaller
    static let memoryStep = "Increased Memory Limit" // sideStore.memory.title
    static let downloadVersion = "Download Cartouche %@"    // system.updates.download
    static let profileFile = "This file is a profile (.mobileprovision), not the certificate" // signing.profileFile
    static let wrongPasswordOnIPhone = "This password does not open this certificate. Type the one that came with the .p12, which your signing app asked for too" // signing.wrongPasswordOnIPhone
    static let ownProfileUnreadable = "Cartouche cannot read the profile your signing app signed it with" // signing.ownProfileUnreadable
    static let certificateChosen = "Choose another certificate (.p12)" // signing.certificateChosen
    static let passwordNeeded = "This certificate has a password" // signing.passwordNeeded
    static let besideTheProfile = "The .p12 usually came with this profile" // signing.hint.besideTheProfile
    static let whereThePassword = "The password came with the .p12" // signing.hint.whereThePassword
    static let signAgainWithProfile = "If your signing app has a setting that removes the profile from the app" // signing.hint.signAgainWithProfile
    static let noOwnProfileStep = "Sign Cartouche again with its profile" // signing.noOwnProfile.title
    static let noOwnProfile = "Your signing app installed Cartouche without its profile (.mobileprovision)" // start.noOwnProfile
    static let signWithProfile = "Sign it in your signing app with your .p12 and its profile" // start.noOwnProfile.sign
}

/// The words of the setup, and of the pause of a game in Cartouche's place
/// (GameUITests), in French, for the tests of how they fit: each is the
/// French of the key beside it, which the same test checks.
enum FrenchWords {
    static let installerStep = "Passez par l’Installeur Cartouche" // signing.elsewhere.installer.title
    static let getInstaller = "Obtenir l’Installeur Cartouche" // start.getInstaller
    static let noP12 = "Je n’ai pas de fichier .p12"       // start.noP12
    static let resume = "Reprendre"                        // action.resume
    static let backToCartouche = "Revenir à Cartouche"     // running.back
}

/// The certificate the tests pick in the Files picker, in the gallery's
/// Documents and in On My iPhone (GalleryTest.certificateName, uitests.sh).
extension GalleryWords {
    static let certificate = "Test Certificate.p12"
}

final class OwnCertificateUITests: ConsoleTestCase {
    /// The guide opens by itself with the certificate's step open, in the
    /// place of LocalDevVPN's and the Apple ID's; its import asks for the
    /// certificate and its password alone; the card on the home says that
    /// step, the first of four.
    @MainActor
    func testSignedOnTheIPhoneTheGuideAsksForTheCertificateAlone() {
        let app = launchGallery(Launch(setupDone: false, owned: [], signing: "iphone"))
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: Self.firstLaunch), "The guide did not open by itself on the first launch", in: app)
        expect(app.buttons[Words.importCertificate].waitForExistence(timeout: 10),
               "The guide's first step, the certificate, is not open", in: app)
        expect(element(beginningWith: Words.howOnIPhone, in: app).exists,
               "The certificate's step does not ask for the certificate the signing app used", in: app)
        for step in [Words.certificateStep, Words.buildStep, Words.folderStep, Words.playStep] {
            expect(element(labelled: step, in: app).exists, "The guide shows no step \(step)", in: app)
        }
        for step in [Words.vpnStep, Words.accountStep] {
            expect(!element(labelled: step, in: app).exists, "The guide shows \(step), which only an Apple ID needs", in: app)
        }

        // Without a .p12, the step says what one is and offers the
        // Cartouche Installer in its place (decision 183).
        expectNoP12OpensTheInstallersOffer("in the guide", in: app)

        tap(app.buttons[Words.importCertificate], "Import signing certificate, in the guide", in: app)
        expect(app.navigationBars[Words.importCertificate].waitForExistence(timeout: 15),
               "Import signing certificate did not open", in: app)
        expect(app.buttons[Words.chooseCertificate].exists, "No button to choose the certificate", in: app)
        expect(!app.buttons[Words.chooseProfile].exists, "Signed on the iPhone, Cartouche asks for a profile", in: app)
        expect(app.secureTextFields[Words.certificatePassword].exists, "No field for the certificate's password", in: app)
        expect(!app.buttons[Words.useCertificate].isEnabled, "Use this certificate works without a certificate", in: app)
        back(from: Words.importCertificate, in: app)
        expect(guide.waitForExistence(timeout: 10), "Back from the import did not come back to the guide", in: app)

        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(guide), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        let card = element(in: app.buttons, containing: Words.guide)
        expect(card.waitForExistence(timeout: 10), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 1, 4, Words.certificateStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)
        expectMainThreadAnswered(app)
    }

    /// The setup, from the System page, has the certificate's step without
    /// the Apple ID's, and says what the signature lacks: Increased Memory
    /// Limit, which the signing app left out, and the games' keychain
    /// groups.
    @MainActor
    func testSignedOnTheIPhoneTheSetupSaysWhatTheSignatureLacks() {
        let app = openConsole(Launch(setupDone: false, work: "iml-left-out", signing: "iphone"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        expect(app.buttons[Words.importCertificate].waitForExistence(timeout: 10), "The setup has no import of the certificate",
               in: app)
        expect(!app.buttons[Words.signIn].exists, "Signed with the player's own certificate, the setup asks for an Apple ID", in: app)
        expect(app.buttons[Words.noP12].exists, "The setup's certificate step does not say what to do without a .p12", in: app)
        for words in [Words.signature, Words.memoryLeftOut, Words.keychainsLeftOut] {
            let shown = element(beginningWith: words, in: app)
            _ = shown.waitForExistence(timeout: 5)
            scrollTo(shown, "\(words) in the setup", in: app)
        }
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// The certificate picked in the Files picker, from Import signing
    /// certificate in the guide, comes back to the import: its button now
    /// offers another one, and Use this certificate works. Up to 0.16.2,
    /// the import showed SwiftUI's file importer, in which a .p12 tapped on
    /// an iPhone of iOS 27.3 never came back (issue #353).
    @MainActor
    func testSignedOnTheIPhoneTheCertificatePickedFromTheGuideComesBack() {
        let app = launchGallery(Launch(setupDone: false, owned: [], signing: "iphone"))
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: Self.firstLaunch), "The guide did not open by itself on the first launch", in: app)
        tap(app.buttons[Words.importCertificate], "Import signing certificate, in the guide", in: app)
        pickCertificate(from: "the guide", in: app)
        back(from: Words.importCertificate, in: app)
        expect(guide.waitForExistence(timeout: 10), "Back from the import did not come back to the guide", in: app)
        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(guide), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        expectMainThreadAnswered(app)
    }

    /// The same from the setup, from the System page: the setup has a Files
    /// picker of its own, for the pairing file, which an Apple ID needs.
    @MainActor
    func testSignedOnTheIPhoneTheCertificatePickedFromTheSetupComesBack() {
        let app = openConsole(Launch(setupDone: false, signing: "iphone"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        tap(app.buttons[Words.importCertificate], "Import signing certificate, in the setup", in: app)
        pickCertificate(from: "the setup", in: app)
        back(from: Words.importCertificate, in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// On Import signing certificate, opened from PLACE: Choose the
    /// certificate shows the Files picker, which goes once the .p12 is
    /// picked, and the import has it.
    @MainActor
    private func pickCertificate(from place: String, in app: XCUIApplication) {
        expect(app.navigationBars[Words.importCertificate].waitForExistence(timeout: 15),
               "Import signing certificate did not open from \(place)", in: app)
        expect(!app.buttons[Words.useCertificate].isEnabled, "Use this certificate works before a certificate is chosen", in: app)
        tap(app.buttons[Words.chooseCertificate], "\(Words.chooseCertificate), from \(place)", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "The Files picker did not show within a minute of \(Words.chooseCertificate), from \(place)",
               in: app)
        picker.pick(GalleryWords.certificate)
        expect(picker.waitForItToGo(), "The Files picker stayed once the certificate was picked, from \(place)", in: app)
        expect(app.buttons[Words.certificateChosen].waitForExistence(timeout: 15),
               "The certificate picked did not come back to the import, from \(place)", in: app)
        expect(app.buttons[Words.useCertificate].isEnabled,
               "Use this certificate does not work once the certificate is chosen, from \(place)", in: app)
    }

    /// A certificate the setup refused says why, in words of its own, on the
    /// guide's step, and under it where the right file is: a profile chosen
    /// in the certificate's place, the .p12 beside it; a password that does
    /// not open the .p12, or none typed, where the password is; a Cartouche
    /// whose profile the import does not find, which no file chosen here
    /// makes up for, the setting of signing apps that leaves it out. Up to
    /// 0.13.1, the first two said "This certificate does not open. Check
    /// its password, and that the .p12 holds its private key", and the
    /// third that the profile, which the player does not choose, was
    /// invalid; up to 0.23.0, none said where the right file was (decision
    /// 236).
    @MainActor
    func testSignedOnTheIPhoneACertificateRefusedSaysWhyAndWhereTheRightFileIs() {
        for (work, words, hint) in [("signing-profile-file", Words.profileFile, Words.besideTheProfile),
                                    ("signing-wrong-password", Words.wrongPasswordOnIPhone, Words.whereThePassword),
                                    ("signing-password-needed", Words.passwordNeeded, Words.whereThePassword),
                                    ("signing-no-own-profile", Words.ownProfileUnreadable, Words.signAgainWithProfile)] {
            let app = launchGallery(Launch(setupDone: false, owned: [], work: work, signing: "iphone"))
            expect(app.navigationBars[Words.guide].waitForExistence(timeout: Self.firstLaunch),
                   "The guide did not open by itself (\(work))", in: app)
            expect(element(beginningWith: words, in: app).waitForExistence(timeout: 15),
                   "The guide's certificate step does not say \(words) (\(work))", in: app)
            expect(element(beginningWith: hint, in: app).exists,
                   "The guide's certificate step does not say where the right file is, \(hint) (\(work))", in: app)
            expectMainThreadAnswered(app)
        }
    }

    /// The IPA for the player's own certificate, installed without its
    /// profile: the import refused every certificate for want of it, and 10
    /// copies tried 127 times up to 0.23.0, one alone getting through once
    /// signed again (decision 236). The guide opens by itself on a step that
    /// says to sign Cartouche again with its profile, with the IPA of this
    /// version to download, and offers no import; the home's card says that
    /// step; the setup, from the System page, says the same and offers no
    /// import either.
    @MainActor
    func testSignedOnTheIPhoneWithoutItsProfileCartoucheSaysToSignItAgain() {
        let app = launchGallery(Launch(setupDone: false, owned: [], work: "no-own-profile", signing: "iphone"))
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: Self.firstLaunch), "The guide did not open by itself on the first launch", in: app)
        // The gallery's version is 0.3.0 (project.yml).
        let download = String(format: Words.downloadVersion, "0.3.0")
        expect(app.buttons[download].waitForExistence(timeout: 10),
               "The guide's first step does not offer the IPA for the player's own certificate, to sign again", in: app)
        expect(element(beginningWith: Words.noOwnProfile, in: app).exists,
               "The guide's first step does not say that Cartouche was installed without its profile", in: app)
        expect(element(beginningWith: Words.signWithProfile, in: app).exists,
               "The guide's first step does not say to sign Cartouche with its profile", in: app)
        expect(!app.buttons[Words.importCertificate].exists, "The guide offers an import that cannot work", in: app)
        expectNoP12OpensTheInstallersOffer("in the guide", in: app)
        for step in [Words.noOwnProfileStep, Words.buildStep, Words.folderStep, Words.playStep] {
            expect(element(labelled: step, in: app).exists, "The guide shows no step \(step)", in: app)
        }
        for step in [Words.vpnStep, Words.accountStep, Words.certificateStep] {
            expect(!element(labelled: step, in: app).exists, "The guide shows \(step), which this copy cannot take", in: app)
        }

        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(guide), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        let card = element(in: app.buttons, containing: Words.guide)
        expect(card.waitForExistence(timeout: 10), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 1, 4, Words.noOwnProfileStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)

        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        expect(app.buttons[download].waitForExistence(timeout: 10),
               "The setup does not offer the IPA for the player's own certificate, to sign again", in: app)
        expect(element(labelled: Words.noOwnProfileStep, in: app).exists, "The setup's step does not say to sign Cartouche again",
               in: app)
        expect(!app.buttons[Words.importCertificate].exists, "The setup offers an import that cannot work", in: app)
        expect(!app.buttons[Words.signIn].exists, "The setup asks for an Apple ID this copy cannot sign in with", in: app)
        expect(app.buttons[Words.noP12].exists, "The setup does not say what to do without a .p12", in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// A newer Cartouche on offer, signed on the iPhone: its IPA to
    /// download, which the signing app signs, or Later, which puts it off.
    @MainActor
    func testSignedOnTheIPhoneANewVersionIsOneToDownload() {
        let app = launchGallery(Launch(work: "update", signing: "iphone"))
        // The gallery's version is 0.3.0 (project.yml), the one on offer
        // 0.4.0 (GalleryApp.swift).
        let offer = element(labelled: String(format: Words.updateOffer, "0.4.0"), in: app)
        expect(offer.waitForExistence(timeout: Self.firstLaunch), "No update on offer over the console", in: app)
        expect(element(beginningWith: String(format: Words.offerOnIPhone, "0.3.0"), in: app).exists,
               "The update on offer does not say to download it and sign it", in: app)
        expect(app.buttons[Words.download].exists, "The update on offer has no Download", in: app)
        tap(app.buttons[Words.later], "Later, on the update on offer", in: app)
        expect(waitForGone(offer), "Later did not put the update off", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the update was put off", in: app)
        expectMainThreadAnswered(app)
    }

    /// The IPA for an Apple ID that a signing app signed without its app
    /// group, which cannot sign in: the guide opens by itself on the step
    /// that leads with the Cartouche Installer, on a computer, then offers,
    /// without one, the IPA for the player's own certificate, of this
    /// version, in the place of WireGuard's and the Apple ID's (decision
    /// 241); the home's card says that step; the setup, from the System
    /// page, offers the same, and asks for neither an Apple ID nor a
    /// certificate.
    @MainActor
    func testSignedElsewhereTheGuideAndTheSetupLeadWithTheInstaller() {
        let app = launchGallery(Launch(setupDone: false, owned: [], work: "signed-elsewhere"))
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: Self.firstLaunch), "The guide did not open by itself on the first launch", in: app)
        expect(app.buttons[Words.getInstaller].waitForExistence(timeout: 10),
               "The guide's first step does not lead with the Cartouche Installer", in: app)
        expect(element(beginningWith: Words.otherIPAInstaller, in: app).exists,
               "The guide's first step does not say why the Apple ID cannot sign in, and that the Installer comes first", in: app)
        // The gallery's version is 0.3.0 (project.yml).
        let download = String(format: Words.downloadVersion, "0.3.0")
        expect(app.buttons[download].exists,
               "The guide's first step does not offer the IPA for the player's own certificate, without a computer", in: app)
        expect(element(beginningWith: Words.noComputer, in: app).exists,
               "The guide's first step does not say the IPA for the player's own certificate is for a player without a computer", in: app)
        expect(element(beginningWith: Words.signOwnCertificateIPA, in: app).exists,
               "The guide's first step does not say what to do with the IPA for the player's own certificate", in: app)
        expectNoP12SaysWhatItIs("in the guide", in: app)
        for step in [Words.installerStep, Words.buildStep, Words.folderStep, Words.playStep] {
            expect(element(labelled: step, in: app).exists, "The guide shows no step \(step)", in: app)
        }
        for step in [Words.vpnStep, Words.accountStep, Words.certificateStep] {
            expect(!element(labelled: step, in: app).exists, "The guide shows \(step), which this IPA cannot take", in: app)
        }

        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(guide), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        let card = element(in: app.buttons, containing: Words.guide)
        expect(card.waitForExistence(timeout: 10), "No guide's card on the home", in: app)
        let step = String(format: Words.guideCard, 1, 4, Words.installerStep)
        expect(card.label.contains(step), "The guide's card does not say \(step): \(card.label)", in: app)

        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        expect(app.buttons[Words.getInstaller].waitForExistence(timeout: 10),
               "The setup does not lead with the Cartouche Installer", in: app)
        expect(element(labelled: Words.setupInstallerFirst, in: app).exists,
               "The line under the setup's title does not say its step is the Cartouche Installer", in: app)
        expect(app.buttons[download].exists, "The setup does not offer the IPA for the player's own certificate", in: app)
        expect(!app.buttons[Words.signIn].exists, "The setup asks for an Apple ID this IPA cannot sign in with", in: app)
        expect(!app.buttons[Words.importCertificate].exists, "The setup asks for a certificate this IPA cannot use", in: app)
        expect(app.buttons[Words.noP12].exists, "The setup does not say what to do without a .p12", in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// In French, the title and the first button of the setup's step take
    /// two lines each on this iPhone, where the English ones take one. The
    /// step shows both whole, and ends at its padding, under its last
    /// button: the first was cut short on one line, and the height of its
    /// second line left blank at the step's end.
    @MainActor
    func testInFrenchTheSetupCutsNoButtonShort() {
        var launch = Launch(setupDone: false, owned: [], work: "signed-elsewhere")
        launch.screen = "setup"
        launch.language = "fr"
        let app = launchGallery(launch)
        let last = app.buttons[FrenchWords.noP12]
        expect(last.waitForExistence(timeout: Self.firstLaunch), "The setup did not come up in French", in: app)
        expect(app.buttons[FrenchWords.getInstaller].exists, "The setup does not lead with the Cartouche Installer", in: app)
        // The step, which goes by its title, is the taller of the two.
        let named = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", FrenchWords.installerStep))
        let step = named.allElementsBoundByIndex.map(\.frame).max { $0.height < $1.height } ?? .zero
        let under = step.maxY - last.frame.maxY
        print("== \(name): \(under) points under the last button of the setup's step")
        expect(under >= 0 && under < 24, "\(under) points under the last button of the setup's step: a button is cut short", in: app)
    }

    /// The IPA for the player's own SideStore, installed by a signing app
    /// without its app group, as both copies of 0.16.0 installed from it
    /// were on 25 November 2026: it cannot sign in either, and its setup
    /// asked for the Apple ID all the same. The guide and the setup lead
    /// with the Cartouche Installer, in words of the IPA for SideStore
    /// (decision 241), offer the IPA for the player's own certificate
    /// without a computer, and ask for no Apple ID.
    @MainActor
    func testTheIPAForSideStoreWithoutItsAppGroupLeadsWithTheInstaller() {
        var launch = Launch(setupDone: false, owned: [], work: "signed-elsewhere")
        launch.signing = "sidestore"
        let app = launchGallery(launch)
        let guide = app.navigationBars[Words.guide]
        expect(guide.waitForExistence(timeout: Self.firstLaunch), "The guide did not open by itself on the first launch", in: app)
        // The gallery's version is 0.3.0 (project.yml).
        let download = String(format: Words.downloadVersion, "0.3.0")
        expect(app.buttons[Words.getInstaller].waitForExistence(timeout: 10),
               "The guide's first step does not lead with the Cartouche Installer", in: app)
        expect(app.buttons[download].exists,
               "The guide's first step does not offer the IPA for the player's own certificate", in: app)
        expect(element(beginningWith: Words.otherIPASideStoreInstaller, in: app).exists,
               "The guide's first step does not say why the IPA for SideStore cannot sign in, and that the Installer comes first", in: app)
        expect(!element(beginningWith: Words.otherIPA, in: app).exists,
               "The guide speaks of the IPA for an Apple ID to the IPA for SideStore", in: app)
        for step in [Words.vpnStep, Words.accountStep, Words.certificateStep] {
            expect(!element(labelled: step, in: app).exists, "The guide shows \(step), which this IPA cannot take", in: app)
        }

        tap(guide.buttons[Words.done], "Done of the guide", in: app)
        expect(waitForGone(guide), "Done did not close the guide", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the guide closed", in: app)
        tap(app.buttons[Words.system], "System in the dock", in: app)
        expect(app.navigationBars[Words.system].waitForExistence(timeout: 15), "The System page did not open", in: app)
        let row = element(in: app.buttons, beginningWith: Words.setup)
        scrollTo(row, "Setup on the System page", in: app)
        tap(row, "Setup on the System page", in: app)
        expect(app.navigationBars[Words.setup].waitForExistence(timeout: 15), "Setup did not open", in: app)
        expect(app.buttons[download].waitForExistence(timeout: 10),
               "The setup does not offer the IPA for the player's own certificate", in: app)
        expect(!app.buttons[Words.signIn].exists, "The setup asks for an Apple ID this IPA cannot sign in with", in: app)
        // Increased Memory Limit comes with the IPA for SideStore once set
        // up: this one is never set up, and the player installs another.
        expect(!element(labelled: Words.memoryStep, in: app).exists,
               "The setup offers Increased Memory Limit to an IPA that cannot be set up", in: app)
        back(from: Words.setup, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expectMainThreadAnswered(app)
    }

    /// A newer Cartouche on offer, signed by the Cartouche Installer: the
    /// Installer on the computer installs it, and Done puts it off.
    @MainActor
    func testSignedByTheInstallerANewVersionIsOneForTheInstaller() {
        let app = launchGallery(Launch(work: "update", signing: "installer"))
        let offer = element(labelled: String(format: Words.updateOffer, "0.4.0"), in: app)
        expect(offer.waitForExistence(timeout: Self.firstLaunch), "No update on offer over the console", in: app)
        expect(element(beginningWith: String(format: Words.offerOnComputer, "0.3.0"), in: app).exists,
               "The update on offer does not send to the Cartouche Installer", in: app)
        expect(!app.buttons[Words.download].exists, "The Installer's install offers a download", in: app)
        tapButtonOnTop(Words.done, "Done, on the update on offer", in: app)
        expect(waitForGone(offer), "Done did not put the update off", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the update was put off", in: app)
        expectMainThreadAnswered(app)
    }

    /// I have no .p12 file, under a first step that leads with the
    /// Cartouche Installer already, at PLACE: a tap opens, in its place,
    /// what a .p12 is, with no second button to the Installer's page
    /// (decision 241).
    @MainActor
    private func expectNoP12SaysWhatItIs(_ place: String, in app: XCUIApplication,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let noP12 = app.buttons[Words.noP12]
        scrollTo(noP12, "\(Words.noP12), \(place)", in: app, file: file, line: line)
        tap(noP12, "\(Words.noP12), \(place)", in: app, file: file, line: line)
        expect(element(beginningWith: Words.noP12How, in: app).waitForExistence(timeout: 10),
               "\(Words.noP12) did not say what a .p12 is, \(place)", in: app, file: file, line: line)
        let installers = app.buttons.matching(NSPredicate(format: "label == %@", Words.getInstaller))
        expect(installers.count == 1, "\(installers.count) buttons to the Cartouche Installer, \(place)",
               in: app, file: file, line: line)
        expect(!noP12.exists, "\(Words.noP12) stayed a button once open, \(place)", in: app, file: file, line: line)
    }

    /// I have no .p12 file, under the first step at PLACE: a tap opens, in its
    /// place, what a .p12 is and the Cartouche Installer's page, which the
    /// tests do not open, the browser being another app.
    @MainActor
    private func expectNoP12OpensTheInstallersOffer(_ place: String, in app: XCUIApplication,
                                                    file: StaticString = #filePath, line: UInt = #line) {
        let noP12 = app.buttons[Words.noP12]
        scrollTo(noP12, "\(Words.noP12), \(place)", in: app, file: file, line: line)
        tap(noP12, "\(Words.noP12), \(place)", in: app, file: file, line: line)
        let installer = app.buttons[Words.getInstaller]
        expect(installer.waitForExistence(timeout: 10), "\(Words.noP12) did not offer the Cartouche Installer, \(place)",
               in: app, file: file, line: line)
        expect(element(beginningWith: Words.noP12How, in: app).exists,
               "\(Words.noP12) did not say what a .p12 is, \(place)", in: app, file: file, line: line)
        expect(!noP12.exists, "\(Words.noP12) stayed a button once open, \(place)", in: app, file: file, line: line)
    }
}
