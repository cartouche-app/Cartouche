"""A Unity game built without the sleeps nxnative adds to its loads (unity.py,
decision 270)."""

import json
import os
import shutil
import sys
import unittest
import zipfile
from pathlib import Path

from cartouche_builder import batch, glcapture, romfs, unity
from cartouche_builder import build as builds
from cartouche_builder import config as configs
from cartouche_builder.paths import Paths

from support import HOLLOW, MKW, ODYSSEY, Home, commit, make_dump, make_engine_remote, make_game_image, make_romfs_image

PYTHON = Path(sys.executable)
UNITY, TRANSISTOR, PEACE_WALKER, BATEN_KAITOS, RISK_OF_RAIN = "01008F701C074000", "0100BE500BEA2000", "010099801C4FA000", "0100C07018CA6000", "0100AAA00ACBE000"
# nxnative's table of games, a few of its rows as they are (067a8708, 30
# December 2026), and the first line of the function that puts a thread that
# reads the clock to sleep.
TABLE = """# Games

The **Engine** column names the game's, as its files say it.

| Game | Title ID | Build | SDK | Engine | Graphics | Frame rate patch |
|---|---|---|---|---|---|---|
| [Baten Kaitos I & II HD Remaster](0100C07018CA6000/README.md) | `0100C07018CA6000` | 1.0.3 | 16.2.0 | Unity 2021.3.27f1 IL2CPP (launcher, [Baten Kaitos I](0100C07018CA6001/README.md), [Baten Kaitos II](0100C07018CA6002/README.md)) | NVN | — |
| [METAL GEAR SOLID: Peace Walker - Master Collection Version](010099801C4FA000/README.md) | `010099801C4FA000` | 1.3.0 | 19.3.11 | a launcher (Unity 6000.1.2f1 IL2CPP, FMOD), [Peace Walker HD Edition](010099801C4FA001/README.md) (Konami's PSP/HD engine) | NVN | <!-- frame-rate-note --> [60 fps gameplay target](010099801C4FA001/README.md#frame-rate) |
| [Risk of Rain](0100AAA00ACBE000/README.md) | `0100AAA00ACBE000` | 1.0.3 | 4.5.0 | — | NVN | — |
| [Sonic Superstars](01008F701C074000/README.md) | `01008F701C074000` | 1.1.8 | 16.2.0 | Unity 2021.3.25f1 IL2CPP, CRIWARE, FMOD | NVN | — |
| [Transistor](0100BE500BEA2000/README.md) | `0100BE500BEA2000` | 1.0.2 (Mac opening verified) | 4.5.0 | Supergiant Games' engine on MonoGame, FMOD, Bink 2 | NVN | — |
"""
FUNCTION = "void dm_clock_poll(uint64_t site, const uint64_t *regs) {\n    if (!g_yield_clock || !g_bo_cap) return;\n}\n"
# The same since its commit df21d4ea of 31 December 2026, for the games whose
# profile asks for it alone.
MENDED = """    { const char *e = getenv("DM_CLOCK_POLL"); g_clock_poll = e && *e ? atoi(e) != 0 : DM_GAME_CLOCK_POLL; }
void dm_clock_poll(uint64_t site, const uint64_t *regs) {
    if (!g_clock_poll || !g_yield_clock || !g_bo_cap) return;
}
"""
# Those that let a Unity game load.
LETS_LOAD = {"since 31 December 2026": MENDED, "without the function, as before the 24th": "static int g_yield_clock = 2;\n"}
LANGUAGE = "[20:31:44] game language: en-US (American English)"


