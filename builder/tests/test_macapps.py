"""The games' Mac apps (macapps.py): what their Info.plist says, the name
each gets in the Mac apps folder, finding them there, and putting a new one
in place of the old, never in place of another app, never half; kept in one
file in a games folder that cannot hold an app (a NAS's), and installed on
this Mac from there."""

import errno
import os
import plistlib
import stat
import subprocess
import sys
import threading
import time
import unittest
import warnings
import zipfile
from pathlib import Path
from unittest import mock

from cartouche_builder import macapps

from support import MKW, ODYSSEY, UNREADABLE_INFO_PLIST, Home, listed_otherwise, silent_disk

# The Mac's own, which Home keeps from the tests.
TMUTIL = macapps.TMUTIL


def make_app(path: Path, title_id: str | None = MKW, commit: str = "0123456789ab", **info) -> Path:
    """An app of a few bytes, as nxnative's packer lays it out."""
    (path / "Contents" / "MacOS").mkdir(parents=True, exist_ok=True)
    keys = {"CFBundleName": path.stem, "CFBundleShortVersionString": "1.0.0", **info}
    if title_id:
        keys.update({"DMTitleID": title_id, "DMCommit": commit, "DMChain": "abcdef012345"})
    (path / "Contents" / "Info.plist").write_bytes(plistlib.dumps(keys))
    (path / "Contents" / "MacOS" / "dmhost").write_bytes(b"host " + commit.encode())
    return path


