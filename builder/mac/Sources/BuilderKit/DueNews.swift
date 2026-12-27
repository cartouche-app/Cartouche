//
//  DueNews.swift
//  Cartouche Builder
//
//  What the app tells the player, in a notification, of the games a build
//  is due for once it has checked nxnative: those that crash as they start,
//  which a build mends (Crashing.swift), then those nxnative improved. Each
//  game once, until a build of it or nxnative changes why it is due.
//

import Foundation

public struct DueNews: Equatable, Sendable {
    public var title: String
    public var body: String
    /// The game it is about, by its title ID, when it is about one alone.
    public var game: String?

    public init(title: String, body: String, game: String? = nil) {
        self.title = title
        self.body = body
        self.game = game
    }

    /// The news of DUE, the games a build is due for, since the player was
    /// TOLD of some; and those they are told of now, for the next time. A
    /// game never built is no news: the player put it there.
    public static func of(_ due: [Game], told: Set<String>) -> (news: [DueNews], told: [String]) {
        let games = due.filter { $0.reasons != ["new"] }
        let fresh = games.filter { !told.contains(key($0)) }
        var news: [DueNews] = []
        let crashing = fresh.filter(\.dueForCrash)
        if let game = crashing.first {
            news.append(crashing.count == 1
                ? DueNews(title: trf("dueNews.crashesAsItStarts", "%@ crashes as it starts", "\(game.name)"),
                          body: tr("dueNews.aRebuildFixesIt", "A rebuild fixes it, and is ready to start."), game: game.titleID)
                : DueNews(title: trf("common.ofYourGamesCrash", "%@ of your games crash as they start", "\(crashing.count)"), body: names(crashing)))
        }
        let improved = fresh.filter { !$0.dueForCrash }
        if let game = improved.first {
            news.append(improved.count == 1
                ? DueNews(title: trf("dueNews.nxnativeImproved", "nxnative improved %@", "\(game.name)"),
                          body: tr("dueNews.rebuildIsReadyToStart", "A rebuild is ready to start."), game: game.titleID)
                : DueNews(title: trf("common.nxnativeImprovedOfYourGames", "nxnative improved %@ of your games", "\(improved.count)"), body: names(improved)))
        }
        return (news, games.map(key).sorted())
    }

    /// GAME as it is told of: one told of for nxnative's improvements is
    /// told of again once it is known to crash.
    private static func key(_ game: Game) -> String {
        game.dueForCrash ? game.titleID + " crashing" : game.titleID
    }

    private static func names(_ games: [Game]) -> String {
        games.prefix(4).map(\.name).joined(separator: ", ") + (games.count > 4 ? "…" : "")
    }
}
