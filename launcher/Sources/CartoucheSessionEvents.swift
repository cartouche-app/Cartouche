//
//  CartoucheSessionEvents.swift
//  Cartouche
//
//  How a game of nxnative's started and ended, as nxnative itself writes
//  it, from its commit 40cb5847 of 30 November 2026 on, which Cartouche
//  asked for (seedds/nxnative#2998): with DM_EVENTS naming a file, the game
//  appends one JSON object a line to it (nxnative's docs/frontends.md,
//  "Session events"). "start" once, just before the game runs, after
//  nxnative's settings screen and its checks; "end" at most once: quit,
//  crash (with the signal, or the exit code of a stop nxnative made: 42,
//  the game's own svcBreak, 86, its memory watchdog, 87, no room left for
//  the memory it keeps in files, CartoucheGameRoom), gpu_lost or
//  boot_failed. A start with no end is a process the system ended: iOS
//  for its memory, or a game the player closed in the background.
//
//  Before each start, Cartouche names the file in the game's env.txt, on
//  the iPhone (CartoucheGameActions.prepareStart) and on the Mac
//  (MacGames.play), and reads a session's lines as it reads its log
//  (CartoucheTelemetry.collect, CartoucheMacSessions): the end nxnative
//  told is the session's, no longer one guessed from the log's words, which
//  nxnative keeps as diagnostics, not as an interface. A game built before
//  that commit writes none, and its end is read from its log as before.
//  The file stays on the device: a report says only how the game ended
//  (CartoucheGameMeasures.End.told).
//
//  Platform-independent: tested on its own by launcher/Package.swift.
//

import Foundation

public enum CartoucheSessionEvents {
    /// nxnative's variable: the file it appends a game's events to. A
    /// relative path, on the iPhone, is under the game's Documents.
    public static let key = "DM_EVENTS"
    static let note = "# Cartouche: how the game starts and ends, which its measurements read."
    /// On the iPhone, in the game's data folder, beside the texts Cartouche
    /// gives the game (CartoucheGameTexts.file).
    public static let file = "Library/Cartouche/session-events.jsonl"
    /// As the game's env.txt names it on the iPhone: from its Documents,
    /// wherever Cartouche's folders are, as the cheats' folder is not.
    static let fromDocuments = "../" + file
    /// On the Mac, in the game's folder, beside its env.txt.
    public static let macFile = "session-events.jsonl"
    /// The schema read: nxnative grows it by optional fields only.
    static let schema = 1
    /// Past this size, the file keeps its last lines only, before a start:
    /// those of the two sessions whose logs nxnative keeps are a few.
    static let maximumBytes = 64 << 10
    static let keptBytes = 16 << 10
    /// The most of the file read: a game started from the Finder or the
    /// Dock adds to it without a start of Cartouche's to cut it.
    static let readBytes = 1 << 20
    /// nxnative's exit code when it stopped the game for lack of room for
    /// its memory kept in files (CartoucheGameRoom).
    static let roomExit = 87

    /// How the session ended, as nxnative wrote it.
    public struct End: Equatable, Sendable {
        /// quit, crash, gpu_lost or boot_failed.
        public var outcome: String
        /// The signal of a crash.
        public var signal: Int?
        /// The exit code of a stop nxnative made itself.
        public var exitCode: Int?
    }

    /// A session's events.
    public struct Session: Equatable, Sendable {
        /// The game ran: nxnative wrote its start.
        public var started: Bool
        public var end: End?
    }

    // MARK: Before a start

    /// Before a start of the game whose data folder is HOME on the iPhone:
    /// its env.txt names the file, from its Documents.
    public static func prepareStart(home: URL) throws {
        try prepareStart(documents: home.appendingPathComponent("Documents", isDirectory: true),
                         file: home.appendingPathComponent(file), value: fromDocuments)
    }

    /// Before a start of the game whose folder is DOCUMENTS on the Mac,
    /// where its env.txt is: the file named whole, as nxnative's launcher
    /// reads it before it enters the game's folder. Returns the file, which
    /// the start's environment names too.
    @discardableResult
    public static func prepareStart(macFolder documents: URL) throws -> URL {
        let url = documents.appendingPathComponent(macFile)
        try prepareStart(documents: documents, file: url, value: url.path)
        return url
    }

