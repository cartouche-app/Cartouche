//
//  CartouchePipelineArchiveTests.swift
//  CartoucheCoreTests
//
//  What an install takes of an IPA made for several iPhones (decision 278):
//  the pipeline archive of this iPhone's GPU, whole or in parts, and the
//  lists beside it, never that of another GPU, which it does not read.
//

import Foundation
import XCTest
@testable import CartoucheCore

final class CartouchePipelineArchiveTests: XCTestCase {
    /// What an install takes of the app's pso/, where an IPA has NAMES, on
    /// an iPhone whose GPU is GPU; the rest of the IPA comes whole, in its
    /// order.
    private func taken(_ names: [String], on gpu: String?, file: StaticString = #filePath, line: UInt = #line) -> [String] {
        let folder = "Payload/ExampleQuest.app/pso/"
        let before: [String] = ["Payload/", "Payload/ExampleQuest.app/", "Payload/ExampleQuest.app/Info.plist", folder]
        let after: [String] = ["Payload/ExampleQuest.app/romfs.img"]
        let inFolder: [String] = names.map { folder + $0 }
        let all: [String] = before + inFolder + after
        let entries: [CartoucheZipEntry] = all.map {
            CartoucheZipEntry(name: $0, method: 8, crc: 0, compressedSize: 1, size: 1, localHeaderOffset: 0, mode: nil)
        }
        let found: [String] = CartouchePipelineArchive.entries(entries, for: gpu).map(\.name)
        XCTAssertEqual(Array(found.prefix(before.count)), before, file: file, line: line)
        XCTAssertEqual(Array(found.suffix(after.count)), after, file: file, line: line)
        return found.dropFirst(before.count).dropLast(after.count).map { String($0.dropFirst(folder.count)) }
    }

    /// An IPA for the iPhone 17 and the iPhone 18, as Cartouche Builder
    /// asks nxnative for when it knows no iPhone of the player's.
    private let twoGPUs = ["applegpu_g18p.keys", "applegpu_g18p.mtl4a", "applegpu_g19p.keys", "applegpu_g19p.mtl4a",
                           "archive.tsv", "prebuilt.tsv"]

    func testAnIPhoneTakesTheArchiveOfItsOwnGPU() {
        XCTAssertEqual(taken(twoGPUs, on: "applegpu_g18p"),
                       ["applegpu_g18p.keys", "applegpu_g18p.mtl4a", "archive.tsv", "prebuilt.tsv"])
        XCTAssertEqual(taken(twoGPUs, on: "applegpu_g19p"),
                       ["applegpu_g19p.keys", "applegpu_g19p.mtl4a", "archive.tsv", "prebuilt.tsv"])
        // Named without Metal's prefix, it is the same GPU.
        XCTAssertEqual(taken(twoGPUs, on: "g19p"),
                       ["applegpu_g19p.keys", "applegpu_g19p.mtl4a", "archive.tsv", "prebuilt.tsv"])
    }

    /// The largest games' archives are cut in parts, which the game wants
    /// all: with one missing, it makes those pipelines again.
    func testAnArchiveInPartsIsTakenWhole() {
        let own = ["applegpu_g17p-part-01-of-02.keys", "applegpu_g17p-part-01-of-02.mtl4a",
                   "applegpu_g17p-part-02-of-02.keys", "applegpu_g17p-part-02-of-02.mtl4a",
                   "applegpu_g17p-prewarm-01.keys", "applegpu_g17p-prewarm-01.mtl4a"]
        let others = own.map { $0.replacingOccurrences(of: "g17p", with: "g18p") }
        XCTAssertEqual(taken(own + others + ["prebuilt.tsv", "rest_pairs.tsv"], on: "applegpu_g17p"),
                       own + ["prebuilt.tsv", "rest_pairs.tsv"])
    }

    /// An iPhone's GPU and an iPad's of the same generation are two, whose
    /// names start the same.
    func testAGPUIsToldByItsWholeName() {
        let names = ["applegpu_g1.mtl4a", "applegpu_g16.mtl4a", "applegpu_g16g.mtl4a", "applegpu_g16gs.mtl4a", "applegpu_g16p.mtl4a"]
        XCTAssertEqual(taken(names, on: "applegpu_g16g"), ["applegpu_g16g.mtl4a"])
        XCTAssertEqual(taken(names, on: "applegpu_g16p"), ["applegpu_g16p.mtl4a"])
    }

