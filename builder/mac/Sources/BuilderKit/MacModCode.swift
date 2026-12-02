//
//  MacModCode.swift
//  BuilderKit
//
//  The code of the mods of the games played on this Mac (CartoucheModCode,
//  decision 212): their plugins rewritten by nxnative's
//  scripts/prepare_mod.py, through the engine (cartouche_builder/modcode.py),
//  for the build of the game's app, its DMCommit. The console's Mods page
//  asks it once a mod with code is added, or again; a game's start asks it
//  for its mods on whose code waits, as when its app was built anew since
//  (MacGames.play). One mod at a time: a second ask for a mod waits for the
//  first's end and takes it. What came of it is noted beside the mod:
//  prepared, or why not, when nxnative said why; a Builder that has not set
//  nxnative up, or an engine that stopped, notes nothing, and the next start
//  tries again.
//

import CartoucheCore
import Foundation

public actor MacModCode {
    /// Rewrites the plugins of the mod in its folder for the game's app that
    /// nxnative's commit made: the engine's prepare-mod, the tests' own.
    public typealias Prepare = @Sendable (_ mod: URL, _ build: String?) async throws -> ModCodeAnswer

    private let run: Prepare
    /// The preparations under way, by the mod's folder.
    private var running: [String: Task<ModCodeAnswer, Error>] = [:]

    public init(_ run: @escaping Prepare) {
        self.run = run
    }

    /// With ENGINE, the app's, whichever it is when a mod is prepared: none
    /// yet is a Builder that has not set nxnative up.
    public init(engine: @escaping @Sendable () async -> Engine?) {
        self.init { mod, build in
            guard let engine = await engine() else {
                throw EngineFailure(kind: "blocked", message: tr("macModCode.notReady",
                                                                 "The Builder has not set up nxnative on this Mac yet, which prepares a mod’s code: set it up in the Builder, then prepare the mod again."))
            }
            return try await engine.prepareMod(mod, build: build)
        }
    }

    /// Prepares the code of the mod in MOD for the game's app at APP: noted
    /// beside it once done, or why nxnative could not, which it throws, as
    /// any other EngineFailure.
    @discardableResult
    public func prepare(_ mod: URL, app: URL) async throws -> ModCodeAnswer {
        let key = mod.standardizedFileURL.path
        if let under = running[key] {
            return try await under.value
        }
        let build = CartoucheModCode.build(ofApp: app)
        let run = self.run
        let task = Task<ModCodeAnswer, Error> {
            do {
                let answer = try await run(mod, build)
                try CartoucheModCode.markPrepared(mod, build: build, nxnative: answer.nxnative)
                return answer
            } catch let failure as EngineFailure where failure.kind == "mod_code" {
                try? CartoucheModCode.markFailed(mod, build: build, message: failure.message)
                throw failure
            }
        }
        running[key] = task
        defer { running[key] = nil }
        return try await task.value
    }

    /// Before the game of the app at APP starts, its Documents DOCUMENTS:
    /// the code of each of its mods on, never prepared or for another build
    /// of the game, prepared. One that fails stays out of the game, which
    /// starts all the same, why said beside it. How many were prepared.
    @discardableResult
    public func prepareBeforeStart(documents: URL, app: URL) async -> Int {
        let mods = CartoucheMods.load(in: documents, host: .mac(build: CartoucheModCode.build(ofApp: app)))
        let folder = CartoucheMods.folder(in: documents)
        var prepared = 0
        for mod in mods where mod.isOnHere {
            guard case .toPrepare = mod.code else { continue }
            if (try? await prepare(folder.appendingPathComponent(mod.folder, isDirectory: true), app: app)) != nil {
                prepared += 1
            }
        }
        return prepared
    }
}
