"""A batch: nxnative moved forward, the plan made, the games due built one
after the other (or a few at once) and their IPAs put in the games folder.

One batch runs at a time on the Mac, whether the window or the nightly run
started it (locks/batch.lock). A game asked for while it runs waits its turn
in the queue (queue.py): the batch takes it when it can start another game
and builds it after its own, and ends once the queue is empty. nxnative's
checkout moves only between batches, so every game of a batch is built from
the same commit, but for three cases: a game whose iOS app does not build at
the branch's newest commit, which makes the batch go to the last commit that
built on this Mac once no other game builds; a game whose shaders the newest
commit splits otherwise than its profile says, built alone from the commit
before nxnative's splitter changed; and a game that the newest commit
crashes as it starts, built alone from the last it is known to run from. The
batch goes back to the newest after either of these (fallback.py,
crashing.py, batch_trials.py).

The lock is also held a moment by what moves nxnative's checkout or the
workspace outside a batch: the app's look at nxnative (api library
--update, at each start of the app and every six hours), a clean, the
setup. A batch asked for meanwhile waits for it to end (LOCK_WAIT), where
it used to say that a batch was running.
"""

from __future__ import annotations

import fcntl
import json
import math
import os
import shutil
import sys
import threading
import time
import zipfile
from collections import deque
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from dataclasses import dataclass, field, replace
from functools import cached_property, partial
from pathlib import Path
from typing import Callable

from . import build as builds
from . import config as configs
from . import ipa as ipas
from . import causes, checks, crashing, disks, failure, fallback, freespace, glcapture, identify, library, macapps, news, notify, pipelines, report, retitle, schedule, shares, build_for, toolchain, unity
from . import shelf as shelves
from . import storage, titles
from . import queue as queues
from . import status as statuses
from .batch_room import Room
from .batch_trials import Trials, _Trial
from .engine import Engine, EngineError
from .i18n import set_language, t
from .paths import Paths
from .planner import Entry, Plan, fingerprint, keys_print, plan
from .state import TAKEN_OVER, Attempt, Build, MacBuild, MacCopy, Store, attempt_now, now_iso
from .status import Status
from .workspace import NOTES, Workspace, drop_extracted, same_volume

# A game's icon, as nxnative's "game" event names it: kept if not larger.
ICON_LIMIT = 4 << 20
ICON_SUFFIXES = (".jpg", ".jpeg", ".png", ".bmp")

# How long a batch waits for the lock while something else than a batch
# holds it (the app's look at nxnative, a clean, the setup), in seconds:
# less than the app waits for a batch it started to say that it runs
# (AppModel.readStatus, ten minutes).
LOCK_WAIT = 480.0
LOCK_POLL = 0.5
# How long a batch goes without asking macOS again for the shares of folders
# that are gone, in seconds.
SHARES_ASKED_AGAIN = 300.0


class Busy(Exception):
    pass


class Cancelled(Exception):
    """Stopped while it waited for the lock: nothing was done."""


class Blocked(Exception):
    """What keeps a batch from starting, or from going on, in the player's
    words."""


class Held:
    """The batch lock, held: a batch lets it go at its very end (run_due)."""

    def __init__(self, fd: int):
        self.fd = fd
        self.released = False

    def release(self) -> None:
        if not self.released:
            self.released = True
            fcntl.flock(self.fd, fcntl.LOCK_UN)


@contextmanager
def batch_lock(paths: Paths, wait: float = 0.0, stop: threading.Event | None = None, on_wait=None):
    """The batch lock, which writes its holder's process in the file. Held by
    a batch, Busy at once; held by something else, Busy too, unless WAIT
    gives the seconds to wait for it to end, ON_WAIT() being called once as
    the wait begins. STOP set meanwhile ends the wait: Cancelled."""
    paths.locks.mkdir(parents=True, exist_ok=True)
    fd = os.open(paths.locks / "batch.lock", os.O_RDWR | os.O_CREAT, 0o600)
    try:
        deadline = time.monotonic() + wait
        waiting = False
        while True:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError as error:
                if batch_holds(paths):
                    raise Busy(t("batch.busy")) from error
                if time.monotonic() >= deadline:
                    raise Busy(t("batch.held")) from error
                if stop is not None and stop.is_set():
                    raise Cancelled() from error
                if not waiting:
                    waiting = True
                    if on_wait is not None:
                        on_wait()
                if stop is not None:
                    stop.wait(LOCK_POLL)
                else:
                    time.sleep(LOCK_POLL)
        os.ftruncate(fd, 0)
        os.write(fd, f"{os.getpid()}\n".encode())
        yield Held(fd)
    finally:
        os.close(fd)


def holder(paths: Paths) -> int:
    """The process that wrote itself in the lock's file last: the one that
    holds it, while it is held."""
    try:
        text = (paths.locks / "batch.lock").read_text(encoding="utf-8").strip()
    except (OSError, ValueError):
        return 0
    return int(text) if text.isdigit() else 0


def batch_holds(paths: Paths) -> bool:
    """Whether the lock is a batch's: status.json says one runs, and its
    process is the lock's (not one long gone, whose number came back)."""
    status = statuses.read(paths)
    if not status or not status.get("running"):
        return False
    held_by = holder(paths)
    return not held_by or held_by == status.get("pid")


@dataclass
class Context:
    paths: Paths
    config: configs.Config
    engine: Engine
    store: Store
    # The nxnative the games are built from now: nxnative's, or the no-bc
    # fork for an iPhone whose GPU reads no BC (build_for.py).
    source: build_for.Source | None = None

    @property
    def source_key(self) -> str:
        return self.source.key if self.source else build_for.key(self.config.engine_url, self.config.engine_branch)

    @property
    def crashing(self) -> crashing.Crashing:
        """The commits that crash a game as it starts, as the project's list
        kept here says now (crashing.py)."""
        kind = self.source.kind if self.source else "custom" if build_for.custom(self.config) else "nxnative"
        return crashing.Crashing(self.engine, crashing.load(self.paths), kind)

    @cached_property
    def shelf(self) -> shelves.Shelf | None:
        """Where the build folders are kept between two builds, when the
        folder chosen for them is on a NAS (shelf.py): never built in."""
        return shelves.of(self.config, self.paths)

    @property
    def workspace(self) -> Workspace:
        """Where the games are built: on this Mac when the build folders'
        is on a NAS."""
        return Workspace(shelves.build_root(self.config, self.paths, self.shelf))


def context(paths: Paths | None = None) -> Context:
    paths = paths or Paths.default()
    paths.root.mkdir(parents=True, exist_ok=True)
    config = configs.load(paths)
    set_language(config.language or None)
    store = Store(paths)
    # Once: the first builders took over NxNative Batch Builder's records at
    # their first start, and left this mark. Those builds are forgotten, as
    # its settings were (config.migrate), and a nightly run left from them
    # stops until the player turns it on again.
    marker = paths.state / TAKEN_OVER
    if marker.exists():
        store.forget_taken_over()
        if not config.schedule and schedule.installed():
            schedule.uninstall()
        marker.unlink(missing_ok=True)
    source = build_for.current(config, paths)
    engine = Engine(paths.engine, source.url, source.branch)
    return Context(paths, config, engine, store, source)


