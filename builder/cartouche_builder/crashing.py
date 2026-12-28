"""The commits of nxnative that crash a game as it starts, by the project's
list: a game built from one is built again, and none is built from one while
an older commit runs it.

nxnative has no releases, and a commit that builds every game can crash some
of them as they start: Kirby and the Forgotten Land from the 7th to the 19th
of December 2026, several Unity games from the 24th to the 27th. No build
says so, and one Mac cannot know. The players' sessions do: the project
reads them twice a day and lists, for each span of commits that crashes
games, those games, the commit since which they crash, the one that mended
them once it is known, and the last they were played well from
(telemetry/crashing.py, decision 251), as crashing.json on the branch
nxnative-measurements (LIST). A game built from a commit crashes when that
commit has the span's first in its history and not the one that mended it.

The list is read each time nxnative is moved (batch.update_engine), so that
a commit is judged by the list of that hour, in a nightly run too, the app
closed. It is kept in the builder's folder, for when it cannot be read: a
week at most (STALE_DAYS), since nxnative has moved on by then, and a game
held back from a crash mended long ago would stay so.

What the plan makes of it (planner.py), whatever the settings make of
nxnative's shared changes:

- a game built from a commit that crashes it is due at once: from the newest
  commit when that one runs it, else from the last commit it is known to run
  from; when none is known, it is planned as any other, since a fix may be
  among the newest commits before the list knows of it;
- a game built from a commit that runs it, which the newest crashes, stays
  as it is. What only a build gives, its new files, its IPA gone, a build the
  player asks for, comes from the last commit it is known to run from, or
  from its own build's, whichever is newer;
- a game never built comes from the last commit it is known to run from, or
  from the newest when none is known.

A game built from an older commit than the batch's is built alone, as the
trials of batch_trials.py are. None of this for another repository or branch
the player chose under Advanced (build_for.py): its commits are theirs to
judge.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import time
from dataclasses import dataclass, field

from . import titles
from .config import write_json
from .engine import Engine
from .paths import Paths

LIST = "https://raw.githubusercontent.com/cartouche-app/Cartouche/refs/heads/nxnative-measurements/crashing.json"
# Another address for the list, or none when it is empty: the tests'.
ADDRESS = "CARTOUCHE_BUILDER_CRASHING"
SCHEMA = 1
STALE_DAYS = 7
# The list's engines, by the kind of nxnative the games are built from
# (build_for.Source.kind).
ENGINES = {"nxnative": "nxnative", "no-bc": "nxnative-nobc"}
COMMIT = re.compile(r"[0-9a-f]{40}")


@dataclass(frozen=True)
class Span:
    """The commits from SINCE on crash a game, until MENDED (None while no
    one knows of it); GOOD: the last it was played well from, by engine."""

    since: str
    mended: str | None = None
    good: dict[str, str] = field(default_factory=dict)


def refresh(paths: Paths) -> None:
    """Reads the list, and keeps it in the builder's folder; what it keeps
    stays when the list cannot be read. With curl, which every Mac has and
    whose certificates are the Mac's: the Python the builder runs with may
    have none."""
    address = os.environ.get(ADDRESS, LIST)
    if not address:
        return
    try:
        done = subprocess.run(["curl", "-q", "-fsSL", "--max-time", "20", "--max-filesize", "1000000", address],
                              stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
        data = json.loads(done.stdout) if done.returncode == 0 else None
        if parse(data) is not None:
            write_json(paths.crashing, data, mode=0o644)
    except (OSError, ValueError, subprocess.SubprocessError):
        pass


def load(paths: Paths) -> dict[str, list[Span]]:
    """The spans of each game of the list kept, by title ID: none when it is
    older than STALE_DAYS."""
    try:
        if time.time() - paths.crashing.stat().st_mtime > STALE_DAYS * 86400:
            return {}
        return parse(json.loads(paths.crashing.read_text(encoding="utf-8"))) or {}
    except (OSError, ValueError):
        return {}


def parse(data: object) -> dict[str, list[Span]] | None:
    """The spans of each game of DATA, a crashing.json, by title ID, but for
    those it does not say right; None when it is no such list."""
    spans = data.get("spans") if isinstance(data, dict) and data.get("schema") == SCHEMA else None
    if not isinstance(spans, list):
        return None
    found: dict[str, list[Span]] = {}
    for span in spans:
        if not isinstance(span, dict):
            continue
        since, mended, good, games = (span.get(key) for key in ("since", "mended", "good", "games"))
        if not _is_commit(since) or not (mended is None or _is_commit(mended)) or not isinstance(games, list):
            continue
        ran = {engine: commit for engine, commit in good.items() if _is_commit(commit)} if isinstance(good, dict) else {}
        for game in games:
            title_id = game.get("titleId") if isinstance(game, dict) else None
            if isinstance(title_id, str) and titles.is_title_id(title_id):
                found.setdefault(title_id.upper(), []).append(Span(since, mended, ran))
    return found


def _is_commit(value: object) -> bool:
    return isinstance(value, str) and bool(COMMIT.fullmatch(value))


class Crashing:
    """What SPANS, the list's (load), say of the games in the history of
    ENGINE's checkout, built from an nxnative of KIND (build_for.Source)."""

    def __init__(self, engine: Engine, spans: dict[str, list[Span]] | None = None, kind: str = "nxnative"):
        self.engine = engine
        self.name = ENGINES.get(kind)
        self.spans = (spans or {}) if self.name else {}
        self._past: dict[str, frozenset[str]] = {}

    def _in(self, older: str, commit: str) -> bool:
        """Whether COMMIT, one the checkout has, is OLDER or comes after it,
        both full SHAs: not when the checkout does not have OLDER, as the
        fork's own commits, or nxnative's that the fork has not merged yet."""
        if commit not in self._past:
            self._past[commit] = self.engine.history(commit)
        return older in self._past[commit]

    def crashes(self, title_id: str, commit: str | None) -> bool:
        """Whether TITLE_ID built from COMMIT crashes as it starts, as far as
        the list knows: not when the checkout does not have COMMIT."""
        spans = self.spans.get(title_id)
        sha = self.engine.resolve(commit) if spans and commit else None
        return sha is not None and any(self._in(span.since, sha) and not (span.mended and self._in(span.mended, sha)) for span in spans)

    def older(self, title_id: str, head: str | None, own: str | None = None) -> str:
        """The commit a build of TITLE_ID comes from in place of HEAD, which
        crashes it: the newest of HEAD's history it is known to run from, the
        last the players played it well from or OWN, its build's; its full
        SHA. "" when none is known, or when HEAD does not crash it."""
        if not self.crashes(title_id, head):
            return ""
        known = [span.good.get(self.name) for span in self.spans[title_id]] + [self.engine.resolve(own) if own else None]
        ran = [sha for sha in dict.fromkeys(known) if sha and self._in(sha, head) and not self.crashes(title_id, sha)]
        return next((sha for sha in ran if not any(other != sha and self._in(sha, other) for other in ran)), "")

    def told(self, title_id: str, ipa: str | None, app: str | None, head: str | None, older: str = "") -> dict | None:
        """What the app says of TITLE_ID (Crashing.swift): whether its IPA and
        its Mac app, built from these commits, crash as they start; whether
        the NEWEST commit, HEAD, would; and the OLDER one a build of it comes
        from in its place, "" when none is known. None when all is well."""
        ours, macs, newest = (self.crashes(title_id, commit) for commit in (ipa, app, head))
        return {"ipa": ours, "mac": macs, "newest": newest, "older": older[:12]} if ours or macs or newest else None
