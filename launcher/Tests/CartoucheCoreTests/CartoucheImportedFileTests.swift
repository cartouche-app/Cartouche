//
//  CartoucheImportedFileTests.swift
//  CartoucheCoreTests
//
//  What a file chosen for a game is when it is no IPA (decision 260): the
//  player's own copy of a game by its name alone, an archive by what it
//  holds. An IPA is none of them, whatever its name and whatever is packed
//  beside its app.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheImportedFileTests: XCTestCase {
    /// What the archive that holds NAMES is, as CartoucheZip lists them.
    private func archive(holding names: String...) -> CartoucheImportedFile? {
        CartoucheImportedFile(entries: names.map {
            CartoucheZipEntry(name: $0, method: 8, crc: 0, compressedSize: 1, size: 1, localHeaderOffset: 0, mode: nil)
        })
    }

    /// A game's package, or the container of a Switch 2 game, whatever the
    /// case of its extension.
    func testACopyOfAGameIsToldByItsName() {
        for name in ["Example Quest [0100000000010000][v0].nsp", "example.XCI", "Example.Quest.nsz", "Example Quest.xcz",
                     "Example Quest.nup"] {
            XCTAssertEqual(CartoucheImportedFile(name: name), .gameCopy, name)
        }
        for name in ["Example Quest.ipa", "Example Quest.zip", "Example Quest.nsp.part", "Example Quest", "nsp", ""] {
            XCTAssertNil(CartoucheImportedFile(name: name), name)
        }
    }

    /// An IPA holds its app in Payload, as nxnative packs it, or as the
    /// Finder or a signing app packed it again.
    func testAnIPAIsNoneOfThem() {
        XCTAssertNil(archive(holding: "Payload/", "Payload/Quest.app/", "Payload/Quest.app/Info.plist", "Payload/Quest.app/Quest"))
        XCTAssertNil(archive(holding: "Payload/Quest.app/Quest"))
        XCTAssertNil(archive(holding: "./Payload/Quest.app/Quest"))
        XCTAssertNil(archive(holding: "__MACOSX/Payload/Quest.app/._Quest", "Payload/Quest.app/Quest"))
        XCTAssertNil(archive(holding: "Other Quest.ipa", "Example Quest.nsp", "Payload/Quest.app/Quest"))
    }

    func testAnArchiveThatHoldsAnIPASaysSo() {
        XCTAssertEqual(archive(holding: "Example Quest.ipa"), .packedIPA)
        XCTAssertEqual(archive(holding: "Example Quest.tipa"), .packedIPA)
        XCTAssertEqual(archive(holding: "Games/", "Games/Example Quest.IPA", "__MACOSX/Games/._Example Quest.IPA"), .packedIPA)
        // Beside the copy it was built from, whichever comes first.
        XCTAssertEqual(archive(holding: "Example Quest.nsp", "Example Quest.ipa"), .packedIPA)
        XCTAssertEqual(archive(holding: "Example Quest.ipa", "Example Quest.nsp"), .packedIPA)
    }

    /// A package, or a dump, which the Builder takes zipped.
    func testAnArchiveOfACopyOfAGameSaysSo() {
        XCTAssertEqual(archive(holding: "Example Quest/readme.txt", "Example Quest/Example Quest [v0].nsp"), .gameCopy)
        XCTAssertEqual(archive(holding: "Example Quest/base/exefs/main", "Example Quest/base/exefs/main.npdm",
                               "Example Quest/base/romfs/data.bin"), .gameCopy)
        XCTAssertEqual(archive(holding: "exefs/main", "exefs/main.npdm", "romfs/data.bin"), .gameCopy)
    }

    func testAnyOtherArchiveIsNoIPA() {
        XCTAssertEqual(archive(), .notAnIPA)
        XCTAssertEqual(archive(holding: "progress.bin", "slots/1.bin"), .notAnIPA)
        // No app in Payload, or one that is not there.
        XCTAssertEqual(archive(holding: "Payload/", "Payload/readme.txt"), .notAnIPA)
        XCTAssertEqual(archive(holding: "Quest.app/Info.plist", "Quest.app/Quest"), .notAnIPA)
        // What macOS keeps of a file that is not there, and a folder.
        XCTAssertEqual(archive(holding: "__MACOSX/._Example Quest.ipa"), .notAnIPA)
        XCTAssertEqual(archive(holding: "Example Quest.nsp/", "Example Quest.nsp/readme.txt"), .notAnIPA)
        // A mod that adds code of its own to a game is no copy of it.
        XCTAssertEqual(archive(holding: "0100000000010000/exefs/subsdk9", "0100000000010000/exefs/main.npdm",
                               "0100000000010000/romfs/data.bin"), .notAnIPA)
    }

    /// The guide is for a player with no IPA there yet.
    func testTheGuideIsOfferedToAPlayerWithNoIPA() {
        XCTAssertEqual(CartoucheImportedFile.allCases.filter(\.leadsToGuide), [.gameCopy, .notAnIPA])
    }

    /// Opened from another app, what may be for a game goes to the install,
    /// which says what it is: a pairing file stays the setup's, and the rest
    /// nobody's.
    func testWhatAnotherAppOpensGoesToTheInstall() {
        for name in ["Example Quest.ipa", "Example Quest.TIPA", "Example Quest.nsp", "Example Quest.xci", "Example Quest.nsz",
                     "Example Quest.xcz", "Example Quest.nup", "Example Quest.zip", "Example Quest.7Z", "Example Quest.rar"] {
            XCTAssertTrue(CartoucheImportedFile.isForAGame(name), name)
        }
        for name in ["iPhone.mobiledevicepairing", "ALTPairingFile.plist", "Certificate.p12", "romfs.img", "Song.mp3", "ipa"] {
            XCTAssertFalse(CartoucheImportedFile.isForAGame(name), name)
        }
    }

    // MARK: Files opened one after the other

    private let quest = URL(fileURLWithPath: "/Files/Example Quest.ipa")
    private let racers = URL(fileURLWithPath: "/Files/Example Racers.ipa")

    /// One opened while a game installs was forgotten without a word.
    func testFilesOpenedComeInTheOrderTheyCame() {
        var files = CartoucheOpenedFiles()
        XCTAssertNil(files.next())
        files.add(quest, installing: true)
        files.add(racers, installing: true)
        XCTAssertEqual(files.waiting, [quest, racers])
        XCTAssertEqual(files.next(), quest)
        XCTAssertEqual(files.next(), racers)
        XCTAssertNil(files.next())
        XCTAssertEqual(files.waiting, [])
    }

    /// A player who opens the same file again, while it waits or installs,
    /// does not install it twice; once it is over, they do.
    func testTheSameFileOpenedAgainMeanwhileIsInstalledOnce() {
        var files = CartoucheOpenedFiles()
        files.add(quest, installing: false)
        files.add(quest, installing: false)
        XCTAssertEqual(files.waiting, [quest])
        XCTAssertEqual(files.next(), quest)
        files.add(quest, installing: true)
        XCTAssertEqual(files.waiting, [])
        files.add(quest, installing: false)
        XCTAssertEqual(files.waiting, [quest])
    }
}
