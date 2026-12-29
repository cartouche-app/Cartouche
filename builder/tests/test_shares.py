import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from cartouche_builder import api, config as configs, macapps, news, shares
from cartouche_builder.paths import Paths

from support import Home, silent_disk

MOUNT = """/dev/disk3s1s1 on / (apfs, sealed, local, read-only, journaled)
//player@nas.local/Games on /Volumes/Games (smbfs, nodev, nosuid, mounted by player)
//nas.local/Other%20Share on /Volumes/Other Share (smbfs, nodev, nosuid, mounted by player)
map auto_home on /System/Volumes/Data/home (autofs, automounted, nobrowse)
"""


class Shares(unittest.TestCase):
    def test_mounted_shares(self):
        self.assertEqual(shares.mounts(MOUNT), {
            "/Volumes/Games": "smb://player@nas.local/Games",
            "/Volumes/Other Share": "smb://nas.local/Other%20Share",
        })

    def test_the_share_of_a_folder(self):
        mounted = shares.mounts(MOUNT)
        self.assertEqual(shares.share_of(Path("/Volumes/Games/Sources"), mounted), ("/Volumes/Games", "smb://player@nas.local/Games"))
        self.assertIsNone(shares.share_of(Path("/Volumes/GamesOther/x"), mounted))
        self.assertIsNone(shares.share_of(Path("/Users/player/Games"), mounted))

    def test_remember(self):
        known = shares.remember([Path("/Volumes/Games/Jeux"), Path("/Users/player/x")], {"/Volumes/Old": "smb://old/Old"}, shares.mounts(MOUNT))
        self.assertEqual(known, {"/Volumes/Old": "smb://old/Old", "/Volumes/Games": "smb://player@nas.local/Games"})


class Clock:
    """The time that shares.py waits by, which only its waits move."""

    def __init__(self):
        self.now = 0.0
        self.then = {}

    def monotonic(self) -> float:
        return self.now

    def sleep(self, seconds: float) -> None:
        self.now += seconds
        self.then.pop(self.now, lambda: None)()


