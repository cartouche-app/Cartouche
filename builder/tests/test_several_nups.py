"""A game split over several .nup files: its base game, its updates and its
DLC each in their own (nups.py).

nxnative builds them as one game since its commit a4a3c237 (28 December
2026). Until then the builder took each for a copy of the game: it built the
biggest, and an update in a file of its own was never in the game. The NUPs
here are whole ones of a few bytes (support.nup_container), and none is a
game's.
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import sys
import time
import unittest
from pathlib import Path
from unittest import mock

from cartouche_builder import api, batch, checks, config as configs, identify, library
from cartouche_builder.i18n import t
from cartouche_builder.paths import Paths

import world
from support import FAKE_BUILD, MKW, POKOPIA, WONDER, WONDER_2, Home, commit, make_engine_remote, make_nup, make_romfs_image, make_xci, npdm
from test_batch import BatchHome
from test_checks import FAKE_PACK_NUP
from test_end_to_end import EndToEnd, sha256

MKW_UPDATE, MKW_DLC = "0400C3F00006E800", ("0400C3F00006F001", "0400C3F00006F002")
POKOPIA_UPDATE, POKOPIA_DLC = "0400A3A01EE4C800", "0400A3A01EE4D001"
BASE, UPDATE, DLC = 0, 1, 2
STANDALONE = 1


def changes(title_id: str) -> dict[str, bytes]:
    """The files of an update that holds only what changed since the version
    below it, as nupmngr's diff writes it."""
    return {"exefs/main": b"newer code", "exefs/main.npdm": npdm(title_id), "romfs/new.bin": b"new", "CHANGED-FILES.txt": b"new.bin\n", "REMOVED-FILES.txt": b"data.bin\n"}


class NupContents(Home):
    """What each package of a NUP is, as nxnative tells it."""

    def held(self, *packages: tuple) -> list[tuple]:
        return [(p.title_id, p.kind, p.version) for p in identify.nup_contents(make_nup(self.tmp / "game.nup", list(packages)))]

    def test_its_base_its_updates_and_its_dlc(self):
        self.assertEqual(self.held((MKW, BASE), (MKW_UPDATE, UPDATE, 65536), (MKW_DLC[0], DLC)), [(MKW, BASE, 0), (MKW_UPDATE, UPDATE, 65536), (MKW_DLC[0], DLC, 0)])
        [package] = identify.nup_contents(make_nup(self.tmp / "update.nup", [(MKW_UPDATE, UPDATE, 65536, None, STANDALONE)]))
        self.assertEqual((package.standalone, package.changes), (True, False))

    def test_an_update_of_what_changed(self):
        for listed in ("CHANGED-FILES.txt", "REMOVED-FILES.txt"):
            files = {path: data for path, data in changes(MKW).items() if not path.endswith(".txt") or path == listed}
            [package] = identify.nup_contents(make_nup(self.tmp / "update.nup", [(MKW_UPDATE, UPDATE, 65536, files)]))
            self.assertTrue(package.changes, listed)

    def test_an_update_nupmngr_calls_a_base_game(self):
        # It writes a package's place in its file as its kind.
        self.assertEqual(self.held((MKW, BASE, 65536, changes(MKW))), [(MKW, UPDATE, 65536)])
        # Whole, it is the game itself at that version, as nxnative takes it.
        self.assertEqual(self.held((MKW, BASE, 65536)), [(MKW, BASE, 65536)])

    def test_a_base_games_record_without_a_file(self):
        empty, update = identify.nup_contents(make_nup(self.tmp / "update.nup", [("0000000000000000", BASE), (MKW_UPDATE, UPDATE, 655360)]))
        self.assertEqual((empty.title_id, empty.empty, update.empty), ("", True, False))
        # A folder, and a file without a byte, are no game either.
        [empty] = identify.nup_contents(make_nup(self.tmp / "update.nup", [(MKW, BASE, 0, {"romfs/a/b/nothing.bin": b""})]))
        self.assertTrue(empty.empty)
        [there] = identify.nup_contents(make_nup(self.tmp / "update.nup", [(MKW, BASE, 0, {"romfs/a/nothing.bin": b"", "romfs/a/b/data.bin": b"x"})]))
        self.assertFalse(there.empty)

    def test_a_damaged_table_of_contents(self):
        # Its packages are listed, and what they hold is out of its bounds.
        nup = make_nup(self.tmp / "game.nup", [(MKW, BASE)])
        whole = nup.read_bytes()
        folders = 0x80 + 0x30 + 0x40
        for at, value in ((0x80 + 0x30 + 8, 99), (folders + 8, 1 << 30), (folders + 12, 1 << 30)):
            nup.write_bytes(whole[:at] + value.to_bytes(4, "little") + whole[at + 4 :])
            self.assertEqual(identify.nup_title_ids(nup), [MKW])
            with self.assertRaises(identify.Unreadable):
                identify.nup_contents(nup)
        nup.write_bytes(whole[: folders + 8])
        with self.assertRaises(identify.Unreadable):
            identify.nup_contents(nup)

    def test_a_folder_that_holds_itself(self):
        nup = make_nup(self.tmp / "game.nup", [(MKW, BASE, 0, {"romfs/nothing.bin": b""})])
        data = bytearray(nup.read_bytes())
        # Its root folder and romfs/, a file, then the two entries: the file
        # of romfs/, and romfs/ in the root, which is made to hold the root.
        entries = 0x80 + 0x30 + 0x40 + 2 * 0x18 + 0x50
        self.assertEqual(data[entries : entries + 8], b"\x02\0\0\0\x01\0\0\0")
        data[entries : entries + 4] = bytes(4)
        nup.write_bytes(bytes(data))
        self.assertTrue(identify.nup_contents(nup)[0].empty)


