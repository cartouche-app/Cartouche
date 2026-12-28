"""The builds a player makes with nxnative's own commands, beside a game's files.

nxnative's script (scripts/build_ipa_from_nsp.py), run in Terminal, writes
what it makes in the folder it was given, beside the game's packages, its
NUP or its dump (nxnative's README, "Build from the command line";
docs/development.md, "The packing script in detail"): the IPA, named as the
game's profile names it ("MarioKartWorld.ipa", "-provisional.ipa" for a game
it surveyed and built from a profile it guessed), the game's Mac app with
--platform mac-app, named after the game ("<game name>.app"), and its build
folder, "<title ID>_build". Their Info.plist names the game (DMTitleID, or
the bundle ID org.nxnative.<title ID>) and the commit they were made from
(DMCommit), as the builder's own do.

The builder takes them in as builds of the game, without building it again
and without touching them (decision 209):

- The plan finds them in the folder of each game of the sources (Finder,
  in planner.py), by their Info.plist, and counts the newest as the game's
  build when it is newer than the game's last one: the game is no longer
  "never built", and what nxnative changed since is counted from its commit.
  The dump's own files leave them out (library.walk_dump).
- A process of its own, `cartouche-builder take-in`, which the app's look at
  the library starts while no batch runs (api.py), as it starts the NUPs'
  check (checks.py), copies each into the games folder as the builder puts
  its own builds there: the IPA under the name Cartouche gives it, in place
  of the game's IPA there; the app as the games folder keeps apps, as it is
  on this Mac's disk, in one file on a NAS (macapps.py). A copy is an APFS
  clone on the same Mac volume, which takes no room. It is written under a
  hidden name, then takes its place under the batch lock, so that no batch
  writes the game's IPA meanwhile; a batch that begins stops it, and it goes
  on at the next look. The game's record then says where the build came from
  (origin "handmade", its source).
- Cartouche on the iPhone then finds the IPA in the games folder, and the
  console on this Mac the app, as any game's.

A game nxnative has no profile for, which its script surveyed and built from
a profile it guessed, is taken in too; the builder still does not build it.
A build of nxnative's for this Mac without an app (--platform mac), which
nxnative's own command runs, is no app to take in. What is in the games
folder, or in the Mac apps folder, is never taken from: the builder's own.
"""

from __future__ import annotations

import fcntl
import json
import os
import shutil
import subprocess
import sys
import time
from contextlib import contextmanager
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path

from . import config as configs
from . import ipa as ipas
from . import library, macapps
from . import status as statuses
from .i18n import t
from .paths import Paths
from .state import Build, MacBuild, Record, now_iso
from .workspace import free_gb, remove_tree, same_volume

# The hidden name a copy is written under, beside where it goes.
STAGED = ".handmade-partial"
# Seconds between two looks, while a copy is written, at whether a batch began.
POLL = 2.0


@dataclass
class Made:
    """An IPA or an app nxnative made, as its Info.plist says it."""

    path: Path
    title_id: str
    built: int  # when it was made, in seconds: an IPA's Info.plist entry, an app's Info.plist
    commit: str
    dirty: bool = False
    chain: str = ""
    version: str = ""
    name: str = ""

    @property
    def built_at(self) -> str:
        return datetime.fromtimestamp(self.built).astimezone().isoformat()

    def newer_than(self, built_at: str) -> bool:
        try:
            return self.built > datetime.fromisoformat(built_at).timestamp() + 1
        except ValueError:
            return True

    def same_as(self, source: str, built_at: str, commit: str) -> bool:
        return source == str(self.path) and built_at == self.built_at and commit[:12] == self.commit[:12]


