"""A mod's code, prepared for the game's app on this Mac.

A mod that changes a game's code keeps, beside its romfs folder, an exefs
folder of code plugins, subsdk<N>. nxnative's Mac host runs them once its
scripts/prepare_mod.py rewrote them into the mod's exefs/nxnative/, with
nxnative's rewriter (dm/tools/patch_nso.py and the patches of particular
builds, dm/games/*/patches.py), whose output the host of the game's app
reads: so they are rewritten with the rewriter of the nxnative commit that
built the game's app, as its Info.plist names it (DMCommit), which the app
gives here. That rewriter is taken out of the builder's checkout of nxnative
into a folder of its own (git archive), whatever commit the checkout is at,
so that a batch moving the checkout meanwhile changes nothing of it; a commit
the checkout does not know, a fork's or a newer one, leaves the checkout's
own (matched false). The script leaves the game's profile out (DM_GAME): a
game's build rows never reach a plugin.

What the script says goes to stderr, for the app to keep; why it failed is
the answer's message, the mod's folder named by its name alone and the
player's home folder as ~ (launcher/Sources/CartoucheModCode.swift).
"""

from __future__ import annotations

import os
import re
import subprocess
import tarfile
import tempfile
from dataclasses import dataclass
from pathlib import Path

from . import toolchain
from .engine import Engine
from .i18n import t
from .paths import Paths

SCRIPT = "scripts/prepare_mod.py"
# What the rewriter is made of, in a commit of nxnative: the script, the
# rewriter and the patches of the builds it knows, which import nothing else.
REWRITER = (SCRIPT, "dm/tools", ":(glob)dm/games/*/patches.py")
PREPARED = re.compile(r"^prepared (\d+) plugin", re.MULTILINE)
RED = "[RED]"
FAILED_COMMAND = re.compile(r"returned non-zero exit status")
PYTHON_ERROR = re.compile(r"^\w*(?:Error|Exception)\b.*\S")
TIMEOUT = 1800


class NotReady(Exception):
    """nxnative's checkout, or its Python environment, is not on this Mac
    yet: the builder sets them up."""


class Failed(Exception):
    """nxnative's script could not prepare the mod's code: why, in its words."""


@dataclass
class Prepared:
    plugins: int
    nxnative: str  # the commit whose rewriter prepared it, 12 characters
    matched: bool  # whether that is the commit that built the game's app


def prepare(paths: Paths, engine: Engine, mod: Path, build: str | None, log=print) -> Prepared:
    """Rewrites the code plugins of the mod in MOD for the game's app that
    nxnative's commit BUILD made (its DMCommit, None when it says none)."""
    if not (mod / "exefs").is_dir():
        raise Failed(t("modcode.no_code"))
    if not engine.present or not toolchain.python_ready(paths, engine.requirements):
        raise NotReady(t("modcode.not_ready"))
    commit = engine.resolve(build) if build else None
    matched = commit is not None
    commit = commit or engine.head()
    if not commit:
        raise NotReady(t("modcode.not_ready"))
    paths.root.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="mod-code-", dir=paths.root) as folder:
        rewriter = Path(folder) / "nxnative"
        archive = Path(folder) / "rewriter.tar"
        engine.git("archive", "--format=tar", f"--output={archive}", commit, "--", *REWRITER, timeout=TIMEOUT)
        with tarfile.open(archive) as tar:
            tar.extractall(rewriter, filter="data")
        env = toolchain.environment(paths)
        env.pop("DM_GAME", None)
        env.pop("DM_GAMES_DIR", None)
        try:
            done = subprocess.run([str(toolchain.venv_python(paths)), str(rewriter / SCRIPT), str(mod)], cwd=folder, env=env,
                                  capture_output=True, text=True, errors="replace", timeout=TIMEOUT)
        except subprocess.TimeoutExpired as error:
            raise Failed(t("modcode.timeout", minutes=TIMEOUT // 60)) from error
        said = scrub(done.stdout + done.stderr, mod, rewriter)
        if said.strip():
            log(said.rstrip())
        if done.returncode != 0:
            raise Failed(t("modcode.failed", error=why(said) or done.returncode))
    found = PREPARED.search(done.stdout)
    return Prepared(int(found.group(1)) if found else 0, commit[:12], matched)


def scrub(text: str, mod: Path, rewriter: Path) -> str:
    """TEXT with the mod's folder named by its name, the rewriter's by
    nxnative's and the player's home folder as ~: no path of the Mac's."""
    for path, shown in ((rewriter, "nxnative"), (mod, mod.name)):
        for form in {str(path), os.path.realpath(path)}:
            text = text.replace(form, shown)
    home = str(Path.home())
    if len(home) > 1:
        text = text.replace(home, "~")
    return text


def why(said: str) -> str:
    """Why the script failed, from what it SAID: its last [RED] line, or,
    when that only says that the rewriter failed, the rewriter's last error."""
    lines = [line.strip() for line in said.splitlines() if line.strip()]
    reds = [index for index, line in enumerate(lines) if line.startswith(RED)]
    if not reds:
        return lines[-1] if lines else ""
    last = reds[-1]
    red = lines[last][len(RED):].strip()
    if not FAILED_COMMAND.search(red):
        return red
    before = lines[:last]
    for line in reversed(before):
        if line.startswith(RED):
            return line[len(RED):].strip()
        if PYTHON_ERROR.match(line):
            return line
    return before[-1] if before else red
