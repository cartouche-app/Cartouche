"""The room a build takes on the disk of the build folders (batch_room.py,
freespace.py), and what a disk that filled up all the same leaves going.

A build takes up to twice its game's size, hours after the batch looked at
the room. From 13 November to 27 December 2026, one Mac in four that built
games lost builds so, after more than ten minutes, most with other games'
build folders there to remove; and batches ended whole where the engine wrote
a few lines of its own (OSError errno 28 at config.write_json)."""

import errno
import json
import os
import shutil
import sys
import threading
import time
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

from cartouche_builder import batch, batch_room, build, disks, freespace, state, storage
from cartouche_builder.paths import Paths

from support import HOLLOW, MKW, ODYSSEY, Home

from test_batch import BatchHome

FULL = OSError(errno.ENOSPC, os.strerror(errno.ENOSPC))


class Rooms(BatchHome):
    def setUp(self):
        super().setUp()
        self.settings(mac=False)
        self.workspace = batch.context().workspace
        self.work = self.workspace.build_folder(MKW)

    def left(self, title_id: str, hours: float = 1, extracted: bool = True) -> Path:
        """The build folder a game built HOURS ago left: its shaders, and
        with EXTRACTED its files, as a build that failed leaves them."""
        folder = self.workspace.build_folder(title_id)
        (folder / "shader").mkdir(parents=True)
        (folder / "shader" / "cache.bin").write_bytes(b"shader" * 50)
        if extracted:
            (folder / "extract" / "v0").mkdir(parents=True)
            (folder / "extract" / "v0" / "RomFS.img").write_bytes(b"files" * 100)
        with mock.patch("time.time", return_value=time.time() - hours * 3600):
            self.workspace.use(folder)
        return folder

    def disk(self, usable, now=None):
        """The room of the build folders' disk, in GB, as USABLE() says it at
        each reading, and what is free at that moment, NOW(), if that is
        another figure."""
        self.enterContext(mock.patch.object(batch_room, "free_gb", side_effect=lambda path: usable()))
        self.enterContext(mock.patch.object(batch_room, "_free_now_gb", side_effect=lambda path: (now or usable)()))

    def full(self, title_id: str = MKW, **fakes) -> None:
        """nxnative finds TITLE_ID's disk full, as FAKES say (support.py)."""
        os.environ["FAKE_NO_SPACE"] = title_id
        os.environ.update({f"FAKE_NO_SPACE_{name}": str(value) for name, value in fakes.items()})

    def runs(self, title_id: str = MKW, mac: bool = False) -> int:
        return (self.workspace.build_folder(title_id) / ("mac_runs.txt" if mac else "runs.txt")).read_text().count("run")

    def game(self, title_id: str = MKW) -> dict:
        status = json.loads(Paths.default().status.read_text())
        return next(game for game in status["games"] if game["title_id"] == title_id)

    def freed(self) -> list[str]:
        """The folders the batch said it removed, in order."""
        said = "Removed the build folder "
        return [value.removeprefix(said).partition(" (")[0] for kind, _, value in self.events if kind == "log" and value.startswith(said)]

    # ---- As a build goes ---------------------------------------------------

    def test_room_is_made_as_a_build_goes(self):
        """20 GB left once the game's files are extracted, and 30 GB of them,
        which its IPA takes too: another game's folder goes before the next
        stage, hours of shaders before the disk is full, and the game builds
        at once."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 20.0 if old.exists() and (self.work / "extract").exists() else 50.0)
        with mock.patch.object(batch_room, "walk_size", return_value=30 << 30):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual(([entry.title_id for entry, _ in summary.built], summary.failed, self.runs()), ([MKW], [], 1))
        self.assertFalse(old.exists())
        said = [value.stage if kind == "progress" else kind for kind, _, value in self.events
                if kind == "progress" or kind == "log" and value.startswith("Removed the build folder")]
        self.assertLess(said.index("log"), said.index("pack"), said)

    def test_a_build_with_room_removes_nothing(self):
        old = self.left(ODYSSEY)
        self.disk(lambda: 20.0)
        with mock.patch.object(batch_room, "walk_size", return_value=14 << 30):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.freed()), (1, []))
        self.assertTrue((old / "extract").is_dir())

    def test_the_pipeline_archive_takes_room_too(self):
        """The same 14 GB of files, and the 3 GB of the archive nxnative made
        for the player's iPhones, which the IPA holds beside them."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 20.0 if old.exists() and (self.work / "extract").exists() else 50.0)
        with mock.patch.object(batch_room, "walk_size", return_value=14 << 30), mock.patch.object(batch_room.pipelines, "weight", return_value=3 << 30):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.runs()), (1, 1))
        self.assertFalse(old.exists())

    def test_what_builds_again_in_minutes_goes_first(self):
        """The files nxnative extracted, that a game which failed left, before
        any game's shaders, though its folder was used last."""
        older, failed = self.left(HOLLOW, hours=5, extracted=False), self.left(ODYSSEY)
        stale = self.workspace.dump_folder(HOLLOW)
        stale.mkdir()
        (stale / "data.bin").write_bytes(b"romfs")
        self.workspace.use(stale)
        self.disk(lambda: 1.0 if (failed / "extract").exists() else 50.0)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), summary.failed), (1, []))
        self.assertEqual(self.freed(), [stale.name, f"{failed.name}/extract"])
        self.assertTrue((older / "shader" / "cache.bin").is_file() and (failed / "shader" / "cache.bin").is_file())

    def test_a_game_waiting_keeps_its_shaders(self):
        """A game of the batch still waiting gives the files of its last
        build, which failed, never its shaders."""
        self.disk(lambda: 1.0)
        first, then = [entry.title_id for entry in batch.survey(batch.context()).to_build if entry.title_id in (MKW, ODYSSEY)]
        waiting = self.left(then)
        seen = {}

        def follow(kind, title_id, value):
            if kind == "built" and title_id == first:
                seen.update(files=(waiting / "extract").exists(), shaders=(waiting / "shader" / "cache.bin").is_file())

        batch.run_due(batch.context(), python=Path(sys.executable), check_tools=False, on_event=follow, only={MKW, ODYSSEY})
        self.assertEqual(seen, {"files": False, "shaders": True})

    def test_a_zipped_game_keeps_what_it_builds_from(self):
        """Its dump, unpacked for the build, is what its Mac app is built
        from too: short of room between the two, the batch removed it as an
        older folder, and nxnative had no game left to read."""
        self.settings(mac=True, min_free_gb=20)
        dump = self.workspace.dump_folder(HOLLOW)
        self.disk(lambda: 1.0 if dump.exists() and any(self.games.glob("*.ipa")) else 50.0)
        plan, summary = self.run_due(only={HOLLOW})
        self.assertEqual(len(summary.built), 1)
        self.assertEqual((self.game(HOLLOW)["mac"], self.game(HOLLOW)["mac_cause"]), ("skipped", "no_room"))
        self.assertEqual(self.freed(), [])

    def test_a_game_building_beside_keeps_all_of_its_own(self):
        """Two builds at once: neither removes what the other builds from."""
        self.settings(jobs=2, min_free_gb=20)
        go = self.tmp / "go"
        os.environ.update(FAKE_HOLD=str(go), FAKE_SLEEP_ONLY=HOLLOW)
        dump, work = self.workspace.dump_folder(HOLLOW), self.workspace.build_folder(HOLLOW)
        building, seen = threading.Event(), {}
        make_room = batch_room.Room._make_room

        def in_turn(runner, workspace, needed_gb, title_id):
            if title_id == MKW:
                building.wait(60)
            return make_room(runner, workspace, needed_gb, title_id)

        def follow(kind, title_id, value):
            if title_id == HOLLOW and kind == "progress" and value.stage == "shaders":
                building.set()
            if title_id == MKW and kind == "failed":
                seen.update(dump=dump.exists(), files=(work / "extract").exists())
                go.write_text("")

        self.disk(lambda: 1.0 if building.is_set() else 50.0)
        with mock.patch.object(batch_room.Room, "_make_room", in_turn):
            batch.run_due(batch.context(), python=Path(sys.executable), check_tools=False, on_event=follow, only={MKW, HOLLOW})
        self.assertEqual(seen, {"dump": True, "files": True})
        self.assertEqual((self.game(MKW)["cause"], self.game(HOLLOW)["state"]), ("no_room", "built"))

    def test_a_folder_that_does_not_go_is_passed(self):
        stuck, old = self.left(HOLLOW, hours=5), self.left(ODYSSEY)
        self.disk(lambda: 1.0 if old.exists() else 50.0)
        gone = batch_room.Workspace.forget_sized

        def forget(workspace, folder):
            if folder == stuck:
                raise PermissionError(errno.EACCES, "Permission denied", str(folder))
            return gone(workspace, folder)

        with mock.patch.object(batch_room.Workspace, "forget_sized", forget):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), summary.failed), (1, []))
        self.assertTrue(stuck.exists())
        self.assertFalse(old.exists())

    # ---- A disk that filled up all the same --------------------------------

    def test_a_disk_that_filled_up_has_the_game_built_again_at_once(self):
        """nxnative finds the disk full, and another game's folder is there:
        it goes, and the game is built once more in the same batch, from what
        its build folder holds."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 6.0 if old.exists() else 50.0)
        self.full(WHILE=old)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), summary.failed, self.runs()), (1, [], 2))
        self.assertEqual(self.freed(), [f"{old.name}/extract", old.name])
        log = max((Paths.default().logs / MKW).glob("*.log")).read_text()
        self.assertIn("# the disk was full and has room again: built once more, from what the build folder holds\n", log)

    def test_nothing_to_remove_skips_the_game(self):
        self.disk(lambda: 6.0)
        self.full()
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((self.game()["state"], self.game()["cause"], self.runs()), ("skipped", "no_space", 1))
        self.assertTrue(summary.failed[0][1].startswith("nxnative needs 32 GB free on your Mac's disk to build this game, and "), summary.failed[0][1])

    def test_nothing_to_remove_but_the_games_own_archive(self):
        """The disk holds the game and not its pipeline archive: it is built
        once more, without it, for the archive only spares a wait."""
        self.disk(lambda: 6.0)
        os.environ["FAKE_NO_SPACE_FOR_ARCHIVE"] = MKW
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), summary.failed, self.runs(), self.game()["gpus"]), (1, [], 2, []))

    def test_another_games_folder_goes_before_the_archive(self):
        old = self.left(ODYSSEY)
        self.disk(lambda: 6.0 if old.exists() else 50.0)
        os.environ.update(FAKE_NO_SPACE_FOR_ARCHIVE=MKW, FAKE_NO_SPACE_WHILE=str(old))
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.runs(), old.exists(), self.game()["gpus"]), (1, 2, False, ["g18p", "g19p"]))

    def test_the_room_macos_frees_builds_the_game_again(self):
        """macOS says it can free 90 GB, and had not yet when the disk was
        full: built once more as things are, for macOS had the time to."""
        old, slow = self.left(ODYSSEY), self.tmp / "macOS frees it"
        slow.write_text("")

        def now():
            slow.unlink(missing_ok=True)
            return 2.0

        self.disk(lambda: 90.0, now)
        self.full(WHILE=slow)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.runs(), self.freed()), (1, 2, []))
        self.assertTrue(old.exists())

    def test_the_room_macos_does_not_free_is_made_all_the_same(self):
        """Full again with these 90 GB said free: the builder's own folders
        go, for blocks that are free now."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 90.0, lambda: 2.0 if old.exists() else 60.0)
        self.full(WHILE=old)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.runs(), old.exists()), (1, 3, False))

    def test_what_a_snapshot_still_holds_counts_as_room(self):
        """A local snapshot of Time Machine keeps the blocks of the folder
        removed: no other goes for as much, since macOS frees them."""
        older, old = self.left(HOLLOW, hours=5), self.left(ODYSSEY)
        self.disk(lambda: 50.0 if not older.exists() else 6.0, lambda: 2.0)
        self.full(WHILE=older)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), self.runs()), (1, 2))
        self.assertEqual(self.freed(), [f"{older.name}/extract", f"{old.name}/extract", older.name])
        self.assertTrue((old / "shader" / "cache.bin").is_file())

    def test_another_disk_full_removes_nothing_here(self):
        """The disk nxnative names is not the build folders': none goes, and
        the game is not built again."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 6.0)
        self.full(SAYS="less than 32 GB free on the volume of /Volumes/Another/tmp")
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((self.game()["cause"], self.runs(), self.freed()), ("no_space", 1, []))
        self.assertTrue(old.exists())

    def test_another_disk_full_and_not_named_removes_nothing_either(self):
        """A tool of nxnative's that names no disk, and 500 GB free on the
        build folders': built once more, then no more."""
        old = self.left(ODYSSEY)
        self.disk(lambda: 500.0)
        self.full(SAYS="ld: write error: No space left on device")
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((self.game()["cause"], self.runs(), self.freed()), ("no_space", 2, []))
        self.assertTrue(old.exists())

    def test_a_mac_app_too(self):
        self.settings(mac=True)
        old = self.left(ODYSSEY)
        self.disk(lambda: 1.0 if old.exists() and any(self.games.glob("*.ipa")) else 50.0)
        os.environ.update(FAKE_MAC_NO_SPACE=MKW, FAKE_NO_SPACE_WHILE=str(old))
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.mac_built), summary.mac_failed, self.runs(), self.runs(mac=True)), (1, [], 1, 2))
        self.assertFalse(old.exists())

    def test_a_stop_builds_nothing_again(self):
        old, stop = self.left(ODYSSEY), threading.Event()
        self.disk(lambda: 6.0 if old.exists() else 50.0)
        self.full(WHILE=old)
        run = batch.builds.run

        def stopped(*args, **kwargs):
            result = run(*args, **kwargs)
            stop.set()
            return result

        with mock.patch.object(batch.builds, "run", side_effect=stopped):
            self.run_due(only={MKW}, stop=stop)
        self.assertEqual((self.runs(), self.freed()), (1, []))

    # ---- What the engine writes itself -------------------------------------

    def test_a_record_a_full_disk_refuses_ends_no_batch(self):
        """The first game fills the disk, and its record finds no room: the
        batch goes on with the next, whose record has some."""
        self.disk(lambda: 1.0)
        first, then = [entry.title_id for entry in batch.survey(batch.context()).to_build if entry.title_id in (MKW, ODYSSEY)]
        self.full(first)
        write_json = state.write_json

        def written(path, data, **kwargs):
            if path.stem == first:
                raise FULL
            write_json(path, data, **kwargs)

        with mock.patch.object(state, "write_json", written):
            plan, summary = self.run_due(only={MKW, ODYSSEY})
        self.assertEqual([entry.title_id for entry, _ in summary.built], [then])
        self.assertEqual((self.game(first)["state"], self.game(first)["cause"]), ("skipped", "no_space"))
        self.assertTrue(summary.report.is_file())
        # Not recorded, planned again by the next batch.
        os.environ.pop("FAKE_NO_SPACE")
        plan, summary = self.run_due(only={MKW, ODYSSEY})
        self.assertEqual([entry.title_id for entry, _ in summary.built], [first])

    def test_a_report_a_full_disk_refuses_ends_no_batch(self):
        with mock.patch.object(batch.report, "write", side_effect=FULL):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(summary.built), summary.report), (1, None))
        status = json.loads(Paths.default().status.read_text())
        self.assertEqual((status["state"], status["report"]), ("done", ""))
        # Another error of its own is still said.
        with mock.patch.object(batch.report, "write", side_effect=PermissionError(errno.EACCES, "Permission denied")), self.assertRaises(PermissionError):
            self.run_due(only={MKW}, force={MKW})


