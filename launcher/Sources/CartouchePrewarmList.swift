//
//  CartouchePrewarmList.swift
//  Cartouche
//
//  The newest list of the pipelines a game prepares before its first image,
//  put beside its saves before each start, so that a game built a week ago
//  stutters as little at its first start as one built this morning.
//
//  A game drawn with NVN carries the list its profile had when it was built,
//  dm/pso_manifest.tsv.gz, and prepares those pipelines before its first
//  image, with those of pso_user.tsv, the list of the ones it built on the
//  spot on this device. Every copy sends its own list to nxnative
//  (CartouchePrewarmUpload, docs/decisions/185.md), whose developers add
//  their lines to the profiles' lists several times a day, on GitHub:
//  dm/games/<title ID>/pso_manifest.tsv.gz. From nxnative's 5ffc5907 (29
//  November 2026), a game also reads a list of that name beside pso_user.tsv
//  (the parent of DM_SAVE: Documents on the iPhone, nxnative's folder of the
//  game on the Mac), after the one it carries and adding to it, which the
//  Update prewarm list button of nxnative's settings screen downloads
//  (dm/ios/Sources/PrewarmUpload.swift, PrewarmManifestUpdate; docs/
//  development.md, "Prewarm lists"). Cartouche never shows that screen
//  unless the player asks for it: it does what the button does, before each
//  start, at most once a day for each game.
//
//  - Only for a game that reads the list: one drawn with NVN and a single
//    program, as nxnative's button is offered (reads(resources:)), built
//    from 29 November on (reads(builtAt:)); a game whose build time is not
//    known is asked for.
//  - Only while the measurements are on: asking GitHub for a game's list
//    tells it which game is starting, and System › Game measurements is the
//    one switch for what leaves the device with the games
//    (docs/decisions/200.md).
//  - With the list's ETag, kept where nxnative's button keeps it, in the
//    game's preferences, with the number of its pipelines, which nxnative's
//    settings screen shows: a list that did not change comes back as 304,
//    with nothing to download.
//  - A list is checked whole before it takes the place of the one there:
//    no more than 32 MiB, a gzip stream that ends where it should, and
//    lines nxnative reads (rows(ofList:)), at most 256 MiB of them once
//    inflated, as nxnative's own reading does. It is put there at once
//    (written beside it, then renamed). One that is no list leaves the one
//    there as it is.
//  - The start waits for the answer a few seconds at most (wait), after the
//    saves came: without the network, or slower than that, the game starts
//    as before, and the list arrives for the next start when Cartouche goes
//    on running beside the game. A list that failed to come is asked for
//    again at the next start; one that came, did not change or does not
//    exist (404) is not asked for again before the next day.
//
//  Platform-independent: tested on its own by launcher/Package.swift. The
//  iPhone asks before each start (CartoucheGamePrewarm.swift), and so does
//  the Mac (MacGames.prewarmList).
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import zlib

public enum CartouchePrewarmList {
    /// nxnative's name of the list, beside the saves' folder.
    public static let file = "pso_manifest.tsv.gz"
    /// Where nxnative keeps the profiles' lists: its repository on GitHub,
    /// read as raw files.
    static let host = "raw.githubusercontent.com"
    /// nxnative's keys in the game's preferences, which its button keeps:
    /// the ETag of the list there, and its number of pipelines, which its
    /// settings screen shows (PrewarmManifestUpdate.installedSummary).
    public static let etagKey = "prewarm.manifest.etag"
    public static let rowsKey = "prewarm.manifest.rows"
    /// Cartouche's beside them: when it last had an answer, in seconds since
    /// 1970, a string, as the Mac keeps the games' choices.
    public static let checkedKey = "cartouche.prewarmListChecked"
    /// At most once a day for each game: a game played every evening is
    /// asked for every evening.
    public static let interval: TimeInterval = 20 * 3600
    /// What a start waits for the answer, at most, once the saves came.
    public static let wait: TimeInterval = 3
    /// nxnative's 5ffc5907, 29 November 2026 10:23:46 UTC: a game built
    /// before reads no list beside its saves.
    public static let firstReader = Date(timeIntervalSince1970: 1_795_947_826)
    /// nxnative's bounds: the list as it comes, and once inflated.
    static let maximumBytes = 32 << 20
    static let maximumInflated = 256 << 20

    /// What asking for a game's list did.
    public enum Outcome: Equatable, Sendable {
        /// A newer list, of ROWS pipelines, put beside the saves.
        case placed(rows: Int)
        /// The list there is the newest (304), of ROWS pipelines as kept.
        case unchanged(rows: Int?)
        /// nxnative has no list for this game (404).
        case absent
        /// Asked for less than a day ago.
        case notDue
        /// The measurements are off: nothing asked.
        case off
        /// What came is no list nxnative reads: the one there stays.
        case refused
        /// No answer: no network, the server's error. Asked for again at
        /// the next start.
        case failed(String)

