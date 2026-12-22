//
//  CartoucheFolderRetry.swift
//  Cartouche
//
//  The games folders Cartouche found gone: a folder of Files the player
//  moved, renamed or deleted, or whose app went, which iOS no longer finds
//  by the bookmark Cartouche kept (folderGone), or a folder no longer on
//  the player's Google Drive (notThere). Cartouche read each of them again
//  each time it came back, and reported each time: 93 reports of 4 copies
//  of 0.23.0, one of them 55 to 66 a day (the project's audit of 19
//  December 2026, B2). Now Cartouche tries such a folder again by itself a
//  minute after it found it gone, ten minutes after the second time, then
//  an hour after each other; the player's own refresh tries at once. It
//  reports it the first time only, until the folder reads again, and asks
//  the player once whether to choose it again or stop using it. Kept
//  between starts of Cartouche, so that a Cartouche iOS closed and opened
//  again does not start over. Platform-independent: tested on its own by
//  launcher/Package.swift.
//

import Foundation

public struct CartoucheFolderRetry<Place: Hashable & Codable>: Codable, Equatable {
    /// How long Cartouche leaves a folder alone after it found it gone,
    /// once, twice, then each other time.
    public static var waits: [TimeInterval] { [60, 10 * 60, 60 * 60] }

    /// A folder found gone: how many times in a row, the last one when,
    /// and whether Cartouche asked the player about it already.
    public struct Gone: Codable, Equatable {
        public var times: Int
        public var last: Date
        public var asked = false
    }

    public private(set) var gone: [Place: Gone] = [:]

    public init() {}

    /// How long Cartouche leaves a folder alone after it found it gone
    /// TIMES in a row.
    public static func wait(after times: Int) -> TimeInterval {
        let waits = Self.waits
        return waits[min(max(times, 1), waits.count) - 1]
    }

    /// When Cartouche tries PLACE again by itself; nil for a folder it did
    /// not find gone.
    public func nextTry(_ place: Place) -> Date? {
        gone[place].map { $0.last.addingTimeInterval(Self.wait(after: $0.times)) }
    }

    /// Whether Cartouche leaves PLACE alone at NOW, found gone a moment ago.
    public func waits(_ place: Place, at now: Date) -> Bool {
        nextTry(place).map { now < $0 } ?? false
    }

    /// Notes PLACE found gone at NOW: true the first time since it was
    /// last read, when Cartouche reports it.
    @discardableResult
    public mutating func noteGone(_ place: Place, at now: Date) -> Bool {
        var found = gone[place] ?? Gone(times: 0, last: now)
        found.times += 1
        found.last = now
        gone[place] = found
        return found.times == 1
    }

    /// PLACE read again: as if it had never gone.
    public mutating func noteRead(_ place: Place) {
        gone[place] = nil
    }

    /// The folder found gone that Cartouche has not asked the player about
    /// yet, the first of PLACES, the player's games folders in their order.
    public func toAsk(among places: [Place]) -> Place? {
        places.first { gone[$0].map { !$0.asked } ?? false }
    }

    /// Cartouche asked the player about PLACE: never again, until it reads
    /// again and goes again.
    public mutating func noteAsked(_ place: Place) {
        gone[place]?.asked = true
    }

    /// Keeps only the folders of PLACES: one the player stopped using goes.
    public mutating func keep(only places: [Place]) {
        gone = gone.filter { places.contains($0.key) }
    }
}
