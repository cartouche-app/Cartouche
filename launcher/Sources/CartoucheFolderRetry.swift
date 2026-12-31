//
//  CartoucheFolderRetry.swift
//  Cartouche
//
//  The games folders Cartouche found gone: a folder of Files iOS no longer
//  opens by the bookmark Cartouche kept (folderGone), as after Cartouche
//  was installed again, once its drive or its server is no longer there, or
//  after the player moved or deleted it, or a folder no longer on the
//  player's Google Drive (notThere). Cartouche read each of them again
//  each time it came back, and reported each time: 93 reports of 4 copies
//  of 0.23.0, one of them 55 to 66 a day (the project's audit of 19
//  December 2026, B2). Now Cartouche tries such a folder again by itself a
//  minute after it found it gone, ten minutes after the second time, then
//  an hour after each other; the player's own refresh tries at once. It
//  reports it the first time only, until the folder reads again.
//
//  It asks the player once about each folder, whether to choose it again
//  or stop using it (decision 266): at once about one it never read since
//  it was installed, which only the player can open again; the second time
//  in a row about one it read before, as its drive may be back in a moment;
//  never about one that came back by itself once, as on a drive the player
//  plugs in to play. The saves folder is kept the same way
//  (CartoucheSaveBackups). Kept between starts of Cartouche, so that a
//  Cartouche iOS closed and opened again does not start over.
//  Platform-independent: tested on its own by launcher/Package.swift.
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
    /// The folders read since Cartouche was installed.
    public private(set) var read: Set<Place> = []
    /// Those found gone that read again by themselves.
    public private(set) var back: Set<Place> = []

    public init() {}

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        gone = try values.decode([Place: Gone].self, forKey: .gone)
        // Neither in what an older Cartouche kept.
        read = try values.decodeIfPresent(Set<Place>.self, forKey: .read) ?? []
        back = try values.decodeIfPresent(Set<Place>.self, forKey: .back) ?? []
    }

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

    /// PLACE read: one found gone came back by itself.
    public mutating func noteRead(_ place: Place) {
        if gone.removeValue(forKey: place) != nil { back.insert(place) }
        read.insert(place)
    }

    /// Whether noteRead(PLACE) changes nothing: read already, and not found
    /// gone since.
    public func isRead(_ place: Place) -> Bool {
        gone[place] == nil && read.contains(place)
    }

    /// The folder found gone that Cartouche asks the player about, the
    /// first of PLACES, the player's games folders in their order: one it
    /// has not asked about yet, that never came back by itself, found gone
    /// twice in a row, or never read.
    public func toAsk(among places: [Place]) -> Place? {
        places.first { place in
            guard let found = gone[place], !found.asked, !back.contains(place) else { return false }
            return found.times > 1 || !read.contains(place)
        }
    }

    /// Cartouche asked the player about PLACE: never again.
    public mutating func noteAsked(_ place: Place) {
        gone[place]?.asked = true
    }

    /// Keeps only the folders of PLACES: one the player stopped using goes.
    public mutating func keep(only places: [Place]) {
        gone = gone.filter { places.contains($0.key) }
        read.formIntersection(places)
        back.formIntersection(places)
    }
}
