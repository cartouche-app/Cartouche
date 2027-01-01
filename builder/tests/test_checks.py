"""Each NUP checked whole in the background before it is built (checks.py).

nxnative's scripts/pack_nup.py --verify (b635080f, 28 November 2026) reads
a NUP whole and ends with 1 when a file of it does not match its size and
SHA-256. The telemetry of 1 December 2026 counts 14 builds that ended on a
damaged NUP since 18 November, on 2 Macs and 4 games: one Mac tried the same
NUP ten times, each night with a new commit of nxnative.
"""

import contextlib
import io
import json
import os
import sys
import threading
import time
from pathlib import Path

from cartouche_builder import api, batch, checks, config as configs, toolchain
from cartouche_builder.paths import Paths

from support import POKOPIA, Home, commit, make_engine_remote, make_nup

PYTHON = Path(sys.executable)

# A stand-in for nxnative's scripts/pack_nup.py, saying what its --verify
# says (b635080f): a NUP whose bytes hold DAMAGED has that many damaged
# files of 3; CUT, one cut short; NOZSTD, a Python without the zstd module.
# FAKE_VERIFY_LOG notes each NUP it reads; FAKE_VERIFY_HOLD waits while that
# file is there.
FAKE_PACK_NUP = r'''#!/usr/bin/env python3
import argparse, os, sys, time
from pathlib import Path
ap = argparse.ArgumentParser()
ap.add_argument("nup", type=Path)
ap.add_argument("--version", type=int)
ap.add_argument("--work-dir", type=Path)
ap.add_argument("--verify", action="store_true")
a = ap.parse_args()
data = a.nup.read_bytes()
if os.environ.get("FAKE_VERIFY_LOG"):
    with open(os.environ["FAKE_VERIFY_LOG"], "a") as log:
        log.write(f"{a.nup}\n")
hold = os.environ.get("FAKE_VERIFY_HOLD")
while hold and Path(hold).exists():
    time.sleep(0.05)
if b"NOZSTD" in data:
    sys.exit("[RED] checking a NUP needs the zstd module: compression.zstd (Python 3.14+) or pip install backports.zstd")
if b"CUT" in data:
    sys.exit(f"[RED] {a.nup}: {len(data):,} bytes, its header says 4,096 (copied or downloaded partly?)")
print(f"{a.nup.name}: 3 files, 0.00 GB", flush=True)
bad = data.count(b"DAMAGED")
for i in range(bad):
    print(f"[RED] {a.nup}: romfs/f{i}.bin does not match its size or SHA-256 (damaged file)", flush=True)
if bad:
    sys.exit(f"[RED] {bad} of 3 files are damaged")
print("all 3 files match their size and SHA-256")
'''
# Before b635080f: no --verify.
OLD_PACK_NUP = FAKE_PACK_NUP.replace('ap.add_argument("--verify", action="store_true")\n', "").replace("--verify", "")


