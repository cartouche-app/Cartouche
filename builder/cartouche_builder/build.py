"""One game's build: nxnative's build script, run and followed.

The builder runs scripts/build_ipa_from_nsp.py as nxnative's front-end page
describes it (docs/frontends.md): --progress json, the game's own build
folder (--work-dir) and the IPA's path (-o). It reads the JSON events on
stdout for the progress it shows, keeps stderr, and writes both to the game's
log. The exit code says how it ended: 0 built, 1 an error (the last "[RED] "
message says which), 2 options nxnative refused, 130 stopped. A build that
did not build says why as a name (causes.py), and where: the stage it was
at, or before nxnative's first stage, the step it was at (STEPS).
"""

from __future__ import annotations

import contextlib
import json
import os
import re
import signal
import subprocess
import threading
import time
from collections import deque
from dataclasses import dataclass, field
from pathlib import Path

from . import causes
from .i18n import t

# What nxnative says before the error of a step that failed (its run()): the
# last lines of the step's log, where a tool's own words are (a full disk).
TAIL = "---- last lines of "

# nxnative's steps before its first stage, which have no name of their own
# (build_ipa_from_nsp.py, its _main, December 2026): it reads the game's
# files, its packages and their keys, a NUP or a dump folder, and finds its
# profile ("read game files"); says its work folder and checks this Mac's
# tools, Python's modules, Xcode, the iOS SDK, the Metal compiler and the
# shader translator ("check tools", check_prereqs); says the base game and
# the updates it takes ("pick versions", pick_nsps), then the room the build
# needs ("check room": "less than 32 GB free on the volume of ..."). A build
# that ended there ended at the step its last words name, as one that ends
# at a stage ends at the stage's name; with options nxnative refused (exit
# code 2, before any event), at "options"; without starting, at "start".
# From 10 to 19 December 2026, more than a hundred builds failed so on more
# than twenty Macs, at a step the measurements could not say. The app has
# no words for these steps: a new one joins BUILDER_STEPS in
# telemetry/nxnative.py, which keeps them out of unbuilt.json.
FIRST_STEP = "read game files"
STEPS = (
    (re.compile(r"work folder \("), "check tools"),
    (re.compile(r"(?:base|update v\d+|extracted v\d+): "), "pick versions"),
)
ROOM_STEP, ROOM = "check room", re.compile(r"less than \d+ GB free on the volume of ")
OPTIONS_STEP, START_STEP = "options", "start"
# The time nxnative's say() puts before its messages: "[21:04:09] ".
CLOCK = re.compile(r"\[\d\d:\d\d:\d\d\] ")


@dataclass
class Progress:
    stage: str = ""
    step: str = ""
    k: int = 0
    n: int = 0
    frac: float | None = None
    eta: float | None = None
    note: str = ""

    def text(self) -> str:
        head = f"[{self.k}/{self.n}] {self.stage}" if self.n else self.stage
        if self.step:
            head += f" · {self.step}"
        if self.note:
            head += f" · {self.note}"
        return head

    def overall(self) -> float | None:
        """The build's share done, counting each stage as one part."""
        if not self.n:
            return None
        done = max(self.k - 1, 0) + (self.frac or 0.0)
        return min(done / self.n, 0.999)


@dataclass
class Result:
    code: int
    ok: bool
    error: str = ""
    game: dict = field(default_factory=dict)  # the "game" event
    stale_shaders: dict | None = None  # the "shaders_stale" event
    warnings: list[str] = field(default_factory=list)
    duration: float = 0.0
    stopped: bool = False
    started: bool = True  # whether nxnative's script started
    stage: str = ""  # nxnative's stage when it ended ("app build")
    said: list[str] = field(default_factory=list)  # its "[RED] " messages
    tail: str = ""  # the last lines of the step that failed, as nxnative says them before its error ("---- last lines of <log> ----")
    left_out: list[str] = field(default_factory=list)  # the files of a folder of packages nxnative left out, and why (causes.LEFT_OUT)
    stderr: list[str] = field(default_factory=list)  # the last lines of its stderr
    cause: str = ""  # why it did not build (causes.py)