@dataclass
class Handmade:
    """The game's newest IPA and app beside its files."""

    ipa: Made | None = None
    app: Made | None = None
    # What of them is newer than what the games folder holds, or missing
    # there: "ipa", "app".
    due: set[str] = field(default_factory=set)

    def __bool__(self) -> bool:
        return self.ipa is not None or self.app is not None

    def build(self) -> Build | None:
        """The IPA as the game's build, until it is taken in."""
        made = self.ipa
        if made is None:
            return None
        return Build(commit=made.commit, built_at=made.built_at, ipa=made.path.name, size=_size(made.path), chain=made.chain,
                     version=made.version, name=made.name, origin="handmade", dirty=made.dirty, source=str(made.path))

    def mac_build(self, folder: Path | None = None, app: str = "", packed: bool = False) -> MacBuild | None:
        """The app as the game's Mac app, until it is taken in, or once it
        is (FOLDER, APP: where the games folder keeps it)."""
        made = self.app
        if made is None:
            return None
        return MacBuild(commit=made.commit, built_at=made.built_at, app=app or made.path.name, folder=str(folder or made.path.parent),
                        packed=packed, chain=made.chain, version=made.version, name=made.name, dirty=made.dirty, origin="handmade",
                        source=str(made.path))


# ---- Finding them ------------------------------------------------------------------


class Finder:
    """What nxnative made in the folders of the sources, each folder read
    once, each file's Info.plist once. OUTSIDE: the folders never taken
    from (the games folder, the Mac apps folder)."""

    def __init__(self, outside: list[Path | None] | None = None):
        # Their links followed once, not again for each game's folder.
        self.outside = {real for p in (outside or []) if p is not None and (real := _real(p)) is not None}
        self._folders: dict[Path, list[tuple[str, Made]]] = {}

    def find(self, folder: Path, title_id: str) -> Handmade:
        found = Handmade()
        for kind, made in self._read(folder):
            if made.title_id == title_id.upper():
                if kind == "ipa" and (found.ipa is None or made.built > found.ipa.built):
                    found.ipa = made
                elif kind == "app" and (found.app is None or made.built > found.app.built):
                    found.app = made
        return found

    def _read(self, folder: Path) -> list[tuple[str, Made]]:
        if folder in self._folders:
            return self._folders[folder]
        made: list[tuple[str, Made]] = []
        self._folders[folder] = made
        real = _real(folder)
        if real is not None and any(real.is_relative_to(outside) for outside in self.outside):
            return made
        try:
            entries = sorted(folder.iterdir(), key=lambda p: p.name.casefold())
        except OSError:
            return made
        for entry in entries:
            name = entry.name
            if name.startswith("."):
                continue
            try:
                if name.lower().endswith(".ipa") and entry.is_file():
                    found = _ipa(entry)
                    if found:
                        made.append(("ipa", found))
                elif name.endswith(".app") and entry.is_dir() and not entry.is_symlink():
                    found = _app(entry)
                    if found:
                        made.append(("app", found))
            except OSError:
                continue
        return made


def _ipa(path: Path) -> Made | None:
    info = ipas.read_info(path)
    if info is None or not info.title_id or not info.commit:
        return None
    built = int(info.built.astimezone().timestamp()) if info.built else int(path.stat().st_mtime)
    return Made(path, info.title_id, built, info.commit, info.dirty, info.chain or "", info.version or "", info.name or "")


def _app(path: Path) -> Made | None:
    info = macapps.read_info(path)
    if info is None or not info.title_id or not info.commit:
        return None
    try:
        built = int((path / "Contents" / "Info.plist").stat().st_mtime)
    except OSError:
        return None
    return Made(path, info.title_id, built, info.commit, info.dirty, info.chain or "", info.version or "", info.name or "")


def _real(path: Path) -> Path | None:
    """PATH with its links followed; None where they cannot be."""
    try:
        return path.resolve()
    except OSError:
        return None


def _size(path: Path) -> int:
    try:
        return path.stat().st_size if path.is_file() else macapps.size(path)
    except OSError:
        return 0


