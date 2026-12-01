//
//  MacGamesTests.swift
//  BuilderKitTests
//
//  The games played on this Mac, on what needs no game: the processes the
//  builder follows, the saves folder it uses, the sending of their shader
//  lists, which follows the measurements switch, and the newest list of the
//  pipelines they prepare, which comes before each start (MacGames.swift).
//  A game played from end to end is in EndToEndTests.swift.
//

import CartoucheCore
import Foundation
import XCTest
@testable import BuilderKit

/// A saves folder on a connection, as the console reaches it: none of it
/// is asked here.
private final class Connection: MacConnectionSavesDriver, @unchecked Sendable {
    let connection = UUID()
    let path = "Cartouche/Saves"
    var place: String { connection.uuidString + "|" + path }

    func sync(_ game: MacSaveGame, documents: URL, base: Data?, fetching: Bool, leaving: @escaping @Sendable () -> Bool,
              quiet: @Sendable () -> Bool, replacing: String?, kits: Bool) async throws -> MacConnectionOutcome {
        throw MacSavesError.offline
    }

    func putBack(_ name: String, of game: MacSaveGame, documents: URL, base: Data?,
                 quiet: @Sendable () -> Bool) async throws -> MacConnectionOutcome {
        throw MacSavesError.offline
    }

    func copies(of game: MacSaveGame, documents: URL) async throws -> [MacSaveCopyInfo] { [] }
}

/// The games' preferences, in memory, as the tests give them to MacGames.
private final class GamePreferences: @unchecked Sendable {
    var flags: [String: [String: Bool]] = [:]
    var strings: [String: [String: String]] = [:]

    func sends(_ domain: String) -> Bool { flags[domain]?[CartouchePrewarmUpload.key] ?? true }
}

/// The requests a test's GitHub had.
private final class Asked: @unchecked Sendable {
    private let lock = NSLock()
    private var requests: [URLRequest] = []

    func add(_ request: URLRequest) {
        lock.lock()
        requests.append(request)
        lock.unlock()
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return requests.count
    }
}

final class MacGamesTests: XCTestCase {
    /// LaunchServices says -1 of a game that ended as soon as it started,
    /// which kill() takes for every process the builder may signal, and 0
    /// for its own group: neither is a game running.
    func testOnlyAProcessOfItsOwnIsAlive() {
        XCTAssertFalse(MacGames.alive(-1))
        XCTAssertFalse(MacGames.alive(0))
        XCTAssertTrue(MacGames.alive(getpid()))
    }

    /// A game paused for its controller has its processes stopped, as
    /// SIGSTOP leaves them, and they go on with SIGCONT
    /// (docs/decisions/166.md).
    func testAGamesProcessesStopAndGoOn() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sleep")
        process.arguments = ["30"]
        try process.run()
        defer { process.terminate() }
        let pid = process.processIdentifier
        XCTAssertFalse(MacGames.isStopped(pid))

        MacGames.signal([pid], SIGSTOP)
        XCTAssertTrue(waitFor { MacGames.isStopped(pid) }, "stopped")
        XCTAssertTrue(process.isRunning, "stopped, not ended")
        MacGames.signal([pid], SIGCONT)
        XCTAssertTrue(waitFor { !MacGames.isStopped(pid) }, "it goes on")

