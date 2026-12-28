import errno
import hashlib
import json
import os
import re
import shutil
import time
import unittest
import zipfile
from pathlib import Path
from unittest import mock

from cartouche_builder import identify, library, titles

from support import (HOLLOW, MKW, ODYSSEY, WONDER, WONDER_2, ZELDA, Home, copied_long_ago, files_looked_at, make_dump, make_nsp, make_nup, make_romfs_image,
                     make_xci, make_zip_dump, npdm, silent_disk, write_keys)


class TitleIds(unittest.TestCase):
    def test_base_of_an_update_and_dlc(self):
        self.assertEqual(titles.base_title_id("010015100B514800"), "010015100B514000")
        self.assertEqual(titles.base_title_id("010015100B514000"), "010015100B514000")
        self.assertEqual(titles.base_title_id("010015100B515001"), "010015100B514000")

    def test_the_game_of_a_switch_2_program(self):
        # Its own program's, with the index of its upgrade pack for a
        # Nintendo Switch 2 Edition; its update's is that of what it updates.
        self.assertEqual([titles.game_title_id(i) for i in (WONDER_2, "040015100B514801", MKW, "0400C3F00006E800")], [WONDER_2, WONDER_2, MKW, MKW])
        # Its DLC keep the ID of their application, as a Switch game's do.
        self.assertEqual(titles.game_title_id("0400C3F00006F001"), MKW)
        self.assertEqual([titles.game_title_id(i) for i in (WONDER, "010015100B514800", "010015100B514801", "010015100B515001")], [WONDER] * 4)

    def test_one_game_on_both_consoles(self):
        for package in (WONDER, WONDER_2, "040015100B514801", "010015100B514800", "010015100B515001"):
            self.assertEqual(titles.application_id(package), WONDER, package)
        for other in (ODYSSEY, MKW, "010015100B516000", "040015100B512000"):
            self.assertNotEqual(titles.application_id(other), WONDER, other)

    def test_ids_in_names(self):
        name = "Super Mario Bros. Wonder [010015100B514800][v327680].nsp"
        self.assertEqual(titles.ids_in_name(name), ["010015100B514800"])
        self.assertEqual(titles.ids_in_name("MKW 0400C3F00006E000.nup"), [MKW])
        self.assertEqual(titles.ids_in_name("Game [v0].nsp"), [])

    def test_label(self):
        self.assertEqual(titles.label("Super Mario Odyssey [0100000000010000][v0].nsp"), "Super Mario Odyssey")
        self.assertEqual(titles.label("[0100000000010000]"), "[0100000000010000]")

    def test_npdm(self):
        self.assertEqual(titles.npdm_title_id(npdm(MKW)), MKW)
        self.assertIsNone(titles.npdm_title_id(b"META" + bytes(10)))
        self.assertIsNone(titles.npdm_title_id(npdm("0400C3F00006E800")))  # not an application's ID
        self.assertIsNone(titles.npdm_title_id(npdm("010015100B514001")))
        self.assertEqual(titles.npdm_title_id(npdm(WONDER_2)), WONDER_2)


