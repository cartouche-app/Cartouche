//
//  CartoucheZipReadingTests.swift
//  CartoucheCoreTests
//
//  The archives the zip reader (Sources/CartoucheZip.swift) meets beside its
//  own: IPAs over 4 GB as the Finder packs them, the names other tools
//  write, those it refuses and why; and a disk that fills up on the way
//  (CartouchePatientFile). The rest is in CartoucheZipTests.
//

import Foundation
import XCTest
@testable import CartoucheCore

/// An archive as another tool writes it, each field as the test asks. Files
/// can be of any size: the bytes of a large one are not kept, and read as
/// zeros.
private final class ForeignArchive: CartoucheByteSource {
    private(set) var size: UInt64 = 0
    /// How many times it was read.
    private(set) var reads = 0
    /// Where each of its entries begins.
    private(set) var places: [UInt64] = []

    /// With Zip64, as Python's zipfile and nxnative's pack_ipa.py write what
    /// is over 4 GB; without, as the Mac's Archive Utility and ditto do, the
    /// low bits of each number alone.
    private let zip64: Bool
    private var parts: [(at: UInt64, bytes: Data)] = []
    private var directory = Data()

    init(zip64: Bool = false) {
        self.zip64 = zip64
    }

    /// Adds NAME: BYTES, or PACKED bytes of zeros, which unpack to SIZE.
    func add(_ name: String, _ bytes: Data = Data(), packed: UInt64? = nil, size unpacked: UInt64? = nil, crc: UInt32? = nil,
             method: UInt16 = 0, flags: UInt16 = 8, madeBy: UInt16 = 0x0315, mode: UInt32 = 0o100644) {
        let packed = packed ?? UInt64(bytes.count)
        let unpacked = unpacked ?? packed
        let crc = crc ?? CartoucheCRC32.of(bytes)
        let at = size
        places.append(at)

        var local = Data()
        local.add(0x0403_4B50, 4)
        local.add(20, 2)
        local.add(UInt64(flags), 2)
        local.add(UInt64(method), 2)
        local.add(0, 4)
        // Its sizes come after its bytes, as flag 3 says.
        local.add(0, 12)
        local.add(UInt64(name.utf8.count), 2)
        local.add(0, 2)
        local.append(Data(name.utf8))
        put(local)
        put(bytes)
        size += packed - UInt64(bytes.count)
        var descriptor = Data()
        descriptor.add(0x0807_4B50, 4)
        descriptor.add(UInt64(crc), 4)
        descriptor.add(packed, zip64 ? 8 : 4)
        descriptor.add(unpacked, zip64 ? 8 : 4)
        put(descriptor)

        // Zip64: what does not fit, in this order.
        var whole = Data()
        for number in [unpacked, packed, at] where zip64 && number >= 0xFFFF_FFFF { whole.add(number, 8) }
        directory.add(0x0201_4B50, 4)
        directory.add(UInt64(madeBy), 2)
        directory.add(20, 2)
        directory.add(UInt64(flags), 2)
        directory.add(UInt64(method), 2)
        directory.add(0, 4)
        directory.add(UInt64(crc), 4)
        directory.add(field(packed), 4)
        directory.add(field(unpacked), 4)
        directory.add(UInt64(name.utf8.count), 2)
        directory.add(whole.isEmpty ? 0 : UInt64(whole.count + 4), 2)
        directory.add(0, 6)
        directory.add(UInt64(mode) << 16, 4)
        directory.add(field(at), 4)
        directory.append(Data(name.utf8))
        if !whole.isEmpty {
            directory.add(0x0001, 2)
            directory.add(UInt64(whole.count), 2)
            directory.append(whole)
        }
    }

