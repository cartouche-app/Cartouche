//
//  GalleryTextSize.swift
//  CartoucheGallery
//
//  The text size of a scenario, as the player sets it in the iPhone's
//  settings (Display & Brightness > Text Size, or Accessibility > Display &
//  Text Size > Larger Text). Cartouche's words are in iOS's text styles and
//  follow it: a screen that shows them whole at iOS's default size may cut
//  them at a larger one.
//

import UIKit

extension GalleryScenario {
    /// Gives the whole scene the scenario's text size: Cartouche's pages, and
    /// iOS's bars and alerts over them.
    @MainActor
    func sizeText() {
        guard let textSize else { return }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.traitOverrides.preferredContentSizeCategory = UIContentSizeCategory(rawValue: "UICTContentSizeCategory" + textSize)
        }
    }
}