def known_names(ctx: Context) -> dict[str, str]:
    """The games' names as the builder last saw them: the app's library
    (library.json), else the name of each game's last build."""
    names = {tid: r.build.name for tid, r in ctx.store.all().items() if r.build and r.build.name}
    try:
        cached = json.loads(ctx.paths.library.read_text(encoding="utf-8"))
        names.update({g["title_id"]: g["name"] for g in cached.get("games", []) if isinstance(g, dict) and g.get("title_id") and g.get("name")})
    except (OSError, ValueError, AttributeError, TypeError):
        pass
    return names


def survey(ctx: Context, update: bool = True, force: set[str] | None = None, log=None, only: set[str] | None = None, trust: bool = False, stay=None) -> Plan:
    """Moves nxnative forward (UPDATE), or leaves it where it is when it is out of reach (STAY,
    update_engine), finds the games and plans them (ONLY those, when it names some); TRUST, while
    a batch runs: a dump whose folders did not change, as its last walk found it (library.DumpWalks)."""
    log = log or (lambda message: None)
    folders = _folders(ctx.config)
    shares.reconnect(folders, ctx.config.shares, log=lambda address: log(t("batch.mounting", share=address)))
    known = shares.remember(folders, ctx.config.shares)
    if known != ctx.config.shares:
        ctx.config.shares = known
        configs.save(ctx.paths, ctx.config)
    _look_allowed(ctx)
    if update or not ctx.engine.present:
        log(t("batch.updating_engine") if ctx.engine.present else t("batch.cloning_engine"))
        before, after = update_engine(ctx, log, stay)
        if before and before != after:
            log(t("batch.engine_moved", old=before[:12], new=after[:12]))
    head = ctx.engine.head()
    if not head:
        raise Blocked(t("batch.no_engine"))
    profiles = ctx.engine.profiles()
    try:
        found = library.discover(ctx.config.path("sources"), {tid: p.name for tid, p in profiles.items()}, keys=ctx.config.path("keys"), cache=ctx.paths.identified, walks=library.DumpWalks(ctx.paths.dumps, trust=trust),
                                 join_nups=ctx.engine.joins_nups)
        if not trust:
            retitle.follow(ctx, found.games)
        news.at("toolchain.identity")
        identity = toolchain.identity(toolchain.environment(ctx.paths)) if sys.platform == "darwin" else ""
        games = [g for g in found.games if g.title_id in only] if only else found.games
        result = plan(games, ctx.engine, head, profiles, ctx.store, ctx.config, ctx.config.path("games"), identity, force, mac=macapps.place(ctx.config),
                      held=fallback.splits(ctx.paths), source=ctx.source_key, damaged=checks.damaged(ctx.paths, games), crashing=ctx.crashing)
    except OSError:
        _look_allowed(ctx)
        raise
    # A disk that stopped answering meanwhile showed its folders empty: a game
    # would be missing from them, and built again for nothing.
    _look_allowed(ctx)
    result.issues = found.issues
    return result


def _folders(config: configs.Config) -> list[Path]:
    """The player's folders, whose shares macOS mounts again when missing."""
    return [p for p in (config.path("sources"), config.path("games"), config.path("workspace")) if p]


def _look_allowed(ctx: Context) -> None:
    """Blocked, in the player's words, while the folders do not let the
    builder look at the games."""
    problems = ctx.config.problems(ctx.paths)
    if problems:
        raise Blocked("\n".join(problems))


def update_engine(ctx: Context, log=None, stay=None) -> tuple[str | None, str | None]:
    """Moves nxnative's checkout to its branch's newest commit, or keeps it
    on the last commit that built on this Mac while the newest is marked
    broken (fallback.py): (before, after). The list of the commits that crash
    a game is read with it (crashing.py).

    With STAY, a batch's: nxnative out of reach (no network, or a repository
    that does not answer or is gone) stops nothing while this Mac has a
    commit of the branch it follows: the checkout stays there, and
    STAY(error) hears why."""
    crashing.refresh(ctx.paths)
    try:
        before, after = ctx.engine.update(hold=lambda newest: fallback.held(ctx.engine, ctx.paths, newest))
    except EngineError as error:
        if stay is None or not error.out_of_reach or not ctx.engine.on_its_branch:
            raise
        stay(error)
        return ctx.engine.head(), ctx.engine.head()
    latest = ctx.engine.latest()
    if log and latest and after and latest != after and latest in fallback.broken(ctx.paths):
        log(t("fallback.held", new=latest[:12], old=after[:12]))
    return before, after


@dataclass
class Summary:
    head: str
    built: list = field(default_factory=list)  # (entry, build)
    failed: list = field(default_factory=list)  # (entry, error, log path)
    mac_built: list = field(default_factory=list)  # (entry, MacBuild): the games' Mac apps
    mac_failed: list = field(default_factory=list)  # (entry, error, log path)
    stopped: bool = False
    duration: float = 0.0
    report: Path | None = None


