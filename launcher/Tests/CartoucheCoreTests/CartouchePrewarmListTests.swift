//
//  CartouchePrewarmListTests.swift
//  CartoucheCoreTests
//
//  The newest list of the pipelines a game prepares, put beside its saves
//  before each start (Sources/CartouchePrewarmList.swift,
//  docs/decisions/200.md): which games read it, the lines nxnative reads,
//  the gzip streams, and the asking, with its ETag, at most once a day,
//  only while the measurements are on. GitHub is stood in for: nothing
//  here goes on the network.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
import zlib
@testable import CartoucheCore

/// A game's preferences in memory: strings, as the Mac keeps them.
private final class Choices: CartoucheGameChoices {
    var values: [String: String] = [:]

    func string(forKey key: String) -> String? { values[key] }
    func data(forKey key: String) -> Data? { nil }
    func set(_ value: Any?, forKey key: String) { values[key] = value as? String }
}

/// GitHub, as the tests have it answer: each request asked, and the answer
/// given to the next one.
private final class GitHub: @unchecked Sendable {
    var requests: [URLRequest] = []
    var status = 200
    var body = Data()
    var etag: String? = "\"one\""
    var host = "raw.githubusercontent.com"
    var error: Error?

    var load: CartouchePrewarmList.Load {
        { request in
            self.requests.append(request)
            if let error = self.error { throw error }
            var url = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
            url.host = self.host
            var headers: [String: String] = [:]
            if let etag = self.etag { headers["ETag"] = etag }
            let response = HTTPURLResponse(url: url.url!, statusCode: self.status, httpVersion: "HTTP/1.1", headerFields: headers)!
            return (self.status == 200 ? self.body : Data(), response)
        }
    }
}

