//
//  LibraryCount.swift
//  BuilderKit
//
//  What the library's page says under its name: how many games there are,
//  and what they wait for.
//

import Foundation

public enum LibraryCount {
    /// GAMES in the library, of which BUILDING and WAITING in the batch that
    /// runs, and TO REBUILD those that are due and in no batch. Nothing for
    /// an empty library, of which the page says below what to do: 0 games,
    /// all up to date, was no news of a player's first look at it.
    public static func words(games: Int, building: Int = 0, waiting: Int = 0, toRebuild: Int = 0) -> String {
        guard games > 0 else { return "" }
        let count = games == 1 ? trf("library.games.one", "%@ game", "\(games)") : trf("library.games", "%@ games", "\(games)")
        var parts = [count]
        if building > 0 { parts.append(trf("library.building", "%@ building", "\(building)")) }
        if waiting > 0 { parts.append(trf("library.waiting", "%@ waiting", "\(waiting)")) }
        if toRebuild > 0 { parts.append(trf("library.toRebuild", "%@ to rebuild", "\(toRebuild)")) }
        guard parts.count > 1 else { return count + tr("library.allUpToDate", ", all up to date") }
        return parts.joined(separator: " · ")
    }
}
