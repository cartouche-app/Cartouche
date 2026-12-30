//
//  ConsoleInstall.swift
//  Cartouche Builder
//
//  The game the app installs on this Mac, over the console as the iPhone
//  shows an install, with its Stop, as the iPhone's (CartoucheGameStop.swift):
//  the card asks first, and the app, which does the install, ends it
//  (AppModelInstall.swift).
//

import Foundation

extension CartoucheMacConsole {
    /// The game NAME the app installs on this Mac, at STEP, in its words,
    /// whether the player can stop it, and whether they did, until it ends;
    /// nil once it is over.
    public func showInstall(_ name: String?, step: String, canStop: Bool = false, stopping: Bool = false) {
        let actions = CartoucheGameActions.shared
        guard let name else {
            if actions.work != nil { actions.work = nil }
            return
        }
        var work = CartoucheGameWork(kind: .installing, name: name, step: step, place: CartoucheStoredGames.shared.serverName)
        if let shown = actions.work, shown.kind == .installing, shown.name == name { work = shown }
        work.step = step
        work.stage = canStop ? "unpacking" : ""
        work.stopping = stopping
        work.asksToStop = work.asksToStop && work.canStop
        if work != actions.work { actions.work = work }
    }
}

extension CartoucheGameActions {
    /// Stop, on the card of the install: it asks first, what is copied so
    /// far being lost, and Stop says it again. The card goes once the app
    /// says that the install is over.
    func stop() {
        guard let work, work.canStop else { return }
        guard work.asksToStop else {
            self.work?.asksToStop = true
            return
        }
        self.work?.asksToStop = false
        self.work?.stopping = true
        CartoucheMacConsole.shared.onStopInstall()
    }

    /// Go on, on the card that asks whether to stop.
    func goOn() {
        work?.asksToStop = false
    }
}