class Sleeps(Home):
    """What nxnative's checkout says."""

    def setUp(self):
        super().setUp()
        self.engine = self.tmp / "nxnative"
        for name, text in (("dm/host/hle_thread.c", FUNCTION), ("dm/games/README.md", TABLE)):
            (self.engine / name).parent.mkdir(parents=True, exist_ok=True)
            (self.engine / name).write_text(text)

    def test_the_nxnative_that_puts_a_unity_game_to_sleep(self):
        self.assertTrue(unity.sleeps(self.engine))
        for when, source in LETS_LOAD.items():
            with self.subTest(when):
                (self.engine / "dm/host/hle_thread.c").write_text(source)
                self.assertFalse(unity.sleeps(self.engine))
        self.assertFalse(unity.sleeps(self.tmp / "nothing there"))

    def test_the_engine_nxnative_s_table_names(self):
        for title_id, made_with in ((UNITY, True), (BATEN_KAITOS, True), (TRANSISTOR, False), (PEACE_WALKER, False), (RISK_OF_RAIN, None), (HOLLOW, None)):
            with self.subTest(title_id):
                self.assertIs(unity.named(self.engine, title_id), made_with)
        # A table of another form, or none, says nothing of any game.
        (self.engine / "dm/games/README.md").write_text(TABLE.replace("Engine |", "Made with |"))
        self.assertIsNone(unity.named(self.engine, UNITY))
        self.assertIsNone(unity.named(self.tmp / "nothing there", UNITY))


class Files(Home):
    """What the game's own files say, once nxnative has unpacked them."""

    def setUp(self):
        super().setUp()
        self.image = self.tmp / "extract" / "v65536" / "RomFS.img"

    def made_with(self, *names: str) -> bool | None:
        make_game_image(self.image, list(names))
        return unity.made_with(self.tmp)

    def test_a_game_made_with_unity(self):
        others = ["Data/level0", "Data/resources.assets", "Data/StreamingAssets/aa/catalog.json", "boot.txt"]
        for file in unity.FILES:
            with self.subTest(file):
                self.assertIs(self.made_with(file, *others), True)

    def test_a_game_made_with_something_else(self):
        self.assertIs(self.made_with("arc/data.trpfs"), False)
        self.assertIs(self.made_with("Data/level0", "Data/StreamingAssets/data.unity3d", "globalgamemanagers", "a/Data/globalgamemanagers"), False)
        self.assertIs(self.made_with("Data"), False, "a file of that name")

    def test_files_not_unpacked_yet(self):
        self.assertIsNone(unity.made_with(self.tmp))
        # As it comes, nxnative's image has no index, or not all of it.
        make_game_image(self.image, ["Data/globalgamemanagers"])
        whole = self.image.read_bytes()
        for size in (0, 16, len(whole) - 1):
            self.image.write_bytes(whole[:size])
            self.assertIsNone(unity.made_with(self.tmp))
        self.image.write_bytes(whole)
        self.assertIs(unity.made_with(self.tmp), True)

    def test_what_an_image_holds(self):
        names = [f"Data/StreamingAssets/{n}.bin" for n in range(40)] + ["Data/level0", "été/a.txt", "z"]
        make_game_image(self.image, names)
        self.assertTrue(romfs.is_image(self.image))
        for name in (*names, "Data", "Data/StreamingAssets", "été"):
            self.assertTrue(romfs.holds(self.image, name), name)
        for name in ("", "A", "data", "zz", "z/a", "Data/level", "Data/level00", "Data/level0/a", "Data/StreamingAssets/40.bin", "40.bin"):
            self.assertFalse(romfs.holds(self.image, name), name)
        # nxnative's image of a DLC, of one file.
        make_romfs_image(self.image)
        self.assertEqual((romfs.holds(self.image, "data.bin"), romfs.holds(self.image, "Data")), (True, False))


