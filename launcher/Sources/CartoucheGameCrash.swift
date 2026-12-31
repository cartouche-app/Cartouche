//
//  CartoucheGameCrash.swift
//  Cartouche
//
//  A game that crashed. Behind the console, Cartouche sees a process that
//  ended, and said of a game that had crashed what it says of one iOS
//  stopped: that it had closed on its own, with nothing to do about it and
//  no report to copy. One in five of the copies of Cartouche that played
//  in December 2026 had read it, most of them in the game's first minute.
//
//  nxnative says it. In the session's events (CartoucheSessionEvents), its
//  interface: a crash with its signal, or with the exit code of a stop it
//  made itself; the GPU, which iOS took away from the game; or a game that
//  did not get to run. In the game's log, where it crashed (dm/host/
//  crash.c), which is all there is for a game built from an nxnative older
//  than its events, those of its commit 40cb5847 of 30 November 2026.
//
//  Another build is what helps: of the games that crashed as they started
//  that month, those their players built again from another nxnative then
//  played nearly nine times in ten, those they only started again one time
//  in three. So the console says that the game crashed and to build it
//  again, and gives the report (CartoucheGameCrashNotice.swift).
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

public struct CartoucheGameCrash: Equatable, Sendable {
    /// How the session ended, as its events name it: crash; gpu_lost, once
    /// iOS ran none of its GPU work any more; or boot_failed, before the
    /// game ran.
    public var outcome: String
    /// The signal of a crash.
    public var signal: Int?
    /// The exit code of a stop nxnative made itself.
    public var exitCode: Int?
    /// Where it crashed, as the log says it: "main+0x1a2b3c".
    public var place: String?

    /// The ends nxnative tells that are crashes.
    static let outcomes: Set<String> = ["crash", "gpu_lost", "boot_failed"]
    /// The end of a log that has its crash line: the registers, the
    /// backtraces and the state of each thread come after it.
    static let tailBytes = 256 << 10

    /// How the session that started at STARTED in HOME, the game's data
    /// folder, crashed; nil when it did not, stopped by iOS or quit, or when
    /// nothing says. What the events tell wins over the log, which gives
    /// where it crashed, for the same signal.
    public static func of(home: URL, since started: Date) -> CartoucheGameCrash? {
        let told = CartoucheSessionEvents.session(at: home.appendingPathComponent(CartoucheSessionEvents.file), since: started)?.end
        if let told, !outcomes.contains(told.outcome) { return nil }
        let logged = CartoucheGameExit.tail(ofLog: home.appendingPathComponent(CartoucheGameExit.log), since: started,
                                            bytes: tailBytes).flatMap(crash(inLog:))
        guard let told else { return logged }
        return CartoucheGameCrash(outcome: told.outcome, signal: told.signal, exitCode: told.exitCode,
                                  place: told.signal != nil && told.signal == logged?.signal ? logged?.place : nil)
    }

    /// From TEXT, the end of a log: its first crash line, which the crashes
    /// of the game's other threads may follow.
    static func crash(inLog text: String) -> CartoucheGameCrash? {
        text.split(whereSeparator: \.isNewline).lazy.compactMap { CartoucheGameLogReader.crash(inLine: String($0)) }.first
            .map { CartoucheGameCrash(outcome: "crash", signal: $0.signal, place: $0.pc) }
    }

    /// The crash in the report's words: "signal 11 at main+0x1a2b3c".
    public var words: String {
        switch outcome {
        case "gpu_lost": return "iOS ran none of its GPU work any more"
        case "boot_failed": return "before the game ran"
        default:
            let how = exitCode.map { "stopped by nxnative, exit code \($0)" } ?? signal.map { "signal \($0)" } ?? "no signal said"
            return how + (place.map { " at " + $0 } ?? "")
        }
    }
}
