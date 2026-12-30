//
//  MacSetupTests.swift
//  BuilderKitTests
//
//  What the page of this Mac's tools goes on saying (MacSetup.swift) when it
//  is left as it checks, when the player stops a step, and when a step fails:
//  on a Mac of the tests' own, which says what it has, and whose programs take
//  as long as they are let.
//

@testable import BuilderKit
import XCTest

@MainActor
final class MacSetupTests: XCTestCase {
    private final class PretendMac: MacSetup {
        /// What it has.
        var there = Set(SetupItem.allCases)
        /// The item whose check, or whose step, runs until it is stopped.
        var endlessCheck: SetupItem?
        var endlessStep: SetupItem?
        /// Called as one of these begins.
        var began: () -> Void = {}
        /// What a step says as it fails; nil for one that works.
        var refusal: String?

        /// A program that ends at once, or goes on until its task is
        /// cancelled; whether it came to its end. One that a task cancelled
        /// already starts is stopped as it starts (Run.program).
        private func program(endless: Bool) async -> Bool {
            if endless {
                began()
                try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
            }
            return !Task.isCancelled
        }

        override func check(_ item: SetupItem) async -> SetupState {
            let ended = await program(endless: item == endlessCheck)
            return ended && there.contains(item) ? .ready("") : .missing("To download.")
        }

        override func fix(_ item: SetupItem) async -> Bool {
            states[item] = .working("Downloading…", nil)
            if await program(endless: item == endlessStep), refusal == nil { there.insert(item) }
            states[item] = await check(item)
            if state(item).isReady { return true }
            states[item] = .failed(refusal ?? "It did not work.")
            return false
        }
    }

    /// Waits for CONDITION, ten seconds at most.
    private func until(_ condition: () -> Bool, line: UInt = #line) async {
        for _ in 0 ..< 1_000 where !condition() {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(condition(), line: line)
    }

    /// The page opened, then left while one of its checks runs: this Mac is
    /// as ready as before, and its games are still built, those the iPhone
    /// asks for too.
    func testAPageLeftAsItChecksLeavesTheMacReady() async {
        let mac = PretendMac()
        await mac.refresh()
        XCTAssertTrue(mac.ready)
        for item in SetupItem.allCases {
            let began = expectation(description: item.rawValue)
            mac.endlessCheck = item
            mac.began = { began.fulfill() }
            let page = Task { await mac.refresh() }
            await fulfillment(of: [began], timeout: 10)
            page.cancel()
            await page.value
            XCTAssertTrue(mac.ready, item.rawValue)
        }
        // Left alone, a check says what is missing, and what waits for it.
        mac.endlessCheck = nil
        mac.there.remove(.xcodeReady)
        await mac.refresh()
        XCTAssertEqual(mac.states[.xcodeReady], .missing("To download."))
        XCTAssertEqual(mac.states[.metal], .blocked)
    }

    /// Stop, on a download of gigabytes: it did not fail, and this Mac still
    /// has all the rest.
    func testAStepThePlayerStoppedIsLookedAtAgain() async {
        for all in [false, true] {
            let mac = PretendMac()
            var steps: [String] = []
            mac.onStep = { item, outcome, _ in steps.append(item.rawValue + " " + outcome) }
            mac.there.remove(.iosPlatform)
            await mac.refresh()
            XCTAssertEqual(mac.missingCount, 1)
            let began = expectation(description: "the step")
            mac.endlessStep = .iosPlatform
            mac.began = { began.fulfill() }
            if all { mac.fixAll() } else { mac.fixOne(.iosPlatform) }
            await fulfillment(of: [began], timeout: 10)
            XCTAssertTrue(mac.running)
            mac.cancel()
            await until { !mac.running && !mac.state(.iosPlatform).isBusy }
            XCTAssertEqual(mac.states[.iosPlatform], .missing("To download."))
            XCTAssertEqual(mac.missingCount, 1)
            XCTAssertEqual(steps, ["iosPlatform cancelled"])
            // Its button starts it again.
            mac.endlessStep = nil
            mac.fixOne(.iosPlatform)
            await until { !mac.running }
            XCTAssertTrue(mac.ready)
            XCTAssertEqual(steps, ["iosPlatform cancelled", "iosPlatform ready"])
        }
    }

    /// Why a step failed stays on its row, which the checks after it said was
    /// to download, as if nothing had been tried.
    func testAStepThatFailedSaysWhyUntilItIsThereOrTriedAgain() async {
        for all in [false, true] {
            let mac = PretendMac()
            mac.there.remove(.metal)
            await mac.refresh()
            mac.refusal = "The network connection was lost."
            if all { mac.fixAll() } else { mac.fixOne(.metal) }
            await until { !mac.running }
            XCTAssertEqual(mac.states[.metal], .failed("The network connection was lost."))
            // The page opened again.
            await mac.refresh()
            XCTAssertEqual(mac.states[.metal], .failed("The network connection was lost."))
            XCTAssertEqual(mac.missingCount, 1)
            // Tried again, it fails otherwise.
            mac.refusal = "There is no room left on the disk."
            mac.fixOne(.metal)
            await until { !mac.running }
            XCTAssertEqual(mac.states[.metal], .failed("There is no room left on the disk."))
            // Installed from the Terminal, then removed: nothing is left of
            // the failure.
            mac.there.insert(.metal)
            await mac.refresh()
            XCTAssertTrue(mac.ready)
            mac.there.remove(.metal)
            await mac.refresh()
            XCTAssertEqual(mac.states[.metal], .missing("To download."))
        }
    }

    /// An update of Xcode takes its Metal compiler away: the row that
    /// downloads it says so, and nxnative's waits for it. It said so too, in
    /// red, with a Try again that readied nxnative again, for nothing.
    func testNxnativeWaitsForWhatARowAboveTells() async {
        let mac = PretendMac()
        func check(_ key: String, ok: Bool = false, blocking: Bool = true) -> Check {
            Check(key: key, label: key, ok: ok, found: "", fix: "how", command: "", blocking: blocking)
        }
        func row(_ checks: Check...) -> SetupState {
            mac.nxnative(Doctor(checks: checks + [check("venv", ok: true, blocking: false)], ready: false, engine: true, xcode: nil))
        }
        for (key, item) in [("ios_sdk", SetupItem.iosPlatform), ("metal", .metal)] {
            mac.there.remove(item)
            await mac.refresh()
            XCTAssertEqual(row(check(key)), .blocked, key)
            // What no row tells is said, whatever else is missing.
            XCTAssertEqual(row(check(key), check("rosetta")), .failed("rosetta : how"), key)
            // On its row it is there: what the engine does not find is said.
            mac.there.insert(item)
            await mac.refresh()
            XCTAssertEqual(row(check(key)), .failed("\(key) : how"), key)
        }
        // Another Metal compiler than nxnative's stops only some games.
        XCTAssertTrue(row(check("metal", blocking: false)).isReady)
        XCTAssertTrue(row(check("metal", ok: true)).isReady)
    }
}