class Runner(Trials, Room):
    """Builds ENTRIES of PLAN, then the games asked for while it runs (the
    queue, queue.py, unless QUEUE is False). ON_EVENT(kind, title_id, value)
    follows it: "start" (entry), "progress" (build.Progress), "message"
    (text), "unpack" and "deliver" (fraction), "built" (Build), "failed"
    (error), "attempt" (the state.Attempt recorded for a game that was not
    built), "queued" (an entry asked for, built after the others), "removed"
    (an entry taken out of the batch before its turn), "log" (text); and for
    a game's Mac app (macapps.py), after its IPA or alone, "mac_start"
    (entry), then its "progress" and "message", and "mac_built" (MacBuild),
    or "mac_cause", "mac_failed" (error) and "mac_attempt" (Attempt). A
    game built alone from an older commit of nxnative's is one of its trials
    (Trials, batch_trials.py), and the room its builds take is made as they
    go (Room, batch_room.py)."""

    def __init__(self, ctx: Context, plan: Plan, entries: list[Entry], python: Path | None = None, on_event=None, stop: threading.Event | None = None, check_tools: bool = True, queue: bool = True):
        self.ctx = ctx
        self.plan = plan
        self.entries = list(entries)
        self.python = python
        self.on_event = on_event or (lambda kind, title_id, value: None)
        self.stop = stop or threading.Event()
        self.check_tools = check_tools
        self.queue = queue
        self.summary = Summary(plan.head)
        # nxnative's commit the games build from: the plan's, unless a game's
        # app build fails at the branch's newest and the batch goes to the
        # last commit that built (fallback.py). FALLBACK is {"from": the
        # newest, "to": the commit the batch is on} while it is on an older
        # one because the newest does not build.
        self.commit = plan.head
        self.latest = ctx.engine.latest() or plan.head
        self.fallback: dict | None = None
        if self.latest != self.commit and self.latest in fallback.broken(ctx.paths):
            self.fallback = {"from": self.latest, "to": self.commit}
        self._trial: _Trial | None = None
        # A game's split trial, while it waits for the others or builds.
        self._split: _Trial | None = None
        # The game built from an older commit, which the batch's crashes.
        self._older: _Trial | None = None
        self._lock = threading.Lock()
        # The games waiting their turn, and those building: under _turns.
        self._pending: deque[Entry] = deque(self.entries)
        self._building: set[str] = set()
        # The prod.keys each game was tried with (planner.keys_print).
        self._keys: dict[str, str] = {}
        # The title ID nxnative gave the game of a NUP it built, when it is
        # not the batch's: that of the program it holds (_heard).
        self._given: dict[str, str] = {}
        # The fingerprint of the one .nup file a game was built from, when
        # nxnative took no other of its own (_nups).
        self._one_nup: dict[str, str] = {}
        self._turns = threading.Condition()
        self._ready = False
        self._started = False
        # When macOS was last asked for the shares of folders gone (_gone).
        self._asked = -math.inf
        # The queue's games asked for of this batch: its process's (queue.add).
        self._batch = os.getpid()

    def log(self, message: str, title_id: str = "") -> None:
        self.on_event("log", title_id, message)

    def run(self, close=None) -> Summary:
        """Builds the games, the queue's too, until none is left. CLOSE(summary)
        ends the batch under the queue's lock, once the queue is found empty
        there: a game asked for after that finds no batch running, and one
        asked for before is built (queue.add)."""
        started = time.monotonic()
        paths = self.ctx.paths
        self.on_event("engine", "", self._engine())
        while True:
            try:
                self._build_all()
            except Blocked as blocked:
                # A folder went away between two games (_one): those built
                # before it are in the batch's report all the same.
                self._finish(started, str(blocked))
                raise
            with queues.locked(paths):
                asked = queues.take(paths, self._batch) if self.queue and not self.stop.is_set() else []
                if not asked:
                    # A Stop leaves nothing waiting, nor anything to take out.
                    if self.queue:
                        queues.clear(paths)
                    self._finish(started)
                    if close is not None:
                        close(self.summary)
                    break
            self._add(asked)
        self._announce()
        return self.summary

    def _finish(self, started: float, blocked: str = "") -> None:
        """The batch's figures and its report. BLOCKED: what kept it from
        going on, in the player's words."""
        self.summary.stopped = self.stop.is_set()
        self.summary.duration = time.monotonic() - started
        self.summary.head = self.commit
        if self._given:
            # Theirs from the next look on, what was kept of them with it
            # (retitle.py): this batch records them by the IDs it began with.
            identify.Reader(cache=self.ctx.paths.identified).remember(self._given.values())
        if not self._started:
            return
        waiting = sum(1 for e in self.plan.entries if e.reasons and e.reasons[0] in ("failed_here",))
        try:
            self.summary.report = report.write(
                self.ctx.paths.reports, self.commit, self.summary.built, self.summary.failed, self.summary.stopped, self.plan.notes, waiting, self.summary.duration,
                mac_built=self.summary.mac_built, mac_failed=self.summary.mac_failed, blocked=blocked,
            )
        except OSError as error:
            # Every game was built, or was not: a report less, on a full disk.
            if not disks.is_full(error):
                raise
            self.log(disks.describe(error, self.ctx.paths.root))

    def _announce(self) -> None:
        if not self._started:
            return
        ctx = self.ctx
        report.prune(ctx.paths.logs, 90)
        report.prune(ctx.paths.reports, 365)
        if ctx.config.notifications:
            notify.notify(self.headline(), t("notify.subtitle", commit=self.commit[:12]))

    def _prepare(self) -> None:
        """This Mac's tools and nxnative's Python, once, before the first game."""
        if self._ready:
            return
        ctx = self.ctx
        if self.check_tools and sys.platform == "darwin":
            missing = toolchain.blocking(toolchain.doctor(ctx.paths, ctx.engine.root))
            # An Xcode older than nxnative's is there, but not the one it
            # builds with: its own words say so.
            outdated = [c for c in missing if c.key == "xcode" and c.found]
            if outdated:
                raise Blocked(outdated[0].fix)
            if missing:
                raise Blocked(t("batch.tools_missing", tools=", ".join(t(f"check.{c.key}") for c in missing)))
        if self.python is None:
            self.python = toolchain.ensure_python(ctx.paths, ctx.engine.requirements, log=self.log)
        toolchain.write_dotnet_lock(ctx.paths)
        self._ready = True

    def _build_all(self) -> None:
        """Builds the games waiting, JOBS at a time, and those the queue gives
        while they build, until none is left."""
        if not self._pending:
            return
        self._prepare()
        jobs = max(1, self.ctx.config.jobs)
        if jobs == 1:
            self._work()
        else:
            with ThreadPoolExecutor(max_workers=jobs) as pool:
                for future in [pool.submit(self._work) for _ in range(jobs)]:
                    future.result()

    def _work(self) -> None:
        while (entry := self._next()) is not None:
            try:
                self._one(entry)
            finally:
                with self._turns:
                    self._older_over(entry)
                    self._building.discard(entry.title_id)
                    self._turns.notify_all()

    def _next(self) -> Entry | None:
        """The next game to build, once the queue's news are in: None when none
        waits and none builds."""
        with self._turns:
            while not self.stop.is_set():
                if self._alone() is not None:
                    # A game builds again from an older commit, alone: the
                    # others wait to know which commit they build from.
                    self._turns.wait(timeout=1.0)
                    continue
                self._sync()
                entry = self._turn()
                if entry is not None:
                    self._building.add(entry.title_id)
                    return entry
                if not self._building:
                    return None
                # Another game builds: its end, or a game asked for, gives this
                # one something to do.
                self._turns.wait(timeout=1.0)
            return None

    def _sync(self) -> None:
        """The games taken out of the batch leave the games waiting; those
        asked for are planned and wait after them."""
        if not self.queue:
            return
        paths = self.ctx.paths
        out = queues.stopping(paths)
        if out:
            for entry in [e for e in self._pending if e.title_id in out]:
                self._pending.remove(entry)
                self.log(t("batch.taken_out", name=entry.game.display_name), entry.title_id)
                self.on_event("removed", entry.title_id, entry)
            # A game building stops by itself (_Stop) and forgets it at its end.
            queues.forget(paths, out - self._building)
        with queues.locked(paths):
            asked = queues.take(paths, self._batch)
        if asked:
            self._add(asked)

    def _add(self, asked: list[queues.Asked]) -> None:
        """Plans the games ASKED for at the batch's nxnative commit, a dump whose folders did not change as
        it was last walked (library.DumpWalks), and puts those to build after the games waiting, once each."""
        with self._turns:
            have = {e.title_id for e in self._pending} | self._building
        wanted = [a for a in asked if a.title_id not in have]
        if not wanted:
            return
        try:
            # A context of its own: the games building keep theirs.
            found = survey(context(self.ctx.paths), update=False, force={a.title_id for a in wanted if a.force},
                           only={a.title_id for a in wanted}, log=self.log, trust=True)
        except (Blocked, EngineError, OSError, ValueError, RuntimeError) as error:
            self.log(t("batch.queue_failed", error=error))
            return
        entries = {e.title_id: e for e in found.entries}
        for item in wanted:
            entry = entries.get(item.title_id)
            if entry is None:
                self.log(t("batch.queued_missing", title_id=item.title_id))
            elif not entry.build:
                self.log(t("batch.queued_not_due", name=entry.game.display_name, why=entry.detail), entry.title_id)
            else:
                with self._turns:
                    if entry.title_id in have:
                        continue
                    have.add(entry.title_id)
                    self.entries.append(entry)
                    self._pending.append(entry)
                    self._turns.notify_all()
                self.log(t("batch.queued", name=entry.game.display_name), entry.title_id)
                self.on_event("queued", entry.title_id, entry)
        for note in found.notes:
            if note not in self.plan.notes:
                self.plan.notes.append(note)

    def headline(self) -> str:
        # A game's Mac app counts once with its IPA, unless it was built alone.
        alone = sum(1 for entry, _ in self.summary.mac_built if entry.mac_only)
        built, failed = len(self.summary.built) + alone, len(self.summary.failed) + len(self.summary.mac_failed)
        if self.summary.stopped:
            return t("notify.stopped", count=built)
        if failed:
            return t("notify.some_failed", count=built, failed=failed)
        return t("notify.built", count=built)

    # ---- One game ---------------------------------------------------------

    def _one(self, entry: Entry) -> None:
        if self.stop.is_set():
            return
        ctx, game = self.ctx, entry.game
        title_id = game.title_id
        stop = _Stop(self.stop, ctx.paths if self.queue else None, title_id)
        if stop.is_set():
            # Taken out of the batch as its turn came.
            queues.forget(ctx.paths, {title_id})
            self.log(t("batch.taken_out", name=game.display_name), title_id)
            self.on_event("removed", title_id, entry)
            return
        if gone := self._gone():
            # A drive unplugged or a NAS away since the batch began: none of
            # its games can be built and kept, for hours maybe. It ends here,
            # once, and the next one takes them.
            raise Blocked(gone)
        self._started = True
        workspace = ctx.workspace
        workspace.root.mkdir(parents=True, exist_ok=True)
        log_path = ctx.paths.logs / title_id / time.strftime("%Y-%m-%d_%H-%M-%S.log")
        note = partial(_note, log_path)
        identity = toolchain.identity(toolchain.environment(ctx.paths)) if sys.platform == "darwin" else ""
        print_ = fingerprint(game)
        self._keys[title_id] = keys_print(ctx.config, game)
        began = time.monotonic()
        self.on_event("start", title_id, entry)
        # The commit it builds from, and is recorded at if it fails.
        commit = entry.older or self.commit
        self.on_event("commit", title_id, {"commit": commit[:12], "fallback": True, "crashing": True} if entry.older
                      else {"commit": commit[:12], "fallback": self.fallback is not None})
        # Its trial of the commit before nxnative's splitter changed, while it
        # builds from there, its Mac app too (fallback.py).
        split: _Trial | None = None
        dump: Path | None = None
        work: Path | None = None
        result: builds.Result | None = None
        writing = workspace.root  # where it writes now, for a full disk's words
        try:
            self._spared(entry)
            unpacked = game.size / 2**30 if game.kind == "zip" else 0
            needed = ctx.config.min_free_gb + unpacked
            room = self._make_room(workspace, needed, title_id)
            if room < needed:
                raise _Skipped(disks.no_room(workspace.root, room, needed, unpacked, ctx.config.min_free_gb), "no_room",
                               {"free_gb": math.floor(room), "needed_gb": math.ceil(needed)})
            keys = ctx.config.path("keys") if game.needs_keys else None
            if game.needs_keys and (keys is None or not keys.is_file()):
                raise _Skipped(t("batch.needs_keys"), "keys")
            if game.kind == "zip":
                dump = writing = workspace.dump_folder(title_id)
                workspace.use(dump)
                self.on_event("message", title_id, t("batch.unpacking"))
                try:
                    library.unpack_zip(game, dump, progress=lambda done, total: self.on_event("unpack", title_id, done / total), stop=stop)
                except (zipfile.BadZipFile, ValueError) as error:
                    raise _Failed(f"{type(error).__name__}: {error}", "zip") from error
                if library.dump_title_id(dump) != title_id:
                    raise _Failed(t("batch.zip_other_game"), "zip")
                source = dump
            elif game.kind == "nup" and len(game.inputs) == 1:
                source = game.inputs[0]
            elif game.shared:
                # Beside another game's files, or in several folders: nxnative
                # takes a folder of one game, so it gets one of links to them.
                source = workspace.link_sources(title_id, game.inputs, game.label if game.kind == "nup" else "")
            else:
                source = game.folder
            work = writing = workspace.build_folder(title_id)
            # A NUP's DLC images, from the aoc folder beside it, for
            # nxnative's --aoc-dir: their links, outside the build folder.
            aoc = workspace.link_aoc(title_id, game.aoc) if game.kind == "nup" and game.aoc else None
            if ctx.shelf is not None:
                self._fetch(ctx.shelf, work, workspace.used(work), title_id, stop)
            workspace.use(work)
            self._go_older(entry)
            if not entry.mac_only:
                out = workspace.root / NOTES / "out" / f"{title_id}.ipa"
                out.parent.mkdir(parents=True, exist_ok=True)
                games_folder = ctx.config.path("games")
                # A kept IPA stays where nxnative writes the new one: its packer
                # reuses the entries that did not change (out.ipa.idx), and always
                # writes a new file, renamed over the old one once whole. On the
                # games folder's disk it costs nothing (the delivered IPA is an
                # APFS clone of it); on a NAS it would take the game's size on
                # the Mac, so it is kept there only when the settings ask.
                keep_ipa = ctx.config.keep_ipa or (games_folder is not None and same_volume(out.parent, games_folder))
                if not keep_ipa:
                    out.unlink(missing_ok=True)
                    out.with_name(out.name + ".idx").unlink(missing_ok=True)
                before = _identity(out)
                # The GPUs of its pipeline archive, and what nxnative said of it.
                archive = [pipelines.Choice(), pipelines.Watch()]
                follow = self._following(workspace, work, title_id)

                def heard(message: str) -> None:
                    archive[1].read(message)
                    self.on_event("message", title_id, message)

                def build_ipa() -> builds.Result:
                    # Without the extracted files the build folder keeps what is
                    # costly to make again (the shader caches), not a copy of the
                    # game. Asked of the checkout as it is now: the commit it
                    # builds from may have moved (fallback.py).
                    # A game also built for this Mac keeps them: its app, built
                    # next, is made of them (macapps.py).
                    keep_extracted = (ctx.config.keep_extracted or entry.mac) if ctx.engine.supports("--keep-extracted") else None
                    archive[:] = [self._gpus(ctx, title_id, identity, log_path), pipelines.Watch()]
                    args = builds.command(self.python, ctx.engine.build_script, self._nups(game, source), work, out, keys, ctx.config.game_language, keep_extracted,
                                          aoc=self._aoc(title_id, aoc), gpus=archive[0].option)

                    def once(on_message, options: list[str], switches: dict[str, str]) -> builds.Result:
                        return builds.run(
                            [*args, *options],
                            ctx.engine.root,
                            {**toolchain.environment(ctx.paths), **switches},
                            log_path,
                            on_progress=follow,
                            on_message=on_message,
                            stop=stop,
                            on_game=lambda event: self._heard(game, event),
                        )

                    # Again for an OpenGL game without a profile, when nxnative
                    # left out the shaders it makes as it starts, or when the
                    # game called a function nxnative does not have; each time
                    # without the sleeps nxnative adds to a Unity game's loads.
                    return glcapture.build(unity.awake(once, title_id, work, ctx.engine.root, note), work, ctx.engine.root, keep_extracted, heard, note)

                nxnative = partial(self._with_room, build_ipa, entry, workspace, work, stop, note)
                result = nxnative()
                if not result.ok and result.cause == "app_build" and not stop.is_set():
                    trial = self._fall_back(title_id, stop)
                    if trial is not None:
                        commit = self.commit
                        self.on_event("commit", title_id, {"commit": commit[:12], "fallback": True})
                        again = None
                        try:
                            again = nxnative()
                        finally:
                            self._end_trial(trial, again is not None and again.ok, game.display_name, stop.is_set())
                        result = again
                        if not result.ok and not stop.is_set():
                            # The newest commit is not the cause: the failure is
                            # recorded at it, which the next batch builds from.
                            commit = trial.broken
                if not result.ok and result.cause == "tables" and not stop.is_set():
                    # Its shaders split otherwise than its profile says: from
                    # the commit before nxnative's splitter changed, alone.
                    result, commit, split = self._split_walk(entry, commit, nxnative, result, print_, identity, stop)
                refused = archive[1].refused(archive[0]) if result.ok and not stop.is_set() else []
                if refused:
                    # metal-tt does not know a paired iPhone's GPU, and the
                    # app has no archive at all: built again without it, as
                    # the next builds are until Apple's tools change.
                    pipelines.refuse(ctx.paths, identity, refused)
                    result = nxnative()
                if not result.ok:
                    if result.stopped:
                        raise _Stopped(result.error)
                    said = causes.told(result)
                    words = causes.words(result.cause, said, work)
                    if result.cause in ("no_space", "metal"):
                        # Not the game's failure, but the Mac's (a full disk, an
                        # Xcode nxnative's shaders were not tested with): tried
                        # again next time.
                        raise _Skipped(words or result.error, result.cause)
                    raise _Failed(words or result.error, result.cause)
                # What is delivered is this build's IPA, never one an earlier build left.
                after = _identity(out)
                info = ipas.read_info(out) if after is not None and after != before else None
                if info is None:
                    raise _Failed(t("batch.no_ipa", path=out), "no_ipa")
                name = entry.ipa_name or ipas.file_name(result.game.get("name") or game.display_name, title_id)
                self.on_event("message", title_id, t("batch.delivering", name=name))
                writing = games_folder
                self._deliver(partial(ipas.deliver, out, games_folder, name, stop=stop, progress=lambda done, total: self.on_event("deliver", title_id, done / total)),
                              games_folder, stop, log_path)
                build = Build(
                    commit=info.commit or commit[:12],
                    built_at=now_iso(),
                    ipa=name,
                    size=(games_folder / name).stat().st_size,
                    chain=info.chain or "",
                    fingerprint=self._one_nup.get(title_id, print_),
                    toolchain=identity,
                    version=info.version or str(result.game.get("version") or ""),
                    name=str(result.game.get("name") or info.name or ""),
                    duration=result.duration,
                    dirty=info.dirty,
                    engine=ctx.source_key,
                    gpus=[] if archive[1].archive_failed else list(archive[0].gpus),
                )
                ctx.store.built(title_id, build)
                if split is not None:
                    self._split_built(split, game.display_name, print_)
                if not keep_ipa:
                    for leftover in (out, out.with_name(out.name + ".idx")):
                        leftover.unlink(missing_ok=True)
                with self._lock:
                    self.summary.built.append((entry, build))
                self.on_event("built", title_id, build)
            if entry.mac:
                # Its Mac app, from the same files and commit as its IPA: a
                # failure of its own, which leaves the IPA as it is.
                self._mac_app(entry, source, work, keys, log_path, stop, print_, identity, aoc)
        except BaseException as error:
            # What kept the game from building: its IPA's, or its Mac app's
            # when the batch builds it alone (its sources unpacked, no room).
            if not self._failure(entry, error, stop, result, began, commit, print_, identity, log_path, writing, mac=entry.mac_only):
                raise
        finally:
            if split is not None and split.state != "ended":
                # Built from the older commit, its Mac app too: the others build
                # from the commit they started from.
                self._split_over(split, game.display_name, built=True, stopped=stop.is_set())
            if stop.taken_out:
                queues.forget(ctx.paths, {title_id})
            if dump is not None:
                workspace.forget(dump)
            if work is not None and entry.mac and not ctx.config.keep_extracted and ctx.engine.supports("--keep-extracted"):
                # Kept for its Mac app, which is made of them: gone after it,
                # as the settings ask (on the app's disk, its files keep the
                # blocks they share with them).
                drop_extracted(work)
            if work is not None and ctx.shelf is not None and not stop.is_set():
                # Back to the NAS, which keeps it until the game's next build:
                # stopped, it waits on this Mac for that build, never holding
                # the Stop up.
                self._keep(ctx.shelf, workspace, work, title_id, stop)
            limit = ctx.config.workspace_limit_gb
            if limit:
                with self._lock:
                    workspace.trim(limit * 2**30, keep=self._batch_folders(workspace), log=lambda folder, size: self.log(t("batch.trimmed", folder=folder.name, gb=f"{size / 2**30:.1f}")))

    def _fetch(self, shelf: shelves.Shelf, work: Path, used: float | None, title_id: str, stop) -> None:
        """Brings the game's build folder back from the NAS that keeps it,
        when it keeps a newer one than this Mac's: without it, the game
        builds all the same, from nothing."""
        if not os.path.isdir(shelf.folder(work.name)):
            return
        self.on_event("message", title_id, t("shelf.fetching"))
        try:
            if shelf.fetch(work, used, stopped=stop.is_set):
                self.log(t("shelf.fetched"), title_id)
        except shelves.Stopped:
            pass
        except OSError as error:
            self.log(t("shelf.fetch_failed", error=f"{type(error).__name__}: {error}"), title_id)

    def _keep(self, shelf: shelves.Shelf, workspace: Workspace, work: Path, title_id: str, stop) -> None:
        """Sends the game's build folder to the NAS, which keeps it until its
        next build, then frees this Mac of it, unless the settings keep the
        extracted files. A NAS that does not take it, or a Stop as it goes,
        leaves it on this Mac, where the next build finds it."""
        if not work.is_dir():
            return
        self.on_event("message", title_id, t("shelf.keeping"))
        try:
            size = shelf.keep(work, storage.parts(work), stopped=stop.is_set)
        except shelves.Stopped:
            return
        except OSError as error:
            self.log(t("shelf.keep_failed", error=f"{type(error).__name__}: {error}"), title_id)
            return
        self.log(t("shelf.kept", gb=f"{size / 2**30:.1f}"), title_id)
        if self.ctx.config.keep_extracted:
            # This Mac's, with its extracted files, is the newest: the next
            # build takes it, not the NAS's, which has none.
            workspace.use(work)
        else:
            with self._lock:
                workspace.forget(work)

    # ---- The disks a game is built from and kept on --------------------------

    def _gone(self) -> str:
        """The folders a build needs that are not there now, in the player's
        words, once macOS was asked for their shares again: "" when they all
        are (config.gone)."""
        config = self.ctx.config
        if not config.gone():
            return ""
        with self._lock:
            # Not at each step of a batch that ends: macOS takes up to a
            # minute to say no, for each folder.
            if time.monotonic() - self._asked > SHARES_ASKED_AGAIN:
                shares.reconnect(_folders(config), config.shares, log=lambda address: self.log(t("batch.mounting", share=address)))
                self._asked = time.monotonic()
        return "\n".join(config.gone())

    def _deliver(self, copy: Callable, folder: Path, stop: "_Stop", log_path: Path):
        """What COPY answers, which copies the game just built to FOLDER:
        tried once more when that failed and FOLDER is there again, once
        macOS was asked for its share. A NAS that stops answering for a moment
        would otherwise cost the whole build, an hour or more."""
        try:
            return copy()
        except OSError as error:
            if isinstance(error, InterruptedError) or stop.is_set() or disks.is_full(error):
                raise
            self._gone()
            if not os.path.isdir(folder):
                raise
            _note(log_path, f"copied to the games folder once more, after {type(error).__name__}: {error}")
            return copy()

    def _failure(self, entry: Entry, error: BaseException, stop: "_Stop", result: builds.Result | None, began: float, commit: str,
                 print_: str, identity: str, log_path: Path, writing: Path | None, mac: bool = False) -> bool:
        """ERROR kept the game's IPA from building, or its Mac app (MAC):
        recorded as failed, skipped (not the game's failure: no room, no
        keys, a full disk or one that is gone, the Mac's Xcode, tried again
        next time) or stopped. False for an error that is no build's, which
        goes on up."""
        if isinstance(error, _Stopped):
            how, message, cause, details = "stopped", str(error), "stopped", {}
        elif isinstance(error, _Skipped):
            how, message, cause, details = "skipped", str(error), error.cause, error.details
        elif isinstance(error, (_Failed, OSError, ValueError, RuntimeError, InterruptedError)):
            if isinstance(error, _Failed):
                message, cause, details = str(error), error.cause, {}
            else:
                message, cause, details = f"{type(error).__name__}: {error}", "builder", failure.describe(error)
            how = "failed"
            if stop.is_set():
                how, cause = "stopped", "stopped"
            elif isinstance(error, OSError) and disks.is_full(error):
                how, message, cause = "skipped", disks.describe(error, writing), "no_space"
            elif (words := self._gone() or disks.lost(error, writing)) or disks.is_failing(error):
                # A folder gone while the game built, or a disk that stopped
                # reading or writing (a NAS out of reach, a drive unplugged):
                # not the game's failure, nor the builder's own code's.
                how, message, cause = "skipped", words or message, "disk"
                if words and result is not None and isinstance(error, OSError):
                    # What macOS said, beside what nxnative did.
                    _note(log_path, f"{type(error).__name__}: {error}")
        else:
            return False
        # "failed" first: the attempt then says how it was recorded, and a
        # game stopped or skipped shows so, not as failed (status.py).
        self._ended(entry, how, message, cause, details, result, began, commit, print_, identity, log_path, mac=mac)
        return True

    def _ended(self, entry: Entry, how: str, message: str, cause: str, details: dict, result: builds.Result | None,
               began: float, commit: str, print_: str, identity: str, log_path: Path, mac: bool = False) -> None:
        """A game not built (HOW: "failed", "skipped" or "stopped"), or its
        Mac app (MAC): why, as a name, how long it took and nxnative's exit
        code for the app; the attempt recorded at COMMIT, with its log when
        nxnative ran (or a failure of the builder's own came after the
        checks)."""
        title_id = entry.title_id
        if how != "stopped":
            with self._lock:
                (self.summary.mac_failed if mac else self.summary.failed).append((entry, message, log_path))
        log = str(log_path) if how != "skipped" or result is not None else ""
        why: dict = {"cause": cause, "seconds": round(time.monotonic() - began, 1)}
        if result is not None and result.started:
            why["exit"] = result.code
            if cause == "crashed" and (exception := causes.exception_in(result.stderr)):
                why["exception"] = exception
        why.update(details)
        self.on_event("mac_cause" if mac else "cause", title_id, why)
        self.on_event("mac_failed" if mac else "failed", title_id, message)
        self._record(title_id, attempt_now(commit[:12], how, message, print_, identity, log, cause, self._keys.get(title_id, "")), mac=mac)

    def _heard(self, game: library.Game, event: dict) -> None:
        """nxnative's "game" event: the icon it found, and the title ID it
        gives the game, which a NUP's name and table may not say."""
        keep_icon(self.ctx.paths, game.title_id, event.get("icon"))
        given = str(event.get("title_id") or "").upper()
        if game.kind != "nup" or given == game.title_id or not titles.is_title_id(given):
            return
        if titles.application_id(given) == titles.application_id(game.title_id):
            self._given[game.title_id] = given

    # ---- The game's Mac app (macapps.py) -----------------------------------

    def _nups(self, game: library.Game, source: Path) -> Path:
        """SOURCE, what nxnative is given of GAME, when it takes a game split
        over several .nup files (Engine.joins_nups), with a word of it either
        way; else the one the game is built from, alone, and the game is built
        again once nxnative takes them all. Asked of the checkout as it is
        now, as the commit it builds from may have moved (fallback.py)."""
        if game.kind != "nup" or len(game.inputs) == 1:
            return source
        if not self.ctx.engine.joins_nups:
            self.on_event("message", game.title_id, t("batch.nups_unsupported", name=game.inputs[0].name))
            self._one_nup[game.title_id] = fingerprint(replace(game, inputs=game.inputs[:1], aoc=[]))
            return game.inputs[0]
        self.on_event("message", game.title_id, t("batch.nups", count=len(game.inputs)))
        self._one_nup.pop(game.title_id, None)
        return source

    def _aoc(self, title_id: str, aoc: Path | None) -> Path | None:
        """AOC, the folder of a NUP's DLC images, when this checkout of
        nxnative takes it (--aoc-dir, from 21 November 2026), with a word
        of it either way; asked of the checkout as it is now, as the commit
        it builds from may have moved (fallback.py)."""
        if aoc is None:
            return None
        if not self.ctx.engine.supports("--aoc-dir"):
            self.on_event("message", title_id, t("batch.aoc_unsupported"))
            return None
        self.on_event("message", title_id, t("batch.aoc", count=sum(1 for _ in aoc.iterdir())))
        return aoc

    def _mac_app(self, entry: Entry, source: Path, work: Path, keys: Path | None, log_path: Path, stop: "_Stop", print_: str, identity: str,
                 aoc: Path | None = None) -> None:
        """Builds the game's app for this Mac (nxnative's --platform mac-app),
        from the same files and the same nxnative commit as its IPA, and keeps
        it in the games folder, beside the IPA: as it is, or in one file on a
        NAS, where this Mac's copy of it is made again too (macapps.Place).
        Its failure is its own, recorded as the Mac app's: the IPA stays as
        it was delivered."""
        ctx, title_id = self.ctx, entry.title_id
        began = time.monotonic()
        commit = self.commit
        result: builds.Result | None = None
        split: _Trial | None = None
        place = macapps.place(ctx.config)
        folder = place.library
        writing: Path | None = work
        self.on_event("mac_start", title_id, entry)
        out = ctx.workspace.root / NOTES / "out" / f"{title_id}.app"
        note = partial(_note, log_path)
        # The app under the game's name, to be kept in one file.
        app: Path | None = None
        try:
            if not place.packed and same_volume(freespace.existing(folder), ctx.workspace.root):
                # On the build folders' disk the app's game files are clones
                # of the extracted ones, whose room it keeps when they go: the
                # disk keeps the room the settings say all the same.
                needed = ctx.config.min_free_gb
                room = self._make_room(ctx.workspace, needed, title_id)
                if room < needed:
                    raise _Skipped(t("mac.no_room", free=math.floor(room), needed=math.ceil(needed)), "no_room",
                                   {"free_gb": math.floor(room), "needed_gb": math.ceil(needed)})
            out.parent.mkdir(parents=True, exist_ok=True)
            # The app's files are clones of the extracted ones: nxnative keeps
            # them whatever it is asked.
            keep_extracted = True if ctx.engine.supports("--keep-extracted") else None
            args = builds.command(self.python, ctx.engine.build_script, self._nups(entry.game, source), work, out, keys, ctx.config.game_language, keep_extracted, platform="mac-app",
                                  aoc=self._aoc(title_id, aoc))

            def once(on_message, options: list[str], switches: dict[str, str]) -> builds.Result:
                return builds.run(
                    [*args, *options],
                    ctx.engine.root,
                    {**toolchain.environment(ctx.paths), **switches},
                    log_path,
                    on_progress=lambda progress: self.on_event("progress", title_id, progress),
                    on_message=on_message,
                    stop=stop,
                    on_game=lambda event: self._heard(entry.game, event),
                )

            def build_app() -> builds.Result:
                # After its IPA, whose build captured its shaders if it had to,
                # or could not: a second build is for a Mac app built alone.
                return glcapture.build(unity.awake(once, title_id, work, ctx.engine.root, note), work, ctx.engine.root, keep_extracted,
                                       lambda message: self.on_event("message", title_id, message), note, again=entry.mac_only)

            nxnative = partial(self._with_room, build_app, entry, ctx.workspace, work, stop, note)
            result = nxnative()
            if not result.ok and result.cause == "tables" and entry.mac_only and not stop.is_set():
                # For this Mac alone, its shaders split otherwise than its
                # profile says: from the commit before nxnative's splitter
                # changed, as an IPA would (an IPA's split is its Mac app's).
                result, commit, split = self._split_walk(entry, commit, nxnative, result, print_, identity, stop, mac=True)
            if not result.ok:
                if result.stopped:
                    raise _Stopped(result.error)
                said = causes.told(result)
                words = causes.words(result.cause, said, work)
                if result.cause in ("no_space", "metal"):
                    # Not the game's failure, but the Mac's (a full disk, an
                    # Xcode nxnative's shaders were not tested with): tried
                    # again next time.
                    raise _Skipped(words or result.error, result.cause)
                raise _Failed(words or result.error, result.cause)
            info = macapps.read_info(out)
            # The app's own title ID, which its place in the folder goes by.
            own = self._given.get(title_id, title_id)
            if info is None or info.title_id != own:
                raise _Failed(t("mac.no_app", path=out), "no_app")
            display = str(result.game.get("name") or info.name or entry.game.display_name)
            built_at, built_commit = now_iso(), info.commit or commit[:12]
            copied: MacCopy | None = None
            if place.packed:
                # In one file beside the IPA, the name it had kept; then this
                # Mac's copy, when it has one, made of this build too.
                recorded = entry.mac_name if entry.mac_name.endswith(macapps.PACKED_SUFFIX) and own in entry.mac_name.upper() else ""
                name = recorded or macapps.packed_name(display, own)
                self.on_event("message", title_id, t("mac.packing", name=name, folder=folder))
                self.on_event("progress", title_id, builds.Progress(stage="mac_deliver"))
                writing = folder
                app = macapps.named(out, display)
                size = self._deliver(partial(macapps.pack, app, folder / name, stop=stop), folder, stop, log_path)
                copied = self._mac_copy(entry, place, app, built_at, built_commit, stop)
            else:
                name = macapps.target_name(folder, own, display, entry.mac_name)
                target = folder / name
                if macapps.running(target):
                    # Its files stay as they are while it runs: the next batch
                    # makes the app again.
                    raise _Skipped(t("mac.running", name=name), "running")
                self.on_event("message", title_id, t("mac.delivering", name=name, folder=folder))
                self.on_event("progress", title_id, builds.Progress(stage="mac_deliver"))
                writing = folder
                macapps.deliver(out, folder, name, stop=stop)
                size = macapps.size(target)
            build = MacBuild(
                commit=built_commit,
                built_at=built_at,
                app=name,
                folder=str(folder),
                size=size,
                packed=place.packed,
                chain=info.chain or "",
                fingerprint=self._one_nup.get(title_id, print_),
                toolchain=identity,
                version=info.version or str(result.game.get("version") or ""),
                name=str(result.game.get("name") or info.name or ""),
                duration=result.duration,
                dirty=info.dirty,
                engine=ctx.source_key,
            )
            ctx.store.mac_built(title_id, build)
            if split is not None:
                self._split_built(split, entry.game.display_name, print_)
            if copied is not None:
                ctx.store.mac_copied(title_id, copied)
            with self._lock:
                self.summary.mac_built.append((entry, build))
            self.on_event("mac_built", title_id, build)
        except BaseException as error:
            if not self._failure(entry, error, stop, result, began, commit, print_, identity, log_path, writing, mac=True):
                raise
        finally:
            if split is not None and split.state != "ended":
                self._split_over(split, entry.game.display_name, built=True, stopped=stop.is_set())
            left = macapps.forget_built(out, app)
            if left is not None:
                note(f"what is left of its Mac app stays until its next build: {left}")

    def _mac_copy(self, entry: Entry, place: macapps.Place, app: Path, built_at: str, commit: str, stop: "_Stop") -> MacCopy | None:
        """This Mac's copy of the game's app, made of APP, the build just kept
        in one file, when the Mac has one (the player played the game here):
        nothing is installed that was not. None when there is none, or while
        the game runs from it: it is made again the next time the game is
        played (api mac-install)."""
        ctx, title_id = self.ctx, entry.title_id
        record = entry.record
        recorded = record.mac_copy.app if record and record.mac_copy else ""
        copy = place.copy(title_id, recorded)
        if copy is None or macapps.running(copy):
            return None
        self.on_event("message", title_id, t("mac.delivering", name=copy.name, folder=place.installs))
        target = macapps.deliver(app, place.installs, copy.name, stop=stop)
        # Out of Time Machine, as the copy the player installed was.
        macapps.leave_out_of_backups(target)
        return MacCopy(app=target.name, folder=str(place.installs), built_at=built_at, installed_at=now_iso(), size=macapps.size(target), commit=commit)

    # ---- The GPUs of a game's pipeline archive (pipelines.py) --------------

    def _gpus(self, ctx: Context, title_id: str, identity: str, log_path: Path) -> pipelines.Choice:
        """The GPUs of TITLE_ID's pipeline archive, as the checkout asks for
        one now: its profile's, and those of the paired iPhones, when its
        script takes --gpu (pipelines.py). Said in the game's log when an
        iPhone adds one, or would, never by the iPhone's name."""
        default = pipelines.profile_default(ctx.engine.root, title_id)
        if default and ctx.engine.supports("--gpu"):
            sdk = toolchain.ios_sdk(toolchain.environment(ctx.paths))
            choice = pipelines.choose(default, build_for.paired(ctx.paths), sdk, pipelines.refused(ctx.paths, identity))
        else:
            choice = pipelines.Choice(gpus=default)
        self.on_event("gpus", title_id, {"gpus": choice.gpus, "added": len(choice.added)})
        if choice.added or choice.left_out:
            why = {"ios": "on another major version of iOS than the archive's", "refused": "metal-tt of this Xcode does not know it",
                   "most": f"{pipelines.MOST} GPUs already"}
            line = f"pipeline archive for {', '.join(choice.gpus)}: {', '.join(choice.added) or 'no GPU'} for the paired iPhones"
            line += "".join(f"; {name} left out, {why[reason]}" for name, reason in choice.left_out)
            _note(log_path, line)
        return choice

    def _record(self, title_id: str, attempt: Attempt, mac: bool = False) -> None:
        try:
            if mac:
                self.ctx.store.mac_failed(title_id, attempt)
            else:
                self.ctx.store.failed(title_id, attempt)
        except OSError as error:
            # A disk too full for a few lines ends no batch: the next one
            # plans the game again, as it does one that a full disk stopped.
            if not disks.is_full(error):
                raise
            self.log(disks.describe(error, self.ctx.paths.root), title_id)
        self.on_event("mac_attempt" if mac else "attempt", title_id, attempt)


