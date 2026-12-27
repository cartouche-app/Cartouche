//
//  UpdateNoticeTests.swift
//  BuilderKitTests
//
//  What the window says of the app's own update, on the line at its bottom
//  (UpdateNotice.swift, decision 252): nothing before it is ready, then what
//  it waits for, in the player's language; and, once the player closed it,
//  nothing more until the next day or a newer version.
//

import Foundation
import XCTest
@testable import BuilderKit

final class UpdateNoticeTests: XCTestCase {
    private func release(_ version: String) -> BuilderRelease {
        let page = URL(string: "https://github.com/cartouche-app/Cartouche/releases/tag/builder-v\(version)")!
        let image = URL(string: "https://github.com/cartouche-app/Cartouche/releases/download/builder-v\(version)/Cartouche-Builder-\(version).dmg")!
        return BuilderRelease(version: version, tag: "builder-v\(version)", notes: "", page: page, image: image,
                              checksum: image.appendingPathExtension("sha256"), size: 1)
    }

    /// An updater of the app in FOLDER, as an installed copy's.
    @MainActor
    private func updater(in folder: URL) -> Updater {
        Updater(app: folder.appendingPathComponent("Cartouche.app"), version: "0.16.0", identifier: Updater.identifier,
                folder: folder.appendingPathComponent("Updates"), enabled: true)
    }

    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func testTheWindowSaysAnUpdateOnlyOnceItIsReady() {
        let update = release("0.17.0")
        func notice(_ state: Updater.State) -> UpdateNotice? {
            UpdateNotice(state, closed: nil, building: false, asksPassword: false)
        }
        // Its downloading, its failures and the updates the player installs
        // by hand stay in the settings.
        for state: Updater.State in [.idle, .upToDate, .checking, .available(update), .downloading(update), .failed("GitHub answered 500.")] {
            XCTAssertNil(notice(state), "\(state)")
        }
        XCTAssertEqual(notice(.ready(update)), .ready(update, .quitting))
        XCTAssertEqual(notice(.installing), .installing)
    }

    @MainActor
    func testItSaysWhatTheUpdateWaitsFor() throws {
        let update = release("0.17.0")
        let folder = folder()
        let updater = updater(in: folder)
        XCTAssertNil(updater.notice)
        updater.preview(.ready(update))
        // A folder the app may not write in, as Applications for a standard
        // account: it does not install as the app quits.
        XCTAssertFalse(updater.installsAtQuit)
        XCTAssertEqual(updater.notice, .ready(update, .restart))

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertTrue(updater.installsAtQuit)
        XCTAssertEqual(updater.notice, .ready(update, .quitting))

        var building = true
        updater.isBuilding = { building }
        XCTAssertFalse(updater.installsAtQuit)
        XCTAssertEqual(updater.notice, .ready(update, .build))
        building = false
        XCTAssertEqual(updater.notice, .ready(update, .quitting))
    }

    @MainActor
    func testTheLineThePlayerClosedIsBackTheNextDayOrWithANewerVersion() throws {
        let update = release("0.17.0")
        let folder = folder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let updater = updater(in: folder)
        let closed = Date(timeIntervalSince1970: 1_800_000_000)
        // No update ready: nothing to close.
        updater.closeLine(at: closed)
        updater.preview(.ready(update))
        XCTAssertNotNil(updater.notice)

        updater.closeLine(at: closed)
        XCTAssertNil(updater.notice)
        XCTAssertTrue(updater.installsAtQuit, "closed, the update still goes in place as the app quits")
        updater.bringBackLine(at: closed.addingTimeInterval(23 * 3600))
        XCTAssertNil(updater.notice)
        updater.bringBackLine(at: closed.addingTimeInterval(24 * 3600))
        XCTAssertEqual(updater.notice, .ready(update, .quitting))

        updater.closeLine(at: closed)
        updater.preview(.installing)
        XCTAssertEqual(updater.notice, .installing, "asked for elsewhere, its installation is said")
        let newer = release("0.18.0")
        updater.preview(.ready(newer))
        XCTAssertEqual(updater.notice, .ready(newer, .quitting))
    }

    func testItsWordsNameTheVersionInEachLanguage() {
        defer { L10n.use("") }
        let update = release("0.17.0")
        let said: [String: String] = [
            "en": "Version 0.17.0 is ready: it installs when you quit the app.",
            "fr": "La version 0.17.0 est prête\u{A0}: elle s’installe quand vous quittez l’app.",
            "es": "La versión 0.17.0 está lista: se instala cuando salgas de la app.",
            "de": "Version 0.17.0 ist bereit: Sie wird installiert, wenn du die App beendest.",
        ]
        for language in L10n.languages {
            L10n.use(language)
            XCTAssertEqual(UpdateNotice.ready(update, .quitting).words, said[language])
            let others = [UpdateNotice.ready(update, .restart), .ready(update, .build)].map(\.words)
            for words in others { XCTAssertTrue(words.contains("0.17.0"), words) }
            XCTAssertEqual(Set(others + [said[language], UpdateNotice.installing.words]).count, 4)
        }
    }
}
