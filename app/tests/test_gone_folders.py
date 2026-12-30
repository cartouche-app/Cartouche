"""Checks that a games folder found gone is tried again later and later,
reported once and asked about once (docs/decisions/234.md):

- the reading of the games folders leaves a folder found gone a moment ago
  alone, but for the first reading since Cartouche opened and the player's
  own; it notes each folder found gone, and one read again;
- the report of a folder gone reaches the measurements the first time, or
  when the player reads the folders, and the report shown stays meanwhile;
  a report made without telling posts nothing for the measurements;
- its cause stays the folder's, whatever iOS's own error under it says;
- what Cartouche keeps of the folders gone stays between its starts, not
  in the gallery's; a folder the player stopped using is forgotten;
- only a folder of Files is asked about, over the console alone, once
  nothing else is over it, after What's new and Cartouche's update, and the
  console takes no input meanwhile; each answer does what it says, and a
  controller answers as for the console's other messages;
- the Mac shares the reading and says why it has no question; the
  measurements' documentation says the single report.

The rule itself, when to try again, report and ask, is tested in Swift
(launcher/Tests/CartoucheCoreTests/CartoucheFolderRetryTests.swift), the
folder chosen again or no longer used in the storage tests
(launcher/StorageTests, GamesFoldersTests), and the question in the
gallery's UI tests (launcher/Gallery/UITests/StorageUITests.swift).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
STORED = SOURCES / "CartoucheStoredGames.swift"
REPORTING = SOURCES / "CartoucheReporting.swift"
QUESTION = SOURCES / "CartoucheGoneFolderQuestion.swift"
GAMES_VIEW = SOURCES / "CartoucheGamesView.swift"
STORAGE = SOURCES / "CartoucheStorage.swift"
PACKAGE = ROOT / "launcher" / "Package.swift"
MAC_SHARED = ROOT / "builder" / "mac" / "Sources" / "CartoucheConsole" / "Shared"
UNSHARED = ROOT / "builder" / "mac" / "console" / "unshared.json"
TELEMETRY = ROOT / "telemetry" / "README.md"
DECISION = ROOT / "docs" / "decisions" / "234.md"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def swift_function(source: str, signature: str) -> str:
    """The body of the Swift function whose declaration holds SIGNATURE,
    on one line or more, up to the closing brace at its own indentation."""
    at = source.find(signature)
    if at < 0:
        raise AssertionError(f"no function {signature}")
    line = source.rfind("\n", 0, at) + 1
    indent = re.match(r" *", source[line:]).group(0)
    body = source.index("{\n", at) + 2
    end = source.find("\n" + indent + "}\n", body)
    if end < 0:
        raise AssertionError(f"no end to the function {signature}")
    return source[body:end]


class ReadingTests(unittest.TestCase):
    def setUp(self) -> None:
        self.stored = read(STORED)
        self.folder = swift_function(self.stored, "private func readFolder(_ server: CartoucheStorageServer")

    def test_a_folder_found_gone_a_moment_ago_waits(self) -> None:
        wait = "if !evenIfOffline && tried.contains(place) && retry.waits(place, at: Date()) {\n"
        self.assertIn(wait, self.folder)
        skipped = self.folder[self.folder.index(wait):]
        self.assertTrue(skipped.startswith(wait + "            return FolderRead(place: place, problem: problems[place])\n"),
                        "a folder left alone keeps its report")
        self.assertLess(self.folder.index(wait), self.folder.index("tried.insert(place)"))
        self.assertLess(self.folder.index("tried.insert(place)"), self.folder.index("CartoucheStorage.connect("))

    def test_both_failures_go_through_the_count_and_a_read_resets_it(self) -> None:
        self.assertNotIn("Self.readFailed(", self.folder)
        self.assertEqual(self.folder.count("failed(place, error, step: "), 2)
        self.assertEqual(self.folder.count("byPlayer: evenIfOffline"), 2)
        # Reached only by a folder that listed: the others returned.
        read_again = self.folder.index("\n        if retry.gone[place] != nil { retry.noteRead(place) }\n")
        self.assertEqual(self.folder.count("return FolderRead(place: place, problem: problem,", 0, read_again), 1)

    def test_a_gone_folder_is_told_once_or_as_the_player_asks(self) -> None:
        failed = swift_function(self.stored, "private func failed(_ place: CartoucheStoragePlace")
        self.assertIn("guard Self.isGone(error) else { return Self.readFailed(error, step: step, facts: facts, telling: true) }",
                      failed)
        self.assertIn("let first = retry.noteGone(place, at: Date())", failed)
        self.assertIn("if !first, !byPlayer, let shown = problems[place] { return shown }", failed)
        self.assertIn("telling: first || byPlayer", failed)
        gone = swift_function(self.stored, "static func isGone(_ error: Error)")
        self.assertIn("error.kind == .folderGone || error.kind == .notThere", gone)
        made = swift_function(self.stored, "private static func readFailed(")
        self.assertIn("inBackground: true, telling: telling", made)

    def test_the_cause_stays_the_folder_whatever_ios_said(self) -> None:
        # iOS's error of a folder gone is any missing file's: the folder's
        # own report keeps it, and the measurements still count the folder.
        folder = read(SOURCES / "CartoucheStorageFolder.swift")
        self.assertIn("throw CartoucheStorageError(.folderGone, CartoucheText.storageFolderGone, underlying: error)", folder)
        error = read(REPORTING)
        error = error[error.index("extension CartoucheStorageError: CartoucheDescribedError {"):]
        error = error[:error.index("\n}\n")]
        self.assertIn("case .folderGone, .notThere: return .storageNotFound", error)
        self.assertIn("var failureCauseIsKnown: Bool { kind == .folderGone }", error)

    def test_a_report_not_told_posts_nothing(self) -> None:
        make = swift_function(read(REPORTING), "static func make(_ origin: CartoucheReport.Origin")
        self.assertRegex(make, r"\n        if telling \{\n            NotificationCenter\.default\.post\(name: reported,")
        self.assertEqual(make.count("NotificationCenter.default.post("), 1)

    def test_what_is_kept_stays_between_starts_but_the_gallerys(self) -> None:
        self.assertRegex(self.stored, r'private static let retryKey = "cartouche\.storage\.goneFolders"')
        kept = self.stored[self.stored.index("private var retry = CartoucheFolderRetry<CartoucheStoragePlace>()"):]
        kept = kept[:kept.index("private static let retryKey")]
        self.assertIn("askAboutGone()", kept)
        self.assertRegex(kept, r"#if !CARTOUCHE_GALLERY\n\s*UserDefaults\.standard\.set\(try\? JSONEncoder\(\)\.encode\(retry\), "
                               r"forKey: Self\.retryKey\)\n\s*#endif")
        start = swift_function(self.stored, "init(settings: CartoucheStorageSettings = .shared)")
        self.assertRegex(start, r"#if !CARTOUCHE_GALLERY\n\s*if let data = UserDefaults\.standard\.data\(forKey: Self\.retryKey\)")
        self.assertLess(start.index("Self.retryKey"), start.index("askAboutGone()"))

    def test_a_folder_no_longer_used_is_forgotten(self) -> None:
        reading = swift_function(self.stored, "private func read(evenIfOffline: Bool, only some:")
        self.assertIn("if retry.gone.keys.contains(where: { !folders.contains($0) }) { retry.keep(only: folders) }", reading)


class QuestionTests(unittest.TestCase):
    def test_only_a_folder_of_files_is_asked_about(self) -> None:
        ask = swift_function(read(STORED), "private func askAboutGone()")
        self.assertIn("settings.gamesFolders.all.filter { settings.server($0.server)?.kind == .folder }", ask)
        self.assertIn("retry.toAsk(among: folders)", ask)

    def test_the_question_waits_for_the_console_alone(self) -> None:
        view = read(GAMES_VIEW)
        self.assertIn("free: onlyConsole && !showsWhatsNew && !showsUpdate, reportCopied: $reportCopied))", view)
        for name in ("private var nothingOverConsole: Bool", "private var onlyConsole: Bool"):
            body = view[view.index(name):]
            body = body[:body.index("\n    }\n")]
            self.assertIn("goneFolder == nil && choosingAgain == nil", body, name)

    def test_it_is_asked_once_free(self) -> None:
        question = read(QUESTION)
        ask = swift_function(question, "private func ask()")
        self.assertIn("guard free, asking == nil, choosing == nil, let place = stored.goneToAsk else { return }", ask)
        self.assertLess(ask.index("asking = place"), ask.index("stored.noteAsked(place)"))
        self.assertIn(".onChange(of: stored.goneToAsk, initial: true) { _, _ in ask() }", question)
        self.assertIn(".onChange(of: free) { _, _ in ask() }", question)

    def test_each_answer_does_what_it_says(self) -> None:
        question = read(QUESTION)
        self.assertIn("Button(CartoucheText.goneFolderChoose) { choosing = place }", question)
        self.assertRegex(question, r"Button\(CartoucheText\.storageStopUsing, role: \.destructive\) \{\n"
                                   r"\s*CartoucheStorageSettings\.shared\.stopUsingGone\(place\)\n\s*stored\.refresh\(\)")
        self.assertIn("Button(CartoucheText.reportCopy) { copy(report) }", question)
        self.assertIn("Button(CartoucheText.goneFolderLater, role: .cancel) {}", question)
        picked = swift_function(question, "static func chooseAgain(_ place: CartoucheStoragePlace, _ url: URL)")
        self.assertIn("CartoucheFolder.bookmark(of: url)", picked)
        self.assertIn("CartoucheStorageSettings.shared.chooseAgain(place, bookmark: bookmark,", picked)
        self.assertIn("await CartoucheStoredGames.shared.reload()", picked)
        copy = swift_function(question, "private func copy(_ report: CartoucheReport)")
        self.assertIn("CartoucheReports.copy(report)", copy)
        self.assertIn("reportCopied = true", copy)

    def test_the_folder_gone_goes_unless_another_place_is_there(self) -> None:
        storage = read(STORAGE)
        forget = swift_function(storage, "private func forgetGone(_ id: UUID)")
        self.assertIn("gone.kind == .folder", forget)
        self.assertIn("!gamesFolders.all.contains(where: { $0.server == id })", forget)
        self.assertIn("!places.values.contains(where: { $0.server == id })", forget)
        self.assertIn("forgetGone(place.server)", swift_function(storage, "func chooseAgain(_ place: CartoucheStoragePlace"))
        self.assertIn("forgetGone(place.server)", swift_function(storage, "func stopUsingGone(_ place: CartoucheStoragePlace)"))

    def test_a_controller_answers_it(self) -> None:
        question = read(QUESTION)
        inputs = question[question.index(".onReceive(CartoucheGamepad.shared.inputs) { input in"):]
        inputs = inputs[:inputs.index("\n    }\n")]
        self.assertIn("if input == .b { choosing = nil }", inputs)
        self.assertRegex(inputs, r"case \.a, \.b:\n\s*break\n\s*case \.y:\n\s*guard let report = stored\.problems\[place\] "
                                 r"else \{ return \}\n\s*copy\(report\)\n\s*default:\n\s*return")
        self.assertIn("DispatchQueue.main.async { asking = nil }", inputs)


class SharingTests(unittest.TestCase):
    def test_the_rule_is_built_and_tested_and_the_mac_shares_it(self) -> None:
        self.assertIn('"CartoucheFolderRetry.swift",', read(PACKAGE))
        shared = MAC_SHARED / "CartoucheFolderRetry.swift"
        self.assertTrue(shared.is_symlink())
        self.assertEqual(shared.resolve(), (SOURCES / "CartoucheFolderRetry.swift").resolve())

    def test_the_mac_says_why_it_asks_nothing(self) -> None:
        files = json.loads(read(UNSHARED))["files"]
        for name in ("CartoucheGoneFolderQuestion.swift", "CartoucheTextGoneFolder.swift"):
            self.assertEqual(files[name]["kind"], "iphone", name)
        self.assertIn("no folder of Files", files["CartoucheGoneFolderQuestion.swift"]["why"])

    def test_the_documentation_says_it(self) -> None:
        row = next(line for line in read(TELEMETRY).splitlines() if line.startswith("| `error` |"))
        self.assertIn("the first time only, until it reads again", row)
        self.assertIn("decision 234", row)
        decision = read(DECISION)
        for words in ("a minute", "ten minutes", "an hour", "**Choose it again**", "**Stop using this folder**", "**Later**"):
            self.assertIn(words, decision)


if __name__ == "__main__":
    unittest.main()
