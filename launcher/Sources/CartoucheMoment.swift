//
//  CartoucheMoment.swift
//  Cartouche
//
//  What shows for a moment, as Report copied once the player has copied a
//  report, shows that long once it can be drawn. The moment is counted a
//  tenth of a second at a time on the main thread, which draws it: a step
//  the main thread is held up in ends once it answers, and counts as one
//  step. Counted all at once, the two seconds of Report copied ran out
//  while the main thread was held up, as it was for 2.2 s while Metal
//  built the pipeline of the symbol's effect, drawn for the first time:
//  the words went back to Copy the report before they were ever drawn, and
//  a UI test that looked for them failed, 27 times from 8 to 14 December
//  2026 (SignInUITests.testSignInRefusedForTooManyRequests).
//
//  Foundation only: tested on its own by launcher/Package.swift.
//

import Foundation

enum CartoucheMoment {
    /// A step of a moment: as much of it as the main thread held up can
    /// take away.
    static let step: TimeInterval = 0.1

    /// Waits SECONDS of the main thread's time, a step at a time. Throws
    /// CancellationError once its task is cancelled, as when its view goes.
    @MainActor
    static func wait(_ seconds: TimeInterval) async throws {
        let steps = max(1, Int((seconds / step).rounded(.up)))
        for _ in 0..<steps {
            try await Task.sleep(nanoseconds: UInt64(step * 1_000_000_000))
        }
    }
}
