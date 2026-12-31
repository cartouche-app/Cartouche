//
//  AppModelInstall.swift
//  Cartouche Builder
//
//  A game's app installed on this Mac: from the one file the games folder
//  keeps it in (a NAS's), or from the iPhone's games folder, where another
//  Mac sent it (IPhoneGames.swift). One at a time; how far it is shows on the
//  game's page and over the console, with Stop on both. In December, half of
//  them took nearly two minutes or more, and a quarter over six, the console
//  covered meanwhile: a player who wanted to play at once, or whose NAS was
//  slow, could only wait.
//

import BuilderKit
import Foundation

/// The install of a game on this Mac under way.
struct MacInstall: Equatable {
    let titleID: String
    let name: String
    /// How far it is, in the engine's words.
    var message: String
    /// Whether the player can stop it: until the app is in its place.
    var canStop = false
    /// Whether the player stopped it: it ends in a moment.
    var stopping = false
}

extension AppModel {
    /// The game whose app is being installed on this Mac, and how far it is.
    var installing: String? { macInstall?.titleID }
    var installMessage: String {
        guard let macInstall else { return "" }
        return macInstall.stopping ? tr("common.stopping", "Stopping…") : macInstall.message
    }

    /// Installs on this Mac GAME's app the games folder keeps in one file (a
    /// NAS's), or makes this Mac's copy of it again of the newest build.
    func installMac(_ game: Game) async throws {
        guard let engine, !sample else { return }
        let titleID = game.titleID
        let again = game.mac?.hasApp ?? false
        let started = Date()
        try await runInstall(of: titleID, name: game.name) { say in
            let answer = try await untilStopped { try await engine.installMac(titleID, line: say) }
            telemetry.event("builder.macInstalled", game: answer.titleID,
                            fields: BuilderTelemetry.installedFields(bytes: answer.bytes, seconds: Date().timeIntervalSince(started), again: again))
            await refreshLibrary(update: false)
            if storage != nil { await loadStorage() }
        }
    }

    /// Runs WORK as the install of TITLE_ID's game, NAME, on this Mac: one at
    /// a time, what it says shown on the console and on the game's page. The
    /// part of WORK the player can stop goes through untilStopped.
    func runInstall(of titleID: String, name: String, _ work: (@escaping @Sendable (String) -> Void) async throws -> Void) async throws {
        guard macInstall == nil else {
            throw EngineFailure(kind: "busy", message: tr("appModel.waitForTheInstallationUnder", "Wait for the installation under way to finish."))
        }
        macInstall = MacInstall(titleID: titleID, name: name,
                                message: trf("appModel.installingOnThisMac", "Installing %@ on this Mac…", "\(name)"))
        defer { macInstall = nil }
        try await work { [weak self] line in
            Task { @MainActor in
                if self?.installing == titleID { self?.macInstall?.message = line }
            }
        }
        installsStopped.remove(titleID.uppercased())
    }

    /// WORK, which the player's Stop ends, as does the end of the task that
    /// asked for it: what was fetched or unpacked is removed, and a
    /// CancellationError thrown, whatever the read or the program it ended
    /// said. One whose app was in its place already goes on to its end.
    func untilStopped<T: Sendable>(_ work: @escaping @MainActor () async throws -> T) async throws -> T {
        let task = Task { @MainActor in
            do {
                return try await work()
            } catch {
                try Task.checkCancellation()
                throw error
            }
        }
        endInstall = { task.cancel() }
        macInstall?.canStop = true
        defer {
            endInstall = nil
            macInstall?.canStop = false
            macInstall?.stopping = false
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    /// Stop, on the game's page or on the console's card. The app this Mac
    /// has already, when there is one, stays, and plays from then on: the
    /// newer one waits for the player to ask for it, or for Cartouche to open
    /// again.
    func stopInstall() {
        guard let macInstall, macInstall.canStop, !macInstall.stopping else { return }
        installsStopped.insert(macInstall.titleID.uppercased())
        self.macInstall?.stopping = true
        endInstall?()
    }

    /// Whether the player stopped the newer app of TITLE_ID's game on its way.
    func stoppedInstall(of titleID: String) -> Bool {
        installsStopped.contains(titleID.uppercased())
    }
}
