//
//  CartoucheGameUnfinished.swift
//  Cartouche
//
//  The install of a game, or its copy to the games folder, that Cartouche's
//  own end cut short (CartoucheUnfinishedInstall.swift): written down while
//  it is on its way, and told as Cartouche opens again.
//

import Foundation
import UIKit

/// Writes down the step on its way: as it starts, at each of its stages, as
/// the player leaves Cartouche or comes back, as iOS says that it ends
/// Cartouche, and every other second, since nothing else says it.
@MainActor
final class CartoucheInstallWatch: NSObject {
    static let shared = CartoucheInstallWatch()

    private let mark = CartoucheUnfinishedMark.standard
    private var underWay: CartoucheUnfinishedInstall?
    private var writing: Task<Void, Never>?

    /// What Cartouche does with a game now, WORK, which came FROM there. A
    /// step that a stop still ends is one that Cartouche's end cuts short:
    /// not a game in place already, which shows on the console and which
    /// Play signs, nor one the player stops.
    func follow(_ work: CartoucheGameWork?, from place: String?) {
        guard let work, work.canStop else { return end() }
        let before = underWay
        underWay = CartoucheUnfinishedInstall(name: work.name, isCopy: work.kind == .exporting,
                                              from: work.kind == .installing ? place : nil,
                                              step: work.title + ": " + work.step, stage: work.stage, fraction: work.fraction,
                                              started: work.started, seen: Date(), inFront: true, outside: work.outside,
                                              closed: before?.closed ?? false)
        if before == nil { begin() }
        if before?.stage != work.stage { write() }
    }

    private func begin() {
        for name in [UIApplication.didEnterBackgroundNotification, UIApplication.willEnterForegroundNotification,
                     UIApplication.willTerminateNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(heard(_:)), name: name, object: nil)
        }
        writing = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, !Task.isCancelled else { return }
                self.write()
            }
        }
    }

    /// As the player leaves or comes back, the app's own state does not say
    /// it yet.
    @objc private func heard(_ news: Notification) {
        switch news.name {
        case UIApplication.didEnterBackgroundNotification: write(inFront: false)
        case UIApplication.willEnterForegroundNotification: write(inFront: true)
        default: closing()
        }
    }

    /// iOS ends Cartouche, and says so (CartoucheUnfinishedInstall.closed).
    func closing() {
        underWay?.closed = true
        write()
    }

    private func write(inFront: Bool? = nil) {
        guard var install = underWay else { return }
        install.seen = Date()
        install.inFront = inFront ?? (UIApplication.shared.applicationState != .background)
        mark.write(install)
    }

    private func end() {
        guard underWay != nil else { return }
        underWay = nil
        writing?.cancel()
        writing = nil
        NotificationCenter.default.removeObserver(self)
        mark.clear()
    }
}

extension CartoucheGameActions {
    private static var unfinishedTold = false

    /// Tells, once, as Cartouche opens, of the install or the copy that was
    /// under way when it last ended.
    static func tellUnfinished() {
        guard !unfinishedTold else { return }
        unfinishedTold = true
        guard let install = CartoucheUnfinishedMark.standard.take() else { return }
        shared.tell(install)
    }

    /// The game is not there, or not in the games folder, and what was
    /// copied of it is gone: the player starts again.
    func tell(_ install: CartoucheUnfinishedInstall) {
        let title = install.isCopy ? CartoucheText.exportUnfinished : CartoucheText.installUnfinished
        let message = install.isCopy ? CartoucheText.exportUnfinishedMessage(install.name)
            : CartoucheText.installUnfinishedMessage(install.name)
        let report = CartoucheReports.make(install.isCopy ? .export : .install, title, message: message, step: install.step,
                                           fraction: install.fraction, stage: install.stage, seconds: install.seconds,
                                           failure: install.failure, measures: install.measures)
        notice = CartoucheGameNotice(title: title, message: message, report: report)
    }
}
