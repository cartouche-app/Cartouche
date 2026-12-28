"""nxnative coming to this Mac: its history, then the files of its newest
commit a part at a time, each kept once it is here (engine.py)."""

import os
import subprocess
import time
from unittest import mock

from cartouche_builder import engine as engines
from cartouche_builder.engine import Engine, EngineError

from support import MKW, ODYSSEY, Home, commit, git, make_engine_remote

# What git says of a transfer cut on the way (LC_ALL=C).
CUT = ("error: RPC failed; curl 92 HTTP/2 stream 5 was not closed cleanly: CANCEL (err 8)\n"
       "fetch-pack: unexpected disconnect while reading sideband packet\nfatal: early EOF\nfatal: fetch-pack: invalid index-pack output")
NO_NETWORK = "fatal: unable to access 'https://github.com/seedds/nxnative.git/': Could not resolve host: github.com"


class Network:
    """git, but for the commands named NAME (--stdin: the files' transfers),
    which FAIL says how to fail, one after the other: what git says, or None
    for one that goes through, as do those after the last."""

    def __init__(self, name: str, *fail: str | None):
        self.name = name
        self.fail = list(fail)
        self.asked: list[int] = []  # the files each transfer asked for
        self.settings: list[list[str]] = []  # what each command was given (-c)
        self.environment: list[dict[str, str]] = []
        self.run = subprocess.run

    def __call__(self, args, *rest, **options):
        words = list(args[1:])
        settings = []
        while words[:1] == ["-c"]:
            settings.append(words[1])
            words = words[2:]
        if words[:1] != [self.name.split()[0]] or ("--stdin" in self.name) != ("--stdin" in words):
            return self.run(args, *rest, **options)
        self.settings.append(settings)
        self.environment.append(options["env"])
        self.asked.append(len((options.get("input") or "").split()))
        said = self.fail.pop(0) if self.fail else None
        return subprocess.CompletedProcess(args, 128, "", said) if said else self.run(args, *rest, **options)


