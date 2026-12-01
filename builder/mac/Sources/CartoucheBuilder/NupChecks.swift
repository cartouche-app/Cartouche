//
//  NupChecks.swift
//  Cartouche Builder
//
//  The NUPs' checks as the app follows them (decision 202). The engine
//  starts the check itself when it reads the library and NUPs wait for it
//  (cartouche_builder/checks.py); the app reads the library again each time
//  the check writes its file, so that a NUP being read, sound or damaged
//  shows without waiting for the next look, and tells the measurements once
//  of each NUP found damaged (NupCheck.events): builder.skipped, its cause
//  damaged, at the step "check".
//  It follows the same way the copy into the games folder of the builds
//  made with nxnative's commands beside the games' files (decision 209,
//  cartouche_builder/handmade.py), which writes handmade.json: a game's
//  sheet shows its build there once it is.
//

import BuilderKit
import Combine
import Foundation

@MainActor
final class NupChecks {
    static let shared = NupChecks()
    /// How often the check's file is looked at while NUPs wait, and how
    /// often at most the library is read again for it: with the games on a
    /// NAS, a read takes tens of seconds.
    static let look: Duration = .seconds(5)
    static let reads: TimeInterval = 15
    /// The checks told, by their keys: the last ones, enough for any
    /// library.
    static let toldKey = "NupChecksTold"
    static let kept = 400

    private var watch: AnyCancellable?
    private var follow: Task<Void, Never>?
    private var pending = 0

    /// Follows MODEL's library from now on.
    func start(_ model: AppModel) {
        guard watch == nil, !model.sample else { return }
        watch = model.$library
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak model] library in
                guard let self, let model else { return }
                self.tell(library, telemetry: model.telemetry)
                self.pending = (library.nupChecks ?? 0) + (library.takingIn ?? 0)
                if self.pending > 0 { self.followChecks(model) }
            }
    }

    /// The NUPs found damaged not told yet, told once each.
    private func tell(_ library: Library, telemetry: BuilderTelemetry) {
        let defaults = UserDefaults.standard
        var told = defaults.stringArray(forKey: Self.toldKey) ?? []
        let events = NupCheck.events(library, sent: Set(told))
        guard !events.isEmpty else { return }
        for (key, event) in events {
            telemetry.event(event.name, game: event.game, fields: event.fields)
            told.append(key)
        }
        defaults.set(Array(told.suffix(Self.kept)), forKey: Self.toldKey)
    }

    /// While NUPs wait for their check, or builds made by hand go to the
    /// games folder, the library read again when the check or the copy
    /// writes its file, not while a batch runs (both stop for it, and the
    /// batch's end reads the library).
    private func followChecks(_ model: AppModel) {
        guard follow == nil else { return }
        let files = ["checks.json", "handmade.json"].map { model.home.root.appendingPathComponent($0) }
        follow = Task { [weak self, weak model] in
            var seen = NupChecks.written(files)
            var read = Date.distantPast
            while !Task.isCancelled {
                try? await Task.sleep(for: NupChecks.look)
                guard let self, let model, self.pending > 0 else { break }
                let now = NupChecks.written(files)
                guard now != seen, !model.isBuilding, Date().timeIntervalSince(read) >= NupChecks.reads else { continue }
                seen = now
                read = Date()
                await model.refreshLibrary(update: false, quietly: true)
            }
            self?.follow = nil
        }
    }

    private static func written(_ files: [URL]) -> [Date?] {
        files.map { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }
    }
}
