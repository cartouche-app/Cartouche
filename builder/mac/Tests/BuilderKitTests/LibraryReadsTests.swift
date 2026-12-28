//
//  LibraryReadsTests.swift
//  BuilderKitTests
//
//  One reading of the library at a time, begun after what asks for it
//  (LibraryReads.swift). Each game that ended in a batch, and each return of
//  the player to the app, had the engine read the library at once, whatever
//  reading was under way: on a Mac whose readings last, they piled up until
//  each was stopped at its 15 minutes, on the words "exit 15".
//

import Foundation
import XCTest
@testable import BuilderKit

@MainActor
final class LibraryReadsTests: XCTestCase {
    private let reads = LibraryReads()
    /// What the games folder holds, and what each reading found in it.
    private var folder: Set<String> = ["Tale 01"]
    private var found: [Set<String>] = []
    private var quietly: [Bool] = []
    private var under = 0
    private var most = 0

    /// A reading that looks at the folder as it begins, then lasts.
    private func reading(_ quietly: Bool) async {
        under += 1
        most = max(most, under)
        found.append(folder)
        self.quietly.append(quietly)
        try? await Task.sleep(nanoseconds: 200_000_000)
        under -= 1
    }

    private func ask(quietly: Bool = false, anew: Bool = false) -> Task<Void, Never> {
        Task { await reads.read(quietly: quietly, anew: anew) { await self.reading($0) } }
    }

    /// Waits until COUNT readings began.
    private func begun(_ count: Int) async throws {
        for _ in 0..<500 where found.count < count {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(found.count, count)
    }

    func testWhatAsksDuringAReadingSharesTheNextOne() async throws {
        let first = ask()
        try await begun(1)
        // Games of the batch end, and the player comes back, meanwhile.
        folder.insert("Tale 02")
        let second = ask()
        folder.insert("Tale 03")
        let others = (0..<5).map { _ in ask(quietly: true) }
        await first.value
        XCTAssertEqual(found.first, ["Tale 01"])
        for task in [second] + others { await task.value }
        XCTAssertEqual(found, [["Tale 01"], ["Tale 01", "Tale 02", "Tale 03"]], "each asked after its change must see it")
        XCTAssertEqual(most, 1, "readings ran over one another")
        // None under way any more: one that asks is served at once.
        await ask().value
        XCTAssertEqual(found.count, 3)
        XCTAssertEqual(most, 1)
    }

    func testAFailureIsSaidWhenOneOfThoseWhoAskedWantsToKnow() async throws {
        let first = ask(quietly: true)
        try await begun(1)
        let second = [ask(quietly: true), ask(), ask(quietly: true)]
        await first.value
        try await begun(2)
        let third = ask(quietly: true)
        for task in second + [third] { await task.value }
        XCTAssertEqual(quietly, [true, false, true])
    }

    func testOneThatStopsWaitingStopsNothing() async throws {
        let page = ask()
        try await begun(1)
        let after = ask()
        page.cancel()
        await after.value
        XCTAssertEqual([found.count, most, under], [2, 1, 0])
    }

    /// The player chooses another folder while the reading of a NAS that no
    /// longer answers, which nothing ends, is under way.
    func testAnotherFolderIsReadAtOnce() async throws {
        var stopped = false
        var answer: CheckedContinuation<Void, Never>?
        let stuck = Task {
            await reads.read(quietly: false) { quietly in
                self.found.append([])
                self.quietly.append(quietly)
                await withTaskCancellationHandler {
                    await withCheckedContinuation { answer = $0 }
                } onCancel: {
                    Task { @MainActor in stopped = true }
                }
            }
        }
        try await begun(1)
        let waiting = ask(quietly: true)
        folder = ["Tale 04"]
        await ask(quietly: true, anew: true).value
        // Those who waited for the other readings have this one.
        await stuck.value
        await waiting.value
        XCTAssertEqual(found, [[], ["Tale 04"]])
        XCTAssertEqual(quietly, [false, false])
        XCTAssertTrue(stopped)
        // The NAS answers at last: nothing more comes of it, and the next
        // reading is one like the others.
        let next = ask()
        try await begun(3)
        answer?.resume()
        await next.value
        await ask().value
        XCTAssertEqual([found.count, most, under], [4, 1, 0])
    }
}
