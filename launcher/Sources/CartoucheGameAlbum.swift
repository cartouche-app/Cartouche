//
//  CartoucheGameAlbum.swift
//  Cartouche
//
//  The pictures a game saved to its album. A game that saves a picture to
//  the console's album, as a photo mode's Save does, hands it to
//  nn::album::SaveScreenshot, which nxnative answers by writing it as a PNG
//  in the game's album folder (dm/host/hle_album.c, since 23 November
//  2026): Documents/album of the game's data folder on the iPhone
//  (dm/ios/Sources/main.m), ~/Pictures/nxnative/<title ID> on the Mac
//  (dm/mac/launcher.c), made at the first picture. Each is named after the
//  moment it was saved, in the device's time zone, and the game's title ID:
//  20261128_214502_0100F2C0115B6000.png, then _01, _02 for others saved in
//  the same second. nxnative writes a picture in a hidden file first
//  (.album-XXXXXX.tmp) and gives it its name once whole, so a picture
//  listed here is always whole.
//
//  The game's sheet shows the newest (CartoucheAlbumView.swift), and its
//  page all of them, to save in Photos, share or delete. Platform-
//  independent: tested on its own by launcher/Package.swift; the console on
//  the Mac shows the same page.
//

import Foundation

/// A picture of a game's album.
public struct CartoucheAlbumPicture: Hashable, Identifiable, Sendable {
    public var url: URL
    /// When the game saved it: from its name, else the file's date.
    public var taken: Date
    public var size: UInt64

    public var id: String { url.lastPathComponent }

    public init(url: URL, taken: Date, size: UInt64) {
        self.url = url
        self.taken = taken
        self.size = size
    }
}

public enum CartoucheGameAlbum {
    /// The album's folder in the Documents of the game's data folder, on
    /// the iPhone.
    public static let folderName = "album"
    /// Where nxnative's apps for the Mac save each game's album, by its
    /// title ID, in the player's Pictures.
    public static let macFolder = "Pictures/nxnative"
    /// What a picture may be: nxnative writes PNG; a picture the player put
    /// there by hand shows too.
    static let extensions: Set<String> = ["png", "jpg", "jpeg", "heic"]

    /// The moment a picture's name says it was saved, in TIMEZONE, the
    /// device's, as nxnative names it: nil for a name it did not give.
    public static func taken(name: String, timeZone: TimeZone = .current) -> Date? {
        let parts = name.split(separator: "_", omittingEmptySubsequences: false)
        guard parts.count >= 2, parts[0].count == 8, parts[1].count >= 6 else { return nil }
        let day = parts[0], time = parts[1].prefix(6)
        guard day.allSatisfy({ $0.isASCII && $0.isNumber }), time.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        func number(_ text: Substring, _ from: Int, _ length: Int) -> Int {
            let start = text.index(text.startIndex, offsetBy: from)
            return Int(text[start..<text.index(start, offsetBy: length)]) ?? -1
        }
        var components = DateComponents()
        components.year = number(day, 0, 4)
        components.month = number(day, 4, 2)
        components.day = number(day, 6, 2)
        components.hour = number(time, 0, 2)
        components.minute = number(time, 2, 2)
        components.second = number(time, 4, 2)
        guard let month = components.month, (1...12).contains(month), let date = components.day, (1...31).contains(date),
              let hour = components.hour, (0...23).contains(hour), let minute = components.minute, (0...59).contains(minute),
              let second = components.second, (0...60).contains(second) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let found = calendar.date(from: components),
              calendar.component(.day, from: found) == date else { return nil }
        return found
    }

    /// The pictures in FOLDER, the newest first: the files nxnative named,
    /// and a picture put there by hand; never the hidden file nxnative is
    /// writing, a folder or a link. None when the folder does not exist:
    /// the game saved no picture yet.
    public static func pictures(in folder: URL, timeZone: TimeZone = .current,
                                fileManager: FileManager = .default) -> [CartoucheAlbumPicture] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        guard let urls = try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                              options: [.skipsHiddenFiles]) else { return [] }
        var pictures: [CartoucheAlbumPicture] = []
        for url in urls {
            let name = url.lastPathComponent
            guard !name.hasPrefix("."), extensions.contains(url.pathExtension.lowercased()),
                  let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true, values.isSymbolicLink != true else { continue }
            let taken = Self.taken(name: name, timeZone: timeZone) ?? values.contentModificationDate ?? .distantPast
            pictures.append(CartoucheAlbumPicture(url: url, taken: taken, size: UInt64(max(0, values.fileSize ?? 0))))
        }
        return ordered(pictures)
    }

    /// The newest first; of two saved in the same second, the one nxnative
    /// named last, _01 after none.
    static func ordered(_ pictures: [CartoucheAlbumPicture]) -> [CartoucheAlbumPicture] {
        pictures.sorted { a, b in
            a.taken != b.taken ? a.taken > b.taken
                : a.id.compare(b.id, options: [.numeric, .caseInsensitive]) == .orderedDescending
        }
    }

    /// The pictures' size, all together.
    public static func size(of pictures: [CartoucheAlbumPicture]) -> UInt64 {
        pictures.reduce(0) { $0 + $1.size }
    }

    /// Deletes PICTURE from FOLDER, the album it was read from: nothing
    /// outside it, whatever the picture says. On the Mac, it goes to the
    /// Trash, as a picture of the player's Pictures folder deleted in the
    /// Finder would.
    public static func delete(_ picture: CartoucheAlbumPicture, in folder: URL,
                              fileManager: FileManager = .default) throws {
        let url = picture.url.standardizedFileURL
        guard url.deletingLastPathComponent().path == folder.standardizedFileURL.path else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        #if os(macOS)
        try fileManager.trashItem(at: url, resultingItemURL: nil)
        #else
        try fileManager.removeItem(at: url)
        #endif
    }

    /// The pictures of the session a log tells of: how many the game saved
    /// to its album, and how many it asked for that nxnative did not save,
    /// from the line it writes for each (hle_album.c): "[dm]
    /// album::SaveScreenshot 1920x1080 (orient=0) -> …", or "[dm] [RED]
    /// album::SaveScreenshot …" when it could not; a build from before its
    /// album, "album::SaveScreenshot (no album)"; and a picture of the
    /// screen itself, which it does not take, "album::SaveCurrentScreenshot
    /// (not implemented)". Never a path.
    struct LogCount: Equatable {
        var saved = 0
        var failed = 0

        mutating func read(_ line: Substring) {
            guard let found = line.range(of: "album::SaveScreenshot") ?? line.range(of: "album::SaveCurrentScreenshot") else { return }
            let after = line[found.upperBound...]
            if line[..<found.lowerBound].hasSuffix("[RED] ") || after.hasPrefix(" (no album)")
                || after.hasPrefix(" (not implemented)") {
                failed += 1
            } else if after.contains(" -> ") {
                saved += 1
            }
        }
    }
}
