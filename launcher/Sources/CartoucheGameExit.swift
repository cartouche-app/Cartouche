//
//  CartoucheGameExit.swift
//  Cartouche
//
//  A game that quit by itself. nxnative's in-game menu has Quit Game since
//  its commit e5eb0574 of 22 December 2026, and other builds of it had a
//  button of their own before; a game may also end its own process, as a
//  Switch application can, or end for its next program
//  (CartoucheGameHandoff). iOS has no part in it: the process it stops,
//  short of memory or of time in the background, ends without a word.
//
//  Behind the console, Cartouche saw only a game that had ended without
//  Cartouche's own Quit, and took it for one iOS had stopped. The console
//  told the player who had just quit it that it had closed on its own, and
//  one that ended close to its memory limit would have started in
//  Cartouche's place from then on (CartoucheGamePlace.afterStop). In
//  December 2026, a third of the games quit while the console was there
//  had been quit so, by their own button, on one in six of the copies that
//  play behind the console.
//
//  Here, whether the session that ended quit by itself, and who asked:
//  nxnative writes in its session events that the game quit
//  (CartoucheSessionEvents), which is its interface, and in the game's log,
//  as it starts to end, why: "received in-game quit: graceful exit"
//  (dm/host/hle_lifecycle.c). The words of the log may change: without
//  them, a game whose events say it quit is one the player quit, and
//  without either, the console says what it said before.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

public enum CartoucheGameExit: Equatable, Sendable {
    /// The player quit it, by the game's own button.
    case player
    /// The game ended its own process, or ended for its next program,
    /// whatever the player asked.
    case game

    /// The game's log, in its data folder.
    static let log = "Documents/log.txt"
    /// The end of a log that tells why the game ended: a game that saves
    /// or compiles as it quits writes a few lines more.
    static let tailBytes = 16 << 10
    /// How the reasons of a game's own end start: its svcExitProcess, and
    /// oe::ExecuteProgram and the others of nn::oe that start a program
    /// (hle_svc.c, hle_oe.c).
    static let own = ["svcExitProcess", "oe::"]

    /// How the session that started at STARTED in HOME, the game's data
    /// folder, quit by itself; nil when it did not, stopped by iOS or on an
    /// error, or when nothing says. A session that left a record of the
    /// game's next program ended for it, whatever the log's words.
    public static func of(home: URL, since started: Date) -> CartoucheGameExit? {
        let reason = reason(ofLog: home.appendingPathComponent(log), since: started)
        let events = home.appendingPathComponent(CartoucheSessionEvents.file)
        guard reason != nil || CartoucheSessionEvents.session(at: events, since: started)?.end?.outcome == "quit" else { return nil }
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        let isOwn = reason.map { why in own.contains(where: why.hasPrefix) } ?? false
        return isOwn || CartoucheGameHandoff.record(inDocuments: documents, since: started) != nil ? .game : .player
    }

    /// Why nxnative ended the game, as the log at URL says at its end, if
    /// it is the log of a session that started at STARTED.
    static func reason(ofLog url: URL, since started: Date) -> String? {
        tail(ofLog: url, since: started, bytes: tailBytes).flatMap(reason(inLog:))
    }

    /// The last BYTES of the log at URL, if it is the log of a session that
    /// started at STARTED: a game that stopped before it opened its log
    /// left the one of the session before.
    static func tail(ofLog url: URL, since started: Date, bytes: Int, files: FileManager = .default) -> String? {
        guard let modified = (try? files.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date,
              modified >= started, let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let end = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: end > UInt64(bytes) ? end - UInt64(bytes) : 0)
        return (try? handle.readToEnd()).map { String(decoding: $0, as: UTF8.self) }
    }

    /// From TEXT, the end of a log: the reason of nxnative's line, written
    /// once in a process.
    static func reason(inLog text: String) -> String? {
        let ending = ": graceful exit"
        for line in text.split(whereSeparator: \.isNewline).reversed() where line.hasSuffix(ending) {
            guard let received = line.range(of: "received ") else { continue }
            return String(line[received.upperBound...].dropLast(ending.count))
        }
        return nil
    }
}
