"""The shaders an OpenGL game makes as it starts, for a game without a profile.

Neither an iPhone nor a game's Mac app compiles GLSL: each shader of an OpenGL
game comes from the library nxnative made of them on the Mac, found by the
hash of its text, and a draw whose shader is not there is left out. nxnative
reads the shaders the game's files hold. For those a game puts together as it
starts, which no file holds, it boots the game on the Mac, with no window and
no sound, and keeps each text the game compiles: its stage "GL shader
capture".

It boots every game whose profile lists the shaders its capture must hold
(gl_capture.tsv). For a game without a profile, which has no list, it boots
the game only when the game's files hold no shader, or none it can translate
(dm/games/profile_guess.py, shader_sources, and gl_table_only_main of its
build script, December 2026). A game whose files hold some of its shaders,
and which makes the others as it starts, is built without the others: it
runs, with its sound, on a black screen.

The builder then gives its profile a list. After a build of an OpenGL game
that nxnative did not boot, whose profile nxnative guessed, or derived from
the one of another version, which has a list and whose derived copy loses it,
it writes gl_capture.tsv in that profile, the game's own, in its build folder
(profile/<title ID>/), never in nxnative's checkout, and builds the game
again at once (build). Which shaders the game makes is not known before it
runs, and nxnative ends the capture as soon as it holds every shader of the
list, or fails: the list names one shader alone, the builder's own (MARKER),
which the builder puts in the capture's folder once the game makes no more
(Watch). The marker goes in the game's library too, where nothing asks for it.

A build that worked without the list never fails because of it. The second
one replaces the first one's IPA only once its own is whole; when it does not
build, whatever the reason, the list goes and the first IPA is the game's.
The list stays when it does: the game's next builds capture its shaders at
once, in one pass, and one that fails at the capture, or at the library made
of it, is made again without the list. Decision 250.

A game can also stop on the Mac while nxnative captures its shaders. nxnative
says so ("[RED] the game stopped after 2 s in the Mac host") and, when the
game made a shader by then, builds an IPA all the same, which stops as it
starts on the iPhone too. A game that stopped at address 0 called a function
that is not there: nxnative answers a null pointer for an OpenGL function it
does not have. It has a switch for this (DM_GL_STUBS): each of these
functions gets a stand-in, which does nothing, returns 0, and says its name
the first time the game calls it. The switch is off by default, since a game
may take a null pointer as "not there" and do without. The builder builds
such a game again with the switch, on the Mac and in the app (nxnative's
environment file, dm/env.txt), and that build is the game's when it goes
through: never a game that did not stop there, nor one nxnative has a profile
for. Each build of the game starts without it, as nxnative may have the
functions by then. Decision 257.
"""

from __future__ import annotations

import contextlib
import hashlib
import os
import re
import threading
import time
from pathlib import Path

from . import build as builds
from .workspace import drop_extracted

# The list, as nxnative names it in a game's profile.
LIST = "gl_capture.tsv"
# The builder's own shader, which nxnative's translator takes as any other, and
# its name in a capture, as nxnative names each: the start of the SHA-256 of
# its text, and its stage. Never changed: the lists in the build folders of
# the players' Macs name it.
MARKER = "#version 330 core\n// Cartouche Builder: the game makes no more shaders.\nvoid main() { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); }\n"
KEY = hashlib.sha256(MARKER.encode()).hexdigest()[:16] + ".vert"
# What tells the builder's list from one written by hand, which it leaves alone.
OWNER = "Written by Cartouche Builder"
LIST_TEXT = f"""# {OWNER}: this game makes shaders as it starts that none of its
# files holds, and nxnative captures them for a profile with this list. It
# names the builder's own shader alone, which the builder adds to the capture
# once the game makes no more. Removed, the next build makes it again.
{KEY}
"""

# nxnative's switch for the stand-ins, and the environment file that turns it
# on in the app, in the game's build folder: there from the build that needs it
# to the next one, for the Mac app made after the IPA.
SWITCHES = {"DM_GL_STUBS": "1"}
STAND_INS = "gl_stand_ins.env"
STAND_INS_TEXT = f"""# {OWNER}: this game stopped where it called an OpenGL
# function nxnative does not have. Each has a stand-in, which does nothing.
""" + "".join(f"{name}={value}\n" for name, value in SWITCHES.items())

# A capture without a list ends 20 s after its last new shader, which misses
# those of a game slow to start: 010023301E41C000 makes 21 of its 61 with its
# logos and none for the 20 s after (its README in nxnative).
QUIET = 40.0
# With one, it fails 120 s after the game started (CAPTURE_SECS) if a shader
# of the list is not there: a game still making some then keeps those it made.
LAST = 110.0
LOOK = 0.5

