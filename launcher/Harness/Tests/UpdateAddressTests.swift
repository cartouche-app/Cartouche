//
//  UpdateAddressTests.swift
//  CartoucheHarnessTests
//
//  The source of Cartouche's updates, read at its second address when the
//  first does not give it (CartoucheUpdates.swift, CartoucheSourceAddresses,
//  decision 253), and what the measurements are told of it. The two servers
//  are the harness's (HarnessNetwork), at the addresses in the harness's
//  Info.plist.
//

import XCTest
@testable import CartoucheHarness

final class UpdateAddressTests: HarnessCase {
    private static let first = "source.harness.invalid"
    private static let second = "second.harness.invalid"

    private var updates: CartoucheUpdates { CartoucheUpdates.shared }
    private var telemetry: CartoucheTelemetry { CartoucheTelemetry.shared }

    override func setUp() async throws {
        try await super.setUp()
        // No measurement waiting, no wait the server asked for, and nothing
        // told of the second address today.
        telemetry.setOn(false)
        telemetry.setOn(true)
        UserDefaults.standard.removeObject(forKey: CartoucheUpdates.secondAddressNotedKey)
    }

    /// Reads the source as the System page's button does, the first address
    /// answering FIRST and the second SECOND: those of the two asked, in
    /// order.
    private func check(first: HarnessNetwork.Answer, second: HarnessNetwork.Answer) async throws -> [String] {
        HarnessNetwork.answer { request in
            switch request.url.host {
            case Self.first: return first
            case Self.second: return second
            case "telemetry.harness.invalid": return HarnessNetwork.Answer(status: 200)
            default: return nil
            }
        }
        let before = HarnessNetwork.requests.count
        updates.checkNow()
        XCTAssertTrue(updates.isChecking)
        try await waitUntil("the source is read") { !updates.isChecking }
        return HarnessNetwork.requests.dropFirst(before).compactMap(\.url.host).filter { [Self.first, Self.second].contains($0) }
    }

    /// The measurements' requests, and what they told of the second address.
    private var tries: [HarnessNetwork.Request] {
        HarnessNetwork.requests.filter { $0.url.path == "/v1/reports" }
    }

    private var told: [[String: Any]] {
        tries.flatMap { request -> [[String: Any]] in
            let body = (try? JSONSerialization.jsonObject(with: request.body)) as? [String: Any]
            return body?["reports"] as? [[String: Any]] ?? []
        }
        .filter { $0["name"] as? String == "update.secondAddress" }
        .compactMap { $0["fields"] as? [String: Any] }
    }

    func testTheSecondAddressGivesTheSourceTheFirstDoesNot() async throws {
        let bundleIdentifier = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CartoucheBundleIdentifier") as? String)
        let nothingNew = HarnessNetwork.Answer(status: 200, body: Data(#"{"apps": []}"#.utf8))
        let newVersion = HarnessNetwork.Answer(status: 200, body: Data("""
        {"apps": [{"bundleIdentifier": "\(bundleIdentifier)", "versions": [{"version": "999.0.0"}]}]}
        """.utf8))
        let down = HarnessNetwork.Answer(status: 503)

        // The first address is enough while it answers. Read once before:
        // the address that answered last, in a run before this one, is
        // asked first.
        _ = try await check(first: nothingNew, second: down)
        var asked = try await check(first: nothingNew, second: newVersion)
        XCTAssertEqual(asked, [Self.first])
        XCTAssertNil(updates.checkProblem)

        // It does not: Cartouche tells of the version the second one lists.
        // It offers it no more than it would from the first, the harness
        // having no key to check its signature with.
        asked = try await check(first: down, second: newVersion)
        XCTAssertEqual(asked, [Self.first, Self.second])
        XCTAssertEqual(updates.checkProblem, CartoucheText.updateSignatureRefused("999.0.0"))
        XCTAssertNil(updates.available)

        // The next time, the one that answered is asked first.
        asked = try await check(first: down, second: nothingNew)
        XCTAssertEqual(asked, [Self.second])
        XCTAssertNil(updates.checkProblem)

        // Neither: the player reads what the first one gave.
        asked = try await check(first: down, second: HarnessNetwork.Answer(status: 500))
        XCTAssertEqual(asked, [Self.second, Self.first])
        XCTAssertEqual(updates.checkProblem, CartoucheText.updateCheckFailed(CartoucheText.updateSourceStatus(503)))

        // The measurements were told once, with why the first did not give
        // it, and no address.
        try await waitUntil("the measurements are sent") { telemetry.waiting == 0 && !told.isEmpty }
        XCTAssertEqual(told.count, 1)
        let fields = try XCTUnwrap(told.first)
        XCTAssertEqual(fields["cause"] as? String, "serverStatus")
        XCTAssertEqual(fields["stage"] as? String, "source")
        XCTAssertEqual(fields["http"] as? Double, 503)
        XCTAssertEqual(fields["background"] as? Bool, false)
        for request in tries {
            XCTAssertFalse(String(decoding: request.body, as: UTF8.self).contains("harness.invalid"))
        }
    }
}
