"""The shaders an OpenGL game without a profile makes as it starts, captured by
a second build (glcapture.py, decision 250)."""

import hashlib
import json
import os
import re
import sys
import threading
import unittest
import zipfile
from pathlib import Path
from unittest import mock

from cartouche_builder import batch, glcapture
from cartouche_builder import config as configs
from cartouche_builder.paths import Paths

from support import HOLLOW, MKW, ODYSSEY, Home, commit, make_dump, make_engine_remote

PYTHON = Path(sys.executable)
# nxnative's words, as its script says them (67b5e6d2, 26 December 2026).
OPENGL = "[20:31:42] OpenGL game (EGL and GLSL evidence select the host's OpenGL shader path (dm/gfx/gl/hle_gl.m)): gl_shaders.py translates the shaders instead of the NVN shader chain"
FIXED = "[20:31:42] OpenGL game (main imports EGL and names OpenGL fixed-function calls, with no GLSL found): gl_shaders.py translates the shaders instead of the NVN shader chain"
VULKAN = "[20:31:42] Vulkan game (main imports 99 Vulkan functions: the host's Vulkan layer (dm/gfx/vk/hle_vk.m)): vk_shaders.py translates the shaders instead of the NVN shader chain"
# A game's shaders: one its files hold, and two it makes as it starts.
HELD, LOGO, TITLE = "held by its files", "made for its logo", "made for its title"


def key(text: str) -> str:
    """A shader's name in a capture and a library, from its text."""
    return hashlib.sha256(text.encode()).hexdigest()[:16] + ".vert"


class Marker(unittest.TestCase):
    def test_the_lists_already_written_keep_naming_it(self):
        self.assertEqual(glcapture.KEY, "1f668995dba3e962.vert")
        self.assertEqual(glcapture.KEY, key(glcapture.MARKER))

    def test_nxnative_reads_it_alone_in_the_list(self):
        # As its capture_wanted does: the lines that are no comment.
        lines = [line.strip() for line in glcapture.LIST_TEXT.splitlines() if line.strip() and not line.startswith("#")]
        self.assertEqual(lines, [glcapture.KEY])


class Clock:
    """A capture by a clock of the test's own, in place of the event the
    builder waits by: at each look, the game has made the shaders of MAKES
    due by then ({text: when}, in seconds), and is compiling another until
    COMPILING. nxnative ends the capture once the marker is there, or after
    its 120 seconds."""

    def __init__(self, folder: Path, makes: dict[str, float], compiling: float = 0):
        self.folder, self.makes, self.compiling = folder, makes, compiling
        self.now = 0.0
        folder.mkdir(parents=True)

    def wait(self, seconds: float) -> bool:
        if (self.folder / glcapture.KEY).exists() or self.now >= 120:
            return True
        self.now += seconds
        for text, when in self.makes.items():
            if when <= self.now:
                (self.folder / key(text)).write_text(text)
        half = self.folder / "0123456789abcdef.frag.4242.tmp"
        if self.now < self.compiling:
            half.write_text("half")
        else:
            half.unlink(missing_ok=True)
        return False


