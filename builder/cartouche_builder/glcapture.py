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
runs, with its sound, and draws nothing.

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
# Its stages that a list can fail.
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
        self._over = threading.Event()
        self._thread: threading.Thread | None = None

    def read(self, message: str) -> None:
        if found := PROVISIONAL.search(message) or DERIVED.search(message):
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


def _once(run, work: Path, on_message) -> tuple[builds.Result, Watch]:
    watch = Watch(work)

    def heard(message: str) -> None:
        watch.read(message)
        on_message(message)

    try:
        return run(heard), watch
    finally:
        watch.close()


def build(run, work: Path, engine_root: Path, keep_extracted: bool | None, on_message, note, again: bool = True) -> builds.Result:
    """Builds a game with RUN, which runs nxnative once and takes what
    follows its messages (ON_MESSAGE), and once more when it left out the
    shaders the game makes as it starts, unless AGAIN is False. WORK is the
    game's build folder, ENGINE_ROOT nxnative's checkout, KEEP_EXTRACTED
    what RUN asks of nxnative, and NOTE writes a line in the game's log. The
    result is that of the build whose IPA, or Mac app, is there, with the
    time of both."""
    result, watch = _once(run, work, on_message)
    if not result.ok and not result.stopped and result.stage in STAGES and watch.listed:
        # The list of an earlier build, which may be what fails this one.
        watch.forget()
        note("the capture of the shaders the game makes failed: built again without it")
        second, _ = _once(run, work, on_message)
        second.duration += result.duration
        return second
    if not again or not result.ok or not watch.missed(engine_root) or not watch.ask():
        return result
    note("nxnative read this game's shaders in its files alone: built again with those it makes as it starts")
    second, _ = _once(run, work, on_message)
    second.duration += result.duration
    if second.ok or second.stopped:
        return second
    watch.forget()
    if keep_extracted is False:
        # As a build that ends well leaves the build folder: the room the
        # IPA needs in the games folder may be there.
        drop_extracted(work)
    note("the shaders the game makes could not be captured: the first build is kept")
    result.duration = second.duration
    return result