def _note(log_path: Path, line: str) -> None:
    """LINE, the builder's own, in the game's log among nxnative's."""
    try:
        log_path.parent.mkdir(parents=True, exist_ok=True)
        with open(log_path, "a", encoding="utf-8") as log:
            log.write(f"# {line}\n")
    except OSError:
        pass


class _Stop:
    """One game's Stop: the batch's, or the game taken out of the batch
    (queue.remove), which it sees within half a second; the batch then goes
    on with the next game."""

    def __init__(self, batch: threading.Event, paths: Paths | None, title_id: str):
        self.batch = batch
        self.paths = paths
        self.title_id = title_id
        self.taken_out = False
        self._checked = 0.0

    def is_set(self) -> bool:
        if self.batch.is_set():
            return True
        if not self.taken_out and self.paths is not None:
            now = time.monotonic()
            if now - self._checked >= 0.5 or not self._checked:
                self._checked = now
                self.taken_out = self.title_id in queues.stopping(self.paths)
        return self.taken_out

    def wait(self, timeout: float | None = None) -> bool:
        deadline = None if timeout is None else time.monotonic() + timeout
        while not self.is_set():
            left = 0.5 if deadline is None else deadline - time.monotonic()
            if left <= 0:
                return False
            self.batch.wait(min(left, 0.5))
        return True


