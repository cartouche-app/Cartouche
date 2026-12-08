//
//  MacCloudFilesTests.swift
//  BuilderKitTests
//
//  The saves folder as iCloud Drive keeps it on this Mac (MacCloudFiles.swift):
//  a file iCloud does not keep is there at once, and a folder lists or
//  throws. And iCloud Drive as the tests have it (CloudDrive), which the
//  tests of the saves (MacSavesTests) and of the bridge (BridgeSessionTests)
//  give the Mac in its place.
//

import Foundation
import XCTest
@testable import BuilderKit

/// iCloud Drive as the tests have it. A file kept in iCloud alone (evict)
/// holds nothing on this Mac until it is brought, as a read that did not
/// ask iCloud for one whose data is not here may get nothing of it; iCloud
/// brings none while REFUSES is set, as without a network; a folder it has
/// not listed on this Mac (unlist) does not list.
final class CloudDrive: MacCloudFiles, @unchecked Sendable {
    private let lock = NSLock()
    private var away: [String: Data] = [:]
    private var unlisted: Set<String> = []
    private var refusing = false
    private var broughtNames: [String] = []

    /// Whether iCloud brings nothing now.
    var refuses: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return refusing
        }
        set {
            lock.lock()
            refusing = newValue
            lock.unlock()
        }
    }

    /// The names of the files brought, in turn.
    var brought: [String] {
        lock.lock()
        defer { lock.unlock() }
        return broughtNames
    }

    /// Keeps the file at URL in iCloud alone: its data leaves this Mac.
    func evict(_ url: URL) throws {
        let data = try Data(contentsOf: url)
        lock.lock()
        away[Self.key(url)] = data
        lock.unlock()
        try Data().write(to: url)
    }

    /// Has FOLDER not list on this Mac, or list again.
    func unlist(_ folder: URL, _ unlisting: Bool = true) {
        lock.lock()
        if unlisting {
            unlisted.insert(Self.key(folder))
        } else {
            unlisted.remove(Self.key(folder))
        }
        lock.unlock()
    }

    func bring(_ url: URL) async throws {
        try bringNow(url)
    }

    func names(in folder: URL) throws -> [String] {
        lock.lock()
        let lists = !unlisted.contains(Self.key(folder))
        lock.unlock()
        guard lists else { throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: folder]) }
        return try FileManager.default.contentsOfDirectory(atPath: folder.path)
    }

    private func bringNow(_ url: URL) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let data = away[Self.key(url)] else { return }
        if refusing { throw CocoaError(.ubiquitousFileUnavailable, userInfo: [NSURLErrorKey: url]) }
        try data.write(to: url)
        away[Self.key(url)] = nil
        broughtNames.append(url.lastPathComponent)
    }

    private static func key(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }
}

final class MacCloudFilesTests: XCTestCase {
    func testAFileICloudDoesNotKeepIsThereAtOnceAndAFolderListsOrThrows() async throws {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appendingPathComponent("cloud-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: folder) }
        let copy = folder.appendingPathComponent("2026-12-08T06-27-28Z.zip")
        try Data("copy".utf8).write(to: copy)
        let cloud = MacICloudFiles(patience: 30, limit: 30)
        let start = Date()
        try await cloud.bring(copy)
        // One not there: the read that follows says so.
        try await cloud.bring(folder.appendingPathComponent("gone.zip"))
        XCTAssertLessThan(Date().timeIntervalSince(start), 10, "nothing waited for")
        XCTAssertEqual(try Data(contentsOf: copy), Data("copy".utf8))
        XCTAssertEqual(try cloud.names(in: folder), ["2026-12-08T06-27-28Z.zip"])
        XCTAssertThrowsError(try cloud.names(in: folder.appendingPathComponent("none", isDirectory: true)))
    }
}
