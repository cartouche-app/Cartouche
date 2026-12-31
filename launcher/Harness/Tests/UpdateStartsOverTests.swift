//
//  UpdateStartsOverTests.swift
//  CartoucheHarnessTests
//
//  An update that LiveContainer's bridge never found LiveProcess for, asked
//  five times: up to 0.26.0, it failed there, with LiveContainer's words,
//  and the player started it again, which went through most times. Now it
//  starts over by itself, once, whole (CartoucheUpdates.swift, decision
//  273). The source is the harness's (HarnessNetwork), and SideStore's
//  update the harness's too (HarnessUpdate).
//

import Combine
import XCTest
@testable import CartoucheHarness

final class UpdateStartsOverTests: HarnessCase {
    private static let version = "999.0.0"
    /// "Cartouche-999.0.0.ipa" with this SHA-256, signed with RFC 8032's
    /// first test key (app/update-signing-vectors.json), whose public half
    /// the harness's Info.plist gives.
    private static let sha256 = "dd1b96200baad48520d1420e81500d7acc51f04791a2b8ec1922ed54f13c5061"
    private static let signature = "VWTG5LS5nXqBJA7wfoIeDILaNMkISQ5tXUM8e3hf3Rg9vqxrsb83vxbFkJ30aVJSagPopqIW9X4o0ChwHK8QCg=="
    private static let addresses = ["source.harness.invalid", "second.harness.invalid"]

    private var updates: CartoucheUpdates { CartoucheUpdates.shared }
    private let waits = CartoucheBridgeRetry.waits

    override func setUp() async throws {
        try await super.setUp()
        XCTAssertEqual(waits, [2, 4, 8, 16], "five calls, over 30 seconds")
        CartoucheBridgeRetry.waits = [0.1, 0.1, 0.1, 0.1]
        // The version on offer.
        answer(source: Self.source(listing: #"{"version": "\#(Self.version)", "sha256": "\#(Self.sha256)", "signature": "\#(Self.signature)"}"#))
        try await readTheSource()
        XCTAssertNil(updates.checkProblem)
        XCTAssertEqual(updates.available?.version, Self.version)
    }

    override func tearDown() async throws {
        CartoucheBridgeRetry.waits = waits
        HarnessLC.cartoucheInFront = true
        HarnessLC.liveProcessFailures = 0
        try await waitUntil("no update is under way") { updates.phase == nil }
        updates.dismissNotice()
        // No version on offer for the test after.
        answer(source: Self.source(listing: ""))
        try await readTheSource()
        XCTAssertNil(updates.available)
        try await super.tearDown()
    }

    // MARK: The source

    private static func source(listing version: String) -> HarnessNetwork.Answer {
        let bundleIdentifier = Bundle.main.object(forInfoDictionaryKey: "CartoucheBundleIdentifier") as? String ?? ""
        return HarnessNetwork.Answer(status: 200, body: Data("""
        {"apps": [{"bundleIdentifier": "\(bundleIdentifier)", "versions": [\(version)]}]}
        """.utf8))
    }

    /// Cartouche's source gives SOURCE from now on, at both its addresses.
    private func answer(source: HarnessNetwork.Answer) {
        HarnessNetwork.answer { request in
            if Self.addresses.contains(request.url.host ?? "") { return source }
            return request.url.host == "telemetry.harness.invalid" ? HarnessNetwork.Answer(status: 200) : nil
        }
    }

    private func readTheSource() async throws {
        updates.checkNow()
        try await waitUntil("the source is read") { !updates.isChecking }
    }

    /// How many times Cartouche asked for its source.
    private var readings: Int {
        HarnessNetwork.requests.filter { Self.addresses.contains($0.url.host ?? "") }.count
    }

    // MARK: The update

    private func updateEnds(file: StaticString = #filePath, line: UInt = #line) async throws {
        try await waitUntil("the update ended", file: file, line: line) { updates.phase == nil }
    }

    /// LiveProcess starts at the sixth call, the first of the update that
    /// started over, as it did for 15 of the 25 updates that players started
    /// again from December 9 to 31.
    func testAnUpdateLiveProcessNeverStartedForStartsOverByItself() async throws {
        var shown: [String] = []
        let watching = updates.$notice.sink { notice in
            if let notice { shown.append(notice.title) }
        }
        defer { watching.cancel() }
        let before = readings
        HarnessLC.liveProcessFailures = 5
        updates.start()
        try await updateEnds()

        XCTAssertEqual(HarnessLC.updates.count, 6)
        XCTAssertEqual(readings - before, 2, "the source read, and the version checked, again")
        XCTAssertNil(updates.problemReport)
        XCTAssertEqual(shown, [CartoucheText.updateInstalledTitle(Self.version)], "the player saw no failure")
        XCTAssertTrue(CartoucheReports.journal(last: 50).contains {
            $0.hasSuffix("Update: LiveProcess did not start after 5 calls, starting over by itself")
        })
        XCTAssertEqual(CartoucheUpdates.takeLiveProcessRetries(updatedTo: Self.version), 5,
                       "the next version's app.updated says how many times Cartouche asked again")
    }

    /// LiveProcess never starts: LiveContainer's words, as before, after the
    /// ten calls of an update that started over once.
    func testItStartsOverOnce() async throws {
        HarnessLC.liveProcessFailures = 100
        updates.start()
        try await updateEnds()

        XCTAssertEqual(HarnessLC.updates.count, 10)
        let report = try XCTUnwrap(updates.problemReport)
        XCTAssertEqual(report.failure?.cause, .liveProcessFailed)
        XCTAssertEqual(report.failure?.details[CartoucheBridgeRetry.field], .number(9))
        XCTAssertEqual(updates.notice?.title, CartoucheText.updateFailedTitle)
        XCTAssertNil(CartoucheUpdates.takeLiveProcessRetries(updatedTo: Self.version), "nothing was installed")
    }

    /// What stops the update that started over is what the player reads: no
    /// connection to read the source again with, here.
    func testWhatStopsTheUpdateThatStartedOverIsWhatThePlayerReads() async throws {
        // The player has left Cartouche: the update starts over once
        // Cartouche is back in front, as iOS installs a version once
        // Cartouche has left the screen.
        HarnessLC.cartoucheInFront = false
        HarnessLC.liveProcessFailures = 5
        updates.start()
        try await waitUntil("the bridge was asked five times") { HarnessLC.updates.count == 5 }
        let before = readings
        try await pause(0.6)
        XCTAssertEqual(updates.phase, .preparing, "the same step under way")
        XCTAssertNil(updates.notice)
        XCTAssertEqual(readings, before)

        answer(source: HarnessNetwork.Answer(status: 503))
        HarnessLC.cartoucheInFront = true
        try await updateEnds()
        XCTAssertEqual(HarnessLC.updates.count, 5, "no version checked, none asked for")
        let failure = try XCTUnwrap(updates.problemReport?.failure)
        XCTAssertEqual(failure.cause, .serverStatus)
        XCTAssertEqual(failure.details[CartoucheBridgeRetry.field], .number(4))
        // Nothing left for the next start of Cartouche, which would say that
        // it closed before the update was installed, nor for SideStore.
        XCTAssertNil(UserDefaults.standard.string(forKey: "Cartouche.update.pending"))
        XCTAssertNil(CartoucheStoreKeychain.data(CartoucheRelease.expectationAccount))
    }
}
