//
//  UpdaterSignatureTests.swift
//  BuilderKitTests
//
//  The signature of the app's updates (Updater.swift,
//  docs/update-signing.md): the disk image's signature, <image>.sig, read
//  beside it in GitHub's release, and checked with the project's key and
//  backup key before the disk image downloads, under the rule the app was
//  built with.
//

import CartoucheCore
import CryptoKit
import Foundation
import XCTest
@testable import BuilderKit

final class UpdaterSignatureTests: XCTestCase {
    /// RFC 8032's first test key: never the project's.
    private static let testSeed = Data([
        0x9d, 0x61, 0xb1, 0x9d, 0xef, 0xfd, 0x5a, 0x60, 0xba, 0x84, 0x4a, 0xf4, 0x92, 0xec, 0x2c, 0xc4,
        0x44, 0x49, 0xc5, 0x69, 0x7b, 0x32, 0x69, 0x19, 0x70, 0x3b, 0xac, 0x03, 0x1c, 0xae, 0x7f, 0x60,
    ])
    /// RFC 8032's third test key, the vectors' backup key: never the
    /// project's.
    private static let backupSeed = Data([
        0xc5, 0xaa, 0x8d, 0xf4, 0x3f, 0x9f, 0x83, 0x7b, 0xed, 0xb7, 0x44, 0x2f, 0x31, 0xdc, 0xb7, 0xb1,
        0x66, 0xd3, 0x85, 0x35, 0x07, 0x6f, 0x09, 0x4b, 0x85, 0xce, 0x3a, 0x2e, 0x0b, 0x44, 0x58, 0xf7,
    ])
    private static let repository = "https://github.com/\(BuilderReleases.repository)"
    private static let sha = String(repeating: "a", count: 64)

    private var key: String {
        // The vectors' key (app/update-signing-vectors.json).
        (try! Curve25519.Signing.PrivateKey(rawRepresentation: Self.testSeed)).publicKey.rawRepresentation.base64EncodedString()
    }

    private var backupKey: String {
        (try! Curve25519.Signing.PrivateKey(rawRepresentation: Self.backupSeed)).publicKey.rawRepresentation.base64EncodedString()
    }

    private func signature(_ name: String, _ sha256: String, seed: Data = UpdaterSignatureTests.testSeed) throws -> String {
        let key = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
        return try key.signature(for: XCTUnwrap(CartoucheReleaseSignature.message(name: name, sha256: sha256))).base64EncodedString()
    }

    private func release(_ version: String, signed: Bool) -> BuilderRelease {
        let download = "\(Self.repository)/releases/download/builder-v\(version)/"
        let name = BuilderReleases.imageName(version)
        return BuilderRelease(version: version, tag: "builder-v\(version)", notes: "", page: URL(string: Self.repository)!,
                              image: URL(string: download + name)!, checksum: URL(string: download + name + ".sha256")!,
                              size: 1_000, signature: signed ? URL(string: download + name + ".sig")! : nil)
    }

    override func tearDown() {
        FakeGitHub.serve([:])
    }

    func testTheReleaseGivesItsDiskImagesSignature() throws {
        func answer(_ files: [String]) throws -> Data {
            try JSONSerialization.data(withJSONObject: [[
                "tag_name": "builder-v0.12.0", "draft": false, "prerelease": false, "body": "",
                "html_url": "\(Self.repository)/releases/tag/builder-v0.12.0",
                "assets": files.map { ["name": $0, "browser_download_url": "\(Self.repository)/releases/download/builder-v0.12.0/\($0)", "size": 9] },
            ]])
        }
        let image = "Cartouche-Builder-0.12.0.dmg"
        let signed = try XCTUnwrap(BuilderReleases.newest(in: answer([image, image + ".sha256", image + ".sig"])))
        XCTAssertEqual(signed.signature?.absoluteString, "\(Self.repository)/releases/download/builder-v0.12.0/\(image).sig")
        let unsigned = try XCTUnwrap(BuilderReleases.newest(in: answer([image, image + ".sha256"])))
        XCTAssertNil(unsigned.signature)
    }

    func testASignatureByTheProjectsKeyIsTaken() async throws {
        let release = release("0.12.0", signed: true)
        FakeGitHub.serve([release.signature!.absoluteString: .init(body: Data((try signature(BuilderReleases.imageName("0.12.0"), Self.sha) + "\n").utf8))])
        for rule in [CartoucheReleaseSignature.Rule.accept, .require] {
            try await Updater.checkSignature(of: release, sha256: Self.sha, keys: [key], rule: rule, session: FakeGitHub.session())
        }
    }

