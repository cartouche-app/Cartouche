#!/usr/bin/env python3
"""Finds the commits of nxnative that crash a game as it starts, on several
players' iPhones and Macs, where an older one ran it, and writes them, with
those the project read in nxnative's history (crashing-known.json), as
crashing.json: what the Crashing versions workflow puts on the branch
nxnative-measurements twice a day (.github/workflows/crashing.yml,
telemetry/README.md#versions-that-crash-a-game, docs/decisions/251.md).

nxnative has no releases: its main takes some sixty commits a day, and one
that builds every game can crash some of them as they start. It happened
twice in December 2026: Kirby and the Forgotten Land from the 7th to the
19th, several Unity games from the 24th to the 27th. Cartouche Builder and
Cartouche Cloud judged a commit by its builds alone. The sessions say the
rest: each names the commit its game was built from, how many frames it drew
and where it crashed.

A game crashes from a commit on when:

- at least three copies crashed as it started, at the same place: with the
  same signal or exit code, in the same function of nxnative's, or at the
  same address of the game's own code, in one version of the game;
- a version of the game that crashes was played well from an older commit:
  one nobody ever played may lack an update, a file or a profile;
- nobody played the game well from a commit between the first that crashes
  it and the last: what some devices, or some players' files, crash at is
  not the commit's.

It is mended from a commit on when at least three copies played it well, in
a version that crashes, from later commits than all of those that crash it.
One not known to be mended leaves the list once nobody met it for QUIET_DAYS:
those who held back from the newer commits try them again, and the first
crash of one of them puts it back. Read day by day over the seven weeks to 27 December 2026, the rule
found the Unity games' on the evening of the 25th, on four copies, and
nothing else. Kirby's crash, too few copies had measured: such a one is for
the project to find, with --copies 1 below, and to write in
crashing-known.json, as is any commit it reads in nxnative's history that
crashes a game or mends it. Those are exact, and win over the sessions'.

The list has spans of commits: for each, its games, the commit since which
they crash, the one that mended them, once known, and meanwhile the last
commit they were played well from, for each engine. As everything the
project publishes (docs/privacy.md), each sums up at least three copies, and
a commit fewer than three copies built or played a game from is not named:
the oldest they share that has it in its history is, in its place. How many
copies a span comes from, and where the game crashed, are not said.

    python3 telemetry/crashing.py --catalog catalog --history FOLDER --out build/crashing
        with the secrets CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID;
        FOLDER is a repository whose branches are nxnative's main and
        nxnative-nobc's no-bc. Without the secrets it writes nothing.
    python3 telemetry/crashing.py --history FOLDER --export telemetry.sqlite --copies 1
        for one of the project's sessions: reads an export (export.py), and
        prints what crashed on that few copies. It writes nothing.

Python's standard library and git only.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import sqlite3
import subprocess
import sys
from collections import defaultdict
from pathlib import Path
from typing import NamedTuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nobc  # noqa: E402
import nxnative  # noqa: E402
from nxnative import SESSIONS, Catalog, once, read  # noqa: E402
from sheets import API, DATABASE, MIN_IPHONES, PAGE, WINDOW_DAYS, Cloudflare, Refused, number  # noqa: E402

KNOWN = Path(__file__).resolve().parent / "crashing-known.json"
# How many copies, on iPhones and Macs together, a crash needs to be listed.
COPIES = MIN_IPHONES
# A crash is one of the game's start up to this many minutes.
START_MINUTES = 5
# A game was played well once it drew this many frames, five minutes at 30 a
# second; or, when Cartouche counts none of its frames (nxnative.py,
# UNCOUNTED_MINUTES), once it ran for this many minutes.
PLAYED_FRAMES = 9000
PLAYED_MINUTES = 15
# How many days after its last crash a span that nothing mended is listed.
QUIET_DAYS = 7

# The branches of the history, and the engine that builds from each, as
# Cartouche Cloud names it. The second branch merges the first.
ENGINES = {"main": "nxnative", "no-bc": "nxnative-nobc"}

# A crash in the game's own code, whose addresses are its version's.
GAMES_CODE = re.compile(r"^(main|sdk|rtld|subsdk[0-9]+)\+")
COMMIT = re.compile(r"^[0-9a-f]{40}$")
TITLE = re.compile(r"^[0-9A-F]{16}$")
SHORT = 12  # as much of a commit as a session or a build says

# The commits of the builds on players' Macs, one day received, as SESSIONS.
BUILDS = (
    "SELECT id, install, day, json_extract(body, '$.fields.nxnative') AS nxnative "
    "FROM reports WHERE kind = 'event' "
    "AND name IN ('builder.built', 'builder.failed', 'builder.macBuilt', 'builder.macFailed') "
    f"AND day = ?1 AND id > ?2 ORDER BY id LIMIT {PAGE}"
)


# MARK: nxnative's history


class History:
    """nxnative's commits and its fork's, in FOLDER, a repository with the
    branches of ENGINES (the fork's may be missing): which comes after which."""

    def __init__(self, folder: Path):
        def git(*arguments: str) -> list[str]:
            done = subprocess.run(["git", "-C", str(folder), *arguments], capture_output=True, text=True)
            if done.returncode:
                raise Refused(f"nxnative's history was not read: {done.stderr.strip()}")
            return done.stdout.splitlines()

        there = set(git("for-each-ref", "--format=%(refname:short)", "refs/heads"))
        self.commits: list[str] = []  # each after those it comes after
        self.place: dict[str, int] = {}
        # Each commit's history, itself included: a bit for each of COMMITS.
        histories: list[int] = []
        branches = [f"refs/heads/{branch}" for branch in ENGINES if branch == "main" or branch in there]
        for line in git("log", "--topo-order", "--reverse", "--format=%H %P", *branches, "--"):
            commit, *parents = line.split()
            history = 1 << len(self.commits)
            for parent in parents:
                history |= histories[self.place[parent]]
            self.place[commit] = len(self.commits)
            self.commits.append(commit)
            histories.append(history)
        self._histories = histories
        self._main = histories[self.place[git("rev-parse", "refs/heads/main^{commit}")[0]]]
        self._short = {commit[:SHORT]: commit for commit in self.commits}

    def find(self, commit: str | None) -> str | None:
        """The full name of a commit as a session or a build says it."""
        return self._short.get((commit or "").lower()[:SHORT])

    def has(self, commit: str, older: str) -> bool:
        """Whether COMMIT is OLDER or comes after it."""
        return bool(self._histories[self.place[commit]] >> self.place[older] & 1)

    def after(self, commit: str, older: str) -> bool:
        return commit != older and self.has(commit, older)

    def branch(self, commit: str) -> str:
        """Whose COMMIT is: the fork's when nxnative's main has it not."""
        return "main" if self._main >> self.place[commit] & 1 else "no-bc"

    def sorted(self, commits) -> list[str]:
        """COMMITS, each after those it comes after."""
        return sorted(commits, key=self.place.__getitem__)


def inside(history: History, commit: str, span: dict) -> bool:
    """Whether a game of SPAN built from COMMIT crashes."""
    return history.has(commit, span["since"]) and not (span["mended"] and history.has(commit, span["mended"]))


# MARK: Sessions


class Play(NamedTuple):
    """What a session says of the commit its game was built from."""

    copy: str
    day: str
    game: str
    version: str  # the game's
    commit: str
    crash: tuple | None  # where it crashed as it started
    well: bool  # it was played well


def crash_of(session: dict) -> tuple | None:
    """Where the game crashed as it started; None when it did not: a crash
    later on may be what the player did there, or the heat."""
    if session.get("ending") != "crash" or session.get("endCause") == "diskFull" or \
            (number(session.get("minutes")) or 0) > START_MINUTES:
        return None
    stop, pc = (session.get("signal"), session.get("exitCode"), session.get("endCause")), session.get("pc") or ""
    if GAMES_CODE.match(pc):
        return *stop, pc, session.get("version")
    # A function of nxnative's: the same one at another address in each of
    # its builds, for each version of the game.
    return *stop, pc.partition("+")[0]


def played_well(session: dict) -> bool:
    frames, minutes = number(session.get("frames")) or 0, number(session.get("minutes")) or 0
    return frames >= PLAYED_FRAMES or (not frames and minutes >= PLAYED_MINUTES)


def plays(sessions: list[dict], catalog: Catalog, history: History) -> dict[str, list[Play]]:
    """The sessions that say something of a commit, by game: not those the
    two pages set apart (nxnative.py, nobc.py)."""
    by: dict[str, list[Play]] = defaultdict(list)
    for session in once(sessions, lambda s: (s["install"], s["session"])):
        game, commit = catalog.game(session.get("game")), history.find(session.get("nxnative"))
        page = nobc if nobc.converts(session) else nxnative
        if game and commit and page.set_apart(session) is None:
            by[game].append(Play(session["install"], session["day"], game, session.get("version") or "", commit,
                                 crash_of(session), played_well(session)))
    return by


def shared(rows: list[dict], history: History, copies: int) -> list[str]:
    """The commits COPIES copies or more built or played a game from, by
    ROWS, sessions and builds, each after those it comes after."""
    by: dict[str, set[str]] = defaultdict(set)
    for row in rows:
        if commit := history.find(row.get("nxnative")):
            by[commit].add(row["install"])
    return history.sorted(commit for commit, installs in by.items() if len(installs) >= copies)


# MARK: The rule


def many(some: list[Play], copies: int) -> bool:
    return len({play.copy for play in some}) >= copies


def found(its: list[Play], named: list[str], history: History, today: dt.date, copies: int) -> list[dict]:
    """The spans of commits that crash a game, by ITS sessions, as the
    module says, in the commits NAMED (shared()): each { since, mended,
    good }, with its sessions that crash (crashes)."""
    by: dict[tuple, list[Play]] = defaultdict(list)
    for play in its:
        if play.crash:
            by[play.crash].append(play)
    spans = []
    for crashes in by.values():
        if many(crashes, copies):
            spans += spans_of(crashes, [play for play in its if play.well], named, history, today, copies)
    return spans


def spans_of(crashes: list[Play], well: list[Play], named: list[str], history: History, today: dt.date,
             copies: int) -> list[dict]:
    """The spans of CRASHES, at one place of a game that was played WELL
    otherwise: one for each commit that crashes it and comes after no other
    that does, on nxnative's main or on its fork."""
    versions = {play.version for play in crashes}
    crashing = {play.commit for play in crashes}
    firsts = [commit for commit in history.sorted(crashing) if not any(history.after(commit, other) for other in crashing)]
    older = [play for play in well if not any(history.has(play.commit, first) for first in firsts)]
    if not any(play.version in versions for play in older):
        return []
    # What it was played well from before it crashed, by engine.
    good = {}
    for branch, engine in ENGINES.items():
        ran = [play for play in older if history.branch(play.commit) == branch]
        last = [commit for commit in named if commit in {play.commit for play in ran}][-1:]
        if last and many(ran, copies):
            good[engine] = last[0]
    spans = []
    for first in firsts:
        branch = history.branch(first)
        # What the fork runs from nxnative's commit, it may have mended itself.
        here = [play for play in well if history.branch(play.commit) == branch and history.has(play.commit, first)]
        later = [play for play in here if all(history.after(play.commit, commit) for commit in crashing
                                              if history.branch(commit) == branch)]
        if len(later) < len(here):
            continue  # someone played it well in between
        ours = [commit for commit in named if history.branch(commit) == branch]
        since = next((commit for commit in ours if history.has(commit, first)), None)
        again, mended = [play for play in later if play.version in versions], None
        if many(again, copies):
            fixed = history.sorted({play.commit for play in again})[0]
            mended = next((commit for commit in ours if history.has(commit, fixed)), None)
        quiet = (today - max(dt.date.fromisoformat(play.day) for play in crashes)).days > QUIET_DAYS
        if since and (mended or not quiet):
            spans.append({"since": since, "mended": mended, "good": good, "crashes": crashes})
    return spans


# MARK: The list


def known(path: Path = KNOWN, history: History | None = None) -> list[dict]:
    """The spans the project read in nxnative's history, as PATH has them;
    Refused when it is not in their form, or not in HISTORY."""
    spans = json.loads(path.read_text(encoding="utf-8"))["spans"]
    for span in spans:
        good = span.get("good", {})
        commits = [span["since"], *filter(None, [span["mended"]]), *good.values()]
        if not span["games"] or not all(TITLE.match(game["titleId"]) and game["name"] for game in span["games"]) \
                or not all(COMMIT.match(commit) for commit in commits) or not set(good) <= set(ENGINES.values()):
            raise Refused(f"{path.name} has a span of another form: {json.dumps(span)}")
        if history is None:
            continue
        if missing := [commit for commit in commits if commit not in history.place]:
            raise Refused(f"{path.name} names {missing[0]}, which nxnative's history does not have")
        if span["mended"] and not history.after(span["mended"], span["since"]):
            raise Refused(f"{path.name}: {span['mended']} does not come after {span['since']}")
        if wrong := [commit for commit in good.values() if inside(history, commit, span)]:
            raise Refused(f"{path.name}: its games crash from {wrong[0]}, which it says they ran from")
    return spans


def listed(catalog: Catalog, history: History, sessions: list[dict], builds: list[dict], today: dt.date,
           copies: int = COPIES, path: Path = KNOWN) -> tuple[list[dict], list[dict]]:
    """The list's spans, those of PATH first; and those the sessions told,
    with their sessions that crash."""
    read_in_history = known(path, history)
    spans = [{"games": span["games"], "since": span["since"], "mended": span["mended"], "good": span.get("good", {})}
             for span in read_in_history]
    told = []
    named = shared(sessions + builds, history, copies)
    for game, its in sorted(plays(sessions, catalog, history).items()):
        # What a span the project knows of does to the game is said already.
        mine = [span for span in read_in_history if game in {catalog.game(one["titleId"]) for one in span["games"]}]
        rest = [play for play in its if not any(inside(history, play.commit, span) for span in mine)]
        titles = [game] + sorted(title for title, main in catalog.main.items() if main == game)
        for one in found(rest, named, history, today, copies):
            span = {"games": [{"titleId": title, "name": catalog.names.get(game, "")} for title in titles],
                    "since": one["since"], "mended": one["mended"], "good": one["good"]}
            told.append({**span, "crashes": one["crashes"]})
            if span not in spans:
                spans.append(span)
    return spans, told


def summary(spans: list[dict], today: dt.date) -> list[str]:
    """The list in the job's summary, which everyone can read: no more than
    crashing.json says."""
    lines = [f"## The commits of nxnative that crash a game, {today}", ""]
    if not spans:
        return lines + ["None is known.", ""]
    lines += ["| Games | Since | Mended by | Played well from |", "| --- | --- | --- | --- |"]
    for span in spans:
        games = ", ".join(f"{game['name']} `{game['titleId']}`".strip() for game in span["games"])
        mended = f"`{span['mended'][:SHORT]}`" if span["mended"] else "not yet"
        good = ", ".join(f"`{commit[:SHORT]}` of {engine}" for engine, commit in span["good"].items()) or "–"
        lines.append(f"| {games} | `{span['since'][:SHORT]}` | {mended} | {good} |")
    return lines + [""]


class Export:
    """An export of the database (export.py), read as D1 is."""

    def __init__(self, path: Path):
        self.sql = sqlite3.connect(f"{path.resolve().as_uri()}?mode=ro", uri=True)
        self.sql.row_factory = sqlite3.Row
        self.sql.execute("CREATE TEMP VIEW reports AS SELECT printf('%012d', n) AS id, * FROM main.reports")

    def query(self, database: str, sql: str, params: list) -> list[dict]:
        return [dict(row) for row in self.sql.execute(sql, params)]


def look(arguments: argparse.Namespace, source: Cloudflare | Export, database: str) -> tuple[list[dict], list[dict]]:
    """listed(), from the last WINDOW_DAYS days of SOURCE and today's
    reports so far."""
    first, today = arguments.today - dt.timedelta(days=WINDOW_DAYS), arguments.today
    return listed(Catalog(arguments.catalog), History(arguments.history), read(source, database, SESSIONS, first, today),
                  read(source, database, BUILDS, first, today), today, arguments.copies)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--catalog", type=Path, default=Path("catalog"))
    parser.add_argument("--history", type=Path, required=True, help="a repository with nxnative's main and its fork's no-bc")
    parser.add_argument("--out", type=Path, default=Path("build/crashing"), help="the folder crashing.json is written to")
    parser.add_argument("--today", type=dt.date.fromisoformat, default=dt.datetime.now(dt.timezone.utc).date())
    parser.add_argument("--export", type=Path, help="an export of the database, to read instead of it and write nothing")
    parser.add_argument("--copies", type=int, default=COPIES, help="with --export: how many copies a crash needs")
    arguments = parser.parse_args(argv)
    account, token = os.environ.get("CLOUDFLARE_ACCOUNT_ID"), os.environ.get("CLOUDFLARE_API_TOKEN")
    written = False
    try:
        if arguments.export:
            _, told = look(arguments, Export(arguments.export), "")
            for span in told:
                crashes = span.pop("crashes")
                days, copies = sorted(play.day for play in crashes), {play.copy for play in crashes}
                print(f"{len(crashes)} crashes on {len(copies)} copies from {days[0]} to {days[-1]}, at {crashes[0].crash}, "
                      f"versions {sorted({play.version for play in crashes})}: {json.dumps(span)}")
            return 0
        if arguments.copies != COPIES:
            parser.error(f"--copies is for an export: what is published sums up at least {COPIES} copies")
        if account and token:
            cloudflare = Cloudflare(account, token, os.environ.get("CLOUDFLARE_API", API))
            spans, _ = look(arguments, cloudflare, cloudflare.database(DATABASE))
            arguments.out.mkdir(parents=True, exist_ok=True)
            (arguments.out / "crashing.json").write_text(
                json.dumps({"schema": 1, "spans": spans}, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
            lines, written = summary(spans, arguments.today), True
        else:
            lines = ["CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID are not set: no session was read, nothing was written."]
    except Refused as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    print("\n".join(lines))
    for name, text in (("GITHUB_STEP_SUMMARY", "\n".join(lines)), ("GITHUB_OUTPUT", f"written={str(written).lower()}")):
        if path := os.environ.get(name):
            with open(path, "a", encoding="utf-8") as file:
                file.write(text + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