class Watch(Home):
    """What one build tells, in nxnative's words."""

    def setUp(self):
        super().setUp()
        self.engine = self.tmp / "nxnative"
        self.work = self.tmp / "Cartouche Builder" / f"{HOLLOW}_build"
        self.profile = self.work / "profile" / HOLLOW
        self.profile.mkdir(parents=True)
        self.registered = f"[20:31:07] game profile: {HOLLOW}"
        self.guessed = f"{self.registered} (provisional: {self.profile})"
        self.derived = f"[20:31:30] derived game profile for v65536 (1.0.1): {self.profile}"

    def missed(self, *messages: str) -> bool:
        watch = glcapture.Watch(self.work)
        for message in messages:
            watch.read(message)
        watch.close()
        return watch.missed(self.engine)

    def test_an_opengl_game_whose_profile_was_guessed_and_that_was_not_booted(self):
        self.assertTrue(self.missed("[RED] provisional game profile: values guessed from the survey", self.guessed, OPENGL))

    def test_a_game_nxnative_booted(self):
        out = self.work / "extract" / "v0" / "gl_capture"
        self.assertFalse(self.missed(self.guessed, OPENGL, f"[20:31:48] booting the game in the Mac host to capture the GLSL shaders it puts together at run time → {out}"))
        self.assertFalse(self.missed(self.guessed, OPENGL, f"[20:31:48] reusing the captured run-time shaders: {out}"))

    def test_a_game_that_needs_no_capture(self):
        self.assertFalse(self.missed(self.registered, OPENGL), "nxnative's profile says it")
        self.assertFalse(self.missed(self.guessed), "NVN")
        self.assertFalse(self.missed(self.guessed, VULKAN))
        self.assertFalse(self.missed(self.guessed, FIXED))
        self.assertFalse(self.missed("[20:31:07] ==== program 0", self.guessed, OPENGL), "several programs")

    def test_a_profile_derived_from_one_with_a_list(self):
        self.assertFalse(self.missed(self.registered, self.derived, OPENGL), "nxnative's profile lists none")
        registered = self.engine / "dm" / "games" / HOLLOW / "gl_capture.tsv"
        registered.parent.mkdir(parents=True)
        registered.write_text(f"{key(LOGO)}\n")
        self.assertTrue(self.missed(self.registered, self.derived, OPENGL))

    def test_a_list_written_by_hand_stays_as_it_is(self):
        by_hand = self.profile / "gl_capture.tsv"
        by_hand.write_text(f"{key(LOGO)}\n")
        self.assertFalse(self.missed(self.guessed, OPENGL))
        watch = glcapture.Watch(self.work)
        watch.read(self.guessed)
        watch.forget()
        self.assertEqual((watch.listed, by_hand.read_text()), (False, f"{key(LOGO)}\n"))

    def capture(self, makes: dict[str, float], compiling: float = 0) -> tuple[list[str], float]:
        """The shaders a capture holds at its end, and when that is."""
        watch, clock = glcapture.Watch(self.work), Clock(self.work / "extract" / "v0" / "gl_capture.partial", makes, compiling)
        with mock.patch.object(watch, "_over", clock), mock.patch.object(glcapture.time, "time", lambda: clock.now):
            watch._end_capture(clock.folder)
        return sorted(p.name for p in clock.folder.iterdir() if not p.name.endswith(".tmp")), clock.now

    def test_the_marker_ends_a_capture_once_the_game_makes_no_more(self):
        # The second one comes with the title, later than nxnative would have
        # waited for it without a list (20 s).
        self.assertEqual(self.capture({LOGO: 5, TITLE: 35}), (sorted([key(LOGO), key(TITLE), glcapture.KEY]), 75))

    def test_not_while_a_shader_is_being_compiled(self):
        self.assertEqual(self.capture({LOGO: 5}, compiling=80), (sorted([key(LOGO), glcapture.KEY]), 80))

    def test_a_game_that_goes_on_making_some_keeps_those_it_made(self):
        # nxnative fails a capture after 120 s for want of the marker.
        names, at = self.capture({f"shader {n}": n * 10 for n in range(1, 13)}, compiling=120)
        self.assertEqual((len(names), glcapture.KEY in names, at), (12, True, 110))

    def test_a_game_that_makes_none_has_no_marker(self):
        self.assertEqual(self.capture({}), ([], 120))