def due(found: Handmade, record: Record | None, ipa_kept: Path | None, app_kept: Path | None, ios: bool = True, mac: bool = True) -> set[str]:
    """What of FOUND goes to the games folder: an IPA (IOS) or an app (MAC)
    newer than the game's last build of it, or the same one, gone from the
    games folder (IPA_KEPT, APP_KEPT: the game's there)."""
    wanted: set[str] = set()
    build = record.build if record else None
    if ios and found.ipa is not None:
        made = found.ipa
        if build is None or made.newer_than(build.built_at):
            wanted.add("ipa")
        elif ipa_kept is None and made.same_as(build.source, build.built_at, build.commit):
            wanted.add("ipa")
    built = record.mac if record else None
    if mac and found.app is not None:
        made = found.app
        if built is None or made.newer_than(built.built_at):
            wanted.add("app")
        elif app_kept is None and made.same_as(built.source, built.built_at, built.commit):
            wanted.add("app")
    found.due = wanted
    return wanted


# ---- What was done ---------------------------------------------------------------


class State:
    """handmade.json: the copy being written now, and what each game's last
    take-in did when it could not end (no room, the game open, a failure)."""

    def __init__(self, paths: Paths, games: dict[str, dict] | None = None, now: dict | None = None):
        self.paths = paths
        self.games = games or {}
        self.now = now

    @property
    def file(self) -> Path:
        return self.paths.root / "handmade.json"

    @classmethod
    def load(cls, paths: Paths) -> "State":
        try:
            data = json.loads((paths.root / "handmade.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return cls(paths)
        if not isinstance(data, dict) or data.get("version") != 1 or not isinstance(data.get("games"), dict):
            return cls(paths)
        games = {k: v for k, v in data["games"].items() if isinstance(v, dict)}
        now = data.get("now") if isinstance(data.get("now"), dict) else None
        return cls(paths, games, now)

    def taking(self, title_id: str) -> str:
        """What of the game is copied now: "ipa", "app" or ""."""
        now = self.now
        if now and now.get("title_id") == title_id.upper() and statuses.alive(now.get("pid")):
            return str(now.get("what") or "")
        return ""

    def note(self, title_id: str, what: str, result: dict | None) -> None:
        notes = self.games.setdefault(title_id.upper(), {})
        if result is None:
            notes.pop(what, None)
        else:
            notes[what] = {**result, "at": now_iso()}
        if not notes:
            self.games.pop(title_id.upper(), None)

    def save(self) -> None:
        configs.write_json(self.file, {"version": 1, "games": self.games, "now": self.now}, mode=0o644)


def describe(found: Handmade, state: State, title_id: str) -> dict | None:
    """The game's builds beside its files, as the app shows them."""
    if not found:
        return None
    notes = state.games.get(title_id.upper(), {})

    def one(made: Made | None, what: str) -> dict | None:
        if made is None:
            return None
        return {"path": str(made.path), "name": made.path.name, "built_at": made.built_at, "commit": made.commit,
                "due": what in found.due, "last": notes.get(what) if what in found.due else None}

    return {"ipa": one(found.ipa, "ipa"), "app": one(found.app, "app"), "now": state.taking(title_id)}


# ---- Taking them in ------------------------------------------------------------------


@contextmanager
def _lock(paths: Paths):
    """The take-in's lock: True while this process holds it."""
    paths.locks.mkdir(parents=True, exist_ok=True)
    fd = os.open(paths.locks / "handmade.lock", os.O_RDWR | os.O_CREAT, 0o600)
    try:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            yield False
            return
        yield True
    finally:
        os.close(fd)


def running(paths: Paths) -> bool:
    with _lock(paths) as held:
        return not held


def batch_running(paths: Paths) -> bool:
    return bool((statuses.read(paths) or {}).get("running"))


def start(paths: Paths) -> bool:
    """Starts `cartouche-builder take-in` in a process of its own, which goes
    on after the caller ends: whether it was started. Never two at once, and
    never while a batch runs."""
    if running(paths) or batch_running(paths):
        return False
    package = Path(__file__).resolve().parents[1]
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join(p for p in (str(package), env.get("PYTHONPATH", "")) if p)
    paths.logs.mkdir(parents=True, exist_ok=True)
    try:
        with open(paths.logs / "handmade.log", "a", encoding="utf-8") as log:
            subprocess.Popen(
                [sys.executable, "-m", "cartouche_builder", "take-in"],
                cwd=package, env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True,
            )
    except OSError:
        return False
    return True


class _Stop:
    """Set once a batch begins, looked at every POLL seconds at most."""

    def __init__(self, paths: Paths):
        self.paths = paths
        self.last = 0.0
        self.seen = False

    def is_set(self) -> bool:
        if not self.seen and time.monotonic() - self.last >= POLL:
            self.last = time.monotonic()
            self.seen = batch_running(self.paths)
        return self.seen


def run(ctx, log=None) -> int:
    """Copies into the games folder each build nxnative made beside a game's
    files that is due, one at a time, until a batch begins:
    `cartouche-builder take-in`."""
    log = log or (lambda message: None)
    paths, config = ctx.paths, ctx.config
    with _lock(paths) as held:
        if not held:
            log(t("handmade.running"))
            return 0
        sources, games_folder = config.path("sources"), config.path("games")
        if sources is None or not os.path.isdir(sources):
            return 0
        place = macapps.place(config)
        found = library.discover(sources, {}, keys=config.path("keys"), cache=paths.identified)
        finder = Finder([games_folder, place.library, place.installs])
        state = State.load(paths)
        stop = _Stop(paths)
        for game in sorted(found.games, key=lambda g: g.display_name.casefold()):
            if stop.is_set():
                log(t("handmade.batch"))
                break
            title_id = game.title_id
            made = finder.find(game.folder, title_id)
            if not made:
                continue
            record = ctx.store.get(title_id)
            ipa_kept = _kept_ipa(games_folder, title_id, record)
            app_kept = place.find(title_id, record.mac.app if record.mac else "")
            wanted = due(made, record, ipa_kept, app_kept, ios=config.on_ios(title_id) and games_folder is not None,
                         mac=config.on_mac(title_id))
            for what in ("ipa", "app"):
                if what not in wanted or stop.is_set():
                    continue
                state.now = {"title_id": title_id, "what": what, "pid": os.getpid(), "since": now_iso()}
                state.save()
                shown = (made.ipa.name if what == "ipa" else made.app.name) or game.display_name
                log(t(f"handmade.taking_{what}", name=shown))
                try:
                    if what == "ipa":
                        result = take_ipa(ctx, title_id, made, record, games_folder, ipa_kept, shown, stop)
                    else:
                        result = take_app(ctx, title_id, made, record, place, app_kept, shown, stop)
                except InterruptedError:
                    result = {"result": "later"}
                except OSError as error:
                    result = {"result": "failed", "error": str(error)}
                state.now = None
                # What did not end for a reason of its own is said on the sheet.
                state.note(title_id, what, result if result["result"] in ("no_room", "open", "failed") else None)
                state.save()
                log(t(f"handmade.{result['result']}", name=shown, **{k: v for k, v in result.items() if k != "result"}))
                # The record changed: the app is compared with the IPA taken in.
                record = ctx.store.get(title_id)
        state.now = None
        state.save()
    return 0


def _kept_ipa(games: Path | None, title_id: str, record: Record) -> Path | None:
    """The game's IPA in the games folder: by its recorded name, else by
    its Info.plist."""
    if games is None:
        return None
    if record.build and record.build.ipa and (games / record.build.ipa).is_file():
        return games / record.build.ipa
    found = ipas.find_in_folder(games, title_id)
    return found[0] if found else None


def _room(source: Path, folder: Path, size: int, min_free_gb: float) -> dict | None:
    """What is missing in FOLDER for a copy of SIZE bytes, None when it fits
    (a clone on the same volume takes no room)."""
    if sys.platform == "darwin" and same_volume(source, folder):
        return None
    free = free_gb(folder)
    needed = size / 2**30 + min_free_gb
    return None if free >= needed else {"result": "no_room", "needed": round(needed), "free": round(free)}


def take_ipa(ctx, title_id: str, made: Handmade, record: Record, games: Path, kept: Path | None, shown: str, stop) -> dict:
    """The IPA beside the game's files copied into GAMES: in place of the
    game's IPA there (KEPT), else under the name Cartouche gives it.
    Returns {"result": "taken"}, "no_room" (with what is "needed" and
    "free", in GB) or "later" (a batch began, or built the game meanwhile)."""
    from .batch import Busy, batch_lock

    source = made.ipa.path
    name = kept.name if kept is not None else ipas.file_name(shown, title_id)
    size = source.stat().st_size
    short = _room(source, games, size, ctx.config.min_free_gb)
    if short:
        return short
    staged = ipas.stage(source, games / f".{name}{STAGED}", stop=stop)
    try:
        with batch_lock(ctx.paths):
            if _moved(ctx.store.get(title_id), record) or stop.is_set():
                return {"result": "later"}
            os.replace(staged, games / name)
            build = made.build()
            build.ipa, build.size = name, size
            ctx.store.built(title_id, build)
    except Busy:
        return {"result": "later"}
    finally:
        staged.unlink(missing_ok=True)
    return {"result": "taken"}


def take_app(ctx, title_id: str, made: Handmade, record: Record, place: macapps.Place, kept: Path | None, shown: str, stop) -> dict:
    """The app beside the game's files kept in the games folder, as the
    builder keeps its own (macapps.py): as it is on this Mac's disk, in
    place of the game's app there; in one file on a NAS. Returns as
    take_ipa does, or "open": the game's app there is playing."""
    from .batch import Busy, batch_lock

    source = made.app.path
    folder = place.library
    folder.mkdir(parents=True, exist_ok=True)
    size = macapps.size(source)
    short = _room(source, folder, size, ctx.config.min_free_gb)
    if short:
        return short
    recorded = record.mac.app if record.mac else ""
    if place.packed:
        name = kept.name if kept is not None else macapps.packed_name(shown, title_id)
    else:
        name = macapps.target_name(folder, title_id, shown, recorded if recorded.endswith(".app") else "")
        if macapps.running(folder / name):
            return {"result": "open"}
    staged = folder / f".{name}{STAGED}"
    remove_tree(staged)
    try:
        if place.packed:
            macapps.pack(source, staged, stop=stop)
        else:
            _copy_app(source, staged, stop)
        with batch_lock(ctx.paths):
            if _moved(ctx.store.get(title_id), record, mac=True) or stop.is_set():
                return {"result": "later"}
            if place.packed:
                os.replace(staged, folder / name)
            elif macapps.running(folder / name):
                return {"result": "open"}
            else:
                macapps.deliver(staged, folder, name)
            built = made.mac_build(folder, name, place.packed)
            built.size = _size(folder / name)
            ctx.store.mac_built(title_id, built)
    except Busy:
        return {"result": "later"}
    finally:
        remove_tree(staged)
    return {"result": "taken"}


def _copy_app(source: Path, target: Path, stop) -> None:
    """SOURCE copied whole as TARGET: APFS clones of its files on the same
    Mac volume, which take no room; its links kept as links."""
    if sys.platform == "darwin" and same_volume(source, target.parent):
        done = subprocess.run(["cp", "-c", "-R", "-p", str(source), str(target)], capture_output=True)
        if done.returncode == 0:
            return
        remove_tree(target)

    def copy(src: str, dst: str) -> str:
        if stop is not None and stop.is_set():
            raise InterruptedError("stopped")
        return shutil.copy2(src, dst)

    shutil.copytree(source, target, symlinks=True, copy_function=copy)


def _moved(now: Record, before: Record, mac: bool = False) -> bool:
    """Whether a batch built the game since BEFORE was read: its IPA (or
    its app, MAC) is then newer than the one beside its files, and stays."""
    old, new = (before.mac, now.mac) if mac else (before.build, now.build)
    if new is None:
        return False
    return old is None or new.built_at != old.built_at or new.commit != old.commit