        // Neither stopped nor signalled: what is no process of a game's.
        XCTAssertFalse(MacGames.isStopped(-1))
        XCTAssertFalse(MacGames.isStopped(0))
        XCTAssertFalse(MacGames.isStopped(getpid()))
    }

    /// Whether CONDITION holds within 5 seconds, looked at every 10 ms.
    private func waitFor(_ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while !condition() {
            guard Date() < deadline else { return false }
            usleep(10_000)
        }
        return true
    }

    /// The saves folder: the Mac's own, or the iPhone's on a connection,
    /// the one in use staying when it is the same.
    @MainActor
    func testTheSavesFolderIsTheMacsOrTheIPhonesOnAConnection() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("mac-games-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let games = MacGames(store: root.appendingPathComponent("mac-saves.json"), scratch: root.appendingPathComponent("scratch"),
                             games: root.appendingPathComponent("nxnative", isDirectory: true), sample: true)
        XCTAssertNil(games.folder)
        let own = root.appendingPathComponent("Saves", isDirectory: true)
        games.use(saves: own)
        XCTAssertEqual(games.folder?.place, "mac|" + own.standardizedFileURL.path)
        XCTAssertNil(games.folder?.connection)

        let connection = Connection()
        games.use(connection: connection)
        let used = try XCTUnwrap(games.folder as? MacConnectionSaves)
        XCTAssertEqual(used.place, connection.place)
        XCTAssertEqual(used.connection, connection.connection)
        XCTAssertEqual(used.path, "Cartouche/Saves")
        // Told again: the same one stays, with what it holds.
        games.use(connection: connection)
        XCTAssertTrue(games.folder === used)
        // Turned off.
        games.use(saves: nil)
        XCTAssertNil(games.folder)
    }

    /// An app of a game, NAME.app in ROOT, with its title ID and bundle
    /// identifier, as the builder makes them.
    /// A game's app, with RESOURCES, empty files in its Contents/Resources.
    private func gameApp(_ name: String, titleID: String, in root: URL, resources: [String] = []) throws -> MacGameApp {
        let url = root.appendingPathComponent(name + ".app", isDirectory: true)
        try FileManager.default.createDirectory(at: url.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        for resource in resources {
            let file = url.appendingPathComponent("Contents/Resources/" + resource)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: file)
        }
        let info: [String: Any] = ["DMTitleID": titleID, "CFBundleName": name, "CFBundleIdentifier": "org.nxnative." + titleID]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: url.appendingPathComponent("Contents/Info.plist"))
        return try XCTUnwrap(MacGameApp(url: url))
    }

    /// nxnative's own sending of a game's shader list follows the
    /// measurements switch in each game's preferences: as the builder
    /// learns of the games' apps and as the switch turns, so that a start
    /// from the Dock follows it too (docs/decisions/185.md).
    @MainActor
    func testTheGamesSendingOfTheirShaderListsFollowsTheMeasurements() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("mac-games-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let preferences = GamePreferences()
        let games = MacGames(store: root.appendingPathComponent("mac-saves.json"), scratch: root.appendingPathComponent("scratch"),
                             games: root.appendingPathComponent("nxnative", isDirectory: true),
                             logs: root.appendingPathComponent("logs", isDirectory: true),
                             preference: { _, _ in nil }, keep: { _, _, _ in },
                             flag: { key, domain in preferences.flags[domain]?[key] },
                             keepFlag: { key, value, domain in preferences.flags[domain, default: [:]][key] = value })
        let dread = try gameApp("Dread", titleID: "010093801237C000", in: root)
        let kirby = try gameApp("Kirby", titleID: "01004D300C5AE000", in: root)

        // On: the games are left as nxnative sets them, sending.
        games.use(apps: [dread])
        XCTAssertTrue(preferences.flags.isEmpty)
        // Off: every game known stops sending.
        games.sendsShaderLists = false
        XCTAssertFalse(preferences.sends(dread.bundleID))
        // A game the builder learns of while off stops too.
        games.use(apps: [dread, kirby])
        XCTAssertFalse(preferences.sends(kirby.bundleID))
        // On again: what Cartouche turned off is given back.
        games.sendsShaderLists = true
        XCTAssertTrue(preferences.sends(dread.bundleID))
        XCTAssertTrue(preferences.sends(kirby.bundleID))
        XCTAssertNil(preferences.flags[dread.bundleID]?[CartouchePrewarmUpload.key])
        XCTAssertNil(preferences.flags[dread.bundleID]?[CartouchePrewarmUpload.mark])

        // A game the player turned off in nxnative's window stays off.
        preferences.flags[kirby.bundleID] = [CartouchePrewarmUpload.key: false]
        games.sendsShaderLists = false
        games.sendsShaderLists = true
        XCTAssertFalse(preferences.sends(kirby.bundleID))
    }

    /// Before a start, the newest list of the pipelines a game drawn with
    /// NVN prepares comes from nxnative's repository into its folder, beside
    /// its saves, where it reads it, with its ETag in its preferences, where
    /// nxnative's own button keeps it; nothing is asked while the
    /// measurements are off, nor for a game drawn otherwise
    /// (docs/decisions/200.md).
    @MainActor
    func testTheNewestPrewarmListComesBeforeAStartWhileTheMeasurementsAreOn() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("mac-games-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let preferences = GamePreferences()
        let games = MacGames(store: root.appendingPathComponent("mac-saves.json"), scratch: root.appendingPathComponent("scratch"),
                             games: root.appendingPathComponent("nxnative", isDirectory: true),
                             logs: root.appendingPathComponent("logs", isDirectory: true),
                             preference: { key, domain in preferences.strings[domain]?[key] },
                             keep: { key, value, domain in preferences.strings[domain, default: [:]][key] = value },
                             flag: { key, domain in preferences.flags[domain]?[key] },
                             keepFlag: { key, value, domain in preferences.flags[domain, default: [:]][key] = value })
        // One of nxnative's lists, gzipped as its repository keeps them: an
        // R line and a C line.
        let list = try XCTUnwrap(Data(base64Encoded: "H4sIAAAAAAAA/1NWCChKLU8sylUoTk1NUcjJLC7hCuJMTBqFo3AU0gpyOXMaGBoZm5iamVtYJiYlp6SmxSdxAQBTLI5TjAMAAA=="))
        let asked = Asked()
        games.loadPrewarmList = { request in
            asked.add(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["ETag": "\"seed\""])!
            return (list, response)
        }
        let dread = try gameApp("Dread", titleID: "010093801237C000", in: root, resources: ["dm/c1_full.tsv", "dm/shader_map.tsv"])
        let placed = root.appendingPathComponent("nxnative/010093801237C000/pso_manifest.tsv.gz")

        games.sendsShaderLists = false
        let off = await games.askPrewarmList(dread)?.value
        XCTAssertEqual(off, .off)
        XCTAssertEqual(asked.count, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: placed.path))

        games.sendsShaderLists = true
        let on = await games.askPrewarmList(dread)?.value
        XCTAssertEqual(on, .placed(rows: 2))
        XCTAssertEqual(asked.count, 1)
        XCTAssertEqual(try Data(contentsOf: placed), list)
        XCTAssertEqual(preferences.strings[dread.bundleID]?[CartouchePrewarmList.etagKey], "\"seed\"")
        XCTAssertEqual(preferences.strings[dread.bundleID]?[CartouchePrewarmList.rowsKey], "2")
        let again = await games.askPrewarmList(dread)?.value
        XCTAssertEqual(again, .notDue)

        // Drawn with Vulkan, or with several programs: none is asked.
        let vulkan = try gameApp("Galaxy", titleID: "010099C022B96000", in: root, resources: ["dm/shader_map.tsv"])
        XCTAssertNil(games.askPrewarmList(vulkan))
        let programs = try gameApp("Programs", titleID: "0100F2C0115B6000", in: root, resources: ["dm/c1_full.tsv", "dm/programs.txt"])
        XCTAssertNil(games.askPrewarmList(programs))
    }

    /// The Bools of another app's preferences, through cfprefsd: a Bool,
    /// which nxnative's launcher reads as one (an "0" would count as on),
    /// and nil removes it.
    func testAGamesFlagIsABool() throws {
        let domain = "app.cartouche.tests.prewarm-\(UUID().uuidString)"
        defer {
            MacGames.keepFlag(CartouchePrewarmUpload.key, nil, domain)
            let file = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Preferences/" + domain + ".plist")
            try? FileManager.default.removeItem(at: file)
        }
        XCTAssertNil(MacGames.flag(CartouchePrewarmUpload.key, domain))
        MacGames.keepFlag(CartouchePrewarmUpload.key, false, domain)
        XCTAssertEqual(MacGames.flag(CartouchePrewarmUpload.key, domain), false)
        XCTAssertEqual(CFPreferencesCopyAppValue(CartouchePrewarmUpload.key as CFString, domain as CFString) as? Bool, false)
        XCTAssertNil(MacGames.preference(CartouchePrewarmUpload.key, domain), "no string")
        MacGames.keepFlag(CartouchePrewarmUpload.key, nil, domain)
        XCTAssertNil(MacGames.flag(CartouchePrewarmUpload.key, domain))
    }
}
