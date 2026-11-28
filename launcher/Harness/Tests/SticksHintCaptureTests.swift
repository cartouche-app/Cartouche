//
//  SticksHintCaptureTests.swift
//  CartoucheHarnessTests
//
//  TEMPORARY, removed before the merge: captures of the line over a game's
//  screen as it starts with a controller, before (the controller's Home
//  button) and after (both sticks held in), in French, for the pull
//  request's review, kept in the results (CartoucheHarness.xcresult).
//

import UIKit
import XCTest
@testable import CartoucheHarness

@available(iOS 18.0, *)
final class SticksHintCaptureTests: HarnessCase {
    func testCaptureTheLineBeforeAndAfter() async throws {
        let saved = CartoucheText.bundle
        defer { CartoucheText.bundle = saved }
        let french = try XCTUnwrap(Bundle.main.path(forResource: "fr", ofType: "lproj").flatMap(Bundle.init(path:)))
        CartoucheText.bundle = french
        CartoucheGamepad.shared.harnessControllers = 1
        let (_, scene) = try await started(.plain())
        let screen = try gameScreen(of: scene)
        try await pause(0.6)
        try save(screen, "after-fr")
        screen.showHint("Le bouton Home de la manette vous ramène à Cartouche.")
        try await pause(0.6)
        try save(screen, "before-fr")
        CartoucheText.bundle = saved
        screen.showHint(CartoucheText.sticksHoldHint)
        try await pause(0.6)
        try save(screen, "after-en")
    }

    private func save(_ screen: CartoucheGameScreen, _ name: String) throws {
        let window = try XCTUnwrap(screen.view.window)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = name + ".png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
