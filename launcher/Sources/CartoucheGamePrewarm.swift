//
//  CartoucheGamePrewarm.swift
//  Cartouche
//
//  The lists of the pipelines an nxnative game prepares before its first
//  image, on the iPhone: its own sending of the list it made here, which
//  the measurements switch turns (CartouchePrewarmUpload,
//  docs/decisions/185.md), and the newest list of nxnative's, asked for as
//  the game starts and put beside its saves (CartouchePrewarmList,
//  docs/decisions/200.md), which prepareStart waits for
//  (CartoucheGameStart.swift). Cartouche for Mac does the same for the
//  games played on the Mac (BuilderKit/MacGames.swift).
//

import Foundation

extension CartoucheGameActions {
    /// Asks for the newest list of the pipelines APP prepares before its
    /// first image, and puts it in its Documents, beside its saves
    /// (CartouchePrewarmList): a task the start waits for a few seconds at
    /// most, which goes on after it. Nil for a game that reads none: drawn
    /// otherwise than with NVN, built before nxnative read such a list, or
    /// of an unknown title ID. What it did goes to the journal.
    static func askPrewarmList(of app: LCAppModel, container: LCContainer) -> Task<CartouchePrewarmList.Outcome, Never>? {
        guard let bundle = app.appInfo.bundlePath(),
              CartouchePrewarmList.reads(resources: URL(fileURLWithPath: bundle, isDirectory: true)),
              CartouchePrewarmList.reads(builtAt: CartoucheInstalledBuilds.shared.build(of: app).builtAt),
              let titleID = CartoucheCatalog.shared.gameTitle(of: app),
              CartouchePrewarmList.source(titleID: titleID) != nil,
              let domain = app.appInfo.bundleIdentifier() else { return nil }
        let home = guestHome(of: container)
        let documents = container.containerURL.appendingPathComponent("Documents", isDirectory: true)
        let allowed = measuresOn
        let name = app.displayName
        return Task.detached(priority: .userInitiated) { () -> CartouchePrewarmList.Outcome in
            // The game's preferences, where nxnative's own button keeps the
            // list's ETag: those it reads.
            guard let choices = CartoucheGamePreferences(domain: domain, home: home) else {
                return .failed("its preferences cannot be opened")
            }
            let outcome = await CartouchePrewarmList.update(titleID: titleID, folder: documents, choices: choices,
                                                            allowed: allowed)
            if outcome != .notDue {
                await MainActor.run { CartoucheReports.note(name + ": " + outcome.note) }
            }
            return outcome
        }
    }
}
