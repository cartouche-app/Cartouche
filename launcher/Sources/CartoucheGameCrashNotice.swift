//
//  CartoucheGameCrashNotice.swift
//  Cartouche
//
//  What the console says of a game that crashed (CartoucheGameCrash), as
//  the game ends behind it (CartoucheGameActions.gameDidEnd), or as
//  Cartouche opens again after a game that took its place (tellEndInPlace):
//  that it crashed, that building it again is what most often helps, and
//  the report, with where it crashed and the build that did. Apart from the
//  game actions, a file long enough as it is.
//

import Foundation

extension CartoucheGameActions {
    /// The notice of APP, whose session that STARTED in DATAFOLDER crashed,
    /// behind the console or IN Cartouche's PLACE, so long AFTER its start,
    /// with READING, its last reading of its memory; nil when nxnative does
    /// not say that it crashed. On an iPhone whose GPU nxnative refuses, a
    /// build that does not convert its textures for it stops before its
    /// first image, from any nxnative like it: the notice says which one to
    /// build it from, as its install did. The session's measurements have
    /// the crash (CartoucheGameMeasures.End): the report is not told to them
    /// again.
    func crashNotice(of app: LCAppModel, dataFolder: String, started: Date, after seconds: TimeInterval?, inPlace: Bool = false,
                     reading: CartoucheGameMemoryReading? = nil) -> CartoucheGameNotice? {
        guard let container = app.uiContainers.first(where: { $0.folderName == dataFolder }),
              let crash = CartoucheGameCrash.of(home: container.containerURL, since: started) else { return nil }
        let title = CartoucheText.gameCrashedTitle(app.displayName)
        let draws = CartoucheDevice.supportsBCTextureCompression
            || CartoucheCatalog.shared.entries(for: [app]).owned.first?.convertsBCTextures ?? false
        let message = draws ? CartoucheText.gameCrashed : CartoucheText.installGPUAdvice
        var facts = Self.buildFacts(CartoucheInstalledBuilds.shared.build(of: app))
        facts.append(.init("Crash", crash.words))
        let place = inPlace ? "in Cartouche's place" : "behind the console"
        facts.append(.init("After", (seconds.map { "\(max(Int($0), 0)) s, " } ?? "") + place, own: true))
        if let reading {
            facts.append(.init("Memory of the game", "at most \(reading.peakMiB) of \(reading.limitMiB) MiB", own: true))
        }
        facts.append(.init("Its log", "Share the log, in the game's sheet", own: true))
        let report = CartoucheReports.make(.start, title, message: message, facts: facts, telling: false)
        return CartoucheGameNotice(title: title, message: message, report: report)
    }
}