class Logs(Home):
    """nxnative's log, on a disk that its build filled up (build.run)."""

    def run_script(self, text: str, **kwargs) -> build.Result:
        script = self.tmp / "nxnative.py"
        script.write_text("import json, os, sys, time\n" + text)
        return build.run([sys.executable, str(script)], self.tmp, {"PATH": "/usr/bin:/bin"}, self.tmp / "logs" / "build.log", **kwargs)

    def test_a_log_that_cannot_be_written_stops_no_build(self):
        """nor one that cannot be made: nxnative says more on stderr than a
        pipe holds, which is read to its end all the same."""
        talks = ('for line in range(4000):\n    print("a tool\'s own line", file=sys.stderr)\n'
                 'print(json.dumps({"ev": "say", "msg": "done"}))\n')
        full = mock.Mock(write=mock.Mock(side_effect=FULL), flush=mock.Mock(side_effect=FULL), close=mock.Mock(side_effect=FULL))
        for case, opened in (("written", {"return_value": full}), ("made", {"side_effect": FULL})):
            heard, results = [], []
            with self.subTest(case), mock.patch.object(build, "open", create=True, **opened):
                run = threading.Thread(target=lambda: results.append(self.run_script(talks, on_message=heard.append)), daemon=True)
                run.start()
                run.join(60)
                self.assertEqual(([result.ok for result in results], heard), ([True], ["done"]))

    def test_an_error_of_what_follows_the_build_stops_nxnative(self):
        """It went on alone for hours, on a disk another build then used."""
        def follow(progress):
            raise RuntimeError("the builder's own")

        pid = self.tmp / "pid"
        with self.assertRaisesRegex(RuntimeError, "the builder's own"):
            self.run_script(f"open({str(pid)!r}, 'w').write(str(os.getpid()))\n"
                            'print(json.dumps({"ev": "stage", "k": 1, "n": 1, "name": "extract", "step": ""}), flush=True)\ntime.sleep(60)\n', on_progress=follow)
        with self.assertRaises(ProcessLookupError):
            os.kill(int(pid.read_text()), 0)


