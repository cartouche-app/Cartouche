"""Checks that the message of an install of an IPA built without its game
files offers to choose its romfs.img in Files, and that the install takes
the one chosen (decision 238).

From 20 November to 19 December, 43 copies of Cartouche said 175 times that
an IPA picked in Files had been built without its game files, about four
times each: a file picked in Files comes without its folder, so that
Cartouche could not read the romfs.img beside it, and the message asked to
put the two together in the games folder, which players did not, trying the
same IPA again. The message now offers Choose the romfs.img, which opens
Files, and the install starts again with the image picked, read in place
and checked before anything is unpacked.

The install's code needs LiveContainer and UIKit, which only the Mac CI
builds: this test reads it, as test_install_reads_build.py does. The UI test
ImportUITests.testAnIPAWithoutItsGameFilesTakesTheRomfsChosenFromItsMessage
drives the message, the picker and the install in the gallery.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"


def read(name: str) -> str:
    return (SOURCES / name).read_text(encoding="utf-8")


class GameFilesChoiceTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.actions = read("CartoucheGameActions.swift")
        cls.cloud = read("CartoucheGameInstallCloud.swift")
        cls.install = read("CartoucheGameInstallFile.swift")
        cls.types = read("CartoucheGameActionTypes.swift")
        cls.games = read("CartoucheGamesView.swift")
        cls.picker = read("CartoucheImportPicker.swift")
        cls.notice = read("CartoucheGameWorkView.swift")

    @staticmethod
    def body(source: str, signature: str) -> str:
        start = source.find(signature)
        if start == -1:
            raise AssertionError("not found: " + signature)
        return source[start:source.find("\n    }\n", start)]

    def test_every_game_files_error_names_the_install_to_choose_for(self):
        thrown = re.findall(r"throw CartoucheInstallError\(\.(\w*[gG]ameFiles\w*),(.*?)\)\n", self.install, re.S)
        kinds = sorted({kind for kind, _ in thrown})
        self.assertEqual(kinds, ["chosenGameFilesMismatch", "chosenGameFilesUnreadable", "gameFilesMismatch", "gameFilesMissing"])
        for kind, arguments in thrown:
            with self.subTest(kind=kind):
                self.assertRegex(arguments, r"gameFiles: (install|\.file\(url\))")

    def test_the_message_of_a_failed_install_carries_it(self):
        fail = self.body(self.actions, "    func fail(")
        self.assertIn("gameFiles: Self.gameFiles(of: error)", fail)
        self.assertIn("(error as? CartoucheInstallError)?.gameFiles", self.install)
        self.assertIn("var gameFiles: CartoucheInstallQuestion.Source? = nil", self.notice)
        self.assertIn("var gameFiles: CartoucheInstallQuestion.Source?", self.types)

    def test_a_file_and_a_game_of_the_games_folder_offer_it_and_cartouche_cloud_does_not(self):
        self.assertIn("chosen: chosen, for: .file(url)) { needed in", self.install)
        self.assertIn("chosen: chosen, for: .stored(offered)) { needed in", self.actions)
        cloud = self.body(self.cloud, "    func install(cloud game: CartoucheCloudBuilt")
        self.assertRegex(cloud, r"planGameFiles\(ofIPA: [^)]*\) \{ _ in nil \}")

    def test_the_message_offers_choose_the_romfs_which_opens_files(self):
        self.assertIn("if let install = notice.gameFiles {\n"
                      "                Button(CartoucheText.installGameFilesChoose) { chooseGameFiles(for: install) }", self.games)
        choose = self.body(self.games, "    private func chooseGameFiles(for install: CartoucheInstallQuestion.Source)")
        self.assertIn("importPicker.pick(from: .gameFiles) { image in actions.install(install, gameFiles: image) }", choose)

    def test_the_install_starts_again_with_the_image_chosen_read_in_place(self):
        again = self.body(self.install, "    func install(_ source: CartoucheInstallQuestion.Source, gameFiles image: URL)")
        self.assertIn("case .file(let url): install(url, gameFiles: image, asked: true)", again)
        self.assertIn("case .stored(let game): install(stored: game, gameFiles: image, asked: true)", again)
        plan = self.body(self.install, "    func planGameFiles(")
        self.assertIn("guard let chosen else { return try await image(needed) }", plan)
        self.assertIn("return try Self.open(chosen: chosen, for: install, name: name)", plan)
        # A romfs.img is never copied first, as an IPA: the picker hands the
        # file where it is, and Cartouche keeps its access while it reads it.
        self.assertIn("case .gameFiles: return [.data]", self.picker)
        self.assertIn("var copies: Bool { self == .certificate || self == .profile }", self.picker)
        chosen = self.install[self.install.index("private final class CartoucheChosenFile"):]
        self.assertIn("url.startAccessingSecurityScopedResource()", chosen)
        self.assertIn("deinit {\n        if accessing { url.stopAccessingSecurityScopedResource() }", chosen)


if __name__ == "__main__":
    unittest.main()