class Discovery(Home):
    def sources(self) -> Path:
        root = self.tmp / "sources"
        packages = root / "Super Mario Odyssey"
        packages.mkdir(parents=True)
        (packages / "Super Mario Odyssey [0100000000010000][v0].nsp").write_bytes(b"x" * 10)
        (packages / "Super Mario Odyssey [0100000000010800][v262144].NSP").write_bytes(b"x" * 5)
        (packages / "._Super Mario Odyssey [0100000000010000][v0].nsp").write_bytes(b"apple double")
        make_dump(root / "Mario Kart World", MKW)
        make_zip_dump(root / "Hollow" / "hollow.zip", HOLLOW)
        (root / "Loose [0100000000010000][v0].nsp").write_bytes(b"x")
        (root / "Empty").mkdir()
        (root / ".hidden").mkdir()
        return root

    def test_finds_each_kind(self):
        found = library.discover(self.sources(), {MKW: "Mario Kart World"})
        kinds = {g.title_id: g.kind for g in found.games}
        self.assertEqual(kinds, {ODYSSEY: "packages", MKW: "dump", HOLLOW: "zip"})
        odyssey = next(g for g in found.games if g.title_id == ODYSSEY)
        self.assertEqual(len(odyssey.inputs), 2)  # without the AppleDouble file
        self.assertTrue(odyssey.needs_keys)
        mkw = next(g for g in found.games if g.title_id == MKW)
        self.assertEqual(mkw.display_name, "Mario Kart World")
        self.assertFalse(mkw.needs_keys)
        hollow = next(g for g in found.games if g.title_id == HOLLOW)
        self.assertEqual(hollow.zip_root, "Game")
        issues = "\n".join(found.issues)
        self.assertIn("Loose", issues)
        self.assertIn("Empty", issues)
        self.assertNotIn(".hidden", issues)

    def test_a_folders_listing_says_what_each_entry_is(self):
        """Each file asked of the disk once, for its size, and a link for
        what it leads to: a NAS answers each of these in its own time."""
        root = self.tmp / "sources"
        folder = root / "Super Mario Odyssey"
        base = make_nsp(folder / "Super Mario Odyssey [0100000000010000][v0].nsp", [("a.nca", b"nca")])
        update = make_nsp(self.tmp / "elsewhere" / "update.nsp", [("b.nca", b"update")])
        linked = folder / "Super Mario Odyssey [0100000000010800][v262144].nsp"
        linked.symlink_to(update)
        (folder / "Gone [0100000000010800][v327680].nsp").symlink_to(self.tmp / "nowhere")
        with files_looked_at(root, ".nsp") as looked:
            [odyssey] = library.discover(root).games
        self.assertEqual((odyssey.inputs, odyssey.size), ([base, linked], base.stat().st_size + update.stat().st_size))
        self.assertEqual(sorted(looked), [str(base), str(linked)])

    def test_a_zipped_dump_loose_beside_other_games_packages(self):
        # All of them loose in one folder: the ZIP is a game too, and one that
        # holds no dump beside a game's packages is no issue.
        root = self.tmp / "loose"
        make_nsp(root / "Odyssey [0100000000010000][v0].nsp", [("a.nca", b"nca")])
        make_zip_dump(root / "Hollow.zip", HOLLOW)
        with zipfile.ZipFile(root / "Manual.zip", "w") as archive:
            archive.writestr("manual.pdf", b"%PDF")
        found = library.discover(root)
        self.assertEqual({g.title_id: g.kind for g in found.games}, {ODYSSEY: "packages", HOLLOW: "zip"})
        self.assertEqual(found.issues, [])
        # Alone in a folder, a ZIP that holds no dump still says why.
        (root / "Odyssey [0100000000010000][v0].nsp").unlink()
        (root / "Hollow.zip").unlink()
        self.assertEqual(len(library.discover(root).issues), 1)

    def test_smallest_first(self):
        found = library.discover(self.sources())
        sizes = [g.size for g in found.games]
        self.assertEqual(sizes, sorted(sizes))

    def test_same_game_twice(self):
        root = self.sources()
        make_dump(root / "Mario Kart World copy", MKW)
        found = library.discover(root)
        self.assertEqual([g.title_id for g in found.games].count(MKW), 1)
        self.assertTrue(any("copy" in i for i in found.issues))

    def test_short_tag_needs_a_profile(self):
        root = self.tmp / "sources"
        folder = root / "Odyssey [010000000001000]"
        folder.mkdir(parents=True)
        (folder / "game.nup").write_bytes(b"nup")
        self.assertEqual(library.discover(root).games, [])
        found = library.discover(root, {ODYSSEY: "Super Mario Odyssey"})
        self.assertEqual([g.title_id for g in found.games], [ODYSSEY])

    def test_missing_sources(self):
        with self.assertRaises(FileNotFoundError):
            library.discover(self.tmp / "nowhere")

    def test_fingerprint_follows_the_files(self):
        root = self.sources()
        game = next(g for g in library.discover(root).games if g.title_id == MKW)
        before = game.fingerprint()
        self.assertEqual(before, game.fingerprint())
        target = root / "Mario Kart World" / "base" / "romfs" / "data.bin"
        target.write_bytes(b"other romfs")
        self.assertNotEqual(before, game.fingerprint())


class FilesGoneDuringTheLook(Home):
    """A file the look found that is gone before it is measured, as when the
    player moves it away, or another program writes and removes it, as the
    look goes through the folder: the look goes on, the file counts for
    nothing, and the next look no longer finds it. Before, the whole look
    ended on it (FileNotFoundError), and the app showed no game at all."""

    def test_a_package_gone_before_its_size_is_read(self):
        root = self.tmp / "sources"
        base = make_nsp(root / "Super Mario Odyssey" / "Super Mario Odyssey [0100000000010000][v0].nsp", [("a.nca", b"nca")])
        update = make_nsp(root / "Super Mario Odyssey" / "Super Mario Odyssey [0100000000010800][v262144].nsp", [("b.nca", b"update")])
        packages = library._Look._packages

        def gone_after_the_listing(look, folder, found, top):
            update.unlink()
            return packages(look, folder, found, top)

        with mock.patch.object(library._Look, "_packages", gone_after_the_listing):
            found = library.discover(root)
        odyssey = next(g for g in found.games if g.title_id == ODYSSEY)
        self.assertEqual(odyssey.size, base.stat().st_size)
        self.assertEqual([g.title_id for g in library.discover(root).games], [ODYSSEY])

    def test_a_file_of_a_dump_gone_before_its_size_is_read(self):
        root = self.tmp / "sources"
        dump = make_dump(root / "Mario Kart World", MKW)
        files = [dump / "base" / "exefs" / "main.npdm", dump / "base" / "exefs" / "main", dump / "base" / "romfs" / "data.bin"]
        gone = dump / "base" / "romfs" / "gone.bin"
        gone.write_bytes(b"moved away as the look goes through its folder")
        looked = os.stat

        def gone_after_the_listing(path, *args, **kwargs):
            # Listed with its folder, gone as the look comes to it.
            if os.fspath(path) == str(gone):
                gone.unlink(missing_ok=True)
            return looked(path, *args, **kwargs)

        with mock.patch("os.stat", gone_after_the_listing):
            found = library.discover(root, {MKW: "Mario Kart World"})
        mkw = next(g for g in found.games if g.title_id == MKW)
        self.assertFalse(gone.exists())
        self.assertEqual(mkw.size, sum(p.stat().st_size for p in files))
        self.assertEqual(mkw.walk.fingerprint, mkw.fingerprint())