class FreeSpace(Home):
    """The room of a disk, as macOS counts it."""

    def says(self, blocks: int, **said) -> None:
        """statvfs counts BLOCKS bytes free of 1,000; macOS says SAID."""
        self.enterContext(mock.patch.object(freespace.shutil, "disk_usage", lambda path: SimpleNamespace(total=1000, used=0, free=blocks)))
        self.enterContext(mock.patch.object(freespace, "_said", lambda path: {getattr(freespace, name): value for name, value in said.items()}))

    def test_what_macos_frees_is_room(self):
        self.says(19, FREE=19, USABLE=68, TOTAL=1000)
        self.assertEqual((freespace.usage(self.tmp), freespace.blocks(self.tmp)), ((68, 1000), 19))
        self.assertEqual(storage.disk(self.tmp / "not made yet"), {"path": str(self.tmp / "not made yet"), "free": 68, "total": 1000, "present": False})
        self.assertEqual((disks.free_bytes(self.tmp, usable=True), disks.free_bytes(self.tmp)), (68, 19))

    def test_a_share_has_the_room_statvfs_counts(self):
        # macOS frees nothing by itself there, and says 0.
        self.says(500, FREE=500, USABLE=0)
        self.assertEqual(freespace.usage(self.tmp), (500, 1000))

    def test_a_share_of_more_than_4_tb_is_not_said_almost_full(self):
        # statvfs counts from zero again at each 4 TiB, on 32 bits.
        self.says(9, FREE=4105, TOTAL=9096)
        self.assertEqual((freespace.usage(self.tmp), freespace.blocks(self.tmp)), ((4105, 9096), 4105))

    def test_nothing_said(self):
        self.says(500)
        self.assertEqual((freespace.usage(self.tmp), freespace.blocks(self.tmp)), ((500, 1000), 500))

    def test_a_disk_gone_is_an_error(self):
        with self.assertRaises(FileNotFoundError):
            freespace.usage(self.tmp / "gone")

    def test_the_nearest_folder_there(self):
        self.assertEqual(freespace.existing(self.tmp / "a" / "b"), self.tmp)

    @unittest.skipUnless(sys.platform == "darwin", "what macOS says of a disk")
    def test_what_this_mac_says(self):
        said = freespace._said(self.tmp)
        self.assertEqual(set(said), {freespace.FREE, freespace.USABLE, freespace.TOTAL})
        # Its disk goes on filling up and emptying between two readings.
        counted = shutil.disk_usage(self.tmp)
        self.assertEqual(said[freespace.TOTAL], counted.total)
        self.assertAlmostEqual(said[freespace.FREE], counted.free, delta=2 << 30)
        self.assertGreater(said[freespace.USABLE], 0)
        self.assertEqual(freespace._said(self.tmp / "gone"), {})


if __name__ == "__main__":
    unittest.main()
