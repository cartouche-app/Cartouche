"""The player's games: what their sources folder holds, wherever it is in it.

nxnative's build script takes one game at a time:

- its packages (``.nsp``, ``.xci``, ``.nsz``, ``.xcz``: the base game, its update
  and DLC), which need the player's ``prod.keys``;
- a Switch 2 game's ``.nup`` container, or several, its base game, its
  updates and its DLC each in their own (nups.py), and, for a game whose
  containers hold no DLC, the images of its DLC in an ``aoc`` folder beside
  them, as nxnative names them (``1.img``, ``2.img``…: its --aoc-dir);
- a dump folder, as ``scripts/pack_dump.py`` lays it out (``base/exefs``,
  ``base/romfs``, ``updates/<version>/``, ``dlc/``, or ``exefs/`` and ``romfs/``);
- or a ``.zip`` holding such a dump, which the builder unpacks first.

They may be anywhere in the sources folder: one folder per game, as nxnative
lays a game out, all of them loose in one folder, or in folders of folders,
up to MAX_DEPTH levels down. A game is known by its title ID: the one its
folder's or its files' names carry ("[0100000000010000]"), else the one its
files hold (identify.py: a NUP's table of contents, a ticket's name, or with
prod.keys the header of its NCAs). The packages of one game in several
folders, or beside another game's, are built from a folder of links to them
alone (batch.py), and so are its .nup files; a game's folder that holds only
its own is given to nxnative as it is. What keeps a file or a folder out is said in plain
words (Discovery.issues), and the app shows it: also what nxnative built
already, an IPA, the image of a game's files (romfs.img) or the folder it
builds in, which are no dumps and go in the games folder, where Cartouche
installs them from. The sources are only read, never written.

A game's title ID is the one nxnative gives it, its IPA and its Mac app: a
NUP's packages, then nxnative itself as it builds it, tell a Switch 2 Edition
from the Switch game whose ID its name may carry (_nup_id).
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import stat
import time
import zipfile
from dataclasses import asdict, dataclass, field
from pathlib import Path, PurePosixPath

from . import disks, identify, news, nups, romfs, titles
from .config import write_json
from .i18n import t

PACKAGE_SUFFIXES = identify.PACKAGE_SUFFIXES
NUP_SUFFIX = identify.NUP_SUFFIX
ZIP_SUFFIX = ".zip"
# How deep in the sources folder games are looked for: sources/Switch/Zelda/
# is two levels down.
MAX_DEPTH = 4
# Folders that are never a game's: a build folder nxnative made beside a
# game's packages (its extraction looks like a dump), the builder's own, and
# what the Finder leaves in an archive.
NOT_GAMES = re.compile(r"(?i).*_(?:build|dump)|__MACOSX")
# The folder beside a NUP that holds the images of its DLC, as nxnative names
# DLC in a build folder and in an app, and the name of each image: the DLC's
# number, 1 to 2000 (its title ID less its game's and 0x1000), as nxnative's
# --aoc-dir takes them (scripts/build_ipa_from_nsp.py, stage_external_dlc).
AOC_FOLDER = "aoc"
AOC_IMAGE = re.compile(r"(?i)([1-9][0-9]{0,3})\.img")
AOC_MAX = 2000


@dataclass
class Game:
    """One game of the sources folder."""

    title_id: str
    folder: Path
    kind: str  # "packages", "nup", "dump" or "zip"
    inputs: list[Path]
    size: int
    label: str
    zip_root: str = ""  # the dump's folder inside a ZIP, "" for its root
    name: str = ""  # nxnative's name for the game, when it has a profile
    # Its packages, or its .nup files, are not the only ones of their folder,
    # or are in several folders: it is built from a folder of links to them
    # (batch.py).
    shared: bool = False
    base: bool = True  # holds the base game, not only an update or DLC
    # The DLC images of a NUP's game, from the aoc folder beside it, by their number.
    aoc: list[Path] = field(default_factory=list)
    # A dump's files as the look found them (DumpWalks): the plan takes its
    # fingerprint from there, without a walk of its own through them.
    walk: DumpWalk | None = field(default=None, compare=False, repr=False)

    @property
    def needs_keys(self) -> bool:
        return self.kind == "packages"

    @property
    def display_name(self) -> str:
        return self.name or self.label

    @property
    def source(self) -> Path:
        """What the player sees of it in the Finder: its folder, or its file."""
        one_file = self.kind == "zip" or self.kind == "nup" and len(self.inputs) == 1
        return self.inputs[0] if one_file or self.shared else self.folder

    def fingerprint(self) -> str:
        """What the game's files are, by name, size and modification time.

        A file changed in place keeps neither its size nor its time, so this
        tells a new dump or a new update from the same files without reading
        tens of gigabytes again. Read now: a dump's files are walked again.
        """
        if self.kind == "dump":
            return walk_dump(self.folder).fingerprint
        digest = hashlib.sha256(self.kind.encode())
        for path in sorted(self.inputs) + self.aoc:
            info = path.stat()
            relative = path.relative_to(self.folder).as_posix() if path.is_relative_to(self.folder) else path.name
            digest.update(f"\0{relative}\0{info.st_size}\0{info.st_mtime_ns}".encode())
        return digest.hexdigest()[:24]


@dataclass
class Discovery:
    games: list[Game] = field(default_factory=list)
    issues: list[str] = field(default_factory=list)


def discover(sources: Path, profiles: dict[str, str] | None = None, keys: Path | None = None, cache: Path | None = None,
             walks: DumpWalks | None = None, join_nups: bool = False) -> Discovery:
    """The games of SOURCES, sorted by size, and what kept other files out.

    PROFILES maps the title IDs nxnative has a profile for to the game's name.
    KEYS is the player's prod.keys, which tells the game of a package named
    without its title ID; CACHE keeps what files were found to hold
    (identify.Reader); WALKS, the dumps' walks through their files (none
    kept, each dump walked, without it). JOIN_NUPS: nxnative builds one game
    from several .nup files (Engine.joins_nups), which are then one game here
    (nups.py); without it, each is a copy of its game.
    """
    profiles = profiles or {}
    if not os.path.isdir(sources):
        raise FileNotFoundError(t("library.no_sources", path=sources))
    look = _Look(sources, profiles, identify.Reader(keys, cache), walks or DumpWalks(), join_nups)
    look.folder(sources, 0)
    look.join_nups()
    look.reader.save()
    look.walks.save()
    found = Discovery(issues=look.issues)
    by_title: dict[str, list[Game]] = {}
    for game in look.games:
        by_title.setdefault(game.title_id, []).append(game)
    order = {id(g): i for i, g in enumerate(look.games)}
    for title_id, copies in by_title.items():
        # One game's packages in several folders, its base game in one and
        # its update or DLC in others: they are built together.
        whole = [g for g in copies if g.kind == "packages" and g.base]
        parts = [g for g in copies if g.kind == "packages" and not g.base]
        if whole and parts:
            into = min(whole, key=lambda g: (-g.size, order[id(g)]))
            into.inputs = into.inputs + [p for g in parts for p in g.inputs]
            into.size += sum(g.size for g in parts)
            into.shared = True
            copies = [g for g in copies if g not in parts]
        # Of the copies of one game, the most complete: one with the base
        # game, then the biggest, then the first found.
        best = min(copies, key=lambda g: (not g.base, -g.size, order[id(g)]))
        for other in copies:
            if other is not best:
                found.issues.append(t("library.duplicate", name=look.shown(other.source), title_id=title_id, other=look.shown(best.source)))
        best.name = profiles.get(title_id, "")
        found.games.append(best)
    found.games.sort(key=lambda g: (g.size, g.display_name.casefold()))
    return found


class _Look:
    """One look through the sources folder, folder after folder."""

    def __init__(self, sources: Path, profiles: dict[str, str], reader: identify.Reader, walks: DumpWalks, joins_nups: bool = False):
        self.sources = sources
        self.profiles = profiles
        self.reader = reader
        self.walks = walks
        self.joins_nups = joins_nups
        self.games: list[Game] = []
        self.issues: list[str] = []
        self._visited: set[tuple[int, int]] = set()
        # The .nup files of each folder that holds no packages, and, of one
        # with several, the folder of DLC images beside them: their game's
        # when they are one game's (join_nups).
        self._nups: dict[Path, list[Path]] = {}
        self._images: dict[Path, Path] = {}

    def shown(self, path: Path) -> str:
        """PATH as the player finds it in their sources folder."""
        try:
            relative = path.relative_to(self.sources).as_posix()
        except ValueError:
            return path.name
        return path.name if relative in ("", ".") else relative

    def folder(self, folder: Path, depth: int) -> None:
        news.at("library.folder", self.shown(folder), folder)
        try:
            info = folder.stat()
            if (info.st_dev, info.st_ino) in self._visited:
                return  # a link back to a folder already looked at
            self._visited.add((info.st_dev, info.st_ino))
            # A listing says what each entry is, a link aside: the disk, a NAS
            # often, is not asked again for each.
            with os.scandir(folder) as listing:
                entries = sorted(listing, key=lambda e: e.name.casefold())
        except OSError as error:
            self.issues.append(t("library.unreadable", name=self.shown(folder), error=error))
            return
        # A game's files, as nxnative lists them: any letter case, none of the
        # hidden ones (the AppleDouble "._" file a non-Apple drive keeps
        # beside each).
        files, folders, builds = [], [], []
        for entry in entries:
            if entry.name.startswith("."):
                continue
            path = folder / entry.name
            try:
                if entry.is_file():
                    files.append(path)
                elif entry.is_dir() and not NOT_GAMES.fullmatch(entry.name):
                    folders.append(path)
                elif entry.is_dir() and entry.name.lower().endswith("_build"):
                    builds.append(path)
            except OSError:
                continue
        packages = [p for p in files if p.suffix.lower() in PACKAGE_SUFFIXES]
        nups = [p for p in files if p.suffix.lower() == NUP_SUFFIX]
        top = folder == self.sources
        if nups and not packages:
            self._nups[folder] = nups
        # A folder of DLC images: a NUP's when it is the one game beside it.
        aoc = next((f for f in folders if f.name.casefold() == AOC_FOLDER and _images_in(f)), None)
        if aoc is not None:
            folders = [f for f in folders if f != aoc]
            if self.joins_nups and len(nups) > 1 and not packages:
                self._images[folder], aoc = aoc, None
            elif len(nups) != 1 or packages:
                self.issues.append(t("library.aoc_alone", name=self.shown(aoc)))
                aoc = None
        if packages:
            self._packages(folder, packages, top)
        for nup in nups:
            self._nup(folder, nup, alone=not top and not packages and len(nups) == 1, aoc=aoc)
        if not packages and not nups and is_dump(folder):
            self._dump(folder)
            return  # a dump's own folders are no games
        zips = [p for p in files if p.suffix.lower() == ZIP_SUFFIX]
        for path in zips:
            # A zipped dump is a game beside other games' packages too (all of
            # them loose in one folder); there, a ZIP that holds no dump is the
            # player's own (a manual, saves), and no issue.
            beside = bool(packages or nups)
            self._zip(folder, path, alone=not top and len(zips) == 1 and not beside, quiet=beside)
        if not packages and not nups and not zips:
            self._built(files, builds)
        if depth >= MAX_DEPTH:
            return
        for sub in folders:
            before = (len(self.games), len(self.issues))
            self.folder(sub, depth + 1)
            if top and (len(self.games), len(self.issues)) == before:
                self.issues.append(t("library.nothing", name=sub.name))

    # ---- Each kind ------------------------------------------------------------

    def _name_id(self, names: list[str]) -> str | None:
        return _title_id_from_names(names, self.profiles)

    def _file_ids(self, path: Path) -> list[str] | None:
        """The title IDs PATH holds, read in it; None, and an issue, when it
        cannot tell."""
        try:
            ids = self.reader.ids(path)
            identify.game_of(ids)
            return ids
        except identify.NeedsKeys:
            self.issues.append(t("library.needs_keys", name=self.shown(path)))
        except identify.Unreadable as error:
            self.issues.append(t("library.not_a_game", name=self.shown(path), error=error))
        return None

    def _packages(self, folder: Path, packages: list[Path], top: bool) -> None:
        label = titles.label(folder.name)
        folder_id = None if top else self._name_id([folder.name])
        named = {p: titles.ids_in_name(p.name) for p in packages}
        games = {self._name_id([p.name]) for p in packages} - {None}
        if not top and (games <= {folder_id} if folder_id else len(games) == 1):
            # A game's folder, as nxnative takes it: its packages are its own,
            # as the folder's or their names say.
            title_id = folder_id or games.pop()
            raw = [i for ids in named.values() for i in ids[:1]]
            self.games.append(Game(title_id, folder, "packages", packages, _size(packages), label, base=_holds_base(raw)))
            return
        groups: dict[str, list[tuple[Path, list[str]]]] = {}
        for path in packages:
            title_id = self._name_id([path.name])
            ids = named[path][:1]
            if title_id is None:
                read = self._file_ids(path)
                if read is None:
                    continue
                title_id, ids = identify.game_of(read), read
            groups.setdefault(title_id, []).append((path, ids))
        for title_id, found in groups.items():
            files = [path for path, _ in found]
            raw = [i for _, ids in found for i in ids]
            # Its base game's file first: the one it is named after, and the
            # one the Finder shows.
            first = next((path for path, ids in found if any(int(i, 16) & 0xFFF == 0 for i in ids)), files[0])
            files = [first] + [path for path in files if path != first]
            self.games.append(Game(
                title_id, folder, "packages", files, _size(files),
                label if len(groups) == 1 and not top else titles.label(first.name),
                # Loose in the sources folder, or beside another game's: from links.
                shared=top or len(files) < len(packages), base=_holds_base(raw),
            ))

    def _nup_id(self, nup: Path, named: str | None) -> str | None:
        """The title ID of NUP's game: the one that NAMED, its name's, and its
        packages say together, or the one nxnative gave it when it built it.
        A Switch 2 Edition's NUP is often named after the Switch game, and
        nxnative builds it under its Switch 2 program's ID. A name that says
        another game than the packages is taken at its word. None, and an
        issue, when none tells."""
        try:
            held = self.reader.ids(nup)
            found = identify.nup_game(held if named is None else [named, *held])
        except identify.Unreadable as error:
            if named is None:
                self.issues.append(t("library.not_a_game", name=self.shown(nup), error=error))
                return None
            found = named
        return self.reader.built_as(found)

    def _nup(self, folder: Path, nup: Path, alone: bool, aoc: Path | None = None) -> None:
        title_id = self._nup_id(nup, self._name_id([folder.name, nup.name] if alone else [nup.name]))
        if title_id is None:
            return
        try:
            size = nup.stat().st_size
        except OSError as error:
            self.issues.append(t("library.unreadable", name=self.shown(nup), error=error))
            return
        images = self._aoc(aoc, [nup]) if aoc is not None else []
        self.games.append(Game(title_id, folder, "nup", [nup], size + _size(images), titles.label(folder.name if alone else nup.name), aoc=images))

    def join_nups(self) -> None:
        """Makes one game of the .nup files nxnative builds as one (nups.py),
        in one folder or in several, when it does. Those it would refuse
        beside them are left out, which is said; the others stay as they
        were found."""
        applications: dict[str, list[Game]] = {}
        for game in self.games if self.joins_nups else []:
            if game.kind == "nup":
                applications.setdefault(titles.application_id(game.title_id), []).append(game)
        for application, games in applications.items():
            if len(games) < 2:
                continue
            found = {game.inputs[0]: game for game in games}
            for one in nups.together([nup for game in games if (nup := self._held(game, application)) is not None]):
                self._join(one, found)
        for folder, aoc in self._images.items():
            game = next((g for g in self.games if g.kind == "nup" and set(self._nups[folder]) <= set(g.inputs)), None)
            if game is None:
                self.issues.append(t("library.aoc_alone", name=self.shown(aoc)))
            else:
                self._add_images(game, self._aoc(aoc, game.inputs))

    def _held(self, game: Game, application: str) -> nups.Nup | None:
        """What the .nup file of GAME holds of it; None when its table of
        contents does not tell, or tells of another game than its name."""
        path = game.inputs[0]
        try:
            packages = self.reader.contents(path)
        except identify.Unreadable:
            return None
        if any(titles.application_id(p.title_id) != application if p.title_id else not p.empty for p in packages):
            return None
        return nups.Nup(path, game.title_id, game.size - _size(game.aoc), nups.Held.of(packages))

    def _join(self, one: nups.Together, found: dict[Path, Game]) -> None:
        """Gives the game of ONE's first .nup file its others; FOUND, the
        game of each, as the look found them."""
        game = found[one.first.path]
        for nup in one.copies:
            self.games.remove(found[nup.path])
            self.issues.append(t("library.duplicate", name=self.shown(nup.path), title_id=game.title_id, other=self.shown(one.instead_of(nup).path)))
        for nup in one.others:
            other = found[nup.path]
            self.games.remove(other)
            game.inputs.append(nup.path)
            game.size += nup.size
            self._add_images(game, other.aoc)
        beside = set(self._nups.get(game.folder, [])) if game.folder != self.sources else set()
        if beside and beside <= {nup.path for nup in (one.first, *one.others, *one.copies)}:
            game.label = titles.label(game.folder.name)
        if one.others:
            game.shared = beside != set(game.inputs)
            if game.aoc and (own := self._with_dlc(game.inputs)) is not None:
                for folder in dict.fromkeys(image.parent for image in game.aoc):
                    self.issues.append(t("library.aoc_in_nup", name=self.shown(folder), nup=self.shown(own)))
                game.size -= _size(game.aoc)
                game.aoc = []

    def _add_images(self, game: Game, images: list[Path]) -> None:
        """Gives GAME the DLC images IMAGES of a folder, but one of a number
        it has from another, which is said."""
        taken = {int(image.stem): image for image in game.aoc}
        for image in images:
            kept = taken.setdefault(int(image.stem), image)
            if kept is image:
                game.size += size_of(image)
            else:
                self.issues.append(t("library.aoc_twice", name=self.shown(image), other=self.shown(kept)))
        game.aoc = [taken[number] for number in sorted(taken)]

    def _with_dlc(self, files: list[Path]) -> Path | None:
        """The first of FILES, a game's .nup files, that holds DLC of its
        own; nxnative says what it cannot read."""
        for nup in files:
            try:
                if identify.nup_lists_dlc(nup):
                    return nup
            except (OSError, identify.Unreadable):
                continue
        return None

    def _aoc(self, folder: Path, files: list[Path]) -> list[Path]:
        """The DLC images of FOLDER that nxnative takes beside FILES, a
        game's .nup files, by their number: none when one holds DLC of its
        own, which nxnative builds instead (it refuses --aoc-dir then). What
        is left out is said."""
        own = self._with_dlc(files)
        if own is not None:
            self.issues.append(t("library.aoc_in_nup", name=self.shown(folder), nup=self.shown(own)))
            return []
        taken: dict[int, Path] = {}
        for image in _images_in(folder):
            match = AOC_IMAGE.fullmatch(image.name)
            number = int(match.group(1)) if match else 0
            if not 0 < number <= AOC_MAX:
                self.issues.append(t("library.aoc_name", name=self.shown(image)))
            elif number in taken:
                self.issues.append(t("library.aoc_twice", name=self.shown(image), other=self.shown(taken[number])))
            elif not romfs.is_image(image):
                self.issues.append(t("library.aoc_not_image", name=self.shown(image)))
            else:
                taken[number] = image
        return [taken[number] for number in sorted(taken)]

    def _dump(self, folder: Path) -> None:
        title_id = dump_title_id(folder)
        if not title_id:
            self.issues.append(t("library.dump_without_id", name=self.shown(folder)))
            return
        walk = self.walks.walk(folder)
        self.games.append(Game(title_id, folder, "dump", [folder], walk.size, titles.label(folder.name), walk=walk))

    def _built(self, files: list[Path], builds: list[Path]) -> None:
        """What nxnative built already, in a folder that holds no game: an
        IPA, the image of a game's files, the folder it builds a game in.
        Beside a game they are the player's to keep; alone they are why no
        game is found."""
        for path in files:
            name = path.name.lower()
            if name.endswith(".ipa"):
                self.issues.append(t("library.built_ipa", name=self.shown(path)))
            elif name.endswith("romfs.img"):
                self.issues.append(t("library.romfs_image", name=self.shown(path)))
        for path in builds:
            self.issues.append(t("library.build_folder", name=self.shown(path)))

    def _zip(self, folder: Path, path: Path, alone: bool, quiet: bool = False) -> None:
        try:
            self.games.append(_zip_game(path, folder, titles.label(folder.name if alone else path.name)))
        except NoDump as error:
            if not quiet:
                self.issues.append(t("library.bad_zip", name=self.shown(path), error=error))
        except (OSError, ValueError, zipfile.BadZipFile, zipfile.LargeZipFile) as error:
            self.issues.append(t("library.bad_zip", name=self.shown(path), error=error))


# What nxnative's own commands write in a dump's folder when it is given
# there (handmade.py): its build folder, its IPA, its Mac app. No part of
# the dump: neither its size nor what says it changed.
MADE_BY_NXNATIVE = re.compile(r"(?i).*_build|.*\.ipa|.*\.app")


# How long before a walk a folder may have changed for the walk to be taken
# again without a look at its files: one that changed in the same tick of
# its time may change again in it, unseen (two seconds on a disk formatted
# for Windows, one on Mac OS Extended).
RACY_NS = 2_000_000_000


@dataclass
class DumpWalk:
    """A dump's files, as one walk through its folders found them
    (walk_dump): the fingerprint of their names, sizes and times
    (Game.fingerprint) and their size; and each folder walked, by its path in
    the dump ("" for the dump's own), with its time and its inode, which
    change when a file is added to it, removed or renamed, or the folder is
    another of the same name."""

    fingerprint: str
    size: int
    folders: dict[str, list[int]] = field(default_factory=dict)
    began: int = 0  # time.time_ns() as the walk began


def walk_dump(folder: Path) -> DumpWalk:
    """The files of the dump in FOLDER, each looked at once: those under it,
    the hidden ones too, without what nxnative made there, the AppleDouble
    "._" files and a link's folder. A file gone between its folder's listing
    and its look counts for nothing, as a folder that cannot be read; but no
    fingerprint is told of a dump whose disk stopped answering meanwhile,
    whose files would look changed."""
    began = time.time_ns()
    found: list[tuple[list[str], int, int]] = []
    folders: dict[str, list[int]] = {}
    waiting: list[tuple[str, list[str]]] = [(str(folder), [])]
    failing = False
    while waiting:
        here, parts = waiting.pop()
        try:
            # Its time before its listing: a file added meanwhile changes it.
            info = os.stat(here)
            folders["/".join(parts)] = [info.st_mtime_ns, info.st_ino]
            with os.scandir(here) as listing:
                entries = list(listing)
        except OSError as error:
            failing = failing or disks.is_failing(error)
            continue
        for entry in entries:
            news.still()
            path = parts + [entry.name]
            if not parts and MADE_BY_NXNATIVE.fullmatch(entry.name):
                continue
            try:
                if entry.is_dir(follow_symlinks=False):
                    waiting.append((entry.path, path))
                    continue
            except OSError:
                pass
            if entry.name.startswith("._"):
                continue
            try:
                info = os.stat(entry.path)
            except OSError as error:
                failing = failing or disks.is_failing(error)
                continue
            if stat.S_ISREG(info.st_mode):
                found.append((path, info.st_size, info.st_mtime_ns))
    # In the order of their paths, as Game.fingerprint() always took them.
    found.sort(key=lambda item: item[0])
    digest = hashlib.sha256(b"dump")
    for path, size, mtime in found:
        digest.update(f"\0{'/'.join(path)}\0{size}\0{mtime}".encode(errors="surrogateescape"))
    return DumpWalk("" if failing else digest.hexdigest()[:24], sum(size for _, size, _ in found), folders, began)


class DumpWalks:
    """The dumps' walks through their files (walk_dump), the last of each
    dump kept at CACHE (a JSON file; None keeps none).

    TRUST takes a dump whose folders are all as its last walk found them as
    that walk found its files, with a look at its folders alone: what the
    app reads while a batch runs (api.py), and the batch's plan of the games
    asked for meanwhile (batch.Runner._add). The batch's builds then use the
    disk, and a look at each of a dump's tens of thousands of files took
    more than a quarter of an hour. A file changed in place changes no
    folder: the next walk without TRUST, once the batch is over, finds it.
    """

    VERSION = 1

    def __init__(self, cache: Path | None = None, trust: bool = False):
        self.cache = cache
        self.trust = trust
        self._entries: dict[str, dict] | None = None
        self._seen: set[str] = set()
        self._changed = False

    def walk(self, folder: Path) -> DumpWalk:
        news.at("library.walk", folder.name, folder)
        entries = self._load()
        name = str(folder)
        self._seen.add(name)
        if self.trust:
            kept = _unchanged(entries.get(name), folder)
            if kept is not None:
                return kept
        walk = walk_dump(folder)
        if walk.fingerprint:
            entries[name] = asdict(walk)
            self._changed = True
        return walk

    def _load(self) -> dict[str, dict]:
        if self._entries is None:
            self._entries = {}
            if self.cache is not None:
                try:
                    data = json.loads(self.cache.read_text(encoding="utf-8"))
                    if isinstance(data, dict) and data.get("version") == self.VERSION and isinstance(data.get("dumps"), dict):
                        self._entries = {k: v for k, v in data["dumps"].items() if isinstance(v, dict)}
                except (OSError, ValueError):
                    pass
        return self._entries

    def save(self) -> None:
        """Keeps the walks, without the dumps no longer looked at."""
        if self.cache is None:
            return
        entries = self._load()
        gone = set(entries) - self._seen
        if not self._changed and not gone:
            return
        for name in gone:
            del entries[name]
        try:
            write_json(self.cache, {"version": self.VERSION, "dumps": entries})
        except OSError:
            # Only a cache: the next look walks the dumps again.
            pass


def _unchanged(kept: object, folder: Path) -> DumpWalk | None:
    """KEPT, the last walk of the dump in FOLDER as DumpWalks keeps it, when
    each folder it walked is still as it found it; else None."""
    try:
        walk = DumpWalk(str(kept["fingerprint"]), int(kept["size"]),
                        {str(k): [int(v[0]), int(v[1])] for k, v in kept["folders"].items()}, int(kept["began"]))
    except (TypeError, KeyError, ValueError, IndexError, AttributeError):
        return None
    if "" not in walk.folders:
        return None
    for relative, (mtime, inode) in walk.folders.items():
        news.still()
        if mtime >= walk.began - RACY_NS:
            return None
        try:
            info = os.stat(folder / relative)
        except OSError:
            return None
        if (info.st_mtime_ns, info.st_ino) != (mtime, inode):
            return None
    return walk


def _size(paths: list[Path]) -> int:
    """The size of PATHS, the files the look found: one gone before it is
    measured counts for nothing, so that the player moving a file away, or
    another program writing and removing one, as the look goes through the
    folder, does not end the whole look on it."""
    return sum(size_of(p) for p in paths)


def size_of(path: Path) -> int:
    try:
        return path.stat().st_size
    except OSError:
        return 0


def _images_in(folder: Path) -> list[Path]:
    """The .img files of FOLDER, in any letter case, as nxnative lists them:
    not the hidden ones (the AppleDouble "._" file a non-Apple drive keeps
    beside each), by name."""
    try:
        entries = sorted(folder.iterdir(), key=lambda p: (p.name.casefold(), p.name))
    except OSError:
        return []
    found = []
    for entry in entries:
        try:
            if entry.suffix.lower() == ".img" and not entry.name.startswith(".") and entry.is_file():
                found.append(entry)
        except OSError:
            continue
    return found


def _holds_base(ids: list[str]) -> bool:
    """Whether the title IDs of a game's packages include its base game's;
    true when none is known."""
    return not ids or any(int(i, 16) & 0xFFF == 0 for i in ids if titles.is_title_id(i))


def _title_id_from_names(names: list[str], profiles: dict[str, str]) -> str | None:
    for name in names:
        ids = titles.ids_in_name(name)
        if ids:
            return titles.game_title_id(ids[0])
        for short in titles.SHORT_BRACKETED.findall(name):
            candidate = short.upper() + "0"
            if candidate in profiles:
                return candidate
    return None


# ---- Dumps -------------------------------------------------------------------


def _npdm_candidates(folder: Path) -> list[Path]:
    found = [p for p in (folder / "base/exefs/main.npdm", folder / "exefs/main.npdm") if p.is_file()]
    updates = folder / "updates"
    if updates.is_dir():
        versions = sorted((p for p in updates.iterdir() if p.is_dir() and p.name.isdigit()), key=lambda p: int(p.name), reverse=True)
        found += [v / "exefs/main.npdm" for v in versions if (v / "exefs/main.npdm").is_file()]
    return found


def is_dump(folder: Path) -> bool:
    """Whether FOLDER is laid out as scripts/pack_dump.py takes a dump."""
    updates = folder / "updates"
    versions = [p for p in updates.iterdir() if p.is_dir() and p.name.isdigit()] if updates.is_dir() else []
    complete_update = any((v / "exefs/main.npdm").is_file() and (v / "romfs").is_dir() for v in versions)
    if (folder / "base/exefs/main.npdm").is_file():
        return (folder / "base/romfs").is_dir() or any((v / "romfs").is_dir() for v in versions)
    if (folder / "exefs/main.npdm").is_file() and (folder / "romfs").is_dir():
        return True
    return complete_update


def dump_title_id(folder: Path) -> str | None:
    """The program ID a dump's NPDM declares: the base game's, else the newest update's."""
    for npdm in _npdm_candidates(folder):
        try:
            title_id = titles.npdm_title_id(npdm.read_bytes()[: 1 << 20])
        except OSError:
            continue
        if title_id:
            return title_id
    return None


# ---- Dumps in a ZIP ----------------------------------------------------------


class NoDump(ValueError):
    """A ZIP that holds no dump: no game, maybe no game's at all."""


def mac_metadata(name: str) -> bool:
    """A Finder archive's __MACOSX/ copy or an AppleDouble "._" file: no part of a dump."""
    parts = name.split("/")
    return parts[0] == "__MACOSX" or parts[-1].startswith("._") or parts[-1] == ".DS_Store"


def safe_member(name: str) -> str:
    """A ZIP member's path, checked: relative, no "..", forward slashes."""
    name = name.replace("\\", "/")
    while name.startswith("./"):
        name = name[2:]
    if not name or name.startswith("/") or re.match(r"^[A-Za-z]:", name) or "\0" in name:
        raise ValueError(f"unsafe path in the archive: {name!r}")
    parts = [part for part in name.split("/") if part not in ("", ".")]
    if any(part == ".." for part in parts):
        raise ValueError(f"unsafe path in the archive: {name!r}")
    return "/".join(parts)


def inspect_zip(path: Path) -> tuple[str, str, int]:
    """(the dump's folder inside the ZIP, its title ID, the bytes it unpacks to).

    The dump may sit at the archive's root or in a folder of it (a game's
    name, usually). An archive with two games, links or unsafe paths is
    refused.
    """
    with zipfile.ZipFile(path) as archive:
        files: dict[str, zipfile.ZipInfo] = {}
        for info in archive.infolist():
            if info.is_dir():
                continue
            name = safe_member(info.filename)
            if mac_metadata(name):
                continue
            if stat.S_ISLNK((info.external_attr >> 16) & 0xFFFF):
                raise ValueError(f"link in the archive: {name}")
            if name in files:
                raise ValueError(f"duplicate path in the archive: {name}")
            files[name] = info
        roots = {""} | {"/".join(n.split("/")[:i]) for n in files for i in range(1, n.count("/") + 1)}
        candidates: list[tuple[str, str]] = []
        for root in roots:
            prefix = root + "/" if root else ""
            below = {n[len(prefix) :] for n in files if n.startswith(prefix)}

            def tree(relative: str) -> bool:
                return any(n.startswith(relative + "/") for n in below)

            updates = sorted(
                (int(m.group(1)) for n in below if (m := re.fullmatch(r"updates/(\d+)/exefs/main\.npdm", n))),
                reverse=True,
            )
            complete = [v for v in updates if tree(f"updates/{v}/romfs")]
            if "base/exefs/main.npdm" in below and (tree("base/romfs") or complete):
                candidates.append((root, prefix + "base/exefs/main.npdm"))
            elif "exefs/main.npdm" in below and tree("romfs"):
                candidates.append((root, prefix + "exefs/main.npdm"))
            elif complete:
                candidates.append((root, prefix + f"updates/{complete[0]}/exefs/main.npdm"))
        by_title: dict[str, list[str]] = {}
        for root, npdm in candidates:
            with archive.open(files[npdm]) as stream:
                title_id = titles.npdm_title_id(stream.read(1 << 20))
            if title_id:
                by_title.setdefault(title_id, []).append(root)
        if not by_title:
            raise NoDump("no dump in the archive (base/exefs and base/romfs, updates/<version>/, or exefs/ and romfs/)")
        if len(by_title) > 1:
            raise ValueError("the archive holds several games: " + ", ".join(sorted(by_title)))
        title_id, roots_of_title = next(iter(by_title.items()))
        root = min(roots_of_title, key=lambda r: (r.count("/"), len(r), r))
        prefix = root + "/" if root else ""
        size = sum(info.file_size for name, info in files.items() if name.startswith(prefix))
        return root, title_id, size


def _zip_game(path: Path, folder: Path, label: str) -> Game:
    """The game of a ZIP of a dump; ValueError (or zipfile's) when it holds none."""
    root, title_id, size = inspect_zip(path)
    return Game(title_id, folder, "zip", [path], size, label, zip_root=root)


def unpack_zip(game: Game, destination: Path, progress=None, stop=None) -> Path:
    """Unpacks the dump of GAME's ZIP into DESTINATION, without its outer folder."""
    import shutil

    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)
    prefix = game.zip_root + "/" if game.zip_root else ""
    done = 0
    try:
        with zipfile.ZipFile(game.inputs[0]) as archive:
            members = []
            for info in archive.infolist():
                if info.is_dir():
                    continue
                name = safe_member(info.filename)
                if mac_metadata(name):
                    continue
                if stat.S_ISLNK((info.external_attr >> 16) & 0xFFFF):
                    raise ValueError(f"link in the archive: {name}")
                if not name.startswith(prefix) or name == prefix:
                    continue
                members.append((info, PurePosixPath(name[len(prefix) :])))
            total = sum(info.file_size for info, _ in members) or 1
            for info, relative in members:
                target = destination.joinpath(*relative.parts)
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(info) as source, open(target, "xb") as output:
                    while block := source.read(4 << 20):
                        if stop is not None and stop.is_set():
                            raise InterruptedError("stopped")
                        output.write(block)
                        done += len(block)
                        if progress:
                            progress(done, total)
                # The entry's own time, so that the same ZIP unpacked again
                # gives the same files to nxnative, which then reuses its
                # extraction instead of starting over.
                try:
                    stamp = time.mktime(info.date_time + (0, 0, -1))
                    os.utime(target, (stamp, stamp))
                except (OverflowError, ValueError, OSError):
                    pass
        if not is_dump(destination):
            raise ValueError("the archive did not unpack to a dump")
        return destination
    except BaseException:
        shutil.rmtree(destination, ignore_errors=True)
        raise


def walk_size(folder: Path) -> int:
    """The bytes the files under FOLDER take, links not followed."""
    total = 0
    for root, _dirs, files in os.walk(folder):
        news.still()
        for name in files:
            news.still()
            try:
                total += os.lstat(os.path.join(root, name)).st_size
            except OSError:
                pass
    return total
