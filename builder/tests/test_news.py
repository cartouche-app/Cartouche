"""Where a long look is, said as it goes for the app that waits for it
(news.py): the app stops the one that says nothing for long, and its last line
tells which place does not answer."""

import contextlib
import io
import itertools
import json
import os
import re
import subprocess
import sys
import threading
import time
import zipfile
from pathlib import Path
from unittest import mock

from cartouche_builder import api, batch, identify, ipa, library, macapps, news, state, storage, toolchain
from cartouche_builder import config as configs
from cartouche_builder.paths import Paths

from support import HOLLOW, MKW, ODYSSEY, POKOPIA, Home, copied_long_ago, make_dump, make_engine_remote, make_ipa, make_nup
from test_macapps import make_app


class Stuck(BaseException):
    """The app stops the look: a disk no longer answers, and holds the engine
    where it asked it for something."""


def places(said: str) -> list[tuple[str, str]]:
    """The places of the lines of SAID, what the engine wrote on stderr."""
    lines = [json.loads(line) for line in said.splitlines() if line.startswith('{"at": ')]
    return [(line["at"], line["name"]) for line in lines]


class NewsTests(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"})
        self.sources, self.games = self.tmp / "Sources", self.tmp / "Games"
        make_dump(self.sources / "Switch" / "Kart", MKW)
        # Smaller than the dump, without files: the smallest game comes first.
        make_nup(self.sources / "Pokopia" / "game.nup", [(POKOPIA, 0, 0, {})])
        make_ipa(self.games / f"Hollow Knight [{HOLLOW}].ipa", {"DMTitleID": HOLLOW, "DMCommit": "0" * 40})
        configs.save(Paths.default(), configs.Config(sources=str(self.sources), games=str(self.games), engine_url=f"file://{self.remote}", min_free_gb=0))
        self.answer = None

    def call(self, *args: str) -> list[tuple[str, str]]:
        """What the app's command ARGS says of where it is; its answer in
        self.answer, None when it was stopped."""
        out, said = io.StringIO(), io.StringIO()
        self.answer = None
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(said), contextlib.suppress(Stuck):
            self.assertEqual(api.main(list(args)), 0, out.getvalue())
            self.answer = json.loads(out.getvalue())
        self.said = said.getvalue()
        return places(self.said)

    def test_a_look_at_the_library_says_each_place(self):
        found = self.call("library", "--update")
        self.assertEqual({game["title_id"] for game in self.answer["games"]}, {MKW, POKOPIA, HOLLOW})
        self.assertEqual([place for place, _ in itertools.groupby(found)], found, "a place said twice at once")
        # The settings' folders are looked for before the rest, then once more.
        self.assertLess(found.index(("config._is_there", "Games")), found.index(("engine.git", "")))
        self.assertEqual([place for place in found if place[0] != "config._is_there"], [
            ("api.folders", "Sources"), ("api.folders", "Games"), ("api.folders", Paths.default().workspace.name),
            ("engine.git", ""),
            ("library.folder", "Sources"),
            ("library.folder", "Pokopia"), ("identify.ids", "game.nup"),
            ("library.folder", "Switch"), ("library.folder", "Switch/Kart"), ("library.walk", "Kart"),
            ("retitle.follow", "Pokopia"), ("retitle.follow", "Mario Kart World"),
            ("toolchain.identity", ""),
            ("planner.plan", "Pokopia"), ("planner.plan", "Mario Kart World"),
            ("api.game_json", "Pokopia"), ("api.game_json", "Mario Kart World"),
            ("api.ipa_only", "Games"), ("ipa.read_info", f"Hollow Knight [{HOLLOW}].ipa"),
        ])

    def test_its_lines_are_as_the_app_reads_them(self):
        """EngineStopTests.swift reads this line."""
        self.call("library")
        self.assertIn('{"at": "library.folder", "name": "Switch/Kart", "disk": ""}', self.said.splitlines())

    def test_a_place_names_the_disk_it_asks(self):
        """The one the app names, in the player's words, once it answers no
        more: only where the look asks one disk, since another's name would
        send the player to the wrong one."""
        (Paths.default().workspace / f"{MKW}_build" / "extract").mkdir(parents=True)
        lines = []
        for command in (["library", "--update"], ["storage"]):
            self.call(*command)
            lines += [json.loads(line) for line in self.said.splitlines() if line.startswith('{"at": ')]
        self.assertEqual({line["at"] for line in lines if "disk" not in line},
                         {"engine.git", "toolchain.identity", "planner.plan", "api.game_json", "storage.survey"})
        self.assertEqual({line["disk"] for line in lines if "disk" in line}, {""})

        kart, said = Path("/Volumes/My NAS/Switch/Kart"), io.StringIO()
        with contextlib.redirect_stderr(said), news.told():
            library.DumpWalks().walk(kart)
            ipa.read_info(kart / "Kart.ipa")
            macapps.read_info(Path.home() / "Applications" / "Kart.app")
        self.assertEqual([json.loads(line) for line in said.getvalue().splitlines()], [
            {"at": "library.walk", "name": "Kart", "disk": "My NAS"},
            {"at": "ipa.read_info", "name": "Kart.ipa", "disk": "My NAS"},
            {"at": "macapps.read_info", "name": "Kart.app", "disk": ""},
        ])

    def test_each_place_is_a_function_of_the_engine(self):
        """As the measurements have of an error, and docs/privacy.md says."""
        engine = Path(news.__file__).parent
        found = {(file.name, *place) for file in engine.glob("*.py") for place in re.findall(r'news\.(?:at|lasting)\("(\w+)\.(\w+)"', file.read_text(encoding="utf-8"))}
        self.assertGreater(len(found), 12)
        for file, module, function in found:
            with self.subTest(file, place=f"{module}.{function}"):
                self.assertRegex((engine / f"{module}.py").read_text(encoding="utf-8"), rf"(?m)^ *def {function}\(")
        self.assertEqual(sum(file.read_text(encoding="utf-8").count("news.at(") + file.read_text(encoding="utf-8").count("news.lasting(")
                             for file in engine.glob("*.py")), len(found))

    def test_the_last_place_is_the_one_that_does_not_answer(self):
        def stuck_at(path):
            """A call that answers for every path but PATH."""
            def through(real):
                def call(asked=".", *args, **options):
                    if os.fspath(asked) == str(path):
                        raise Stuck
                    return real(asked, *args, **options)
                return call
            return through

        kart = self.sources / "Switch" / "Kart"
        for place, target, path in [
            (("api.folders", "Games"), "os.path.exists", self.games),
            (("library.folder", "Switch"), "os.scandir", self.sources / "Switch"),
            (("library.walk", "Kart"), "os.scandir", kart / "base" / "romfs"),
            (("identify.ids", "game.nup"), "cartouche_builder.identify.nup_title_ids", self.sources / "Pokopia" / "game.nup"),
            (("ipa.read_info", f"Hollow Knight [{HOLLOW}].ipa"), "zipfile.ZipFile", self.games / f"Hollow Knight [{HOLLOW}].ipa"),
        ]:
            real = {"os.path.exists": os.path.exists, "os.scandir": os.scandir, "cartouche_builder.identify.nup_title_ids": identify.nup_title_ids,
                    "zipfile.ZipFile": zipfile.ZipFile}[target]
            with self.subTest(place), mock.patch(target, stuck_at(path)(real)):
                found = self.call("library")
                self.assertIsNone(self.answer, "the look went past the place that does not answer")
                self.assertEqual(found[-1], place)

    def test_a_look_that_stays_at_a_place_says_so_from_time_to_time(self):
        """A dump of tens of thousands of files, on a NAS: here, 4 seconds for
        each file, or for each folder while a batch runs."""
        kart = self.sources / "Switch" / "Kart"
        for number in range(20):
            (kart / "base" / "romfs" / str(number)).mkdir()
            (kart / "base" / "romfs" / str(number) / "course.bin").write_bytes(b"")
        copied_long_ago(kart)
        walked = library.DumpWalks(self.tmp / "dumps.json")
        walked.walk(kart)
        walked.save()
        clock = mock.Mock(monotonic=mock.Mock(side_effect=itertools.count(0, 4)))
        for look, place, most in ((library.DumpWalks().walk, "library.walk", 20), (library.DumpWalks(self.tmp / "dumps.json", trust=True).walk, "library.walk", 10),
                                  (storage.parts, "storage.parts", 20)):
            said = io.StringIO()
            with self.subTest(place, most=most), mock.patch.object(news, "time", clock), contextlib.redirect_stderr(said), news.told():
                news.at(place, "Kart")
                look(kart)
            found = places(said.getvalue())
            self.assertEqual(set(found), {(place, "Kart")})
            # Every 12 seconds, for about 25 folders and as many files.
            self.assertTrue(most - 4 <= len(found) <= most, len(found))

    def test_nxnatives_download_is_said_as_long_as_it_lasts(self):
        run = subprocess.run

        def slow(args, *rest, **options):
            if "fetch" in args:
                time.sleep(0.5)
            return run(args, *rest, **options)

        threads = threading.active_count()
        self.call("library", "--update")
        with mock.patch.object(news, "AGAIN", 0.05), mock.patch.object(subprocess, "run", slow):
            found = self.call("library", "--update")
        self.assertGreaterEqual(found.count(("engine.git", "")), 4)
        self.assertEqual(threading.active_count(), threads)

    def test_a_look_at_the_storage_says_each_build_folder(self):
        folder = Paths.default().workspace / f"{MKW}_build"
        (folder / "extract").mkdir(parents=True)
        (folder / "extract" / "game.bin").write_bytes(b"extracted")
        found = self.call("storage")
        self.assertEqual(self.answer["storage"]["totals"]["extracted"], 9)
        self.assertEqual(found, [("storage.parts", f"{MKW}_build"), ("storage.survey", ""),
                                 *(("storage.disk", name) for name in (Paths.default().workspace.name, "Games", "Sources", "Games"))])
        # By the game's name, once the library was read.
        self.call("library", "--update")
        self.assertEqual(self.call("storage")[0], ("storage.parts", "Mario Kart World"))

    def test_this_macs_apps_are_said_too(self):
        kart = make_app(self.tmp / "Applications" / "Kart.app")
        record = state.Record(MKW, mac=state.MacBuild(commit="0123456789ab", built_at="2026-12-28T10:00:00Z", app=kart.name, folder=str(kart.parent)))
        said = io.StringIO()
        with contextlib.redirect_stderr(said), news.told():
            self.assertEqual(macapps.index(kart.parent), {MKW: kart})
            self.assertEqual(len(storage.mac_apps(configs.Config(), Paths.default(), {MKW: record}, {})), 1)
        self.assertEqual([json.loads(line) for line in said.getvalue().splitlines()],
                         [{"at": place, "name": "Kart.app", "disk": ""} for place in ("macapps.read_info", "storage.mac_apps", "macapps.read_info")])

    def test_nothing_else_says_where_it_is(self):
        """What the first setup says along the way, the app shows."""
        self.call("library")
        said = io.StringIO()
        with contextlib.redirect_stderr(said), mock.patch.object(news, "AGAIN", 0):
            batch.survey(batch.context(), update=True)
        self.assertEqual(said.getvalue(), "")
        with mock.patch.object(toolchain, "ensure_python"), mock.patch.object(toolchain, "write_dotnet_lock"):
            self.assertEqual(self.call("setup"), [])
        self.assertEqual(self.said, "Bringing nxnative up to date…\n")

    def test_a_look_whose_app_is_gone_goes_on_to_its_end(self):
        self.call("library")
        gone = mock.Mock(write=mock.Mock(side_effect=BrokenPipeError))
        out = io.StringIO()
        with contextlib.redirect_stdout(out), mock.patch.object(sys, "stderr", gone):
            self.assertEqual(api.main(["library"]), 0)
        self.assertEqual(len(json.loads(out.getvalue())["games"]), 3)
