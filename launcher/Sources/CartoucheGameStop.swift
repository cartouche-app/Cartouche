//
//  CartoucheGameStop.swift
//  Cartouche
//
//  An install of a game, or its copy to the games folder, stopped before
//  its end: by the player, from its card over the console
//  (CartoucheGameWorkView), or outside Cartouche, by the player or by iOS
//  (CartoucheContinuedWork). A step of the game actions
//  (CartoucheGameActions.swift), in a file of its own, as a file over 1,400
//  lines grows no longer (decision 198).
//
//  The card covers the console until the step is over, and only the Live
//  Activity stopped one, which iOS shows outside Cartouche alone: a player
//  who had chosen the wrong file, or whose server or iCloud Drive took too
//  long, could only force Cartouche to quit. In December, one file chosen
//  for a game in ten ended with Cartouche opened again, and nothing said of
//  the install.
//

import Foundation

extension CartoucheGameActions {
    /// Stop, on the card of the install or the copy under way: it stops,
    /// while it can (CartoucheGameWork.canStop), at once when nothing of the
    /// game is copied yet; the card asks first otherwise, and Stop says it
    /// again. Nothing more is said of it: the card goes, and the console
    /// comes back as it was.
    func stop() {
        guard let work, work.canStop else { return }
        guard work.asksToStop || !work.losesIfStopped else {
            self.work?.asksToStop = true
            return
        }
        if let checking {
            CartoucheReports.note(work.title + ": stopped by the player")
            // Nothing is unpacked yet, and a read may wait for minutes: for
            // iCloud Drive to bring the whole file, or for a server of Files
            // that no longer answers. It ends by itself, unheard, and the
            // player goes on at once.
            checking.cancel()
            self.checking = nil
            workFailed = true
            self.work = nil
            return
        }
        guard let transfer, !stopped else { return }
        CartoucheReports.note(work.title + ": stopped by the player")
        stopped = true
        stoppedFromCard = true
        // Until the block under way is read or written, and what came of the
        // game is erased.
        self.work?.stopping = true
        transfer.cancel()
    }

    /// Go on, on the card that asks whether to stop.
    func goOn() {
        work?.asksToStop = false
    }

    /// The player stopped the install or the copy from the Live Activity,
    /// or iOS did, while Cartouche was in the background: it stops, unless
    /// the game is in place already, once it is being signed, and its
    /// install finishes.
    func stopFromOutside() {
        guard let work, transfer != nil, !stopped else { return }
        self.work?.outside = false
        if Self.finishing.contains(work.stage) {
            CartoucheReports.note(work.title + ": the game is in place already, and its install goes on")
            return
        }
        stopped = true
        transfer?.cancel()
    }

    /// The stages of an install where the game is in place already: it is
    /// signed, then its saves come, with its mods and cheats.
    private static let finishing: Set<String> = ["signing", "savesSync", "kitsComing"]
}
