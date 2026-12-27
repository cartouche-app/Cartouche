//
//  MacSavesRoundsTests.swift
//  BuilderKitTests
//
//  The Mac's rounds, one a minute, while a game is played on another of the
//  player's devices: the saves it makes come to this Mac one after the other,
//  and the saves folder keeps the copies of the last games, not of the last
//  minutes of one (docs/decisions/144.md).
//

@testable import BuilderKit
import CartoucheCore
import XCTest

final class MacSavesRoundsTests: XCTestCase {
    private var root: URL!
    private let game = MacSaveGame(titleID: "0100152000022000", name: "Mario Kart 8 Deluxe", version: "3.0.1")
    private let t0 = Date(timeIntervalSince1970: 1_794_506_520)
    /// This Mac, which only looks, and the other device, which plays: each its
    /// games' folder, its file of what it knows, and the same saves folder.
    private var here: (folder: MacSavesFolder, keeper: MacSaveKeeper)!
    private var there: (folder: MacSavesFolder, keeper: MacSaveKeeper)!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("mac-saves-rounds-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: saves, withIntermediateDirectories: true)
        here = device("here")
        there = device("there")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    private var saves: URL { root.appendingPathComponent("Saves", isDirectory: true) }

    private func device(_ name: String) -> (folder: MacSavesFolder, keeper: MacSaveKeeper) {
        let own = root.appendingPathComponent(name, isDirectory: true)
        return (MacSavesFolder(root: saves, games: own.appendingPathComponent("nxnative", isDirectory: true),
                               scratch: own.appendingPathComponent("scratch", isDirectory: true)),
                MacSaveKeeper(store: MacSaveStore(url: own.appendingPathComponent("saves.json"))))
    }

    /// The other device's game saves TEXT at DATE.
    private func save(_ text: String, at date: Date) throws {
        let folder = there.folder.documents(of: game.titleID).appendingPathComponent("save", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let slot = folder.appendingPathComponent("slot0.bin")
        try Data(text.utf8).write(to: slot)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: slot.path)
    }

    /// It saves TEXT at DATE and plays on: its saves go in the place of those
    /// that went before in the same game.
    private func playsOn(_ text: String, at date: Date) async throws {
        try save(text, at: date)
        let played = await there.keeper.sendPlaying(game, from: there.folder.documents(of: game.titleID), in: there.folder,
                                                    scratch: root.appendingPathComponent("playing", isDirectory: true), now: date + 5)
        XCTAssertEqual(played.event?.step, "send")
    }

    /// The saves this Mac has now.
    private func saved() throws -> String {
        try String(contentsOf: here.folder.documents(of: game.titleID).appendingPathComponent("save/slot0.bin"), encoding: .utf8)
    }

    private func copies() throws -> [String] {
        try here.folder.copies(of: game).map(\.name).reversed()
    }

    func testTheCopiesOfTheLastGamesStayWhileOneIsPlayedElsewhere() async throws {
        // Nine games, one a day: this Mac has the saves of each.
        for day in 0 ..< 9 {
            try save("day \(day)", at: t0 + Double(day) * 86_400)
            _ = await there.keeper.sync(game, in: there.folder, when: .after, now: t0 + Double(day) * 86_400 + 60)
            let came = await here.keeper.sync(game, in: here.folder, when: .round, now: t0 + Double(day) * 86_400 + 120)
            XCTAssertEqual(came?.step, "fetch")
        }
        let before = try copies()
        XCTAssertEqual(before.count, 9)
        // Then a long one, which saves every five minutes: each time, the new
        // saves come here, and the copy they went to is the game's only one.
        let start = t0 + 9 * 86_400
        for save in 1 ... 12 {
            let date = start + Double(save) * 300
            try await playsOn("day 9, save \(save)", at: date)
            let came = await here.keeper.sync(game, in: here.folder, when: .round, now: date + 60)
            XCTAssertEqual(came?.step, "fetch")
            XCTAssertNil(came?.kept)
            XCTAssertEqual(try saved(), "day 9, save \(save)")
            XCTAssertEqual(try copies(), before + [CartoucheSaveSync.fileName(date)])
        }
        // The same once it ended, and another game began, while this Mac
        // slept: its saves are those of a copy the first game replaced since.
        try await playsOn("day 9, save 13", at: start + 13 * 300)
        try await playsOn("day 9, save 14", at: start + 14 * 300)
        _ = await there.keeper.sync(game, in: there.folder, when: .after, now: start + 14 * 300 + 60)
        _ = await there.keeper.sync(game, in: there.folder, when: .before, now: start + 20 * 300)
        try await playsOn("day 9 again, save 1", at: start + 21 * 300)
        try await playsOn("day 9 again, save 2", at: start + 22 * 300)
        let came = await here.keeper.sync(game, in: here.folder, when: .round, now: start + 23 * 300)
        XCTAssertEqual(came?.step, "fetch")
        XCTAssertNil(came?.kept)
        XCTAssertEqual(try saved(), "day 9 again, save 2")
        XCTAssertEqual(try copies(), before.dropFirst() + [start + 14 * 300, start + 22 * 300].map(CartoucheSaveSync.fileName))
    }

    /// Saves whose copy went without a later one naming it are no longer in
    /// the folder at all: they are kept there before the newest copy comes.
    func testSavesWhoseCopyIsGoneAreStillKeptFirst() async throws {
        try save("game 1", at: t0)
        _ = await there.keeper.sync(game, in: there.folder, when: .after, now: t0 + 60)
        _ = await here.keeper.sync(game, in: here.folder, when: .round, now: t0 + 120)
        XCTAssertEqual(try saved(), "game 1")
        let folder = try here.folder.gameFolder(of: game)
        try FileManager.default.removeItem(at: folder.appendingPathComponent(CartoucheSaveSync.fileName(t0)))
        try save("another game", at: t0 + 3_600)
        _ = await there.keeper.sync(game, in: there.folder, when: .after, now: t0 + 3_660)
        let came = await here.keeper.sync(game, in: here.folder, when: .round, now: t0 + 3_720)
        XCTAssertEqual(came?.step, "keepAndFetch")
        XCTAssertNotNil(came?.kept)
        XCTAssertEqual(try saved(), "another game")
        XCTAssertEqual(try copies().count, 2)
    }
}
