"""Checks that a file chosen for a game that is no IPA says what it is, and
what to do with it (decision 260).

The Files picker took IPAs alone for a game, and showed every other file
greyed out: a player with only the copy of their game, a .nsp or a .xci,
could tap nothing and was told nothing. Opened with Cartouche from another
app, the same file showed nothing at all. The picker takes any file, and the
message of the install says that it is a copy of a game, an archive that
holds an IPA, or neither, with How to get a game when the player has no IPA
there yet.

The install's code and the console's need LiveContainer and UIKit, which
only the Mac CI builds: this test reads them, as test_game_files_choice.py
does. What each file is taken for has tests of its own
(launcher/Tests/CartoucheCoreTests/CartoucheImportedFileTests.swift), and
the UI tests of ImportUITests pick one, and open one from another app, in
the gallery.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
BUILDER = ROOT / "builder" / "cartouche_builder"


def read(name: str) -> str:
    return (SOURCES / name).read_text(encoding="utf-8")


class ImportedFileTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.file = read("CartoucheImportedFile.swift")
        cls.picker = read("CartoucheImportPicker.swift")
        cls.actions = read("CartoucheGameActions.swift")
        cls.install = read("CartoucheGameInstallFile.swift")
        cls.types = read("CartoucheGameActionTypes.swift")
        cls.games = read("CartoucheGamesView.swift")
        cls.setup = read("CartoucheSetup.swift")

    @staticmethod
    def body(source: str, signature: str) -> str:
        start = source.find(signature)
        if start == -1:
            raise AssertionError("not found: " + signature)
        return source[start:source.find("\n    }\n", start)]

    def in_order(self, text: str, *parts: str) -> None:
        """Each of PARTS is in TEXT, one after the other."""
        at = 0
        for part in parts:
            found = text.find(part, at)
            self.assertNotEqual(found, -1, f"{part!r} is not there, or not in its place")
            at = found + len(part)

    def test_the_picker_greys_out_no_file_for_a_game(self):
        self.assertIn("case .home, .sheet, .guide: return [.ipa, .data]", self.picker)

    def test_a_copy_of_a_game_is_what_the_builder_takes(self):
        copies = re.search(r"static let copies: Set<String> = \[(.*?)\]", self.file).group(1)
        identify = (BUILDER / "identify.py").read_text(encoding="utf-8")
        packages = re.search(r"^PACKAGE_SUFFIXES = \((.*?)\)$", identify, re.M).group(1)
        nup = re.search(r'^NUP_SUFFIX = "(.*?)"$', identify, re.M).group(1)
        self.assertEqual(sorted(re.findall(r'"(\w+)"', copies)),
                         sorted(suffix.lstrip(".") for suffix in re.findall(r'"(\.\w+)"', packages) + [nup]))
        # A dump's program, as the Builder finds it.
        self.assertIn('path.suffix(2) == ["exefs", "main"]', self.file)
        self.assertIn(r"exefs/main$", (BUILDER / "cheats.py").read_text(encoding="utf-8"))

    def test_each_kind_has_the_same_name_in_the_measurements(self):
        kinds = re.findall(r"^    case (\w+)$", self.file, re.M)
        self.assertEqual(kinds, ["gameCopy", "packedIPA", "notAnIPA"])
        self.assertIn("case gameCopy, packedIPA, notAnIPA\n", self.types)
        for kind in kinds:
            with self.subTest(kind=kind):
                self.assertIn(f"case .{kind}: kind = .{kind}\n", self.types)
        # And a cause of their own, as nothing went wrong in Cartouche.
        self.assertIn("case .gameCopy, .packedIPA, .notAnIPA: return .notAnIPA\n", self.types)

    def test_a_copy_of_a_game_is_told_before_anything_of_it_is_read(self):
        install = self.body(self.install, "    func install(_ url: URL, gameFiles chosen: URL? = nil, asked: Bool = false)")
        self.in_order(install, "CartoucheImportedFile(name: url.lastPathComponent)", "refuse(url,",
                      "CartoucheDevice.supportsBCTextureCompression", "startAccessingSecurityScopedResource()",
                      "bcConversion(ofIPA: url)")

    def test_any_other_is_told_before_the_question_about_the_gpu_and_before_anything_is_unpacked(self):
        install = self.body(self.install, "    func install(_ url: URL, gameFiles chosen: URL? = nil, asked: Bool = false)")
        self.in_order(install, "bcConversion(ofIPA: url)", "read.refusal { return refuse(url, refusal) }",
                      "install(url, converted: read.apis")
        entries = self.body(self.install, "    nonisolated private static func entries(of source: CartoucheByteSource, name: String)")
        self.in_order(entries, "CartoucheZip.entries(of: source)", "CartoucheImportedFile(entries: entries)", "throw")
        started = self.body(self.install, "    private func install(_ url: URL, converted:")
        self.in_order(started, "Self.entries(of: source, name: url.lastPathComponent)", "planLocalGameFiles(")
        self.assertEqual(self.install.count("CartoucheZip.entries(of: source)"), 1, "an archive read without asking what it holds")

    def test_the_message_offers_the_guide_to_a_player_with_no_ipa(self):
        fail = self.body(self.actions, "    func fail(")
        self.assertIn("leadsToGuide: (error as? CartoucheInstallError)?.leadsToGuide == true", fail)
        self.assertIn("if notice.leadsToGuide {\n"
                      "                Button(CartoucheText.howToGetGame) { openGuide() }", self.games)
        guide = self.body(self.games, "    private func openGuide()")
        self.in_order(guide, "CartoucheOffer.howToGetGame.tapped(at: .message)", "actions.notice = nil", "showingGuide = true")

    def test_a_file_opened_from_another_app_is_installed_once_nothing_is_over_the_console(self):
        self.assertIn("CartoucheImportedFile.isForAGame(url.lastPathComponent)",
                      self.body(self.actions, "    nonisolated static func takes(_ url: URL)"))
        opened = self.body(self.setup, "    static func openedFile(_ url: URL) -> Bool")
        self.in_order(opened, "CartoucheGameActions.takes(url)", "CartoucheGameActions.shared.open(url)")
        self.assertNotIn(".install(", opened)
        # As Cartouche opens or since, and once the Files picker has closed.
        self.assertIn(".onChange(of: actions.openedFiles.waiting.last, initial: true) { _, _ in\n            takeOpenedFile()",
                      self.games)
        self.assertIn(".onChange(of: importPicker.isShowing) { _, _ in\n            takeShortcut()\n            takeOpenedFile()",
                      self.games)
        take = self.body(self.games, "    private func takeOpenedFile()")
        self.in_order(take, "!importPicker.isShowing", "actions.showConsole()", "clearConsole { actions.installOpenedFile() }")
        clear = self.body(self.games, "    private func clearConsole(then next: @escaping () -> Void)")
        self.in_order(clear, "sheetID = nil", "showingGuide = false", "actions.notice = nil", "asyncAfter(deadline: .now() + 0.6")

    def test_a_file_opened_while_a_game_installs_comes_after_it(self):
        """It was forgotten without a word."""
        self.assertIn("mutating func add(_ url: URL, installing: Bool)", self.file)
        self.assertIn("openedFiles.add(url, installing: work != nil)", self.body(self.install, "    func open(_ url: URL)"))
        self.assertIn("guard work == nil, notice == nil, let url = openedFiles.next() else { return }",
                      self.body(self.install, "    func installOpenedFile()"))
        # What is on screen stays meanwhile, and its turn comes once the
        # install is over and its message closed.
        take = self.body(self.games, "    private func takeOpenedFile()")
        self.in_order(take, "guard !actions.openedFiles.waiting.isEmpty, actions.work == nil", "clearConsole")
        self.assertIn(".onChange(of: actions.work == nil && actions.notice == nil) { _, free in\n"
                      "            if free { takeOpenedFile() }", self.games)

    def test_the_sheet_a_file_was_picked_from_closes_before_the_message(self):
        copy = self.body(self.games, "    private func importCopy(_ url: URL)")
        self.in_order(copy, "sheetID != nil || showingGuide", "sheetID = nil", "showingGuide = false",
                      "asyncAfter(deadline: .now() + (sheetWasOpen ? 0.6 : 0)) { actions.install(url) }")


if __name__ == "__main__":
    unittest.main()
