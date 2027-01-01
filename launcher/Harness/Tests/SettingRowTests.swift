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
    /// The rows, on a screen of their own.
    private var screen: UIWindow?

    override func tearDown() async throws {
        screen?.isHidden = true
        screen?.rootViewController = nil
        screen = nil
        try await super.tearDown()
    }

    /// Automatic, as in every game until the player chooses; then the right
    /// stick, with what it does under its name; then automatic again.
    func testMotionIsAsHighAsTheMenusAroundItWithoutALineUnderIt() async throws {
        var game = HarnessGame.plain()
        game.hasRotation = true
        let settings = actions.settings(for: try await installed(game), tileKey: "")
        let rotation = try XCTUnwrap(settings.settings.first { $0.env == "DM_ROTATION" })
        let list = try show(List {
            CartoucheGameSettingRow(setting: rotation, model: settings)
            CartoucheMotionRow(model: settings)
        })
        try await waitUntil("both rows show") { heights(in: list).count == 2 }
        let rows = heights(in: list)
        XCTAssertEqual(rows[1], rows[0], accuracy: 1, "Motion, beside Rotation")

        settings.chooseMotion(.rightStick)
        try await waitUntil("what the right stick does shows under it") { (heights(in: list).last ?? 0) > rows[0] + 15 }
        settings.chooseMotion(.automatic)
        try await waitUntil("Motion is as high as Rotation again") { abs((heights(in: list).last ?? 0) - rows[0]) <= 1 }
    }

    // MARK: Helpers

    /// Shows LIST over the harness's screen; gives the view it is in.
    private func show(_ list: some View) throws -> UIView {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first,
                                  "the harness's scene")
        let window = UIWindow(windowScene: scene)
        let controller = UIHostingController(rootView: list)
        window.rootViewController = controller
        window.isHidden = false
        screen = window
        return controller.view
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
