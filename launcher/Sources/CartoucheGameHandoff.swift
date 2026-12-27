//
//  CartoucheGameHandoff.swift
//  Cartouche
//
//  A game that asks for its next program. A Switch application may hold
//  several programs, as a collection holds its games behind its menu: the
//  menu starts the game the player picks with oe::ExecuteProgram. A game of
//  one program may start itself again with a parameter, with
//  oe::RestartProgram. An iPhone cannot start another program in the game's
//  process, so nxnative records it in the game's Documents, the program
//  with its parameter in program.bin for an app of several programs
//  (DM_EXEC_OUT), the parameter in restart_param.bin for an app of one
//  (DM_RESTART_OUT); it asks the player on screen to open the app again,
//  and ends. The next start of the game reads the record, takes it away and
//  runs that program, without nxnative's settings screen (nxnative's
//  dm/ios/Sources/main.m, program_env; dm/host/hle_oe.c).
//
//  Behind the console, Cartouche saw only a game that had ended on its own,
//  and said so: the player had to press Play again to reach the game they
//  had picked in a collection's menu (a problem report of 21 December
//  2026). Here, whether the session that ended left such a record: the
//  console then starts the game again at once, and the game runs the
//  program it asked for (docs/decisions/244.md). A game that asks again as
//  soon as it starts, three times within a minute, ends after its third
//  start, as before: the console says it closed.
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

public enum CartoucheGameHandoff {
    /// What a game's session left for the game's next start.
    public enum Record: String, Sendable {
        /// A program to start and its parameter, from an app of several
        /// programs: oe::ExecuteProgram, and oe::RestartProgram or
        /// oe::RequestToRelaunchApplication there too.
        case program
        /// The parameter its one program starts again with:
        /// oe::RestartProgram.
        case restart
    }

    /// nxnative's records, in the game's Documents.
    static let programFile = "program.bin"
    static let restartFile = "restart_param.bin"
    /// A record of a program starts with its index, 4 bytes: nxnative
    /// leaves a shorter one alone and starts the app's first program.
    static let programIndexBytes = 4

    /// The record the game's session that started at STARTED left in
    /// DOCUMENTS, the Documents of the game's data folder, if it left one.
    /// nxnative takes a record away as the game starts, and the session
    /// wrote one only after it started: one written before is not the
    /// session's own.
    public static func record(inDocuments documents: URL, since started: Date,
                              files: FileManager = .default) -> Record? {
        if let size = written(documents.appendingPathComponent(programFile), since: started, files: files),
           size >= programIndexBytes {
            return .program
        }
        if written(documents.appendingPathComponent(restartFile), since: started, files: files) != nil {
            return .restart
        }
        return nil
    }

    /// The size of the file at URL, if it was written at STARTED or later.
    private static func written(_ url: URL, since started: Date, files: FileManager) -> Int64? {
        guard let attributes = try? files.attributesOfItem(atPath: url.path),
              let modified = attributes[.modificationDate] as? Date, modified >= started,
              let size = attributes[.size] as? NSNumber else { return nil }
        return size.int64Value
    }

    /// How many starts for a record a game gets within `window`: one that
    /// asks again as soon as it starts would start again and again.
    public static let startsInWindow = 3
    public static let window: TimeInterval = 60

    /// The starts the console made for records, by game: each game gets
    /// `startsInWindow` within `window`.
    public struct Starts: Sendable {
        private var made: [String: [Date]] = [:]

        public init() {}

        /// Whether GAME starts again NOW for its record: noted, if so.
        public mutating func allow(_ game: String, now: Date = Date()) -> Bool {
            let recent = (made[game] ?? []).filter { now.timeIntervalSince($0) < CartoucheGameHandoff.window }
            guard recent.count < CartoucheGameHandoff.startsInWindow else {
                made[game] = recent
                return false
            }
            made[game] = recent + [now]
            return true
        }
    }
}