class SplitHome(Home):
    def setUp(self):
        super().setUp()
        self.root = self.tmp / "sources"
        self.game = self.root / "Mario Kart World"
        self.cache = self.tmp / "identified.json"

    def discover(self, **options) -> library.Discovery:
        return library.discover(self.root, cache=self.cache, **{"join_nups": True, **options})

    def split(self, folder: Path | None = None) -> list[Path]:
        """The game's base, an update of it whole, one of what changed since,
        and its DLC, in a file each."""
        folder = folder or self.game
        return [make_nup(folder / "MKW.nup", [(MKW, BASE)]), make_nup(folder / "An update.nup", [(MKW_UPDATE, UPDATE, 65536)]),
                make_nup(folder / "A newer update.nup", [(MKW_UPDATE, UPDATE, 131072, changes(MKW))]), make_nup(folder / "DLC.nup", [(MKW_DLC[0], DLC)])]


class OneGame(SplitHome):
    def test_each_in_a_file_of_its_own(self):
        files = self.split()
        found = self.discover()
        self.assertEqual(found.issues, [])
        [game] = found.games
        self.assertEqual((game.title_id, game.kind, game.label), (MKW, "nup", "Mario Kart World"))
        # The base game first, then its updates from the oldest, then its DLC.
        self.assertEqual(game.inputs, files)
        self.assertEqual(game.size, sum(path.stat().st_size for path in files))
        # Its folder holds them alone: nxnative is given it as it is, and the
        # Finder shows it.
        self.assertEqual((game.shared, game.source), (False, self.game))

    def test_an_nxnative_that_takes_one_builds_the_biggest_as_before(self):
        # As before a4a3c237, and as Cartouche Cloud's engine asks it.
        files = self.split()
        found = self.discover(join_nups=False)
        [game] = found.games
        biggest = max(files, key=lambda path: path.stat().st_size)
        self.assertEqual((game.inputs, game.source, game.shared), ([biggest], biggest, False))
        self.assertEqual(found.issues, [t("library.duplicate", name=f"Mario Kart World/{path.name}", title_id=MKW, other=f"Mario Kart World/{biggest.name}")
                                        for path in sorted(files, key=lambda path: path.name.casefold()) if path != biggest])

    def test_loose_beside_another_game(self):
        files = self.split(self.root)
        make_nup(self.root / "Pokopia.nup", [(POKOPIA, BASE)])
        found = self.discover()
        self.assertEqual(found.issues, [])
        games = {game.title_id: game for game in found.games}
        self.assertEqual(sorted(games), [POKOPIA, MKW])
        # Given to nxnative in a folder of links to them alone.
        self.assertEqual((games[MKW].inputs, games[MKW].shared, games[MKW].label, games[MKW].source), (files, True, "MKW", files[0]))
        self.assertEqual((games[POKOPIA].inputs, games[POKOPIA].shared), ([self.root / "Pokopia.nup"], False))

    def test_in_folders_of_their_own(self):
        files = self.split()
        (self.game / "Updates").mkdir()
        moved = [path.rename(self.game / "Updates" / path.name) for path in files[1:3]]
        found = self.discover()
        self.assertEqual(found.issues, [])
        [game] = found.games
        self.assertEqual((game.inputs, game.shared, game.source), ([files[0], *moved, files[3]], True, files[0]))

    def test_named_with_their_title_ids(self):
        files = [make_nup(self.game / f"Mario Kart World [{MKW}][v0].nup", [(MKW, BASE)]),
                 make_nup(self.game / f"Mario Kart World [{MKW_UPDATE}][v65536].nup", [(MKW_UPDATE, UPDATE, 65536)]),
                 make_nup(self.game / f"Mario Kart World [{MKW_DLC[0]}].nup", [(MKW_DLC[0], DLC)])]
        [game] = self.discover().games
        self.assertEqual((game.title_id, game.inputs), (MKW, files))

    def test_a_second_copy_stays_out(self):
        # nxnative refuses a version it has twice: the build would stop.
        files = self.split()
        make_nup(self.game / "MKW_copy.nup", [(MKW, BASE)])
        make_nup(self.game / "An update_copy.nup", [(MKW_UPDATE, UPDATE, 65536)])
        make_nup(self.game / "DLC_copy.nup", [(MKW_DLC[0], DLC)])
        found = self.discover()
        [game] = found.games
        self.assertEqual((game.inputs, game.shared, game.label), (files, True, "Mario Kart World"))
        # Each with the file that holds the same.
        self.assertEqual(found.issues, [t("library.duplicate", name=f"Mario Kart World/{name}_copy.nup", title_id=MKW, other=f"Mario Kart World/{name}.nup")
                                        for name in ("MKW", "An update", "DLC")])

    def test_of_two_files_of_one_version_the_whole_one(self):
        # What changed alone, here as nupmngr writes it, needs the version
        # below it, which may not be there.
        base = make_nup(self.game / "MKW.nup", [(MKW, BASE)])
        make_nup(self.game / "changes.nup", [(MKW, BASE, 65536, {**changes(MKW), "romfs/more.bin": bytes(4096)})])
        whole = make_nup(self.game / "whole.nup", [(MKW_UPDATE, UPDATE, 65536)])
        found = self.discover()
        self.assertEqual([game.inputs for game in found.games], [[base, whole]])
        self.assertEqual(found.issues, [t("library.duplicate", name="Mario Kart World/changes.nup", title_id=MKW, other="Mario Kart World/whole.nup")])

    def test_of_several_base_games_the_biggest(self):
        # The one with its update inside; the update beside it is newer.
        make_nup(self.game / "MKW.nup", [(MKW, BASE)])
        full = make_nup(self.game / "MKW and its update.nup", [(MKW, BASE), (MKW_UPDATE, UPDATE, 65536)])
        newer = make_nup(self.game / "Update.nup", [(MKW_UPDATE, UPDATE, 131072)])
        found = self.discover()
        self.assertEqual([game.inputs for game in found.games], [[full, newer]])
        self.assertEqual(found.issues, [t("library.duplicate", name="Mario Kart World/MKW.nup", title_id=MKW, other="Mario Kart World/MKW and its update.nup")])

    def test_an_update_of_no_version_stays_out(self):
        base = make_nup(self.game / "MKW.nup", [(MKW, BASE)])
        make_nup(self.game / "Update.nup", [(MKW_UPDATE, UPDATE, 0)])
        self.assertEqual([game.inputs for game in self.discover().games], [[base]])

    def test_an_update_nupmngr_wrote(self):
        base = make_nup(self.game / "MKW.nup", [(MKW, BASE)])
        update = make_nup(self.game / "MKW 1.1.nup", [(MKW, BASE, 65536, changes(MKW))])
        found = self.discover()
        self.assertEqual(([game.inputs for game in found.games], found.issues), ([[base, update]], []))

    def test_another_games_file_is_not_its(self):
        files = self.split()
        other = make_nup(self.game / "Pokopia.nup", [(POKOPIA, BASE)])
        # Named after this game, and of another, whose DLC nxnative refuses here.
        make_nup(self.game / f"DLC [{MKW}].nup", [("0100000000011001", DLC)])
        found = self.discover()
        self.assertEqual({game.title_id: game.inputs for game in found.games}, {MKW: files, POKOPIA: [other]})
        self.assertEqual(found.issues, [t("library.duplicate", name=f"Mario Kart World/DLC [{MKW}].nup", title_id=MKW, other="Mario Kart World/MKW.nup")])

    def test_a_file_cut_short_is_not_its(self):
        # Its table of contents tells nothing: a copy of the game its name
        # says, as before.
        files = self.split()
        cut = self.game / f"Update [{MKW_UPDATE}].nup"
        cut.write_bytes(b"NUP\x01 cut")
        found = self.discover()
        self.assertEqual([game.inputs for game in found.games], [files])
        self.assertEqual(found.issues, [t("library.duplicate", name=f"Mario Kart World/{cut.name}", title_id=MKW, other="Mario Kart World/MKW.nup")])

    def test_beside_the_games_packages(self):
        # The game in packages and in NUPs: the most complete, as before; its
        # NUPs are never given with packages, which nxnative takes alone.
        files = self.split()
        make_xci(self.game / f"Mario Kart World [{MKW}].xci", [MKW])
        [game] = self.discover().games
        self.assertEqual((game.kind, game.inputs, game.shared, game.label), ("nup", files, True, "MKW"))

    def test_its_files_are_what_says_it_changed(self):
        files = self.split()
        before = self.discover().games[0].fingerprint()
        self.assertEqual(self.discover().games[0].fingerprint(), before)
        make_nup(self.game / "More DLC.nup", [(MKW_DLC[1], DLC)])
        self.assertNotEqual(self.discover().games[0].fingerprint(), before)
        # One file is the same game as ever, whichever nxnative reads it.
        for path in self.game.iterdir():
            if path != files[0]:
                path.unlink()
        self.assertEqual(self.discover().games[0].fingerprint(), self.discover(join_nups=False).games[0].fingerprint())


