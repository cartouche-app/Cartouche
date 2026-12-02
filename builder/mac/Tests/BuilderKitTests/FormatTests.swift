//
//  FormatTests.swift
//  BuilderKitTests
//
//  Sizes, durations and percentages as the app writes them, in English,
//  French, Spanish and German (Format.swift, L10n.swift).
//

import Foundation
import XCTest
@testable import BuilderKit

final class FormatTests: XCTestCase {
    override func tearDown() {
        L10n.use("")
    }

    func testInEnglish() {
        L10n.use("en")
        XCTAssertEqual(tr("common.library", "Library"), "Library")
        XCTAssertEqual(L10n.code, "en")
        XCTAssertEqual(Format.size(999), "999 bytes")
        XCTAssertEqual(Format.size(1_234_567), "1.23 MB")
        XCTAssertEqual(Format.size(15_800_000_000), "15.8 GB")
        XCTAssertEqual(Format.size(512_000_000_000), "512 GB")
        XCTAssertEqual(Format.percent(0.684), "68%")
        XCTAssertEqual(Format.percent(1.4), "100%")
    }

    func testInFrench() {
        L10n.use("fr")
        XCTAssertEqual(tr("common.library", "Library"), "Bibliothèque")
        XCTAssertEqual(L10n.code, "fr")
        XCTAssertEqual(Format.size(15_800_000_000), "15,8 Go")
        XCTAssertEqual(Format.size(999), "999 o")
        XCTAssertEqual(Format.percent(0.684), "68 %")
        // The time a game started, on this Mac's clock.
        let started = Calendar.current.date(bySettingHour: 18, minute: 2, second: 0, of: Date())!
        XCTAssertEqual(Format.clock(started), "18:02")
    }

    func testInSpanishAndGerman() {
        L10n.use("es")
        XCTAssertEqual(tr("common.library", "Library"), "Biblioteca")
        XCTAssertEqual(L10n.code, "es")
        XCTAssertEqual(Format.size(15_800_000_000), "15,8 GB")
        XCTAssertEqual(Format.size(999), "999 bytes")
        XCTAssertEqual(Format.percent(0.684), "68 %")
        XCTAssertEqual(DiskSpace.amount(400_000_000), "0,4 GB")
        L10n.use("de")
        XCTAssertEqual(tr("common.library", "Library"), "Bibliothek")
        XCTAssertEqual(Format.size(15_800_000_000), "15,8 GB")
        XCTAssertEqual(Format.size(999), "999 Byte")
        XCTAssertEqual(Format.percent(0.684), "68 %")
        XCTAssertEqual(UnbuiltGames.hoursText(4.7), "4,7")
    }

    /// The Mac's language, as the app speaks it: English for any other.
    func testTextsWithValues() {
        L10n.use("en")
        XCTAssertEqual(trf("library.games", "%@ games", "12"), "12 games")
        L10n.use("fr")
        XCTAssertEqual(trf("library.games", "%@ games", "12"), "12 jeux")
        // Values by their place, which a language may put in another order.
        XCTAssertEqual(trf("missing.text", "%2$@ then %1$@", "first", "second"), "second then first")
    }

    func testATextTheCatalogLacksIsInEnglish() {
        L10n.use("de")
        XCTAssertEqual(tr("missing.text", "Missing"), "Missing")
        XCTAssertEqual(trf("missing.text", "%@ missing", "3"), "3 missing")
    }

    func testTheCatalogsTexts() {
        let catalog = Data(#"""
        {"sourceLanguage" : "en", "strings" : {"a.b" : {"extractionState" : "manual", "localizations" : {
        "en" : {"stringUnit" : {"state" : "translated", "value" : "Library"}},
        "fr" : {"stringUnit" : {"state" : "translated", "value" : "Bibliothèque"}}}}}, "version" : "1.0"}
        """#.utf8)
        XCTAssertEqual(L10n.texts(ofCatalog: catalog), ["a.b": ["en": "Library", "fr": "Bibliothèque"]])
        XCTAssertEqual(L10n.texts(ofCatalog: Data("{}".utf8)), [:])
    }

    func testTheMacsLanguage() {
        XCTAssertEqual(L10n.language(of: "fr-CA"), "fr")
        XCTAssertEqual(L10n.language(of: "es-419"), "es")
        XCTAssertEqual(L10n.language(of: "de-CH"), "de")
        XCTAssertEqual(L10n.language(of: "en-GB"), "en")
        XCTAssertEqual(L10n.language(of: "it-IT"), "en")
        XCTAssertEqual(L10n.language(of: "zh-Hans"), "en")
        // A language the settings do not offer is the Mac's.
        L10n.use("it")
        XCTAssertEqual(L10n.chosen, "")
        XCTAssertEqual(L10n.code, L10n.systemLanguage)
    }

    func testDurationsAndTimes() {
        XCTAssertEqual(Format.duration(4576), "1 h 16 min")
        XCTAssertEqual(Format.duration(3600), "1 h")
        XCTAssertEqual(Format.duration(272), "4 min 32 s")
        XCTAssertEqual(Format.duration(720), "12 min")
        XCTAssertEqual(Format.duration(45), "45 s")
        XCTAssertEqual(Format.duration(-3), "0 s")
        XCTAssertEqual(Format.time(hour: 3, minute: 30), "03:30")
    }

    func testDates() {
        XCTAssertNotNil(ISODate.parse("2026-11-10T07:06:00+00:00"))
        XCTAssertNotNil(ISODate.parse("2026-11-10T07:06:00.123+00:00"))
        XCTAssertNil(ISODate.parse("yesterday"))
        L10n.use("en")
        let now = Date()
        XCTAssertEqual(Format.relative(now.addingTimeInterval(-20), now: now), "just now")
    }
}
