"""Checks the questions iOS asks before a game first uses Bluetooth, for the
player's Switch 2 controllers (nxnative's DM_SW2, on the iPhone and the iPad
since its commit 479e440b of 27 November 2026), or the microphone (its
DM_MIC, there since its commit 384f7c91 of 27 December 2026), and before a
picture first goes to Photos, a screenshot the player takes in a game (nxnative's Take
Screenshot and a controller's Capture button, since its commit dc9d8284) or
a picture of a game's album Cartouche saves (decision 186): Cartouche's
words, in the player's language, in the app a game runs in in Cartouche's
place and in LiveProcess, where it runs behind the console
(app/scripts/game_questions.py, which app/scripts/package.sh runs). Up to
Cartouche 0.17.0 both said LiveContainer's words for Bluetooth, in English:
"The guest app is requesting for this permission."; LiveProcess still said
them for Photos in Cartouche 0.20.0, and both for the microphone up to
0.26.0.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import importlib.util
import io
import json
import plistlib
import re
import shutil
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "app" / "scripts" / "game_questions.py"
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
LIVECONTAINER = ROOT / "app" / "LiveContainer"

spec = importlib.util.spec_from_file_location("game_questions", SCRIPT)
question = importlib.util.module_from_spec(spec)
spec.loader.exec_module(question)

GUEST = "The guest app is requesting for this permission."
BLUETOOTH = "NSBluetoothAlwaysUsageDescription"
MICROPHONE = "NSMicrophoneUsageDescription"
PHOTOS = "NSPhotoLibraryAddUsageDescription"
QUESTIONS = (BLUETOOTH, MICROPHONE, PHOTOS)


def read(path: Path) -> dict:
    return plistlib.loads(path.read_bytes())


class GameQuestionsTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.app = Path(self.folder.name) / "LiveContainer.app"
        # As Xcode builds LiveContainer's app: its words in both
        # Info.plists, and Cartouche's name in each localization of the app,
        # in binary property lists as Xcode writes them, none in LiveProcess.
        self.app.mkdir()
        (self.app / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleDevelopmentRegion": "en", "CFBundleDisplayName": "LiveContainer",
            **dict.fromkeys(QUESTIONS, GUEST), "NSBluetoothPeripheralUsageDescription": GUEST,
            "NSPhotoLibraryUsageDescription": GUEST}))
        for name in ("en", "fr", "es", "de", "es_419", "fr_CA", "he", "zh_CN"):
            lproj = self.app / f"{name}.lproj"
            lproj.mkdir()
            (lproj / "InfoPlist.strings").write_bytes(plistlib.dumps(
                {"CFBundleDisplayName": "Cartouche", "CFBundleName": "Cartouche"}, fmt=plistlib.FMT_BINARY))
        self.live_process = self.app / "PlugIns" / "LiveProcess.appex"
        self.live_process.mkdir(parents=True)
        (self.live_process / "Info.plist").write_bytes(plistlib.dumps(
            {"CFBundleDevelopmentRegion": "en", **dict.fromkeys(QUESTIONS, GUEST),
             "NSPhotoLibraryUsageDescription": GUEST}))

    def tearDown(self):
        self.folder.cleanup()

    def run_script(self, app: Path) -> int:
        with redirect_stdout(io.StringIO()):
            return question.main([str(app)])

    def test_the_questions_are_bluetooths_the_microphones_and_photos_adding_alone(self):
        self.assertEqual(question.QUESTIONS, QUESTIONS)
        self.assertEqual(sorted(question.WORDS), sorted(QUESTIONS))
        for key, words in question.WORDS.items():
            with self.subTest(key=key):
                self.assertEqual(sorted(words), ["de", "en", "es", "fr"])
                self.assertEqual(len(set(words.values())), 4, "each language its own words")
                self.assertNotIn(GUEST, words.values())

    def test_the_app_asks_in_cartouches_words_in_each_of_its_languages(self):
        self.assertEqual(self.run_script(self.app), 0)
        info = read(self.app / "Info.plist")
        said = {lproj.name: read(lproj / "InfoPlist.strings") for lproj in self.app.glob("*.lproj")}
        for key in QUESTIONS:
            with self.subTest(key=key):
                words = question.WORDS[key]
                self.assertEqual(info[key], words["en"])
                self.assertEqual({name: table[key] for name, table in said.items()}, {
                    "en.lproj": words["en"], "fr.lproj": words["fr"], "es.lproj": words["es"],
                    "de.lproj": words["de"], "es_419.lproj": words["es"], "fr_CA.lproj": words["fr"],
                    "he.lproj": words["en"], "zh_CN.lproj": words["en"]})
        # Its name stays, in the format the file had.
        for name, table in said.items():
            self.assertEqual(table["CFBundleDisplayName"], "Cartouche", name)
            self.assertTrue((self.app / name / "InfoPlist.strings").read_bytes().startswith(b"bplist"), name)

    def test_a_game_behind_the_console_asks_in_cartouches_words_too(self):
        self.assertEqual(self.run_script(self.app), 0)
        info = read(self.live_process / "Info.plist")
        made = sorted(lproj.name for lproj in self.live_process.glob("*.lproj"))
        self.assertEqual(made, ["de.lproj", "en.lproj", "es.lproj", "fr.lproj"])
        for key in QUESTIONS:
            with self.subTest(key=key):
                self.assertEqual(info[key], question.WORDS[key]["en"])
        for name in made:
            language = name[: -len(".lproj")]
            self.assertEqual(read(self.live_process / name / "InfoPlist.strings"),
                             {key: question.WORDS[key][language] for key in QUESTIONS})

    def test_no_word_of_a_guest_app_is_left_for_any_of_them(self):
        self.run_script(self.app)
        for path in [self.app / "Info.plist", self.live_process / "Info.plist", *self.app.rglob("InfoPlist.strings")]:
            for key in QUESTIONS:
                with self.subTest(path=path.relative_to(self.app), key=key):
                    self.assertIn(key, read(path))
                    self.assertNotEqual(read(path)[key], GUEST)

    def test_reading_the_library_is_never_asked_in_cartouches_words(self):
        # Cartouche and nxnative's screenshots only add to Photos: the
        # question to read it stays LiveContainer's, in the Info.plists alone.
        self.run_script(self.app)
        for path in [self.app / "Info.plist", self.live_process / "Info.plist"]:
            self.assertEqual(read(path)["NSPhotoLibraryUsageDescription"], GUEST, path)
        for path in self.app.rglob("InfoPlist.strings"):
            self.assertNotIn("NSPhotoLibraryUsageDescription", read(path), path)

    def test_running_it_again_changes_nothing(self):
        self.run_script(self.app)
        first = {path: path.read_bytes() for path in self.app.rglob("*") if path.is_file()}
        self.run_script(self.app)
        self.assertEqual({path: path.read_bytes() for path in self.app.rglob("*") if path.is_file()}, first)

    def test_an_app_without_liveprocess(self):
        shutil.rmtree(self.app / "PlugIns")
        self.assertEqual(self.run_script(self.app), 0)
        for key in QUESTIONS:
            self.assertEqual(read(self.app / "Info.plist")[key], question.WORDS[key]["en"])

    def test_no_app(self):
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            self.assertEqual(question.main([str(Path(self.folder.name) / "nothing")]), 2)

    def test_the_words_name_the_setting_as_its_page_does(self):
        catalog = json.loads((ROOT / "launcher" / "Sources" / "Cartouche.xcstrings").read_text(encoding="utf-8"))
        for key, setting in ((BLUETOOTH, "setting.switch2"), (MICROPHONE, "setting.microphone")):
            names = {language: said["stringUnit"]["value"]
                     for language, said in catalog["strings"][setting]["localizations"].items()}
            for language, text in question.WORDS[key].items():
                self.assertIn(names[language], text, (key, language))
            # French spacing: no-break spaces inside the quotes.
            self.assertIn(f"«\u00a0{names['fr']}\u00a0»", question.WORDS[key]["fr"])

    def test_package_sh_runs_it_on_the_app(self):
        package = PACKAGE.read_text(encoding="utf-8")
        self.assertIn('python3 "$HERE/game_questions.py" "$APP"', package)
        # After the app's names, which the localizations' files get first,
        # and before the app is zipped.
        self.assertLess(package.index("named $NAME in $LOCALIZATIONS localizations"), package.index("game_questions.py"))
        self.assertLess(package.index("game_questions.py"), package.index('zip -qr "$OUT_IPA" Payload'))
        # The script alone writes these questions: no other words of them
        # in the app, which would come after or before its own.
        for key in QUESTIONS:
            self.assertNotRegex(package, rf"(plutil|\$PB)[^\n]*{key}")

    @unittest.skipUnless((LIVECONTAINER / "LiveContainer" / "Info.plist").is_file(), "needs the LiveContainer submodule")
    def test_livecontainers_own_words_are_the_ones_replaced(self):
        # LiveContainer's Info.plist, which Xcode copies into Cartouche's app.
        info = read(LIVECONTAINER / "LiveContainer" / "Info.plist")
        for key in QUESTIONS:
            self.assertEqual(info[key], GUEST, key)

    @unittest.skipUnless((LIVECONTAINER / "LiveContainer.xcodeproj" / "project.pbxproj").is_file(),
                         "needs the LiveContainer submodule")
    def test_liveprocess_has_livecontainers_words_from_its_build_settings(self):
        # LiveProcess's own Info.plist has none of these questions: Xcode
        # writes them from the LiveProcess target's build settings, in each of
        # its configurations, which is how Cartouche 0.20.0's LiveProcess
        # asked for Photos in LiveContainer's words.
        self.assertNotIn(PHOTOS, read(LIVECONTAINER / "LiveProcess" / "Info.plist"))
        project = (LIVECONTAINER / "LiveContainer.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        configurations = [block for block in re.split(r"\n\t\t[0-9A-F]{24} /\* (?:Debug|Release) \*/ = \{", project)
                          if "INFOPLIST_FILE = LiveProcess/Info.plist;" in block]
        self.assertEqual(len(configurations), 2, "LiveProcess's Debug and Release")
        for block in configurations:
            for key in QUESTIONS:
                self.assertIn(f'INFOPLIST_KEY_{key} = "{GUEST}";', block)


if __name__ == "__main__":
    unittest.main()