def keep_icon(paths: Paths, title_id: str, icon) -> Path | None:
    """Copies the game's icon nxnative found (its "game" event's "icon") to
    the builder's icons, for the app: the build folder may not keep it."""
    if not isinstance(icon, str) or not icon:
        return None
    source = Path(icon)
    suffix = source.suffix.lower()
    try:
        if suffix not in ICON_SUFFIXES or not source.is_file() or source.stat().st_size > ICON_LIMIT:
            return None
        paths.icons.mkdir(parents=True, exist_ok=True)
        for old in paths.icons.glob(f"{title_id}.*"):
            old.unlink(missing_ok=True)
        target = paths.icons / f"{title_id}{'.jpg' if suffix == '.jpeg' else suffix}"
        shutil.copyfile(source, target)
        return target
    except OSError:
        return None


def _identity(path: Path) -> tuple[int, int, int] | None:
    """PATH's file as (inode, modification time, size), None when there is
    none: a file written again, or renamed over it, is another one."""
    try:
        info = path.stat()
    except OSError:
        return None
    return info.st_ino, info.st_mtime_ns, info.st_size


class _Failed(Exception):
    def __init__(self, message: str, cause: str = "nxnative"):
        super().__init__(message)
        self.cause = cause


class _Stopped(Exception):
    pass