def command(python: Path, script: Path, source: Path, work: Path, out: Path, keys: Path | None, language: str = "", keep_extracted: bool | None = None,
            platform: str = "ios", aoc: Path | None = None, gpus: str | None = None) -> list[str]:
    """nxnative's command line: the IPA (PLATFORM "ios", OUT an .ipa), or
    the game's Mac app ("mac-app", OUT an .app, macapps.py). KEEP_EXTRACTED
    None leaves nxnative's own choice (a checkout without --keep-extracted
    keeps the files; a Mac app always keeps them, as it is made of them).
    AOC: the folder of a NUP's DLC images (Workspace.link_aoc), which
    nxnative builds in with --aoc-dir. GPUS: the GPUs of the IPA's
    pipeline archive ("g18p,g19p", or "none", pipelines.py), None for
    nxnative's own."""
    args = [str(python), "-u", str(script), str(source)]
    if keys is not None:
        args += ["-k", str(keys)]
    args += ["--work-dir", str(work), "-o", str(out), "--platform", platform, "--progress", "json"]
    if keep_extracted is not None:
        args.append("--keep-extracted" if keep_extracted else "--no-keep-extracted")
    if language:
        args += ["-l", language]
    if aoc is not None:
        args += ["--aoc-dir", str(aoc)]
    if gpus and platform == "ios":
        args += ["--gpu", gpus]
    return args


def run(
    args: list[str],
    cwd: Path,
    env: dict[str, str],
    log_path: Path,
    on_progress=None,
    on_message=None,
    stop: threading.Event | None = None,
    on_game=None,
) -> Result:
    """Runs one build to its end. STOP asks nxnative to stop (as Ctrl-C does).
    ON_GAME has the "game" event as it comes, while the files it names (the
    game's icon) are still there. An error of what follows it stops nxnative
    too: it never goes on alone."""
    started = time.monotonic()
    result = Result(code=-1, ok=False)
    errors: deque[str] = deque(maxlen=60)
    red: list[str] = []
    left_out: deque[str] = deque(maxlen=60)
    tail = ""
    progress = Progress()
    with _log(log_path) as write, contextlib.ExitStack() as after:
        write(f"# {time.strftime('%Y-%m-%d %H:%M:%S')} {subprocess.list2cmdline(args)}", now=True)
        try:
            process = subprocess.Popen(
                args,
                cwd=cwd,
                env=env,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                encoding="utf-8",
                errors="replace",
                bufsize=1,
                start_new_session=True,
            )
        except OSError as error:
            result.started, result.cause, result.stage = False, "no_start", START_STEP
            result.error = t("build.no_start", error=error)
            write(f"! {result.error}")
            if on_progress:
                on_progress(Progress(stage=START_STEP))
            return result

        def read_stderr() -> None:
            assert process.stderr is not None
            for line in process.stderr:
                errors.append(line.rstrip("\n"))
                write("stderr: " + line)

        reader = threading.Thread(target=read_stderr, daemon=True)
        after.callback(_end, process, reader)
        reader.start()
        stopper = threading.Thread(target=_watch_stop, args=(process, stop), daemon=True) if stop else None
        if stopper:
            stopper.start()
        last_progress_log = 0.0
        step = FIRST_STEP  # before its first stage (STEPS)
        assert process.stdout is not None
        for line in process.stdout:
            event = _event(line)
            if event is None:
                write(line)
                continue
            kind = event.get("ev")
            if kind == "progress":
                now = time.monotonic()
                if now - last_progress_log >= 30:
                    write(line)
                    last_progress_log = now
            else:
                write(line)
            if kind == "stage":
                progress = Progress(stage=str(event.get("name", "")), step=str(event.get("step") or ""), k=_int(event.get("k")), n=_int(event.get("n")))
            elif kind == "step":
                progress.step, progress.frac, progress.eta, progress.note = str(event.get("step") or ""), None, None, ""
            elif kind == "progress":
                progress.step = str(event.get("step") or progress.step)
                progress.frac = event.get("frac") if isinstance(event.get("frac"), (int, float)) else None
                progress.eta = event.get("eta") if isinstance(event.get("eta"), (int, float)) else None
                progress.note = str(event.get("note") or "")
            elif kind == "stage_end":
                progress.frac = 1.0
                if event.get("warn"):
                    result.warnings.append(f"{event.get('name')}: {event.get('summary', '')}".strip())
            elif kind == "game":
                result.game = {k: v for k, v in event.items() if k not in ("ev", "t")}
                if on_game:
                    try:
                        on_game(result.game)
                    except Exception as error:  # the build goes on whatever its follower does
                        write(f"! on_game: {error}")
            elif kind == "shaders_stale":
                result.stale_shaders = {k: v for k, v in event.items() if k not in ("ev", "t")}
            elif kind == "say":
                message = str(event.get("msg", ""))
                if message.startswith("[RED] "):
                    red.append(message[len("[RED] ") :])
                elif message.startswith(TAIL):
                    tail = message
                elif not progress.stage:
                    said = _said(message)
                    step = _step(said, step)
                    if causes.LEFT_OUT.match(said):
                        left_out.append(said)
                if on_message:
                    on_message(message)
            if on_progress and kind in ("stage", "step", "progress", "stage_end"):
                on_progress(progress)
        code = process.wait()
        reader.join(timeout=10)
        result.code = code
        result.duration = time.monotonic() - started
        result.stopped = code == 130 or bool(stop and stop.is_set())
        result.ok = code == 0 and not result.stopped
        if not result.ok and not progress.stage:
            # Ended before its first stage: at the step it was at, which
            # the app keeps as a stage and the measurements send.
            progress = Progress(stage=OPTIONS_STEP if code == 2 else ROOM_STEP if any(ROOM.search(said) for said in red) else step)
            if on_progress:
                on_progress(progress)
        result.stage, result.said, result.tail, result.stderr = progress.stage, red[-10:], tail, list(errors)
        result.left_out = list(left_out)
        if not result.ok:
            if result.stopped:
                result.error = t("build.stopped")
            elif code == 2:
                result.error = t("build.refused", error=(list(errors) or [""])[-1])
            else:
                result.error = red[-1] if red else (list(errors)[-1] if errors else t("build.exit_code", code=code))
            result.cause = causes.of_build(result)
        write(f"# exit {code} after {result.duration:.0f} s" + (f" at the step '{result.stage}'" if not result.ok and result.stage else "")
              + (f": {result.error}" if result.error else ""))
    return result


