//
//  CartoucheBridgeRetryTests.swift
//  CartoucheCoreTests
//
//  LiveContainer's bridge to the built-in SideStore asked again, by
//  Cartouche itself, when LiveProcess did not start: up to 0.20.0, the
//  sign-in, the registration of this iPhone and the update ended at once
//  with LiveContainer's words, and the player tried again. And the update
//  that starts over once these calls are spent, as up to 0.26.0 the player
//  started it again.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheBridgeRetryTests: XCTestCase {
    /// LiveContainer's words when iOS hands its bridge no LiveProcess, as a
    /// player's report gave them on November 13 (cartouche-reports #13).
    private let notStarted = "Failed to start extension nilError. To use the Refresh All Apps shortcut, reinstall "
        + "LiveContainer+SideStore with LiveProcess installed. If you use SideStore, choose \"Keep App Extensions (Use Main "
        + "Profile)\". If you use Impactor, choose \"Only Register Main Bundle\". For other sideloaders, select keep all "
        + "extensions, i.e. DO NOT Remove any extension."

    /// The bridge, answering each call in turn as a test says, and what
    /// Cartouche did around it, in order.
    private final class Bridge {
        var answers: [String?]
        var steps: [String] = []
        var waits: [TimeInterval] = []
        var notes: [String] = []
        var ended: (answer: String?, retries: Int)?
        var endings = 0

        init(_ answers: [String?]) { self.answers = answers }

        /// Asks it as Cartouche does for WHAT, every step at once.
        func call(_ what: String = "Update") {
            CartoucheBridgeRetry.call(
                what,
                afterRenewal: { action in
                    self.steps.append("after renewal")
                    action()
                },
                wait: { seconds, then in
                    self.steps.append("wait \(Int(seconds)) s")
                    self.waits.append(seconds)
                    then()
                },
                note: { self.notes.append($0) },
                ask: { retries, answered in
                    self.steps.append("ask \(retries)")
                    answered(self.answers.isEmpty ? nil : self.answers.removeFirst())
                },
                finished: { answer, retries in
                    self.steps.append("finished")
                    self.ended = (answer, retries)
                    self.endings += 1
                })
        }
    }

    // MARK: LiveProcess that did not start

    /// The update from 0.19.0 to 0.20.0: 8 copies of about 52 met it 2 to 5
    /// times in a row, and 7 of them went through at a later try.
    func testAsksAgainWhileLiveProcessDoesNotStart() throws {
        let bridge = Bridge([notStarted, notStarted, nil])
        bridge.call()
        XCTAssertEqual(bridge.steps, ["after renewal", "ask 0", "wait 2 s",
                                      "after renewal", "ask 1", "wait 4 s",
                                      "after renewal", "ask 2", "finished"],
                       "each new call after a wait, and once no renewal is under way, as the first")
        let ended = try XCTUnwrap(bridge.ended)
        XCTAssertNil(ended.answer, "SideStore's action went through")
        XCTAssertEqual(ended.retries, 2)
        XCTAssertEqual(bridge.endings, 1)
        XCTAssertEqual(bridge.notes, ["Update: LiveProcess did not start, asking again in 2 s",
                                      "Update: LiveProcess did not start, asking again in 4 s"])
    }

    /// Up to 30 seconds: then LiveContainer's words, as before, with how
    /// many times Cartouche asked again.
    func testGivesUpOnceItsWaitsAreSpent() throws {
        let bridge = Bridge(Array(repeating: notStarted, count: 9))
        bridge.call("Sign-in")
        XCTAssertEqual(bridge.waits, [2, 4, 8, 16])
        XCTAssertEqual(bridge.waits.reduce(0, +), 30)
        XCTAssertEqual(bridge.steps.filter { $0.hasPrefix("ask") }, ["ask 0", "ask 1", "ask 2", "ask 3", "ask 4"])
        let ended = try XCTUnwrap(bridge.ended)
        XCTAssertEqual(ended.answer, notStarted)
        XCTAssertEqual(ended.retries, 4)
        XCTAssertEqual(bridge.endings, 1)
        XCTAssertEqual(bridge.answers.count, 4, "no fifth call")
        XCTAssertEqual(bridge.notes.first, "Sign-in: LiveProcess did not start, asking again in 2 s")
    }

    /// Anything else the bridge or SideStore answers ends the action at
    /// once, as before: SideStore ran, or something else stopped it, which
    /// the same call would meet again.
    func testAnyOtherAnswerEndsAtOnce() throws {
        let others: [String?] = [
            nil,
            "Built-in SideStore quit unexpectedly",
            "Built-in SideStore quit unexpectedly while starting",
            "Another refresh task is in progress.",
            "Built-in SideStore failed to start in reasonable time",
            "Unable to locate LiveProcess bundle. To use the Refresh All Apps shortcut, reinstall LiveContainer+SideStore "
                + "with LiveProcess installed.",
            "The certificate has been revoked.",
            "Could not find a device. (minimuxer: Failed to start extension)",
        ]
        for answer in others {
            let bridge = Bridge([answer, nil])
            bridge.call()
            XCTAssertEqual(bridge.steps, ["after renewal", "ask 0", "finished"], answer ?? "nil")
            let ended = try XCTUnwrap(bridge.ended, answer ?? "nil")
            XCTAssertEqual(ended.answer, answer)
            XCTAssertEqual(ended.retries, 0)
            XCTAssertTrue(bridge.waits.isEmpty)
            XCTAssertTrue(bridge.notes.isEmpty)
        }
    }

    /// Once LiveProcess has started, SideStore's own failure ends it, with
    /// the calls Cartouche made again.
    func testAnotherFailureAfterARetryEndsThere() throws {
        let bridge = Bridge([notStarted, "The certificate has been revoked.", nil])
        bridge.call("Renewal")
        let ended = try XCTUnwrap(bridge.ended)
        XCTAssertEqual(ended.answer, "The certificate has been revoked.")
        XCTAssertEqual(ended.retries, 1)
        XCTAssertEqual(bridge.waits, [2])
    }

    /// The update leaves SideStore the version it checked before each call;
    /// when it cannot, it ends itself, and the bridge is not asked.
    func testAnActionThatEndsItselfFinishesNothing() {
        var asked = 0
        var finished = false
        CartoucheBridgeRetry.call("Update", afterRenewal: { $0() }, wait: { $1() }, note: { _ in },
                                  ask: { _, _ in asked += 1 },
                                  finished: { _, _ in finished = true })
        XCTAssertEqual(asked, 1)
        XCTAssertFalse(finished)
    }

    // MARK: The rule

    func testWaitsAfterLiveProcessThatDidNotStartAlone() {
        XCTAssertTrue(CartoucheBridgeRetry.liveProcessDidNotStart(notStarted))
        XCTAssertTrue(CartoucheBridgeRetry.liveProcessDidNotStart("Failed to start extension Error Domain=NSCocoaErrorDomain Code=4099"))
        XCTAssertFalse(CartoucheBridgeRetry.liveProcessDidNotStart(nil))
        XCTAssertFalse(CartoucheBridgeRetry.liveProcessDidNotStart("Built-in SideStore quit unexpectedly"))
        // The cause the measurements send, from the same sentence.
        let failure = CartoucheFailure.sideStore(outcome: nil, message: notStarted, fraction: 0, seconds: 0, vpn: true, pairing: true)
        XCTAssertEqual(failure.cause, .liveProcessFailed)

        XCTAssertEqual((0..<4).map { CartoucheBridgeRetry.wait(after: notStarted, retries: $0) }, [2, 4, 8, 16])
        XCTAssertNil(CartoucheBridgeRetry.wait(after: notStarted, retries: 4))
        XCTAssertNil(CartoucheBridgeRetry.wait(after: notStarted, retries: -1))
        XCTAssertNil(CartoucheBridgeRetry.wait(after: "Built-in SideStore quit unexpectedly", retries: 0))
        XCTAssertNil(CartoucheBridgeRetry.wait(after: nil, retries: 0))
        XCTAssertEqual(CartoucheBridgeRetry.field, "liveProcessRetries")
        XCTAssertEqual(CartoucheBridgeRetry.journal("Renewal", asksAgainIn: 16), "Renewal: LiveProcess did not start, asking again in 16 s")
        XCTAssertEqual(CartoucheBridgeRetry.journal("Renewal", asksAgainIn: 0.2),
                       "Renewal: LiveProcess did not start, asking again in 0.2 s", "the harness's waits")
    }

    /// From December 9 to 31, 30 updates, on 22 copies, had their five calls
    /// refused, and the player's next try went through 19 times of 25: the
    /// update starts over by itself, once, and any other answer ends it.
    func testAnUpdateStartsOverOnceLiveProcessNeverStarted() {
        XCTAssertTrue(CartoucheBridgeRetry.startsOver(after: notStarted, startedOver: false))
        XCTAssertFalse(CartoucheBridgeRetry.startsOver(after: notStarted, startedOver: true), "once")
        for answer in [nil, "Built-in SideStore quit unexpectedly", "The certificate has been revoked."] {
            XCTAssertFalse(CartoucheBridgeRetry.startsOver(after: answer, startedOver: false), answer ?? "nil")
        }
        XCTAssertEqual(CartoucheBridgeRetry.journal("Update", startsOverAfter: 5),
                       "Update: LiveProcess did not start after 5 calls, starting over by itself")
    }

    /// A renewal is no other action's: it asks the bridge again in its own
    /// loop (CartoucheRenewal.renew), as how it ended says.
    func testARenewalThatFoundNoLiveProcessStartedNothing() {
        let failure = CartoucheFailure.sideStore(outcome: nil, message: notStarted, fraction: 0, seconds: 0, vpn: true, pairing: true)
        XCTAssertEqual(CartoucheFailure.renewalEnd(failure: failure, outcome: nil, renewed: false), .notStarted)
        XCTAssertEqual(CartoucheFailure.renewalEnd(failure: failure, outcome: nil, renewed: true), .renewed(despite: failure),
                       "renewed all the same, as its record says")
    }
}
