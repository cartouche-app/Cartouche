//
//  SettingRowTests.swift
//  CartoucheHarnessTests
//
//  The rows of a game's settings, as high as iOS lays them out in a list.
//  The menu of Motion is put together by Cartouche, for the line that may
//  come under it (CartoucheSettingMenu): without that line, it is as high as
//  the menus of nxnative's settings around it, which are the list's own.
//

import SwiftUI
import UIKit
import XCTest
@testable import CartoucheHarness

@available(iOS 18.0, *)
final class SettingRowTests: HarnessCase {
    /// A player's choices, in memory, as a game's preferences hold them.
    private final class Choices: CartoucheGameChoices {
        private var values: [String: Any] = [:]
        func string(forKey key: String) -> String? { values[key] as? String }
        func data(forKey key: String) -> Data? { values[key] as? Data }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
    }

    /// Whether the harness's process has shown these rows yet.
    private static var rowsShown = false
    /// The rows, on a screen of their own.
    private var screen: UIWindow?

    override func setUp() async throws {
        // The first time a process shows a row, SwiftUI looks up every type
        // it is made of, on the main thread, which the watchdog of
        // HarnessCase looks after: 2.32 s on a busy Mac of the CI's (run
        // 53199373688), where the whole test takes 1.3 s on another. Once,
        // before it, as the keyboard's first use in ControllerTests: this
        // test is of the rows' heights, and the gallery's UI tests watch
        // the main thread as a game's settings open (MotionUITests).
        if !Self.rowsShown {
            Self.rowsShown = true
            let settings = try gameSettings()
            let list = try show(settings)
            try await waitUntil("both rows show a first time") { heights(in: list).count == 2 }
            let row = heights(in: list)[1]
            settings.chooseMotion(.rightStick)
            try await waitUntil("the line shows a first time") { (heights(in: list).last ?? 0) > row }
            closeScreen()
        }
        try await super.setUp()
    }

    override func tearDown() async throws {
        closeScreen()
        try await super.tearDown()
    }

    /// Automatic, as in every game until the player chooses; then the right
    /// stick, with what it does under its name; then automatic again.
    func testMotionIsAsHighAsTheMenusAroundItWithoutALineUnderIt() async throws {
        let settings = try gameSettings()
        let list = try show(settings)
        try await waitUntil("both rows show") { heights(in: list).count == 2 }
        let rows = heights(in: list)
        XCTAssertEqual(rows[1], rows[0], accuracy: 1, "Motion, beside Rotation")

        settings.chooseMotion(.rightStick)
        try await waitUntil("what the right stick does shows under it") { (heights(in: list).last ?? 0) > rows[0] + 15 }
        settings.chooseMotion(.automatic)
        try await waitUntil("Motion is as high as Rotation again") { abs((heights(in: list).last ?? 0) - rows[0]) <= 1 }
    }

    // MARK: Helpers

    /// The settings of a game whose list has Rotation, a menu, before the
    /// player chose anything.
    private func gameSettings() throws -> CartoucheGameSettingsModel {
        var game = HarnessGame.plain()
        game.hasRotation = true
        let rows = try XCTUnwrap(CartoucheGameSetting.rows(in: game.launcherJSON))
        return CartoucheGameSettingsModel(name: game.name, tileKey: "", settings: rows, fixed: [:], choices: Choices())
    }

    /// Shows Rotation and Motion, as SETTINGS has them, in a list over the
    /// harness's screen; gives the view they are in.
    private func show(_ settings: CartoucheGameSettingsModel) throws -> UIView {
        let rotation = try XCTUnwrap(settings.settings.first { $0.env == "DM_ROTATION" })
        let list = List {
            CartoucheGameSettingRow(setting: rotation, model: settings)
            CartoucheMotionRow(model: settings)
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first,
                                  "the harness's scene")
        let window = UIWindow(windowScene: scene)
        let controller = UIHostingController(rootView: list)
        window.rootViewController = controller
        window.isHidden = false
        screen = window
        return controller.view
    }

    private func closeScreen() {
        screen?.isHidden = true
        screen?.rootViewController = nil
        screen = nil
    }

    /// The heights of the rows of the list in VIEW, from the top; none until
    /// they are laid out. SwiftUI shows a list in a collection view.
    private func heights(in view: UIView) -> [CGFloat] {
        if let list = view as? UICollectionView {
            return list.visibleCells.sorted { $0.frame.minY < $1.frame.minY }.map(\.frame.height)
        }
        for subview in view.subviews {
            let rows = heights(in: subview)
            if !rows.isEmpty { return rows }
        }
        return []
    }
}