def as_before(folder: Path) -> tuple[int, str]:
    """The size and the fingerprint of the dump in FOLDER as the builder
    made them before its walks (library.walk_dump): every path under it,
    in the order of paths, but for the AppleDouble "._" ones, what nxnative
    made there and what is no file, each looked at again for its size and
    its time. A build recorded with them is not made again for nothing."""
    made_by_nxnative = re.compile(r"(?i).*_build|.*\.ipa|.*\.app")
    files = sorted(p for p in folder.rglob("*")
                   if not p.name.startswith("._") and not made_by_nxnative.fullmatch(p.relative_to(folder).parts[0]) and p.is_file())
    digest = hashlib.sha256(b"dump")
    for path in files:
        info = path.stat()
        digest.update(f"\0{path.relative_to(folder).as_posix()}\0{info.st_size}\0{info.st_mtime_ns}".encode())
    return sum(p.stat().st_size for p in files), digest.hexdigest()[:24]


class DumpWalks(Home):
    """A dump's files, walked once each look, and while a batch runs (TRUST)
    not at all when none of its folders changed: on a disk the batch's builds
    used, a look at each of a dump's tens of thousands of files took longer
    than the 15 minutes the app waits for the library, again and again
    (builder.error origin library, kind timeout)."""

    def setUp(self):
        super().setUp()
        self.root = self.tmp / "sources"
        self.dump = make_dump(self.root / "Mario Kart World", MKW)
        self.romfs = self.dump / "base" / "romfs"
        for index in range(40):
            (self.romfs / "Course" / f"{index % 4}").mkdir(parents=True, exist_ok=True)
            (self.romfs / "Course" / f"{index % 4}" / f"course{index}.bin").write_bytes(b"c" * index)
        self.cache = self.tmp / "dumps.json"

    def look(self, trust: bool) -> library.Game:
        found = library.discover(self.root, {MKW: "Mario Kart World"}, walks=library.DumpWalks(self.cache, trust=trust))
        return next(g for g in found.games if g.title_id == MKW)

    def test_its_size_and_fingerprint_are_as_before(self):
        # Hidden files, links, AppleDouble files, what nxnative made beside
        # the dump, and paths whose order is not their text's ("a/x" before
        # "a-b/x", as Path sorted them).
        (self.romfs / ".hidden.bin").write_bytes(b"hidden")
        (self.romfs / "._course0.bin").write_bytes(b"apple double")
        (self.romfs / "._Folder").mkdir()
        (self.romfs / "._Folder" / "inner.bin").write_bytes(b"inner")
        (self.romfs / "a").mkdir()
        (self.romfs / "a" / "x.bin").write_bytes(b"a")
        (self.romfs / "a-b").mkdir()
        (self.romfs / "a-b" / "x.bin").write_bytes(b"a-b")
        (self.romfs / "a.b").write_bytes(b"a.b")
        (self.romfs / "linked.bin").symlink_to(self.romfs / "a" / "x.bin")
        (self.romfs / "linked folder").symlink_to(self.romfs / "a", target_is_directory=True)
        (self.dump / f"{MKW}_build" / "romfs").mkdir(parents=True)
        (self.dump / f"{MKW}_build" / "romfs" / "extracted.bin").write_bytes(b"made by nxnative")
        (self.dump / "MarioKartWorld.ipa").write_bytes(b"made by nxnative")
        (self.dump / "Mario Kart World.app" / "Contents").mkdir(parents=True)
        (self.dump / "Mario Kart World.app" / "Contents" / "Info.plist").write_bytes(b"made by nxnative")
        size, fingerprint = as_before(self.dump)
        mkw = self.look(trust=False)
        self.assertEqual((mkw.size, mkw.walk.fingerprint, mkw.fingerprint()), (size, fingerprint, fingerprint))
        self.assertEqual(library.walk_dump(self.dump).fingerprint, fingerprint)

    def test_a_dump_whose_folders_did_not_change_is_not_read_again_while_a_batch_runs(self):
        copied_long_ago(self.dump)
        before = self.look(trust=False)
        with files_looked_at(self.dump) as looked:
            during = self.look(trust=True)
        self.assertEqual(looked, [])
        self.assertEqual((during.size, during.walk.fingerprint), (before.size, before.walk.fingerprint))
        # Without TRUST, as when no batch runs, each file is looked at, once.
        with files_looked_at(self.dump) as looked:
            self.look(trust=False)
        self.assertEqual(len(looked), 41)
        self.assertEqual(len(set(looked)), 41)

    def test_a_file_added_removed_or_renamed_is_seen_while_a_batch_runs(self):
        copied_long_ago(self.dump)
        size = self.look(trust=False).size
        (self.romfs / "Course" / "2" / "new.bin").write_bytes(b"new course")
        self.assertEqual(self.look(trust=True).size, size + len(b"new course"))
        copied_long_ago(self.dump)
        self.look(trust=False)
        (self.romfs / "Course" / "3" / "course3.bin").unlink()
        self.assertEqual(self.look(trust=True).size, size + len(b"new course") - 3)
        copied_long_ago(self.dump)
        before = self.look(trust=False)
        (self.romfs / "Course" / "0" / "course4.bin").rename(self.romfs / "Course" / "0" / "renamed.bin")
        self.assertNotEqual(self.look(trust=True).walk.fingerprint, before.walk.fingerprint)

    def test_a_file_changed_in_place_is_seen_once_no_batch_runs(self):
        copied_long_ago(self.dump)
        before = self.look(trust=False)
        (self.romfs / "Course" / "1" / "course5.bin").write_bytes(b"a course of the player's own")
        # It changes no folder: while a batch runs, the dump is as it was.
        self.assertEqual(self.look(trust=True).walk.fingerprint, before.walk.fingerprint)
        after = self.look(trust=False)
        self.assertNotEqual(after.walk.fingerprint, before.walk.fingerprint)
        self.assertEqual(after.size, before.size - 5 + len(b"a course of the player's own"))

    def test_a_walk_begun_as_a_folder_changed_is_made_again(self):
        copied_long_ago(self.dump)
        changed = os.stat(self.romfs / "Course" / "2").st_mtime_ns
        # The walk began in the tick of the folder's last change: a file added
        # to it after the walk's look at it may leave its time as it was.
        with mock.patch.object(library.time, "time_ns", return_value=changed + 1):
            self.look(trust=False)
        with files_looked_at(self.dump) as looked:
            self.look(trust=True)
        self.assertEqual(len(looked), 41)
        # Walked again well after it, the dump is taken as that walk found it.
        with files_looked_at(self.dump) as looked:
            self.look(trust=True)
        self.assertEqual(looked, [])

    def test_another_copy_of_the_dump_is_walked_again(self):
        copied_long_ago(self.dump)
        before = self.look(trust=False)
        kept = self.tmp / "Mario Kart World, kept"
        self.dump.rename(kept)
        # A copy of it in its place, its folders' times too.
        shutil.copytree(kept, self.dump)
        (self.romfs / "Course" / "1" / "course5.bin").write_bytes(b"other")
        self.assertEqual(os.stat(self.romfs / "Course" / "1").st_mtime_ns, os.stat(kept / "base" / "romfs" / "Course" / "1").st_mtime_ns)
        after = self.look(trust=True)
        self.assertEqual(after.size, before.size)  # five bytes for five bytes
        self.assertNotEqual(after.walk.fingerprint, before.walk.fingerprint)

    def test_a_disk_that_stops_answering_during_the_walk_changes_nothing(self):
        """The files the walk could not look at made another fingerprint, and
        the game was built again though no file of it had changed."""
        copied_long_ago(self.dump)
        before = self.look(trust=False)
        with silent_disk(self.romfs / "Course" / "2"):
            self.assertEqual(self.look(trust=False).walk.fingerprint, "")
        # The walk kept is still the whole one, for the looks while a batch runs.
        with files_looked_at(self.dump) as looked:
            self.assertEqual(self.look(trust=True).walk.fingerprint, before.walk.fingerprint)
        self.assertEqual(looked, [])
        # A folder the player may not read is no disk's silence: the files
        # left are the dump's.
        with silent_disk(self.romfs / "Course" / "2", errno.EACCES):
            after = self.look(trust=False)
        self.assertNotIn(after.walk.fingerprint, ("", before.walk.fingerprint))

    def test_the_walks_kept_are_the_dumps_still_there(self):
        copied_long_ago(self.dump)
        self.look(trust=False)
        self.assertEqual(list(json.loads(self.cache.read_text())["dumps"]), [str(self.dump)])
        shutil.rmtree(self.dump)
        make_dump(self.root / "Other", MKW)
        self.look(trust=True)
        self.assertEqual(list(json.loads(self.cache.read_text())["dumps"]), [str(self.root / "Other")])
        # A cache that cannot be read is no walk: the dump is walked again.
        self.cache.write_text("{")
        self.assertEqual(self.look(trust=True).size, library.walk_dump(self.root / "Other").size)