class WithoutItsBaseGame(SplitHome):
    def update(self, name: str, version: int, flags: int = STANDALONE, size: int = 16, files: dict | None = None) -> Path:
        files = files or {"exefs/main": b"code", "exefs/main.npdm": npdm(MKW), "romfs/data.bin": bytes(size)}
        return make_nup(self.game / name, [(MKW_UPDATE, UPDATE, version, files, flags)])

    def test_updates_made_to_do_without_it(self):
        # Each version whole, in a file of its own: the newest is built, not
        # the biggest, and one of what changed since goes with it.
        older, newer = self.update("1.0.nup", 65536, size=4096), self.update("1.1.nup", 131072)
        found = self.discover()
        self.assertEqual(([game.inputs for game in found.games], found.issues), ([[newer, older]], []))
        last = self.update("1.2.nup", 196608, 0, files=changes(MKW))
        found = self.discover()
        self.assertEqual(([game.inputs for game in found.games], found.issues), ([[newer, older, last]], []))

    def test_an_update_that_needs_it_stays_out(self):
        # nxnative refuses them all with it, for want of the base game.
        newer = self.update("1.1.nup", 131072)
        self.update("1.2.nup", 196608, 0)
        found = self.discover()
        self.assertEqual([game.inputs for game in found.games], [[newer]])
        self.assertIn("1.2.nup: the same game", found.issues[0])
        # With the base game, both go with it.
        base = make_nup(self.game / "1.0.nup", [(MKW, BASE)])
        self.assertEqual([game.inputs for game in self.discover().games], [[base, newer, self.game / "1.2.nup"]])

    def test_a_base_games_record_lets_them_do_without_it(self):
        # As packers leave one beside an update that is the whole game.
        alone = make_nup(self.game / "10.0.nup", [("0000000000000000", BASE), (MKW_UPDATE, UPDATE, 655360)])
        older = [self.update("8.0.nup", 524288, 0), self.update("9.0.nup", 589824)]
        self.assertEqual([game.inputs for game in self.discover().games], [[alone, *older]])

    def test_an_update_and_dlc_without_the_game(self):
        # Nothing nxnative builds: given together, so that it says what is missing.
        update = self.update("1.1.nup", 131072, 0, files=changes(MKW))
        dlc = make_nup(self.game / "DLC.nup", [(MKW_DLC[0], DLC)])
        found = self.discover()
        self.assertEqual(([game.inputs for game in found.games], found.issues), ([[update, dlc]], []))