class _Skipped(Exception):
    def __init__(self, message: str, cause: str, details: dict | None = None):
        super().__init__(message)
        self.cause = cause
        # What the app's measurements may send of it: numbers, no words.
        self.details = details or {}


def unbuilt(paths: Paths) -> set[str]:
    """The title IDs of the games no Mac built, from the app's copy of the
    weekly list (Unbuilt.swift, telemetry/nxnative.py): those at least three
    Macs tried in the last four weeks, none of them built. Empty while the
    app has not fetched it."""
    try:
        games = json.loads(paths.unbuilt.read_text(encoding="utf-8")).get("games", [])
        return {g["titleId"].upper() for g in games if isinstance(g, dict) and isinstance(g.get("titleId"), str) and len(g["titleId"]) == 16}
    except (OSError, ValueError, AttributeError, TypeError):
        return set()


def left_aside(entries: list[Entry], paths: Paths) -> list[Entry]:
    """Of ENTRIES, the games a nightly run leaves aside: never built on this
    Mac, and on the list of the games no Mac built. On 14 November 2026,
    Pokopia had failed eight times on four Macs, after up to eight hours, a
    night each time nxnative moved. The player still builds one when asking
    for it, after the app's question."""
    aside = unbuilt(paths)
    return [e for e in entries if e.title_id in aside and "new" in e.reasons and "forced" not in e.reasons]


