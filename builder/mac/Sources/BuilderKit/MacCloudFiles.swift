//
//  MacCloudFiles.swift
//  Cartouche Builder
//
//  The saves folder as iCloud Drive keeps it on this Mac. A copy another
//  Mac or an iPhone wrote to a folder of iCloud Drive is listed here by its
//  name, but its data may still be in iCloud alone: macOS keeps only what
//  room allows when Optimise Mac Storage is on, and the copy has to come
//  before it is read. Cartouche asks iCloud for it and waits, rather than
//  leave the read to bring it, which can fail: the sync before a game then
//  failed, the game started with the saves of the Mac, and these, written
//  last, went over the newer copy after it (a player on Reddit, 8 December
//  2026, with two Macs, an iPhone and an iPad on one folder of iCloud
//  Drive, which kept its saves once the folder was kept downloaded).
//
//  - A file iCloud Drive does not keep (this Mac's own, a share's) is
//    there at once, and so is one whose newest version is here.
//  - One whose data is not here comes before it is read: iCloud gets
//    patience seconds to start bringing it, and limit seconds in all while
//    it does; one it cannot bring stops the read, and the sync with it, as
//    a copy that does not read does.
//  - One that is here in an older version is asked for again, and the
//    version here is read meanwhile: a copy's data never changes, its name
//    being its date.
//  - A folder lists or throws: one there that does not list is never taken
//    for a folder with no copy in it (MacSavesFolder.copyNames).
//
//  Platform-independent: Foundation only; iCloud Drive's state is read on
//  Apple's systems alone.
//

import Foundation

/// The files of a saves folder as iCloud Drive keeps them on this Mac.
public protocol MacCloudFiles: Sendable {
    /// Brings the file at URL to this Mac before it is read, when iCloud
    /// Drive keeps it elsewhere; at once otherwise. Throws when iCloud
    /// cannot bring it.
    func bring(_ url: URL) async throws
    /// The names in FOLDER; throws when it does not list, rather than say
    /// that it holds nothing.
    func names(in folder: URL) throws -> [String]
}

/// iCloud Drive on this Mac.
public struct MacICloudFiles: MacCloudFiles {
    /// How long iCloud may leave a file it keeps elsewhere without bringing
    /// it: then it is taken not to.
    public let patience: TimeInterval
    /// How long it may take to bring one in all, as it does.
    public let limit: TimeInterval

    public init(patience: TimeInterval = 30, limit: TimeInterval = 300) {
        self.patience = patience
        self.limit = limit
    }

    public func bring(_ url: URL) async throws {
        #if canImport(Darwin)
        let start = Date()
        // The last time iCloud was seen bringing it.
        var seen = start
        var asked = false
        while true {
            var item = url
            item.removeAllCachedResourceValues()
            // A file not there: the read that follows says so.
            guard let values = try? item.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey,
                                                                .ubiquitousItemIsDownloadingKey, .ubiquitousItemDownloadingErrorKey]),
                  values.isUbiquitousItem == true, let status = values.ubiquitousItemDownloadingStatus, status != .current else { return }
            if !asked {
                // Its newest version, even when an older one is here.
                try FileManager.default.startDownloadingUbiquitousItem(at: url)
                asked = true
            }
            if status == .downloaded { return }
            let now = Date()
            if values.ubiquitousItemIsDownloading == true { seen = now }
            // An error iCloud tells may be an earlier try's: it counts once
            // the time is up.
            guard now.timeIntervalSince(seen) < patience, now.timeIntervalSince(start) < limit else {
                if let error = values.ubiquitousItemDownloadingError { throw error }
                throw CocoaError(.ubiquitousFileUnavailable, userInfo: [NSURLErrorKey: url])
            }
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        #endif
    }

    public func names(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
    }
}
