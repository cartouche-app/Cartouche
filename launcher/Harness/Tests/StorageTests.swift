//
//  StorageTests.swift
//  CartoucheHarnessTests
//
//  The player's games folder and saves folder, here folders of the
//  iPhone's picked once (CartoucheStorageFolder.swift), as Cartouche uses
//  any of the player's servers: the games it lists there
//  (CartoucheStoredGames), a game installed from there, read where it sits
//  (CartoucheGameActions install(stored:), CartoucheZip), the games that
//  stay in the library when the folder cannot be read
//  (CartoucheFolderReading), a game copied there that installs again as it
//  was, and a game's saves, which go there after a game and come back with
//  its next install (CartoucheSaveBackups), or once the player chose again
//  the folder iOS no longer opens (CartoucheGoneFolderQuestion.swift).
//  Several games folders at once: a game in two shows once, from one whose
//  server answers, and an install goes on from its next copy when the one
//  offered does not answer (CartoucheGameCopies.swift).
//  The servers themselves are tested on their own, against real ones
//  (launcher/StorageTests).
//

import Combine
import Network
import XCTest
@testable import CartoucheHarness

final class StorageTests: HarnessCase {
    private var stored: CartoucheStoredGames { CartoucheStoredGames.shared }

    /// Puts GAME's IPA in FOLDER at PATH, as the player copies one there.
    @discardableResult
    private func put(_ game: HarnessGame, in folder: URL, at path: String) throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: try HarnessIPA.game(game), to: url)
        return url
    }

    /// The files of GAME's IPA, by their path in the game's bundle.
    private func bundleFiles(of game: HarnessGame) -> [(path: String, entry: HarnessZip.Entry)] {
        let top = "Payload/" + game.bundleName + "/"
        return game.files.filter { $0.kind == .file && $0.name.hasPrefix(top) }
            .map { (path: String($0.name.dropFirst(top.count)), entry: $0) }
    }

    /// Fails unless APP's bundle holds GAME's files as its IPA has them.
    private func assertInstalled(_ app: LCAppModel, as game: HarnessGame,
                                 file: StaticString = #filePath, line: UInt = #line) throws {
        let bundle = try bundle(of: app)
        XCTAssertEqual(app.appInfo.bundleIdentifier(), game.bundleIdentifier, file: file, line: line)
        for (path, entry) in bundleFiles(of: game) {
            XCTAssertTrue(installedFile(bundle.appendingPathComponent(path), holds: entry.data),
                          "\(path) is in the installed game as in its IPA", file: file, line: line)
            let attributes = try? FileManager.default.attributesOfItem(atPath: bundle.appendingPathComponent(path).path)
            XCTAssertEqual((attributes?[.posixPermissions] as? NSNumber)?.intValue, Int(entry.mode), "\(path)'s mode",
                           file: file, line: line)
        }
        XCTAssertTrue(HarnessLC.signatureIsValid(bundle.appendingPathComponent(game.executable).path), "signed",
                      file: file, line: line)
    }

    // MARK: The games folder

    func testTheGamesFolderListsTheGamesInItAndOneLevelDown() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let named = HarnessGame.plain(0)
        let unnamed = HarnessGame.plain(1)
        // As Cartouche names the IPAs it writes, and as a dump may be named.
        let namedPath = "\(named.name) [\(named.titleId)].ipa"
        try put(named, in: folder, at: namedPath)
        try put(unnamed, in: folder, at: "Switch 2/dump.ipa")
        // An app that is no game, and a file that is no IPA, are not listed.
        try FileManager.default.copyItem(at: try HarnessIPA.app(), to: folder.appendingPathComponent("Notes.ipa"))
        try Data("Mes jeux".utf8).write(to: folder.appendingPathComponent("README.txt"))

        await stored.reload()
        XCTAssertNil(stored.problem)
        XCTAssertEqual(stored.serverName, "Jeux")
        XCTAssertEqual(Set(stored.games.map(\.path)), [namedPath, "Switch 2/dump.ipa"])

        // Known by its Info.plist, read where it sits.
        let dump = try XCTUnwrap(stored.games.first { $0.path == "Switch 2/dump.ipa" })
        XCTAssertTrue(dump.isGame)
        XCTAssertEqual(dump.titleId, unnamed.titleId.uppercased())
        XCTAssertEqual(dump.bundleId, unnamed.bundleIdentifier)
        XCTAssertEqual(dump.displayName, unnamed.name)
        XCTAssertEqual(dump.name, unnamed.name)
        XCTAssertEqual(dump.version, unnamed.version)
        XCTAssertEqual(dump.build?.commit, unnamed.commit)
        XCTAssertEqual(dump.build?.builtAt, unnamed.files.first { $0.name.hasSuffix(".app/Info.plist") }?.date,
                       "when the IPA was built: its Info.plist's time")
        XCTAssertEqual(dump.size, UInt64(try Data(contentsOf: folder.appendingPathComponent("Switch 2/dump.ipa")).count))
        let byName = try XCTUnwrap(stored.games.first { $0.path == namedPath })
        XCTAssertEqual(byName.titleId, named.titleId.uppercased())
        XCTAssertTrue(byName.isGame)
        XCTAssertEqual(stored.game(titleId: nil, bundleId: unnamed.bundleIdentifier)?.path, "Switch 2/dump.ipa")
    }

    func testAGameInstallsFromTheGamesFolderReadWhereItSits() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain(2)
        let ipa = try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        let found = try XCTUnwrap(stored.games.first)

        let stages = HarnessBox<[String]>([])
        let installedApp = try await install(stored: found, stages: stages)
        XCTAssertNil(actions.notice, "\(String(describing: actions.notice))")
        let app = try XCTUnwrap(installedApp)
        try assertInstalled(app, as: game)
        XCTAssertEqual(stages.value, ["reading", "unpacking", "signing"])
        XCTAssertEqual(HarnessLC.signed.count, 1)
        XCTAssertTrue(model.apps.contains(app))
        XCTAssertEqual(CartoucheCatalog.shared.gameTitle(of: app), game.titleId.uppercased())
        // The build Cartouche notes, for the console to offer a newer one.
        XCTAssertEqual(CartoucheInstalledBuilds.shared.build(of: app).commit, game.commit)
        XCTAssertEqual(CartoucheInstalledBuilds.shared.build(of: app).builtAt, found.build?.builtAt)
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipa.path), "the IPA stays in the games folder")
        XCTAssertFalse(FileManager.default.fileExists(atPath: unpackingFolder.path), "the unpacked IPA is gone")
    }

    func testAGameFromTheGamesFolderInstallsAsFromTheFilesPicker() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain(3)
        let fromFiles = try await installed(game)
        let viaLiveContainer = listing(of: try bundle(of: fromFiles))

        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        let viaStorage = try await install(stored: try XCTUnwrap(stored.games.first))
        XCTAssertNil(actions.notice)
        let app = try XCTUnwrap(viaStorage)
        XCTAssertEqual(listing(of: try bundle(of: app)), viaLiveContainer, "the same files either way")
        try assertInstalled(app, as: game)
        XCTAssertEqual(model.apps.count, 1, "the copy from the games folder takes the place of the other")
    }

    /// The Mac keeps one IPA in the games folder for all the player's
    /// iPhones, with the pipeline archive of each one's GPU: this iPhone
    /// takes its own alone (decision 278).
    func testAGameMadeForSeveralIPhonesInstallsFromTheGamesFolderWithTheArchiveOfThisOne() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        var game = HarnessGame.plain(5)
        game.pipelineArchive = true
        let forThisOne = game
        game.archivesOfOtherGPUs = true
        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        let result = try await install(stored: try XCTUnwrap(stored.games.first))
        XCTAssertNil(actions.notice, "\(String(describing: actions.notice))")
        let app = try XCTUnwrap(result)
        try assertInstalled(app, as: forThisOne)
        XCTAssertEqual(listing(of: try bundle(of: app)).filter { $0.hasPrefix("pso/") },
                       ["pso/", "pso/applegpu_g18p.mtl4a", "pso/prebuilt.tsv"])
    }

    func testADamagedIPAInTheGamesFolderIsRefusedAndSaysWhichFile() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain()
        let damaged = try HarnessIPA.damaged(game, in: "romfs.img", named: "Damaged.ipa")
        try FileManager.default.copyItem(at: damaged, to: folder.appendingPathComponent("\(game.name) [\(game.titleId)].ipa"))
        await stored.reload()

        let installedApp = try await install(stored: try XCTUnwrap(stored.games.first))
        XCTAssertNil(installedApp)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        let message = actions.notice?.message ?? ""
        XCTAssertTrue(message.contains("romfs.img is damaged"), message)
        XCTAssertNotNil(actions.notice?.report)
        XCTAssertTrue(model.apps.isEmpty)
        XCTAssertTrue(HarnessLC.signed.isEmpty)
        XCTAssertTrue(listing(of: LCPath.bundlePath).isEmpty, "nothing left in Applications")
        XCTAssertFalse(FileManager.default.fileExists(atPath: unpackingFolder.path))
    }

    /// Stop, on the card of a game that comes from there.
    func testThePlayerStopsAnInstallFromTheGamesFolder() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain()
        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        actions.install(stored: try XCTUnwrap(stored.games.first))
        actions.stop()
        XCTAssertEqual(actions.work?.stopping, true)
        try await waitUntil("the install has stopped") { actions.work == nil }
        XCTAssertNil(actions.notice)
        assertNothingInstalled()
    }

    /// As for an IPA picked in Files (InstallTests), in the words of an
    /// install from the games folder; iOS's own were what the player read.
    func testADiskThatFillsUpOnTheWaySaysTheRoomTheGameTakes() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain()
        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        HarnessLC.diskRoom = 1 << 14
        HarnessLC.patience = 0.5

        let installedApp = try await install(stored: try XCTUnwrap(stored.games.first))
        XCTAssertNil(installedApp)
        XCTAssertEqual(actions.notice?.title, CartoucheText.installFailed)
        let size = Int64(game.files.reduce(0) { $0 + $1.data.count })
        XCTAssertEqual(actions.notice?.message, CartoucheText.installFromStorageNoSpace(
            needed: CartoucheText.storageAmount(bytes: size + 512 << 20), free: CartoucheText.storageAmount(bytes: 0)))
        assertNothingInstalled()
    }

    func testOnAGPUNxnativeRefusesAGameFromTheGamesFolderAsksFirstToo() async throws {
        HarnessLC.readsBCTextures = false
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain()
        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        await stored.reload()
        let found = try XCTUnwrap(stored.games.first)

        actions.install(stored: found)
        XCTAssertNil(actions.work)
        let question = try XCTUnwrap(actions.installQuestion)
        XCTAssertEqual(question.source, .stored(found))
        XCTAssertEqual(question.name, game.name)
        actions.installAnyway(question)
        XCTAssertEqual(actions.work?.kind, .installing)
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        try assertInstalled(try XCTUnwrap(app(game.bundleIdentifier)), as: game)
    }

    /// On a GPU that reads no BC texture, a game on the Mac or in a games
    /// folder whose build converts them says so before it is installed,
    /// as an installed one's does: Cartouche reads its executable where the
    /// IPA sits, once, and keeps it with the list. nxnative's own build
    /// keeps the warning.
    func testOnAGPUWithoutBCAGameFromTheGamesFolderSaysItsBuildConverts() async throws {
        HarnessLC.readsBCTextures = false
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let picks = HarnessCatalog.drawnWithNVN
        XCTAssertGreaterThanOrEqual(picks.count, 2)
        var converted = HarnessGame.plain(picks[0])
        converted.convertsBC = true
        let upstream = HarnessGame.plain(picks[1])
        try put(converted, in: folder, at: "\(converted.name) [\(converted.titleId)].ipa")
        try put(upstream, in: folder, at: "\(upstream.name) [\(upstream.titleId)].ipa")
        await stored.reload()
        try await waitUntil("both builds are read") {
            stored.games.count == 2 && stored.games.allSatisfy { $0.bcConversion != nil }
        }
        let convertedCopy = try XCTUnwrap(stored.games.first { $0.titleId == converted.titleId })
        let upstreamCopy = try XCTUnwrap(stored.games.first { $0.titleId == upstream.titleId })
        XCTAssertEqual(convertedCopy.convertedBC, .nvn)
        XCTAssertEqual(upstreamCopy.convertedBC, [])

        // Their sheets: not installed, the converted one no longer refused.
        let entries = CartoucheCatalog.shared.entries(for: [], stored: stored.games)
        let convertedEntry = try XCTUnwrap(entries.owned.first { $0.titleId == converted.titleId })
        let upstreamEntry = try XCTUnwrap(entries.owned.first { $0.titleId == upstream.titleId })
        XCTAssertFalse(convertedEntry.isInstalled)
        XCTAssertTrue(convertedEntry.convertsBCTextures)
        XCTAssertNil(CartoucheFit.withoutSheet(convertsBCTextures: convertedEntry.convertsBCTextures))
        XCTAssertFalse(upstreamEntry.convertsBCTextures)
        XCTAssertNotNil(CartoucheFit.withoutSheet(convertsBCTextures: upstreamEntry.convertsBCTextures))

        // Read once: the next scan keeps what was read.
        await stored.reload()
        XCTAssertEqual(stored.games.first { $0.titleId == converted.titleId }?.convertedBC, .nvn)

        // Its install asks nothing first (decision 176); nxnative's own
        // build still asks.
        actions.install(stored: try XCTUnwrap(stored.games.first { $0.titleId == converted.titleId }))
        XCTAssertNil(actions.installQuestion)
        XCTAssertEqual(actions.work?.kind, .installing)
        try await waitUntil("the install is over") { actions.work == nil }
        XCTAssertNil(actions.notice)
        XCTAssertNotNil(app(converted.bundleIdentifier))
        actions.install(stored: try XCTUnwrap(stored.games.first { $0.titleId == upstream.titleId }))
        XCTAssertEqual(actions.installQuestion?.source, .stored(try XCTUnwrap(stored.games.first { $0.titleId == upstream.titleId })))
        XCTAssertNil(actions.work)
    }

    /// On a GPU that reads BC textures, nothing more is read of the IPAs.
    func testOnAGPUWithBCNoBuildIsReadForItsConversion() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        var converted = HarnessGame.plain(HarnessCatalog.drawnWithNVN[0])
        converted.convertsBC = true
        try put(converted, in: folder, at: "\(converted.name) [\(converted.titleId)].ipa")
        await stored.reload()
        let found = try XCTUnwrap(stored.games.first)
        XCTAssertNil(found.bcConversion)
        let entry = try XCTUnwrap(CartoucheCatalog.shared.entries(for: [], stored: stored.games).owned.first)
        XCTAssertFalse(entry.convertsBCTextures)
    }

    func testWithoutAGamesFolderNothingIsListed() async throws {
        await stored.reload()
        XCTAssertTrue(stored.games.isEmpty)
        XCTAssertNil(stored.serverName)
        XCTAssertNil(stored.problem)
    }

    // MARK: A games folder that does not list

    /// A games folder in one of the player's, as the Mac's is in what it
    /// shares, holding GAMES, with its place.
    private func folder(named name: String, holding games: [HarnessGame]) async throws -> (place: CartoucheStoragePlace, url: URL) {
        let (server, folder) = try await HarnessStorage.folder("NAS", for: [])
        let place = CartoucheStoragePlace(server: server.id, path: name)
        CartoucheStorageSettings.shared.setPlace(place, for: .games)
        for game in games { try put(game, in: folder, at: name + "/" + fileName(of: game)) }
        return (place, folder.appendingPathComponent(name))
    }

    private func fileName(of game: HarnessGame) -> String { "\(game.name) [\(game.titleId)].ipa" }

    /// The names of the games of a Cartouche that opens now, before it reads
    /// the games folders.
    private var openedOn: Set<String> { Set(CartoucheStoredGames().games.map(\.fileName)) }

    /// The Mac loses the drive its games are on, a NAS stops answering: the
    /// games stay in the library, as Cartouche last found them. Once the
    /// folder lists again, a game gone from it is gone from the library, the
    /// list Cartouche opens on included.
    func testAGamesFolderThatDoesNotListKeepsItsGames() async throws {
        let games = [HarnessGame.plain(0), HarnessGame.plain(1)]
        let (place, url) = try await folder(named: "Switch", holding: games)
        await stored.reload()
        XCTAssertNil(stored.problem)
        let both = Set(games.map(fileName))
        XCTAssertEqual(Set(stored.games.map(\.fileName)), both)

        let away = url.deletingLastPathComponent().appendingPathComponent("Away")
        try FileManager.default.moveItem(at: url, to: away)
        await stored.reload()
        XCTAssertNotNil(stored.problems[place])
        XCTAssertEqual(Set(stored.games.map(\.fileName)), both, "the last list stays")
        XCTAssertEqual(openedOn, both)

        try FileManager.default.moveItem(at: away, to: url)
        try FileManager.default.removeItem(at: url.appendingPathComponent(fileName(of: games[0])))
        await stored.reload()
        XCTAssertNil(stored.problem)
        XCTAssertEqual(stored.games.map(\.fileName), [fileName(of: games[1])])
        XCTAssertEqual(openedOn, [fileName(of: games[1])], "the game that is gone does not come back as Cartouche opens")
    }

    /// One of the folders in it that does not list, as when the connection
    /// is cut halfway, keeps its games: the others are as they are now.
    func testAFolderOneLevelDownThatDoesNotListKeepsItsGames() async throws {
        let games = [HarnessGame.plain(2), HarnessGame.plain(3)]
        let (_, url) = try await folder(named: "Switch", holding: games)
        let other = HarnessGame.plain(4)
        let inner = url.appendingPathComponent("Platformers")
        try put(other, in: inner, at: fileName(of: other))
        await stored.reload()
        XCTAssertEqual(Set(stored.games.map(\.fileName)), Set((games + [other]).map(fileName)))

        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: inner.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: inner.path) }
        try FileManager.default.removeItem(at: url.appendingPathComponent(fileName(of: games[0])))
        await stored.reload()
        XCTAssertNil(stored.problem, "one folder in it that Cartouche cannot read is not told, as ever")
        XCTAssertEqual(Set(stored.games.map(\.fileName)), Set([games[1], other].map(fileName)))
        XCTAssertEqual(openedOn, Set([games[1], other].map(fileName)))
    }

    /// iOS cuts the connections of a Cartouche it suspends: a reading under
    /// way as the player left fails once they are back, after the reading
    /// that their return asks for was let go, and is done again at once.
    func testAReadingCutAsThePlayerLeftIsDoneAgainOnceTheyAreBack() async throws {
        let game = HarnessGame.plain(5)
        let (place, url) = try await folder(named: "Switch", holding: [])
        // Not there for the first reading, there for the one after it.
        let isThere = HarnessBox(false)
        let watching = stored.$problems.sink { [self] problems in
            guard problems[place] != nil, !isThere.value else { return }
            isThere.value = true
            do { try put(game, in: url, at: fileName(of: game)) } catch { XCTFail("the game's IPA: \(error)") }
        }
        defer { watching.cancel() }

        stored.refresh()
        let reach = CartoucheStorageReach.shared
        reach.setInFront(false)
        reach.setInFront(true)
        stored.refresh()
        // The list may still be the one of the test before this one, until
        // the first reading ends.
        try await waitUntil("the folder is read again") { stored.games.map(\.fileName) == [fileName(of: game)] }
        XCTAssertTrue(isThere.value, "the first reading failed")
        XCTAssertNil(stored.problem)
    }

    // MARK: Several games folders

    /// The same game in two games folders, as a NAS and a Google Drive keep
    /// it: it shows once in the library, from the first folder; the NAS
    /// away from home, from the other, which installs it.
    func testAGameInTwoFoldersShowsOnceFromAFolderThatAnswers() async throws {
        let (nas, nasFolder) = try await HarnessStorage.folder("NAS", for: [.games])
        let (drive, driveFolder) = try await HarnessStorage.folder("Drive", for: [])
        let nasPlace = CartoucheStoragePlace(server: nas.id, path: "")
        let drivePlace = CartoucheStoragePlace(server: drive.id, path: "")
        CartoucheStorageSettings.shared.addGamesFolder(drivePlace)
        XCTAssertEqual(CartoucheStorageSettings.shared.gamesFolders.all, [nasPlace, drivePlace])
        let game = HarnessGame.plain(5)
        let name = "\(game.name) [\(game.titleId)].ipa"
        let ipa = try put(game, in: nasFolder, at: name)
        // The same file, written there at the same time.
        let copy = driveFolder.appendingPathComponent(name)
        try FileManager.default.copyItem(at: ipa, to: copy)
        let written = try XCTUnwrap(try FileManager.default.attributesOfItem(atPath: ipa.path)[.modificationDate] as? Date)
        try FileManager.default.setAttributes([.modificationDate: written], ofItemAtPath: copy.path)
        let other = HarnessGame.plain(6)
        try put(other, in: driveFolder, at: "\(other.name) [\(other.titleId)].ipa")
        defer { CartoucheStorageReach.shared.noteAnswered(nas) }

        await stored.reload()
        XCTAssertNil(stored.problem)
        XCTAssertEqual(stored.games.count, 3, "each copy: \(stored.games.map(\.path))")
        XCTAssertEqual(stored.count(in: nasPlace), 1)
        XCTAssertEqual(stored.count(in: drivePlace), 2)
        var entries = CartoucheCatalog.shared.entries(for: model.apps, stored: stored.games).owned
        XCTAssertEqual(entries.count, 2, "the game once, and the other: \(entries.map(\.name))")
        let entry = try XCTUnwrap(entries.first { $0.stored?.titleId == game.titleId.uppercased() })
        XCTAssertEqual(entry.stored?.server, nas.id, "the same copy in both: the first folder's")
        XCTAssertEqual(stored.copies(of: try XCTUnwrap(entry.stored)).map(\.server), [nas.id, drive.id])

        // The NAS does not answer from here: the Drive's copy is offered,
        // in the same place of the library, and installs.
        CartoucheStorageReach.shared.noteOffline(nas)
        let offered = try XCTUnwrap(stored.game(titleId: game.titleId.uppercased(), bundleId: nil))
        XCTAssertEqual(offered.server, drive.id)
        XCTAssertFalse(offered.isOffline)
        XCTAssertEqual(stored.copies(of: offered).map(\.server), [drive.id, nas.id])
        XCTAssertTrue(try XCTUnwrap(stored.copies(of: offered).last).isOffline)
        entries = CartoucheCatalog.shared.entries(for: model.apps, stored: stored.games).owned
        let now = try XCTUnwrap(entries.first { $0.stored?.titleId == game.titleId.uppercased() })
        XCTAssertEqual(now.stored?.server, drive.id)
        XCTAssertEqual(now.id, entry.id, "the same entry: its sheet stays open")
        XCTAssertEqual(stored.place(of: now.stored), "Drive")

        let installedApp = try await install(stored: offered)
        XCTAssertNil(actions.notice, "\(String(describing: actions.notice))")
        try assertInstalled(try XCTUnwrap(installedApp), as: game)
    }

    /// The copy offered does not answer once the install starts, as a NAS
    /// left behind a moment ago: the install goes on from the game's next
    /// copy, in another games folder.
    func testAnInstallGoesOnFromTheNextCopyWhenTheOneOfferedDoesNotAnswer() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain(7)
        try put(game, in: folder, at: "\(game.name) [\(game.titleId)].ipa")
        // An FTP server on a port of this Mac no server listens on: it
        // refuses the connection, as one out of reach is offline.
        let port = try await HarnessStorage.closedPort()
        let ftp = CartoucheStorageServer(kind: .ftp, name: "NAS", host: "127.0.0.1", port: port, username: "joueur")
        let settings = CartoucheStorageSettings.shared
        settings.save(ftp, secret: "mot de passe")
        await stored.reload()
        let copy = try XCTUnwrap(stored.games.first)
        settings.addGamesFolder(CartoucheStoragePlace(server: ftp.id, path: ""))
        // The NAS's copy, as the last reading of its folder found it.
        var away = copy
        away.server = ftp.id
        away.folder = ""
        XCTAssertEqual(stored.copies(of: away).map(\.server), [ftp.id, copy.server])

        let installedApp = try await install(stored: away)
        XCTAssertNil(actions.notice, "\(String(describing: actions.notice))")
        try assertInstalled(try XCTUnwrap(installedApp), as: game)
        XCTAssertTrue(CartoucheStorageReach.shared.isOffline(ftp.id), "the NAS is said to be offline")
    }

    // MARK: A copy in the games folder

    func testAGameCopiedToTheGamesFolderIsItsIPAAndInstallsAgain() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain(4)
        let app = try await installed(game)
        let top = "Payload/" + (app.appInfo.relativeBundlePath ?? "") + "/"

        let next = HarnessBox(false)
        actions.export(app, titleId: game.titleId) { next.value = true }
        XCTAssertEqual(actions.work?.kind, .exporting)
        try await waitUntil("the copy is over") { actions.work == nil }
        XCTAssertNil(actions.notice, "\(String(describing: actions.notice))")
        try await waitUntil("what comes next ran") { next.value }

        // "<game> [<title ID>].ipa", whole.
        let name = CartoucheStoredGame.fileName(game: game.name, titleId: game.titleId)
        let ipa = folder.appendingPathComponent(name)
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipa.path), "\(listing(of: folder))")
        XCTAssertFalse(FileManager.default.fileExists(atPath: ipa.path + ".partial"))

        // The game as its IPA had it, file for file, under the bundle's
        // folder: nothing LiveContainer added for this iPhone, neither its
        // record, nor the signature, nor the profile that names the iPhone.
        let source = try CartoucheFileSource(ipa)
        let entries = try await CartoucheZip.entries(of: source)
        let wanted = [top] + ["dm/", "Frameworks/", "Frameworks/MoltenVK.framework/"].map { top + $0 }
            + bundleFiles(of: game).map { top + $0.path }
        XCTAssertEqual(entries.map(\.name).sorted(), wanted.sorted())
        for (path, file) in bundleFiles(of: game) {
            let entry = try XCTUnwrap(entries.first { $0.name == top + path })
            let data = try await CartoucheZip.data(of: entry, in: source)
            XCTAssertTrue(data == file.data, "\(path) as in the IPA it came from")
            XCTAssertEqual(entry.mode.map { $0 & 0o777 }, UInt32(file.mode), "\(path)'s mode")
        }
        // Its Info.plist keeps the time the first IPA gave it: when the game
        // was built.
        let infoPlist = try XCTUnwrap(CartoucheStoredGames.infoPlistEntry(in: entries))
        let builtAt = try XCTUnwrap(game.files.first { $0.name.hasSuffix(".app/Info.plist") }?.date)
        XCTAssertLessThanOrEqual(abs(try XCTUnwrap(infoPlist.modified).timeIntervalSince(builtAt)), 2)

        // The games folder lists it, as the game it is.
        let copy = try XCTUnwrap(stored.games.first { $0.path == name }, "\(stored.games.map(\.path))")
        XCTAssertEqual(copy.titleId, game.titleId.uppercased())
        XCTAssertEqual(copy.build?.commit, game.commit)

        // Uninstalled, it installs again from there, as it was.
        actions.uninstall(app, erasingData: false)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertTrue(model.apps.isEmpty)
        let again = try await install(stored: copy)
        XCTAssertNil(actions.notice)
        try assertInstalled(try XCTUnwrap(again), as: game)
    }

    /// Stop, on the card of a copy to the games folder: nothing of it stays
    /// there, and what was to come next, its uninstall, does not.
    func testACopyThePlayerStopsLeavesNothing() async throws {
        let (_, folder) = try await HarnessStorage.folder("Jeux", for: [.games])
        let game = HarnessGame.plain(4)
        let app = try await installed(game)
        let next = HarnessBox(false)
        actions.export(app, titleId: game.titleId) { next.value = true }
        actions.stop()
        XCTAssertEqual(actions.work?.stopping, true, "nothing is copied yet: it asks nothing")
        try await waitUntil("the copy has stopped") { actions.work == nil }
        XCTAssertNil(actions.notice, "the player knows")
        XCTAssertEqual(listing(of: folder).filter { $0.contains(".ipa") }, [])
        XCTAssertFalse(next.value)
        XCTAssertEqual(model.apps.count, 1, "the game stays installed")
    }

    // MARK: Saves

    /// The copies of GAME's saves in the saves folder FOLDER.
    private func copies(of game: HarnessGame, in folder: URL) -> [URL] {
        let gameFolder = folder.appendingPathComponent(CartoucheStoragePath.fileName(game.name) + " [\(game.titleId)]")
        let found = (try? FileManager.default.contentsOfDirectory(at: gameFolder, includingPropertiesForKeys: nil)) ?? []
        return found.filter { $0.pathExtension == "zip" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func testAGamesSavesGoToTheSavesFolderAfterItAndComeBackWithItsNextInstall() async throws {
        let (_, saves) = try await HarnessStorage.folder("Sauvegardes", for: [.saves])
        let game = HarnessGame.plain(5)
        let app = try await installed(game)
        XCTAssertNotNil(app.appInfo.dataUUID, "a data folder, for the saves to come into")
        XCTAssertTrue(copies(of: game, in: saves).isEmpty, "no saves yet")

        // The game saves as it runs behind the console, as nxnative does.
        actions.play(app)
        try await waitUntil("the game runs") { actions.running != nil && actions.work == nil }
        let documents = try dataFolder(of: app).appendingPathComponent("Documents", isDirectory: true)
        let save = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 7) })
        try FileManager.default.createDirectory(at: documents.appendingPathComponent("save/0000000000000001"),
                                                withIntermediateDirectories: true)
        try save.write(to: documents.appendingPathComponent("save/0000000000000001/progress.bin"))
        try Data("device".utf8).write(to: documents.appendingPathComponent("env.device"))

        // They go once it ends.
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        try await waitUntil("the saves went to the saves folder") { !self.copies(of: game, in: saves).isEmpty }
        await CartoucheSaveBackups.shared.finish()
        let sent = try XCTUnwrap(copies(of: game, in: saves).first)
        XCTAssertEqual(copies(of: game, in: saves).count, 1)
        XCTAssertNotNil(CartoucheSaveSync.date(inName: sent.lastPathComponent), "named by its date: \(sent.lastPathComponent)")
        let source = try CartoucheFileSource(sent)
        let entries = try await CartoucheZip.entries(of: source)
        XCTAssertEqual(entries.map(\.name).filter { !$0.hasSuffix("/") }, ["save/0000000000000001/progress.bin"],
                       "the saves, and nothing else of the game's")
        let saved = try XCTUnwrap(entries.first { $0.name == "save/0000000000000001/progress.bin" })
        let sentData = try await CartoucheZip.data(of: saved, in: source)
        XCTAssertTrue(sentData == save)
        XCTAssertNil(CartoucheSaveBackups.shared.problemReport)

        // Nothing changed since: nothing more goes.
        actions.copySaves(of: [app])
        await CartoucheSaveBackups.shared.finish()
        XCTAssertEqual(copies(of: game, in: saves).count, 1)

        // Uninstalled with its saves, as on a new iPhone: they come back
        // with the game.
        actions.uninstall(app, erasingData: true)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        XCTAssertFalse(FileManager.default.fileExists(atPath: documents.path))
        let again = try await installed(game)
        let back = try dataFolder(of: again).appendingPathComponent("Documents/save/0000000000000001/progress.bin")
        XCTAssertTrue((try? Data(contentsOf: back)) == save, "the saves came back")
        let target = try XCTUnwrap(actions.saves(of: again))
        XCTAssertNotNil(CartoucheSaveBackups.shared.news[target.key]?.fetched, "the game's sheet says they came")
        XCTAssertEqual(copies(of: game, in: saves).count, 1)
    }

    /// While a game plays behind the console, its saves go a few seconds
    /// after it saved, the game still running; each copy of the same game
    /// takes the place of the one before it, the one after the game too.
    func testAGamesSavesGoAsItSavesWhileItPlaysOneCopyForTheGame() async throws {
        let (_, saves) = try await HarnessStorage.folder("Sauvegardes", for: [.saves])
        let game = HarnessGame.plain(5)
        let app = try await installed(game)
        actions.play(app)
        try await waitUntil("the game runs") { actions.running != nil && actions.work == nil }
        let documents = try dataFolder(of: app).appendingPathComponent("Documents", isDirectory: true)
        let progress = documents.appendingPathComponent("save/0000000000000001/progress.bin")
        try FileManager.default.createDirectory(at: progress.deletingLastPathComponent(), withIntermediateDirectories: true)
        /// What the only copy in the saves folder holds, nil while there is
        /// none, or more than one.
        func sent() async throws -> Data? {
            let found = copies(of: game, in: saves)
            guard found.count == 1, let copy = found.first else { return nil }
            let source = try CartoucheFileSource(copy)
            let entries = try await CartoucheZip.entries(of: source)
            guard let saved = entries.first(where: { $0.name == "save/0000000000000001/progress.bin" }) else { return nil }
            return try await CartoucheZip.data(of: saved, in: source)
        }

        // The game saves: its saves go while it still plays.
        let first = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 7) })
        try first.write(to: progress)
        try await waitUntil("the saves went while the game plays", timeout: 30) { !self.copies(of: game, in: saves).isEmpty }
        XCTAssertNotNil(actions.running, "the game still plays")
        let firstSent = try await sent()
        XCTAssertTrue(firstSent == first)

        // It saves again: the new copy takes the place of the first one.
        let firstName = try XCTUnwrap(copies(of: game, in: saves).first?.lastPathComponent)
        try await pause(1.1)
        let second = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 11) })
        try second.write(to: progress)
        try await waitUntil("the second saves went", timeout: 30) {
            self.copies(of: game, in: saves).map(\.lastPathComponent) != [firstName]
                && self.copies(of: game, in: saves).count == 1
        }
        XCTAssertNotNil(actions.running, "the game still plays")
        let secondSent = try await sent()
        XCTAssertTrue(secondSent == second, "one copy for the game, of its newest saves")

        // Saved once more just before the player quits: the copy after the
        // game takes the place of the last one.
        try await pause(1.1)
        let third = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 13) })
        try third.write(to: progress)
        actions.quitRunningGame()
        try await waitUntil("the game has ended") { actions.running == nil }
        await CartoucheSaveBackups.shared.finish()
        let thirdSent = try await sent()
        XCTAssertTrue(thirdSent == third, "one copy for the game, of its last saves")
        XCTAssertNil(CartoucheSaveBackups.shared.problemReport)
    }

    /// iOS no longer opens the saves folder, as any folder of Files the
    /// player picked before Cartouche was installed again: the game
    /// installs all the same, the console asks about the folder once, and
    /// once the player has chosen it again, the saves come before the
    /// game's first start (decision 266).
    func testASavesFolderIOSNoLongerOpensIsAskedAboutOnceAndItsSavesComeOnceChosenAgain() async throws {
        let backups = CartoucheSaveBackups.shared
        let settings = CartoucheStorageSettings.shared
        let (_, saves) = try await HarnessStorage.folder("Sauvegardes", for: [.saves])
        let game = HarnessGame.plain(5)
        let app = try await installed(game)
        let progress = try dataFolder(of: app).appendingPathComponent("Documents/save/0000000000000001/progress.bin")
        try FileManager.default.createDirectory(at: progress.deletingLastPathComponent(), withIntermediateDirectories: true)
        let save = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 17) })
        try save.write(to: progress)
        actions.copySaves(of: [app])
        try await waitUntil("the saves went to the saves folder") { !self.copies(of: game, in: saves).isEmpty }
        await backups.finish()
        XCTAssertNil(backups.goneToAsk, "the folder is there")

        // Cartouche deleted, then installed again: no game left, and the
        // saves folder of before, by a bookmark iOS opens no more.
        actions.uninstall(app, erasingData: true)
        try await waitUntil("the game is uninstalled") { actions.work == nil }
        let (before, lost) = try await HarnessStorage.folder("Avant", for: [])
        try FileManager.default.removeItem(at: lost)
        let place = CartoucheStoragePlace(server: before.id, path: "")
        settings.setPlace(place, for: .saves)

        // The game installs, and the folder is asked about at once.
        let again = try await installed(game)
        XCTAssertEqual(backups.goneToAsk, place)
        XCTAssertNotNil(backups.problemReport, "the Storage page says it too")
        backups.noteAsked(place)
        await actions.fetchSaves(of: again)
        XCTAssertNil(backups.goneToAsk, "asked once")
        XCTAssertNotNil(backups.problemReport)

        // The player chooses it again.
        CartoucheFolderChosenAgain.chooseAgain(place, saves)
        try await waitUntil("the folder chosen is the saves folder") { settings.place(.saves) != place }
        XCTAssertEqual(settings.location(.saves)?.server.name, "Sauvegardes")
        XCTAssertNil(settings.server(before.id), "the one iOS opens no more goes")
        XCTAssertNil(backups.problemReport, "what went wrong did with it")
        XCTAssertEqual(copies(of: game, in: saves).count, 1)

        // Its saves come before the game's first start.
        actions.play(again)
        try await waitUntil("the game runs") { actions.running != nil && actions.work == nil }
        let back = try dataFolder(of: again).appendingPathComponent("Documents/save/0000000000000001/progress.bin")
        XCTAssertTrue((try? Data(contentsOf: back)) == save, "the saves came back")
        XCTAssertNil(backups.problemReport)
        XCTAssertNil(backups.goneToAsk)
    }

    /// The saves folder lets nothing in, as a server that does not answer:
    /// the saves wait, and once they have for days, the home says so, until
    /// they went (decision 267).
    func testSavesThatHaveWaitedForDaysAreToldOnTheHomeUntilTheyWent() async throws {
        let backups = CartoucheSaveBackups.shared
        let (server, saves) = try await HarnessStorage.folder("Sauvegardes", for: [.saves])
        let game = HarnessGame.plain(5)
        let app = try await installed(game)
        let progress = try dataFolder(of: app).appendingPathComponent("Documents/save/0000000000000001/progress.bin")
        try FileManager.default.createDirectory(at: progress.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 19) }).write(to: progress)
        XCTAssertNil(backups.waits.notice, "nothing has waited yet")

        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: saves.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: saves.path) }
        actions.copySaves(of: [app])
        await backups.finish()
        XCTAssertNotNil(backups.problemReport, "the saves did not go")
        XCTAssertNil(backups.waits.notice, "they have waited for a moment")

        // As if that round had been five days ago.
        let target = try XCTUnwrap(actions.saves(of: app))
        let location = try XCTUnwrap(CartoucheStorageSettings.shared.location(.saves))
        backups.waits.note(left: [target.key], went: [], at: CartoucheSaveBackups.place(location), named: server.name,
                           now: Date(timeIntervalSinceNow: -5 * 86_400 - 60))
        actions.copySaves(of: [app])
        await backups.finish()
        XCTAssertEqual(backups.waits.notice, CartoucheSavesWaiting.Notice(folder: "Sauvegardes", days: 5))

        // The folder lets them in again.
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: saves.path)
        actions.copySaves(of: [app])
        await backups.finish()
        XCTAssertEqual(copies(of: game, in: saves).count, 1)
        XCTAssertNil(backups.waits.notice, "nothing waits")
        XCTAssertNil(backups.problemReport)
    }

    func testWithoutASavesFolderNoSaveGoesAnywhere() async throws {
        let game = HarnessGame.plain(6)
        let app = try await installed(game)
        XCTAssertNil(app.appInfo.dataUUID, "no data folder before the game starts")
        XCTAssertFalse(CartoucheSaveBackups.shared.isOn)
        actions.copySaves(of: [app])
        await CartoucheSaveBackups.shared.finish()
        XCTAssertFalse(CartoucheSaveBackups.shared.isSyncing)
    }

    // MARK: A folder that moved

    /// iOS still finds a folder that moved by the bookmark of before, and
    /// gives a new one (CartoucheFolder.renewed): Cartouche opens the folder
    /// by it at its next start.
    func testTheNewBookmarkOfAFolderThatMovedIsTheOneOfTheNextStart() async throws {
        let (server, url) = try await HarnessStorage.folder("Jeux", for: [.games])
        let moved = url.deletingLastPathComponent().appendingPathComponent("Disque", isDirectory: true)
        try FileManager.default.moveItem(at: url, to: moved)
        try put(HarnessGame.plain(0), in: moved, at: "Game.ipa")
        let renewed = try await HarnessStorage.bookmark(of: moved)
        XCTAssertNotEqual(renewed, server.bookmark)
        CartoucheStorageSettings.shared.renew(server, bookmark: renewed)

        let next = CartoucheStorageSettings()
        XCTAssertEqual(next.server(server.id)?.bookmark, renewed)
        let (kept, path) = try XCTUnwrap(next.location(.games))
        let remote = try await CartoucheStorage.connect(kept, settings: next)
        let found = try await remote.list(path).map(\.name)
        XCTAssertEqual(found, ["Game.ipa"])
    }
}