class Awake(Sleeps):
    """One build, by a stand-in for nxnative that says what it does, and
    reads the environment file last."""

    def setUp(self):
        super().setUp()
        self.work = self.tmp / "work"
        self.notes, self.said, self.given = [], [], []

    def build(self, title_id: str, files: list[str] | None = None, options: list[str] | None = None) -> list[str] | None:
        """The switches of the app built from FILES, None for one built
        without an environment file."""
        def run(on_message, options, switches):
            self.given.append((options, switches))
            on_message("[20:31:07] game profile: guessed")
            if files is not None:
                make_game_image(self.work / "extract" / "v0" / "RomFS.img", files)
            on_message(LANGUAGE)
            on_message("[20:35:02] building the IPA")
            text = Path(options[options.index("--env-file") + 1]).read_text() if "--env-file" in options else None
            return None if text is None else [line for line in text.splitlines() if not line.startswith("#")]

        shutil.rmtree(self.work / "extract", ignore_errors=True)
        return unity.awake(run, title_id, self.work, self.engine, self.notes.append)(self.said.append, options or [], {})

    def test_a_game_nxnative_s_table_has(self):
        self.assertEqual(self.build(UNITY), ["DM_YIELD_CLOCK=0"])
        self.assertEqual(self.notes, [unity.SAID])
        self.assertEqual(self.said.count(f"[RED] {unity.SAID}"), 1)
        # The others are built as they were, whatever their files hold.
        for title_id in (TRANSISTOR, PEACE_WALKER):
            self.assertIsNone(self.build(title_id, ["Data/globalgamemanagers"]))
            self.assertEqual(self.given[-1], ([], {}))
        self.assertEqual(len(self.notes), 1)

    def test_a_game_it_does_not_have(self):
        self.assertEqual(self.build(HOLLOW, ["Data/globalgamemanagers", "Data/level0"]), ["DM_YIELD_CLOCK=0"])
        self.assertEqual(self.notes, [unity.SAID])
        # Said once the files are there, before what nxnative says next.
        self.assertEqual(self.said[1:3], [f"[RED] {unity.SAID}", LANGUAGE])

    def test_one_that_is_not_made_with_unity(self):
        self.assertEqual(self.build(HOLLOW, ["arc/data.trpfs"]), [])
        self.assertEqual(self.build(RISK_OF_RAIN, ["data.win"]), [])
        self.assertEqual((self.notes, [words for words in self.said if "Unity" in words]), ([], []))

    def test_an_nxnative_that_puts_no_game_to_sleep(self):
        for when, source in LETS_LOAD.items():
            (self.engine / "dm/host/hle_thread.c").write_text(source)
            for title_id in (UNITY, HOLLOW):
                with self.subTest(when, game=title_id):
                    self.assertIsNone(self.build(title_id, ["Data/globalgamemanagers"]))
                    self.assertEqual(self.given[-1], ([], {}))
        self.assertEqual(self.notes, [])

    def test_with_the_stand_ins_of_an_opengl_game(self):
        # nxnative takes one environment file: the last it is given.
        stand_ins = self.tmp / glcapture.STAND_INS
        stand_ins.write_text(glcapture.STAND_INS_TEXT)
        options = ["--env-file", str(stand_ins)]
        self.assertEqual(self.build(HOLLOW, ["Data/data.unity3d"], options), ["DM_GL_STUBS=1", "DM_YIELD_CLOCK=0"])
        self.assertEqual(self.build(HOLLOW, ["data.win"], options), ["DM_GL_STUBS=1"])
        self.assertEqual(self.build(TRANSISTOR, None, options), ["DM_GL_STUBS=1"])
        self.assertEqual(stand_ins.read_text(), glcapture.STAND_INS_TEXT)

    def test_a_disk_that_takes_no_file(self):
        # nxnative says itself that a disk is full.
        self.work.write_text("no folder")
        self.assertIsNone(self.build(UNITY))


