//
//  StorageUITests.swift
//  CartoucheGalleryUITests
//
//  The Storage page, from the System page: every kind of place it adds,
//  each form opening and closing; the player's NAS out of reach away from
//  home, which the page says without an error, with the saves waiting for
//  it and Try again; the player's Google Drive once Google ended its
//  sign-in, as after 7 days for a project in testing, which the page says
//  without an error, with Sign in to Google again in place of Try again;
//  the player's Mac, paired, as the games folder; and Add your Mac, with
//  the Macs nearby, the digits to check on both screens, and iOS refusing
//  the local network; how to name the games, from the page; and the home's
//  offer of a saves folder once the first game is over, which opens the
//  page (decision 178); and a folder of Files, the games folder, which iOS
//  no longer finds, asked about once over the console (decision 234) and
//  said by Check my installation (decision 243). The gallery stands in for
//  the servers, Google and the Macs (GalleryApp.swift): nothing here
//  reaches a real one, but the NAS's Try again, which knocks on its
//  address, as the app does, and finds no one.
//

import XCTest

/// The words of how to name the games (CartoucheTextNaming.swift).
extension Words {
    static let namingOpen = "How to name your games"        // naming.open
    static let namingTitle = "Naming your games"            // naming.title
}

/// The words of the home's offer of a saves folder (CartoucheText.swift).
extension Words {
    static let savesOfferTitle = "Keep your saves safe"     // home.savesOffer.title
    static let hideSavesOffer = "Hide this suggestion"      // home.savesOffer.hide
}

/// The home's words on saves that have waited for days
/// (CartoucheTextSavesWait.swift).
extension Words {
    static let savesWaitTitle = "Saves are waiting"         // home.savesWait.title
    static let hideReminder = "Hide this reminder"          // setup.banner.nightly.hide
}

/// The words of the question about a folder of Files gone, a games folder
/// or the saves folder (CartoucheTextGoneFolder.swift), and the Storage
/// page's of that folder (CartoucheText.swift).
extension Words {
    static let goneFolderTitle = "Games folder not found"   // storage.gone.title
    static let goneFolderMessage = "Cartouche can no longer open “%@”" // storage.gone.message
    static let goneBothMessage = "Cartouche can no longer open “%@”, the folder with your games" // storage.gone.both.message
    static let goneSavesTitle = "Saves folder not found"    // storage.gone.saves.title
    static let goneSavesMessage = "Cartouche can no longer open “%@”, your saves folder" // storage.gone.saves.message
    static let chooseAgain = "Choose it again"              // storage.gone.choose
    static let goneLater = "Later"                          // storage.gone.later
    static let stopUsingFolder = "Stop using this folder"   // storage.stopUsing
    static let folderGone = "Cartouche can no longer open this folder." // storage.folderGone
}