# nxnative's words, which say what a build does (build_ipa_from_nsp.py).
PROVISIONAL = re.compile(r"game profile: ([0-9A-F]{16}) \(provisional: ")
DERIVED = re.compile(r"derived game profile for .+/([0-9A-F]{16})$")
SEVERAL = "==== program "  # a game of several programs, each with its profile
OPENGL, FIXED = "OpenGL game (", "fixed-function"
BOOTED = re.compile(r"booting the game in the Mac host to capture the GLSL shaders .+ → (.+)$")
REUSED = "reusing the captured run-time shaders: "
# The game ended by itself during its capture; nxnative says the same of its
# captures for the other games, whose logs have other names.
HALTED = re.compile(r"the game stopped after \d+ s in the Mac host .+/gl_capture\.log ----")
# In that log: where the game crashed, and each stand-in it called, once.
CRASH = re.compile(r"\[dm\] (CRASH sig=.+)")
CALLED = re.compile(r"\[RED\] (e?gl\w+) called: not implemented")
# Its stages that a list, or a game that stops, can fail.
STAGES = ("GL shader capture", "GL shaders")
# A shader of a capture; one still being compiled ends with ".tmp".
SHADER = re.compile(r"[0-9a-f]{16}\.(vert|frag)")


class Watch:
    """One build by nxnative, read in its messages: the profile it made for
    the game in WORK, its build folder, and whether it captured the shaders
    the game makes. While it does so for the builder's list, a thread puts
    the marker in the capture once the game makes no more of them."""

    def __init__(self, work: Path):
        self.work = work
        self.profile = ""  # its ID, once nxnative said it guessed or derived one
        self.derived = False
        self.several = False
        self.opengl = False
        self.captured = False
        self.crash = ""  # where the game crashed, when it stopped its capture
        self._over = threading.Event()
        self._thread: threading.Thread | None = None

    def read(self, message: str) -> None:
        if HALTED.search(message):  # with the last lines of the game's own log
            self.crash = next(iter(self.said(CRASH)), "")
        elif found := PROVISIONAL.search(message) or DERIVED.search(message):
            self.profile, self.derived = found.group(1), found.re is DERIVED
        elif SEVERAL in message:
            self.several = True
        elif OPENGL in message:
            # nxnative draws fixed-function calls with shaders of its own.
            self.opengl = FIXED not in message
        elif REUSED in message:
            self.captured = True
        elif found := BOOTED.search(message):
            self.captured = True
            if self.listed:
                folder = Path(found.group(1) + ".partial")
                self._thread = threading.Thread(target=self._end_capture, args=(folder,), daemon=True)
                self._thread.start()

    def close(self) -> None:
        self._over.set()
        if self._thread is not None:
            self._thread.join()

    @property
    def path(self) -> Path:
        """The list's, in the game's profile."""
        return self.work / "profile" / self.profile / LIST

    @property
    def listed(self) -> bool:
        """Whether the game's profile has the builder's list."""
        try:
            return bool(self.profile) and OWNER in self.path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            return False

    def missed(self, engine_root: Path) -> bool:
        """Whether nxnative left out the shaders the game makes as it starts,
        for want of a list: ENGINE_ROOT, its checkout, has the profile a
        derived one comes from, whose list says whether the game makes any."""
        if not self.profile or self.several or not self.opengl or self.captured:
            return False
        if self.derived and not (engine_root / "dm" / "games" / self.profile / LIST).is_file():
            return False
        return self.path.parent.is_dir() and not self.path.exists()

    def ask(self) -> bool:
        """Writes the builder's list in the game's profile."""
        try:
            self.path.write_text(LIST_TEXT, encoding="utf-8")
        except OSError:
            return False
        return True

    def forget(self) -> None:
        if self.listed:
            with contextlib.suppress(OSError):
                self.path.unlink()

    def said(self, what: re.Pattern) -> list[str]:
        """What WHAT finds in the log of the game's run on the Mac, each
        once, in order."""
        try:
            with open(self.work / "logs" / "gl_capture.log", encoding="utf-8", errors="replace") as log:
                return list(dict.fromkeys(found.group(1) for line in log if (found := what.search(line))))
        except OSError:
            return []

    @property
    def lacked(self) -> bool:
        """Whether the game, which has no profile of nxnative's, stopped
        where it called a function that is not there: at address 0."""
        return bool(self.profile) and not self.several and " pc=0 " in f"{self.crash} "

    def _end_capture(self, folder: Path) -> None:
        # By the clock nxnative counts its own 120 s with.
        began = last = time.time()
        made = 0
        while not self._over.wait(LOOK):
            try:
                names = os.listdir(folder)
            except OSError:
                continue
            count = sum(1 for name in names if SHADER.fullmatch(name))
            now = time.time()
            if count != made:
                made, last = count, now
            compiling = any(name.endswith(".tmp") for name in names)
            if made and (now - began >= LAST or (now - last >= QUIET and not compiling)):
                # Whole before it has its name: nxnative looks four times a second.
                part = folder / f".{KEY}.part"
                with contextlib.suppress(OSError):
                    part.write_text(MARKER, encoding="utf-8")
                    os.replace(part, folder / KEY)
                return