        /// For the journal (CartoucheReports.note), never a path.
        public var note: String {
            switch self {
            case .placed(let rows): return "the newest prewarm list put beside its saves, " + String(rows) + " pipelines"
            case .unchanged: return "its prewarm list is the newest"
            case .absent: return "nxnative has no prewarm list for it"
            case .notDue: return "its prewarm list asked for less than a day ago"
            case .off: return "its prewarm list not asked for, the measurements are off"
            case .refused: return "the prewarm list that came is no list, the one there stays"
            case .failed(let why): return "its prewarm list did not come: " + why
            }
        }
    }

    public typealias Load = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    // MARK: Which games read it

    /// Whether the app whose resources are at RESOURCES reads the list: one
    /// drawn with NVN, with a single program, as nxnative offers its button
    /// (PrewarmManifestUpdate.available): no dm/programs.txt, and its
    /// shaders' table, dm/c1_full.tsv, or Metal libraries of NVN's,
    /// msl/b-*. RESOURCES: the app on the iPhone, Contents/Resources on the
    /// Mac.
    public static func reads(resources: URL) -> Bool {
        let manager = FileManager.default
        if manager.fileExists(atPath: resources.appendingPathComponent("dm/programs.txt").path) { return false }
        if manager.fileExists(atPath: resources.appendingPathComponent("dm/c1_full.tsv").path) { return true }
        let libraries = (try? manager.contentsOfDirectory(atPath: resources.appendingPathComponent("msl").path)) ?? []
        return libraries.contains { $0.hasPrefix("b-") }
    }

    /// Whether a game built at BUILT_AT reads the list: one built from
    /// nxnative's 5ffc5907 on, or whose build time is not known.
    public static func reads(builtAt: Date?) -> Bool {
        guard let builtAt else { return true }
        return builtAt >= firstReader
    }

    /// The list of TITLE_ID's game, a title ID of 16 hexadecimal digits.
    public static func source(titleID: String) -> URL? {
        let id = titleID.uppercased()
        guard id.count == 16, id.allSatisfy({ $0.isHexDigit }) else { return nil }
        return URL(string: "https://" + host + "/seedds/nxnative/main/dm/games/" + id + "/" + file)
    }

    /// Whether the game whose preferences are CHOICES is to be asked for
    /// at NOW: never asked, asked more than a day ago, or at a time to come,
    /// the clock having gone back.
    static func isDue(_ choices: CartoucheGameChoices, now: Date) -> Bool {
        guard let text = choices.string(forKey: checkedKey), let seconds = TimeInterval(text) else { return true }
        let checked = Date(timeIntervalSince1970: seconds)
        return checked > now || now.timeIntervalSince(checked) >= interval
    }

    // MARK: Asking

