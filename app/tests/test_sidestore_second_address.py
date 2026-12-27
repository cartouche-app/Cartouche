"""Checks that Update Cartouche and Reinstall Cartouche, the built-in
SideStore's actions that install a version of Cartouche, ask the second
address of Cartouche's source for what the first does not give
(app/patches/sidestore/0037, decision 253).

Both read the source, then download the IPA, at GitHub: from December 1 to
27, 2026, 11 of the 21 copies of Cartouche on iPhones in Chinese could not
read the source there, against 1 in 15 elsewhere.

- SideStore's rule is Cartouche's own (CartoucheSourceAddresses): the same
  key of the Info.plist, the same errors no other address would change, the
  same place for the IPA;
- SideStore still knows the source by its first address, whichever gave it;
- each action starts with nothing said of the second address, and leaves
  Cartouche what became of it, its host by a name;
- the readings themselves, built and run with Swift where there is one:
  what FetchSourceOperation and DownloadAppOperation do as the patches leave
  them, against two servers on this computer, one for each address, that
  give the source and the IPA, answer an HTTP error or a page in their place,
  say nothing, or cut the connection: the second gives what the first does
  not, and the IPA first once it gave the source; neither gives the first's
  error; nothing goes to it for another app, another action's fetch, or an
  action the player cancelled.

SideStore's sources are read as app/scripts/prepare.sh leaves them, every
patch applied. Needs the SideStore submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import http.server
import json
import os
import re
import shutil
import subprocess
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from test_sidestore_outcome import LAUNCHER, ROOT, block, patched
from test_sidestore_start_wait import declaration

SECOND = "SideStore/Intents/CartoucheSecondAddress.swift"
OUTCOME = "SideStore/Intents/CartoucheOutcome.swift"
FETCH = "SideStore/Core/Operations/StandaloneOperations/FetchSourceOperation.swift"
DOWNLOAD = "SideStore/Core/Operations/StandaloneOperations/DownloadAppOperation.swift"
OURS = LAUNCHER / "CartoucheSourceAddresses.swift"
SOURCE = ROOT / "app" / "sidestore-source.json"

IPA = b"the IPA whose signature Cartouche checked"
LIST = json.dumps({"name": "Cartouche", "apps": []}).encode()
PAGE = b"<html><body>Sign in to this network</body></html>"

# What each address answers in each run: for the source, then for the IPA.
# "gives" is the thing itself; a number, that HTTP status, with a page; "page",
# a page in its place; "silent", nothing; "cut", half of it, then the
# connection closes. The Swift program says what each run expects.
RUNS = {
    "firstGives": (("gives", "gives"), ("gives", "gives")),
    "firstSilent": (("silent", "gives"), ("gives", "gives")),
    "firstRefuses": ((503, "gives"), ("gives", "gives")),
    "firstGivesAPage": (("page", "gives"), ("gives", "gives")),
    "ipaSilent": (("gives", "silent"), ("gives", "gives")),
    "ipaRefused": (("gives", 502), ("gives", "gives")),
    "ipaMissing": (("gives", 404), ("gives", "gives")),
    "ipaCut": (("gives", "cut"), ("gives", "gives")),
    "ipaAPage": (("gives", "page"), ("gives", "gives")),
    "ipaAtTheFirstAfterAll": (("silent", "gives"), ("gives", 500)),
    "neither": ((503, 404), (500, 500)),
    "neitherAsTheSecondGaveTheSource": (("silent", 404), ("gives", 500)),
    "cancelled": (("gives", "silent"), ("gives", "gives")),
    "anotherApp": (("gives", 502), ("gives", "gives")),
    "anotherAction": ((503, 502), ("gives", "gives")),
}


class Address(http.server.ThreadingHTTPServer):
    """One of the two addresses, which answers as ANSWERS say, and keeps
    what it was asked for."""

    daemon_threads = True

    def __init__(self, answers):
        super().__init__(("127.0.0.1", 0), Handler)
        self.answers = answers
        self.asked = []
        self.closing = threading.Event()

    @property
    def url(self):
        return f"http://127.0.0.1:{self.server_port}"


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *arguments):
        pass

    def do_GET(self):
        wanted = "ipa" if self.path.endswith(".ipa") else "source"
        self.server.asked.append(f"{wanted} {self.path}")
        answer = self.server.answers[wanted == "ipa"]
        thing = IPA if wanted == "ipa" else LIST
        self.close_connection = True
        if answer == "silent":
            self.server.closing.wait(30)
            return
        status, body = (200, thing) if answer in ("gives", "cut") else (200, PAGE) if answer == "page" else (answer, PAGE)
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body[:len(body) // 2] if answer == "cut" else body)


STAND_INS = r'''
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

#if !canImport(Darwin)
/// Core Foundation's clock, which Linux's Foundation keeps to itself.
typealias CFAbsoluteTime = Double
func CFAbsoluteTimeGetCurrent() -> CFAbsoluteTime { Date().timeIntervalSinceReferenceDate }
#endif

func debugLog(_ message: @autoclosure () -> String) {}

/// The run, the two addresses, and the IPA Cartouche checked.
let arguments = Array(CommandLine.arguments.dropFirst())
let run = arguments[0], firstAddress = arguments[1], secondAddress = arguments[2], checked = arguments[3]

enum OperationError: Error {
    case invalidResponse(reason: String)
    static var cancelled: CancellationError { CancellationError() }
}

enum StoreApp { static let altstoreAppID = "app.cartouche" }

/// How long the first address may say nothing as it gives the source.
enum AppConstants { enum Sources { static let fetchTimeout: TimeInterval = 1 } }

/// SideStore knows a source by its address.
enum Source {
    static let altStoreIdentifier = firstAddress + "/sidestore-source.json"
    static func sourceID(from url: URL) throws -> String { url.absoluteString }
}

struct Carried { let infoDictionary: [String: Any]? }

extension Bundle {
    enum Info {
        static var activeBundle: Carried { Carried(infoDictionary: ["CartoucheSecondSourceURL": secondAddress + "/updates.json"]) }
    }
}

/// The version whose IPA Cartouche checked (CartoucheExpectedUpdate), with
/// the IPA itself for its SHA-256.
struct CartoucheExpectedUpdate: Sendable {
    enum Refusal: Error { case unexpectedFile }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var underWay: CartoucheExpectedUpdate?
    static var current: CartoucheExpectedUpdate? {
        get { lock.lock(); defer { lock.unlock() }; return underWay }
        set { lock.lock(); underWay = newValue; lock.unlock() }
    }
    func check(ipaAt url: URL) throws {
        guard try String(contentsOf: url, encoding: .utf8) == checked else { throw Refusal.unexpectedFile }
    }
}

final class FetchSourceOperation: @unchecked Sendable {
    let sourceURL: URL
    let session = URLSession.shared
    weak var dataTask: URLSessionDataTask?

    init(sourceURL: URL) { self.sourceURL = sourceURL }

    func execute() async throws -> (Data, URLResponse) {
FETCH_REQUEST
        return (data, response)
    }

FETCH_FUNCTIONS
}

final class DownloadAppOperation: @unchecked Sendable {
    let bundleIdentifier: String
    let progress = Progress(totalUnitCount: 100)
    var isCancelled = false
    var activeDownloadTask: URLSessionDownloadTask?

    init(bundleIdentifier: String) { self.bundleIdentifier = bundleIdentifier }

    func setProgress(_ percent: Int64) { progress.completedUnitCount = percent }

    func cancel() {
        isCancelled = true
        activeDownloadTask?.cancel()
    }

DOWNLOAD_FUNCTIONS
}

DOWNLOAD_DELEGATE
'''

CHECKS = r'''
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

func expect(_ condition: Bool, _ what: String) {
    if !condition {
        print("FAILED: \(what)")
        exit(1)
    }
}

/// What the action ends with: what it downloaded, or its error.
enum End { case installed(String), failed(Error) }

/// Update Cartouche, as far as the IPA: it reads the source, goes on with
/// what SideStore last read of it when it cannot, and downloads the IPA.
func action(bundleIdentifier: String = StoreApp.altstoreAppID, whileDownloading: ((DownloadAppOperation) -> Void)? = nil) async -> (source: Bool, end: End) {
    let source = FetchSourceOperation(sourceURL: URL(string: firstAddress + "/sidestore-source.json")!)
    let read = (try? await source.execute()) != nil
    let download = DownloadAppOperation(bundleIdentifier: bundleIdentifier)
    whileDownloading?(download)
    do {
        let file = try await download.downloadFileAtEitherAddress(from: URL(string: firstAddress + "/cartouche-app/Cartouche/releases/download/v9.9.9/Cartouche-9.9.9.ipa")!)
        defer { try? FileManager.default.removeItem(at: file) }
        return (read, .installed(try String(contentsOf: file, encoding: .utf8)))
    } catch {
        return (read, .failed(error))
    }
}

func expectInstalled(_ end: End, _ what: String) {
    if case .installed(checked) = end { return }
    expect(false, "\(what): \(end)")
}

if run != "anotherAction" { CartoucheExpectedUpdate.current = CartoucheExpectedUpdate() }
let answer: CartoucheSecondAddress.Answer?
switch run {
case "firstGives":
    let (source, end) = await action()
    expect(source, "the source was not read")
    expectInstalled(end, "the IPA at the first address")
    answer = nil
case "neither":
    let (source, end) = await action()
    expect(!source, "a source from nowhere")
    if case .failed(let error as CocoaError) = end, error.code == .fileNoSuchFile {} else { expect(false, "neither gives the first's error, not \(end)") }
    answer = .neither
case "neitherAsTheSecondGaveTheSource":
    let (source, end) = await action()
    expect(source, "the second did not give the source")
    if case .failed(let error as CocoaError) = end, error.code == .fileNoSuchFile {} else { expect(false, "neither gives the first's error, not \(end)") }
    answer = .neither
case "cancelled":
    let (source, end) = await action { download in
        Task {
            try await Task.sleep(nanoseconds: 300_000_000)
            download.cancel()
        }
    }
    expect(source, "the source was not read")
    if case .failed(let error) = end, (error as NSError).code == NSURLErrorCancelled || error is CancellationError {} else { expect(false, "cancelled: \(end)") }
    answer = nil
case "anotherApp":
    let (source, end) = await action(bundleIdentifier: "another.app")
    expect(source, "the source was not read")
    if case .failed(let error as URLError) = end, error.code == .badServerResponse {} else { expect(false, "another app's download: \(end)") }
    answer = nil
case "anotherAction":
    // SideStore's own answer to a fetch that is not an action's: whatever
    // the server gave, an HTTP error's page too.
    let (source, end) = await action()
    expect(source, "SideStore's own fetch changed")
    if case .failed(let error as URLError) = end, error.code == .badServerResponse {} else { expect(false, "another action's download: \(end)") }
    answer = nil
default:
    let (source, end) = await action()
    expect(source, "the second did not give the source")
    expectInstalled(end, run)
    answer = .second
}
expect(CartoucheSecondAddress.answer == answer, "what the action leaves of the second address: \(String(describing: CartoucheSecondAddress.answer))")

// Each release's IPA, at the second address, beside the source.
let second = CartoucheSecondAddress(info: ["CartoucheSecondSourceURL": secondAddress + "/updates.json"])!
for pair in arguments.dropFirst(4) {
    let parts = pair.split(separator: " ").map(String.init)
    expect(second.ipa(URL(string: parts[0])!)?.absoluteString == secondAddress + parts[1], "\(parts[0]) at \(String(describing: second.ipa(URL(string: parts[0])!)))")
}
for other in ["/a/b/archive/v9.9.9.zip", "/a/b/releases/download/v9.9.9", "/a/b/releases/download/v9.9.9/x/y.ipa"] {
    expect(second.ipa(URL(string: firstAddress + other)!) == nil, "\(other) is no IPA of a release")
}

// What no other address would change, and what one may.
func error(_ domain: String, _ code: Int) -> NSError { NSError(domain: domain, code: code) }
for own in [error(NSURLErrorDomain, NSURLErrorNotConnectedToInternet), error(NSURLErrorDomain, NSURLErrorCannotWriteToFile),
            error(NSCocoaErrorDomain, NSFileWriteOutOfSpaceError), error(NSPOSIXErrorDomain, Int(ENOSPC)), error(NSURLErrorDomain, NSURLErrorCancelled)] {
    expect(!CartoucheSecondAddress.otherMayAnswer(after: own), "\(own) has the other address asked")
}
expect(!CartoucheSecondAddress.otherMayAnswer(after: CancellationError()), "a cancelled action goes on")
for its in [NSURLErrorTimedOut, NSURLErrorSecureConnectionFailed, NSURLErrorResourceUnavailable, NSURLErrorNetworkConnectionLost, NSURLErrorCannotFindHost] {
    expect(CartoucheSecondAddress.otherMayAnswer(after: error(NSURLErrorDomain, its)), "\(its) ends the reading")
}
print("Second address passed: \(run)")
'''


class SideStoreSecondAddressTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.second = patched(SECOND)
        cls.fetch = patched(FETCH)
        cls.download = patched(DOWNLOAD)
        cls.outcome = patched(OUTCOME)
        cls.ours = OURS.read_text(encoding="utf-8")

    def test_the_rule_is_cartouches_own(self):
        key = re.search(r'static let key = "(\w+)"', self.second)
        self.assertEqual(key.group(1), re.search(r'static let secondKey = "(\w+)"', self.ours).group(1))
        codes = [set(re.findall(r"NSURLError\w+", re.search(r"static let ownCodes: Set<Int> = \[([^\]]*)\]", text).group(1)))
                 for text in (self.second, self.ours)]
        self.assertEqual(codes[0], codes[1])
        self.assertIn("NSURLErrorNotConnectedToInternet", codes[0])
        for text in (self.second, self.ours):
            self.assertIn('components(separatedBy: "/releases/download/")', text)
            self.assertIn('URL(string: "/releases/" + parts[1], relativeTo: ', text)

    def test_only_cartouches_actions_and_its_own_source_ask_it(self):
        current = block(self.second, "static var current: CartoucheSecondAddress?", "CartoucheSecondAddress.current")
        self.assertIn("guard CartoucheExpectedUpdate.current != nil else { return nil }", current)
        self.assertIn("Bundle.Info.activeBundle.infoDictionary", current)
        fetch = declaration(self.fetch, "private func fetchSourceDataAtEitherAddress(", "the source's fetch")
        self.assertIn("(try? Source.sourceID(from: self.sourceURL)) == Source.altStoreIdentifier", fetch)
        download = declaration(self.download, "private func downloadFileAtEitherAddress(", "the IPA's download")
        self.assertIn("self.bundleIdentifier == StoreApp.altstoreAppID", download)

    def test_sidestore_fetches_and_downloads_with_it(self):
        execute = block(self.fetch, "override func execute(", "FetchSourceOperation.execute")
        self.assertIn("try await self.fetchSourceDataAtEitherAddress(with: request)", execute)
        # The source stays the one SideStore knows by its first address.
        self.assertIn("var request = URLRequest(url: self.sourceURL)", execute)
        self.assertEqual(re.findall(r"decoder\.sourceURL = (.+)", self.fetch), ["self.sourceURL"])
        ipa = block(self.download, "func downloadIPA(from sourceURL: URL)", "DownloadAppOperation.downloadIPA")
        self.assertIn("fileURL = try await downloadFileAtEitherAddress(from: sourceURL)", ipa)

    def test_the_first_address_leaves_time_for_the_second(self):
        # The last one asked has iOS's own 60 seconds for the IPA.
        for name, least, most in (("sourcePatience", 10, 30), ("downloadPatience", 10, 30)):
            found = re.search(rf"static let {name}: TimeInterval = ([\d.]+)", self.second)
            self.assertIsNotNone(found, name)
            self.assertTrue(least <= float(found.group(1)) <= most, name)

    def test_each_action_leaves_what_became_of_it(self):
        start = block(self.outcome, "init(action: Action)", "CartoucheOutcome.init")
        self.assertIn("CartoucheSecondAddress.answer = nil", start)
        save = block(self.outcome, "func save(", "CartoucheOutcome.save")
        self.assertIn('outcome["address"] = answer.rawValue', save)
        # The second address's host, by a name, never the address.
        host = re.search(r"^CARTOUCHE_SIDESTORE_SECOND_SOURCE_URL=https://([^/\s]+)/", (ROOT / "app" / "config.env").read_text(encoding="utf-8"), re.M)
        kinds = dict((domain, kind) for domains, kind in re.findall(r'if ((?:within\("[\w.]+"\)(?: \|\| )?)+) \{ return "(\w+)" \}',
                                                                      block(self.outcome, "static func hostKind(", "CartoucheOutcome.hostKind"))
                     for domain in re.findall(r'within\("([\w.]+)"\)', domains))
        named = [kind for domain, kind in kinds.items() if host.group(1) == domain or host.group(1).endswith("." + domain)]
        self.assertEqual(named, ["cartouche"])

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_second_address_gives_what_the_first_does_not(self):
        # Seconds, not the ones a slow network needs, and this computer's
        # servers, which have no certificate.
        second = self.second.replace('"https"', '"http"')
        for name in ("sourcePatience", "downloadPatience"):
            second, found = re.subn(rf"static let {name}: TimeInterval = [\d.]+", f"static let {name}: TimeInterval = 1", second)
            self.assertEqual(found, 1, f"CartoucheSecondAddress.{name} not found")
        fetch = "\n\n".join(declaration(self.fetch, opening, opening) for opening in
                            ("private func fetchSourceDataAtEitherAddress(", "private func fetchSourceData(with request: URLRequest)"))
        download = "\n\n".join(declaration(self.download, opening, opening) for opening in
                               ("private func downloadFileAtEitherAddress(", "func downloadFile(from downloadURL: URL"))
        delegate = declaration(self.download, "private final class DownloadProgressDelegate", "DownloadProgressDelegate")
        # The source's request, as SideStore's operation makes it.
        request = re.search(r"^ +var request = URLRequest\(url: self\.sourceURL\)\n.*?^ +let \(data, response\) = [^\n]+", self.fetch, re.M | re.S)
        self.assertIsNotNone(request, "FetchSourceOperation's request not found")
        stand_ins = STAND_INS
        for name, text in (("FETCH_REQUEST", request.group(0)), ("FETCH_FUNCTIONS", fetch), ("DOWNLOAD_FUNCTIONS", download), ("DOWNLOAD_DELEGATE", delegate)):
            stand_ins = stand_ins.replace(name, text.replace("private func ", "func ").replace("private final class ", "final class "))
        networking = "import Foundation\n#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\n"
        self.assertEqual(second.count("import Foundation\n"), 1)
        # Every IPA the source lists, where the second address has it.
        releases = [version["downloadURL"] for app in json.loads(SOURCE.read_text(encoding="utf-8"))["apps"] for version in app["versions"]]
        self.assertTrue(releases)
        pairs = [f"{url.replace('https://', 'http://')} /releases/" + url.split("/releases/download/")[1] for url in releases]
        environment = {name: value for name, value in os.environ.items() if not name.lower().endswith("_proxy")}

        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            files = {
                "CartoucheSecondAddress.swift": second.replace("import Foundation\n", networking),
                "StandIns.swift": stand_ins,
                "main.swift": CHECKS,
            }
            for name, text in files.items():
                (folder / name).write_text(text, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-module-name", "SecondAddress", *(str(folder / name) for name in files),
                "-o", str(folder / "checks"), "-module-cache-path", str(folder / "cache"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)

            def play(name):
                first, other = (Address(answers) for answers in RUNS[name])
                for address in (first, other):
                    threading.Thread(target=address.serve_forever, daemon=True).start()
                try:
                    ran = subprocess.run([str(folder / "checks"), name, first.url, other.url, IPA.decode(), *pairs],
                                         capture_output=True, text=True, timeout=60, env=environment)
                finally:
                    for address in (first, other):
                        address.closing.set()
                        address.shutdown()
                        address.server_close()
                return ran, [ask.split()[0] for ask in first.asked], other.asked

            # All at once: each mostly waits.
            with ThreadPoolExecutor(len(RUNS)) as pool:
                played = dict(zip(RUNS, pool.map(play, RUNS)))
        # What each address was asked, in order.
        source, ipa = "source /updates.json", "ipa /releases/v9.9.9/Cartouche-9.9.9.ipa"
        asked = {
            "firstGives": (["source", "ipa"], []),
            "firstSilent": (["source"], [source, ipa]),
            "firstRefuses": (["source"], [source, ipa]),
            "firstGivesAPage": (["source"], [source, ipa]),
            "ipaSilent": (["source", "ipa"], [ipa]),
            "ipaRefused": (["source", "ipa"], [ipa]),
            "ipaMissing": (["source", "ipa"], [ipa]),
            "ipaCut": (["source", "ipa"], [ipa]),
            "ipaAPage": (["source", "ipa"], [ipa]),
            "ipaAtTheFirstAfterAll": (["source", "ipa"], [source, ipa]),
            "neither": (["source", "ipa"], [source, ipa]),
            "neitherAsTheSecondGaveTheSource": (["source", "ipa"], [source, ipa]),
            "cancelled": (["source", "ipa"], []),
            "anotherApp": (["source", "ipa"], []),
            "anotherAction": (["source", "ipa"], []),
        }
        self.assertEqual(set(asked), set(RUNS))
        for name, (ran, *found) in played.items():
            with self.subTest(run=name):
                self.assertEqual(ran.returncode, 0, ran.stdout + ran.stderr)
                self.assertIn(f"Second address passed: {name}", ran.stdout)
                self.assertEqual(tuple(found), asked[name])


if __name__ == "__main__":
    unittest.main()
