"""A drive unplugged, or a NAS that stops answering, while the builder looks
at the games or builds them.

What the player reads names the folder or the disk, never a line of Python;
the games built before it are kept; none is built again because its folder
looked empty; and a copy that a NAS broke off is made once more, for the
build before it took an hour or more (telemetry of December 2026: errno 5,
57 and 60 at batch._one, ipa._copy and storage.disk, and 13 where macOS
keeps the unplugged drive's place in /Volumes)."""

import errno
import json
import os
from pathlib import Path
from unittest import mock

from cartouche_builder import batch
from cartouche_builder.paths import Paths

from support import HOLLOW, MKW, ODYSSEY, silent_disk, unplugged_drive

from test_batch import NAMES, BatchHome


class GoneDisks(BatchHome):
    def setUp(self):
        super().setUp()
        self.settings(mac=False)
        self.away = self.tmp / "unplugged"
        self.no_games = f"The games folder {self.games} is not there (is the share connected?)."
        # What macOS would show a player who is away.
        self.told: list[tuple] = []
        self.enterContext(mock.patch.object(batch.notify, "notify", lambda *words: self.told.append(words)))

    def status(self) -> dict:
        return json.loads(Paths.default().status.read_text())

    def last_report(self) -> str:
        return max(Paths.default().reports.glob("*.md")).read_text()

    def test_a_games_folder_gone_ends_the_batch_and_keeps_what_it_built(self):
        deliver, first = batch.ipas.deliver, []

        def unplugged(source, folder, name, **kwargs):
            if not first:
                first.append(name)
                return deliver(source, folder, name, **kwargs)
            self.games.rename(self.away)
            raise OSError(errno.EIO, "Input/output error", str(folder / name))

        asked = []
        with mock.patch.object(batch.ipas, "deliver", unplugged), self.assertRaises(batch.Blocked) as caught, \
                mock.patch.object(batch.shares, "reconnect", lambda paths, known, log=None: asked.append(self.games in paths)):
            self.run_due()
        self.assertEqual(str(caught.exception), self.no_games)
        # Its share asked for before the look, then once when it went: macOS
        # takes a minute to say no.
        self.assertEqual(asked, [True, True])
        status = self.status()
        self.assertEqual((status["state"], status["error"]), ("failed", self.no_games))
        built, lost, waiting = status["games"]
        self.assertEqual((built["state"], built["ipa"]), ("built", first[0]))
        self.assertEqual((lost["state"], lost["cause"], lost["error"]), ("skipped", "disk", self.no_games))
        # The third was not tried, for hours of build it could not keep.
        self.assertEqual((waiting["state"], waiting["started"], waiting["error"]), ("stopped", "", ""))
        store = batch.context().store
        self.assertEqual((store.get(lost["title_id"]).attempt.result, store.get(waiting["title_id"]).attempt), ("skipped", None))
        # The report of what it built, with why it ended; the player told.
        self.assertIn(self.no_games, self.last_report())
        self.assertIn(built["name"], self.last_report())
        self.assertEqual(self.told, [(self.no_games, "1 games built, 1 failed: see the report.")])
        # Its folder back, the next batch builds the two others alone.
        self.away.rename(self.games)
        plan, summary = self.run_due()
        self.assertEqual([entry.title_id for entry, _ in summary.built], [lost["title_id"], waiting["title_id"]])

    def test_a_game_whose_files_go_as_it_builds_did_not_fail(self):
        run, gone = batch.builds.run, []

        def unplugged(*args, **kwargs):
            if not gone:
                gone.append(self.sources.rename(self.away))
            return run(*args, **kwargs)

        with mock.patch.object(batch.builds, "run", unplugged):
            plan, summary = self.run_due(only={MKW})
        words = f"The sources folder {self.sources} is not there (is its drive connected?)."
        self.assertEqual([(entry.title_id, said) for entry, said, _ in summary.failed], [(MKW, words)])
        [game] = self.status()["games"]
        self.assertEqual((game["state"], game["cause"]), ("skipped", "disk"))
        # nxnative ran: what it said is a click away all the same.
        self.assertTrue(Path(game["log"]).is_file())
        self.away.rename(self.sources)
        plan, summary = self.run_due(only={MKW})
        self.assertEqual([entry.title_id for entry, _ in summary.built], [MKW])

    def test_the_build_folders_drive_unplugged_ends_the_batch_before_a_game(self):
        """macOS lets no app make a folder in /Volumes: each game failed there
        with "PermissionError: [Errno 13]"."""
        folder = unplugged_drive() / "Builds"
        self.settings(workspace=str(folder))
        with self.assertRaises(batch.Blocked) as caught:
            self.run_due()
        words = f"The build folders {folder} are not there (is their drive connected?)."
        self.assertEqual(str(caught.exception), words)
        status = self.status()
        self.assertEqual((status["state"], status["error"], {game["state"] for game in status["games"]}), ("failed", words, {"stopped"}))
        self.assertFalse(folder.parent.exists())
        self.assertEqual(list(self.games.iterdir()), [])
        # Told once, not every night until the drive is back; another reason
        # is news.
        self.assertEqual(self.told, [(words, "")])
        with self.assertRaises(batch.Blocked):
            self.run_due(scheduled=True)
        self.assertEqual(self.told, [(words, "")])
        self.games.rename(self.away)
        with self.assertRaises(batch.Blocked):
            self.run_due(scheduled=True)
        self.assertEqual(self.told, [(words, ""), (self.no_games, "")])

    def test_a_folder_silent_during_the_look_has_no_game_built_again(self):
        """Its games folder silent as the look goes, every IPA looked gone,
        and every game was built again."""
        self.run_due()
        discover = batch.library.discover
        with silent_disk(self.games) as silent:
            silent.clear()

            def looked(*args, **kwargs):
                silent.set()
                return discover(*args, **kwargs)

            with mock.patch.object(batch.library, "discover", looked), self.assertRaises(batch.Blocked) as caught:
                self.run_due()
        self.assertEqual(str(caught.exception), self.no_games)
        self.assertEqual(self.status()["error"], self.no_games)
        workspace = batch.context().workspace
        self.assertEqual({(workspace.build_folder(title_id) / "runs.txt").read_text() for title_id in NAMES}, {"run\n"})

    def test_a_copy_broken_off_is_made_once_more(self):
        deliver, asked = batch.ipas.deliver, []

        def broken_once(source, folder, name, **kwargs):
            asked.append(name)
            if len(asked) == 1:
                raise OSError(errno.EIO, "Input/output error", str(folder / name))
            return deliver(source, folder, name, **kwargs)

        with mock.patch.object(batch.ipas, "deliver", broken_once):
            plan, summary = self.run_due(only={ODYSSEY})
        self.assertEqual((summary.failed, [entry.title_id for entry, _ in summary.built], len(asked)), ([], [ODYSSEY], 2))
        self.assertTrue((self.games / asked[0]).is_file())
        [log] = (Paths.default().logs / ODYSSEY).iterdir()
        self.assertIn("copied to the games folder once more, after OSError: [Errno 5]", log.read_text())

    def test_the_mac_app_kept_on_a_nas_is_copied_once_more_too(self):
        self.enterContext(mock.patch.dict(os.environ, {batch.macapps.PACKED_ENV: "1"}))
        self.settings(mac=True)
        pack, asked = batch.macapps.pack, []

        def broken_once(app, target, **kwargs):
            asked.append(target)
            if len(asked) == 1:
                raise OSError(errno.ETIMEDOUT, "Operation timed out", str(target))
            return pack(app, target, **kwargs)

        with mock.patch.object(batch.macapps, "pack", broken_once):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, summary.mac_failed, len(asked)), ([], [], 2))
        self.assertTrue(asked[0].is_file())

    def test_a_copy_that_fails_again_is_the_disks(self):
        broken = OSError(errno.ENOTCONN, "Socket is not connected", "/Volumes/Games/Hollow Knight.ipa")
        with mock.patch.object(batch.ipas, "deliver", side_effect=broken) as deliver:
            plan, summary = self.run_due(only={HOLLOW})
        self.assertEqual(deliver.call_count, 2)
        [(_, said, log)] = summary.failed
        self.assertEqual(said, "The disk “Games” stopped answering. Check that it is connected, then try again.")
        # What macOS said stays in its log, a click away in the app.
        [game] = self.status()["games"]
        self.assertEqual(game["log"], str(log))
        self.assertIn(f"OSError: {broken}", log.read_text().splitlines()[-1])
        # A full one, or a Stop, is not asked again.
        full = OSError(errno.ENOSPC, "No space left on device", "/Volumes/Games/Hollow Knight.ipa")
        with mock.patch.object(batch.ipas, "deliver", side_effect=full) as deliver:
            self.run_due(only={HOLLOW})
        self.assertEqual(deliver.call_count, 1)