@contextlib.contextmanager
def _log(path: Path):
    """What writes a line in the game's log, PATH, from any thread (NOW: it
    is there at once). A log that cannot be written, on a disk that a build
    filled up, loses lines, never the build: nxnative says itself how it
    ended."""
    log, lock = None, threading.Lock()
    with contextlib.suppress(OSError):
        path.parent.mkdir(parents=True, exist_ok=True)
        log = open(path, "a", encoding="utf-8", errors="replace")

    def write(line: str, now: bool = False) -> None:
        with lock, contextlib.suppress(OSError):
            if log is not None:
                log.write(line if line.endswith("\n") else line + "\n")
                if now:
                    log.flush()

    try:
        yield write
    finally:
        with contextlib.suppress(OSError):
            if log is not None:
                log.close()


def _said(message: str) -> str:
    """MESSAGE without the time nxnative puts before it (CLOCK)."""
    clock = CLOCK.match(message)
    return message[clock.end() :] if clock else message


def _step(said: str, step: str) -> str:
    """The step nxnative is at before its first stage, once it SAID this at
    STEP: the step its words begin (STEPS), else STEP."""
    for words, name in STEPS:
        if words.match(said):
            return name
    return step


def _watch_stop(process: subprocess.Popen, stop: threading.Event) -> None:
    """Ctrl-C for nxnative when STOP is set; harder after a while."""
    while process.poll() is None:
        if stop.wait(0.5):
            _signal(process, ((signal.SIGINT, 120), (signal.SIGTERM, 30), (signal.SIGKILL, 0)))
            return


def _end(process: subprocess.Popen, reader: threading.Thread) -> None:
    """Ends nxnative, when an error of what follows it came first, and lets
    go of its pipes, the errors' once READER has read it to its end."""
    _signal(process, ((signal.SIGTERM, 30), (signal.SIGKILL, 5)))
    process.stdout.close()
    reader.join(timeout=10)
    if not reader.is_alive():
        process.stderr.close()


def _signal(process: subprocess.Popen, signals: tuple[tuple[int, float], ...]) -> None:
    """Sends nxnative, and the tools it started, each of SIGNALS until it
    ends, the next once the seconds of the one before are over."""
    for sig, grace in signals:
        if process.poll() is not None:
            return
        try:
            os.killpg(process.pid, sig)
        except (ProcessLookupError, PermissionError):
            return
        deadline = time.monotonic() + grace
        while time.monotonic() < deadline:
            if process.poll() is not None:
                return
            time.sleep(0.5)


def _event(line: str) -> dict | None:
    line = line.strip()
    if not line.startswith("{"):
        return None
    try:
        value = json.loads(line)
    except ValueError:
        return None
    return value if isinstance(value, dict) and "ev" in value else None


def _int(value) -> int:
    return value if isinstance(value, int) and not isinstance(value, bool) else 0