class SwitchTwoEditions(SplitHome):
    """A Nintendo Switch 2 Edition's NUP holds the Switch game's program and
    the Switch 2's; its DLC keep the Switch game's title ID."""

    def setUp(self):
        super().setUp()
        folder = self.root / "Wonder"
        self.edition = make_nup(folder / "Edition.nup", [(WONDER, BASE), (WONDER_2, BASE)])
        self.update = make_nup(folder / "Update.nup", [("010015100B514800", UPDATE, 65536), ("040015100B514801", UPDATE, 65536)])
        self.dlc = make_nup(folder / "Upgrade pack.nup", [("010015100B515001", DLC)])

    def test_its_update_and_its_upgrade_pack(self):
        found = self.discover()
        self.assertEqual(({game.title_id: game.inputs for game in found.games}, found.issues), ({WONDER_2: [self.edition, self.update, self.dlc]}, []))
        # A second copy of it is the edition's, not a game of the Switch's.
        make_nup(self.dlc.with_name("Upgrade pack (copy).nup"), [("010015100B515001", DLC)])
        found = self.discover()
        self.assertEqual(([game.title_id for game in found.games], len(found.issues)), ([WONDER_2], 1))

    def test_an_update_of_a_program_that_is_not_there(self):
        # What changed in the Switch game's files, which nxnative lays over
        # those below it: without them, it stops the whole build.
        make_nup(self.edition, [(WONDER_2, BASE)])
        make_nup(self.update, [("010015100B514800", UPDATE, 131072, changes(WONDER)), ("040015100B514801", UPDATE, 131072, changes(WONDER_2))])
        self.dlc.unlink()
        self.assertEqual([game.inputs for game in self.discover().games], [[self.edition]])
        # With an older update that holds them whole, both go.
        whole = make_nup(self.update.with_name("An older update.nup"), [("010015100B514800", UPDATE, 65536), ("040015100B514801", UPDATE, 65536)])
        self.assertEqual([game.inputs for game in self.discover().games], [[self.edition, whole, self.update]])

    def test_beside_the_switch_game(self):
        # Two games: each has the files of its own title ID.
        switch = make_nup(self.root / "Wonder for Switch" / "Wonder.nup", [(WONDER, BASE)])
        found = self.discover()
        self.assertEqual({game.title_id: game.inputs for game in found.games}, {WONDER: [switch, self.dlc], WONDER_2: [self.edition, self.update]})