final class StorageUITests: ConsoleTestCase {
    /// With no place yet, the page says to add one first and offers each
    /// kind, whose forms open and close: S3, Google Drive, FTP, and a folder
    /// in Files, with the Files picker.
    @MainActor
    func testTheStoragePageOffersEveryKindOfPlace() {
        let app = openConsole()
        openStorage(in: app)
        expect(element(beginningWith: Words.addFirst, in: app).waitForExistence(timeout: 10),
               "The Storage page does not say to add a place first", in: app)
        for (form, title) in [(Words.addS3, Words.titleS3), (Words.addDrive, Words.titleDrive),
                              (Words.addFTP, String(format: Words.titleServer, "FTP"))] {
            let row = app.buttons[form]
            scrollTo(row, "\(form) on the Storage page", in: app)
            tap(row, "\(form) on the Storage page", in: app)
            let bar = app.navigationBars[title]
            expect(bar.waitForExistence(timeout: 15), "\(form) did not open its form", in: app)
            tap(bar.buttons[Words.cancel], "Cancel of \(form)", in: app)
            expect(waitForGone(bar), "Cancel did not close \(form)", in: app)
        }
        expect(app.buttons[Words.addMac].exists, "The Storage page does not offer \(Words.addMac)", in: app)

        let folder = app.buttons[Words.addFolder]
        scrollTo(folder, "\(Words.addFolder) on the Storage page", in: app)
        tap(folder, "\(Words.addFolder) on the Storage page", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "\(Words.addFolder) did not show the Files picker", in: app)
        picker.close()
        expect(picker.waitForItToGo(), "The Files picker of \(Words.addFolder) did not close", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 10),
               "The Storage page did not come back once the Files picker closed", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// The player's NAS, out of reach away from home: the System page says
    /// it is offline; the Storage page says it does not answer, without an
    /// error, with the games it listed and two games' saves waiting for it;
    /// Try again knocks on it, finds no one, and says so the same way.
    @MainActor
    func testANASOutOfReachSaysSoAndTriesAgainWithoutAnError() {
        let app = openConsole(Launch(work: "offline"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        let row = element(in: app.buttons, beginningWith: Words.storage)
        expect(row.waitForExistence(timeout: 15), "No Storage on the System page", in: app)
        let offlineShort = String(format: Words.offlineShort, "NAS")
        expect(row.label.contains(offlineShort) || (row.value as? String)?.contains(offlineShort) == true,
               "The System page does not say \(offlineShort): \(row.label)", in: app)
        tap(row, "Storage on the System page", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)

        let offline = String(format: Words.offline, "NAS")
        expect(element(beginningWith: offline, in: app).waitForExistence(timeout: 10),
               "The Storage page does not say \(offline)", in: app)
        let waiting = String(format: Words.savesWaiting, 2)
        let saves = element(beginningWith: waiting, in: app)
        scrollTo(saves, "\(waiting) on the Storage page", in: app)
        let tryAgain = app.buttons[Words.tryAgain]
        scrollTo(tryAgain, "Try again for the saves", in: app)
        // The knock gives up within six seconds, as the gallery says once
        // it has, and Try again comes back.
        let tried = XCTDarwinNotificationExpectation(notificationName: GalleryWords.tried)
        tap(tryAgain, "Try again for the saves", in: app)
        expect(XCTWaiter.wait(for: [tried], timeout: 30) == .completed, "The NAS was not tried again", in: app)
        expect(waitUntil(15) { app.buttons[Words.tryAgain].exists && app.buttons[Words.tryAgain].isEnabled },
               "Try again did not come back once the NAS did not answer", in: app)
        expect(element(beginningWith: offline, in: app).exists, "The Storage page no longer says \(offline)", in: app)
        expect(app.alerts.count == 0, "Trying the NAS again showed an error: \(app.alerts.firstMatch.debugDescription)",
               in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// The player's Google Drive, once Google ended its sign-in, as it does
    /// after 7 days for a project in testing: the System page says to sign
    /// in again; the Storage page says why, without an error, with two
    /// games' saves waiting for it, and offers Sign in to Google again,
    /// never Try again, which would knock on Google for nothing.
    @MainActor
    func testADriveWhoseSignInEndedOffersToSignInAgainWithoutAnError() {
        let app = openConsole(Launch(work: "drive-signed-out"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        let row = element(in: app.buttons, beginningWith: Words.storage)
        expect(row.waitForExistence(timeout: 15), "No Storage on the System page", in: app)
        let signedOutShort = String(format: Words.driveSignedOutShort, "Google Drive")
        expect(row.label.contains(signedOutShort) || (row.value as? String)?.contains(signedOutShort) == true,
               "The System page does not say \(signedOutShort): \(row.label)", in: app)
        tap(row, "Storage on the System page", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)

        let signedOut = String(format: Words.driveSignedOut, "Google Drive")
        expect(element(beginningWith: signedOut, in: app).waitForExistence(timeout: 10),
               "The Storage page does not say \(signedOut)", in: app)
        // Sign in to Google again, on the games folder's lines, above the
        // saves folder's.
        let again = app.buttons[Words.driveSignInAgain]
        scrollTo(again, "\(Words.driveSignInAgain) on the Storage page", in: app)
        expect(again.isEnabled, "\(Words.driveSignInAgain) is not enabled", in: app)
        let waiting = String(format: Words.savesWaiting, 2)
        let saves = element(beginningWith: waiting, in: app)
        scrollTo(saves, "\(waiting) on the Storage page", in: app)
        expect(!app.buttons[Words.tryAgain].exists,
               "The Storage page offers \(Words.tryAgain) for a Drive whose sign-in ended", in: app)
        expect(app.alerts.count == 0,
               "The Drive whose sign-in ended showed an error: \(app.alerts.firstMatch.debugDescription)", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// The player's Mac, paired: the System page says the games folder is
    /// on it, and the Storage page lists it among the places, with nothing
    /// left to add first.
    @MainActor
    func testTheMacPairedHoldsTheGames() {
        let app = openConsole(Launch(work: "mac"))
        tap(app.buttons[Words.system], "System in the dock", in: app)
        let row = element(in: app.buttons, beginningWith: Words.storage)
        expect(row.waitForExistence(timeout: 15), "No Storage on the System page", in: app)
        expect(row.label.contains("MacBook Air") || (row.value as? String)?.contains("MacBook Air") == true,
               "The System page does not say the games folder is on the Mac: \(row.label)", in: app)
        tap(row, "Storage on the System page", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)
        let place = element(in: app.buttons, beginningWith: "MacBook Air")
        scrollTo(place, "the Mac among the places", in: app)
        expect(!element(beginningWith: Words.addFirst, in: app).exists, "The Storage page says to add a place first", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// Add your Mac lists the Macs whose Cartouche Builder shares with
    /// Cartouche, on this network.
    @MainActor
    func testAddYourMacListsTheMacsNearby() {
        let app = openAddYourMac(Launch(work: "mac-nearby"))
        for mac in ["MacBook Air", "Mac mini"] {
            expect(element(in: app.buttons, beginningWith: mac).waitForExistence(timeout: 15),
                   "Add your Mac does not list \(mac)", in: app)
        }
        closeAddYourMac(in: app)
        expectMainThreadAnswered(app)
    }

    /// Plugged into a Mac by a cable, Add your Mac lists it with no Wi-Fi to
    /// find it on, and says it is by cable.
    @MainActor
    func testAddYourMacListsTheMacPluggedInByCable() {
        let app = openAddYourMac(Launch(work: "mac-cable"))
        let plugged = element(in: app.buttons, beginningWith: "MacBook Air")
        expect(plugged.waitForExistence(timeout: 15), "Add your Mac does not list the Mac plugged in", in: app)
        // The row reads as one button, its label joining its lines.
        expect(plugged.label.contains(Words.byCable) || element(beginningWith: Words.byCable, in: app).exists,
               "Add your Mac does not say it is by cable", in: app)
        expect(element(in: app.buttons, beginningWith: "Mac mini").exists, "Add your Mac does not list the Mac on the Wi-Fi",
               in: app)
        closeAddYourMac(in: app)
        expectMainThreadAnswered(app)
    }

    /// Pairing with a Mac, Add your Mac shows the six digits the Mac shows
    /// too, to check on both screens.
    @MainActor
    func testAddYourMacShowsTheDigitsToCheck() {
        let app = openAddYourMac(Launch(work: "mac-code"))
        // Read out one by one.
        expect(element(labelled: "4 8 2 9 1 5", in: app).waitForExistence(timeout: 15), "Add your Mac shows no digits",
               in: app)
        expect(element(beginningWith: Words.checkDigits, in: app).exists, "Add your Mac does not say to check the digits",
               in: app)
        closeAddYourMac(in: app)
        expectMainThreadAnswered(app)
    }

    /// iOS refusing Cartouche the local network, Add your Mac says where to
    /// allow it, and looks for no Mac.
    @MainActor
    func testAddYourMacWithoutTheLocalNetwork() {
        let app = openAddYourMac(Launch(work: "mac-refused"))
        expect(element(beginningWith: Words.noLocalNetwork, in: app).waitForExistence(timeout: 15),
               "Add your Mac does not say iOS refuses the local network", in: app)
        closeAddYourMac(in: app)
        expectMainThreadAnswered(app)
    }

    /// How to name the games opens from the Storage page, no folder chosen
    /// yet: the games folder's examples, the saves folder's, then the
    /// dumps Cartouche Builder reads on a Mac, each found or left aside;
    /// Back brings the page again.
    @MainActor
    func testHowToNameTheGamesShowsEachFoldersExamples() {
        let app = openConsole()
        openStorage(in: app)
        let row = app.buttons[Words.namingOpen]
        scrollTo(row, "\(Words.namingOpen) on the Storage page", in: app)
        tap(row, "\(Words.namingOpen) on the Storage page", in: app)
        expect(app.navigationBars[Words.namingTitle].waitForExistence(timeout: 15),
               "\(Words.namingOpen) did not open \(Words.namingTitle)", in: app)
        // Down the page, in its order (CartoucheNamingView.swift).
        for example in ["naming.games.namedIPA", "naming.games.tooDeep", "naming.saves.copy", "naming.dumps.package",
                        "naming.dumps.built"] {
            scrollTo(app.descendants(matching: .any)[example], "The example \(example) of \(Words.namingTitle)", in: app)
        }
        back(from: Words.namingTitle, in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 10),
               "Back from \(Words.namingTitle) did not bring the Storage page", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: Steps

    /// Once the first game is over, the saves on this iPhone alone, the
    /// home offers a saves folder: a tap opens the Storage page over the
    /// console, where the player chooses one as from System; Done brings the
    /// console back, the offer still there while no folder is chosen; its ×
    /// takes it off the home for good. Up to 0.16.2, nothing offered one:
    /// 57 of the 135 copies that had a game on November 26 had no saves
    /// folder.
    @MainActor
    func testTheHomeOffersASavesFolderOnceTheFirstGameIsOver() {
        let app = openConsole(Launch(work: "saves-offer"))
        let banner = element(in: app.buttons, beginningWith: Words.savesOfferTitle)
        expect(banner.waitForExistence(timeout: 15), "The home does not offer a saves folder", in: app)
        tap(banner, "the offer of a saves folder, on the home", in: app)
        let bar = app.navigationBars[Words.storage]
        expect(bar.waitForExistence(timeout: 15), "The offer of a saves folder did not open the Storage page", in: app)
        expect(element(beginningWith: Words.addFirst, in: app).waitForExistence(timeout: 10),
               "The Storage page from the offer does not say to add a place first", in: app)
        tap(bar.buttons[Words.done], "Done of the Storage page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expect(banner.waitForExistence(timeout: 10), "The offer went with no saves folder chosen", in: app)

        tap(app.buttons[Words.hideSavesOffer], "the × of the offer of a saves folder", in: app)
        expect(waitForGone(banner), "The offer of a saves folder stayed on the home once taken off", in: app)
        expectMainThreadAnswered(app)
    }

    /// Two games' saves have waited five days for the player's Mac, out of
    /// reach: the home says so, with the Mac's name; a tap opens the Storage
    /// page, which says why; Done brings the console back, the saves still
    /// waiting; its × takes it off the home. Before decision 267, only the
    /// Storage page and the games' sheets said that saves waited.
    @MainActor
    func testTheHomeSaysThatSavesHaveWaitedForDays() {
        let app = openConsole(Launch(work: "saves-waiting"))
        let banner = element(in: app.buttons, beginningWith: Words.savesWaitTitle)
        expect(banner.waitForExistence(timeout: 15), "The home does not say that saves have waited for days", in: app)
        expect(banner.label.contains("MacBook Air"), "The home does not say which place the saves wait for: \(banner.label)", in: app)
        tap(banner, "the saves that wait, on the home", in: app)
        let bar = app.navigationBars[Words.storage]
        expect(bar.waitForExistence(timeout: 15), "The saves that wait did not open the Storage page", in: app)
        let offline = String(format: Words.offline, "MacBook Air")
        expect(element(beginningWith: offline, in: app).waitForExistence(timeout: 10),
               "The Storage page does not say \(offline)", in: app)
        let waiting = String(format: Words.savesWaiting, 2)
        scrollTo(element(beginningWith: waiting, in: app), "\(waiting) on the Storage page", in: app)
        tap(bar.buttons[Words.done], "Done of the Storage page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
        expect(banner.waitForExistence(timeout: 10), "The home no longer says so, the saves still waiting", in: app)

        tap(app.buttons[Words.hideReminder], "the × of the saves that wait, on the home", in: app)
        expect(waitForGone(banner), "The saves that wait stayed on the home once taken off", in: app)
        expectMainThreadAnswered(app)
    }

    // MARK: A folder of Files gone

    /// The folder of Files the gallery's games folder was, which iOS no
    /// longer opens (GalleryGamesFolders.files).
    static let goneFolder = "Jeux Switch"

    /// The gallery opened on a folder of Files gone (WORK), and its question
    /// over the console, TITLE, which names it, as NAMED, and offers each
    /// answer: Stop using this folder when it holds games alone (STOPS).
    @MainActor
    private func openGoneFolderQuestion(_ work: String = "folder-gone", title: String = Words.goneFolderTitle,
                                        named: String = String(format: Words.goneFolderMessage, StorageUITests.goneFolder),
                                        stops: Bool = true) -> (XCUIApplication, XCUIElement) {
        let app = launchGallery(Launch(work: work))
        let alert = app.alerts[title]
        expect(alert.waitForExistence(timeout: Self.firstLaunch), "No question about the folder gone", in: app)
        expect(element(in: alert.staticTexts, beginningWith: named).exists, "The question does not name the folder: \(named)",
               in: app)
        for answer in [Words.chooseAgain, Words.copyReport, Words.goneLater] {
            expect(alert.buttons[answer].exists, "The question does not offer \(answer)", in: app)
        }
        expect(alert.buttons[Words.stopUsingFolder].exists == stops,
               "The question \(stops ? "does not offer" : "offers") \(Words.stopUsingFolder)", in: app)
        return (app, alert)
    }

    /// Later: the console, and the question does not come back, once the
    /// System page went and the console shows alone again; the Storage
    /// page still says what keeps the folder from being read, with Stop
    /// using this folder.
    @MainActor
    func testAGoneFolderIsAskedAboutOnce() {
        let (app, alert) = openGoneFolderQuestion()
        tap(alert.buttons[Words.goneLater], "Later, on the question", in: app)
        expect(waitForGone(alert), "Later did not close the question", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after Later", in: app)

        openStorage(in: app)
        let gone = element(beginningWith: Words.folderGone, in: app)
        scrollTo(gone, "what keeps the folder gone from being read, on the Storage page", in: app)
        expect(app.buttons[Words.stopUsingFolder].exists, "The Storage page does not offer \(Words.stopUsingFolder)", in: app)
        closeStorage(in: app)
        expect(!alert.waitForExistence(timeout: 3), "The question came back over the console", in: app)
        expectMainThreadAnswered(app)
    }

    /// Check my installation, on the System page (decision 243), says that
    /// a games folder was not read, and Open Storage, under it, opens the
    /// page that says why.
    @MainActor
    func testCheckMyInstallationSaysAGoneFolder() {
        let (app, alert) = openGoneFolderQuestion()
        tap(alert.buttons[Words.goneLater], "Later, on the question", in: app)
        expect(waitForGone(alert), "Later did not close the question", in: app)
        openInstallCheck(in: app)
        let open = app.buttons["check.fix.gamesFolders"]
        scrollTo(open, "Open Storage, under the games folders' link", in: app)
        expect(element(beginningWith: Words.foldersUnread, in: app).exists, "The page does not say a games folder was not read",
               in: app)
        tap(open, "Open Storage, under the games folders' link", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)
        scrollTo(element(beginningWith: Words.folderGone, in: app),
                 "what keeps the folder gone from being read, on the Storage page", in: app)
        back(from: Words.storage, in: app)
        closeInstallCheck(in: app)
        expectMainThreadAnswered(app)
    }

    /// Copy the report, on the question: copied, as from any error.
    @MainActor
    func testTheQuestionOfAGoneFolderGivesItsReport() {
        let (app, alert) = openGoneFolderQuestion()
        tap(alert.buttons[Words.copyReport], "Copy the report, on the question", in: app)
        expect(element(containing: Words.reportCopied, in: app).waitForExistence(timeout: 5),
               "No word that the report was copied", in: app)
        expect(waitForGone(alert), "Copy the report did not close the question", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after the report", in: app)
        expectMainThreadAnswered(app)
    }

    /// Stop using this folder, on the question: the NAS's folder after it
    /// is the games folder, and the folder gone leaves the Storage page.
    @MainActor
    func testAGoneFolderNoLongerUsedLeavesTheNextOne() {
        let (app, alert) = openGoneFolderQuestion()
        tap(alert.buttons[Words.stopUsingFolder], "Stop using this folder, on the question", in: app)
        expect(waitForGone(alert), "Stop using this folder did not close the question", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back", in: app)
        tap(app.buttons[Words.system], "System in the dock", in: app)
        let row = element(in: app.buttons, beginningWith: Words.storage)
        expect(row.waitForExistence(timeout: 15), "No Storage on the System page", in: app)
        expect(row.label.contains("NAS") || (row.value as? String)?.contains("NAS") == true,
               "The System page does not say the games folder is the NAS's: \(row.label)", in: app)
        tap(row, "Storage on the System page", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)
        expect(!element(beginningWith: Words.folderGone, in: app).exists, "The Storage page still says the folder is gone", in: app)
        expect(!element(containing: Self.goneFolder, in: app).exists, "The folder gone is still on the Storage page", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// Choose it again, on the question: the Files picker, for a folder;
    /// closed without one, the console, without the question.
    @MainActor
    func testAGoneFolderIsChosenAgainInFiles() {
        let (app, alert) = openGoneFolderQuestion()
        tap(alert.buttons[Words.chooseAgain], "Choose it again, on the question", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "Choose it again did not show the Files picker", in: app)
        picker.close()
        expect(picker.waitForItToGo(), "The Files picker of Choose it again did not close", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back once the Files picker closed", in: app)
        expect(!alert.exists, "The question came back over the console", in: app)
        expectMainThreadAnswered(app)
    }

    /// The games and the saves in the same folder of Files, gone, as after
    /// Cartouche was installed again: one question of both, then, on the
    /// Storage page, Choose it again under each, which shows the Files
    /// picker for a folder.
    @MainActor
    func testAGoneFolderOfTheGamesAndTheSavesIsAskedAboutOnce() {
        let (app, alert) = openGoneFolderQuestion("folder-gone-both", named: String(format: Words.goneBothMessage, "Cartouche"),
                                                  stops: false)
        tap(alert.buttons[Words.goneLater], "Later, on the question", in: app)
        expect(waitForGone(alert), "Later did not close the question", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after Later", in: app)
        expect(!app.alerts[Words.goneSavesTitle].waitForExistence(timeout: 3), "The saves folder is asked about too", in: app)

        openStorage(in: app)
        let again = app.buttons[Words.chooseAgain].firstMatch
        scrollTo(again, "Choose it again, on the Storage page", in: app)
        tap(again, "Choose it again, on the Storage page", in: app)
        let picker = FilesPicker(app: app, test: self)
        expect(picker.waitForIt(), "Choose it again did not show the Files picker", in: app)
        picker.close()
        expect(picker.waitForItToGo(), "The Files picker of Choose it again did not close", in: app)
        closeStorage(in: app)
        expectMainThreadAnswered(app)
    }

    /// The saves folder alone gone, the games on a NAS: its own question,
    /// once.
    @MainActor
    func testTheSavesFolderGoneIsAskedAboutOnItsOwn() {
        let (app, alert) = openGoneFolderQuestion("saves-folder-gone", title: Words.goneSavesTitle,
                                                  named: String(format: Words.goneSavesMessage, "Sauvegardes Switch"), stops: false)
        tap(alert.buttons[Words.goneLater], "Later, on the question", in: app)
        expect(waitForGone(alert), "Later did not close the question", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "The console did not come back after Later", in: app)
        openStorage(in: app)
        scrollTo(app.buttons[Words.chooseAgain], "Choose it again, on the Storage page", in: app)
        closeStorage(in: app)
        expect(!alert.waitForExistence(timeout: 3), "The question came back over the console", in: app)
        expectMainThreadAnswered(app)
    }

    /// System, then Storage.
    @MainActor
    private func openStorage(in app: XCUIApplication) {
        tap(app.buttons[Words.system], "System in the dock", in: app)
        tap(element(in: app.buttons, beginningWith: Words.storage), "Storage on the System page", in: app)
        expect(app.navigationBars[Words.storage].waitForExistence(timeout: 15), "The Storage page did not open", in: app)
    }

    /// Back to the System page, then Done: the console.
    @MainActor
    private func closeStorage(in app: XCUIApplication) {
        back(from: Words.storage, in: app)
        tap(app.buttons[Words.done], "Done of the System page", in: app)
        expect(waitUntil(10) { isOnConsole(app) }, "Done did not bring the console back", in: app)
    }

    /// The gallery opened as LAUNCH says, then the Storage page's Add your
    /// Mac.
    @MainActor
    private func openAddYourMac(_ launch: Launch) -> XCUIApplication {
        let app = openConsole(launch)
        openStorage(in: app)
        let add = app.buttons[Words.addMac]
        scrollTo(add, "\(Words.addMac) on the Storage page", in: app)
        tap(add, "\(Words.addMac) on the Storage page", in: app)
        expect(app.navigationBars[Words.yourMac].waitForExistence(timeout: 15), "Add your Mac did not open", in: app)
        return app
    }

    /// Cancel of Add your Mac, then back to the console.
    @MainActor
    private func closeAddYourMac(in app: XCUIApplication) {
        let bar = app.navigationBars[Words.yourMac]
        tap(bar.buttons[Words.cancel], "Cancel of Add your Mac", in: app)
        expect(waitForGone(bar), "Cancel did not close Add your Mac", in: app)
        closeStorage(in: app)
    }
}
