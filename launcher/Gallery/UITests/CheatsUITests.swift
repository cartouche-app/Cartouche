//
//  CheatsUITests.swift
//  CartoucheGalleryUITests
//
//  A game's cheats, from its sheet, when the version installed has none and
//  the file of an older version is there, two of its cheats ticked
//  (GalleryCheats, work: cheats-older): nxnative's script that makes it for
//  this version runs on a Mac, whose Cheats page does it, which the iPhone's
//  says (decision 215).
//

import XCTest

extension Words {
    static let cheats = "Cheats"                                                // cheats.title
    static let cheatsEmpty = "No cheats for the version of the game installed yet."  // cheats.empty
    static let cheatsOthers = "Other versions of the game"                      // cheats.others.header
    static let cheatsBuild = "Build %@"                                         // cheats.others.build
    static let cheatsOnMac = "nxnative’s script that makes a file for this version from another version’s runs on a Mac"  // cheats.carry.onMac
}

extension GalleryWords {
    /// The build of the older version's file (GalleryCheats.olderBuild).
    static let olderCheatsBuild = "8A41C2F09B3D7E15"
}

final class CheatsUITests: ConsoleTestCase {
    /// From the sheet of the game, its Cheats page says the version
    /// installed has none, lists the older version's file, and says what
    /// makes it for this version, nxnative's script on the player's Mac, all
    /// without an error, the console answering throughout. The game is the
    /// first of the player's, the one whose build the gallery gives.
    @MainActor
    func testTheFileOfAnOlderVersionSaysTheMacMakesItForThisOne() {
        let app = openConsole(Launch(work: "cheats-older", sheet: Games.owned[0]))
        openSheet(of: Games.names[0], in: app)

        let row = element(in: app.buttons, beginningWith: Words.cheats)
        scrollAndTap(row, "\(Words.cheats), on the sheet", in: app)
        expect(app.navigationBars[Words.cheats].waitForExistence(timeout: 15), "\(Words.cheats) did not open", in: app)
        expect(element(labelled: Words.cheatsEmpty, in: app).waitForExistence(timeout: 15),
               "\(Words.cheats) does not say the version installed has none", in: app)

        // Under the version installed, then under the other versions.
        let onMac = element(beginningWith: Words.cheatsOnMac, in: app)
        scrollTo(onMac, "what makes the older version's cheats for this one", in: app)
        let older = element(labelled: String(format: Words.cheatsBuild, GalleryWords.olderCheatsBuild), in: app)
        scrollTo(older, "the file of the older version, under \(Words.cheatsOthers)", in: app)
        expect(app.alerts.count == 0, "The cheats' page showed an error: \(app.alerts.firstMatch.debugDescription)", in: app)

        back(from: Words.cheats, in: app)
        closeSheet(in: app)
        expectMainThreadAnswered(app)
    }
}