    /// The central directory and the end records.
    func finish() {
        let at = size
        put(directory)
        var end = Data()
        if zip64 {
            let end64 = size
            end.add(0x0606_4B50, 4)
            end.add(44, 8)
            end.add(0, 12)
            end.add(UInt64(places.count), 8)
            end.add(UInt64(places.count), 8)
            end.add(UInt64(directory.count), 8)
            end.add(at, 8)
            end.add(0x0706_4B50, 4)
            end.add(0, 4)
            end.add(end64, 8)
            end.add(1, 4)
        }
        end.add(0x0605_4B50, 4)
        end.add(0, 4)
        end.add(UInt64(places.count), 2)
        end.add(UInt64(places.count), 2)
        end.add(UInt64(directory.count), 4)
        end.add(field(at), 4)
        end.add(0, 2)
        put(end)
    }

    /// NUMBER on 32 bits: what says to read the Zip64 field, or its low bits.
    private func field(_ number: UInt64) -> UInt64 {
        zip64 ? min(number, 0xFFFF_FFFF) : number
    }

    private func put(_ bytes: Data) {
        let end = parts.last.map { $0.at + UInt64($0.bytes.count) }
        if end == size {
            parts[parts.count - 1].bytes.append(bytes)
        } else if !bytes.isEmpty {
            parts.append((size, bytes))
        }
        size += UInt64(bytes.count)
    }

    func read(at offset: UInt64, count: Int) async throws -> Data {
        reads += 1
        let end = min(offset + UInt64(count), size)
        guard offset < end else { return Data() }
        var read = Data(count: Int(end - offset))
        for part in parts where part.at < end && part.at + UInt64(part.bytes.count) > offset {
            let from = max(part.at, offset)
            let to = min(part.at + UInt64(part.bytes.count), end)
            read.replaceSubrange(Int(from - offset) ..< Int(to - offset),
                                 with: part.bytes.subdata(in: Int(from - part.at) ..< Int(to - part.at)))
        }
        return read
    }
}

private extension Data {
    /// The COUNT low bytes of VALUE, the lowest first, as a zip keeps them.
    mutating func add(_ value: UInt64, _ count: Int) {
        for index in 0 ..< count { append(index < 8 ? UInt8(truncatingIfNeeded: value >> UInt64(8 * index)) : 0) }
    }
}

final class CartoucheZipReadingTests: XCTestCase {
    private var folder: URL!
    private let plist = Data("<key>CFBundleIdentifier</key>".utf8)

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheZipReadingTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: IPAs over 4 GB

    /// The Finder's Compress, and ditto, write no Zip64: an IPA over 4 GB
    /// keeps the low 32 bits of each place and size, and Cartouche said of
    /// each that it was damaged, though the Finder opens it. Read as the one
    /// with Zip64 is, and with a few reads more at most: it may be on a NAS.
    func testAnIPAOver4GBReadsWithoutZip64AsWithIt() async throws {
        let small = (packed: UInt64(plist.count), size: UInt64(plist.count))
        let archives: [(files: [(packed: UInt64, size: UInt64)], hidden: Int)] = [
            // Under 4 GB, nothing is cut.
            ([small, (3_900_000_000, 3_900_000_000), small], 0),
            // Over it, by files that each keep their size: no more reads.
            ([(3_000_000_000, 4_000_000_000), (3_000_000_000, 3_000_000_000), small], 0),
            // A file over 4 GB hides that much, twice for one over 8 GB.
            ([small, (5_000_000_000, 6_000_000_000), small, small], 1),
            ([small, small, (4_294_967_296, 4_294_967_296)], 1),
            ([(10_000_000_000, 11_000_000_000), small, (5_000_000_000, 5_000_000_000), small], 3),
        ]
        for (files, hidden) in archives {
            for zip64 in [false, true] {
                let archive = ForeignArchive(zip64: zip64)
                for (index, file) in files.enumerated() {
                    archive.add("Payload/Game.app/\(index)", file == small ? plist : Data(), packed: file.packed, size: file.size)
                }
                archive.finish()
                let entries = try await CartoucheZip.entries(of: archive)
                XCTAssertLessThanOrEqual(archive.reads, zip64 ? 3 : 2 + 3 * hidden, "\(files)")
                XCTAssertEqual(entries.map(\.localHeaderOffset), archive.places, "\(files)")
                XCTAssertEqual(entries.map(\.compressedSize), files.map(\.packed), "\(files)")
                XCTAssertEqual(entries.map(\.size), files.map(\.size), "\(files)")
                for (entry, file) in zip(entries, files) where file == small {
                    let read = try await CartoucheZip.data(of: entry, in: archive)
                    XCTAssertEqual(read, plist, "\(files)")
                }
            }
        }
    }