class DownloadTests(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"})
        for setting in ("uploadpack.allowFilter", "uploadpack.allowAnySHA1InWant"):
            git(self.remote, "config", setting, "true")
        self.newest = commit(self.remote, "The host's files", {f"dm/host/file{n}.c": f"int file{n};\n" for n in range(13)})
        self.engine = Engine(self.tmp / "engine", f"file://{self.remote}", "main")
        for name, value in {"PART": 4, "SMALLEST_PART": 1, "PAUSES": (0, 0, 0)}.items():
            patch = mock.patch.object(engines, name, value)
            patch.start()
            self.addCleanup(patch.stop)

    def through(self, *fail: str | None, name: str = "fetch --stdin") -> Network:
        """The engine moved to the newest commit, behind that network."""
        self.network = Network(name, *fail)
        with mock.patch.object(subprocess, "run", self.network):
            self.engine.update()
        return self.network

    def whole(self) -> bool:
        """Whether the checkout holds every file of the newest commit."""
        return (self.engine.present and self.engine.on_its_branch and self.engine.head() == self.newest
                and self.engine.git("status", "--porcelain") == "" and self.engine.lacking("HEAD") == [])

    def test_the_first_download(self):
        """20 files, 4 of them first, then twice as many while they come fast."""
        self.assertEqual(self.through().asked, [4, 8, 8])
        self.assertTrue(self.whole())
        self.assertEqual(set(self.engine.profiles()), {MKW, ODYSSEY})
        # Nothing is asked for again.
        self.assertEqual(self.through().asked, [])

    def test_a_part_cut_on_the_way_is_asked_for_again_smaller(self):
        network = self.through(None, CUT)
        # 4 came; 8 did not: 2 of them, then no more than 4, half of those cut.
        self.assertEqual(network.asked, [4, 8, 2, 4, 4, 4, 2])
        self.assertTrue(self.whole())
        # Another way than HTTP/2, whose streams some networks cut, once.
        self.assertEqual(["http.version=HTTP/1.1" in settings for settings in network.settings], [False, False, True, False, False, False, False])

    def test_a_first_download_cut_for_good_goes_on_from_there(self):
        """The network went for good: nothing builds from a checkout without
        its files, and what came of them stays for the next try."""
        with self.assertRaises(EngineError) as raised:
            self.through(None, CUT, NO_NETWORK, NO_NETWORK, NO_NETWORK)
        error = raised.exception
        self.assertEqual((error.git, error.ended, error.exit, error.reason, error.out_of_reach), ("checkout", "failed", 128, "dns", True))
        self.assertEqual(self.network.asked, [4, 8, 2, 1, 1])
        self.assertEqual((self.engine.present, self.engine.head(), self.engine.on_its_branch, self.engine.profiles()), (False, None, False, {}))
        self.assertEqual(self.through().asked, [4, 8, 4])
        self.assertTrue(self.whole())

    def test_an_update_cut_for_good_leaves_the_checkout_as_it_was(self):
        self.engine.update()
        before = self.newest
        self.newest = commit(self.remote, "The host's files move", {"dm/host/host.c": None} | {f"dm/host/moved{n}.c": f"int moved{n};\n" for n in range(9)})
        with self.assertRaises(EngineError) as raised:
            self.through(None, CUT, CUT, CUT, CUT)
        self.assertEqual((raised.exception.git, raised.exception.reason, raised.exception.out_of_reach), ("checkout", "transfer", True))
        self.assertEqual((self.engine.head(), self.engine.on_its_branch, self.engine.git("status", "--porcelain")), (before, True, ""))
        self.assertTrue((self.engine.root / "dm/host/host.c").is_file())
        self.assertEqual(self.through().asked, [4, 1])
        self.assertTrue(self.whole())

    def test_what_another_try_cannot_change_stops_at_once(self):
        for said, reason in (("fatal: write error: No space left on device", "disk"), ("The requested URL returned error: 429", "limited"),
                             ("fatal: something git never said before", "promisor")):
            with self.subTest(reason), self.assertRaises(EngineError) as raised:
                self.through(said)
            self.assertEqual((raised.exception.reason, self.network.asked), (reason, [4]))

    def test_the_history_cut_on_the_way_is_asked_for_again(self):
        """nxnative's own commits too, the first time and after: but not
        without a network, which the player or the night's batch hears of at
        once."""
        for name in ("clone", "fetch"):
            network = self.through(CUT, CUT, name=name)
            self.assertEqual(network.settings, [[], ["http.version=HTTP/1.1"], ["http.version=HTTP/1.1"]], name)
            self.assertTrue(self.whole())
        for said, reason, tries in ((NO_NETWORK, "dns", 1), (CUT, "transfer", 4)):
            with self.subTest(reason), self.assertRaises(EngineError) as raised:
                self.through(*[said] * 5, name="fetch")
            self.assertEqual((raised.exception.git, raised.exception.reason, len(self.network.settings)), ("fetch", reason, tries))

    def test_a_transfer_gone_silent_is_given_up_after_a_minute(self):
        """git waits for the one of a Mac that slept about nine minutes."""
        [asked] = self.through(name="clone").environment
        self.assertEqual((asked["GIT_HTTP_LOW_SPEED_LIMIT"], asked["GIT_HTTP_LOW_SPEED_TIME"]), ("1000", "60"))

    def test_what_a_cut_transfer_left_is_taken_out(self):
        self.engine.update()
        packs = self.engine.root / ".git" / "objects" / "pack"
        left, written = packs / "tmp_pack_old", packs / "tmp_pack_now"
        for file in (left, written):
            file.write_bytes(b"PACK")
        os.utime(left, (time.time() - 7200, time.time() - 7200))
        self.engine.update()
        self.assertEqual((left.exists(), written.exists()), (False, True))
        self.assertTrue(self.whole())