class NamedWithoutTheirId(Home):
    """Games as players keep them: named as they like, loose or in folders of
    folders, which the builder reads in the files themselves (identify.py)."""

    def setUp(self):
        super().setUp()
        self.root = self.tmp / "sources"
        self.keys = write_keys(self.tmp / "prod.keys")
        self.cache = self.tmp / "identified.json"

    def discover(self, keys=True):
        return library.discover(self.root, keys=self.keys if keys else None, cache=self.cache)

    def test_an_xci_and_a_nup_each_in_its_folder(self):
        # A player's report: "an .XCI and a .NUP in two different folders", no game found.
        make_xci(self.root / "Zelda" / "Zelda.XCI", [ZELDA])
        make_nup(self.root / "Mario Kart World" / "MKW.NUP", [(MKW, 0)])
        found = self.discover()
        self.assertEqual({g.title_id: g.kind for g in found.games}, {ZELDA: "packages", MKW: "nup"})
        zelda = next(g for g in found.games if g.title_id == ZELDA)
        self.assertEqual((zelda.folder, zelda.shared, zelda.label), (self.root / "Zelda", False, "Zelda"))
        self.assertEqual(found.issues, [])

    def test_without_keys_says_so(self):
        make_xci(self.root / "Zelda" / "Zelda.xci", [ZELDA])
        make_nup(self.root / "Mario Kart World" / "MKW.nup", [(MKW, 0)])
        found = self.discover(keys=False)
        self.assertEqual([g.title_id for g in found.games], [MKW])  # a NUP needs no keys
        self.assertEqual(len(found.issues), 1)
        self.assertIn("Zelda/Zelda.xci", found.issues[0])
        self.assertIn("prod.keys", found.issues[0])

    def test_loose_in_the_sources_folder(self):
        make_xci(self.root / "Zelda.xci", [ZELDA])
        make_nsp(self.root / "Zelda update.nsp", [(f"{ZELDA[:13].lower()}800" + "0" * 15 + "5.tik", b"t")])
        make_nsp(self.root / f"Odyssey [{ODYSSEY}][v0].nsp", [("x.nca", b"")])
        make_nup(self.root / "mkw.nup", [(MKW, 0)])
        found = self.discover()
        games = {g.title_id: g for g in found.games}
        self.assertEqual(set(games), {ZELDA, ODYSSEY, MKW})
        self.assertEqual(sorted(p.name for p in games[ZELDA].inputs), ["Zelda update.nsp", "Zelda.xci"])
        self.assertTrue(games[ZELDA].shared and games[ODYSSEY].shared)
        self.assertEqual(games[ZELDA].source, self.root / "Zelda.xci")  # its base game, for the Finder
        self.assertEqual(games[ZELDA].label, "Zelda")
        self.assertEqual(found.issues, [])

    def test_folders_of_folders(self):
        make_xci(self.root / "Switch" / "Zelda" / "zelda.xci", [ZELDA])
        make_dump(self.root / "Switch 2" / "Dumps" / "Mario Kart World", MKW)
        # nxnative's own build folder, beside a game it built: no game in it.
        make_dump(self.root / "Switch" / "Zelda" / f"{ZELDA}_build" / "extract", ODYSSEY)
        (self.root / "Covers").mkdir(parents=True)
        found = self.discover()
        self.assertEqual({g.title_id: g.folder for g in found.games}, {ZELDA: self.root / "Switch" / "Zelda", MKW: self.root / "Switch 2" / "Dumps" / "Mario Kart World"})
        self.assertEqual(found.issues, ["Covers: no game in it (packages, .nup, dump or zipped dump)."])

    def test_what_nxnative_built_is_no_dump(self):
        # A player's report: "I have an existing romfs.img but it says 0
        # games found". What nxnative built goes in the games folder.
        (self.root / "Mario Kart World").mkdir(parents=True)
        (self.root / "Mario Kart World" / "Mario Kart World.ipa").write_bytes(b"PK")
        (self.root / "Mario Kart World" / "RomFS.img").write_bytes(b"DMROMFS1")
        (self.root / "romfs.img").write_bytes(b"DMROMFS1")
        (self.root / f"{MKW}_build" / "extract").mkdir(parents=True)
        found = self.discover()
        self.assertEqual(found.games, [])
        self.assertEqual(found.issues, [
            "romfs.img: a game’s files (its RomFS image), not a dump. They go in your games folder, "
            "beside the IPA nxnative built without them, where Cartouche installs the two together.",
            f"{MKW}_build: a folder nxnative builds a game in, which Cartouche leaves alone. "
            "An IPA nxnative made goes in your games folder, with its romfs.img if it has one.",
            "Mario Kart World/Mario Kart World.ipa: an IPA built already, not a dump. It goes in your games folder, "
            "where Cartouche installs it from, with its romfs.img if it was built without its game files.",
            "Mario Kart World/RomFS.img: a game’s files (its RomFS image), not a dump. They go in your games folder, "
            "beside the IPA nxnative built without them, where Cartouche installs the two together.",
        ])

    def test_what_nxnative_built_beside_a_game_is_the_players(self):
        make_xci(self.root / "Zelda" / "zelda.xci", [ZELDA])
        (self.root / "Zelda" / "Zelda.ipa").write_bytes(b"PK")
        (self.root / "Zelda" / "romfs.img").write_bytes(b"DMROMFS1")
        (self.root / "Zelda" / f"{ZELDA}_build").mkdir()
        make_dump(self.root / "Mario Kart World", MKW)
        (self.root / "Mario Kart World" / "romfs.img").write_bytes(b"DMROMFS1")
        found = self.discover()
        self.assertEqual({g.title_id for g in found.games}, {ZELDA, MKW})
        self.assertEqual(found.issues, [])

    def test_update_in_a_folder_of_its_own(self):
        make_xci(self.root / "Zelda" / "zelda.xci", [ZELDA])
        make_nsp(self.root / "Zelda" / "Update" / "v1.2.nsp", [(f"{ZELDA[:13]}800" + "0" * 15 + "5.tik", b"t")])
        found = self.discover()
        self.assertEqual(len(found.games), 1)
        zelda = found.games[0]
        self.assertEqual([p.name for p in zelda.inputs], ["zelda.xci", "v1.2.nsp"])
        self.assertTrue(zelda.shared)
        self.assertEqual(zelda.source, self.root / "Zelda" / "zelda.xci")
        self.assertEqual(found.issues, [])

    def test_two_copies_keep_the_most_complete(self):
        make_xci(self.root / "Zelda" / "zelda.xci", [ZELDA, "01007EF00011E800"])
        make_xci(self.root / "Old" / "zelda.xci", [ZELDA])
        found = self.discover()
        self.assertEqual([g.folder.name for g in found.games], ["Zelda"])
        self.assertEqual(found.issues, [f"Old: the same game ({ZELDA}) as Zelda; only Zelda is built."])

    def test_a_folder_named_after_its_game_reads_nothing(self):
        # As before: the folder's name says which game its packages are.
        make_xci(self.root / f"Zelda [{ZELDA}]" / "zelda.xci", [ZELDA])
        with mock.patch.object(identify, "package_title_ids", side_effect=AssertionError("read")):
            found = self.discover()
        self.assertEqual([g.title_id for g in found.games], [ZELDA])
        self.assertFalse(found.games[0].shared)

    def test_files_that_are_no_game(self):
        (self.root / "Zelda").mkdir(parents=True)
        (self.root / "Zelda" / "zelda.xci").write_bytes(b"an incomplete download")
        found = self.discover()
        self.assertEqual(found.games, [])
        self.assertEqual(len(found.issues), 1)
        self.assertIn("Zelda/zelda.xci: not a game Cartouche can read", found.issues[0])