class Batches(Home):
    """The games of a batch, built by nxnative's fake."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"})
        rows = "".join(f"| [{name}]({title_id}/README.md) | `{title_id}` | 1.0.0 | 15.3.2 | {engine} | NVN | — |\n" for name, title_id, engine in (
            ("Super Mario Odyssey", ODYSSEY, "Unity 2020.3.26f1 IL2CPP, FMOD"), ("Mario Kart World", MKW, "Nintendo's engine")))
        table = TABLE[: TABLE.index("| [Baten")] + rows
        commit(self.remote, "Clock waits", {"dm/games/README.md": table, "dm/host/hle_thread.c": FUNCTION})
        self.sources, self.games = self.tmp / "sources", self.tmp / "games"
        for name, title_id in (("Hollow", HOLLOW), ("Odyssey", ODYSSEY), ("World", MKW)):
            make_dump(self.sources / f"{name} [{title_id}]", title_id)
        self.games.mkdir()
        self.paths = Paths.default()
        self.config = configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0, mac=False, unprofiled=True)
        configs.save(self.paths, self.config)

    def build(self, title_id: str) -> batch.Summary:
        """Builds a game: nxnative goes on, once it has unpacked its files,
        when the builder has heard so (FAKE_HEARD)."""
        heard = self.tmp / "heard"
        heard.unlink(missing_ok=True)
        os.environ["FAKE_HEARD"] = str(heard)
        self.messages = []

        def follow(kind, _, value):
            if kind == "message":
                self.messages.append(value)
                if "game language: " in value:
                    heard.touch()

        summary = batch.run_due(batch.context(), python=PYTHON, check_tools=False, force={title_id}, only={title_id}, on_event=follow)[1]
        self.assertEqual((summary.failed, summary.mac_failed), ([], []))
        return summary

    def unpacks(self, title_id: str, names: list[str]) -> None:
        os.environ["FAKE_FILES"] = json.dumps({title_id: str(make_game_image(self.tmp / "files.img", names))})

    def ipa(self, title_id: str) -> str | None:
        """The environment file of the game's IPA, None without one."""
        with zipfile.ZipFile(next(self.games.glob(f"*{title_id}*.ipa"))) as ipa:
            name = "Payload/Game.app/dm/env.txt"
            return ipa.read(name).decode() if name in ipa.namelist() else None

    def app(self) -> str | None:
        """That of the game's Mac app."""
        path = next(self.games.glob("*.app")) / "Contents" / "Resources" / "dm" / "env.txt"
        return path.read_text() if path.exists() else None

    def log(self, title_id: str) -> str:
        return sorted((self.paths.logs / title_id).glob("*.log"))[-1].read_text()

    def test_a_unity_game_keeps_awake_as_it_loads(self):
        self.build(ODYSSEY)
        self.assertEqual(self.ipa(ODYSSEY), unity.HEAD + unity.LINES)
        self.assertEqual(self.log(ODYSSEY).count(f"# {unity.SAID}\n"), 1)
        self.assertEqual(self.messages.count(f"[RED] {unity.SAID}"), 1, "what the command line prints")

    def test_another_game_is_built_as_it_was(self):
        self.build(MKW)
        self.assertIsNone(self.ipa(MKW))
        work = batch.context().workspace.build_folder(MKW)
        self.assertNotIn("--env-file", json.loads((work / "args.json").read_text()))
        self.assertNotIn("Unity", self.log(MKW))

    def test_a_game_without_a_profile_by_its_files(self):
        self.unpacks(HOLLOW, ["Data/globalgamemanagers", "Data/level0"])
        self.build(HOLLOW)
        self.assertEqual(self.ipa(HOLLOW), unity.HEAD + unity.LINES)
        self.unpacks(HOLLOW, ["data.win"])
        self.build(HOLLOW)
        self.assertEqual(self.ipa(HOLLOW), unity.HEAD, "nothing to switch")

    def test_their_mac_apps(self):
        self.config.mac = True
        configs.save(self.paths, self.config)
        self.unpacks(HOLLOW, ["Data/globalgamemanagers"])
        self.assertEqual(len(self.build(HOLLOW).mac_built), 1)
        self.assertEqual((self.ipa(HOLLOW), self.app()), (unity.HEAD + unity.LINES,) * 2)
        # Alone, with nothing unpacked before.
        self.config.set_platform(HOLLOW, "ios", False)
        configs.save(self.paths, self.config)
        self.assertFalse((batch.context().workspace.build_folder(HOLLOW) / "extract").exists())
        self.assertEqual(len(self.build(HOLLOW).mac_built), 1)
        self.assertEqual(self.app(), unity.HEAD + unity.LINES)

    def test_an_nxnative_that_lets_them_load(self):
        self.build(ODYSSEY)
        self.assertEqual(self.ipa(ODYSSEY), unity.HEAD + unity.LINES)
        commit(self.remote, "Clock waits: where a profile asks for them", {"dm/host/hle_thread.c": MENDED})
        self.build(ODYSSEY)
        self.assertIsNone(self.ipa(ODYSSEY))
        self.assertNotIn(f"[RED] {unity.SAID}", self.messages)

    def test_a_game_the_newest_does_not_build(self):
        # From the last nxnative that built one (fallback.py), of the days when
        # it put every game to sleep.
        self.build(MKW)
        commit(self.remote, "Clock waits: where a profile asks for them", {"dm/host/hle_thread.c": MENDED, "BROKEN": "x\n"})
        self.build(ODYSSEY)
        self.assertEqual(self.ipa(ODYSSEY), unity.HEAD + unity.LINES)


if __name__ == "__main__":
    unittest.main()
