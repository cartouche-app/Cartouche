//
//  CheatsCarry.swift
//  BuilderKit
//
//  A game's cheats of another build made for the one installed on this Mac
//  by the engine (cartouche_builder/cheats.py, decision 215): nxnative's
//  scripts/cheat_anchor.py, with the game's code of both builds, which the
//  engine finds among the game's files. The console's Cheats page asks for
//  it (ConsoleWindow.swift).
//

import Foundation

/// What the engine made.
public struct CheatsCarryAnswer: Decodable, Equatable, Sendable {
    /// The build made for, and the one the cheats were of.
    public var build: String
    public var old: String
    /// The source it compiled, in the cheats folder.
    public var source: String
    /// Whether it imported the old build's file first, with its code.
    public var imported: Bool
    /// How many entries it compiled, and how many cheats it left out.
    public var compiled: Int?
    public var skipped: Int?
    /// How many ticks went with them.
    public var ticks: Int
    public var seconds: Double?
}

extension Engine {
    /// Makes the game of TITLEID's cheats of build OLD, in FOLDER, its
    /// cheats folder, for BUILD, the one installed on this Mac; LINE hears
    /// how far it is. Blocked, in the player's words, without the game's
    /// code of either, or while a batch runs.
    public func carryCheats(_ titleID: String, folder: URL, build: String, from old: String,
                            line: (@Sendable (String) -> Void)? = nil) async throws -> CheatsCarryAnswer {
        try await api(CheatsCarryAnswer.self, ["cheats-carry", titleID, "--folder", folder.path, "--build", build, "--from", old],
                      timeout: 3600, line: line)
    }
}