class DlcImages(SplitHome):
    """Images of DLC in an aoc folder beside them, which nxnative builds in
    when none of the game's NUPs holds DLC (--aoc-dir)."""

    def setUp(self):
        super().setUp()
        self.files = self.split()
        self.image = make_romfs_image(self.game / "aoc" / "2.img")

    def test_beside_a_game_split_over_several(self):
        self.files.pop().unlink()
        found = self.discover()
        [game] = found.games
        self.assertEqual((game.inputs, game.aoc, found.issues), (self.files, [self.image], []))
        self.assertEqual(game.size, sum(path.stat().st_size for path in [*self.files, self.image]))

    def test_left_out_when_one_holds_dlc(self):
        found = self.discover()
        [game] = found.games
        self.assertEqual((game.inputs, game.aoc), (self.files, []))
        self.assertEqual(found.issues, [t("library.aoc_in_nup", name="Mario Kart World/aoc", nup="Mario Kart World/DLC.nup")])

    def test_left_out_when_one_in_another_folder_holds_dlc(self):
        for path in self.files[1:3]:
            path.unlink()
        dlc = self.files[3].rename(self.root / "DLC.nup")
        found = self.discover()
        [game] = found.games
        self.assertEqual((game.inputs, game.aoc, game.size), ([self.files[0], dlc], [], self.files[0].stat().st_size + dlc.stat().st_size))
        self.assertEqual(found.issues, [t("library.aoc_in_nup", name="Mario Kart World/aoc", nup="DLC.nup")])

    def test_in_two_folders(self):
        for path in self.files[2:]:
            path.unlink()
        update = self.game / "Update"
        update.mkdir()
        self.files[1].rename(update / "An update.nup")
        again, more = make_romfs_image(update / "aoc" / "2.img"), make_romfs_image(update / "aoc" / "3.img")
        found = self.discover()
        [game] = found.games
        self.assertEqual(game.aoc, [self.image, more])
        self.assertEqual(game.size, sum(path.stat().st_size for path in [*game.inputs, *game.aoc]))
        self.assertEqual(found.issues, [t("library.aoc_twice", name="Mario Kart World/Update/aoc/2.img", other="Mario Kart World/aoc/2.img")])

    def test_beside_two_games(self):
        make_nup(self.game / "Pokopia.nup", [(POKOPIA, BASE)])
        found = self.discover()
        self.assertTrue(all(game.aoc == [] for game in found.games))
        self.assertEqual(found.issues, [t("library.aoc_alone", name="Mario Kart World/aoc")])


class WhatIsRead(SplitHome):
    def test_each_file_once(self):
        files = self.split()
        found = self.discover()
        with mock.patch.object(identify, "nup_contents", side_effect=AssertionError("read again")):
            self.assertEqual(self.discover().games[0].inputs, found.games[0].inputs)
            # Read as before by whoever asks for the title IDs alone.
            self.discover(join_nups=False)
        kept = json.loads(self.cache.read_text())["files"]
        self.assertEqual(sorted(kept), sorted(map(str, files)))
        # A file that changed, and no other.
        make_nup(files[1], [(MKW_UPDATE, UPDATE, 196608, {"romfs/data.bin": b"another"})])
        with mock.patch.object(identify, "nup_contents", wraps=identify.nup_contents) as read:
            self.assertEqual(self.discover().games[0].inputs, [files[0], files[2], files[1], files[3]])
        self.assertEqual([call.args for call in read.call_args_list], [(files[1],)])

    def test_nothing_of_a_game_in_one_file(self):
        make_nup(self.game / "MKW.nup", [(MKW, BASE), (MKW_UPDATE, UPDATE, 65536)])
        make_nup(self.root / "Pokopia.nup", [(POKOPIA, BASE)])
        with mock.patch.object(identify, "nup_contents", side_effect=AssertionError("read")):
            self.assertEqual(len(self.discover().games), 2)