class _Passes:
    """The builds of one game, one after the other, each by RUN: it runs
    nxnative once, and takes what follows its messages, then the options and
    the environment it adds to nxnative's: those of the stand-ins, while the
    game's build folder has their file."""

    def __init__(self, run, work: Path, on_message, note):
        self.run, self.work, self.on_message, self.note = run, work, on_message, note
        self.stand_ins = work / STAND_INS
        self.duration = 0.0

    def next(self) -> tuple[builds.Result, Watch]:
        """One more, whose time is that of all of them."""
        watch, given = Watch(self.work), self.stand_ins.is_file()

        def heard(message: str) -> None:
            watch.read(message)
            self.on_message(message)

        try:
            result = self.run(heard, ["--env-file", str(self.stand_ins)] if given else [], SWITCHES if given else {})
        finally:
            watch.close()
        self.duration += result.duration
        result.duration = self.duration
        if watch.crash:
            self._tell(f"where the game stopped on this Mac: {watch.crash}")
        if given and (called := watch.said(CALLED)):
            self._tell(f"the OpenGL functions this game calls and nxnative does not have, each with a stand-in that does nothing: {', '.join(called)}")
        return result, watch

    def _tell(self, words: str) -> None:
        """In the game's log, and as nxnative says what is wrong: the command
        line, whose log is all that Cartouche Cloud keeps, prints these."""
        self.note(words)
        self.on_message(f"[RED] {words}")

    def stand_in(self) -> bool:
        """Writes the stand-ins' file, for the next build."""
        try:
            self.stand_ins.write_text(STAND_INS_TEXT, encoding="utf-8")
        except OSError:
            return False
        self.note("the game stopped on this Mac where it called a function nxnative does not have: built again with a stand-in for each of these")
        return True

    def without_stand_ins(self) -> None:
        with contextlib.suppress(OSError):
            self.stand_ins.unlink()


def build(run, work: Path, engine_root: Path, keep_extracted: bool | None, on_message, note, again: bool = True) -> builds.Result:
    """Builds a game with RUN (_Passes), and once more when nxnative left out
    the shaders the game makes as it starts, or when the game stopped as it
    captured them for want of a function, unless AGAIN is False: a Mac app
    after its IPA, built as the IPA was. WORK is the game's build folder,
    ENGINE_ROOT nxnative's checkout, KEEP_EXTRACTED what RUN asks of
    nxnative; ON_MESSAGE follows nxnative's messages, and NOTE writes a line
    in the game's log. The result is that of the build whose IPA, or Mac app,
    is there, with the time of all of them."""
    passes = _Passes(run, work, on_message, note)
    if again:
        passes.without_stand_ins()
    first, watch = passes.next()

    def kept(why: str) -> builds.Result:
        if keep_extracted is False:
            # As a build that ends well leaves the build folder: the room the
            # IPA needs in the games folder may be there.
            drop_extracted(work)
        note(f"{why}: the first build is kept")
        first.duration = passes.duration
        return first

    failed = not first.ok and not first.stopped and first.stage in STAGES
    if again and (first.ok or failed) and watch.lacked and passes.stand_in():
        second, _ = passes.next()
        if second.ok or second.stopped:
            return second
        passes.without_stand_ins()
        if first.ok:
            return kept("the game could not be built with them")
        first.duration = passes.duration
    if failed and watch.listed:
        # The list of an earlier build, which may be what fails this one.
        watch.forget()
        note("the capture of the shaders the game makes failed: built again without it")
        return passes.next()[0]
    if not again or not first.ok or not watch.missed(engine_root) or not watch.ask():
        return first
    note("nxnative read this game's shaders in its files alone: built again with those it makes as it starts")
    second, seen = passes.next()
    if not second.ok and not second.stopped and seen.lacked and passes.stand_in():
        second, _ = passes.next()
    if second.ok or second.stopped:
        return second
    passes.without_stand_ins()
    watch.forget()
    return kept("the shaders the game makes could not be captured")