    /// The game then says in its log that it has none for its GPU, and
    /// makes its pipelines itself, as it does with the others' beside it.
    func testAnIPAMadeForOtherIPhonesKeepsItsLists() {
        XCTAssertEqual(taken(twoGPUs, on: "applegpu_g17p"), ["archive.tsv", "prebuilt.tsv"])
    }

    /// Before iOS 17, or when Metal gives the GPU a name of another kind.
    func testWithoutTheNameOfItsGPUNothingIsLeftOut() {
        XCTAssertEqual(taken(twoGPUs, on: nil), twoGPUs)
    }

    /// Only nxnative's own names, where it puts them: a file of the game's,
    /// or one Cartouche does not know, always comes.
    func testNoOtherFileIsEverLeftOut() {
        XCTAssertEqual(CartouchePipelineArchive.architecture(ofFile: "Payload/ExampleQuest.app/pso/applegpu_g19p.mtl4a"), "applegpu_g19p")
        for name in ["Payload/ExampleQuest.app/applegpu_g19p.mtl4a", "Payload/ExampleQuest.app/romfs/applegpu_g19p.mtl4a",
                     "Payload/ExampleQuest.app/pso/more/applegpu_g19p.mtl4a", "Payload/ExampleQuest/pso/applegpu_g19p.mtl4a",
                     "ExampleQuest.app/pso/applegpu_g19p.mtl4a", "Payload/ExampleQuest.app/pso/applegpu_g19p",
                     "Payload/ExampleQuest.app/pso/applegpu_g19p/", "Payload/ExampleQuest.app/pso/applegpu_.mtl4a",
                     "Payload/ExampleQuest.app/pso/applegpu_all.mtl4a", "Payload/ExampleQuest.app/pso/g19p.mtl4a",
                     "Payload/ExampleQuest.app/pso/prebuilt.tsv", "Payload/ExampleQuest.app/pso/", ""] {
            XCTAssertNil(CartouchePipelineArchive.architecture(ofFile: name), name)
        }
    }

    /// An archive left out is not read either: from a server or Cartouche
    /// Cloud, it is not downloaded, and the install counts no room for it.
    func testAnArchiveLeftOutIsNotRead() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("CartouchePipelineArchiveTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        // Larger than what the reader takes at once.
        let other = folder.appendingPathComponent("other")
        try Data(count: 3 * CartoucheSequentialReader.chunk).write(to: other)

        let app = "Payload/ExampleQuest.app/"
        let sink = MemorySink()
        let writer = CartoucheZipWriter(sink: sink)
        try await writer.addData(app + "Info.plist", Data("<plist/>".utf8))
        try await writer.addData(app + "pso/applegpu_g18p.mtl4a", Data("mine".utf8))
        let start = writer.written
        try await writer.addFile(app + "pso/applegpu_g19p.mtl4a", from: other)
        let end = writer.written
        try await writer.addData(app + "pso/prebuilt.tsv", Data("chain".utf8))
        try await writer.addData(app + "romfs.img", Data("files".utf8))
        try await writer.finish()

        let source = MemorySource(sink.data)
        let all = try await CartoucheZip.entries(of: source)
        let entries = CartouchePipelineArchive.entries(all, for: "applegpu_g18p")
        XCTAssertEqual(CartoucheZip.unpackedSize(of: entries), 22, "the files it takes, the other archive's 24 MiB left out")
        let unpacked = folder.appendingPathComponent("unpacked", isDirectory: true)
        try await CartoucheZip.extract(source, entries: entries, into: unpacked)

        let installed = unpacked.appendingPathComponent(app, isDirectory: true)
        let files = try FileManager.default.subpathsOfDirectory(atPath: installed.path).sorted()
        XCTAssertEqual(files, ["Info.plist", "pso", "pso/applegpu_g18p.mtl4a", "pso/prebuilt.tsv", "romfs.img"])
        XCTAssertEqual(try Data(contentsOf: installed.appendingPathComponent("pso/applegpu_g18p.mtl4a")), Data("mine".utf8))
        XCTAssertEqual(try Data(contentsOf: installed.appendingPathComponent("romfs.img")), Data("files".utf8), "what comes after it")
        // The reader takes a few megabytes at a time: it may read past the
        // files before the archive, never on into it.
        let middle = (start + end) / 2
        XCTAssertFalse(source.reads.contains { $0.offset <= middle && middle < $0.offset + UInt64($0.count) },
                       "read: \(source.reads)")
    }
}
