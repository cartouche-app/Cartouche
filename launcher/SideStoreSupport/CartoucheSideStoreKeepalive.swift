//
//  CartoucheSideStoreKeepalive.swift
//  Cartouche
//
//  The built-in SideStore keeps its process awake with a silent sound played
//  in a loop, its keepalive, and LiveProcess, where it runs, declares the
//  audio background mode. It started the sound as it launched for an action,
//  a renewal, a sign-in, the registration of this iPhone or an update, and
//  never stopped it: LiveContainer leaves SideStore's process running once
//  its action is over, and the sound went on in the background, until iOS
//  ended the process, which drained the battery.
//
//  Now the bridge in SideStore's process (SideStoreClient,
//  app/patches/livecontainer/0021) tells SideStore when each action starts
//  and ends, and SideStore keeps its process awake for that action alone
//  (CartoucheKeepalive, app/patches/sidestore/0029). Between two actions its
//  process may sleep, and lose its connections with it: Cartouche's side of
//  the bridge (RefreshHandler) ends a SideStore that has waited longer than
//  `idleLimit` for its next action, and starts a new one for it.
//
//  This file joins LiveContainer's SideStoreSupport framework, which cannot
//  import SideStore: it finds SideStore's class by its Objective-C name.
//

import Foundation

enum CartoucheSideStoreKeepalive {
    /// The Objective-C name of SideStore's class that hears of each action
    /// (CartoucheKeepaliveBridge, in SideStore).
    static let className = "CartoucheKeepaliveBridge"

    /// How long a SideStore may wait for its next action and still take it.
    static let idleLimit: TimeInterval = 30

    /// Whether a SideStore whose last action ended at ENDED, nil while one
    /// runs or before its first one ended, has waited too long to take the
    /// next one at NOW.
    static func isIdle(since ended: Date?, now: Date = Date()) -> Bool {
        guard let ended else { return false }
        return now.timeIntervalSince(ended) > idleLimit
    }

    /// An action starts in SideStore's process.
    static func actionStarted() {
        tell("actionStarted")
    }

    /// The action ended there, done or failed.
    static func actionEnded() {
        tell("actionEnded")
    }

    private static func tell(_ name: String) {
        #if canImport(ObjectiveC)
        typealias Call = @convention(c) (AnyObject, Selector) -> Void
        let selector = NSSelectorFromString(name)
        guard let bridge = NSClassFromString(className),
              let method = class_getClassMethod(bridge, selector) else {
            NSLog("[Cartouche] SideStore has no %@.%@: it keeps its process awake as it did", className, name)
            return
        }
        unsafeBitCast(method_getImplementation(method), to: Call.self)(bridge as AnyObject, selector)
        #endif
    }
}
