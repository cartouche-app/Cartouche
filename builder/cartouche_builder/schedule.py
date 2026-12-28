"""The nightly run: a launchd agent of the player's session that builds what is
due at the hour the settings name, kept awake by caffeinate while it runs.

A Mac asleep at that hour runs the job when it wakes. The agent's file is
~/Library/LaunchAgents/<LABEL>.plist; the app writes it again at each start
while the nightly run is on (follow_app), so it follows the app and its
Python if the player moves or updates them. Run from the app, the engine is
inside its bundle: it never writes bytecode there, which would break the
app's signature.

macOS may refuse the agent: a LaunchAgents folder another account owns, as
some apps' installers leave it. The settings then never say that a run is on
that is not there (save), are read all the same (follow_app), and the player
reads why (refused).
"""

from __future__ import annotations

import contextlib
import errno
import os
import plistlib
import subprocess
import sys
from pathlib import Path

from . import config as configs, disks, plists
from .i18n import t
from .paths import Paths

LABEL = "io.github.clabeuhtegrite.cartouche-builder"


def agent_path() -> Path:
    override = os.environ.get("CARTOUCHE_BUILDER_AGENTS")
    folder = Path(override) if override else Path.home() / "Library" / "LaunchAgents"
    return folder / f"{LABEL}.plist"


def agent(paths: Paths, hour: int, minute: int, python: str | None = None) -> dict:
    package = Path(__file__).resolve().parent.parent
    environment = {"PYTHONPATH": str(package), "PYTHONUNBUFFERED": "1", "PYTHONDONTWRITEBYTECODE": "1"}
    if os.environ.get("CARTOUCHE_BUILDER_HOME"):
        environment["CARTOUCHE_BUILDER_HOME"] = str(paths.root)
    # Set up by the app: its batches are the app's to tell of while it runs
    # (notify.py).
    if os.environ.get("CARTOUCHE_BUILDER_APP"):
        environment["CARTOUCHE_BUILDER_APP"] = "1"
    return {
        "Label": LABEL,
        "ProgramArguments": ["/usr/bin/caffeinate", "-i", python or sys.executable, "-m", "cartouche_builder", "build", "--scheduled"],
        "WorkingDirectory": str(package),
        "EnvironmentVariables": environment,
        "StartCalendarInterval": {"Hour": hour, "Minute": minute},
        "StandardOutPath": str(paths.logs / "scheduled.log"),
        "StandardErrorPath": str(paths.logs / "scheduled.log"),
        "ProcessType": "Background",
        "LowPriorityIO": True,
        "Nice": 5,
    }


def _launchctl(*args: str) -> int:
    # An agents folder of the tests' own is never loaded into launchd.
    if sys.platform != "darwin" or os.environ.get("CARTOUCHE_BUILDER_AGENTS"):
        return 0
    try:
        return subprocess.run(["launchctl", *args], capture_output=True, timeout=30).returncode
    except (OSError, subprocess.SubprocessError):
        return 1


def install(paths: Paths, hour: int, minute: int) -> Path:
    path = agent_path()
    data = plistlib.dumps(agent(paths, hour, minute))
    paths.logs.mkdir(parents=True, exist_ok=True)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_bytes() == data:
        return path
    # Whole beside it, then in its place: refused, by macOS or by a full
    # disk, the agent already there stays as it was, and launchd keeps it.
    fresh = path.with_name(f".{path.name}.tmp")
    try:
        fresh.write_bytes(data)
        os.replace(fresh, path)
    finally:
        fresh.unlink(missing_ok=True)
    domain = f"gui/{os.getuid()}"
    _launchctl("bootout", f"{domain}/{LABEL}")
    if _launchctl("bootstrap", domain, str(path)) != 0:
        _launchctl("load", "-w", str(path))
    return path


def uninstall() -> None:
    path = agent_path()
    _launchctl("bootout", f"gui/{os.getuid()}/{LABEL}")
    path.unlink(missing_ok=True)


def installed() -> dict | None:
    try:
        data = plists.loads(agent_path().read_bytes())
    except OSError:
        return None
    return data if isinstance(data, dict) else None


def refused(error: BaseException) -> str:
    """Words for ERROR when macOS refused the agent its folder, "" for any
    other error: a folder of the player's that macOS keeps from the builder
    is another matter."""
    named = error.filename2 or error.filename if isinstance(error, OSError) and error.errno in (errno.EACCES, errno.EPERM) else None
    return t("schedule.refused") if isinstance(named, str) and Path(named).is_relative_to(agent_path().parent) else ""


def sync(paths: Paths, enabled: bool, hour: int, minute: int) -> None:
    """Makes the agent match the settings."""
    if enabled:
        install(paths, hour, minute)
    elif agent_path().exists():
        uninstall()


def save(paths: Paths, config: configs.Config) -> None:
    """Saves CONFIG with the agent it asks for. The agent first: when macOS
    refuses it, the settings stay as they were. A setting out of range
    raises before either."""
    config.validate()
    sync(paths, config.schedule, config.schedule_hour, config.schedule_minute)
    try:
        configs.save(paths, config)
    except OSError:
        # A full disk: back to the run the settings still ask for.
        with contextlib.suppress(OSError):
            kept = configs.load(paths)
            sync(paths, kept.schedule, kept.schedule_hour, kept.schedule_minute)
        raise


def follow_app(paths: Paths, config: configs.Config) -> None:
    """The agent of CONFIG's nightly run, written again for where the app
    and its Python are now, as the app reads its settings: whatever comes of
    it, they are read. When macOS refuses it, the agent already there goes
    on as it was; with none, the run is off, and CONFIG says so."""
    try:
        install(paths, config.schedule_hour, config.schedule_minute)
    except OSError as error:
        # A full disk is so for a while: the next opening tries again.
        if installed() is None and not disks.is_full(error):
            config.schedule = False
            with contextlib.suppress(OSError):
                configs.save(paths, config)