class SwitchTwoEditions(Home):
    """The NUP of a Switch game's Nintendo Switch 2 Edition holds the Switch
    game's program and the Switch 2's, or says the Switch game's ID alone:
    nxnative builds the Switch 2's, under its title ID, and the game goes by
    that one, whatever its file is named after."""

    # Both programs, and the DLC of the upgrade pack.
    BOTH = [(WONDER, 0), (WONDER_2, 0), ("010015100B515001", 2)]

    def setUp(self):
        super().setUp()
        self.root = self.tmp / "sources"
        self.cache = self.tmp / "identified.json"

    def ids(self) -> list[str]:
        found = library.discover(self.root, cache=self.cache)
        self.assertEqual(found.issues, [])
        return [g.title_id for g in found.games]

    def test_named_after_the_switch_game(self):
        make_nup(self.root / f"Wonder [{WONDER}].nup", self.BOTH)
        self.assertEqual(self.ids(), [WONDER_2])

    def test_named_without_an_id(self):
        make_nup(self.root / "Wonder" / "wonder.nup", self.BOTH)
        self.assertEqual(self.ids(), [WONDER_2])

    def test_named_after_itself(self):
        # Its name alone says it.
        nup = make_nup(self.root / f"Wonder [{WONDER_2}].nup", [(WONDER, 0)])
        self.assertEqual(self.ids(), [WONDER_2])
        nup.write_bytes(b"cut short")
        self.assertEqual(self.ids(), [WONDER_2])

    def test_named_after_another_game(self):
        # The name's, as before: a table is not asked about another game.
        make_nup(self.root / f"Odyssey [{ODYSSEY}].nup", [(MKW, 0)])
        self.assertEqual(self.ids(), [ODYSSEY])

    def test_as_nxnative_built_it(self):
        # Its name and its table say the Switch game's: only the code in it,
        # which nxnative reads, says otherwise.
        nup = make_nup(self.root / f"Wonder [{WONDER}].nup", [(WONDER, 0), ("010015100B515001", 2)])
        self.assertEqual(self.ids(), [WONDER])
        identify.Reader(cache=self.cache).remember([WONDER_2])
        self.assertEqual(self.ids(), [WONDER_2])
        # A newer version of it too, in a file of another name.
        nup.unlink()
        make_nup(self.root / "Wonder 1.1.nup", [(WONDER, 0), ("010015100B514800", 1)])
        self.assertEqual(self.ids(), [WONDER_2])
        # The Switch game's own packages are the Switch game's.
        make_nsp(self.root / "Wonder" / f"Wonder [{WONDER}][v0].nsp", [("x.nca", b"")])
        self.assertEqual(sorted(self.ids()), [WONDER, WONDER_2])

    def test_beside_the_switch_game(self):
        # Two games, each with its own files.
        make_nsp(self.root / "Wonder" / f"Wonder [{WONDER}][v0].nsp", [("x.nca", b"")])
        make_nup(self.root / "Wonder for Switch 2" / f"Wonder [{WONDER}].nup", self.BOTH)
        self.assertEqual(sorted(self.ids()), [WONDER, WONDER_2])