class MacApps(Home):
    def setUp(self):
        super().setUp()
        self.folder = self.tmp / "Applications"
        self.folder.mkdir()
        self.out = self.tmp / "workspace" / ".cartouche-builder" / "out"
        self.out.mkdir(parents=True)

    def test_what_its_info_plist_says(self):
        app = make_app(self.tmp / "Game.app", MKW.lower(), commit="0123456789AB+dirty", CFBundleDisplayName="Mario Kart World", CFBundleIdentifier="org.nxnative.mkw")
        info = macapps.read_info(app)
        self.assertEqual((info.title_id, info.commit, info.dirty, info.chain, info.version), (MKW, "0123456789ab", True, "abcdef012345", "1.0.0"))
        self.assertEqual((info.name, info.bundle_id), ("Mario Kart World", "org.nxnative.mkw"))
        self.assertTrue(macapps.is_games(app, MKW))
        self.assertFalse(macapps.is_games(app, ODYSSEY))
        # Another app, a folder that is no app, an Info.plist that is no plist.
        other = make_app(self.tmp / "Other.app", None)
        self.assertIsNone(macapps.read_info(other).title_id)
        self.assertFalse(macapps.is_games(other, MKW))
        self.assertIsNone(macapps.read_info(self.tmp / "Nothing.app"))
        broken = self.tmp / "Broken.app" / "Contents"
        broken.mkdir(parents=True)
        (broken / "Info.plist").write_bytes(b"not a plist")
        self.assertIsNone(macapps.read_info(broken.parent))
        # One macOS reads and Python's XML parser does not, and a date
        # plistlib cannot read: no game's, whatever plistlib raises.
        (broken / "Info.plist").write_bytes(UNREADABLE_INFO_PLIST)
        with self.assertRaises(Exception):
            plistlib.loads(UNREADABLE_INFO_PLIST)
        self.assertIsNone(macapps.read_info(broken.parent))
        self.assertFalse(macapps.is_games(broken.parent, MKW))
        (broken / "Info.plist").write_bytes(b'<?xml version="1.0"?><plist><dict><key>When</key><date>yesterday</date></dict></plist>')
        self.assertIsNone(macapps.read_info(broken.parent))

    def test_the_games_name_as_nxnative_names_its_app(self):
        self.assertEqual(macapps.clean_name("The Legend of Zelda: Tears of the Kingdom"), "The Legend of Zelda - Tears of the Kingdom")
        self.assertEqual(macapps.clean_name("Fire/Ice : Saga"), "Fire - Ice - Saga")
        self.assertEqual(macapps.clean_name(" .Odd\tname​. "), "Odd name")
        self.assertEqual(macapps.clean_name("..."), "Game")
        self.assertEqual(len(macapps.clean_name("A" * 300)), 120)

    def test_the_name_it_gets_in_the_folder(self):
        self.assertEqual(macapps.target_name(self.folder, MKW, "Mario Kart World"), "Mario Kart World.app")
        # The game's own app there keeps its name; another app's name is not taken.
        make_app(self.folder / "Mario Kart World.app", MKW)
        self.assertEqual(macapps.target_name(self.folder, MKW, "Mario Kart World"), "Mario Kart World.app")
        self.assertEqual(macapps.target_name(self.folder, ODYSSEY, "Mario Kart World"), f"Mario Kart World [{ODYSSEY}].app")
        make_app(self.folder / "Super Mario Odyssey.app", None)
        self.assertEqual(macapps.target_name(self.folder, ODYSSEY, "Super Mario Odyssey"), f"Super Mario Odyssey [{ODYSSEY}].app")
        # The name the player gave it in the Finder, while it is still the game's or gone.
        make_app(self.folder / "MKW.app", MKW)
        self.assertEqual(macapps.target_name(self.folder, MKW, "Mario Kart World", "MKW.app"), "MKW.app")
        self.assertEqual(macapps.target_name(self.folder, MKW, "Mario Kart World", "Gone.app"), "Gone.app")
        self.assertEqual(macapps.target_name(self.folder, ODYSSEY, "Super Mario Odyssey", "MKW.app"), f"Super Mario Odyssey [{ODYSSEY}].app")
        # A link of that name is no app of the game's.
        (self.folder / "Link.app").symlink_to(self.folder / "MKW.app")
        self.assertEqual(macapps.target_name(self.folder, MKW, "Link"), f"Link [{MKW}].app")

    def test_finding_the_games_apps(self):
        make_app(self.folder / "B.app", MKW)
        make_app(self.folder / "A.app", MKW)
        make_app(self.folder / "Odyssey.app", ODYSSEY)
        make_app(self.folder / "Safari.app", None)
        make_app(self.folder / ".Hidden.app", ODYSSEY)
        (self.folder / "Notes.txt").write_text("not an app")
        # An app whose Info.plist Python cannot read keeps none of them from being found.
        unreadable = make_app(self.folder / "Some App.app", None)
        (unreadable / "Contents" / "Info.plist").write_bytes(UNREADABLE_INFO_PLIST)
        self.assertEqual(macapps.index(self.folder), {MKW: self.folder / "A.app", ODYSSEY: self.folder / "Odyssey.app"})
        self.assertEqual(macapps.index(self.tmp / "none"), {})
        self.assertEqual(macapps.index(None), {})
        self.assertEqual(macapps.find(self.folder, MKW, "B.app"), self.folder / "B.app")
        self.assertEqual(macapps.find(self.folder, MKW, "Odyssey.app"), self.folder / "A.app")
        self.assertEqual(macapps.find(self.folder, MKW.lower()), self.folder / "A.app")
        self.assertIsNone(macapps.find(self.folder, "0100A0000E2F0000"))
        self.assertIsNone(macapps.find(None, MKW))

    def test_a_disk_that_stopped_answering_is_no_empty_folder(self):
        """Taken for an empty one, it had the games' apps built again; and
        the file it keeps an app in is as good as it was."""
        nas = self.tmp / "nas"
        packed = nas / f"Mario Kart World [{MKW}].app.zip"
        macapps.pack(make_app(self.folder / "Mario Kart World.app", MKW), packed)
        self.assertEqual(macapps.index_packed(nas), {MKW: packed})
        size = macapps.unpacked_size(packed)
        self.assertGreater(size, 0)
        broken = OSError(errno.EIO, "Input/output error", str(packed))
        with silent_disk(nas), mock.patch.object(zipfile, "ZipFile", side_effect=broken):
            for look in (lambda: macapps.index_packed(nas), lambda: macapps.index(nas), lambda: macapps.unpacked_size(packed)):
                with self.assertRaises(OSError):
                    look()
        # Another file than an app's is refused as before, in the player's words.
        packed.write_bytes(b"no app")
        with self.assertRaises(ValueError):
            macapps.unpacked_size(packed)

    def built(self, commit: str = "0123456789ab") -> Path:
        """What nxnative leaves in the workspace: the app, and its packer's files beside it."""
        app = make_app(self.out / f"{MKW}.app", MKW, commit)
        Path(f"{app}.key").write_text("key\n")
        make_app(Path(f"{app}.partial"), MKW)
        return app

    def test_a_new_app_in_place_of_the_old(self):
        old = make_app(self.folder / "Mario Kart World.app", MKW, "111111111111")
        (old / "Contents" / "Resources").mkdir()
        (old / "Contents" / "Resources" / "stale.bin").write_bytes(b"old")
        built = self.built("222222222222")
        target = macapps.deliver(built, self.folder, "Mario Kart World.app")
        self.assertEqual(target, self.folder / "Mario Kart World.app")
        self.assertEqual(macapps.read_info(target).commit, "222222222222")
        self.assertFalse((target / "Contents" / "Resources" / "stale.bin").exists())
        # Nothing of it in the workspace, nothing half in the folder.
        self.assertEqual(sorted(p.name for p in self.out.iterdir()), [])
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["Mario Kart World.app"])

    def test_copied_whole_to_another_disk(self):
        built = self.built()
        with mock.patch.object(macapps, "same_volume", return_value=False):
            target = macapps.deliver(built, self.folder, "Mario Kart World.app")
        self.assertEqual((target / "Contents" / "MacOS" / "dmhost").read_bytes(), b"host 0123456789ab")
        self.assertFalse(built.exists())
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["Mario Kart World.app"])

    def test_stopped_or_failed_on_the_way_the_old_app_stays(self):
        old = make_app(self.folder / "Mario Kart World.app", MKW, "111111111111")
        stop = threading.Event()
        stop.set()
        built = self.built("222222222222")
        with self.assertRaises(InterruptedError):
            macapps.deliver(built, self.folder, "Mario Kart World.app", stop=stop)
        self.assertEqual(macapps.read_info(old).commit, "111111111111")
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["Mario Kart World.app"])
        # A copy to another disk that fails half way.
        calls = []

        def failing(src, dst, *args, **kwargs):
            calls.append(src)
            if len(calls) > 1:
                raise OSError(28, "No space left on device")
            return src

        with mock.patch.object(macapps, "same_volume", return_value=False), mock.patch.object(macapps.shutil, "copy2", side_effect=failing):
            with self.assertRaises(OSError):
                macapps.deliver(built, self.folder, "Mario Kart World.app")
        self.assertEqual(macapps.read_info(old).commit, "111111111111")
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["Mario Kart World.app"])

    def test_what_nxnative_left_is_forgotten(self):
        built = self.built()
        Path(f"{built}.old").mkdir()
        macapps.forget_built(built)
        self.assertEqual(list(self.out.iterdir()), [])
        macapps.forget_built(built)  # nothing left: no error

    def test_a_game_running_from_its_app(self):
        app = self.folder / "Mario Kart World.app"
        lines = f"/sbin/launchd\n{app}/Contents/MacOS/nxnative\n{app}/Contents/MacOS/dmhost --game x\n"
        with mock.patch.object(macapps.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, lines, "")):
            self.assertTrue(macapps.running(app))
            self.assertFalse(macapps.running(self.folder / "Mario Kart.app"))
        with mock.patch.object(macapps.subprocess, "run", side_effect=OSError("no ps")):
            self.assertFalse(macapps.running(app))

    # ---- Kept in one file ------------------------------------------------------------

    def test_where_the_apps_are_kept(self):
        """As they are on this Mac's own kind of disk (APFS, Mac OS
        Extended), in one file on a NAS's share or on a disk formatted for
        Windows; as they are when the Mac cannot tell."""
        games = self.tmp / "Games"
        games.mkdir()

        def mounted(kind):
            return (f"/dev/disk9s1 on /Volumes/Nowhere ({kind}, local)\n"
                    f"//player@nas.local/Games on {self.tmp} ({kind}, nodev, nosuid, mounted by player)\n")

        self.assertEqual(macapps.filesystem(games, mounted("smbfs")), "smbfs")
        for kind, holds in (("apfs", True), ("hfs", True), ("smbfs", False), ("exfat", False), ("msdos", False), ("nfs", False)):
            self.assertEqual(macapps.holds_apps(games, mounted(kind)), holds, kind)
        self.assertIsNone(macapps.filesystem(games, "map auto_home on /System/Volumes/Data/home (autofs, automounted)\n"))
        self.assertTrue(macapps.holds_apps(games, ""))
        self.assertTrue(macapps.holds_apps(self.tmp / "Not there", mounted("smbfs")))
        # A share the builder knows, mounted or not.
        self.assertFalse(macapps.holds_apps(games, "", shares=[str(self.tmp)]))
        self.assertTrue(macapps.holds_apps(games, "", shares=["/Volumes/Games"]))
        # The tests' own way to say it.
        with mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1"}):
            self.assertFalse(macapps.holds_apps(games, mounted("apfs")))
        with mock.patch.dict(os.environ, {macapps.PACKED_ENV: "0"}):
            self.assertTrue(macapps.holds_apps(games, mounted("smbfs"), shares=[str(self.tmp)]))

    def packed_app(self, commit="222222222222"):
        """A game's app as nxnative lays it out, with its launcher and a
        framework's link, kept in one file in a NAS's games folder."""
        app = make_app(self.out / f"{MKW}.app", MKW, commit)
        launcher = app / "Contents" / "MacOS" / "nxnative"
        launcher.write_text("#!/bin/sh\n")
        launcher.chmod(0o755)
        versions = app / "Contents" / "Frameworks" / "Host.framework" / "Versions"
        (versions / "A").mkdir(parents=True)
        (versions / "A" / "Host").write_bytes(b"host")
        os.symlink("A", versions / "Current")
        named = macapps.named(app, "Mario Kart World")
        self.assertEqual(named.name, "Mario Kart World.app")
        library = self.tmp / "NAS" / "Jeux"
        packed = library / macapps.packed_name("Mario Kart World", MKW)
        self.assertEqual(macapps.pack(named, packed), packed.stat().st_size)
        macapps.forget_built(app)
        self.assertEqual(list(self.out.iterdir()), [])
        return packed

    def test_an_app_with_an_accent_in_its_name_is_forgotten_by_that_name(self):
        """On a disk that lists it in another form than the one it opens, its
        folder never emptied (errno 66 on macOS), and a game that was
        delivered was said to have failed: it goes by the name it was given,
        as does what a build that was cut left."""
        built = self.out / f"{MKW}.app"
        app = macapps.named(make_app(built), "Café Kart")
        with listed_otherwise():
            self.assertIsNone(macapps.forget_built(built, app))
        self.assertEqual(list(self.out.iterdir()), [])
        # Cut before it was forgotten: the next build's takes its place.
        macapps.named(make_app(built, commit="111111111111"), "Café Kart")
        make_app(built, commit="222222222222")
        with listed_otherwise():
            app = macapps.named(built, "Café Kart")
        self.assertEqual((app.name, macapps.read_info(app).commit), ("Café Kart.app", "222222222222"))

    def test_what_a_disk_does_not_let_go_stays(self):
        """An app the builder cannot remove once it is delivered is no less
        delivered: the error is told, never raised, and the rest goes."""
        refusal = OSError(errno.ENOTEMPTY, os.strerror(errno.ENOTEMPTY))
        remove = macapps.remove_tree

        def refusing(path):
            if path == self.out / f"{MKW}.app":
                raise refusal
            remove(path)

        built = self.built()
        Path(f"{built}.key").write_bytes(b"key")
        with mock.patch.object(macapps, "remove_tree", refusing):
            self.assertIs(macapps.forget_built(built), refusal)
            self.assertEqual([p.name for p in self.out.iterdir()], [built.name])
            with mock.patch.object(macapps, "same_volume", return_value=False):
                delivered = macapps.deliver(built, self.folder, "Mario Kart World.app")
        self.assertTrue(macapps.is_games(delivered, MKW))

    def test_kept_in_one_file_and_installed_whole(self):
        packed = self.packed_app()
        library = packed.parent
        self.assertEqual(sorted(p.name for p in library.iterdir()), [f"Mario Kart World [{MKW}].app.zip"])
        self.assertEqual(macapps.index_packed(library), {MKW: packed})
        # Installed under the game's name, its launcher still executable,
        # its links still links.
        old = make_app(self.folder / "Mario Kart World.app", MKW, "111111111111")
        heard = []
        installed = macapps.install(packed, self.folder, MKW, old.name, progress=lambda done, total: heard.append((done, total)))
        self.assertEqual(installed, old)
        self.assertEqual(macapps.read_info(installed).commit, "222222222222")
        self.assertTrue(os.access(installed / "Contents" / "MacOS" / "nxnative", os.X_OK))
        current = installed / "Contents" / "Frameworks" / "Host.framework" / "Versions" / "Current"
        self.assertEqual((os.readlink(current), (current / "Host").read_bytes()), ("A", b"host"))
        total = macapps.unpacked_size(packed)
        self.assertEqual(heard[-1], (total, total))
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["Mario Kart World.app"])
        # The file stays in the games folder.
        self.assertTrue(packed.is_file())
        # Kept again of a new build: in place of the old file, never half.
        stop = threading.Event()
        stop.set()
        app = macapps.named(make_app(self.out / f"{MKW}.app", MKW, "333333333333"), "Mario Kart World")
        with self.assertRaises(InterruptedError):
            macapps.pack(app, packed, stop=stop)
        self.assertEqual(sorted(p.name for p in library.iterdir()), [packed.name])
        macapps.pack(app, packed)
        self.assertEqual(sorted(p.name for p in library.iterdir()), [packed.name])
        macapps.install(packed, self.folder, MKW, installed.name)
        self.assertEqual(macapps.read_info(installed).commit, "333333333333")

    def test_a_stop_waits_for_no_nas(self):
        """The player's Stop ends ditto at once; one that reads from a NAS that
        stopped answering, which no signal ends before the NAS answers, is
        not waited for."""
        stop = threading.Event()
        stop.set()
        began = time.monotonic()
        with self.assertRaises(InterruptedError):
            macapps._run([sys.executable, "-c", "import time; time.sleep(60)"], stop)
        self.assertLess(time.monotonic() - began, 30)
        stuck = mock.Mock(spec=subprocess.Popen)
        stuck.communicate.side_effect = lambda timeout=None: (_ for _ in ()).throw(subprocess.TimeoutExpired("ditto", timeout or 0))
        macapps._end(stuck)
        self.assertEqual(stuck.mock_calls, [mock.call.terminate(), mock.call.communicate(timeout=5),
                                            mock.call.kill(), mock.call.communicate(timeout=5)])

    def test_this_macs_copy_is_left_out_of_time_machine(self):
        """This Mac's copy of the file the games folder keeps, out of Time
        Machine's backups, as the iPhone's installed games are out of its own
        (decision 153); the file stays in the player's storage, unmarked."""
        packed = self.packed_app()
        with mock.patch.object(macapps, "leave_out_of_backups", return_value=True) as leave:
            installed = macapps.install(packed, self.folder, MKW, "Mario Kart World.app")
            # Made again of a new build: marked again, the new app coming
            # without the old one's mark.
            macapps.install(packed, self.folder, MKW, installed.name)
        self.assertEqual(leave.call_args_list, [mock.call(installed), mock.call(installed)])
        # An app the games folder keeps as it is, the player's own: never.
        with mock.patch.object(macapps, "leave_out_of_backups") as leave:
            macapps.deliver(make_app(self.out / f"{MKW}.app"), self.tmp / "Games", "Mario Kart World.app")
        leave.assert_not_called()

    def test_tmutils_mark(self):
        app = make_app(self.folder / "Mario Kart World.app")
        tool = self.tmp / "tmutil"
        tool.write_text("")
        ran = []

        def answer(code=0, error=None):
            def run(args, **kwargs):
                ran.append(args)
                if error is not None:
                    raise error
                return subprocess.CompletedProcess(args, code, b"", b"")
            return run

        def leave(run):
            with mock.patch.object(sys, "platform", "darwin"), mock.patch.object(macapps, "TMUTIL", str(tool)), \
                    mock.patch.object(subprocess, "run", side_effect=run):
                return macapps.leave_out_of_backups(app)

        # A sticky exclusion, which goes with the app and needs no administrator.
        self.assertTrue(leave(answer()))
        self.assertEqual(ran, [[str(tool), "addexclusion", str(app)]])
        # Refused, or tmutil gone wrong: said, never raised.
        self.assertFalse(leave(answer(code=1)))
        self.assertFalse(leave(answer(error=OSError("no tmutil"))))
        self.assertFalse(leave(answer(error=subprocess.TimeoutExpired("tmutil", 30))))
        # Elsewhere than on a Mac, or without tmutil: nothing runs.
        ran.clear()
        with mock.patch.object(sys, "platform", "linux"), mock.patch.object(subprocess, "run", side_effect=answer()):
            self.assertFalse(macapps.leave_out_of_backups(app))
        with mock.patch.object(sys, "platform", "darwin"), mock.patch.object(macapps, "TMUTIL", str(self.tmp / "none")), \
                mock.patch.object(subprocess, "run", side_effect=answer()):
            self.assertFalse(macapps.leave_out_of_backups(app))
        self.assertEqual(ran, [])

    @unittest.skipUnless(sys.platform == "darwin" and os.path.exists(TMUTIL), "tmutil is a Mac's")
    def test_on_a_mac_the_copy_carries_time_machines_mark(self):
        """On a Mac, the mark Time Machine reads, on the copy installed and
        on none of the games folder's files."""
        packed = self.packed_app()
        with mock.patch.object(macapps, "TMUTIL", TMUTIL):
            installed = macapps.install(packed, self.folder, MKW, "Mario Kart World.app")

        def marked(path):
            return subprocess.run(["/usr/bin/xattr", "-p", "com.apple.metadata:com_apple_backup_excludeItem", str(path)],
                                  capture_output=True).returncode == 0

        self.assertTrue(marked(installed))
        self.assertFalse(marked(packed))

    def test_a_file_that_is_not_the_games_app_is_refused(self):
        library = self.tmp / "NAS"
        library.mkdir()
        old = make_app(self.folder / "Mario Kart World.app", MKW, "111111111111")

        def zipped(name, entries):
            """A zip of ENTRIES, in order: a name and its bytes, or a link
            ("->", where it leads)."""
            path = library / name
            with warnings.catch_warnings(), zipfile.ZipFile(path, "w") as archive:
                warnings.simplefilter("ignore")  # a name twice
                for entry, data in entries:
                    if isinstance(data, tuple):
                        link = zipfile.ZipInfo(entry)
                        link.create_system = 3
                        link.external_attr = (stat.S_IFLNK | 0o755) << 16
                        archive.writestr(link, data[1])
                    else:
                        archive.writestr(entry, data)
            return path

        info = plistlib.dumps({"DMTitleID": MKW})
        app = "Mario Kart World.app/Contents"
        out = str(self.tmp)
        cases = {
            "not a zip": library / "Broken.app.zip",
            "outside": zipped("Outside.app.zip", [(f"{app}/Info.plist", info), ("../../escaped.txt", b"x")]),
            "absolute": zipped("Absolute.app.zip", [(f"{app}/Info.plist", info), (f"{out}/escaped.txt", b"x")]),
            "under a link": zipped("Link.app.zip", [(f"{app}/Info.plist", info), (f"{app}/Out", ("->", out)), (f"{app}/Out/escaped.txt", b"x")]),
            "a name twice": zipped("Twice.app.zip", [(f"{app}/Info.plist", info), (f"{app}/Out", ("->", f"{out}/escaped.txt")), (f"{app}/Out", b"x")]),
            "another game's": zipped("Odyssey.app.zip", [("Super Mario Odyssey.app/Contents/Info.plist", plistlib.dumps({"DMTitleID": ODYSSEY}))]),
            "two apps": zipped("Two.app.zip", [("A.app/Contents/Info.plist", info), ("B.app/Contents/Info.plist", info)]),
        }
        cases["not a zip"].write_bytes(b"not a zip")
        for case, path in cases.items():
            with self.subTest(case):
                with self.assertRaises(ValueError):
                    macapps.install(path, self.folder, MKW, old.name)
                self.assertEqual(macapps.read_info(old).commit, "111111111111")
                self.assertEqual(sorted(p.name for p in self.folder.iterdir()), [old.name])
                self.assertFalse((self.tmp / "escaped.txt").exists())
        # A link inside the app, as a framework's, is the app's.
        fine = zipped("Fine.app.zip", [(f"{app}/Info.plist", info), (f"{app}/Frameworks/Host.framework/Versions/A/Host", b"host"),
                                       (f"{app}/Frameworks/Host.framework/Versions/Current", ("->", "A"))])
        macapps.refuse_unsafe(fine)
        fine.unlink()
        # Files named after a game, that are no app of it: never listed as
        # one, never in place of its own.
        self.assertEqual(macapps.index_packed(library), {})
        (library / f".Mario Kart World [{MKW}].app.zip.builder-partial").write_bytes(b"half")
        (library / f"Mario Kart World [{MKW}].ipa").write_bytes(b"ipa")
        self.assertEqual(macapps.index_packed(library), {})
