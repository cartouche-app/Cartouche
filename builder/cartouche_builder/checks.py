"""Each NUP of the sources read whole once, in the background, before it is built.

A Switch 2 game's NUP (https://github.com/a55uka/nup) holds each of the
game's files with its size and SHA-256. nxnative checks them as its build
reads them, and stops at the first that does not match: the cause damaged
(causes.py), after seconds when the container is cut short, after tens of
minutes of extraction when a file inside it is damaged. Until then the game
looks due, and the nightly run tries it again with each new commit of
nxnative: one player's Mac failed on the same NUP ten times between 18 and
28 November 2026, a new nxnative each night.

Since its commit b635080f (28 November 2026), nxnative's
scripts/pack_nup.py --verify reads a NUP whole, writes nothing, says each
damaged file and ends with 1 when there is one. The builder runs it on each
NUP of the sources folder that is new or changed (its size, its modification
time, and its change time, which a copy made again in the Finder changes
even when it keeps the other two), one at a time, in a process of its own,
`cartouche-builder check`: each of its own, for a game split over several
(nups.py), whose update may come months after it. The app's look at the
library starts it (api.py) while no batch runs, and it stops as soon as one
starts, which then has the disk to itself. What it found is kept in
checks.json, by the NUP's path:

  sound    every file matches its size and SHA-256
  damaged  some do not, or the container itself is cut short or damaged:
           the game is not built (planner.py, "damaged") until that NUP
           changes, unless the player asks for it
  unknown  the check could not tell (the zstd module missing, a disk that
           went away, a NUP of a newer format): tried again with another
           commit of nxnative, or a day later

Only numbers are kept, never what nxnative said, which names the game's
files: its words go to the check's log (logs/checks/), for the player. A
checkout of nxnative older than b635080f has no --verify: nothing is checked,
and the build says what it finds, as before.
"""

from __future__ import annotations

import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from contextlib import contextmanager
from pathlib import Path

from . import config as configs
from . import library, toolchain
from . import status as statuses
from .i18n import t
from .paths import Paths
from .state import now_iso

SCRIPT = "scripts/pack_nup.py"
VERIFY = "--verify"
# Seconds between two looks, while a NUP is read, at whether a batch began.
POLL = 2.0
# An unknown verdict is tried again after this long, with the same nxnative.
RETRY_SECONDS = 24 * 3600

# What pack_nup.py --verify says (nxnative b635080f): the NUP's files, at
# its start ("Game.nup: 41,234 files, 21.55 GB"); at its end, how many are
# damaged ("[RED] 3 of 41,234 files are damaged"), or that none is ("all
# 41,234 files match their size and SHA-256").
HEAD = re.compile(r": ([\d,]+) files, [\d.]+ GB$", re.MULTILINE)
SUMMARY = re.compile(r"\[RED\] ([\d,]+) of ([\d,]+) files are damaged")
ALL_SOUND = re.compile(r"all ([\d,]+) files match their size and SHA-256")
# What it says of a container it cannot read for what it is itself (its
# Nup class): cut short, its table of contents damaged or out of its bounds.
# Not a NUP of a newer format, nor a missing zstd module: those are unknown.
BROKEN = re.compile(
    r"\(damaged file\)|copied or downloaded partly|malformed table of contents|out of bounds|regions overlap|not a NUP\b|: empty file",
    re.IGNORECASE,
)


def supported(engine: Path) -> bool:
    """Whether nxnative's checkout at ENGINE can check a NUP (b635080f, 28
    November 2026, or after)."""
    try:
        return VERIFY.encode() in (engine / SCRIPT).read_bytes()
    except OSError:
        return False


def ready(paths: Paths, engine: Path) -> bool:
    """Whether NUPs can be checked on this Mac now: nxnative checks them,
    and its Python environment (which has the zstd module) is there."""
    return supported(engine) and toolchain.venv_python(paths).exists()


def stamp(path: Path) -> dict | None:
    """What says a file is the one checked: its size, its modification time
    and its change time. None when it cannot be read."""
    try:
        info = path.stat()
    except OSError:
        return None
    return {"size": info.st_size, "mtime": info.st_mtime_ns, "ctime": info.st_ctime_ns}


