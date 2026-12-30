"""Where a long look is, for the app that waits for its answer.

The app gives each command of api.py a limit, and none fits a look at the
library, or at the storage: a few hundred games on a NAS take what they take,
and a look stopped on the way starts again from its first folder. So these two
say where they are as they go, a line of JSON on stderr each time,
{"at": "library.folder", "name": "Switch/Zelda", "disk": "NAS"}, and the app
stops one only once it has said nothing for long (Engine.swift): its disk
stopped answering, at the place its last line tells.

They alone say it (told): a batch looks at the library too, and nobody waits
for its answer."""

from __future__ import annotations

import contextlib
import json
import sys
import threading
import time
from pathlib import Path

from . import disks

# How many seconds a look stays at one place before it says so again.
AGAIN = 10.0

_telling = False
# The place said last, and when (time.monotonic()).
_said: tuple[dict, float] | None = None


@contextlib.contextmanager
def told():
    """Where the look is gets said, for as long as the block takes."""
    global _telling, _said
    _telling = True
    try:
        yield
    finally:
        _telling, _said = False, None


def at(where: str, name: str = "", asked: Path | None = None) -> None:
    """The look is at WHERE, the module and the function at work, as the
    measurements have them of an error (failure.py), and at NAME, what the
    player knows the place by: a folder, a file or a game. ASKED is what it
    asks a disk for there, the one the app names if it never answers: a disk's
    name, or "" for the Mac's own."""
    if _telling:
        _tell({"at": where, "name": name} | ({} if asked is None else {"disk": disks.volume(asked)}))


def still() -> None:
    """The look goes on at the place it said last."""
    if _said is not None:
        _tell(_said[0])


def _tell(place: dict) -> None:
    """Says PLACE: a new one at once, since it may be the one that does not
    answer; the same one, from time to time, for the app to know that the look
    goes on there."""
    global _said
    now = time.monotonic()
    if _said is not None and _said[0] == place and now - _said[1] < AGAIN:
        return
    _said = (place, now)
    with contextlib.suppress(OSError):  # the app is gone: the look ends as it would have
        print(json.dumps(place), file=sys.stderr, flush=True)


@contextlib.contextmanager
def lasting(where: str, name: str = ""):
    """The look is at WHERE, and at NAME, for as long as the block takes, in
    which it waits for a program that has a limit of its own."""
    at(where, name)
    if not _telling:
        yield
        return
    ended = threading.Event()

    def said_again() -> None:
        while not ended.wait(AGAIN):
            at(where, name)

    thread = threading.Thread(target=said_again, daemon=True)
    thread.start()
    try:
        yield
    finally:
        ended.set()
        thread.join()
