//
//  GalleryBanners.swift
//  Cartouche Builder
//
//  The gallery's errors above a page, each with its report under it: the
//  nightly run turned on where macOS refuses it; a look that Cartouche
//  stopped, as Engine.swift says it: the library's, at a game's file in
//  iCloud Drive that this Mac does not have, and the storage's, on a NAS that
//  answers no more; and the library read without a network, where nxnative
//  was not reached. The file is made up.
//

import BuilderKit
import Foundation

extension Gallery {
    /// The error above PAGE; nil on the others.
    static func banner(on page: Page) -> Banner? {
        switch page {
        case .activityNight:
            // Its folder is another account's, or locked
            // (cartouche_builder/schedule.py).
            banner(EngineFailure(kind: "error", message: engineWords("schedule.refused")), step: "settings")
        case .libraryStopped:
            banner(stopped(at: #"{"at": "identify.ids", "name": "Kirby and the Forgotten Land [01004D300C5AE000].nsp", "disk": ""}"#), step: "library")
        case .libraryUnreached:
            // cartouche_builder/api.py, library.
            banner(EngineFailure(kind: "engine", message: engineWords("engine.meanwhile", ["why": engineWords("engine.unreached")])), step: "check")
        case .storageStopped:
            banner(stopped(at: #"{"at": "storage.disk", "name": "Builds", "disk": "Jeux"}"#), step: "storage")
        default: nil
        }
    }

    private static func banner(_ failure: EngineFailure, step: String) -> Banner {
        Banner(kind: .error, text: failure.message, problem: BuilderProblem(failure, message: failure.message, step: step))
    }

    /// A look whose last line is LINE (cartouche_builder/news.py), stopped
    /// after a long silence.
    private static func stopped(at line: String) -> EngineFailure {
        EngineFailure(unanswered: RunResult(status: SIGTERM, errors: Data(line.utf8), timedOut: true))
    }
}