    /// The line of the env.txt in DOCUMENTS that names the file as VALUE,
    /// the file at FILE, its folder made, cut to its last lines once it
    /// grew past maximumBytes.
    static func prepareStart(documents: URL, file: URL, value: String) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        trim(file)
        try CartoucheEnvLine.write(value, key: key, note: note, documents: documents)
    }

    static func trim(_ url: URL) {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue,
              size > maximumBytes, let data = try? Data(contentsOf: url) else { return }
        var kept = data.suffix(keptBytes)
        // From a whole line.
        if let newline = kept.firstIndex(of: UInt8(ascii: "\n")) {
            kept = kept[kept.index(after: newline)...]
        }
        try? Data(kept).write(to: url, options: .atomic)
    }

    // MARK: A session's events

    /// The events at URL of the session whose log was created at CREATED
    /// and last written at MODIFIED; nil without any.
    public static func session(at url: URL, created: Date, modified: Date) -> Session? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > UInt64(readBytes) ? size - UInt64(readBytes) : 0)
        guard let data = try? handle.readToEnd() else { return nil }
        return session(in: String(decoding: data, as: UTF8.self), created: created, modified: modified)
    }

    /// The events at URL of the session that Cartouche started at STARTED,
    /// up to NOW: Cartouche notes a start before the game's process runs,
    /// and once the one before has ended.
    static func session(at url: URL, since started: Date, now: Date = Date()) -> Session? {
        session(at: url, created: started.addingTimeInterval(before), modified: now)
    }

    /// nxnative creates the log as its process starts, before it writes a
    /// start, and writes an end before its last lines, or as it exits,
    /// after them: a session's events are those of the first process to
    /// write one from a second before the log was created, a second the
    /// clocks may round, to a little after it was last written.
    static let before: TimeInterval = 1
    static let after: TimeInterval = 10

    static func session(in text: String, created: Date, modified: Date) -> Session? {
        let from = created.timeIntervalSince1970 - before
        let to = modified.timeIntervalSince1970 + after
        var pid: Int?
        var session = Session(started: false, end: nil)
        for line in text.split(whereSeparator: \.isNewline) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  (object["schema"] as? NSNumber)?.intValue == schema,
                  let event = object["ev"] as? String,
                  let time = (object["t"] as? NSNumber)?.doubleValue, time >= from, time <= to,
                  let process = (object["pid"] as? NSNumber)?.intValue else { continue }
            if pid == nil { pid = process }
            guard process == pid else { continue }
            switch event {
            case "start":
                session.started = true
            case "end":
                guard session.end == nil, let outcome = object["outcome"] as? String else { continue }
                session.end = End(outcome: outcome, signal: (object["sig"] as? NSNumber)?.intValue,
                                  exitCode: (object["exit_code"] as? NSNumber)?.intValue)
            default:
                continue
            }
        }
        return pid == nil ? nil : session
    }
}

extension CartoucheGameMeasures {
    /// The measures of a session whose events are SESSION: its end as
    /// nxnative told it, where it did, in the words a report has for one
    /// read from the log (End.kind, End.cause). Where it crashed stays the
    /// log's, for the same signal. Without an end told, as the log says.
    func told(_ session: CartoucheSessionEvents.Session?) -> CartoucheGameMeasures {
        guard let told = session?.end else { return self }
        let loggedCrash = self.end?.kind == "crash" ? self.end : nil
        var end: End
        switch told.outcome {
        case "quit":
            end = End(kind: "quit")
        case "boot_failed":
            end = End(kind: "boot-failed")
        case "gpu_lost":
            // On an iPhone, the abort that follows, which the log tells.
            end = End(kind: "crash", signal: loggedCrash?.signal, pc: loggedCrash?.pc, lr: loggedCrash?.lr, cause: "gpuLost")
        case "crash":
            if let signal = told.signal {
                let same = loggedCrash?.signal == signal
                end = End(kind: "crash", signal: signal, pc: same ? loggedCrash?.pc : nil, lr: same ? loggedCrash?.lr : nil)
            } else if told.exitCode == CartoucheSessionEvents.roomExit {
                // As the log tells it (CartoucheGameLogReader, its sixth reading).
                end = End(kind: "unknown", cause: "diskFull", exitCode: told.exitCode)
            } else {
                end = End(kind: "crash", exitCode: told.exitCode)
            }
        default:
            // An outcome a later schema may add: the log's.
            return self
        }
        end.told = true
        var measures = self
        measures.end = end
        return measures
    }
}