def run_due(ctx: Context, update: bool = True, force: set[str] | None = None, only: set[str] | None = None, python: Path | None = None, on_event=None, stop=None, check_tools: bool = True, log=None, scheduled: bool = False, wait: float = 0.0) -> tuple[Plan, Summary]:
    """Plans and builds what is due (or ONLY those games), then the games
    asked for while it runs (queue.py), under the batch lock, and keeps
    status.json of it for the app. The batch ends under the queue's lock
    (Runner.run): status.json says so, then the batch lock goes. A lock held
    by something else than a batch is waited for WAIT seconds (batch_lock)."""
    on_wait = (lambda: log(t("batch.waiting"))) if log else None
    with batch_lock(ctx.paths, wait=wait, stop=stop, on_wait=on_wait) as held:
        before = statuses.read(ctx.paths) or {}
        runner: Runner | None = None
        status = Status(ctx.paths, scheduled=scheduled)
        # The games asked for are in the batch from its start, waiting their
        # turn while nxnative moves and the plan is made, as the app shows
        # them: not as games left out of it.
        if only:
            status.asked(sorted(only), known_names(ctx))
        status.write(force=True)

        def say(message: str) -> None:
            status.say(message)
            if log:
                log(message)

        def follow(kind: str, title_id: str, value) -> None:
            status.event(kind, title_id, value)
            if on_event:
                on_event(kind, title_id, value)

        def close(summary: Summary) -> None:
            status.finished(summary)
            held.release()

        def stay(error: EngineError) -> None:
            # The batch's log says why nxnative did not come, and so do the
            # app's measurements.
            say(t("engine.meanwhile", why=error.words))
            status.stayed(failure.describe(error))

        try:
            queues.begin(ctx.paths, os.getpid())
            say(t("batch.preparing"))
            result = survey(ctx, update=update, force=force, log=say, stay=stay)
            # Those that crash as they start first: they are of no use as they are.
            entries = sorted((e for e in result.entries if e.build and (not only or e.title_id in only)), key=lambda e: not {"crashing", "mac_crashing"} & {*e.reasons})
            if scheduled:
                aside = left_aside(entries, ctx.paths)
                for entry in aside:
                    say(t("batch.unbuilt", name=entry.game.display_name))
                entries = [e for e in entries if e.title_id not in {a.title_id for a in aside}]
            status.planned(result.head, entries)
            runner = Runner(ctx, result, entries, python=python, on_event=follow, stop=stop, check_tools=check_tools)
            summary = runner.run(close=close)
        except BaseException as error:
            if not held.released:
                gone = "\n".join(ctx.config.gone()) if isinstance(error, OSError) else ""
                words = gone or disks.describe(error, ctx.paths.root) or type(error).__name__
                # Nothing waits for a batch that is gone.
                with queues.locked(ctx.paths):
                    queues.clear(ctx.paths)
                    status.failed(words, failure.describe(error))
                    held.release()
                built = runner is not None and bool(runner.summary.built or runner.summary.mac_built)
                again = before.get("state") == "failed" and before.get("error") == words
                if ctx.config.notifications and isinstance(error, Exception) and (built or not again):
                    # As at the end of a batch that ran (Runner._announce):
                    # the player may be away, and count on it. A NAS away for
                    # two weeks is told once, not every night.
                    notify.notify(words, runner.headline() if built else "")
            raise
        return result, summary

