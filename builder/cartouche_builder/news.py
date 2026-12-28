"""Where a long look is, for the app that waits for its answer.

The app gives each command of api.py a limit, and none fits a look at the
library, or at the storage: a few hundred games on a NAS take what they take,
and a look stopped on the way starts again from its first folder. So these two
say where they are as they go, a line of JSON on stderr each time,
{"at": "library.folder", "name": "Switch/Zelda"}, and the app stops one only
once it has said nothing for long (Engine.swift): its disk stopped answering,
at the place its last line tells.

They alone say it (told): a batch looks at the library too, and nobody waits
for its answer."""

from __future__ import annotations

import contextlib
import json
import sys
import threading
import time

# How many seconds a look stays at one place before it says so again.
AGAIN = 10.0

_telling = False
# The place said last, and when: (where, name, time.monotonic()).
_said: tuple[str, str, float] | None = None


@contextlib.contextmanager
def told():
    """Where the look is gets said, for as long as the block takes."""
    global _telling, _said
    _telling, _said = True, None
    try:
        yield
    finally:
        _telling = False


def at(where: str, name: str = "") -> None:
    """The look is at WHERE, the module and the function at work, as the
    measurements have them of an error (failure.py), and at NAME, what the
    player knows the place by: a folder, a file or a game. A new place is said
    at once, since it may be the one that does not answer; the same one, from
    time to time, for the app to know that the look goes on there."""
    global _said
    if not _telling:
        return
    now = time.monotonic()
    if _said is not None and _said[:2] == (where, name) and now - _said[2] < AGAIN:
        return
    _said = (where, name, now)
    with contextlib.suppress(OSError):  # the app is gone: the look ends as it would have
        print(json.dumps({"at": where, "name": name}), file=sys.stderr, flush=True)


def still() -> None:
    """The look goes on at the place it said last."""
    if _said is not None:
        at(*_said[:2])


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