# nxnative's build script as it was before its a4a3c237, which ends on a
# folder of two .nup files, and as it is since.
ONE = FAKE_BUILD.replace("source = Path(a.nsp_dir)\n", """source = Path(a.nsp_dir)
if source.is_dir() and len(list(source.glob("*.nup"))) > 1:
    sys.exit(f"[RED] more than one NUP in {source}")
""", 1)
SEVERAL = FAKE_BUILD.replace("ap = argparse.ArgumentParser()\n", """def nup_files(path):
    return sorted(path.glob("*.nup")) if path.is_dir() else [path]

ap = argparse.ArgumentParser()
""", 1)


class Built(BatchHome):
    """What nxnative is given of such a game, for its IPA and its Mac app."""

    def setUp(self):
        super().setUp()
        self.nxnative(SEVERAL, {f"dm/games/{POKOPIA}/game.tsv": f"# Pokopia\ntitle_id\t{POKOPIA}\nname\tPokopia\n"})
        self.folder = self.sources / "Pokopia"
        self.base = make_nup(self.folder / f"Pokopia [{POKOPIA}].nup", [(POKOPIA, BASE, 0, {"romfs/data.bin": bytes(4096)})])
        self.update = make_nup(self.folder / "An update.nup", [(POKOPIA_UPDATE, UPDATE, 65536)])

    def nxnative(self, script: str, files: dict | None = None) -> str:
        return commit(self.remote, "The build script", {"scripts/build_ipa_from_nsp.py": script, **(files or {})})

    def build(self) -> None:
        self.events.clear()
        _, summary = self.run_due(only={POKOPIA})
        self.assertEqual((len(summary.built), len(summary.mac_built), summary.failed, summary.mac_failed), (1, 1, [], []))

    def given(self) -> list[str]:
        """What nxnative was given the last time, for the IPA and for the Mac app."""
        folder = batch.context().workspace.build_folder(POKOPIA)
        return [json.loads((folder / name).read_text())[0] for name in ("args.json", "mac_args.json")]

    def said(self) -> list[str]:
        return [value for kind, title_id, value in self.events if kind == "message" and ".nup" in value]

    def due(self) -> tuple[list[str], list[Path]]:
        """Why the game is due, or not, and its files."""
        [entry] = [e for e in batch.survey(batch.context()).entries if e.title_id == POKOPIA]
        return entry.reasons, entry.game.inputs

    def test_from_its_folder(self):
        self.build()
        self.assertEqual(self.given(), [str(self.folder)] * 2)
        self.assertEqual(self.said(), [t("batch.nups", count=2)] * 2)
        self.assertEqual(self.due(), (["up_to_date"], [self.base, self.update]))
        # A DLC that comes later builds it again, with all three.
        dlc = make_nup(self.folder / "DLC.nup", [(POKOPIA_DLC, DLC)])
        self.assertEqual(self.due(), (["source"], [self.base, self.update, dlc]))
        self.build()
        self.assertEqual((self.given(), self.said()), ([str(self.folder)] * 2, [t("batch.nups", count=3)] * 2))

    def test_beside_another_game_from_links_to_them(self):
        # Loose in the sources folder: the links' folder has the game's name,
        # which nxnative gives one that says none of its own.
        loose = [path.rename(self.sources / path.name) for path in (self.base, self.update)]
        self.build()
        links = batch.context().workspace.root / ".cartouche-builder" / "sources" / POKOPIA / "Pokopia"
        self.assertEqual(self.given(), [str(links)] * 2)
        self.assertEqual({path.name: path.resolve() for path in links.iterdir()}, {path.name: path.resolve() for path in loose})
        self.assertTrue(all(path.is_symlink() for path in links.iterdir()))

    def test_in_one_file_as_before(self):
        self.update.unlink()
        self.build()
        self.assertEqual((self.given(), self.said()), ([str(self.base)] * 2, []))

    def test_an_nxnative_that_takes_one_file(self):
        self.nxnative(ONE)
        self.build()
        self.assertEqual((self.given(), self.said()), ([str(self.base)] * 2, []))
        self.assertEqual(self.due(), (["up_to_date"], [self.base]))
        # Its update goes in with the first nxnative that takes both.
        self.nxnative(SEVERAL)
        self.assertEqual(self.due(), (["source"], [self.base, self.update]))
        self.build()
        self.assertEqual(self.given(), [str(self.folder)] * 2)

    def test_a_batch_that_goes_back_to_such_an_nxnative(self):
        # The newest does not build: the batch goes back to the last that did
        # (fallback.py), which takes one file.
        self.nxnative(ONE)
        self.update.rename(self.tmp / "An update.nup")
        self.build()
        (self.tmp / "An update.nup").rename(self.update)
        self.nxnative(SEVERAL, {"BROKEN": "x\n"})
        self.build()
        self.assertEqual((self.given(), self.said()), ([str(self.base)] * 2, [t("batch.nups", count=2)] + [t("batch.nups_unsupported", name=self.base.name)] * 2))
        # Nothing more to build there, and its update goes in once it can.
        self.assertEqual(self.due(), (["up_to_date"], [self.base]))
        self.nxnative(SEVERAL, {"BROKEN": None})
        self.assertEqual(self.due(), (["source"], [self.base, self.update]))
        self.build()
        self.assertEqual(self.given(), [str(self.folder)] * 2)


