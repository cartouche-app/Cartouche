//
//  SheetOpeningResearch.swift
//  CartoucheGalleryUITests
//
//  Research only, never merged (.github/sheet-opening-research/README.md):
//  a game's sheet opened for the first time in a launch of the gallery,
//  again and again, for the main thread's watch to say how long it was held
//  and where. asis is the sheet as main has it; ahead, the same, with what
//  SwiftUI asks of its types asked before, off the main thread; lighter,
//  each of its parts a view of its own. Nothing here fails a test: what the
//  logs say is read apart.
//

import XCTest

final class SheetOpeningResearch: ConsoleTestCase {
    private static let ways = ["asis": [], "ahead": ["-ResearchAhead", "1"], "lighter": ["-ResearchLighter", "1"]]
    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter
    }()

    private func note(_ text: String) {
        print("RESEARCH-TEST \(Self.clock.string(from: Date())) \(text)")
    }

    /// The openings that are timed, each way first in turn; in the first
    /// round, the sheet opened a second time too.
    @MainActor func test1Openings() {
        let order = ["asis", "ahead", "lighter"]
        for round in 1...6 {
            for place in 0..<order.count { open(order[(round + place) % order.count], round, again: round == 1) }
        }
    }

    /// While the workflow records the scans the Swift runtime tells of.
    @MainActor func test2Scans() {
        open("asis", 1, again: true)
        open("lighter", 1)
        open("ahead", 1, ["-ResearchCosts", "1"])
    }

    /// The main thread looked at every 4 ms.
    @MainActor func test3Looks() {
        for way in ["asis", "lighter", "ahead"] { open(way, 1, ["-ResearchLooks", "1"]) }
        open("asis", 2, ["-ResearchLooks", "1"])
    }

    @MainActor
    private func open(_ way: String, _ round: Int, _ more: [String] = [], again: Bool = false) {
        continueAfterFailure = true
        let app = XCUIApplication()
        let name = "SheetOpening.\(way).\(round)"
        app.launchArguments = Launch().arguments + ["-GalleryTestName", name] + (Self.ways[way] ?? []) + more
        note("launch \(name)")
        app.launch()
        guard app.buttons[Words.system].waitForExistence(timeout: 180) else {
            note("no console \(name)")
            app.terminate()
            return
        }
        // As long for each way: what is asked ahead is asked by then.
        Thread.sleep(forTimeInterval: 6)
        note("opening \(name)")
        openSheet(of: Games.names[0], in: app)
        Thread.sleep(forTimeInterval: 2)
        note("opened \(name)")
        if again {
            closeSheet(in: app)
            Thread.sleep(forTimeInterval: 1)
            note("opening \(name).again")
            openSheet(of: Games.names[0], in: app)
            Thread.sleep(forTimeInterval: 2)
            note("opened \(name).again")
        }
        app.terminate()
    }
}
