//
//  CartoucheUnfinishedInstallTests.swift
//  CartoucheCoreTests
//
//  The install of a game Cartouche's own end cut short
//  (Sources/CartoucheUnfinishedInstall.swift): written down as it goes,
//  read once at the next opening, and what its report and its `error` event
//  say of it.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheUnfinishedInstallTests: XCTestCase {
    private let started = Date(timeIntervalSince1970: 1_798_540_000)

    private func install(fraction: Double? = 0.42, inFront: Bool = true, outside: Bool = false) -> CartoucheUnfinishedInstall {
        CartoucheUnfinishedInstall(name: "Example Quest", from: "file", step: "Installing Example Quest: Unpacking the IPA",
                                   stage: "unpacking", fraction: fraction, started: started, seen: started.addingTimeInterval(161),
                                   inFront: inFront, outside: outside)
    }

    private func defaults() throws -> UserDefaults {
        let name = "unfinished." + UUID().uuidString
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    /// Told once: the next opening after that one says nothing of it.
    func testItIsReadOnceAtTheNextOpening() throws {
        let mark = CartoucheUnfinishedMark(defaults: try defaults())
        XCTAssertNil(mark.take(), "nothing was under way")

        mark.write(install(fraction: nil))
        mark.write(install(outside: true))
        XCTAssertEqual(mark.take(), install(outside: true), "as it was last")
        XCTAssertNil(mark.take())
    }

    /// An install that ends, however it does, leaves nothing to tell.
    func testAnInstallThatEndsLeavesNothingToTell() throws {
        let mark = CartoucheUnfinishedMark(defaults: try defaults())
        mark.write(install())
        mark.clear()
        XCTAssertNil(mark.take())
    }

    /// What another version of Cartouche wrote, which this one cannot read,
    /// goes, rather than being looked at again at each opening.
    func testWhatItCannotReadGoes() throws {
        let defaults = try defaults()
        defaults.set(Data("{}".utf8), forKey: CartoucheUnfinishedMark.key)
        XCTAssertNil(CartoucheUnfinishedMark(defaults: defaults).take())
        XCTAssertNil(defaults.data(forKey: CartoucheUnfinishedMark.key))
    }

    /// The measurements learn how far it was, for how long, whether
    /// Cartouche was on screen and whether the player closed it, as far as
    /// iOS says; never the game's name.
    func testItsErrorSaysHowFarItWas() {
        var unfinished = install(inFront: false, outside: true)
        XCTAssertEqual(unfinished.failure.fields, ["cause": .text("interrupted"), "stage": .text("unpacking"), "percent": .number(42),
                                                   "seconds": .number(161), "inFront": .flag(false), "outside": .flag(true),
                                                   "closed": .flag(false)])
        unfinished.closed = true
        XCTAssertEqual(unfinished.failure.summary, "interrupted, at unpacking, 42 %, 161 s; closed yes, inFront no, outside yes")
        XCTAssertEqual(unfinished.measures, ["from": .text("file")])

        // Its checks, where nothing is measured yet, and a copy, which came
        // from no place.
        XCTAssertNil(install(fraction: nil).failure.percent)
        var copy = install()
        copy.isCopy = true
        copy.from = nil
        XCTAssertEqual(copy.measures, [:])
    }

    /// The iPhone's clock may be set back meanwhile.
    func testItNeverLastedLessThanNothing() {
        var unfinished = install()
        unfinished.seen = started.addingTimeInterval(-3600)
        XCTAssertEqual(unfinished.seconds, 0)
    }
}
