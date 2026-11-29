//
//  CartoucheHomeHold.swift
//  Cartouche
//
//  Both sticks of a controller pressed in together, L3 and R3, held a
//  second, bring back the console over a game behind it, as the Home
//  button does (docs/decisions/180.md). From iOS 27, iOS gives a
//  controller's Home button only to an app the player has put in Home
//  Button Overrides (Settings › General › Game Controllers), and opens
//  Apple's Games for any other. A game behind the console runs in
//  Cartouche's LiveProcess extension, a process of its own that has the
//  controllers while the game is on screen (decision 123), which that list
//  cannot hold: its Home button opened Apple's Games overlay over the game,
//  even with Cartouche in the list, and the console never came (iOS 27.3,
//  2026-11-28). Every other button reaches the game; iOS records a video of
//  the screen for − and + held on a DualSense, and keeps none of the
//  sticks.
//
//  The game's process says when both are in and when one comes up
//  (launcher/LiveProcessSupport/CartoucheGuest.m); this says when that
//  makes a hold, once for each, so that both pressed in for a moment,
//  which a game may ask for, show no console. Foundation only, so that it
//  is tested on a Mac (swift test --package-path launcher).
//

import Foundation

/// When both sticks pressed in together bring back the console.
struct CartoucheHomeHold: Equatable {
    /// How long both stay down: a press of both for a moment brings
    /// nothing.
    static let delay: TimeInterval = 1

    /// Since when both are down, nil while one is up.
    private(set) var heldSince: Date?
    /// Whether this hold has brought the console already: one hold, one
    /// console, until one of them comes up.
    private(set) var done = false

    /// Both sticks came down, pressed in (HELD), or one of them came up, at
    /// NOW.
    mutating func changed(held: Bool, now: Date) {
        if held {
            if heldSince == nil {
                heldSince = now
                done = false
            }
        } else {
            heldSince = nil
            done = false
        }
    }

    /// Whether the hold brings back the console now, at NOW: once it has
    /// lasted the delay, and once only.
    mutating func check(now: Date) -> Bool {
        guard let heldSince, !done, now.timeIntervalSince(heldSince) >= Self.delay else { return false }
        done = true
        return true
    }
}