    func testASignatureByTheBackupKeyIsTakenBesideTheKey() async throws {
        let release = release("0.12.0", signed: true)
        let signed = try signature(BuilderReleases.imageName("0.12.0"), Self.sha, seed: Self.backupSeed)
        FakeGitHub.serve([release.signature!.absoluteString: .init(body: Data((signed + "\n").utf8))])
        try await Updater.checkSignature(of: release, sha256: Self.sha, keys: [key, backupKey], rule: .require,
                                         session: FakeGitHub.session())
        // A copy built without the backup key refuses it.
        await assertRefused(release, rule: .require, as: .wrong)
    }

    func testASignatureThatIsNotTheProjectsKeysForThisFileIsRefused() async throws {
        let release = release("0.12.0", signed: true)
        // The signature of another version's disk image, or of another file.
        for signed in [try signature(BuilderReleases.imageName("0.11.0"), Self.sha),
                       try signature(BuilderReleases.imageName("0.12.0"), String(repeating: "b", count: 64))] {
            FakeGitHub.serve([release.signature!.absoluteString: .init(body: Data(signed.utf8))])
            await assertRefused(release, rule: .accept, as: .wrong)
        }
        FakeGitHub.serve([release.signature!.absoluteString: .init(body: Data("not a signature".utf8))])
        await assertRefused(release, rule: .accept, as: .malformed)
    }

    func testTheRuleSaysWhatToDoWithoutASignature() async throws {
        let release = release("0.12.0", signed: false)
        try await Updater.checkSignature(of: release, sha256: Self.sha, keys: [key], rule: .accept, session: FakeGitHub.session())
        await assertRefused(release, rule: .require, as: .missing)
    }

    @MainActor
    func testARefusedSignatureDownloadsNoDiskImage() async throws {
        let release = release("0.12.0", signed: true)
        FakeGitHub.serve([
            release.checksum.absoluteString: .init(body: Data("\(Self.sha)  \(BuilderReleases.imageName("0.12.0"))\n".utf8)),
            release.signature!.absoluteString: .init(body: Data(try signature(BuilderReleases.imageName("0.11.0"), Self.sha).utf8)),
            release.image.absoluteString: .init(body: Data("disk image".utf8)),
        ])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cartouche-signature-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let updater = Updater(app: folder.appendingPathComponent("Applications/Cartouche.app"), version: "0.11.0",
                              identifier: Updater.identifier, folder: folder.appendingPathComponent("Updates"), enabled: true,
                              session: FakeGitHub.session(), signing: ([key, backupKey], .require))
        var reported: Error?
        updater.failed = { reported = $0 }
        await updater.download(release)
        guard case .failed = updater.state else { return XCTFail("the update went on: \(updater.state)") }
        XCTAssertEqual((reported as? UpdateSignatureError)?.refusal, .wrong)
        XCTAssertEqual((reported as NSError?)?.domain, "BuilderKit.UpdateSignature")
        // Its report: what the player reads, and the refusal's code.
        XCTAssertEqual(updater.problem?.message, reported?.localizedDescription)
        XCTAssertEqual(updater.problem?.facts, [BuilderProblem.Fact("error", BuilderTelemetry.codes(of: UpdateSignatureError(.wrong)))])
        XCTAssertFalse(FakeGitHub.addresses.contains(release.image.absoluteString), "the disk image downloaded: \(FakeGitHub.addresses)")
    }

    func testTheAppIsBuiltWithTheKeyAndTheRule() throws {
        let bundle = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("bundle.sh"), encoding: .utf8)
        XCTAssertTrue(bundle.contains("<key>\(CartoucheReleaseSignature.keyInfoKey)</key>"))
        XCTAssertTrue(bundle.contains("<key>\(CartoucheReleaseSignature.backupKeyInfoKey)</key>"))
        XCTAssertTrue(bundle.contains("<key>\(CartoucheReleaseSignature.ruleInfoKey)</key>"))
        XCTAssertTrue(bundle.contains("app/update-signing.env"))
    }

    private func assertRefused(_ release: BuilderRelease, rule: CartoucheReleaseSignature.Rule,
                               as refusal: CartoucheReleaseSignature.Refusal, line: UInt = #line) async {
        do {
            try await Updater.checkSignature(of: release, sha256: Self.sha, keys: [key], rule: rule, session: FakeGitHub.session())
            XCTFail("taken", line: line)
        } catch let error as UpdateSignatureError {
            XCTAssertEqual(error.refusal, refusal, line: line)
        } catch {
            XCTFail("\(error)", line: line)
        }
    }
}