class Checked(Home):
    """Each of its files read whole, on its own, before the game is built
    (checks.py): a damaged one keeps the whole game from it."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {POKOPIA: "Pokopia"})
        commit(self.remote, "a4a3c237", {"scripts/build_ipa_from_nsp.py": SEVERAL, "scripts/pack_nup.py": FAKE_PACK_NUP})
        folder = self.tmp / "sources" / "Pokopia"
        # The biggest first: the check begins with the smallest.
        self.base = make_nup(folder / f"Pokopia [{POKOPIA}].nup", [(POKOPIA, BASE, 0, {"romfs/data.bin": bytes(8192)})])
        self.dlc = make_nup(folder / "DLC.nup", [(POKOPIA_DLC, DLC, 0, {"romfs/data.bin": bytes(4096)})])
        self.update = folder / "An update.nup"
        self.write_update(b"SOUND")
        (self.tmp / "games").mkdir()
        self.paths = Paths.default()
        configs.save(self.paths, configs.Config(sources=str(self.tmp / "sources"), games=str(self.tmp / "games"), engine_url=str(self.remote), min_free_gb=0, mac=False))
        # nxnative's Python environment, as the setup makes it.
        venv = self.paths.python / "bin"
        venv.mkdir(parents=True)
        (venv / "python3").write_text(f'#!/bin/sh\nexec "{sys.executable}" "$@"\n')
        (venv / "python3").chmod(0o755)
        self.read = self.tmp / "read.log"
        os.environ["FAKE_VERIFY_LOG"] = str(self.read)
        self.addCleanup(os.environ.pop, "FAKE_VERIFY_LOG", None)
        # The library's own look starts no check here: each test runs it.
        started = mock.patch.object(checks, "start", return_value=True)
        self.started = started.start()
        self.addCleanup(started.stop)
        batch.context().engine.update()

    def write_update(self, payload: bytes) -> None:
        make_nup(self.update, [(POKOPIA_UPDATE, UPDATE, 65536, {"romfs/data.bin": payload})])

    def look(self) -> tuple[dict, dict]:
        """What the app is given: the library, and the game."""
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(api.main(["library"]), 0)
        data = json.loads(out.getvalue())
        return data, next(game for game in data["games"] if game["title_id"] == POKOPIA)

    def check(self) -> list[str]:
        """The files read, in order."""
        self.read.write_text("")
        checks.run(batch.context())
        return [Path(line).name for line in self.read.read_text().splitlines()]

    def test_one_after_the_other(self):
        data, game = self.look()
        self.assertEqual((data["nup_checks"], game["nups"], game["check"]["state"], game["due"]), (3, 3, "waiting", True))
        self.started.assert_called_once()
        said = []
        checks.run(batch.context(), said.append)
        self.assertEqual([line for line in said if "(" in line][0], t("nupcheck.reading", name="Pokopia (An update.nup)"))
        data, game = self.look()
        self.assertEqual((data["nup_checks"], game["check"]["state"], game["check"]["files"], game["due"]), (0, "sound", 9, True))
        # Each once, and a file that comes later alone.
        self.assertEqual(self.check(), [])
        make_nup(self.update.with_name("A newer update.nup"), [(POKOPIA_UPDATE, UPDATE, 131072)])
        data, game = self.look()
        self.assertEqual((data["nup_checks"], game["nups"], game["check"]["state"]), (1, 4, "waiting"))
        self.assertEqual(self.check(), ["A newer update.nup"])

    def test_a_damaged_one_keeps_the_game_from_being_built(self):
        self.write_update(b"DAMAGED DAMAGED")
        self.assertEqual(self.check(), ["An update.nup", "DLC.nup", self.base.name])
        data, game = self.look()
        self.assertEqual((game["state"], game["reasons"], game["due"], data["nup_checks"]), ("damaged", ["damaged"], False, 0))
        # The one to copy again, and its own numbers and log.
        self.assertEqual(game["detail"], t("plan.damaged_nup", nup="An update.nup", count=2, files=3))
        self.assertEqual({key: game["check"][key] for key in ("state", "files", "damaged", "nup")}, {"state": "damaged", "files": 3, "damaged": 2, "nup": str(self.update)})
        self.assertIn("An update.nup: romfs/f1.bin", Path(game["check"]["log"]).read_text())
        self.assertEqual(len(checks.logs_of(self.paths, POKOPIA)), 3)
        self.assertNotIn("update", game["check"]["key"] + Path(game["check"]["log"]).name)
        plan, summary = batch.run_due(batch.context(), python=Path(sys.executable), check_tools=False)
        self.assertEqual((plan.to_build, summary.built, summary.failed), ([], [], []))
        # Copied again, it alone is read again, then the game is built.
        time.sleep(0.01)
        self.write_update(b"SOUND")
        self.assertEqual(self.check(), ["An update.nup"])
        self.assertEqual(self.look()[1]["check"]["state"], "sound")
        _, summary = batch.run_due(batch.context(), python=Path(sys.executable), check_tools=False)
        self.assertEqual(len(summary.built), 1)

    def test_one_cut_short(self):
        self.write_update(b"CUT")
        self.check()
        self.assertEqual(self.look()[1]["detail"], t("plan.damaged_nup_container", nup="An update.nup"))

    def test_where_none_can_be_checked(self):
        # Those checked keep their verdict; sound is said of all of them, or not.
        self.check()
        (self.paths.python / "bin" / "python3").unlink()
        self.assertEqual(self.look()[1]["check"]["state"], "sound")
        make_nup(self.update.with_name("A newer update.nup"), [(POKOPIA_UPDATE, UPDATE, 131072)])
        data, game = self.look()
        self.assertEqual((data["nup_checks"], game["nups"], game["check"]), (0, 4, None))

    def test_an_nxnative_that_takes_one_file(self):
        # It builds the biggest: the others are not its game's, and are not read.
        commit(self.remote, "Before a4a3c237", {"scripts/build_ipa_from_nsp.py": ONE})
        batch.context().engine.update()
        self.write_update(b"DAMAGED")
        self.assertEqual(self.check(), [self.base.name])
        _, game = self.look()
        self.assertEqual((game["nups"], game["check"]["state"], game["check"]["nup"], game["due"]), (1, "sound", "", True))


class FromEndToEnd(EndToEnd):
    """As the app has it built, by the simulated nxnative, which reads each
    file as the format has it (simulated_nxnative.scan_nups)."""

    def test_built_at_its_newest_version_with_its_dlc(self):
        folder = self.world.sources / "Comet Rally"
        files = world.nups(folder, world.COMET, "Comet Rally", updates=(65536, 131072), dlc=1)
        self.set_up()
        game = self.app.game(world.COMET)
        self.assertEqual((game["nups"], game["source"], game["source_size"], game["due"]), (4, str(folder), sum(path.stat().st_size for path in files), True))
        self.built(self.app.finish(self.app.build()), world.COMET)
        for made in (self.world.inside(world.COMET), self.world.mac_inside(world.COMET)):
            self.assertEqual({file["name"]: file["sha256"] for file in made["inputs"]["files"]}, {path.name: sha256(path) for path in files})
            self.assertEqual((made["info"]["CFBundleShortVersionString"], made["inputs"]["dlc"]), ("1.2.0", [world.dlc_id(world.COMET)]))
        # Without its newest update, the game is built again, at the one below.
        files[2].unlink()
        self.assertEqual(self.app.game(world.COMET)["reasons"], ["source"])
        self.built(self.app.finish(self.app.build()), world.COMET)
        self.assertEqual(self.world.inside(world.COMET)["info"]["CFBundleShortVersionString"], "1.1.0")


if __name__ == "__main__":
    unittest.main()