class NupChecks(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {POKOPIA: "Pokopia"})
        commit(self.remote, "packing/nup: --verify (b635080f)", {"scripts/pack_nup.py": FAKE_PACK_NUP})
        self.sources = self.tmp / "sources"
        self.nup = make_nup(self.sources / "Pokopia" / f"Pokopia [{POKOPIA}].nup", [(POKOPIA, 0)])
        self.games = self.tmp / "games"
        self.games.mkdir()
        self.paths = Paths.default()
        configs.save(self.paths, configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0, mac=False))
        # nxnative's Python environment, as the setup makes it.
        venv = self.paths.python / "bin"
        venv.mkdir(parents=True)
        (venv / "python3").write_text(f'#!/bin/sh\nexec "{sys.executable}" "$@"\n')
        (venv / "python3").chmod(0o755)
        self.read = self.tmp / "read.log"
        os.environ["FAKE_VERIFY_LOG"] = str(self.read)
        self.addCleanup(os.environ.pop, "FAKE_VERIFY_LOG", None)
        self.addCleanup(os.environ.pop, "FAKE_VERIFY_HOLD", None)
        # nxnative's checkout, as the first look makes it, which checks the NUP.
        self.call("library", "--update")
        self.wait_for_checks()
        self.read.unlink()

    def call(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = api.main(list(args))
        data = json.loads(out.getvalue())
        self.assertEqual(code, 0, data)
        return data

    def write(self, payload: bytes) -> None:
        make_nup(self.nup, [(POKOPIA, 0)])
        with open(self.nup, "ab") as stream:
            stream.write(payload)

    def wait_for_checks(self, timeout: float = 30) -> None:
        """Until the check the library started in the background has read
        the NUP as it is now, with nxnative as it is now."""
        deadline = time.monotonic() + timeout
        head = batch.context().engine.head()
        while checks.running(self.paths) or checks.Checks.load(self.paths).due(self.nup, checks.stamp(self.nup), head):
            self.assertLess(time.monotonic(), deadline, "the check did not end")
            time.sleep(0.1)

    def reads(self) -> int:
        return len(self.read.read_text().splitlines()) if self.read.exists() else 0

    def check_now(self) -> None:
        with contextlib.redirect_stdout(io.StringIO()):
            checks.run(batch.context())

    def game(self, data: dict) -> dict:
        [game] = [g for g in data["games"] if g["title_id"] == POKOPIA]
        return game

    def test_a_damaged_nup_is_found_in_the_background_and_never_queued(self):
        """The library's look starts the check of a new NUP in a process of
        its own; once it found it damaged, the library says so, and no batch
        builds the game, nightly or asked for what is due."""
        self.write(b"DAMAGED DAMAGED")
        data = self.call("library")
        self.assertEqual(data["nup_checks"], 1)
        self.assertIn(self.game(data)["check"]["state"], ("waiting", "checking"))
        self.assertTrue(self.game(data)["due"])
        self.wait_for_checks()
        data = self.call("library")
        game = self.game(data)
        self.assertEqual((game["state"], game["reasons"], game["due"]), ("damaged", ["damaged"], False))
        self.assertEqual({k: game["check"][k] for k in ("state", "files", "damaged")}, {"state": "damaged", "files": 3, "damaged": 2})
        self.assertIn("2 of the 3 files", game["detail"])
        self.assertEqual(data["nup_checks"], 0)
        # Its log holds what nxnative said; the library and checks.json, numbers.
        self.assertIn("romfs/f1.bin", Path(game["check"]["log"]).read_text())
        self.assertNotIn("romfs/f1.bin", (self.paths.root / "checks.json").read_text())
        self.assertNotIn("Pokopia", game["check"]["key"])
        for scheduled in (True, False):
            plan, summary = batch.run_due(batch.context(), python=PYTHON, check_tools=False, scheduled=scheduled)
            self.assertEqual((plan.to_build, summary.failed, summary.built), ([], [], []))
        self.assertIsNone(batch.context().store.get(POKOPIA).attempt)
        # Read once: the next looks read nothing again.
        self.call("library")
        self.wait_for_checks()
        self.assertEqual(self.reads(), 1)

    def test_a_nup_copied_again_is_checked_again(self):
        """A good copy put in its place, of the same size and with the same
        modification time, as the Finder copies: checked again, then built."""
        self.write(b"DAMAGED")
        self.check_now()
        mtime = self.nup.stat().st_mtime_ns
        time.sleep(0.05)
        self.write(b"SOUND!!")
        os.utime(self.nup, ns=(mtime, mtime))
        game = self.game(self.call("library"))
        self.assertEqual((game["reasons"], game["due"]), (["new"], True))
        self.assertIn(game["check"]["state"], ("waiting", "checking"))
        self.wait_for_checks()
        game = self.game(self.call("library"))
        self.assertEqual((game["check"]["state"], game["reasons"], game["due"]), ("sound", ["new"], True))
        self.assertEqual(self.reads(), 2)

    def test_a_sound_nup_is_read_once_and_built(self):
        self.write(b"SOUND")
        self.check_now()
        self.check_now()
        self.assertEqual(self.reads(), 1)
        data = self.call("library")
        game = self.game(data)
        self.assertEqual((game["check"]["state"], game["check"]["files"], game["state"]), ("sound", 3, "due"))
        self.assertEqual(data["nup_checks"], 0)
        plan, summary = batch.run_due(batch.context(), python=PYTHON, check_tools=False)
        self.assertEqual([e.title_id for e in plan.to_build], [POKOPIA])
        self.assertEqual(summary.failed, [])

    def test_a_cut_short_nup_is_damaged(self):
        """nxnative's own words for a container copied or downloaded partly:
        damaged, with no count of files."""
        self.write(b"CUT")
        self.check_now()
        game = self.game(self.call("library"))
        self.assertEqual((game["state"], game["check"]["damaged"]), ("damaged", 0))
        self.assertIn("cut short", game["detail"])

    def test_a_check_that_cannot_tell_holds_nothing_back(self):
        """No zstd module: not the game's fault. It is built as before, and
        checked again with the next commit of nxnative."""
        self.write(b"NOZSTD")
        self.check_now()
        game = self.game(self.call("library"))
        self.assertEqual((game["check"]["state"], game["state"], game["due"]), ("unknown", "due", True))
        self.check_now()
        self.assertEqual(self.reads(), 1)
        commit(self.remote, "Pokopia: its menus", {"dm/host/menu.c": "x"})
        self.call("library", "--update")
        self.wait_for_checks()
        self.assertEqual(self.reads(), 2)

    def test_asked_for_it_is_built_anyway(self):
        self.write(b"DAMAGED")
        self.check_now()
        plan, _ = batch.run_due(batch.context(), python=PYTHON, check_tools=False, force={POKOPIA}, only={POKOPIA})
        self.assertEqual([e.reasons for e in plan.to_build], [["forced", "new"]])

    def test_a_batch_beginning_stops_the_check(self):
        """The batch has the disk to itself: the NUP being read is left, to
        be read again once the batch is done."""
        self.write(b"DAMAGED")
        hold = self.tmp / "hold"
        hold.write_text("")
        os.environ["FAKE_VERIFY_HOLD"] = str(hold)
        reader = threading.Thread(target=self.check_now)
        reader.start()
        deadline = time.monotonic() + 20
        while self.reads() == 0:
            self.assertLess(time.monotonic(), deadline)
            time.sleep(0.05)
        self.assertEqual(self.game(self.call("library"))["check"]["state"], "checking")
        self.paths.status.write_text(json.dumps({"state": "building", "pid": os.getpid()}))
        reader.join(20)
        self.assertFalse(reader.is_alive())
        self.assertIsNone(checks.Checks.load(self.paths).verdict(self.nup, checks.stamp(self.nup)))
        # While it runs, no check starts.
        self.assertFalse(checks.start(self.paths))
        self.paths.status.write_text(json.dumps({"state": "finished", "pid": os.getpid()}))
        hold.unlink()
        self.check_now()
        self.assertEqual(self.game(self.call("library"))["check"]["state"], "damaged")

    def test_read_as_cartouche_cloud_reads_it(self):
        """Cartouche Cloud builds with the engine of Cartouche's main branch,
        and reads a game's one NUP whole with these, called so: a change to
        them reaches it as it is merged."""
        self.write(b"DAMAGED DAMAGED")
        paths = Paths.default()
        self.assertTrue(checks.ready(paths, paths.engine))
        log = checks.log_of(paths, POKOPIA)
        found = checks.check(toolchain.venv_python(paths), paths.engine, self.nup, log, env=toolchain.environment(paths))
        self.assertEqual((found["result"], found["files"], found["damaged"]), ("damaged", 3, 2))
        self.assertIn("romfs/f1.bin", log.read_text())

    def test_an_nxnative_without_its_check_checks_nothing(self):
        commit(self.remote, "Before b635080f", {"scripts/pack_nup.py": OLD_PACK_NUP})
        self.write(b"DAMAGED")
        data = self.call("library", "--update")
        time.sleep(1)
        game = self.game(data)
        self.assertEqual((game["check"], data["nup_checks"], game["state"]), (None, 0, "due"))
        self.assertEqual(self.reads(), 0)

    def test_a_damaged_nup_stays_so_with_an_nxnative_without_its_check(self):
        """Found damaged, then nxnative back to a commit before its check:
        the NUP is the same, still damaged, and its sheet says why."""
        self.write(b"DAMAGED")
        self.check_now()
        commit(self.remote, "Before b635080f", {"scripts/pack_nup.py": OLD_PACK_NUP})
        data = self.call("library", "--update")
        game = self.game(data)
        self.assertEqual((game["state"], game["check"]["state"], data["nup_checks"]), ("damaged", "damaged", 0))


class Verdicts(Home):
    """What nxnative's check says, as pack_nup.py --verify words it."""

    def test_nxnative_words(self):
        cases = [
            (0, "Game.nup: 41,234 files, 21.55 GB\nall 41,234 files match their size and SHA-256\n", ("sound", 41234, 0)),
            (1, "Game.nup: 41,234 files, 21.55 GB\n[RED] /x/Game.nup: romfs/a.zs does not match its size or SHA-256 (damaged file)\n"
                "[RED] /x/Game.nup: romfs/b.zs: Unknown frame descriptor\n[RED] 2 of 41,234 files are damaged\n", ("damaged", 41234, 2)),
            (1, "[RED] /x/Game.nup: 1,024 bytes, its header says 23,140,000,000 (copied or downloaded partly?)\n", ("damaged", 0, 0)),
            (1, "[RED] /x/Game.nup: table of contents does not match its SHA-256 (damaged file)\n", ("damaged", 0, 0)),
            (1, "[RED] /x/Game.nup: not a NUP (too short)\n", ("damaged", 0, 0)),
            (1, "[RED] checking a NUP needs the zstd module: compression.zstd (Python 3.14+) or pip install backports.zstd\n", ("unknown", 0, 0)),
            (1, "[RED] /x/Game.nup: NUP format version 2; this reads version 1\n", ("unknown", 0, 0)),
            (1, "[RED] [Errno 5] Input/output error: '/Volumes/nas/Game.nup'\n", ("unknown", 0, 0)),
            (-7, "Game.nup: 41,234 files, 21.55 GB\n", ("unknown", 41234, 0)),
        ]
        for code, said, (result, files, damaged) in cases:
            with self.subTest(said=said):
                self.assertEqual(checks.judge(code, said), {"result": result, "files": files, "damaged": damaged})
