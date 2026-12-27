//
//  UnpackTests.swift
//  CartoucheHarnessTests
//
//  How Cartouche unpacks an IPA (CartoucheZip), one picked in Files or
//  opened from another app, as one read where it sits, in the player's
//  games folder. It must give the folder the IPA holds, file for file,
//  byte for byte, with the files' permissions and links, whether the IPA
//  is in Zip64, as nxnative's large ones are, or not, its files deflated
//  or stored; and it must say so when it could not, or when a file of the
//  IPA would leave the folder.
//

import XCTest
@testable import CartoucheHarness

final class UnpackTests: HarnessCase {
    /// What a folder holds at a path.
    private enum Item: Equatable, CustomStringConvertible {
        case folder(mode: Int)
        case file(Data, mode: Int)
        case link(String)

        var description: String {
            switch self {
            case .folder(let mode):
                return "a folder, mode " + String(mode, radix: 8)
            case .file(let data, let mode):
                return "\(data.count) bytes of CRC-32 " + String(HarnessCRC32.checksum(data), radix: 16)
                    + ", mode " + String(mode, radix: 8)
            case .link(let target):
                return "a link to " + target
            }
        }
    }

    /// An IPA to unpack: the entries it holds, and how it is written.
    private struct Variant {
        let label: String
        let entries: [HarnessZip.Entry]
        let zip64: Bool
    }

    /// GAME's IPA in Zip64 or not, its files deflated, as zip does, or all
    /// stored, as nxnative's pack_ipa.py stores a large romfs.img.
    private func variants(of game: HarnessGame) -> [Variant] {
        let stored = game.files.map { entry -> HarnessZip.Entry in
            var entry = entry
            entry.method = .store
            return entry
        }
        return [
            Variant(label: "Zip64, deflated", entries: game.files, zip64: true),
            Variant(label: "deflated", entries: game.files, zip64: false),
            Variant(label: "Zip64, stored", entries: stored, zip64: true),
            Variant(label: "stored", entries: stored, zip64: false),
        ]
    }

