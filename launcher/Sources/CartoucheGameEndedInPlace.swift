//
//  CartoucheGameEndedInPlace.swift
//  Cartouche
//
//  How a game started in Cartouche's place ended. It takes Cartouche's own
//  process: once it stops, the player is back on the Home Screen, and
//  Cartouche opened again without a word on it, though nxnative had said
//  why. In December 2026, one in four of the copies that play there had a
//  game that crashed, or that ran out of room for its memory in files, and
//  the next session of the same game ended the same way two times in three.
//
//  So Cartouche writes down the game it gives its place to, and as it opens
//  again, says of it what the console says of a game that ends behind it
//  (CartoucheGameActions.gameDidEnd), with its report: that it could not
//  open, that it ran out of room, or that it crashed.
//

import Foundation

/// The game that Cartouche last gave its place to: in Cartouche's defaults,
/// written before the game's process takes over, and read once.
struct CartoucheInPlaceStart {
    static let key = "CartoucheGameInPlace"

    /// The data folder it runs with.
    let dataFolder: String
    var started = Date()

    func write(to defaults: UserDefaults = .standard) {
        defaults.set(["dataFolder": dataFolder, "started": started] as [String: Any], forKey: Self.key)
    }

    /// The last one, once: it is wiped as it is read.
    static func take(from defaults: UserDefaults = .standard) -> CartoucheInPlaceStart? {
        guard let last = defaults.dictionary(forKey: key) else { return nil }
        defaults.removeObject(forKey: key)
        guard let folder = last["dataFolder"] as? String, let started = last["started"] as? Date else { return nil }
        return CartoucheInPlaceStart(dataFolder: folder, started: started)
    }
}

extension CartoucheGameActions {
    /// Where LiveContainer keeps, for its next opening, why an app it gave
    /// its place to did not open, or the exception that ended it
    /// (LCBootstrap.m). Its own page then shows those words alone, in
    /// English (LCTabView.checkLastLaunchError).
    static let lastErrorKey = "error"

    private static var endInPlaceTold = false

    /// Tells, once, as Cartouche opens, how the game that last took its
    /// place ended, one of APPS.
    static func tellEndInPlace(among apps: [LCAppModel]) {
        guard !endInPlaceTold else { return }
        endInPlaceTold = true
        guard let start = CartoucheInPlaceStart.take(),
              let app = apps.first(where: { $0.uiContainers.contains { $0.folderName == start.dataFolder } }) else { return }
        shared.tellEnd(of: app, inPlaceSince: start)
    }

    /// What the console says of APP, which took Cartouche's place at START:
    /// nothing when the player quit it, nor when nothing says how it ended,
    /// as when iOS stopped it or the player closed it.
    func tellEnd(of app: LCAppModel, inPlaceSince start: CartoucheInPlaceStart) {
        guard let home = app.uiContainers.first(where: { $0.folderName == start.dataFolder })?.containerURL else { return }
        let said = UserDefaults.standard.string(forKey: Self.lastErrorKey)
        UserDefaults.standard.removeObject(forKey: Self.lastErrorKey)
        guard CartoucheGameExit.of(home: home, since: start.started) != .player else { return }
        let log = home.appendingPathComponent(CartoucheGameExit.log)
        if let said {
            stoppedOnError(app, error: NSError(domain: "LiveContainer", code: 1, userInfo: [NSLocalizedDescriptionKey: said]),
                           after: nil, by: "LiveContainer")
        } else if let stop = CartoucheGameExit.tail(ofLog: log, since: start.started, bytes: CartoucheGameRoom.tailBytes)
            .flatMap(CartoucheGameRoom.stop(inLog:)) {
            stoppedForRoom(app, stop)
        } else {
            let written = (try? FileManager.default.attributesOfItem(atPath: log.path))?[.modificationDate] as? Date
            let seconds = written.map { $0.timeIntervalSince(start.started) }.flatMap { $0 >= 0 ? $0 : nil }
            guard let crashed = crashNotice(of: app, dataFolder: start.dataFolder, started: start.started, after: seconds,
                                            inPlace: true) else { return }
            notice = crashed
        }
    }
}