class DlcImagesBesideANup(Home):
    """A NUP without DLC of its own and the images of its DLC, 1.img and on,
    in an aoc folder beside it: nxnative builds them in (--aoc-dir)."""

    def setUp(self):
        super().setUp()
        self.root = self.tmp / "sources"
        self.game = self.root / "Mario Kart World"
        make_nup(self.game / "MKW.nup", [(MKW, 0), ("0400C3F00006E800", 1)])

    def test_a_nup_takes_the_images_of_its_dlc(self):
        aoc = self.game / "aoc"
        make_romfs_image(aoc / "2.IMG", b"second")
        make_romfs_image(aoc / "1.img")
        (aoc / "._1.img").write_bytes(b"apple double")
        (aoc / "notes.txt").write_text("DLC from my console")
        found = library.discover(self.root)
        self.assertEqual(found.issues, [])
        mkw = found.games[0]
        self.assertEqual((mkw.kind, mkw.aoc), ("nup", [aoc / "1.img", aoc / "2.IMG"]))
        self.assertEqual(mkw.size, sum(p.stat().st_size for p in [self.game / "MKW.nup", *mkw.aoc]))
        # A new DLC image is a change of the game's files: it builds again.
        before = mkw.fingerprint()
        make_romfs_image(aoc / "3.img")
        self.assertNotEqual(library.discover(self.root).games[0].fingerprint(), before)

    def test_the_fingerprint_of_a_nup_without_images_is_as_before(self):
        # Their aoc folder changes nothing for the NUPs built already.
        mkw = library.discover(self.root).games[0]
        digest = __import__("hashlib").sha256(b"nup")
        info = (self.game / "MKW.nup").stat()
        digest.update(f"\0MKW.nup\0{info.st_size}\0{info.st_mtime_ns}".encode())
        self.assertEqual(mkw.fingerprint(), digest.hexdigest()[:24])

    def test_loose_in_the_sources_folder_its_aoc_folder_is_no_empty_folder(self):
        loose = self.tmp / "loose"
        make_nup(loose / "MKW.nup", [(MKW, 0)])
        make_romfs_image(loose / "AOC" / "1.img")
        found = library.discover(loose)
        self.assertEqual(found.issues, [])
        self.assertEqual(found.games[0].aoc, [loose / "AOC" / "1.img"])

    def test_images_nxnative_would_refuse_are_left_out_and_said(self):
        aoc = self.game / "aoc"
        make_romfs_image(aoc / "1.img")
        make_romfs_image(aoc / "01.img")
        make_romfs_image(aoc / "2001.img")
        make_romfs_image(aoc / "Pass.img")
        (aoc / "3.img").write_bytes(b"DMROMFS1 cut short")
        found = library.discover(self.root)
        self.assertEqual(found.games[0].aoc, [aoc / "1.img"])
        self.assertEqual(found.issues, [
            "Mario Kart World/aoc/01.img: not the name of a DLC’s image. nxnative takes 1.img to 2000.img, each DLC by its number.",
            "Mario Kart World/aoc/2001.img: not the name of a DLC’s image. nxnative takes 1.img to 2000.img, each DLC by its number.",
            "Mario Kart World/aoc/3.img: not a whole image of a DLC’s files (copied in part?): left out.",
            "Mario Kart World/aoc/Pass.img: not the name of a DLC’s image. nxnative takes 1.img to 2000.img, each DLC by its number.",
        ])

    def test_one_number_twice_on_a_drive_that_tells_letter_case(self):
        aoc = self.game / "aoc"
        make_romfs_image(aoc / "1.img")
        if (aoc / "1.IMG").exists():
            self.skipTest("this drive takes 1.IMG for 1.img, as a Mac's does")
        make_romfs_image(aoc / "1.IMG")
        found = library.discover(self.root)
        self.assertEqual(found.games[0].aoc, [aoc / "1.IMG"])
        self.assertEqual(found.issues, [
            "Mario Kart World/aoc/1.img: the same DLC number as Mario Kart World/aoc/1.IMG; only Mario Kart World/aoc/1.IMG is built."])

    def test_a_nup_with_dlc_of_its_own_keeps_them(self):
        make_nup(self.game / "MKW.nup", [(MKW, 0), ("0400C3F00006F001", 2)])
        make_romfs_image(self.game / "aoc" / "1.img")
        found = library.discover(self.root)
        self.assertEqual(found.games[0].aoc, [])
        self.assertEqual(found.issues, [
            "Mario Kart World/aoc: images of DLC beside Mario Kart World/MKW.nup, which holds DLC of its own: nxnative builds those, and leaves these out."])

    def test_images_with_no_nup_alone_beside_them(self):
        make_nup(self.game / "MKW (copy).nup", [(MKW, 0)])
        make_romfs_image(self.game / "aoc" / "1.img")
        make_romfs_image(self.root / "aoc" / "1.img")
        found = library.discover(self.root)
        self.assertTrue(all(g.aoc == [] for g in found.games))
        self.assertEqual([i for i in found.issues if "aoc" in i], [
            "aoc: images of DLC, but no .nup alone beside them, which they would go with. Put the aoc folder in the folder of its game’s .nup.",
            "Mario Kart World/aoc: images of DLC, but no .nup alone beside them, which they would go with. Put the aoc folder in the folder of its game’s .nup.",
        ])

    def test_a_folder_named_aoc_without_images_is_looked_through(self):
        make_xci(self.root / "aoc" / "Zelda" / "zelda.xci", [ZELDA])
        found = library.discover(self.root, keys=write_keys(self.tmp / "prod.keys"))
        self.assertEqual({g.title_id for g in found.games}, {MKW, ZELDA})
        self.assertEqual(found.issues, [])