    /// A new empty folder of the test's.
    private func newFolder(_ name: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("HarnessUnpack", isDirectory: true)
            .appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Unpacks the IPA at IPA into FOLDER, as an install does: its progress.
    @discardableResult
    private func unpack(_ ipa: URL, into folder: URL) async throws -> Progress {
        let progress = Progress.discreteProgress(totalUnitCount: 0)
        let source = try CartoucheFileSource(ipa)
        let entries = try await CartoucheZip.entries(of: source)
        try await CartoucheZip.extract(source, entries: entries, into: folder, progress: progress)
        return progress
    }

    /// What is wrong with the IPA at IPA, which must not unpack: LABEL says
    /// which it is.
    private func refusal(of ipa: URL, _ label: String, into folder: URL,
                         file: StaticString = #filePath, line: UInt = #line) async throws -> CartoucheZipError {
        do {
            try await unpack(ipa, into: folder)
        } catch let error as CartoucheZipError {
            return error
        }
        XCTFail("\(label) unpacks", file: file, line: line)
        throw CartoucheZipError("it unpacked")
    }

    /// What the folder at FOLDER holds, by path, a folder's ending with "/".
    private func contents(of folder: URL) throws -> [String: Item] {
        let fileManager = FileManager.default
        var found: [String: Item] = [:]
        guard let walker = fileManager.enumerator(atPath: folder.path) else { return found }
        while let relative = walker.nextObject() as? String {
            let path = folder.appendingPathComponent(relative).path
            let attributes = try fileManager.attributesOfItem(atPath: path)
            let mode = (attributes[.posixPermissions] as? NSNumber)?.intValue ?? -1
            switch attributes[.type] as? FileAttributeType {
            case .typeDirectory?:
                found[relative + "/"] = .folder(mode: mode)
            case .typeSymbolicLink?:
                found[relative] = .link(try fileManager.destinationOfSymbolicLink(atPath: path))
            default:
                found[relative] = .file(try Data(contentsOf: URL(fileURLWithPath: path)), mode: mode)
            }
        }
        return found
    }

    /// What unpacking ENTRIES gives.
    private func expected(_ entries: [HarnessZip.Entry]) -> [String: Item] {
        var items: [String: Item] = [:]
        for entry in entries {
            switch entry.kind {
            case .folder: items[entry.name] = .folder(mode: Int(entry.mode))
            case .file: items[entry.name] = .file(entry.data, mode: Int(entry.mode))
            case .link: items[entry.name] = .link(String(decoding: entry.data, as: UTF8.self))
            }
        }
        return items
    }

    /// Fails unless FOLDER holds ENTRIES and nothing else.
    private func assertHolds(_ folder: URL, _ entries: [HarnessZip.Entry], _ label: String,
                             file: StaticString = #filePath, line: UInt = #line) throws {
        let found = try contents(of: folder)
        let wanted = expected(entries)
        XCTAssertEqual(found.keys.sorted(), wanted.keys.sorted(), "\(label): what the IPA holds, and nothing else",
                       file: file, line: line)
        for (path, item) in wanted.sorted(by: { $0.key < $1.key }) where found[path] != nil && found[path] != item {
            XCTFail("\(label): \(path) is \(found[path]!), not \(item)", file: file, line: line)
        }
    }

    // MARK: What it unpacks

    func testAGameUnpacksAsItWasPacked() async throws {
        let game = HarnessGame.plain()
        for variant in variants(of: game) {
            let ipa = try HarnessIPA.write(variant.entries, named: "\(variant.label).ipa", zip64: variant.zip64)
            let entries = try await CartoucheZip.entries(of: try CartoucheFileSource(ipa))
            XCTAssertEqual(entries.map(\.name), variant.entries.map(\.name), "\(variant.label): the central directory, in order")

            let folder = try newFolder(variant.label)
            let progress = try await unpack(ipa, into: folder)
            try assertHolds(folder, variant.entries, variant.label)

            // The console's progress: every byte of the game, all written.
            let size = Int64(variant.entries.reduce(0) { $0 + $1.data.count })
            XCTAssertEqual(progress.totalUnitCount, size, "\(variant.label): the bytes to write")
            XCTAssertEqual(progress.completedUnitCount, size, "\(variant.label): the bytes written")
        }
    }

    func testLinksInAnIPAStayLinks() async throws {
        // A framework as Xcode lays one out for the Mac, which an app's
        // IPA may carry: links to the version it holds.
        let app = "Payload/Engine.app/"
        let framework = app + "Frameworks/Engine.framework/"
        let entries: [HarnessZip.Entry] = [
            .folder("Payload/"), .folder(app),
            .file(app + "Info.plist", HarnessIPA.plist(["CFBundleIdentifier": "com.example.harness.engine",
                                                        "CFBundleExecutable": "Engine"])),
            .file(app + "Engine", HarnessMachOFile.executable(sdk: 0x001A_0000), mode: 0o755),
            .folder(app + "Frameworks/"), .folder(framework),
            .folder(framework + "Versions/"), .folder(framework + "Versions/A/"),
            .file(framework + "Versions/A/Engine", HarnessMachOFile.library(), mode: 0o755),
            .link(framework + "Versions/Current", to: "A"),
            .link(framework + "Engine", to: "Versions/Current/Engine"),
        ]
        for zip64 in [true, false] {
            let label = zip64 ? "Zip64" : "zip"
            let ipa = try HarnessIPA.write(entries, named: "Engine \(label).ipa", zip64: zip64)
            let folder = try newFolder("links, " + label)
            try await unpack(ipa, into: folder)
            try assertHolds(folder, entries, label)
            XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(framework + "Engine")),
                           HarnessMachOFile.library(), "the link leads to the library")
        }
    }

    // MARK: What it refuses

    func testBytesThatAreNoArchiveAreRefused() async throws {
        let folder = try newFolder("not a zip")
        let refused = try await refusal(of: try HarnessIPA.notAZip(), "a file that is no archive", into: folder)
        XCTAssertEqual(refused.kind, .notAnArchive, refused.message)
        XCTAssertTrue(listing(of: folder).isEmpty)
    }

    func testAnIPACutShortIsDamaged() async throws {
        let ipa = try HarnessIPA.game(.plain())
        // In the executable, in romfs.img, in MoltenVK: a damaged archive,
        // not a file that is no archive.
        for fraction in [0.1, 0.5, 0.9] {
            let cut = try HarnessIPA.cut(ipa, keeping: fraction, named: "Cut at \(fraction).ipa")
            let label = "an IPA cut at \(Int(fraction * 100)) % of it"
            let refused = try await refusal(of: cut, label, into: try newFolder("cut at \(fraction)"))
            XCTAssertEqual(refused.kind, .damaged, "\(label): \(refused.message)")
        }
    }

    func testAnIPAWhoseFileChangedIsDamaged() async throws {
        let game = HarnessGame.plain()
        // A deflated file that changed may inflate to other bytes.
        for method in [HarnessZip.Method.store, .deflate] {
            let label = method == .store ? "stored" : "deflated"
            let damaged = try HarnessIPA.damaged(game, in: "romfs.img", named: "Damaged \(label).ipa", method: method)
            let refused = try await refusal(of: damaged, "an IPA whose \(label) romfs.img changed", into: try newFolder("damaged \(label)"))
            XCTAssertEqual(refused.kind, .damaged, refused.message)
            XCTAssertTrue(refused.message.contains("romfs.img is damaged"), refused.message)
        }
    }

    func testNoFileLandsOutsideTheFolder() async throws {
        // IPAs come from anywhere: a path that goes up, or a link of the
        // archive among its folders, would write over any file of
        // Cartouche's, another game's saves among them.
        let app = "Payload/Engine.app/"
        let evil = Data("evil".utf8)
        let archives: [(label: String, entries: [HarnessZip.Entry])] = [
            ("up", [.file("../evil.txt", evil)]),
            ("up from inside", [.file(app + "../../../evil.txt", evil)]),
            ("behind a link that leads out", [.link("Payload/out", to: "../.."), .file("Payload/out/evil.txt", evil)]),
            // The first is the folder itself: up from it is outside, though
            // each of the two seems to stay.
            ("behind two links", [.link("a", to: "."), .link("b", to: "a/.."), .file("b/evil.txt", evil)]),
            ("behind a link that stays", [.link("Payload/in", to: "Engine.app"), .file("Payload/in/evil.txt", evil)]),
            ("a link that leads out", [.link(app + "out", to: "../../../evil.txt")]),
            ("a link from the root", [.link(app + "out", to: "/evil.txt")]),
        ]
        let good: [HarnessZip.Entry] = [
            .folder("Payload/"), .folder(app),
            .file(app + "Info.plist", HarnessIPA.plist(["CFBundleIdentifier": "com.example.harness.engine",
                                                        "CFBundleExecutable": "Engine"])),
        ]
        for (label, entries) in archives {
            let ipa = try HarnessIPA.write(good + entries, named: "Leaves, \(label).ipa", zip64: false)
            // In a folder with nothing but the one it unpacks in.
            let folder = try newFolder("leaves, \(label)/unpacked")
            let refused = try await refusal(of: ipa, label, into: folder)
            XCTAssertEqual(refused.kind, .damaged, "\(label): \(refused.message)")
            XCTAssertEqual(try contents(of: folder.deletingLastPathComponent()).keys.filter { !$0.hasPrefix("unpacked/") }, [],
                           "\(label): nothing outside")
        }
    }

    // MARK: An install that stops

    func testAnUnpackingStopsWithItsInstall() async throws {
        let ipa = try HarnessIPA.game(.plain())
        let folder = try newFolder("cancelled")
        let source = try CartoucheFileSource(ipa)
        let entries = try await CartoucheZip.entries(of: source)
        let unpacking = Task {
            // Stopped before it starts, as an install the player stops at
            // its start.
            withUnsafeCurrentTask { $0?.cancel() }
            try await CartoucheZip.extract(source, entries: entries, into: folder)
        }
        do {
            try await unpacking.value
            XCTFail("a stopped install unpacks")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
        XCTAssertTrue(listing(of: folder).isEmpty, "nothing unpacked")
    }
}