def key(path: Path, mark: dict) -> str:
    """A name for one check of one file, which says neither the file's name
    nor its path: the app sends a damaged NUP's once (NupChecks.swift)."""
    text = f"{path}\0{mark['size']}\0{mark['mtime']}\0{mark['ctime']}"
    return hashlib.sha256(text.encode("utf-8", "surrogateescape")).hexdigest()[:16]


class Checks:
    """checks.json: what each NUP was found to be, and the one being read now."""

    def __init__(self, paths: Paths, files: dict[str, dict] | None = None, now: dict | None = None):
        self.paths = paths
        self.files = files or {}
        self.now = now

    @property
    def file(self) -> Path:
        return self.paths.root / "checks.json"

    @classmethod
    def load(cls, paths: Paths) -> "Checks":
        try:
            data = json.loads((paths.root / "checks.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return cls(paths)
        if not isinstance(data, dict) or data.get("version") != 1 or not isinstance(data.get("files"), dict):
            return cls(paths)
        files = {k: v for k, v in data["files"].items() if isinstance(v, dict)}
        now = data.get("now") if isinstance(data.get("now"), dict) else None
        return cls(paths, files, now)

    def verdict(self, path: Path, mark: dict | None) -> dict | None:
        """What PATH was found to be, as it is now (MARK): None when it was
        not checked, or changed since."""
        entry = self.files.get(str(path))
        if mark is None or entry is None:
            return None
        if any(entry.get(name) != mark[name] for name in ("size", "mtime", "ctime")):
            return None
        return entry

    def due(self, path: Path, mark: dict, head: str, now: float | None = None) -> bool:
        """Whether PATH is to be checked: never checked as it is, or found
        unknown with another nxnative, or more than a day ago."""
        entry = self.verdict(path, mark)
        if entry is None:
            return True
        if entry.get("result") != "unknown":
            return False
        now = time.time() if now is None else now
        return entry.get("commit") != head[:12] or now - float(entry.get("time") or 0) > RETRY_SECONDS

    def reading(self, path: Path) -> bool:
        """Whether PATH is the NUP a check reads now."""
        return bool(self.now and self.now.get("path") == str(path) and statuses.alive(self.now.get("pid")))

    def keep(self, path: Path, mark: dict, found: dict) -> None:
        self.files[str(path)] = {**mark, **found}

    def forget_others(self, kept: set[str]) -> None:
        """Forgets the NUPs no longer in the sources folder."""
        self.files = {k: v for k, v in self.files.items() if k in kept}

    def save(self) -> None:
        configs.write_json(self.file, {"version": 1, "files": self.files, "now": self.now}, mode=0o644)


# ---- One check -------------------------------------------------------------------


def judge(code: int, said: str) -> dict:
    """What nxnative's check said (SAID) and its exit code (CODE) mean:
    {"result", "files", "damaged"}."""

    def number(pattern: re.Pattern, group: int = 1) -> int:
        found = pattern.search(said)
        return int(found.group(group).replace(",", "")) if found else 0

    files = number(ALL_SOUND) or number(SUMMARY, 2) or number(HEAD)
    if code == 0:
        return {"result": "sound", "files": files, "damaged": 0}
    if code == 1 and SUMMARY.search(said):
        return {"result": "damaged", "files": files, "damaged": number(SUMMARY)}
    if code == 1 and BROKEN.search(said):
        # The container itself: none of its files can be read as it says.
        return {"result": "damaged", "files": files, "damaged": 0}
    return {"result": "unknown", "files": files, "damaged": 0}


def check(python: Path, engine: Path, nup: Path, log: Path, env: dict[str, str] | None = None, stop=None) -> dict | None:
    """Runs nxnative's check of NUP to its end, what it says written to
    LOG: {"result", "files", "damaged", "seconds"}. None when STOP() said a
    batch began before its end: it is stopped, and nothing is known."""
    log.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    with open(log, "w", encoding="utf-8", errors="replace") as out:
        try:
            process = subprocess.Popen(
                [str(python), "-u", str(engine / SCRIPT), str(nup), VERIFY],
                cwd=engine, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT, start_new_session=True,
            )
        except OSError as error:
            out.write(f"{error}\n")
            return {"result": "unknown", "files": 0, "damaged": 0, "seconds": 0}
        while True:
            try:
                code = process.wait(timeout=POLL)
                break
            except subprocess.TimeoutExpired:
                if stop is not None and stop():
                    _end(process)
                    return None
    try:
        said = log.read_text(encoding="utf-8", errors="replace")
    except OSError:
        said = ""
    return {**judge(code, said), "seconds": round(time.monotonic() - started)}


def _end(process: subprocess.Popen) -> None:
    process.terminate()
    try:
        process.wait(timeout=10)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()


# ---- What the library and the plan read -----------------------------------------

# Of a game's NUPs, the one the app shows the check of is the first in this
# order: what keeps the game from being built, then what is not known (UNREAD:
# never checked, where NUPs cannot be now).
UNREAD = "unread"
FIRST = ("damaged", "checking", "waiting", UNREAD, "unknown", "sound")


def damaged(paths: Paths, games) -> dict[str, dict]:
    """Of GAMES, those with a NUP found damaged as it is now, by title ID:
    the plan builds them no longer (planner.py). Of a game split over several
    (nups.py), "nup" names it."""
    checks = Checks.load(paths)
    found = {}
    for game in games:
        for nup in _nups(game):
            entry = checks.verdict(nup, stamp(nup))
            if entry and entry.get("result") == "damaged":
                found[game.title_id] = {**entry, "nup": nup.name} if len(game.inputs) > 1 else entry
                break
    return found


def states(paths: Paths, engine: Path, games, head: str) -> dict[str, dict]:
    """What the app shows of each game's NUP's check, by title ID: its state
    (waiting, checking, sound, damaged, unknown), how many files it holds and
    how many are damaged, when it was checked, its log and its key. None for
    a game of another kind; while NUPs cannot be checked here (ready), none
    waits, and those checked keep their verdict, as the plan does (damaged).
    Of a game split over several NUPs, the state of the first in the order
    of FIRST, and its path ("nup"); once all are sound, the files of all.
    "left": how many of its NUPs are still to be read."""
    can = ready(paths, engine)
    checks = Checks.load(paths)
    shown = {}
    for game in games:
        found = []
        for nup in _nups(game):
            mark = stamp(nup)
            if mark is None:
                continue
            entry = checks.verdict(nup, mark)
            if checks.reading(nup):
                state = "checking"
            elif can and (entry is None or checks.due(nup, mark, head)):
                state = "waiting"
            else:
                state = entry.get("result", "unknown") if entry else UNREAD
                state = state if state in FIRST else "unknown"
            found.append((state, nup, mark, entry or {}))
        state, nup, mark, entry = min(found, key=lambda one: FIRST.index(one[0]), default=(UNREAD, None, "", {}))
        if state == UNREAD:
            continue
        files = int(entry.get("files") or 0)
        if state == "sound":
            # All of them are: the files of each, and the last one checked.
            files = sum(int(one[3].get("files") or 0) for one in found)
            _, nup, mark, entry = max(found, key=lambda one: one[3].get("at", ""))
        shown[game.title_id] = {
            "state": state,
            "files": files,
            "damaged": int(entry.get("damaged") or 0),
            "at": entry.get("at", ""),
            "commit": entry.get("commit", ""),
            "log": _log(paths, game.title_id, nup) if entry else "",
            "key": key(nup, mark),
            "nup": str(nup) if len(game.inputs) > 1 else "",
            "left": sum(one[0] in ("waiting", "checking") for one in found),
        }
    return shown


def _nups(game) -> list[Path]:
    """The NUPs of GAME, the one it is built from first; none of a game of
    another kind."""
    return game.inputs if game.kind == "nup" else []


def log_of(paths: Paths, title_id: str, nup: Path | None = None) -> Path:
    """Where what nxnative says of NUP, of the game TITLE_ID, is kept: in a
    log of its own, which does not say the file's name. Without NUP, in the
    game's: as its one NUP's was named until January 2027, and as Cartouche
    Cloud, which builds a game from one NUP, still asks for it."""
    own = f"-{hashlib.sha256(os.fsencode(nup)).hexdigest()[:8]}" if nup else ""
    return paths.logs / "checks" / f"{title_id}{own}.log"


def logs_of(paths: Paths, title_id: str) -> list[Path]:
    """The logs of the game's NUPs: each NUP's, and the game's (log_of)."""
    return sorted((paths.logs / "checks").glob(f"{title_id}*.log"))


def _log(paths: Paths, title_id: str, nup: Path) -> str:
    """The log of NUP's check; "" when it is no longer there."""
    return next((str(log) for log in (log_of(paths, title_id, nup), log_of(paths, title_id)) if log.is_file()), "")


# ---- The process that checks them --------------------------------------------------


@contextmanager
def _lock(paths: Paths):
    """The check's lock: True while this process holds it, False when another does."""
    paths.locks.mkdir(parents=True, exist_ok=True)
    fd = os.open(paths.locks / "check.lock", os.O_RDWR | os.O_CREAT, 0o600)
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
    """Whether a check runs now."""
    with _lock(paths) as held:
        return not held


def batch_running(paths: Paths) -> bool:
    return bool((statuses.read(paths) or {}).get("running"))


def start(paths: Paths) -> bool:
    """Starts `cartouche-builder check` in a process of its own, which goes
    on after the caller ends: whether it was started. Never two at once, and
    never while a batch runs."""
    if running(paths) or batch_running(paths):
        return False
    package = Path(__file__).resolve().parents[1]
    env = dict(os.environ)
    env["PYTHONPATH"] = os.pathsep.join(p for p in (str(package), env.get("PYTHONPATH", "")) if p)
    paths.logs.mkdir(parents=True, exist_ok=True)
    try:
        with open(paths.logs / "checks.log", "a", encoding="utf-8") as log:
            subprocess.Popen(
                [sys.executable, "-m", "cartouche_builder", "check"],
                cwd=package, env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True,
            )
    except OSError:
        return False
    return True


def run(ctx, log=None) -> int:
    """Checks each NUP of the sources folder that is due, smallest first,
    one at a time, until a batch begins: `cartouche-builder check`."""
    log = log or (lambda message: None)
    paths = ctx.paths
    with _lock(paths) as held:
        if not held:
            log(t("nupcheck.running"))
            return 0
        engine = ctx.engine.root
        head = ctx.engine.head() or ""
        sources = ctx.config.path("sources")
        if not head or not ready(paths, engine) or sources is None or not os.path.isdir(sources):
            log(t("nupcheck.unavailable"))
            return 0
        found = library.discover(sources, {}, keys=ctx.config.path("keys"), cache=paths.identified, join_nups=ctx.engine.joins_nups)
        nups = sorted(((game, nup) for game in found.games for nup in _nups(game)), key=lambda one: library.size_of(one[1]))
        checks = Checks.load(paths)
        checks.forget_others({str(nup) for _, nup in nups})
        python = toolchain.venv_python(paths)
        env = toolchain.environment(paths)
        for game, nup in nups:
            if batch_running(paths):
                log(t("nupcheck.batch"))
                break
            before = stamp(nup)
            if before is None or not checks.due(nup, before, head):
                continue
            name = game.display_name + (f" ({nup.name})" if len(game.inputs) > 1 else "")
            log(t("nupcheck.reading", name=name))
            checks.now = {"path": str(nup), "pid": os.getpid(), "since": now_iso()}
            checks.save()
            found_now = check(python, engine, nup, log_of(paths, game.title_id, nup), env=env, stop=lambda: batch_running(paths))
            checks.now = None
            # A file that changed while it was read is read again next time.
            if found_now is not None and stamp(nup) == before:
                checks.keep(nup, before, {**found_now, "commit": head[:12], "at": now_iso(), "time": time.time()})
                said = found_now["result"] + ("_container" if found_now["result"] == "damaged" and not found_now["damaged"] else "")
                log(t(f"nupcheck.{said}", name=name, count=found_now["damaged"], files=found_now["files"]))
            checks.save()
        checks.save()
    return 0
