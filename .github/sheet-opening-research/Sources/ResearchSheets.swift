//
//  ResearchSheets.swift
//  CartoucheGallery
//
//  Research only, never merged (.github/sheet-opening-research): the sheet
//  the console opens, as main has it, or later (-ResearchLater 1), whose
//  sections under the first screen come once it shows
//  (ResearchLaterSheet.swift).
//

import SwiftUI

@available(iOS 17.0, *)
@MainActor
@ViewBuilder
func researchSheet(entry: CartoucheEntry, memory: CartoucheMemoryReading?, onPlay: @escaping (LCAppModel) -> Void,
                   onSettings: @escaping (LCAppModel) -> Void, onImport: @escaping () -> Void,
                   onUninstall: @escaping (LCAppModel) -> Void,
                   onInstallStored: @escaping (CartoucheStoredGame) -> Void = { _ in },
                   onInstallCloud: @escaping (CartoucheCloudBuilt) -> Void = { _ in },
                   onExport: @escaping (LCAppModel) -> Void = { _ in },
                   onEditInfo: @escaping () -> Void = {},
                   onShortcuts: @escaping (LCAppModel) -> Void = { _ in },
                   onGuide: (() -> Void)?,
                   opensOnManagement: Bool = false) -> some View {
    if ResearchSwitch.later {
        ResearchLaterSheet(entry: entry, memory: memory, onPlay: onPlay, onSettings: onSettings, onImport: onImport,
                           onUninstall: onUninstall, onInstallStored: onInstallStored, onInstallCloud: onInstallCloud,
                           onExport: onExport, onEditInfo: onEditInfo, onShortcuts: onShortcuts, onGuide: onGuide,
                           opensOnManagement: opensOnManagement)
    } else {
        CartoucheGameSheetView(entry: entry, memory: memory, onPlay: onPlay, onSettings: onSettings, onImport: onImport,
                               onUninstall: onUninstall, onInstallStored: onInstallStored, onInstallCloud: onInstallCloud,
                               onExport: onExport, onEditInfo: onEditInfo, onShortcuts: onShortcuts, onGuide: onGuide,
                               opensOnManagement: opensOnManagement)
    }
}
