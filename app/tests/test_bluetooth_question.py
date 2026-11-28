"""Checks the question iOS asks before a game first uses Bluetooth, for the
player's Switch 2 controllers (nxnative's DM_SW2, on the iPhone and the iPad
since its commit 479e440b of 27 November 2026): Cartouche's words, in the
player's language, in the app a game runs in in Cartouche's place and in
LiveProcess, where it runs behind the console (app/scripts/bluetooth_question.py,
which app/scripts/package.sh runs). Up to Cartouche 0.17.0 both said
LiveContainer's words, in English: "The guest app is requesting for this
permission."

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import importlib.util
import io
import json
import plistlib
import shutil
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "app" / "scripts" / "bluetooth_question.py"
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
LIVECONTAINER = ROOT / "app" / "LiveContainer"

spec = importlib.util.spec_from_file_location("bluetooth_question", SCRIPT)
question = importlib.util.module_from_spec(spec)
spec.loader.exec_module(question)

GUEST = "The guest app is requesting for this permission."


def read(path: Path) -> dict:
    return plistlib.loads(path.read_bytes())


class BluetoothQuestionTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.app = Path(self.folder.name) / "LiveContainer.app"
        # As Cartouche 0.17.0's IPA has them: LiveContainer's words in both
        # Info.plists, Cartouche's name in each localization of the app, in
        # binary property lists as Xcode writes them, none in LiveProcess.
        self.app.mkdir()
        (self.app / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleDevelopmentRegion": "en", "CFBundleDisplayName": "LiveContainer",
            question.KEY: GUEST, "NSBluetoothPeripheralUsageDescription": GUEST}))
        for name in ("en", "fr", "es", "de", "es_419", "he", "zh_CN"):
            lproj = self.app / f"{name}.lproj"
            lproj.mkdir()
            (lproj / "InfoPlist.strings").write_bytes(plistlib.dumps(
                {"CFBundleDisplayName": "Cartouche", "CFBundleName": "Cartouche"}, fmt=plistlib.FMT_BINARY))
        self.live_process = self.app / "PlugIns" / "LiveProcess.appex"
        self.live_process.mkdir(parents=True)
        (self.live_process / "Info.plist").write_bytes(plistlib.dumps({"CFBundleDevelopmentRegion": "en", question.KEY: GUEST}))

    def tearDown(self):
        self.folder.cleanup()

    def run_script(self, app: Path) -> int:
        with redirect_stdout(io.StringIO()):
            return question.main([str(app)])

    def test_the_app_asks_in_cartouches_words_in_each_of_its_languages(self):
        self.assertEqual(self.run_script(self.app), 0)
        self.assertEqual(read(self.app / "Info.plist")[question.KEY], question.WORDS["en"])
        said = {lproj.name: read(lproj / "InfoPlist.strings") for lproj in self.app.glob("*.lproj")}
        self.assertEqual({name: table[question.KEY] for name, table in said.items()}, {
            "en.lproj": question.WORDS["en"], "fr.lproj": question.WORDS["fr"], "es.lproj": question.WORDS["es"],
            "de.lproj": question.WORDS["de"], "es_419.lproj": question.WORDS["es"], "he.lproj": question.WORDS["en"],
            "zh_CN.lproj": question.WORDS["en"]})
        # Its name stays, in the format the file had.
        for name, table in said.items():
            self.assertEqual(table["CFBundleDisplayName"], "Cartouche", name)
            self.assertTrue((self.app / name / "InfoPlist.strings").read_bytes().startswith(b"bplist"), name)

    def test_a_game_behind_the_console_asks_in_cartouches_words_too(self):
        self.assertEqual(self.run_script(self.app), 0)
        self.assertEqual(read(self.live_process / "Info.plist")[question.KEY], question.WORDS["en"])
        made = sorted(lproj.name for lproj in self.live_process.glob("*.lproj"))
        self.assertEqual(made, ["de.lproj", "en.lproj", "es.lproj", "fr.lproj"])
        for name in made:
            self.assertEqual(read(self.live_process / name / "InfoPlist.strings"),
                             {question.KEY: question.WORDS[name[: -len(".lproj")]]})

    def test_no_word_of_a_guest_app_is_left_for_bluetooth(self):
        self.run_script(self.app)
        for path in [self.app / "Info.plist", self.live_process / "Info.plist", *self.app.rglob("InfoPlist.strings")]:
            self.assertNotEqual(read(path).get(question.KEY), GUEST, path)

    def test_an_app_without_liveprocess(self):
        shutil.rmtree(self.app / "PlugIns")
        self.assertEqual(self.run_script(self.app), 0)
        self.assertEqual(read(self.app / "Info.plist")[question.KEY], question.WORDS["en"])

    def test_no_app(self):
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            self.assertEqual(question.main([str(Path(self.folder.name) / "nothing")]), 2)

    def test_the_words_name_the_setting_as_its_page_does(self):
        catalog = json.loads((ROOT / "launcher" / "Sources" / "Cartouche.xcstrings").read_text(encoding="utf-8"))
        names = catalog["strings"]["setting.switch2"]["localizations"]
        for language, text in question.WORDS.items():
            self.assertIn(names[language]["stringUnit"]["value"], text, language)
        # French spacing: no-break spaces inside the quotes.
        self.assertIn("« Manettes Switch 2 »", question.WORDS["fr"])

    def test_package_sh_runs_it_on_the_app(self):
        package = PACKAGE.read_text(encoding="utf-8")
        self.assertIn('python3 "$HERE/bluetooth_question.py" "$APP"', package)
        # After the app's names, which the localizations' files get first,
        # and before the app is zipped.
        self.assertLess(package.index("named $NAME in $LOCALIZATIONS localizations"), package.index("bluetooth_question.py"))
        self.assertLess(package.index("bluetooth_question.py"), package.index('zip -qr "$OUT_IPA" Payload'))

    @unittest.skipUnless((LIVECONTAINER / "LiveContainer" / "Info.plist").is_file(), "needs the LiveContainer submodule")
    def test_livecontainers_own_words_are_the_ones_replaced(self):
        # LiveContainer's Info.plist, which Xcode copies into Cartouche's app.
        self.assertEqual(read(LIVECONTAINER / "LiveContainer" / "Info.plist")[question.KEY], GUEST)


if __name__ == "__main__":
    unittest.main()