    /// Asks for the newest list of TITLE_ID's game, ALLOWED by the
    /// measurements switch, and puts it in FOLDER, beside the saves' folder,
    /// keeping its ETag and its number of pipelines in the game's
    /// preferences, CHOICES. LOAD stands in for URLSession in the tests.
    public static func update(titleID: String, folder: URL, choices: CartoucheGameChoices, allowed: Bool,
                              now: Date = Date(), load: Load = CartouchePrewarmList.load) async -> Outcome {
        guard allowed else { return .off }
        guard let url = source(titleID: titleID) else { return .failed("no title ID") }
        guard isDue(choices, now: now) else { return .notDue }
        let destination = folder.appendingPathComponent(file)
        let there = FileManager.default.fileExists(atPath: destination.path)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        if there, let etag = choices.string(forKey: etagKey), !etag.isEmpty {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await load(request)
        } catch {
            return .failed(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse, http.url?.host == host else { return .failed("not GitHub's answer") }
        let outcome: Outcome
        switch http.statusCode {
        case 304 where there:
            outcome = .unchanged(rows: choices.string(forKey: rowsKey).flatMap { Int($0) })
        case 404:
            outcome = .absent
        case 200:
            guard let rows = rows(ofList: data) else {
                outcome = .refused
                break
            }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try data.write(to: destination, options: .atomic)
            } catch {
                return .failed("not written: " + error.localizedDescription)
            }
            let etag = http.value(forHTTPHeaderField: "ETag")
            choices.set(etag?.isEmpty == false ? etag : nil, forKey: etagKey)
            choices.set(String(rows), forKey: rowsKey)
            outcome = .placed(rows: rows)
        default:
            return .failed("HTTP " + String(http.statusCode))
        }
        choices.set(String(Int(now.timeIntervalSince1970)), forKey: checkedKey)
        return outcome
    }

    /// GitHub, without a cache of its own, and followed only to its own
    /// host.
    public static let load: Load = { request in
        try await withCheckedThrowingContinuation { continuation in
            CartouchePrewarmList.session.dataTask(with: request) { data, response, error in
                if let data, let response {
                    continuation.resume(returning: (data, response))
                } else {
                    continuation.resume(throwing: error ?? URLError(.badServerResponse))
                }
            }.resume()
        }
    }

    private static let session = URLSession(configuration: .ephemeral, delegate: SameHost(), delegateQueue: nil)

    private final class SameHost: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            guard let url = request.url, url.scheme == "https", url.host == CartouchePrewarmList.host else {
                completionHandler(nil)
                return
            }
            completionHandler(request)
        }
    }

    /// Waits for TASK, SECONDS at most: it goes on after that, for the next
    /// start.
    public static func wait<T: Sendable>(for task: Task<T, Never>, upTo seconds: TimeInterval) async {
        let first = FirstOf()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            first.set(continuation)
            Task {
                _ = await task.value
                first.resume()
            }
            Task {
                try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
                first.resume()
            }
        }
    }

    /// Resumes a continuation once, whichever comes first.
    private final class FirstOf: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Void, Never>?
        private var done = false

        func set(_ continuation: CheckedContinuation<Void, Never>) {
            lock.lock()
            if done {
                lock.unlock()
                continuation.resume()
                return
            }
            self.continuation = continuation
            lock.unlock()
        }

        func resume() {
            lock.lock()
            let waiting = continuation
            continuation = nil
            done = true
            lock.unlock()
            waiting?.resume()
        }
    }

    // MARK: Checking a list

    /// The pipelines of DATA, a list as GitHub gives it, gzipped: its R, C
    /// and M lines; nil when it is no list nxnative reads, which nxnative's
    /// button would not keep either (PrewarmManifestUpdate.validate): larger
    /// than 32 MiB, not a gzip stream, one that does not end, or ends
    /// before the data does, but where another stream begins, larger than
    /// 256 MiB inflated, or a line nxnative does not read.
    static func rows(ofList data: Data, maximumInflated: Int = maximumInflated) -> Int? {
        guard (1 ... maximumBytes).contains(data.count) else { return nil }
        var lines = Lines()
        guard inflate(gzip: data, maximum: maximumInflated, into: { lines.read($0) }) else { return nil }
        return lines.finish()
    }

    /// Inflates DATA, one gzip stream or several one after the other, and
    /// hands what it gives to SINK, which says whether to go on. False when
    /// it is no gzip, does not end, has more after it, or inflates to more
    /// than MAXIMUM bytes.
    static func inflate(gzip data: Data, maximum: Int, into sink: (UnsafeRawBufferPointer) -> Bool) -> Bool {
        guard data.count >= 2, data[data.startIndex] == 0x1F, data[data.startIndex + 1] == 0x8B,
              data.count <= Int(UInt32.max) else { return false }
        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Bool in
            guard let base = raw.bindMemory(to: Bytef.self).baseAddress else { return false }
            var stream = z_stream()
            // 16 + 15: a gzip stream, its header and its CRC-32 checked.
            guard inflateInit2_(&stream, 16 + 15, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return false }
            defer { inflateEnd(&stream) }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = uInt(raw.count)
            var chunk = [UInt8](repeating: 0, count: 1 << 16)
            var total = 0
            while true {
                let status: Int32 = chunk.withUnsafeMutableBytes { output in
                    stream.next_out = output.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(output.count)
                    return zlib.inflate(&stream, Z_NO_FLUSH)
                }
                let produced = chunk.count - Int(stream.avail_out)
                total += produced
                if total > maximum { return false }
                if produced > 0, !chunk.withUnsafeBytes({ sink(UnsafeRawBufferPointer(rebasing: $0[0 ..< produced])) }) {
                    return false
                }
                switch status {
                case Z_OK:
                    continue
                case Z_STREAM_END:
                    if stream.avail_in == 0 { return true }
                    // Another stream after it, as gzip may write: nothing else.
                    guard stream.avail_in >= 2, stream.next_in[0] == 0x1F, stream.next_in[1] == 0x8B,
                          inflateReset(&stream) == Z_OK else { return false }
                default:
                    // Z_BUF_ERROR: the data ended before the stream did.
                    return false
                }
            }
        }
    }

    /// The lines of a list, read as they are inflated, as nxnative's button
    /// reads them: empty; # and a comment in UTF-8; R and a pipeline's key
    /// in hexadecimal; C and a compute shader's library, <16 hex>_b; M, a
    /// task shader's library or -, and a mesh pipeline's key; and those it
    /// takes without counting them: G, a vertex and a geometry shader's
    /// keys, and S, an older line of a shader, its library and stage. Only
    /// R, C and M count.
    struct Lines {
        /// A line no longer than this: an R line holds at most 4,096
        /// hexadecimal digits.
        static let maximumLine = 64 << 10
        private var pending: [UInt8] = []
        private var pipelines = 0
        private var refused = false

        mutating func read(_ bytes: UnsafeRawBufferPointer) -> Bool {
            guard !refused else { return false }
            var start = 0
            for index in 0 ..< bytes.count where bytes[index] == 0x0A {
                if pending.isEmpty {
                    take(UnsafeRawBufferPointer(rebasing: bytes[start ..< index]))
                } else {
                    pending.append(contentsOf: bytes[start ..< index])
                    let line = pending
                    pending.removeAll(keepingCapacity: true)
                    line.withUnsafeBytes { take($0) }
                }
                if refused { return false }
                start = index + 1
            }
            pending.append(contentsOf: bytes[start ..< bytes.count])
            if pending.count > Self.maximumLine { refused = true }
            return !refused
        }

        /// The pipelines, once every line is read; nil for no list.
        mutating func finish() -> Int? {
            if !pending.isEmpty {
                let line = pending
                pending.removeAll()
                line.withUnsafeBytes { take($0) }
            }
            return refused ? nil : pipelines
        }

        private mutating func take(_ line: UnsafeRawBufferPointer) {
            switch Self.kind(of: line) {
            case .pipeline: pipelines += 1
            case .other: break
            case .refused: refused = true
            }
        }

        enum Kind { case pipeline, other, refused }

        static func kind(of s: UnsafeRawBufferPointer) -> Kind {
            let end = s.count
            if end == 0 { return .other }
            if s[0] == 0x23 { // #
                return String(bytes: s, encoding: .utf8) != nil ? .other : .refused
            }
            guard end >= 3, s[1] == 0x09 else { return .refused }
            switch s[0] {
            case 0x52: // R<TAB><hex>
                return isHexRun(s, 2, end) ? .pipeline : .refused
            case 0x43: // C<TAB><key>_b
                return isLibrary(s, 2, end, suffix: false) ? .pipeline : .refused
            case 0x4D: // M<TAB>(-|<key>_b)<TAB><hex>
                var tab = 2
                while tab < end, s[tab] != 0x09 { tab += 1 }
                guard tab < end else { return .refused }
                let task = (tab == 3 && s[2] == 0x2D) || isLibrary(s, 2, tab, suffix: false)
                return task && isHexRun(s, tab + 1, end) ? .pipeline : .refused
            case 0x53: // S<TAB><key>_b[suffix]<TAB>[0-7]
                guard end >= 5, s[end - 2] == 0x09, (0x30 ... 0x37).contains(s[end - 1]),
                      isLibrary(s, 2, end - 2, suffix: true) else { return .refused }
                return .other
            case 0x47: // G<TAB><16 hex><TAB><16 hex>
                guard end == 35, s[18] == 0x09, isKey(s, 2), isKey(s, 19) else { return .refused }
                return .other
            default:
                return .refused
            }
        }

        private static func isHex(_ byte: UInt8) -> Bool {
            (0x30 ... 0x39).contains(byte) || (0x61 ... 0x66).contains(byte)
        }

        /// An even number of lowercase hexadecimal digits, 4,096 at most.
        private static func isHexRun(_ s: UnsafeRawBufferPointer, _ start: Int, _ end: Int) -> Bool {
            guard end > start, (end - start) % 2 == 0, end - start <= 4096 else { return false }
            return (start ..< end).allSatisfy { isHex(s[$0]) }
        }

        /// A shader's key: 16 lowercase hexadecimal digits.
        private static func isKey(_ s: UnsafeRawBufferPointer, _ start: Int) -> Bool {
            start + 16 <= s.count && (start ..< start + 16).allSatisfy { isHex(s[$0]) }
        }

        /// A shader's library, <key>_b, and with SUFFIX, an older side
        /// library's: _bgv, _bp and the like, 24 characters at most.
        private static func isLibrary(_ s: UnsafeRawBufferPointer, _ start: Int, _ end: Int, suffix: Bool) -> Bool {
            let count = end - start
            guard count >= 18, isKey(s, start), s[start + 16] == 0x5F, s[start + 17] == 0x62 else { return false }
            if count == 18 { return true }
            guard suffix, count <= 24 else { return false }
            return (start + 18 ..< end).allSatisfy { (0x30 ... 0x39).contains(s[$0]) || (0x61 ... 0x7A).contains(s[$0]) }
        }
    }
}
