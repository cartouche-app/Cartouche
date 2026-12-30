//
//  InstallReading.swift
//  CartoucheStorageTests
//
//  A game's file opened as an install opens it (openForInstall,
//  CartoucheStorageMac.swift), and read piece by piece as one reads it, for
//  the tests that plug the iPhone in meanwhile (MacCableTests,
//  MacRelayTests): the bytes it must give, what the install is told of the
//  cable, and the attempts a lost connection took.
//

import Foundation
import XCTest
@testable import CartoucheStorage

final class InstallReading: @unchecked Sendable {
    /// What the install was told of a connection the game comes by: why it
    /// does not go through the cable, nil when it does, and whether the game
    /// just moved there.
    struct Way: Equatable {
        var missed: CartoucheCableMiss?
        var moved = false
    }

    private(set) var file: CartoucheResumingSource!
    /// What the game holds.
    private let bytes: Data
    private let lock = NSLock()
    private var told: [Way] = []
    private var attempts: [Int] = []

    private init(_ bytes: Data) {
        self.bytes = bytes
    }

    /// The game at PATH on SERVER, which holds BYTES, opened for an install.
    static func open(_ path: String, holding bytes: Data, on server: CartoucheStorageServer,
                     settings: CartoucheStorageSettings) async throws -> InstallReading {
        let reading = InstallReading(bytes)
        reading.file = try await CartoucheMacStorage.openForInstall(path, on: server, settings: settings) { [weak reading] missed, moved in
            reading?.locked { $0.told.append(Way(missed: missed, moved: moved)) }
        }
        XCTAssertEqual(reading.file.size, UInt64(bytes.count))
        reading.file.onRetry = { [weak reading] attempt, _ in reading?.locked { $0.attempts.append(attempt) } }
        return reading
    }

    private func locked<T>(_ body: (InstallReading) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(self)
    }

    /// What it was told, in order.
    var ways: [Way] { locked(\.told) }
    /// The attempts told before each pause, in order; none while nothing
    /// failed.
    var retries: [Int] { locked(\.attempts) }

    /// Reads COUNT bytes at OFFSET, which must be the game's.
    func read(_ offset: Int, _ count: Int, file: StaticString = #filePath, line: UInt = #line) async throws {
        let piece = try await self.file.read(at: UInt64(offset), count: count)
        XCTAssertTrue(piece == bytes.dropFirst(offset).prefix(count), "other bytes than the game's at \(offset)", file: file, line: line)
    }

    /// Reads COUNT bytes at OFFSET, over and over, until the game moved to
    /// the cable TIMES times: the loopback brings a whole game before a
    /// session through the cable opens.
    func readUntilItMoves(_ offset: Int, _ count: Int, times: Int = 1, within seconds: TimeInterval = 5,
                          file: StaticString = #filePath, line: UInt = #line) async throws {
        let end = Date().addingTimeInterval(seconds)
        while ways.filter(\.moved).count < times {
            if Date() > end { return XCTFail("the game did not move to the cable", file: file, line: line) }
            try await read(offset, count, file: file, line: line)
        }
    }
}