class Reconnect(unittest.TestCase):
    """The shares asked of macOS again, with osascript and the clock stood in
    for: no NAS is looked for on the network these tests run on, and none is
    waited for."""

    def setUp(self):
        self.volumes = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.games, self.builds = self.volumes / "Games", self.volumes / "Builds"
        self.known = {str(self.games): "smb://player@nas.local/Games", str(self.builds): "smb://player@nas.local/Builds"}
        self.clock = Clock()
        self.asked, self.said = [], []

    def reconnect(self, *paths: Path, osascript=lambda: None, platform: str = "darwin") -> None:
        """Asks for PATHS on a Mac where OSASCRIPT does what the NAS answers."""
        def run(args, timeout, **kwargs):
            self.asked.append(args)
            self.timeout = timeout
            osascript()
            return subprocess.CompletedProcess(args, 0, b"", b"")

        with mock.patch.object(sys, "platform", platform), mock.patch.object(shares, "time", self.clock), \
                mock.patch.object(subprocess, "run", side_effect=run):
            shares.reconnect(list(paths), self.known, log=self.said.append)

    def test_a_share_that_is_gone_is_mounted_again(self):
        sources = self.games / "Sources"
        self.reconnect(sources, osascript=lambda: sources.mkdir(parents=True))
        self.assertEqual(self.asked, [["osascript", "-e", 'mount volume "smb://player@nas.local/Games"']])
        self.assertEqual(self.said, ["smb://player@nas.local/Games"])
        # There at once: nothing to wait for.
        self.assertEqual(self.clock.now, 0)

    def test_a_share_that_no_longer_answers_is_mounted_again(self):
        """Still in /Volumes, but each look at it fails: Python up to 3.13
        let that error out of Path.exists(), and the batch ended on it."""
        sources = self.games / "Sources"
        sources.mkdir(parents=True)
        with silent_disk(self.games) as silent:
            self.reconnect(sources, osascript=silent.clear)
        self.assertEqual((self.said, self.clock.now), (["smb://player@nas.local/Games"], 0))
        with silent_disk(self.games):
            self.reconnect(sources)
        self.assertEqual(self.clock.now, 60)

    def test_a_folder_that_shows_later_is_waited_for(self):
        self.clock.then[7] = lambda: self.games.mkdir()
        self.reconnect(self.games)
        self.assertEqual(self.clock.now, 7)

    def test_a_nas_that_does_not_answer_is_given_up(self):
        """Two minutes at most for each share, and never an error: the batch
        says itself which folder it does not find."""
        def silent():
            self.clock.now += self.timeout
            raise subprocess.TimeoutExpired("osascript", self.timeout)

        self.reconnect(self.games / "Sources", self.builds, osascript=silent)
        self.assertEqual(self.said, ["smb://player@nas.local/Games", "smb://player@nas.local/Builds"])
        self.assertEqual(self.clock.now, 240)

        def missing():
            raise FileNotFoundError("osascript")

        self.reconnect(self.games, osascript=missing)
        self.assertEqual(self.clock.now, 300)

    def test_a_look_says_which_folder_it_waits_for(self):
        """To the app, which stops one that says nothing for long (news.py)."""
        said = io.StringIO()
        with contextlib.redirect_stderr(said), news.told():
            self.reconnect(self.games / "Sources", self.builds)
        self.assertEqual([json.loads(line) for line in said.getvalue().splitlines()],
                         [{"at": "shares.reconnect", "name": "Sources", "disk": ""}, {"at": "shares.reconnect", "name": "Builds", "disk": ""}])

    def test_what_is_never_asked_for(self):
        self.games.mkdir()
        # A folder that is there, one on no share the builder noted, and any
        # elsewhere than on a Mac.
        self.reconnect(self.games, self.volumes / "Games too" / "Sources", self.volumes / "Backup")
        self.reconnect(self.builds, platform="linux")
        self.assertEqual((self.asked, self.said, self.clock.now), ([], [], 0))

    def test_the_share_the_folder_is_on(self):
        """The nearest, when one is mounted inside another; its address never
        ends the script's text."""
        self.known[str(self.games / "Switch")] = 'smb://nas.local/Swi"tch'
        folder = self.games / "Switch" / "Sources"
        self.reconnect(folder, osascript=lambda: folder.mkdir(parents=True))
        self.assertEqual(self.asked, [["osascript", "-e", 'mount volume "smb://nas.local/Switch"']])


class AskedByTheApp(Home):
    def test_the_games_folder_alone(self):
        """For an iPhone that waits for it (BridgeFolders.swift): the NAS of
        the dumps, away, would take its two minutes first."""
        builds, games = Path("/Volumes/Builds/Dumps"), Path("/Volumes/Games/Cartouche")
        known = {"/Volumes/Games": "smb://player@nas.local/Games", "/Volumes/Builds": "smb://player@nas.local/Builds"}
        configs.save(Paths.default(), configs.Config(sources=str(builds), games=str(games), shares=known))
        asked = []

        def reconnect(paths, given, log):
            asked.append(paths)
            self.assertEqual(given, known)

        for folder in ([], ["games"], ["sources"]):
            out = io.StringIO()
            with mock.patch.object(shares, "reconnect", side_effect=reconnect), contextlib.redirect_stdout(out):
                self.assertEqual(api.main(["mount", *folder]), 0, out.getvalue())
            self.assertEqual(json.loads(out.getvalue())["folders"]["games"]["share"], "smb://player@nas.local/Games")
        self.assertEqual(asked, [[builds, games], [games], [builds]])


class NothingAskedByTheOtherTests(Home):
    def test_no_nas_and_no_mark_of_time_machines(self):
        """The other tests' NAS is on no network: looking for it held each of
        five tests two minutes on the CI's Macs, and Time Machine's mark, on
        apps thrown away at once, two minutes more in all."""
        nas = self.tmp / "nas"
        with mock.patch.object(sys, "platform", "darwin"), mock.patch.object(subprocess, "run") as run:
            shares.reconnect([nas / "Builds"], {str(nas): "smb://games@nas.local/Games"}, wait=0)
            macapps.leave_out_of_backups(self.tmp / "Mario Kart World.app")
        run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