final class CartouchePrewarmListTests: XCTestCase {
    private let titleID = "01007EF00011E000"
    private let now = Date(timeIntervalSince1970: 1_796_100_000)
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("prewarm-list-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: Lists

    /// A render pipeline's key, as nxnative writes it: 432 bytes, in
    /// lowercase hexadecimal.
    private let renderKey = String(repeating: "0a", count: 432)
    private let library = "0123456789abcdef_b"

    /// LINES, gzipped as zlib does, in one stream.
    private func gzip(_ text: String) throws -> Data {
        try XCTUnwrap(Self.gzip(Data(text.utf8)))
    }

    private static func gzip(_ data: Data) -> Data? {
        var stream = z_stream()
        guard deflateInit2_(&stream, 6, Z_DEFLATED, 16 + 15, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION,
                            Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
        defer { deflateEnd(&stream) }
        var input = [UInt8](data)
        var output = [UInt8](repeating: 0, count: Int(deflateBound(&stream, uLong(input.count))) + 64)
        let status: Int32 = input.withUnsafeMutableBufferPointer { inBuffer in
            output.withUnsafeMutableBufferPointer { outBuffer in
                stream.next_in = inBuffer.baseAddress
                stream.avail_in = uInt(inBuffer.count)
                stream.next_out = outBuffer.baseAddress
                stream.avail_out = uInt(outBuffer.count)
                return deflate(&stream, Z_FINISH)
            }
        }
        guard status == Z_STREAM_END else { return nil }
        return Data(output[0 ..< Int(stream.total_out)])
    }

    /// One of nxnative's own lists, as its repository keeps them: gzipped by
    /// Python at level 6, mtime 0 (docs/development.md, "Prewarm lists").
    private let pythonList = Data(base64Encoded: "H4sIAAAAAAAA/1NWCChKLU8sylUoTk1NUcjJLC7hCuJMTBqFo3AU0gpyOXMaGBoZm5iamVtYJiYlp6SmxSdxAQBTLI5TjAMAAA==")!

    /// R, C and M lines count, # comments, G and S lines and empty ones are
    /// read without counting.
    func testOnlyRenderComputeAndMeshPipelinesCount() throws {
        let text = """
        # Prewarm seed list
        R\t\(renderKey)

        C\t\(library)
        M\t-\t\(renderKey)
        M\t\(library)\t\(renderKey)
        G\t0123456789abcdef\tfedcba9876543210
        S\t0123456789abcdef_bgv\t3
        # état : vérifié

        """
        XCTAssertEqual(CartouchePrewarmList.rows(ofList: try gzip(text)), 4)
        XCTAssertEqual(CartouchePrewarmList.rows(ofList: pythonList), 2, "a list gzipped as nxnative keeps them")
        XCTAssertEqual(CartouchePrewarmList.rows(ofList: try gzip("# nothing yet\n")), 0)
    }

    /// A line nxnative does not read makes the whole list none: its button
    /// would not keep it either.
    func testALineNxnativeDoesNotReadIsNoList() throws {
        let refused = [
            "R\t" + renderKey.uppercased(),
            "R\t" + renderKey + "0",
            "R\t" + String(repeating: "ab", count: 2049),
            "R " + renderKey,
            "C\t" + library + "gv",
            "C\t0123456789abcdef",
            "M\t\(renderKey)",
            "M\tx\t\(renderKey)",
            "G\t0123456789abcdef\tfedcba987654321",
            "S\t\(library)\t8",
            "S\t\(library)toolongsuffix\t1",
            "X\tsomething",
            "R\t\(renderKey)\r",
        ]
        for line in refused {
            XCTAssertNil(CartouchePrewarmList.rows(ofList: try gzip("R\t\(renderKey)\n" + line + "\n")), line)
        }
        var comment = Data("# ".utf8)
        comment.append(contentsOf: [0xC3, 0x28, 0x0A])
        XCTAssertNil(CartouchePrewarmList.rows(ofList: try XCTUnwrap(Self.gzip(comment))), "a comment that is not UTF-8")
    }

    /// Streams one after the other are read as one list, as gzip writes
    /// them; anything else after a stream, a stream cut short, a stream
    /// whose CRC-32 is wrong, or no gzip at all, is no list.
    func testGzipStreams() throws {
        let one = try gzip("R\t\(renderKey)\n")
        let two = try gzip("C\t\(library)\nC\t\(library)\n")
        XCTAssertEqual(CartouchePrewarmList.rows(ofList: one + two), 3)
        XCTAssertNil(CartouchePrewarmList.rows(ofList: one + Data("junk".utf8)))
        XCTAssertNil(CartouchePrewarmList.rows(ofList: one.prefix(one.count - 4)))
        var damaged = one
        damaged[damaged.count - 6] ^= 0xFF
        XCTAssertNil(CartouchePrewarmList.rows(ofList: damaged))
        XCTAssertNil(CartouchePrewarmList.rows(ofList: Data("R\t\(renderKey)\n".utf8)))
        XCTAssertNil(CartouchePrewarmList.rows(ofList: Data()))
    }

    /// A list whose lines run across the pieces it is inflated in is read
    /// whole, and one larger than the bound inflated is none.
    func testALargeList() throws {
        let lines = (0 ..< 5_000).map { index in
            index % 2 == 0 ? "R\t" + String(format: "%08x", index) + renderKey : "C\t" + String(format: "%016x", index) + "_b"
        }
        let list = try gzip(lines.joined(separator: "\n") + "\n")
        XCTAssertEqual(CartouchePrewarmList.rows(ofList: list), 5_000)
        XCTAssertNil(CartouchePrewarmList.rows(ofList: list, maximumInflated: 1 << 20))
    }

    // MARK: Which games

    /// A game drawn with NVN with a single program reads it, as nxnative
    /// offers its button; one with several programs, or drawn otherwise,
    /// does not.
    func testOnlyAnNVNGameOfOneProgramReadsIt() throws {
        let manager = FileManager.default
        func app(_ files: [String]) throws -> URL {
            let app = folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
            for file in files {
                let url = app.appendingPathComponent(file)
                try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data().write(to: url)
            }
            return app
        }
        XCTAssertTrue(CartouchePrewarmList.reads(resources: try app(["dm/c1_full.tsv", "dm/shader_map.tsv"])))
        XCTAssertTrue(CartouchePrewarmList.reads(resources: try app(["msl/b-0123.metallib"])))
        XCTAssertFalse(CartouchePrewarmList.reads(resources: try app(["dm/c1_full.tsv", "dm/programs.txt"])))
        XCTAssertFalse(CartouchePrewarmList.reads(resources: try app(["msl/v-0123.metallib", "dm/shader_map.tsv"])))
        XCTAssertFalse(CartouchePrewarmList.reads(resources: try app([])))
    }

    /// A game built before nxnative's 5ffc5907 reads no list beside its
    /// saves; one built since, or whose build time is not known, does.
    func testOnlyAGameBuiltFrom29NovemberReadsIt() {
        XCTAssertFalse(CartouchePrewarmList.reads(builtAt: Date(timeIntervalSince1970: 1_795_900_000)))
        XCTAssertTrue(CartouchePrewarmList.reads(builtAt: CartouchePrewarmList.firstReader))
        XCTAssertTrue(CartouchePrewarmList.reads(builtAt: now))
        XCTAssertTrue(CartouchePrewarmList.reads(builtAt: nil))
    }

    /// nxnative's file, keys and address, as dm/ios/Sources/PrewarmUpload.swift
    /// has them.
    func testNxnativesNames() {
        XCTAssertEqual(CartouchePrewarmList.file, "pso_manifest.tsv.gz")
        XCTAssertEqual(CartouchePrewarmList.etagKey, "prewarm.manifest.etag")
        XCTAssertEqual(CartouchePrewarmList.rowsKey, "prewarm.manifest.rows")
        XCTAssertEqual(CartouchePrewarmList.source(titleID: "01007ef00011e000")?.absoluteString,
                       "https://raw.githubusercontent.com/seedds/nxnative/main/dm/games/01007EF00011E000/pso_manifest.tsv.gz")
        XCTAssertNil(CartouchePrewarmList.source(titleID: "../../evil"))
        XCTAssertNil(CartouchePrewarmList.source(titleID: "01007EF00011E00"))
    }

    // MARK: Asking

    private func update(_ github: GitHub, _ choices: Choices, allowed: Bool = true,
                        at time: Date? = nil) async -> CartouchePrewarmList.Outcome {
        await CartouchePrewarmList.update(titleID: titleID, folder: folder, choices: choices, allowed: allowed,
                                          now: time ?? now, load: github.load)
    }

    private var placed: URL { folder.appendingPathComponent("pso_manifest.tsv.gz") }

    /// The newest list is put beside the saves, its ETag and its number of
    /// pipelines kept where nxnative keeps them; it is not asked for again
    /// the same day; the next day, asked with its ETag, a list that did not
    /// change stays as it is.
    func testAListComesOnceADayWithItsETag() async throws {
        let github = GitHub()
        let choices = Choices()
        github.body = try gzip("R\t\(renderKey)\nC\t\(library)\n")
        let outcome = await update(github, choices)
        XCTAssertEqual(outcome, .placed(rows: 2))
        XCTAssertEqual(try Data(contentsOf: placed), github.body)
        XCTAssertEqual(choices.values["prewarm.manifest.etag"], "\"one\"")
        XCTAssertEqual(choices.values["prewarm.manifest.rows"], "2")
        XCTAssertNil(github.requests.first?.value(forHTTPHeaderField: "If-None-Match"), "no list there yet")
        XCTAssertEqual(github.requests.first?.url, CartouchePrewarmList.source(titleID: titleID))

        let again = await update(github, choices, at: now.addingTimeInterval(3600))
        XCTAssertEqual(again, .notDue)
        XCTAssertEqual(github.requests.count, 1, "not asked again the same day")

        github.status = 304
        let nextDay = await update(github, choices, at: now.addingTimeInterval(CartouchePrewarmList.interval))
        XCTAssertEqual(nextDay, .unchanged(rows: 2))
        XCTAssertEqual(github.requests.count, 2)
        XCTAssertEqual(github.requests.last?.value(forHTTPHeaderField: "If-None-Match"), "\"one\"")
        XCTAssertEqual(try Data(contentsOf: placed), try gzip("R\t\(renderKey)\nC\t\(library)\n"))
    }

    /// A newer list takes the place of the one there, with its own ETag.
    func testANewerListTakesThePlaceOfTheOneThere() async throws {
        let github = GitHub()
        let choices = Choices()
        github.body = try gzip("R\t\(renderKey)\n")
        _ = await update(github, choices)
        github.body = try gzip("R\t\(renderKey)\nC\t\(library)\nC\t0123456789abcdee_b\n")
        github.etag = "\"two\""
        let outcome = await update(github, choices, at: now.addingTimeInterval(CartouchePrewarmList.interval))
        XCTAssertEqual(outcome, .placed(rows: 3))
        XCTAssertEqual(try Data(contentsOf: placed), github.body)
        XCTAssertEqual(choices.values["prewarm.manifest.etag"], "\"two\"")
        XCTAssertEqual(choices.values["prewarm.manifest.rows"], "3")
    }

    /// A list gone from beside the saves is asked for whole, without the
    /// ETag of the one that was there.
    func testAListGoneIsAskedForWhole() async throws {
        let github = GitHub()
        let choices = Choices()
        choices.values["prewarm.manifest.etag"] = "\"one\""
        github.body = try gzip("R\t\(renderKey)\n")
        _ = await update(github, choices)
        XCTAssertNil(github.requests.first?.value(forHTTPHeaderField: "If-None-Match"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: placed.path))
    }

    /// What is no list leaves the one there as it is, and is not asked for
    /// again before the next day; a game nxnative has no list for neither.
    func testNoListLeavesTheOneThere() async throws {
        let github = GitHub()
        let choices = Choices()
        let first = try gzip("R\t\(renderKey)\n")
        github.body = first
        _ = await update(github, choices)
        github.body = Data("<html>not a list</html>".utf8)
        github.etag = "\"html\""
        let day = now.addingTimeInterval(CartouchePrewarmList.interval)
        var outcome = await update(github, choices, at: day)
        XCTAssertEqual(outcome, .refused)
        XCTAssertEqual(try Data(contentsOf: placed), first)
        XCTAssertEqual(choices.values["prewarm.manifest.etag"], "\"one\"")
        outcome = await update(github, choices, at: day.addingTimeInterval(60))
        XCTAssertEqual(outcome, .notDue)

        let other = Choices()
        try FileManager.default.removeItem(at: placed)
        github.status = 404
        outcome = await update(github, other)
        XCTAssertEqual(outcome, .absent)
        XCTAssertFalse(FileManager.default.fileExists(atPath: placed.path))
        outcome = await update(github, other, at: now.addingTimeInterval(60))
        XCTAssertEqual(outcome, .notDue)
    }

    /// No answer, or the server's error, is asked for again at the next
    /// start; an answer from another host is none.
    func testAFailureIsAskedForAgain() async throws {
        let github = GitHub()
        let choices = Choices()
        github.error = URLError(.notConnectedToInternet)
        guard case .failed = await update(github, choices) else { return XCTFail("no network") }
        github.error = nil
        github.status = 503
        guard case .failed = await update(github, choices, at: now.addingTimeInterval(60)) else { return XCTFail("503") }
        github.status = 200
        github.host = "example.com"
        github.body = try gzip("R\t\(renderKey)\n")
        guard case .failed = await update(github, choices, at: now.addingTimeInterval(120)) else { return XCTFail("host") }
        XCTAssertFalse(FileManager.default.fileExists(atPath: placed.path))
        github.host = "raw.githubusercontent.com"
        let outcome = await update(github, choices, at: now.addingTimeInterval(180))
        XCTAssertEqual(outcome, .placed(rows: 1))
        XCTAssertEqual(github.requests.count, 4, "each failure asked again")
    }

    /// The measurements off, nothing is asked: GitHub would learn which game
    /// is starting.
    func testNothingIsAskedWhileTheMeasurementsAreOff() async throws {
        let github = GitHub()
        let choices = Choices()
        let outcome = await update(github, choices, allowed: false)
        XCTAssertEqual(outcome, .off)
        XCTAssertTrue(github.requests.isEmpty)
        XCTAssertTrue(choices.values.isEmpty)
    }

    /// The clock gone back before the last answer: asked for.
    func testAnAnswerToComeIsNone() async throws {
        let github = GitHub()
        let choices = Choices()
        choices.values[CartouchePrewarmList.checkedKey] = String(Int(now.addingTimeInterval(86_400).timeIntervalSince1970))
        github.body = try gzip("R\t\(renderKey)\n")
        let outcome = await update(github, choices)
        XCTAssertEqual(outcome, .placed(rows: 1))
    }

    /// The start waits for the list a few seconds at most, and no longer
    /// than it takes.
    func testTheStartWaitsAFewSecondsAtMost() async {
        let slow = Task<Int, Never> {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            return 1
        }
        var started = Date()
        await CartouchePrewarmList.wait(for: slow, upTo: 0.2)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
        slow.cancel()

        let quick = Task<Int, Never> { 1 }
        started = Date()
        await CartouchePrewarmList.wait(for: quick, upTo: 10)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
    }
}