    /// Without Zip64, the low 16 bits of the number of its files alone.
    func testMoreThan65535FilesAreAllReadWithoutZip64() async throws {
        let archive = ForeignArchive()
        for index in 0 ..< 70_000 { archive.add("Payload/Game.app/romfs/\(index)") }
        archive.finish()
        let entries = try await CartoucheZip.entries(of: archive)
        XCTAssertEqual(entries.count, 70_000)
        XCTAssertEqual(entries.last?.name, "Payload/Game.app/romfs/69999")
    }

    /// The tool the Finder's Compress is, on a Mac.
    func testCartoucheReadsWhatDittoWrites() async throws {
        let app = folder.appendingPathComponent("Payload/Pokémon.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try plist.write(to: app.appendingPathComponent("Info.plist"))
        let game = Data(repeating: 7, count: 3_000_000)
        try game.write(to: app.appendingPathComponent("Game"))
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: 0o755)], ofItemAtPath: app.appendingPathComponent("Game").path)
        try FileManager.default.createSymbolicLink(atPath: app.appendingPathComponent("Current").path, withDestinationPath: "Game")
        let ipa = folder.appendingPathComponent("Game.ipa")
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", "--keepParent", folder.appendingPathComponent("Payload").path, ipa.path]
        do { try ditto.run() } catch { throw XCTSkip("no ditto: \(error)") }
        ditto.waitUntilExit()
        XCTAssertEqual(ditto.terminationStatus, 0)

        let source = try CartoucheFileSource(ipa)
        let entries = try await CartoucheZip.entries(of: source)
        let out = folder.appendingPathComponent("out")
        try await CartoucheZip.extract(source, entries: entries, into: out)
        let unpacked = out.appendingPathComponent("Payload/Pokémon.app")
        XCTAssertEqual(try Data(contentsOf: unpacked.appendingPathComponent("Info.plist")), plist)
        XCTAssertEqual(try Data(contentsOf: unpacked.appendingPathComponent("Game")), game)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: unpacked.appendingPathComponent("Game").path))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: unpacked.appendingPathComponent("Current").path), "Game")
    }

    // MARK: What other tools write

    func testTheNamesOtherToolsWriteAreReadAsPaths() async throws {
        let archive = ForeignArchive()
        archive.add("./", mode: 0o040755)
        archive.add("./Payload/Game.app/1")
        archive.add("/Payload/Game.app/2")
        // PowerShell's, on Windows.
        archive.add("Payload\\Game.app\\3", madeBy: 20)
        // A character of a name as another, on a Mac: no folder.
        archive.add("a\\b")
        archive.finish()
        let entries = try await CartoucheZip.entries(of: archive)
        XCTAssertEqual(entries.map(\.name), ["Payload/Game.app/1", "Payload/Game.app/2", "Payload/Game.app/3", "a\\b"])
    }

    /// Some tools deflate a link's target as they do a file.
    func testADeflatedLinkLeadsWhereItSays() async throws {
        let target = Data("Game".utf8)
        let archive = ForeignArchive()
        // Deflated, in one block kept as it is.
        archive.add("Payload/Game.app/Current", Data([0x01, 0x04, 0x00, 0xFB, 0xFF]) + target, size: UInt64(target.count),
                    crc: CartoucheCRC32.of(target), method: 8, mode: 0o120777)
        archive.finish()
        let entries = try await CartoucheZip.entries(of: archive)
        try await CartoucheZip.extract(archive, entries: entries, into: folder)
        let link = folder.appendingPathComponent("Payload/Game.app/Current").path
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link), "Game")
    }

    func testAnArchiveThatCannotBeReadSaysWhy() async throws {
        let archive = ForeignArchive()
        archive.add("Payload/Game.app/Info.plist", plist)
        archive.finish()
        let encrypted = ForeignArchive()
        encrypted.add("Payload/Game.app/Info.plist", plist, flags: 9)
        encrypted.finish()
        // Compressed by bzip2, which The Unarchiver opens.
        let bzip2 = ForeignArchive()
        bzip2.add("Payload/Game.app/Info.plist", plist, method: 12)
        bzip2.finish()
        let half = try await archive.read(at: 0, count: Int(archive.size) / 2)
        let sources: [(source: CartoucheByteSource, kind: CartoucheZipError.Kind)] = [
            (MemorySource(Data()), .notAnArchive),
            (MemorySource(Data(repeating: 7, count: 5_000)), .notAnArchive),
            (encrypted, .notRead),
            (bzip2, .notRead),
            // A copy that stopped on the way.
            (MemorySource(half), .damaged),
        ]
        for (index, (source, kind)) in sources.enumerated() {
            do {
                _ = try await CartoucheZip.entries(of: source)
                XCTFail("archive \(index) was read")
            } catch let error as CartoucheZipError {
                XCTAssertEqual(error.kind, kind, "archive \(index): \(error.message)")
            }
        }
    }

    /// The room an install asks for is counted from sizes the archive
    /// claims: the sum of any of them is a number, the largest at most.
    func testTheSizesAnArchiveClaimsAddUp() {
        let entry = { (size: UInt64) in
            CartoucheZipEntry(name: "a", method: 8, crc: 0, compressedSize: 1, size: size, localHeaderOffset: 0, mode: nil)
        }
        XCTAssertEqual(CartoucheZip.unpackedSize(of: [entry(3), entry(4)]), 7)
        XCTAssertEqual(CartoucheZip.unpackedSize(of: [entry(.max - 1), entry(4), entry(5)]), .max)
    }

    // MARK: A disk that fills up

    func testAFullDiskIsGivenAMomentToHaveRoom() throws {
        let full = CocoaError(.fileWriteOutOfSpace)
        var tries = 0
        // iOS frees some on the way.
        try CartouchePatientFile.whenThereIsRoom(60) {
            tries += 1
            if tries < 3 { throw full }
        }
        XCTAssertEqual(tries, 3)
        // It frees none in time, or is given none: its own error.
        for (patience, least) in [(0.4, 2), (0, 1)] {
            tries = 0
            XCTAssertThrowsError(try CartouchePatientFile.whenThereIsRoom(patience) {
                tries += 1
                throw full
            }) { XCTAssertTrue(CartouchePatientFile.isDiskFull($0)) }
            XCTAssertGreaterThanOrEqual(tries, least)
        }
        // Another error is no matter of room.
        tries = 0
        XCTAssertThrowsError(try CartouchePatientFile.whenThereIsRoom(60) {
            tries += 1
            throw CocoaError(.fileWriteNoPermission)
        })
        XCTAssertEqual(tries, 1)
    }

    func testAnInstallStoppedOnAFullDiskEnds() async {
        let started = Date()
        let install = Task {
            try CartouchePatientFile.whenThereIsRoom(60) { throw CocoaError(.fileWriteOutOfSpace) }
        }
        install.cancel()
        let result = await install.result
        XCTAssertThrowsError(try result.get())
        XCTAssertLessThan(Date().timeIntervalSince(started), 30)
    }

    func testAFullDiskIsKnownFromTheErrorUnderAnother() {
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        for error in [CocoaError(.fileWriteOutOfSpace) as NSError, posix,
                      NSError(domain: NSCocoaErrorDomain, code: 512, userInfo: [NSUnderlyingErrorKey: posix])] {
            XCTAssertTrue(CartouchePatientFile.isDiskFull(error), "\(error)")
        }
        for error in [CocoaError(.fileWriteNoPermission) as NSError, NSError(domain: NSPOSIXErrorDomain, code: Int(EIO)),
                      NSError(domain: "Other", code: 640)] {
            XCTAssertFalse(CartouchePatientFile.isDiskFull(error), "\(error)")
        }
    }
}
