//
//  CartoucheSessionEventsTests.swift
//  CartoucheCoreTests
//
//  How a game started and ended, as nxnative writes it in its session
//  events (DM_EVENTS): the file Cartouche names in the game's env.txt
//  before a start, a session's lines among those of the others, and the end
//  a report then says.
//

@testable import CartoucheCore
import Foundation
import XCTest

final class CartoucheSessionEventsTests: XCTestCase {
    private typealias Session = CartoucheSessionEvents.Session
    private typealias Told = CartoucheSessionEvents.End
    private typealias End = CartoucheGameMeasures.End

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("session-events-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// The session's log: created at 1_800_000_000, last written half an
    /// hour later.
    private let created = Date(timeIntervalSince1970: 1_800_000_000)
    private var modified: Date { created.addingTimeInterval(1_800) }

    /// A line as nxnative writes it.
    private func line(_ event: String, at seconds: Double, pid: Int, _ more: String = "") -> String {
        let time = String(format: "%.3f", created.timeIntervalSince1970 + seconds)
        let meta = #","title_id":"0100152000022000","version":"3.0.3","commit":"40cb584772cc","chain":null"#
        let head: String = #"{"schema":1,"ev":""# + event + #"","t":"# + time
        let tail: String = #","pid":"# + String(pid) + more + (event == "start" ? meta : "")
        return head + tail + "}"
    }

    // MARK: A session's lines

    /// The session's own lines, among those of the session before, which
    /// ended a moment before its log was created, and of the next.
    func testASessionsLinesAreThoseOfItsProcessFromItsLogsBirth() {
        let text = [
            line("start", at: -1_200, pid: 400),
            line("end", at: -2, pid: 400, #","outcome":"quit""#),
            line("start", at: 14.5, pid: 512),
            line("end", at: 1_799.2, pid: 512, #","outcome":"crash","sig":11"#),
            line("start", at: 1_830, pid: 640),
        ].joined(separator: "\n") + "\n"
        XCTAssertEqual(CartoucheSessionEvents.session(in: text, created: created, modified: modified),
                       Session(started: true, end: Told(outcome: "crash", signal: 11, exitCode: nil)))
        // An end written as the process exits, after the log's last line.
        let quit = [line("start", at: 3, pid: 512), line("end", at: 1_800.4, pid: 512, #","outcome":"quit""#)].joined(separator: "\n")
        XCTAssertEqual(CartoucheSessionEvents.session(in: quit, created: created, modified: modified),
                       Session(started: true, end: Told(outcome: "quit")))
        // Killed by the system: a start, no end.
        XCTAssertEqual(CartoucheSessionEvents.session(in: line("start", at: 3, pid: 512), created: created, modified: modified),
                       Session(started: true, end: nil))
        // A game that did not boot: an end alone, with what it was.
        let boot = line("end", at: 0.4, pid: 512, #","outcome":"boot_failed","title_id":"0100152000022000""#)
        XCTAssertEqual(CartoucheSessionEvents.session(in: boot, created: created, modified: modified),
                       Session(started: false, end: Told(outcome: "boot_failed")))
        // None in its time: no session, as for a game built before them.
        XCTAssertNil(CartoucheSessionEvents.session(in: line("start", at: -60, pid: 400), created: created, modified: modified))
        XCTAssertNil(CartoucheSessionEvents.session(in: "", created: created, modified: modified))
    }

    /// A line of another schema, one cut short, another process's within
    /// the same time, a second end: none is the session's.
    func testOnlyTheFirstProcessesLinesOfSchemaOneCount() {
        let text = [
            #"{"schema":2,"ev":"start","t":1800000002.000,"pid":512}"#,
            #"{"schema":1,"ev":"start","t":1800000"#,
            line("start", at: 3, pid: 512),
            line("end", at: 9, pid: 777, #","outcome":"gpu_lost""#),
            line("end", at: 600, pid: 512, #","outcome":"crash","exit_code":42,"later":true"#),
            line("end", at: 601, pid: 512, #","outcome":"quit""#),
        ].joined(separator: "\n")
        XCTAssertEqual(CartoucheSessionEvents.session(in: text, created: created, modified: modified),
                       Session(started: true, end: Told(outcome: "crash", signal: nil, exitCode: 42)))
    }

    /// The file read whole, as the reports read it.
    func testAFileIsReadAsItsText() throws {
        let url = root.appendingPathComponent("session-events.jsonl")
        try Data((line("start", at: 2, pid: 9) + "\n" + line("end", at: 50, pid: 9, #","outcome":"gpu_lost""#) + "\n").utf8)
            .write(to: url)
        XCTAssertEqual(CartoucheSessionEvents.session(at: url, created: created, modified: modified),
                       Session(started: true, end: Told(outcome: "gpu_lost")))
        XCTAssertNil(CartoucheSessionEvents.session(at: root.appendingPathComponent("none.jsonl"), created: created, modified: modified))
    }

    // MARK: The end a report says

    private func measures(_ end: End?) -> CartoucheGameMeasures {
        var measures = CartoucheGameMeasures()
        measures.frames = 54_000
        measures.end = end
        return measures
    }

    private func told(_ outcome: String, signal: Int? = nil, exitCode: Int? = nil, logged: End? = nil) -> End? {
        measures(logged).told(Session(started: true, end: Told(outcome: outcome, signal: signal, exitCode: exitCode))).end
    }

    /// Each end nxnative tells, in a report's words, told: no longer the
    /// log's guess, which said nothing of a stop nxnative made itself.
    func testAnEndToldIsTheSessionsInAReportsWords() {
        let guessed = End(kind: "memory-likely")
        XCTAssertEqual(told("quit", logged: guessed), End(kind: "quit", told: true))
        XCTAssertEqual(told("boot_failed", logged: guessed), End(kind: "boot-failed", told: true))
        XCTAssertEqual(told("crash", exitCode: 42, logged: End(kind: "unknown")), End(kind: "crash", exitCode: 42, told: true))
        XCTAssertEqual(told("crash", exitCode: 86, logged: guessed), End(kind: "crash", exitCode: 86, told: true))
        // No room for its memory in files: as the log says it.
        XCTAssertEqual(told("crash", exitCode: 87, logged: End(kind: "unknown", cause: "diskFull")),
                       End(kind: "unknown", cause: "diskFull", exitCode: 87, told: true))
        // A crash: where, as its log says, for the same signal.
        let logged = End(kind: "crash", signal: 11, pc: "main+0x1a2b3c", lr: "main+0x1a2b00")
        XCTAssertEqual(told("crash", signal: 11, logged: logged),
                       End(kind: "crash", signal: 11, pc: "main+0x1a2b3c", lr: "main+0x1a2b00", told: true))
        XCTAssertEqual(told("crash", signal: 14, logged: logged), End(kind: "crash", signal: 14, told: true))
        XCTAssertEqual(told("crash", signal: 10, logged: nil), End(kind: "crash", signal: 10, told: true))
        // The GPU taken away: on an iPhone, the abort that follows.
        let abort = End(kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c")
        XCTAssertEqual(told("gpu_lost", logged: abort),
                       End(kind: "crash", signal: 6, pc: "__pthread_kill+0x8", lr: "pthread_kill+0x10c", cause: "gpuLost", told: true))
        XCTAssertEqual(told("gpu_lost", logged: End(kind: "quit")), End(kind: "crash", cause: "gpuLost", told: true))
    }

    /// No end told, or one a later schema adds: the log's, as before.
    func testWithoutAnEndToldTheLogsStays() {
        let logged = measures(End(kind: "memory-likely"))
        XCTAssertEqual(logged.told(nil), logged)
        XCTAssertEqual(logged.told(Session(started: true, end: nil)), logged)
        XCTAssertEqual(logged.told(Session(started: true, end: Told(outcome: "suspended"))), logged)
    }

    /// A report says the end told, and its exit code.
    func testAReportSaysTheEndToldAndItsExitCode() throws {
        let end = try XCTUnwrap(told("crash", exitCode: 42))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(end)) as? [String: Any])
        XCTAssertEqual(json["kind"] as? String, "crash")
        XCTAssertEqual(json["exitCode"] as? Int, 42)
        XCTAssertEqual(json["told"] as? Bool, true)
        XCTAssertEqual(Set(json.keys), ["kind", "exitCode", "told"])
        // One read from the log says neither.
        let logged = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(End(kind: "quit")))
            as? [String: Any])
        XCTAssertEqual(Set(logged.keys), ["kind"])
    }

    // MARK: Before a start

    /// On the iPhone, the game's env.txt names the file from its
    /// Documents, wherever Cartouche's folders are; the player's lines stay,
    /// and a start after it writes the line once.
    func testTheIPhonesEnvFileNamesTheFileFromTheGamesDocuments() throws {
        let home = root.appendingPathComponent("Data/Application/GAME", isDirectory: true)
        let documents = home.appendingPathComponent("Documents", isDirectory: true)
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        let env = documents.appendingPathComponent("env.txt")
        try Data("DM_LANG=fr\n".utf8).write(to: env)
        try CartoucheSessionEvents.prepareStart(home: home)
        try CartoucheSessionEvents.prepareStart(home: home)
        XCTAssertEqual(try String(contentsOf: env, encoding: .utf8),
                       "DM_LANG=fr\n" + CartoucheSessionEvents.note + "\nDM_EVENTS=../Library/Cartouche/session-events.jsonl\n")
        // Its folder is there for nxnative, which makes the file alone.
        var folder: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Cartouche").path, isDirectory: &folder))
        XCTAssertTrue(folder.boolValue)
        // nxnative's path from the game's Documents is Cartouche's file.
        XCTAssertEqual(documents.appendingPathComponent(CartoucheSessionEvents.fromDocuments).standardizedFileURL.path,
                       home.appendingPathComponent(CartoucheSessionEvents.file).standardizedFileURL.path)
    }

    /// On the Mac, in the game's folder, named whole.
    func testTheMacsEnvFileNamesTheWholePath() throws {
        let folder = root.appendingPathComponent("Application Support/nxnative/0100152000022000", isDirectory: true)
        let url = try CartoucheSessionEvents.prepareStart(macFolder: folder)
        XCTAssertEqual(url, folder.appendingPathComponent("session-events.jsonl"))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("env.txt"), encoding: .utf8),
                       CartoucheSessionEvents.note + "\nDM_EVENTS=" + url.path + "\n")
    }

    /// A file grown past its size keeps its last whole lines before a
    /// start: those of the sessions not read yet.
    func testAFileGrownLongKeepsItsLastLines() throws {
        let home = root.appendingPathComponent("GAME", isDirectory: true)
        let url = home.appendingPathComponent(CartoucheSessionEvents.file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var lines: [String] = []
        var pid = 1
        while lines.joined(separator: "\n").utf8.count <= CartoucheSessionEvents.maximumBytes {
            lines.append(line("start", at: Double(pid), pid: pid))
            lines.append(line("end", at: Double(pid) + 0.5, pid: pid, #","outcome":"quit""#))
            pid += 1
        }
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url)
        try CartoucheSessionEvents.prepareStart(home: home)
        let kept = try String(contentsOf: url, encoding: .utf8)
        XCTAssertLessThanOrEqual(kept.utf8.count, CartoucheSessionEvents.keptBytes)
        XCTAssertTrue(kept.hasPrefix("{\"schema\":1,"), String(kept.prefix(40)))
        XCTAssertTrue(kept.hasSuffix(lines.last! + "\n"))
        // A short one stays whole.
        let short = line("start", at: 1, pid: 1) + "\n"
        try Data(short.utf8).write(to: url)
        try CartoucheSessionEvents.prepareStart(home: home)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), short)
    }
}
