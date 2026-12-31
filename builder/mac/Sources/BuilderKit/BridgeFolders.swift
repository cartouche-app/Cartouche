//
//  BridgeFolders.swift
//  Cartouche Builder
//
//  The games folder the Mac shares, gone when an iPhone asks for it
//  (BridgeServer's Session). It is often on a NAS, whose share macOS lost
//  while the Mac was away from home or slept, or did not find as it started,
//  and nothing connected it again before the player came to the Mac: until
//  then their iPhone was told there were no games. The app has macOS connect
//  it again (BridgeFoldersSource), and the iPhone is answered from it.
//
//  - An iPhone waits for the folder a moment only, less than it does for a
//    list (CartoucheBridge.patience). Past it, the iPhone is told that the
//    folder is not there, and finds it the next time it reads its games.
//  - A folder that does not come back is asked for again once in a while
//    only: an iPhone reads its games folders each time its player comes back
//    to Cartouche, and macOS may show a window of its own for a share it
//    cannot connect.
//

import CartoucheCore
import Foundation

/// What brings the games folder back: the app, whose engine keeps the
/// address of the share it is on.
@MainActor
public protocol BridgeFoldersSource: AnyObject {
    /// Has macOS connect the games folder's share again, and says whether
    /// the folder is there now.
    func bridgeConnectGames() async -> Bool
}

/// The tries at bringing the games folder back, one at a time for all the
/// iPhones that ask.
final class BridgeFolderReturn: @unchecked Sendable {
    /// How long an iPhone waits for the folder, in seconds.
    let patience: TimeInterval
    /// How long after a try that did not bring it back the next one may
    /// start.
    let spacing: TimeInterval
    private let lock = NSLock()
    /// The try under way, or the last one that did not bring it back.
    private var last: (start: DispatchTime, end: BridgeAnswer<Bool>)?

    init(patience: TimeInterval = 15, spacing: TimeInterval = 10 * 60) {
        self.patience = patience
        self.spacing = spacing
    }

    /// Whether SOURCE brought the folder back in time: false for a try that
    /// goes on, and for one a moment ago that did not.
    func brought(by source: BridgeFoldersSource) async -> Bool {
        let (start, end) = lock.withLock { () -> (DispatchTime, BridgeAnswer<Bool>) in
            if let last, passed(since: last.start) < spacing { return last }
            let made = (start: DispatchTime.now(), end: BridgeAnswer<Bool>())
            last = made
            Task { [self] in
                let isThere = await source.bridgeConnectGames()
                if isThere { lock.withLock { if last?.end === made.end { last = nil } } }
                made.end.give(isThere)
            }
            return made
        }
        return await end.value(within: max(0, patience - passed(since: start))) ?? false
    }

    private func passed(since start: DispatchTime) -> TimeInterval {
        TimeInterval(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000_000
    }
}