class Batches(Home):
    """nxnative's fake, and a game it has no profile for."""

    WHOLE = sorted([key(HELD), key(LOGO), key(TITLE), glcapture.KEY])

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"})
        self.sources, self.games = self.tmp / "sources", self.tmp / "games"
        make_dump(self.sources / f"Hollow [{HOLLOW}]", HOLLOW)
        self.games.mkdir()
        self.paths = Paths.default()
        self.config = configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0, mac=False, unprofiled=True)
        configs.save(self.paths, self.config)
        self.enterContext(mock.patch.multiple(glcapture, QUIET=0.3, LAST=60, LOOK=0.02))

    def game(self, title_id: str = HOLLOW, **how) -> None:
        """The game of TITLE_ID, one of its shaders in its files and two made
        as it starts, but for what HOW says otherwise (FAKE_GL)."""
        os.environ["FAKE_GL"] = json.dumps({title_id: {"holds": [HELD], "makes": [LOGO, TITLE], **how}})

    def build(self, title_id: str = HOLLOW, **options) -> batch.Summary:
        return batch.run_due(batch.context(), python=PYTHON, check_tools=False, force={title_id}, only={title_id}, **options)[1]

    def folder(self, title_id: str = HOLLOW) -> Path:
        return batch.context().workspace.build_folder(title_id)

    def runs(self, title_id: str = HOLLOW, mac: bool = False) -> int:
        """How many times nxnative ran, for its IPA or its Mac app."""
        path = self.folder(title_id) / ("mac_runs.txt" if mac else "runs.txt")
        return path.read_text().count("run") if path.exists() else 0

    def library(self, title_id: str = HOLLOW) -> list[str]:
        """The shaders of the IPA in the games folder, by name."""
        with zipfile.ZipFile(next(self.games.glob(f"*{title_id}*.ipa"))) as ipa:
            return ipa.read("Payload/Game.app/msl/gl/gl_shaders.tsv").decode().split()

    def listed(self) -> Path:
        return self.folder() / "profile" / HOLLOW / "gl_capture.tsv"

    def log(self) -> str:
        return sorted((self.paths.logs / HOLLOW).glob("*.log"))[-1].read_text()

    def test_a_game_without_a_profile_has_the_shaders_it_makes(self):
        self.game()
        summary = self.build()
        self.assertEqual((summary.failed, len(summary.built)), ([], 1))
        self.assertEqual((self.library(), self.runs()), (self.WHOLE, 2))
        self.assertIn("# nxnative read this game's shaders in its files alone: built again with those it makes as it starts\n", self.log())
        # The time of both builds: each waits 0.3 s at its end, and the
        # second as long for the marker.
        self.assertEqual(len(re.findall(r"^# exit 0 after", self.log(), re.M)), 2)
        self.assertGreater(summary.built[0][1].duration, 0.9)
        self.assertFalse((self.folder() / "extract").exists())
        # The next build has its list from the start.
        self.assertEqual(self.build().failed, [])
        self.assertEqual((self.library(), self.runs()), (self.WHOLE, 3))

    def test_a_capture_that_fails_leaves_the_first_build(self):
        cases = {
            "it makes none": {"makes": [], "limit": 0.5},
            "it stops on the Mac": {"stops": True},
            "Metal refuses one": {"refused": [TITLE]},
        }
        for n, (why, how) in enumerate(cases.items(), 1):
            with self.subTest(why):
                self.game(**how)
                summary = self.build()
                self.assertEqual((summary.failed, len(summary.built)), ([], 1))
                self.assertEqual((self.library(), self.runs(), self.listed().exists()), ([key(HELD)], 2 * n, False))
                self.assertIn("# the shaders the game makes could not be captured: the first build is kept\n", self.log())
                # As a build that ends well leaves the build folder.
                self.assertFalse((self.folder() / "extract").exists())

    def test_the_list_of_an_earlier_build_never_fails_the_next(self):
        for how in ({"makes": [], "limit": 0.5}, {"no_host": True}, {"refused": [TITLE]}):
            with self.subTest(how):
                self.listed().parent.mkdir(parents=True, exist_ok=True)
                self.listed().write_text(glcapture.LIST_TEXT)
                before = self.runs()
                self.game(**how)
                summary = self.build()
                self.assertEqual((summary.failed, len(summary.built)), ([], 1))
                self.assertEqual((self.library(), self.runs(), self.listed().exists()), ([key(HELD)], before + 2, False))
                self.assertIn("# the capture of the shaders the game makes failed: built again without it\n", self.log())

    def test_a_failure_the_list_has_no_part_in_is_the_games(self):
        self.listed().parent.mkdir(parents=True)
        self.listed().write_text(glcapture.LIST_TEXT)
        self.game()
        os.environ["FAKE_FAIL"] = HOLLOW
        self.assertEqual((len(self.build().failed), self.runs(), self.listed().exists()), (1, 1, True))

    def test_a_game_that_needs_no_second_build_has_none(self):
        cases = {
            "nxnative captured its shaders": ({"holds": []}, sorted([key(LOGO), key(TITLE)])),
            "it draws with fixed-function calls": ({"fixed": True}, [key(HELD)]),
            "it has several programs": ({"programs": True}, [key(HELD)]),
        }
        for n, (why, (how, library)) in enumerate(cases.items(), 1):
            with self.subTest(why):
                self.game(**how)
                self.assertEqual(self.build().failed, [])
                self.assertEqual((self.library(), self.runs(), self.listed().exists()), (library, n, False))

    def test_a_profile_of_nxnatives_is_left_to_it_but_for_another_version(self):
        make_dump(self.sources / f"Odyssey [{ODYSSEY}]", ODYSSEY)
        self.game(ODYSSEY)
        self.assertEqual(self.build(ODYSSEY).failed, [])
        self.assertEqual((self.library(ODYSSEY), self.runs(ODYSSEY)), ([key(HELD)], 1))
        # Built from the profile of another version, which lists some.
        commit(self.remote, "Odyssey: its captured shaders", {f"dm/games/{ODYSSEY}/gl_capture.tsv": f"{key(LOGO)}\n{key(TITLE)}\n"})
        self.game(ODYSSEY, derived=True)
        self.assertEqual(self.build(ODYSSEY).failed, [])
        self.assertEqual((self.library(ODYSSEY), self.runs(ODYSSEY)), (self.WHOLE, 3))
        checkout = batch.context().engine.root / "dm" / "games" / ODYSSEY / "gl_capture.tsv"
        self.assertEqual(checkout.read_text(), f"{key(LOGO)}\n{key(TITLE)}\n")

    def test_its_mac_app(self):
        self.config.mac = True
        configs.save(self.paths, self.config)
        self.game()
        summary = self.build()
        self.assertEqual((summary.failed, summary.mac_failed), ([], []))
        self.assertEqual((self.runs(), self.runs(mac=True)), (2, 1), "the app has what the IPA's build captured")
        library = next(self.games.glob("*.app")) / "Contents" / "Resources" / "gl_shaders.tsv"
        self.assertEqual(library.read_text().split(), self.WHOLE)
        # Alone, with nothing captured before.
        self.config.set_platform(HOLLOW, "ios", False)
        configs.save(self.paths, self.config)
        self.listed().unlink()
        summary = self.build()
        self.assertEqual((summary.mac_failed, len(summary.mac_built)), ([], 1))
        self.assertEqual((self.runs(), self.runs(mac=True)), (2, 3))
        self.assertEqual(library.read_text().split(), self.WHOLE)

    def test_stop_in_the_second_build(self):
        stop = threading.Event()

        def follow(kind, title_id, value):
            if kind == "progress" and value.step == "booting the game":
                stop.set()

        self.game()
        with mock.patch.multiple(glcapture, QUIET=60):
            summary = self.build(stop=stop, on_event=follow)
        self.assertEqual((summary.stopped, summary.failed, summary.built, self.runs()), (True, [], [], 2))
        self.assertEqual(batch.context().store.get(HOLLOW).attempt.result, "stopped")


if __name__ == "__main__":
    unittest.main()
