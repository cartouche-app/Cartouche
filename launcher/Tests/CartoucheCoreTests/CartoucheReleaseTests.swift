//
//  CartoucheReleaseTests.swift
//  CartoucheCoreTests
//
//  How Cartouche reads its own source (Sources/CartoucheRelease.swift) to
//  offer an update: the version SideStore would install, and versions
//  compared number by number.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheReleaseTests: XCTestCase {
    private let bundleIdentifier = "io.github.clabeuhtegrite.cartouche"

    private func source(_ versions: [[String: Any]], bundleIdentifier: String? = nil) throws -> Data {
        let app: [String: Any] = [
            "name": "Cartouche",
            "bundleIdentifier": bundleIdentifier ?? self.bundleIdentifier,
            "versions": versions,
        ]
        return try JSONSerialization.data(withJSONObject: ["name": "Cartouche", "apps": [app], "news": []])
    }

    private func version(_ version: String, minOS: String? = "15.0", maxOS: String? = nil) -> [String: Any] {
        var entry: [String: Any] = [
            "version": version,
            "date": "2026-11-06T17:12:50Z",
            "localizedDescription": "Cartouche \(version)",
            "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v\(version)/Cartouche-\(version).ipa",
            "size": 36_802_806,
            "sha256": String(repeating: "0", count: 64),
        ]
        if let minOS { entry["minOSVersion"] = minOS }
        if let maxOS { entry["maxOSVersion"] = maxOS }
        return entry
    }

    func testTheNewestVersionWinsWhateverTheOrder() throws {
        let data = try source([version("0.3.0"), version("0.10.0"), version("0.9.2")])
        let newest = try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1")
        XCTAssertEqual(newest, CartoucheRelease(version: "0.10.0", notes: "Cartouche 0.10.0", size: 36_802_806,
                                                sha256: String(repeating: "0", count: 64)))
    }

    func testAVersionForAnotherIOSIsLeftOut() throws {
        let data = try source([version("0.5.0", minOS: "27.0"), version("0.4.0", maxOS: "18.9"), version("0.3.0")])
        XCTAssertEqual(try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1")?.version, "0.3.0")
        XCTAssertEqual(try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "27.0")?.version, "0.5.0")
        XCTAssertEqual(try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "18.6.2")?.version, "0.4.0")
    }

    func testOnlyCartouchesOwnEntryCounts() throws {
        let data = try source([version("9.0.0")], bundleIdentifier: "com.example.other")
        XCTAssertNil(try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1"))
    }

    func testAVersionThatIsNotNumbersIsLeftOut() throws {
        let data = try source([version("1.0.0-beta"), version("0.3.0")])
        XCTAssertEqual(try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1")?.version, "0.3.0")
    }

    func testTheRepositorysSourceReads() throws {
        // The source the built-in SideStore reads, as main has it.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("app/sidestore-source.json")
        let data = try Data(contentsOf: url)
        let newest = try XCTUnwrap(CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1"))
        XCTAssertNotNil(CartoucheVersion.numbers(newest.version))
        XCTAssertFalse(newest.notes.isEmpty)
    }

    // MARK: The IPA for the player's own certificate

    /// What add_release.py adds to an entry since the version of November 15
    /// (app/scripts/own_certificate_ipa.py).
    private func withOwnCertificate(_ entry: [String: Any], url: String? = nil) -> [String: Any] {
        var entry = entry
        let version = entry["version"] as? String ?? ""
        entry["ownCertificateDownloadURL"] = url
            ?? "https://github.com/clabeuhtegrite/Cartouche/releases/download/v\(version)/Cartouche-\(version)-Own-Certificate.ipa"
        entry["ownCertificateSize"] = 36_102_400
        entry["ownCertificateSHA256"] = String(repeating: "1", count: 64)
        return entry
    }

    func testTheIPAForThePlayersOwnCertificateIsReadBesideTheIPA() throws {
        let data = try source([withOwnCertificate(version("0.13.0")), version("0.12.0")])
        let newest = try XCTUnwrap(CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1"))
        XCTAssertEqual(newest.version, "0.13.0")
        XCTAssertEqual(newest.size, 36_802_806, "the size is still the IPA's")
        // The source gives it under the repository's former owner; Cartouche
        // sends the player to the project's address (docs/decisions/203.md).
        XCTAssertEqual(newest.ownCertificateURL?.absoluteString,
                       "https://github.com/cartouche-app/Cartouche/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa")
        // A version from before has none.
        let older = try source([version("0.12.0")])
        XCTAssertNil(try CartoucheRelease.newest(in: older, bundleIdentifier: bundleIdentifier, systemVersion: "26.1")?.ownCertificateURL)
    }

    /// Cartouche sends the player to that address: only one of its
    /// releases on GitHub, over HTTPS.
    func testOnlyAReleaseOnGitHubIsOffered() throws {
        for url in ["http://github.com/clabeuhtegrite/Cartouche/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa",
                    "https://example.com/clabeuhtegrite/Cartouche/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa",
                    "https://github.com/someone/Cartouche/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa",
                    "https://github.com/cartouche-app/Cartouche-Fork/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa",
                    "https://github.com/cartouche-app/Cartouche/archive/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa",
                    "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.13.0/notes.txt",
                    "not an address"] {
            let data = try source([withOwnCertificate(version("0.13.0"), url: url)])
            let newest = try XCTUnwrap(CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1"))
            XCTAssertNil(newest.ownCertificateURL, url)
            XCTAssertEqual(newest.version, "0.13.0", "the version is still offered")
        }
    }

    /// The source gives the IPA under the repository's former owner as long
    /// as copies that take no other are out there, then under the
    /// project's: either is the project's release, at the project's own
    /// address (app/repository.env, docs/decisions/203.md).
    func testTheIPAForThePlayersOwnCertificateUnderEitherRepository() throws {
        let project = "https://github.com/cartouche-app/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0-Own-Certificate.ipa"
        for given in [project, "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0-Own-Certificate.ipa"] {
            XCTAssertEqual(CartoucheRelease.ownCertificateURL(given)?.absoluteString, project, given)
            let data = try source([withOwnCertificate(version("0.19.0"), url: given)])
            let newest = try XCTUnwrap(CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1"))
            XCTAssertEqual(newest.ownCertificateURL?.absoluteString, project, given)
        }
    }

    /// The IPA for the player's own certificate of a version, which a copy
    /// signed elsewhere offers to download: the Release workflow's name, on
    /// Cartouche's releases on GitHub, never for a version that is not
    /// numbers.
    func testTheIPAForThePlayersOwnCertificateOfAVersion() {
        XCTAssertEqual(CartoucheRelease.ownCertificateIPA(version: "0.13.0")?.absoluteString,
                       "https://github.com/cartouche-app/Cartouche/releases/download/v0.13.0/Cartouche-0.13.0-Own-Certificate.ipa")
        for version in ["", "0.13.0/../../x", "0.13 beta", "latest"] {
            XCTAssertNil(CartoucheRelease.ownCertificateIPA(version: version), version)
        }
    }

    /// The IPA for the player's own SideStore of a version, which that
    /// SideStore installs again over the copy it installed: the Release
    /// workflow's name, on Cartouche's releases on GitHub.
    func testTheIPAForThePlayersOwnSideStoreOfAVersion() {
        XCTAssertEqual(CartoucheRelease.playerSideStoreIPA(version: "0.19.1")?.absoluteString,
                       "https://github.com/cartouche-app/Cartouche/releases/download/v0.19.1/Cartouche-0.19.1-SideStore.ipa")
        for version in ["", "0.19.1/../../x", "0.19 beta", "latest"] {
            XCTAssertNil(CartoucheRelease.playerSideStoreIPA(version: version), version)
        }
    }

    /// The copies already installed, from 0.10 to 0.12, read the source
    /// with the entry of a version as they had it: the three new fields
    /// change nothing for them.
    func testCopiesFromBeforeReadTheNewEntries() throws {
        struct Source: Decodable {
            struct App: Decodable {
                let bundleIdentifier: String
                let versions: [Version]?
            }
            struct Version: Decodable {
                let version: String
                let localizedDescription: String?
                let size: Int64?
                let minOSVersion: String?
                let maxOSVersion: String?
            }
            let apps: [App]
        }
        let data = try source([withOwnCertificate(version("0.13.0")), version("0.12.0")])
        let read = try JSONDecoder().decode(Source.self, from: data)
        XCTAssertEqual(read.apps.first?.versions?.map(\.version), ["0.13.0", "0.12.0"])
        XCTAssertEqual(read.apps.first?.versions?.first?.size, 36_802_806)
    }

    // MARK: A version given to a share of the iPhones

    /// A version the Release workflow, or app/scripts/rollout.py, gives to
    /// a share of the iPhones reaches those whose number is below the
    /// share; the others see the version before it (docs/decisions/204.md).
    func testAVersionGivenToAShareReachesTheIPhonesBelowIt() throws {
        var partial = version("0.20.0")
        partial["rollout"] = 25
        let data = try source([partial, version("0.19.0")])
        func newest(_ draw: Int?) throws -> String? {
            try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: "26.1", draw: draw)?.version
        }
        XCTAssertEqual(try newest(0), "0.20.0")
        XCTAssertEqual(try newest(24), "0.20.0")
        XCTAssertEqual(try newest(25), "0.19.0")
        XCTAssertEqual(try newest(99), "0.19.0")
        // Without a number, as SideStore reads it: every version.
        XCTAssertEqual(try newest(nil), "0.20.0")
        // Held back at 0: no iPhone takes it.
        partial["rollout"] = 0
        let held = try source([partial, version("0.19.0")])
        XCTAssertEqual(try CartoucheRelease.newest(in: held, bundleIdentifier: bundleIdentifier, systemVersion: "26.1", draw: 0)?.version,
                       "0.19.0")
    }

    /// The number is drawn once and kept, so that the iPhone sees the same
    /// version each time it reads the source.
    func testTheIPhonesNumberIsDrawnOnceAndKept() throws {
        let suite = "CartoucheReleaseTests.rollout.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let drawn = CartoucheRelease.rolloutDraw(defaults)
        XCTAssertTrue((0 ..< 100).contains(drawn))
        for _ in 0 ..< 5 { XCTAssertEqual(CartoucheRelease.rolloutDraw(defaults), drawn) }
        // A number out of range is drawn again.
        defaults.set(150, forKey: CartoucheRelease.rolloutDrawKey)
        XCTAssertTrue((0 ..< 100).contains(CartoucheRelease.rolloutDraw(defaults)))
    }

    func testVersionsCompareNumberByNumber() {
        XCTAssertTrue(CartoucheVersion.isHigher("0.10.0", than: "0.9.9"))
        XCTAssertTrue(CartoucheVersion.isHigher("0.4.0", than: "0.3.0"))
        XCTAssertTrue(CartoucheVersion.isHigher("1.0", than: "0.99.99"))
        XCTAssertFalse(CartoucheVersion.isHigher("0.3.0", than: "0.3.0"))
        XCTAssertFalse(CartoucheVersion.isHigher("0.3", than: "0.3.0"))
        XCTAssertFalse(CartoucheVersion.isHigher("0.3.0", than: "0.4.0"))
        XCTAssertFalse(CartoucheVersion.isHigher("1.0.0-beta", than: "0.1.0"))
        XCTAssertFalse(CartoucheVersion.isHigher("0.1.0", than: "abc"))
        XCTAssertEqual(CartoucheVersion.numbers("26.1"), [26, 1])
        XCTAssertNil(CartoucheVersion.numbers("1..0"))
        XCTAssertNil(CartoucheVersion.numbers(""))
        XCTAssertNil(CartoucheVersion.numbers("+1.0"))
    }
}
