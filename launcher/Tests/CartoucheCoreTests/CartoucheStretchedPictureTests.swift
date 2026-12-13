//
//  CartoucheStretchedPictureTests.swift
//  CartoucheCoreTests
//
//  Stretch the picture (CartoucheStretchedPicture.swift, decision 229):
//  the player's choice in the game's preferences, off without a key, under
//  a key nxnative does not read; its place on the game's settings page, in
//  Game before Custom viewport; and the file Play writes in the game's
//  data folder, which the game's process and the measurements read, gone
//  when the choice is off.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheStretchedPictureTests: XCTestCase {
    private var home: URL!

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("stretched-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    /// Choices in memory, as a game's preferences hold them.
    private final class Choices: CartoucheGameChoices {
        var values: [String: String] = [:]
        func string(forKey key: String) -> String? { values[key] }
        func data(forKey key: String) -> Data? { nil }
        func set(_ value: Any?, forKey key: String) { values[key] = value as? String }
    }

    func testTheChoiceIsOffUntilThePlayerTurnsItOnAndLeavesNoKeyOff() {
        let choices = Choices()
        XCTAssertFalse(CartoucheStretchedPicture.isChosen(in: choices), "off until the player turns it on")
        CartoucheStretchedPicture.choose(true, in: choices)
        XCTAssertTrue(CartoucheStretchedPicture.isChosen(in: choices))
        XCTAssertEqual(choices.values, ["cartouche.stretchPicture": "1"], "a key nxnative does not read")
        CartoucheStretchedPicture.choose(false, in: choices)
        XCTAssertFalse(CartoucheStretchedPicture.isChosen(in: choices))
        XCTAssertEqual(choices.values, [:], "off, no key at all")
        // Anything but "1", as a hand-edited file could hold, is off.
        choices.values["cartouche.stretchPicture"] = "yes"
        XCTAssertFalse(CartoucheStretchedPicture.isChosen(in: choices))
    }

    /// The section Game, nxnative's for the picture; a game without it
    /// shows the choice in its first section, and one without settings
    /// nowhere.
    func testTheChoiceShowsInGameElseTheFirstSection() {
        XCTAssertEqual(CartoucheStretchedPicture.section(among: ["Graphics", "Game", "Controls"]), "Game")
        XCTAssertEqual(CartoucheStretchedPicture.section(among: ["Graphics", "Controls"]), "Graphics")
        XCTAssertNil(CartoucheStretchedPicture.section(among: []))
    }

    /// Before Custom viewport, nxnative's other way of placing the
    /// picture, else after the section's rows.
    func testTheChoiceShowsBeforeCustomViewport() throws {
        let list = """
        {"schema": 1, "settings": [
          {"env": "DM_FPS_TARGET", "kind": "choice", "section": "Game", "label": "Frame rate", "note": "", "default": "60",
           "options": [["30", "30 fps"], ["60", "60 fps"]]},
          {"env": "DM_LANG", "kind": "choice", "section": "Game", "label": "Game language", "note": "", "default": "fr",
           "options": [["en-US", "American English"], ["fr", "French"]]},
          {"env": "DM_VIEWPORT_CUSTOM", "kind": "toggle", "section": "Game", "label": "Custom viewport", "note": "",
           "default": "0", "on": "1", "off": "0"},
          {"env": "DM_ROTATION", "kind": "choice", "section": "Game", "label": "Rotation", "note": "", "default": "auto",
           "options": [["auto", "Automatic"], ["landscape", "Landscape"], ["portrait", "Portrait"]]}
        ]}
        """
        let rows = try XCTUnwrap(CartoucheGameSetting.rows(in: Data(list.utf8)))
        XCTAssertEqual(rows.count, 4)
        XCTAssertEqual(CartoucheStretchedPicture.index(among: rows), 2, "before Custom viewport")
        let without = rows.filter { $0.env != "DM_VIEWPORT_CUSTOM" }
        XCTAssertEqual(CartoucheStretchedPicture.index(among: without), 3, "after the section's rows")
        XCTAssertEqual(CartoucheStretchedPicture.index(among: []), 0)
    }

    func testPlayWritesTheFileTheGameReadsAndRemovesItOff() throws {
        let file = home.appendingPathComponent("Library/Cartouche/StretchedPicture.plist")
        XCTAssertEqual(CartoucheStretchedPicture.file, "Library/Cartouche/StretchedPicture.plist")
        XCTAssertFalse(CartoucheStretchedPicture.isStretched(home: home), "no file, the picture keeps its shape")

        try CartoucheStretchedPicture.write(stretching: true, home: home)
        XCTAssertTrue(CartoucheStretchedPicture.isStretched(home: home))
        // A binary property list, as CartoucheStretchedPictureIsOn reads it
        // with NSDictionary.
        let data = try Data(contentsOf: file)
        var format = PropertyListSerialization.PropertyListFormat.xml
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: &format) as? [String: Any])
        XCTAssertEqual(format, .binary)
        XCTAssertEqual(plist["stretch"] as? Bool, true)
        XCTAssertEqual(plist["version"] as? Int, 1)
        XCTAssertEqual(plist.count, 2)

        // Written again, as each start writes it.
        try CartoucheStretchedPicture.write(stretching: true, home: home)
        XCTAssertTrue(CartoucheStretchedPicture.isStretched(home: home))

        try CartoucheStretchedPicture.write(stretching: false, home: home)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "off, the file goes")
        XCTAssertFalse(CartoucheStretchedPicture.isStretched(home: home))
        // Off again, with no file to remove.
        XCTAssertNoThrow(try CartoucheStretchedPicture.write(stretching: false, home: home))
    }

    /// A file that says otherwise, or cannot be read, stretches nothing:
    /// the game's process reads it the same way.
    func testAFileThatDoesNotSaySoStretchesNothing() throws {
        let file = home.appendingPathComponent(CartoucheStretchedPicture.file)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        for plist in [["stretch": false], ["stretch": "1"], ["other": true]] as [[String: Any]] {
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
            try data.write(to: file)
            XCTAssertFalse(CartoucheStretchedPicture.isStretched(home: home), "\(plist)")
        }
        try Data("not a property list".utf8).write(to: file)
        XCTAssertFalse(CartoucheStretchedPicture.isStretched(home: home))
    }
}
