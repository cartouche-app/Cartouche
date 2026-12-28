//
//  GalleryNewMac.swift
//  Cartouche Builder
//
//  The gallery's library of a new Mac, whose player left the setup assistant
//  before its folders: no game yet, and the card that says which folders to
//  choose, in the engine's own words (cartouche_builder/config.py, problems).
//

import BuilderKit

extension Gallery {
    /// LIBRARY and CONFIG before any folder is chosen.
    static func startAnew(_ library: inout Library, _ config: inout BuilderConfig) {
        library.problems = ["config.no_sources", "config.no_games"].map { engineWords($0) }
        library.folders = nil
        library.issues = []
        library.notes = []
        library.games = []
        config.sources = ""
        config.games = ""
        config.keys = ""
    }
}
