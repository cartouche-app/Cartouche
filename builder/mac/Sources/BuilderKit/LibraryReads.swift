//
//  LibraryReads.swift
//  Cartouche Builder
//
//  One reading of the library at a time, begun after what asks for it. The
//  app reads the library as the player comes back to it, as each game of a
//  batch ends, after a change of its settings or of a game's switches: each
//  of them had the engine read it at once, whatever reading was under way.
//  Where a reading lasts, of many games or of a disk slow to answer, they
//  ran over one another, each slowing the others, and could reach the 15
//  minutes the app then gave a reading (players' Macs, December 2026).
//
//  What asks during a reading waits for the next one, which begins as that
//  one ends and serves all that asked meanwhile. The one under way is no
//  use to them: it may have looked before what they want shown, a game just
//  built or a file just put in a folder. What changes the folders to read
//  drops the reading under way, which may be waiting for a NAS that the
//  player has just given up on.
//

import Foundation

@MainActor
public final class LibraryReads {
    /// A reading asked for, and those who wait for its end.
    private final class Reading {
        let run: @MainActor (_ quietly: Bool) async -> Void
        /// Whether all who asked for it did so quietly.
        var quietly = true
        var waiting: [CheckedContinuation<Void, Never>] = []
        var task: Task<Void, Never>?

        init(_ run: @escaping @MainActor (_ quietly: Bool) async -> Void) {
            self.run = run
        }
    }

    /// The reading under way, and the one that begins as it ends.
    private var current: Reading?
    private var next: Reading?

    public init() {}

    /// Has READING run once the one under way ended, and waits for its end;
    /// all who ask meanwhile share it. READING gets QUIETLY, whether its
    /// failure goes without a word: not when one of them wants to know. ANEW,
    /// the one under way is stopped and READING runs at once, for those who
    /// waited for the other too. A caller whose task is cancelled stops
    /// nothing.
    public func read(quietly: Bool, anew: Bool = false, _ reading: @escaping @MainActor (_ quietly: Bool) async -> Void) async {
        let asked = next ?? Reading(reading)
        next = asked
        asked.quietly = asked.quietly && quietly
        if anew, let dropped = current {
            dropped.task?.cancel()
            asked.quietly = asked.quietly && dropped.quietly
            asked.waiting += dropped.waiting
            dropped.waiting = []
            current = nil
        }
        if current == nil { begin(asked) }
        await withCheckedContinuation { asked.waiting.append($0) }
    }

    private func begin(_ reading: Reading) {
        current = reading
        next = nil
        reading.task = Task { @MainActor in
            await reading.run(reading.quietly)
            reading.waiting.forEach { $0.resume() }
            reading.waiting = []
            guard self.current === reading else { return }
            self.current = nil
            if let next = self.next { self.begin(next) }
        }
    }
}
