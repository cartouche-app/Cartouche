import XCTest
@testable import CartoucheCore

/// What shows for a moment, as Report copied once the player has copied a
/// report, shows that long once the main thread can draw it
/// (CartoucheMoment): the main thread held up for longer than the whole
/// moment, as Metal building the pipeline of a symbol's effect held up the
/// gallery's for 2.2 s, takes a step of it, not all of it.
final class CartoucheMomentTests: XCTestCase {
    /// Nothing holding the main thread up, the moment lasts its time.
    @MainActor
    func testAMomentLastsItsTime() async throws {
        let start = Date()
        try await CartoucheMoment.wait(0.5)
        let took = Date().timeIntervalSince(start)
        XCTAssertGreaterThanOrEqual(took, 0.5)
        // However slow the Mac.
        XCTAssertLessThan(took, 5)
    }

    /// The main thread held up longer than the whole moment once the moment
    /// has begun: once it answers, all of the moment is still to come but
    /// the step under way. Counted all at once, it ended as the main thread
    /// answered.
    @MainActor
    func testAMomentTheMainThreadIsHeldUpInLastsOnceItAnswers() async throws {
        let moment = Task { @MainActor in try await CartoucheMoment.wait(1) }
        // The moment begins its first step...
        try await Task.sleep(nanoseconds: 20_000_000)
        // ...and the main thread is held up for longer than the moment.
        holdUp(for: 1.5)
        let answered = Date()
        try await moment.value
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(answered), 1 - 2 * CartoucheMoment.step)
    }

    /// A moment ends as soon as its task is cancelled, as when its view
    /// goes.
    @MainActor
    func testACancelledMomentEndsAtOnce() async {
        let start = Date()
        let moment = Task { @MainActor in try await CartoucheMoment.wait(30) }
        moment.cancel()
        do {
            try await moment.value
            XCTFail("A cancelled moment went on to its end")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }

    /// Holds up the thread that calls it, as Metal building a pipeline held
    /// up the gallery's main thread: from a function that does not wait, as
    /// a thread asleep is no way for a task to wait.
    private func holdUp(for seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