class Zips(Home):
    def test_unpack_keeps_entry_times_and_drops_mac_files(self):
        path = make_zip_dump(self.tmp / "game.zip", HOLLOW)
        game = library._zip_game(path, path.parent, "game")
        out = library.unpack_zip(game, self.tmp / "out")
        self.assertTrue(library.is_dump(out))
        self.assertFalse((out / "__MACOSX").exists())
        expected = time.mktime((2024, 5, 6, 7, 8, 12, 0, 0, -1))
        self.assertEqual(int(os.stat(out / "base/romfs/data.bin").st_mtime), int(expected))
        # The same ZIP unpacked again gives the same files, times included.
        first = {p.relative_to(out): os.stat(p).st_mtime_ns for p in out.rglob("*") if p.is_file()}
        library.unpack_zip(game, self.tmp / "out")
        second = {p.relative_to(out): os.stat(p).st_mtime_ns for p in out.rglob("*") if p.is_file()}
        self.assertEqual(first, second)

    def test_refuses_paths_outside(self):
        path = self.tmp / "evil.zip"
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr("base/exefs/main.npdm", npdm(HOLLOW))
            archive.writestr("base/romfs/data.bin", b"x")
            archive.writestr("../outside.txt", b"x")
        with self.assertRaises(ValueError):
            library.inspect_zip(path)

    def test_refuses_two_games(self):
        path = self.tmp / "two.zip"
        with zipfile.ZipFile(path, "w") as archive:
            for root, title_id in (("A", HOLLOW), ("B", MKW)):
                archive.writestr(f"{root}/base/exefs/main.npdm", npdm(title_id))
                archive.writestr(f"{root}/base/romfs/data.bin", b"x")
        with self.assertRaises(ValueError):
            library.inspect_zip(path)

    def test_dump_at_the_root(self):
        path = make_zip_dump(self.tmp / "root.zip", HOLLOW, root="")
        root, title_id, size = library.inspect_zip(path)
        self.assertEqual((root, title_id), ("", HOLLOW))
        self.assertGreater(size, 0)


if __name__ == "__main__":
    unittest.main()
