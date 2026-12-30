//
//  CartoucheFolderReading.swift
//  Cartouche
//
//  What one reading of a games folder says of the games it did not find
//  (CartoucheStoredGames). Cartouche lists the folder and those one level
//  down: a game that was in one it listed is gone, one that was in a folder
//  that did not list this time is not known. The library keeps that one as
//  Cartouche last found it: a NAS that stops answering halfway, a
//  connection iOS cut as it suspended Cartouche or a Mac without the drive
//  its games are on took every game not installed out of the library, until
//  the next reading. One that is gone leaves the list Cartouche opens on
//  too, which kept each game it ever found there. Platform-independent:
//  tested on its own by launcher/Package.swift.
//

import Foundation

public struct CartoucheFolderReading {
    /// The games folder and each folder in it, by the parts of its path on
    /// its server.
    private let top: [Substring]
    private var missed: Set<[Substring]> = []
    /// Whether the games folder listed nothing at all. That may be a list
    /// that has not come yet, as iOS gives one of a folder of Files at
    /// times: it makes nothing gone.
    public var isEmpty = false

    /// A reading of the games folder at PATH, once it listed.
    public init(of path: String) {
        top = path.split(separator: "/")
    }

    /// Notes that FOLDER, one level down, did not list.
    public mutating func noteMissed(_ folder: String) {
        missed.insert(folder.split(separator: "/"))
    }

    /// Whether every folder listed.
    public var isWhole: Bool { missed.isEmpty }

    /// Whether the file at PATH, in the last list, was in a folder that did
    /// not list: it stays in the library.
    public func keeps(_ path: String) -> Bool {
        missed.contains(Array(path.split(separator: "/").dropLast()))
    }

    /// Whether the file at PATH, which this reading did not find, is gone:
    /// it was in a folder that listed, or in one that is gone itself. One
    /// further down is another games folder's.
    public func isGone(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        let depth = parts.count - top.count
        return !isEmpty && parts.starts(with: top) && (depth == 1 || depth == 2) && !keeps(path)
    }
}
