//
//  CartoucheReleaseSignatureTests.swift
//  CartoucheCoreTests
//
//  How Cartouche and Cartouche for Mac check the signatures of the project's
//  releases (Sources/CartoucheReleaseSignature.swift, docs/update-signing.md):
//  against the signatures every checker of the project agrees on,
//  app/update-signing-vectors.json, with the backup key beside the key, and
//  with the rule for a release without one.
//

import CryptoKit
import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheReleaseSignatureTests: XCTestCase {
    private struct Vectors: Decodable {
        struct Message: Decodable {
            let name: String
            let sha256: String
            let text: String
        }

        struct Case: Decodable {
            let why: String
            let name: String
            let sha256: String
            let signature: String
            let valid: Bool
        }

        let key: String
        let backupKey: String
        let message: Message
        let cases: [Case]
        let backupCases: [Case]
    }

    /// RFC 8032's first test key, whose public half the vectors give: never
    /// the project's.
    private static let testSeed = Data([
        0x9d, 0x61, 0xb1, 0x9d, 0xef, 0xfd, 0x5a, 0x60, 0xba, 0x84, 0x4a, 0xf4, 0x92, 0xec, 0x2c, 0xc4,
        0x44, 0x49, 0xc5, 0x69, 0x7b, 0x32, 0x69, 0x19, 0x70, 0x3b, 0xac, 0x03, 0x1c, 0xae, 0x7f, 0x60,
    ])

    /// The signature of NAME and SHA256 by the test key, in base64.
    private func signature(_ name: String, _ sha256: String) throws -> String {
        let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Self.testSeed)
        return try key.signature(for: XCTUnwrap(CartoucheReleaseSignature.message(name: name, sha256: sha256))).base64EncodedString()
    }

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func vectors() throws -> Vectors {
        try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: Self.root.appendingPathComponent("app/update-signing-vectors.json")))
    }

    func testTheMessageIsTheOneEveryCheckerBuilds() throws {
        let vectors = try vectors()
        XCTAssertEqual(CartoucheReleaseSignature.message(name: vectors.message.name, sha256: vectors.message.sha256),
                       Data(vectors.message.text.utf8))
    }

    func testEverySignatureChecksAsTheVectorsSay() throws {
        let vectors = try vectors()
        for given in vectors.cases {
            XCTAssertEqual(CartoucheReleaseSignature.isValid(name: given.name, sha256: given.sha256, signature: given.signature,
                                                             key: vectors.key), given.valid, given.why)
            // The backup key takes nothing more.
            XCTAssertEqual(CartoucheReleaseSignature.check(name: given.name, sha256: given.sha256, signature: given.signature,
                                                           keys: [vectors.key, vectors.backupKey], rule: .require) == .signed,
                           given.valid, given.why)
        }
    }

    func testASignatureOfTheBackupKeyIsTakenBesideTheKey() throws {
        let vectors = try vectors()
        XCTAssertTrue(vectors.backupCases.contains { $0.valid })
        for given in vectors.backupCases {
            for keys in [[vectors.key, vectors.backupKey], [vectors.backupKey, vectors.key]] {
                XCTAssertEqual(CartoucheReleaseSignature.check(name: given.name, sha256: given.sha256, signature: given.signature,
                                                               keys: keys, rule: .require) == .signed, given.valid, given.why)
            }
            // A copy built without the backup key takes none of them.
            XCTAssertEqual(CartoucheReleaseSignature.check(name: given.name, sha256: given.sha256, signature: given.signature,
                                                           keys: [vectors.key], rule: .require), .refused(.wrong), given.why)
        }
        let signed = try XCTUnwrap(vectors.backupCases.first { $0.name == "Cartouche-0.24.0.ipa" && $0.valid })
        let release = CartoucheRelease(version: "0.24.0", notes: "", size: 1, sha256: signed.sha256, signature: signed.signature)
        XCTAssertEqual(release.signatureCheck(for: .builtIn, keys: [vectors.key, vectors.backupKey], rule: .require), .signed)
        XCTAssertEqual(release.signatureCheck(for: .builtIn, keys: [vectors.key], rule: .require), .refused(.wrong))
    }

    func testOnlyAPublishedNameAndALowercaseSHA256() {
        let sha = String(repeating: "a", count: 64)
        for name in ["", "../Cartouche.ipa", "Cartouche/0.19.0.ipa", "Cartouche 0.19.0.ipa", "Cartouche.ipa\n", ".hidden", "Cartouche-é.ipa"] {
            XCTAssertNil(CartoucheReleaseSignature.message(name: name, sha256: sha), name)
        }
        for sha256 in ["", String(repeating: "A", count: 64), String(repeating: "a", count: 63), String(repeating: "g", count: 64)] {
            XCTAssertNil(CartoucheReleaseSignature.message(name: "Cartouche-0.19.0.ipa", sha256: sha256), sha256)
        }
    }

    func testARuleSaysWhatToDoWithoutASignature() throws {
        let vectors = try vectors()
        let signed = try XCTUnwrap(vectors.cases.first { $0.valid })
        let wrong = try XCTUnwrap(vectors.cases.first { !$0.valid && $0.signature.count == 88 })
        for rule in [CartoucheReleaseSignature.Rule.accept, .require] {
            XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: signed.signature,
                                                           key: vectors.key, rule: rule), .signed)
            // A signature that is there must be right, whatever the rule.
            XCTAssertEqual(CartoucheReleaseSignature.check(name: wrong.name, sha256: wrong.sha256, signature: wrong.signature,
                                                           key: vectors.key, rule: rule), .refused(.wrong), wrong.why)
            XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: nil, signature: signed.signature,
                                                           key: vectors.key, rule: rule), .refused(.malformed))
            XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: signed.signature,
                                                           key: nil, rule: rule), .refused(.noKey))
            XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: signed.signature,
                                                           keys: ["not a key"], rule: rule), .refused(.noKey))
        }
        XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: nil,
                                                       key: vectors.key, rule: .accept), .unsigned)
        XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: "",
                                                       key: vectors.key, rule: .accept), .unsigned)
        XCTAssertEqual(CartoucheReleaseSignature.check(name: signed.name, sha256: signed.sha256, signature: nil,
                                                       key: vectors.key, rule: .require), .refused(.missing))
    }

    func testTheSettingsComeFromTheInfoPlist() {
        let key = String(repeating: "A", count: 43) + "="
        let backup = String(repeating: "B", count: 43) + "="
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateKey": key, "CartoucheUpdateSignatures": "accept"]).keys, [key])
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateBackupKey": backup, "CartoucheUpdateKey": key]).keys, [key, backup])
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateSignatures": "accept"]).rule, .accept)
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateSignatures": "require"]).rule, .require)
        // Anything else requires one.
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateSignatures": "Accept"]).rule, .require)
        XCTAssertEqual(CartoucheReleaseSignature.settings(nil).rule, .require)
        XCTAssertEqual(CartoucheReleaseSignature.settings(["CartoucheUpdateKey": "", "CartoucheUpdateBackupKey": ""]).keys, [])
    }

    func testTheRepositoryBuildsTheAppsWithTheKeysAndARule() throws {
        let text = try String(contentsOf: Self.root.appendingPathComponent("app/update-signing.env"), encoding: .utf8)
        let names = ["CARTOUCHE_UPDATE_KEY": CartoucheReleaseSignature.keyInfoKey,
                     "CARTOUCHE_UPDATE_BACKUP_KEY": CartoucheReleaseSignature.backupKeyInfoKey,
                     "CARTOUCHE_UPDATE_SIGNATURES": CartoucheReleaseSignature.ruleInfoKey]
        var settings: [String: Any] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("#") && line.contains("=") {
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            settings[names[name] ?? name] = value
        }
        let (keys, _) = CartoucheReleaseSignature.settings(settings)
        XCTAssertEqual(keys.count, 2, "app/update-signing.env gives the key and the backup key")
        for key in keys {
            XCTAssertEqual(Data(base64Encoded: key)?.count, 32)
        }
        XCTAssertNotEqual(keys.first, keys.last, "a backup that is the key backs nothing up")
        let vectors = try vectors()
        XCTAssertFalse(keys.contains(vectors.key) || keys.contains(vectors.backupKey), "the vectors' keys are public")
        XCTAssertTrue(["accept", "require"].contains(settings["CartoucheUpdateSignatures"] as? String))
    }

    // MARK: A version's IPAs

    func testEachInstallChecksTheIPAItTakes() throws {
        let vectors = try vectors()
        let signed = try XCTUnwrap(vectors.cases.first { $0.name == "Cartouche-0.19.0.ipa" && $0.valid })
        let release = CartoucheRelease(version: "0.19.0", notes: "", size: 1, sha256: signed.sha256, signature: signed.signature)
        XCTAssertEqual(release.signatureCheck(for: .builtIn, keys: [vectors.key], rule: .require), .signed)
        // The IPA's signature never passes for the other IPAs of the version,
        // which are published, and signed, under their own names.
        XCTAssertEqual(release.signatureCheck(for: .playerSideStore, keys: [vectors.key], rule: .require), .refused(.wrong))
        XCTAssertEqual(release.signatureCheck(for: .ownCertificate, keys: [vectors.key], rule: .require), .refused(.missing))
        XCTAssertEqual(release.signatureCheck(for: .ownCertificate, keys: [vectors.key], rule: .accept), .unsigned)
        // Nor for another version.
        let later = CartoucheRelease(version: "0.20.0", notes: "", size: 1, sha256: signed.sha256, signature: signed.signature)
        XCTAssertEqual(later.signatureCheck(for: .builtIn, keys: [vectors.key], rule: .accept), .refused(.wrong))
        XCTAssertEqual(CartoucheRelease.ipaName(version: "0.19.0", for: .builtIn), "Cartouche-0.19.0.ipa")
        XCTAssertEqual(CartoucheRelease.ipaName(version: "0.19.0", for: .playerSideStore), "Cartouche-0.19.0-SideStore.ipa")
        XCTAssertEqual(CartoucheRelease.ipaName(version: "0.19.0", for: .ownCertificate), "Cartouche-0.19.0-Own-Certificate.ipa")
    }

    func testTheTestKeyIsTheVectorsKey() throws {
        let vectors = try vectors()
        let sha = String(repeating: "c", count: 64)
        XCTAssertTrue(CartoucheReleaseSignature.isValid(name: "Cartouche-0.19.0.ipa", sha256: sha,
                                                        signature: try signature("Cartouche-0.19.0.ipa", sha), key: vectors.key))
    }

    func testTheIPAForThePlayersOwnCertificateIsTheOneItsSignatureNames() throws {
        let vectors = try vectors()
        let sha = String(repeating: "d", count: 64)
        let name = "Cartouche-0.19.0-Own-Certificate.ipa"
        let base = "https://github.com/clabeuhtegrite/Cartouche/releases/download/"
        var release = CartoucheRelease(version: "0.19.0", notes: "", size: 1,
                                       ownCertificateURL: URL(string: base + "v0.19.0/" + name),
                                       ownCertificateSHA256: sha, ownCertificateSignature: try signature(name, sha))
        XCTAssertEqual(release.signatureCheck(for: .ownCertificate, keys: [vectors.key], rule: .require), .signed)
        // The player's browser checks no SHA-256: a signed entry that sends it
        // to another file is refused.
        release.ownCertificateURL = URL(string: base + "v0.18.0/Cartouche-0.18.0-Own-Certificate.ipa")
        XCTAssertEqual(release.signatureCheck(for: .ownCertificate, keys: [vectors.key], rule: .accept), .refused(.wrong))
    }

    func testEachSigningModeTakesItsIPA() {
        XCTAssertEqual(CartoucheRelease.Install(.account), .builtIn)
        XCTAssertEqual(CartoucheRelease.Install(.sideStore), .playerSideStore)
        XCTAssertEqual(CartoucheRelease.Install(.installer), .ownCertificate)
        XCTAssertEqual(CartoucheRelease.Install(.iPhone), .ownCertificate)
    }

    // MARK: What the built-in SideStore installs

    func testCartoucheLeavesTheBuiltInSideStoreTheVersionAndTheSHA256ItChecked() throws {
        let sha = String(repeating: "e", count: 64)
        let own = String(repeating: "f", count: 64)
        let release = CartoucheRelease(version: "0.19.0", notes: "", size: 1, sha256: sha, ownCertificateSHA256: own)
        let written = try XCTUnwrap(release.expectation(for: .builtIn, at: Date(timeIntervalSince1970: 1_762_880_000)))
        XCTAssertEqual(String(decoding: written, as: UTF8.self), #"{"date":1762880000,"sha256":"\#(sha)","version":"0.19.0"}"#)
        XCTAssertEqual(CartoucheRelease.expectationAccount, "cartouche.expectedUpdate")
        let player = try XCTUnwrap(release.expectation(for: .playerSideStore, at: Date(timeIntervalSince1970: 0)))
        XCTAssertTrue(String(decoding: player, as: UTF8.self).contains(sha))
        // Without a SHA-256 SideStore could check, it installs nothing.
        XCTAssertNil(CartoucheRelease(version: "0.19.0", notes: "", size: 1).expectation(for: .builtIn))
        XCTAssertNil(CartoucheRelease(version: "0.19.0", notes: "", size: 1, sha256: sha.uppercased()).expectation(for: .builtIn))
    }

    func testARefusalIsMeasuredByItsNames() {
        XCTAssertEqual(CartoucheRelease.signatureFailure(.wrong, install: .playerSideStore, stage: "source").fields, [
            "cause": .text("signature"), "stage": .text("source"), "refusal": .text("wrong"), "install": .text("playerSideStore"),
        ])
    }

    func testTheBuiltInSideStoresRefusalsAreTheSignatureCause() throws {
        let now = Date(timeIntervalSince1970: 1_762_880_000)
        for kind in ["noExpectedUpdate", "unexpectedVersion", "unexpectedFile"] {
            let written = #"{"version": 1, "action": "update", "ok": false, "date": 1762880000, "family": "cartouche", "kind": "\#(kind)"}"#
            let outcome = try XCTUnwrap(CartoucheSideStoreOutcome(data: Data(written.utf8), expecting: .update, now: now))
            XCTAssertEqual(outcome.cause, .signature, kind)
        }
    }

    func testTheSourceGivesEachIPAsSignature() throws {
        let entry: [String: Any] = [
            "version": "0.19.0", "downloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
            "size": 1, "sha256": String(repeating: "1", count: 64), "signature": "c2ln",
            "ownCertificateDownloadURL": "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0-Own-Certificate.ipa",
            "ownCertificateSHA256": String(repeating: "2", count: 64), "ownCertificateSignature": "b3du",
        ]
        let app: [String: Any] = ["bundleIdentifier": "io.github.clabeuhtegrite.cartouche", "versions": [entry]]
        let data = try JSONSerialization.data(withJSONObject: ["apps": [app]])
        let release = try XCTUnwrap(CartoucheRelease.newest(in: data, bundleIdentifier: "io.github.clabeuhtegrite.cartouche",
                                                            systemVersion: "26.1"))
        XCTAssertEqual(release.sha256, String(repeating: "1", count: 64))
        XCTAssertEqual(release.signature, "c2ln")
        XCTAssertEqual(release.ownCertificateSHA256, String(repeating: "2", count: 64))
        XCTAssertEqual(release.ownCertificateSignature, "b3du")
    }
}
