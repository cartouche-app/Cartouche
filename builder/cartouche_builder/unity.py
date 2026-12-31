"""A Unity game's loads, which nxnative takes for a wait.

A thread that reads the clock again and again and does nothing else waits,
and nxnative puts it to sleep between two reads: dm_clock_poll, in its
dm/host/hle_thread.c, since its commit d5816c76 of 24 December 2026, made for
the frame limiter of one game. It knows such a loop by 16 reads in a row from
the same place, less than 10 µs apart, with no system call between them and
the registers x19 to x29 as they were.

Unity loads a level a share of each frame at a time. The main thread puts an
object in place, reads the clock, and goes on with the next one until the
share is over; how far it is, it keeps in memory, not in these registers. To
nxnative it waits, and each object, a few microseconds of work, costs a sleep
of 250 more: 200,000 objects that load in two seconds at most take about 50,
by nxnative's own function on such a loop. The level seems to load without
end, at 20 frames a second with Unity's longest share, of 50 ms.

nxnative mended it in its commit df21d4ea of 31 December 2026: only the games
whose profile asks for these sleeps have them (clock_poll), that one game for
now, and the builder leaves a Unity game's loads to it. What follows is for a
game built from a commit of the days between: by a Mac, or Cartouche Cloud,
that has not moved on since, or because the newest commit does not build it
(fallback.py).

nxnative has a switch that leaves these sleeps out (DM_YIELD_CLOCK=0), which
a game's app reads in its environment file (dm/env.txt, nxnative's option
--env-file). The builder turns it on in the games made with Unity, on the
iPhone and on the Mac, while the nxnative it builds from adds them to every
game (awake). What a game is made with, nxnative's table of games says of
those it has a profile for (named), and for any other its own files do, once
nxnative has unpacked them (made_with). The other games are built as before.
The switch also has the threads that give way until a time wait as those that
give way to another do: a little more work for the processor in a game that
does so, and none of nxnative's notes on a Unity game says that it does.
Decision 270.
"""

from __future__ import annotations

import contextlib
import re
import struct
from pathlib import Path

from . import romfs

# Where nxnative puts such a thread to sleep, what is there too once it does so
# in the games whose profile asks for it alone, and what keeps it from it.
SOURCE, FUNCTION, ASKED = "dm/host/hle_thread.c", "void dm_clock_poll(", "DM_GAME_CLOCK_POLL"
SWITCH = "DM_YIELD_CLOCK=0"

# nxnative's table of the games it has a profile for, whose engine it names
# "Unity 2021.3.25f1 IL2CPP, FMOD". A launcher made with Unity, before games
# made with something else, is not one: "a launcher (Unity 6000.1.2f1 ...".
TABLE = "dm/games/README.md"
UNITY = re.compile(r"Unity \d")

# What Unity's player opens as it starts, one of which every game made with it
# has among its files: its settings, alone or packed with the rest of the
# game's, and what describes its code (IL2CPP).
FILES = ("Data/globalgamemanagers", "Data/data.unity3d", "Data/Managed/Metadata/global-metadata.dat")

# The environment file of the game's app, in its build folder.
ENVIRONMENT = "switches.env"
HEAD = "# Written by Cartouche Builder: nxnative's switches for this game.\n"
LINES = f"# Made with Unity, whose loads nxnative takes for a wait and slows down.\n{SWITCH}\n"
SAID = f"this game is made with Unity, whose loads nxnative takes for a wait: built without the sleeps it adds to them ({SWITCH})"


def sleeps(engine_root: Path) -> bool:
    """Whether the nxnative at ENGINE_ROOT, its checkout as it is now, puts a
    thread that reads the clock again and again to sleep, whatever the game."""
    source = _text(engine_root / SOURCE)
    return FUNCTION in source and ASKED not in source


def named(engine_root: Path, title_id: str) -> bool | None:
    """Whether the game of TITLE_ID is made with Unity, by nxnative's table;
    None when the table does not have the game, or its engine."""
    engine = 0
    for line in _text(engine_root / TABLE).splitlines():
        cells = [cell.strip() for cell in line.split("|")]
        if "Title ID" in cells and "Engine" in cells:
            engine = cells.index("Engine")
        elif 0 < engine < len(cells) and f"`{title_id}`" in cells and re.search(r"\w", cells[engine]):
            return UNITY.match(cells[engine]) is not None
    return None


def made_with(work: Path) -> bool | None:
    """Whether the game in the build folder WORK is made with Unity, by its
    files; None until nxnative has unpacked them, in one image for each
    version of the game."""
    for image in (work / "extract").glob("*/RomFS.img"):
        with contextlib.suppress(OSError, struct.error):
            if romfs.is_image(image):
                return any(romfs.holds(image, name) for name in FILES)
    return None


def awake(run, title_id: str, work: Path, engine_root: Path, note):
    """RUN, which runs nxnative once for the game of TITLE_ID (it takes what
    follows its messages, and the options and the environment glcapture.py
    adds), with the switch in the app's environment file when the game is
    made with Unity. WORK is the game's build folder, ENGINE_ROOT nxnative's
    checkout, and NOTE writes a line in the game's log."""

    def once(on_message, options: list[str], switches: dict[str, str]):
        unity = named(engine_root, title_id) if sleeps(engine_root) else False
        if unity is False:
            return run(on_message, options, switches)
        # nxnative takes one environment file, and reads it as it packs the
        # app, minutes after it has unpacked the game's files and spoken
        # since: this one has the lines of glcapture.py's, and the switch as
        # soon as what the game is made with is known.
        environment = work / ENVIRONMENT
        lines = HEAD + "".join(_text(Path(name)) for option, name in zip(options, options[1:]) if option == "--env-file")
        settled = False

        def settle() -> None:
            nonlocal settled
            if settled:
                return
            made = made_with(work) if unity is None else unity
            settled = made is not None
            if made:
                environment.write_text(lines + LINES, encoding="utf-8")
                # In the game's log, and as glcapture.py says things to the
                # command line, whose log is all that Cartouche Cloud keeps.
                note(SAID)
                on_message(f"[RED] {SAID}")

        def heard(message: str) -> None:
            with contextlib.suppress(OSError):
                settle()
            on_message(message)

        try:
            work.mkdir(parents=True, exist_ok=True)
            environment.write_text(lines, encoding="utf-8")
            settle()
        except OSError:
            return run(on_message, options, switches)
        return run(heard, ["--env-file", str(environment)], switches)

    return once


def _text(path: Path) -> str:
    """What the file at PATH says, or nothing when it cannot be read."""
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""
