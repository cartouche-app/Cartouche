//
//  CartoucheMotionTests.swift
//  CartoucheCoreTests
//
//  Motion (CartoucheMotion.swift, decision 276): the player's choice in the
//  game's preferences, automatic without a key; nxnative's variables each
//  choice sets, on the iPhone and on the Mac; its place on the game's
//  settings page, in Controls before Game rumble; and the lines a start
//  writes in the game's env.txt, where a line of the player's wins.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartoucheMotionTests: XCTestCase {
    private var root: URL!
    private var documents: URL { root.appendingPathComponent("Documents", isDirectory: true) }
    private var bundle: URL { root.appendingPathComponent("Game.app", isDirectory: true) }
    private var env: URL { documents.appendingPathComponent("env.txt") }

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("motion-\(UUID().uuidString)", isDirectory: true)
        for folder in [documents, bundle.appendingPathComponent("dm", isDirectory: true)] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try list([row("DM_FPS_TARGET", in: "Game"), row("DM_RUMBLE", in: "Controls")])
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Choices in memory, as a game's preferences hold them.
    private final class Choices: CartoucheGameChoices {
        var values: [String: String] = [:]
        init(_ motion: CartoucheMotion = .automatic) { CartoucheMotion.choose(motion, in: self) }
        func string(forKey key: String) -> String? { values[key] }
        func data(forKey key: String) -> Data? { nil }
        func set(_ value: Any?, forKey key: String) { values[key] = value as? String }
    }

    private func row(_ env: String, in section: String) -> String {
        #"{"env": "\#(env)", "kind": "toggle", "section": "\#(section)", "label": "\#(env)", "note": "", "default": "1"}"#
    }

    private func rows(_ rows: [String]) throws -> [CartoucheGameSetting] {
        try XCTUnwrap(CartoucheGameSetting.rows(in: Data(#"{"schema": 1, "settings": [\#(rows.joined(separator: ", "))]}"#.utf8)))
    }

    /// The game's settings list, in its app.
    private func list(_ rows: [String]) throws {
        try Data(#"{"schema": 1, "settings": [\#(rows.joined(separator: ", "))]}"#.utf8)
            .write(to: bundle.appendingPathComponent("dm/launcher.json"))
    }

    private func write(_ text: String) throws { try Data(text.utf8).write(to: env) }
    private func written() -> String? { try? String(contentsOf: env, encoding: .utf8) }

    /// As a start of Cartouche's does.
    @discardableResult
    private func start(_ motion: CartoucheMotion, on platform: CartoucheGameTexts.Platform = .iPhone) throws -> CartoucheMotion {
        let starting = CartoucheMotion.starting(choices: Choices(motion), documents: documents, bundle: bundle, on: platform)
        try starting.write(documents: documents, on: platform)
        return starting
    }

    // MARK: The choice

    func testTheChoiceIsAutomaticUntilThePlayerChangesItAndLeavesNoKeyThen() {
        let choices = Choices()
        XCTAssertEqual(CartoucheMotion.chosen(in: choices, on: .iPhone), .automatic)
        for motion in CartoucheMotion.allCases where motion != .automatic {
            CartoucheMotion.choose(motion, in: choices)
            XCTAssertEqual(CartoucheMotion.chosen(in: choices, on: .iPhone), motion)
            XCTAssertEqual(choices.values, ["cartouche.motion": motion.rawValue], "one key, which nxnative does not read")
        }
        CartoucheMotion.choose(.automatic, in: choices)
        XCTAssertEqual(choices.values, [:], "automatic, no key at all")
        choices.values["cartouche.motion"] = "1"
        XCTAssertEqual(CartoucheMotion.chosen(in: choices, on: .iPhone), .automatic, "a key that says nothing Cartouche knows")
    }

    func testTheMacHasNoMotionOfAnIPhones() {
        XCTAssertEqual(CartoucheMotion.offered(on: .iPhone), [.automatic, .iPhone, .controller, .rightStick, .off])
        XCTAssertEqual(CartoucheMotion.offered(on: .mac), [.automatic, .rightStick, .off])
        XCTAssertEqual(CartoucheMotion.chosen(in: Choices(.controller), on: .mac), .automatic)
        XCTAssertTrue(CartoucheMotion.iPhone.variables(on: .mac).isEmpty, "on a Mac, DM_PHONE_MOTION=1 would leave no motion at all")
    }

    /// nxnative's variables (docs/env_switches.tsv). The iPhone shaken
    /// shakes the controller whatever they say: where the iPhone is not to
    /// move the game, the shake is put out of reach.
    func testEachChoiceSetsNxnativesVariables() {
        func lines(_ motion: CartoucheMotion, _ platform: CartoucheGameTexts.Platform) -> [String] {
            motion.variables(on: platform).map { $0.name + "=" + $0.value }
        }
        XCTAssertEqual(lines(.automatic, .iPhone), [])
        XCTAssertEqual(lines(.iPhone, .iPhone), ["DM_PHONE_MOTION=1"])
        XCTAssertEqual(lines(.controller, .iPhone), ["DM_PHONE_MOTION=0", "DM_SHAKE_G=1000"])
        XCTAssertEqual(lines(.rightStick, .iPhone), ["DM_STICK_MOTION=1", "DM_SHAKE_G=1000"])
        XCTAssertEqual(lines(.off, .iPhone), ["DM_MOTION=0", "DM_SHAKE_G=1000"])
        XCTAssertEqual(lines(.automatic, .mac), [])
        XCTAssertEqual(lines(.rightStick, .mac), ["DM_STICK_MOTION=1"])
        XCTAssertEqual(lines(.off, .mac), ["DM_MOTION=0"])
    }

    // MARK: Its place on the settings page

    func testTheChoiceShowsInControlsBeforeGameRumble() throws {
        let controls = try rows(["DM_TOUCH_HAPTICS", "DM_MENU_BUTTON", "DM_RUMBLE", "DM_SW2"].map { row($0, in: "Controls") })
        let game = try rows([row("DM_FPS_TARGET", in: "Game")])
        XCTAssertEqual(CartoucheMotion.section(among: game + controls), "Controls")
        XCTAssertEqual(CartoucheMotion.index(among: controls), 2, "before Game rumble")
        XCTAssertEqual(CartoucheMotion.index(among: controls.filter { $0.env != "DM_RUMBLE" }), 3, "after the section's rows")
        XCTAssertEqual(CartoucheMotion.section(among: game), "Game", "the first section, without Controls")
        XCTAssertNil(CartoucheMotion.section(among: []), "a game without settings has no page for it")
    }

    /// Should nxnative list one of the variables, its row takes the place
    /// of Cartouche's, and a start leaves the variable to it.
    func testARowOfNxnativesForTheMotionTakesItsPlace() throws {
        for variable in ["DM_MOTION", "DM_PHONE_MOTION", "DM_STICK_MOTION"] {
            try list([row(variable, in: "Controls"), row("DM_RUMBLE", in: "Controls")])
            let rows = try XCTUnwrap(CartoucheGameSetting.rows(inBundle: bundle))
            XCTAssertNil(CartoucheMotion.section(among: rows), variable)
            try write("DM_LANG=fr\n" + CartoucheMotion.note + "\nDM_PHONE_MOTION=0\nDM_SHAKE_G=1000\n")
            XCTAssertEqual(CartoucheGameSetting.fixedValues(home: root, bundle: bundle), ["DM_LANG": "fr"],
                           "Cartouche's own line does not fix nxnative's row")
            XCTAssertEqual(try start(.controller), .automatic, variable)
            XCTAssertEqual(written(), "DM_LANG=fr\n", "the line of the start before goes")
        }
    }

    // MARK: A start

    func testAStartWritesTheChoiceUnderTheFilesOtherLines() throws {
        try start(.automatic)
        XCTAssertNil(written(), "automatic, no file is made")

        try write("DM_RES_SCALE=1.50\n# mine\n\n")
        try start(.off)
        XCTAssertEqual(written(), "DM_RES_SCALE=1.50\n# mine\n" + CartoucheMotion.note + "\nDM_MOTION=0\nDM_SHAKE_G=1000\n")
        try start(.off)
        XCTAssertEqual(written(), "DM_RES_SCALE=1.50\n# mine\n" + CartoucheMotion.note + "\nDM_MOTION=0\nDM_SHAKE_G=1000\n", "once")
        try start(.iPhone)
        XCTAssertEqual(written(), "DM_RES_SCALE=1.50\n# mine\n" + CartoucheMotion.note + "\nDM_PHONE_MOTION=1\n")
        try start(.automatic)
        XCTAssertEqual(written(), "DM_RES_SCALE=1.50\n# mine\n")

        try FileManager.default.removeItem(at: env)
        try start(.rightStick, on: .mac)
        XCTAssertEqual(written(), CartoucheMotion.note + "\nDM_STICK_MOTION=1\n")
        try start(.automatic, on: .mac)
        XCTAssertNil(written(), "the file goes with its only line")
    }

    /// The lines of the mods, which move to the end of the file when the
    /// player changes them, and those of the motion leave each other alone.
    func testTheModsLineAndTheMotionsStayTogetherInTheFile() throws {
        try start(.controller)
        try CartoucheModsLine.write("/mods/a", documents: documents)
        let motion = CartoucheMotion.note + "\nDM_PHONE_MOTION=0\nDM_SHAKE_G=1000\n"
        let mods = CartoucheModsLine.note + "\nDM_ROMFS_OVERLAY=/mods/a\n"
        XCTAssertEqual(written(), motion + mods)
        try start(.controller)
        XCTAssertEqual(written(), mods + motion)
        try CartoucheModsLine.write(nil, documents: documents)
        XCTAssertEqual(written(), motion)
    }

    /// nxnative keeps the first line that sets a variable, so the player's
    /// is theirs to take out: the choice waits, and nothing of Cartouche's
    /// is left.
    func testALineThePlayerWroteWinsOverTheChoice() throws {
        try write("DM_PHONE_MOTION=0\n")
        XCTAssertEqual(try start(.iPhone), .automatic)
        XCTAssertEqual(written(), "DM_PHONE_MOTION=0\n")

        // Right under Cartouche's, as at the end of the file, or changed there.
        for line in ["DM_MOTION=0", "DM_PHONE_MOTION=auto"] {
            try write(CartoucheMotion.note + "\nDM_PHONE_MOTION=1\n" + line + "\n")
            XCTAssertEqual(try start(.iPhone), .automatic, line)
            XCTAssertEqual(written(), line + "\n")
        }
        try write(CartoucheMotion.note + "\nDM_PHONE_MOTION=2\n")
        XCTAssertEqual(try start(.controller), .automatic)
        XCTAssertEqual(written(), "DM_PHONE_MOTION=2\n")

        // A game built without motion (DM_MOTION=0 in its app).
        try FileManager.default.removeItem(at: env)
        try Data("DM_MOTION=0\n".utf8).write(to: bundle.appendingPathComponent("dm/env.txt"))
        XCTAssertEqual(try start(.iPhone), .automatic)
        XCTAssertNil(written())
    }

    /// The player's own strength of a shake is no choice of what gives the
    /// motion: nxnative keeps it, the first in the file.
    func testAShakeThePlayerSetLeavesTheChoice() throws {
        try write("DM_SHAKE_G=3\n")
        XCTAssertEqual(try start(.controller), .controller)
        XCTAssertEqual(written(), "DM_SHAKE_G=3\n" + CartoucheMotion.note + "\nDM_PHONE_MOTION=0\nDM_SHAKE_G=1000\n")
    }

    /// As nxnative reads them (dm/host/hle_hid.c, motion_env, motion_pick
    /// and hid_keys_init): C's atoi, and 1 exactly for the right stick,
    /// which wins over the others.
    func testAnEnvFileIsReadAsNxnativeReadsIt() {
        func fixed(_ values: [String: String], _ platform: CartoucheGameTexts.Platform = .iPhone) -> CartoucheMotion? {
            CartoucheMotion.fixed(by: values, on: platform)
        }
        XCTAssertNil(fixed([:]))
        XCTAssertNil(fixed(["DM_SHAKE_G": "3", "DM_LANG": "fr"]))
        for (value, motion) in [("0", .off), ("00", .off), ("", .off), ("off", .off), ("-", .off), ("1", .automatic), ("-1", .automatic),
                                (" 2x", .automatic)] as [(String, CartoucheMotion)] {
            XCTAssertEqual(fixed(["DM_MOTION": value]), motion, "DM_MOTION=\(value)")
        }
        for (value, motion) in [("auto", .automatic), ("0", .controller), ("never", .controller), ("1", .iPhone), ("+1", .iPhone)]
            as [(String, CartoucheMotion)] {
            XCTAssertEqual(fixed(["DM_PHONE_MOTION": value]), motion, "DM_PHONE_MOTION=\(value)")
        }
        XCTAssertEqual(fixed(["DM_PHONE_MOTION": "0"], .mac), .automatic, "a Mac has no motion of its own to leave out")
        XCTAssertEqual(fixed(["DM_STICK_MOTION": "1", "DM_MOTION": "0", "DM_PHONE_MOTION": "1"]), .rightStick)
        XCTAssertEqual(fixed(["DM_STICK_MOTION": "yes"]), .automatic)
        XCTAssertEqual(fixed(["DM_STICK_MOTION": "0", "DM_MOTION": "0"]), .off)
    }
}
