//
//  ResearchSheets.swift
//  CartoucheGallery
//
//  Research only, never merged (.github/sheet-opening-research): the sheet
//  the console opens, as main has it, or lighter (-ResearchLighter 1), each
//  part of it a view of its own (ResearchLighterSheet.swift).
//

import SwiftUI

@available(iOS 17.0, *)
@MainActor
@ViewBuilder
func researchSheet(entry: CartoucheEntry, memory: CartoucheMemoryReading?, onPlay: @escaping (LCAppModel) -> Void,
                   onSettings: @escaping (LCAppModel) -> Void, onImport: @escaping () -> Void,
                   onUninstall: @escaping (LCAppModel) -> Void,
                   onInstallStored: @escaping (CartoucheStoredGame) -> Void,
                   onInstallCloud: @escaping (CartoucheCloudBuilt) -> Void,
                   onExport: @escaping (LCAppModel) -> Void,
                   onEditInfo: @escaping () -> Void,
                   onShortcuts: @escaping (LCAppModel) -> Void,
                   onGuide: (() -> Void)?) -> some View {
    if ResearchSwitch.lighter {
        ResearchLighterSheet(entry: entry, memory: memory, onPlay: onPlay, onSettings: onSettings, onImport: onImport,
                             onUninstall: onUninstall, onInstallStored: onInstallStored, onInstallCloud: onInstallCloud,
                             onExport: onExport, onEditInfo: onEditInfo, onShortcuts: onShortcuts, onGuide: onGuide)
    } else {
        CartoucheGameSheetView(entry: entry, memory: memory, onPlay: onPlay, onSettings: onSettings, onImport: onImport,
                               onUninstall: onUninstall, onInstallStored: onInstallStored, onInstallCloud: onInstallCloud,
                               onExport: onExport, onEditInfo: onEditInfo, onShortcuts: onShortcuts, onGuide: onGuide)
    }
}
