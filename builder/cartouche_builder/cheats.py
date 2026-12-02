"""A game's cheats made for the build of it installed on this Mac, from the
file of another build (decision 215).

A cheat file is made for one build of a game: `<build ID>.txt` names offsets
in its code, which each update moves. nxnative's scripts/cheat_anchor.py
carries cheats from one build to another (its docs/development.md, "Cheats
that survive game updates"): `import` turns the file of a build into a
source that describes each address by the game's own code,
`<name>.cheats.toml`, reading that build's code; `compile` makes the source
into the `<build ID>.txt` of another build, and its `<build ID>.meta.tsv`,
reading that build's code. A file compiled from a source that is in the
folder is compiled again from it, with the code of the new build alone.

The code it reads is a build's ExeFS/main, the game's main module, whose
build ID names the file. The builder looks for it in what it has of the
game, as nxnative does when it looks up a build (build_ipa_from_nsp.py,
same_build):

- the files a build of it kept extracted, extract/v<version>/ExeFS/main in
  its build folder;
- a dump of it in the sources folder, as a folder or a ZIP: base/exefs/main,
  updates/<version>/exefs/main, or exefs/main;
- its packages there, an NSP or an XCI, whose ExeFS nxnative's nx_extract
  writes with the player's prod.keys, for the base game alone and with each
  of its updates, without the game's files (--manifest).

A NUP, and packages compressed as an NSZ or an XCZ, are not read: nxnative
unpacks them first, as big as the game. The code read is put in a folder of
the builder's own, on this Mac, and gone once the cheats are made; only the
cheat files go to the game's folder: the source, `<build ID>.cheats.toml`
named after the build it was imported from, and the new build's file and
meta file. The ticks and the values typed for the old build go with them,
by the cheats' names, when the new build has none yet.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path

from . import batch, library, shares, titles, toolchain
from .i18n import t

SCRIPT = "scripts/cheat_anchor.py"
BUILD = re.compile(r"[0-9A-F]{16}")
# An NSO's header: its magic, and its module's build ID at 0x40, whose first
# 8 bytes name its cheat file.
NSO_MAGIC = b"NSO0"
BUILD_AT = 0x40
# The first line of the meta file of a compiled file (cheat_anchor.py,
# META_FIRST): the source it was compiled from.
META_FIRST = re.compile(r"# cheat_anchor\.py: compiled from (.*) for build ([0-9A-F]{16}) on ")
# The last line of cheat_anchor.py's report of a compile.
COMPILED = re.compile(r": (\d+) entries compiled, (\d+) cheats skipped")
# Where a dump keeps its code: base/exefs/main, updates/<version>/exefs/main,
# or exefs/main, in any letter case.
DUMP_MAIN = re.compile(r"(?:^|/)(?:base/|updates/\d+/)?exefs/main$", re.IGNORECASE)
READABLE = (".nsp", ".xci")
# nx_extract's exit code for a base game that cannot be read without its
# update (a sparse base program): that build is the update's alone.
SPARSE = 4
SCRIPT_TIMEOUT = 1800
EXTRACT_TIMEOUT = 1800


class Unasked(ValueError):
    """What the app asked is not a game's two builds and the file of one."""


class Failed(batch.Blocked):
    """cheat_anchor.py did not make them: its own words, without a path."""


def build_of(main: Path) -> str | None:
    """The build of the NSO at MAIN, as nxnative names its cheat file: the
    first 16 hexadecimal digits of its build ID; None for a file that is not
    an NSO."""
    try:
        with main.open("rb") as file:
            head = file.read(BUILD_AT + 8)
    except OSError:
        return None
    if len(head) < BUILD_AT + 8 or head[:4] != NSO_MAGIC:
        return None
    return head[BUILD_AT:BUILD_AT + 8].hex().upper()


def file_of(folder: Path, build: str, suffix: str = ".txt") -> Path | None:
    """The file of BUILD in FOLDER, its name in any letter case."""
    wanted = (build + suffix).upper()
    try:
        return next((path for path in folder.iterdir() if path.name.upper() == wanted and path.is_file()), None)
    except OSError:
        return None


def source_of(folder: Path, build: str) -> Path | None:
    """The source in FOLDER that the file of BUILD was compiled from, when
    its meta file names one that is there."""
    meta = file_of(folder, build, ".meta.tsv")
    if meta is None:
        return None
    try:
        first = meta.read_text(encoding="utf-8", errors="replace").split("\n", 1)[0]
    except OSError:
        return None
    match = META_FIRST.match(first.rstrip("\r"))
    if not match:
        return None
    name = match.group(1).strip()
    if "/" in name or not name.endswith(".cheats.toml"):
        return None
    source = folder / name
    return source if source.is_file() else None


def carry(ctx: batch.Context, title_id: str, folder: Path, build: str, old: str, log=None) -> dict:
    """Makes the cheats of build OLD of the game of TITLE_ID, in FOLDER, its
    cheats folder, for BUILD, the one installed on this Mac: compiled again
    from their source when it is in FOLDER, or else imported from OLD's file
    first. The ticks and values of OLD go with them. LOG hears how far it is."""
    say = log or (lambda message: None)
    title_id, build, old = title_id.upper(), build.upper(), old.upper()
    if not titles.is_title_id(title_id) or not BUILD.fullmatch(build) or not BUILD.fullmatch(old) or build == old:
        raise Unasked(f"not a game's two builds: {title_id} {build} {old}")
    if not folder.is_dir():
        raise Unasked(f"no such folder: {folder}")
    text = file_of(folder, old)
    if text is None:
        raise Unasked(f"no cheat file of build {old}")
    if file_of(folder, build) is not None:
        raise batch.Blocked(t("cheats.exists"))
    script = ctx.engine.root / SCRIPT
    if not script.is_file():
        raise batch.Blocked(t("cheats.no_script"))
    python = toolchain.venv_python(ctx.paths)
    if not python.exists():
        raise batch.Blocked(t("cheats.no_python"))
    source = source_of(folder, old)
    wanted = {build} if source is not None else {build, old}
    began = time.monotonic()
    ctx.paths.root.mkdir(parents=True, exist_ok=True)
    # The engine's checkout does not move under the script: not while a batch runs.
    with batch.batch_lock(ctx.paths), tempfile.TemporaryDirectory(prefix="cheats-", dir=ctx.paths.root) as scratch:
        mains = find_code(ctx, title_id, wanted, Path(scratch), say)
        for missing in (build, old):
            if missing in wanted and missing not in mains:
                raise batch.Blocked(t("cheats.no_code_installed") if missing == build else t("cheats.no_code_old"))
        env = toolchain.environment(ctx.paths)
        roots = [Path(scratch), folder, ctx.config.path("sources") or Path("/"), ctx.paths.root, ctx.engine.root, Path.home()]
        imported = source is None
        if source is None:
            source = folder / f"{old}.cheats.toml"
            say(t("cheats.importing"))
            _run([str(python), "-u", str(script), "import", str(text), "--nso", str(mains[old]), "-o", str(source), "--force"],
                 ctx.engine.root, env, roots)
        say(t("cheats.compiling"))
        report = _run([str(python), "-u", str(script), "compile", str(source), "--nso", str(mains[build]), "-o", str(folder)],
                      ctx.engine.root, env, roots)
    if file_of(folder, build) is None:
        raise Failed(t("cheats.failed", why=t("cheats.not_written")))
    carried = _carry_states(folder, old, build)
    compiled = COMPILED.search(report)
    # What the page and the app's log say of it: counts and the time, never a cheat's name or a path.
    return {"build": build, "old": old, "source": source.name, "imported": imported,
            "compiled": int(compiled.group(1)) if compiled else None, "skipped": int(compiled.group(2)) if compiled else None,
            "ticks": carried, "seconds": round(time.monotonic() - began, 1)}


def _run(args: list[str], cwd: Path, env: dict[str, str], roots: list[Path]) -> str:
    """Runs cheat_anchor.py: its report, when it made what it was asked
    (0, or 2 for a cheat it left out or kept bound to one build); otherwise
    Failed, with its own words, a path in them replaced by its file's name.
    What it said goes to stderr, for the app's log."""
    try:
        done = subprocess.run(args, cwd=cwd, env=env, capture_output=True, text=True, timeout=SCRIPT_TIMEOUT)
    except subprocess.TimeoutExpired as error:
        raise Failed(t("cheats.failed", why=t("cheats.too_long"))) from error
    said = (done.stdout + done.stderr).strip()
    if said:
        print(_without_paths(said, roots), file=sys.stderr, flush=True)
    if done.returncode in (0, 2):
        return done.stdout
    red = [line[6:] for line in done.stderr.splitlines() if line.startswith("[RED] ")]
    why = red[-1] if red else (said.splitlines()[-1] if said else f"exit {done.returncode}")
    raise Failed(t("cheats.failed", why=_without_paths(why, roots)))


def _without_paths(text: str, roots: list[Path]) -> str:
    """TEXT, each path in it replaced by its file's name: a report holds none.
    A path under one of ROOTS may hold spaces (a game's folder in the sources
    folder); any other ends at the first. A root is taken out as the script
    may name it too, resolved: /private/var/folders/… for a Mac's
    /var/folders/…, which would otherwise leave "/private" behind."""
    names = {str(root) for root in roots} | {str(root.resolve()) for root in roots if root.is_absolute()}
    for root in sorted(names - {"", "/", "."}, key=len, reverse=True):
        # A folder's name may hold a space, never one before another path.
        text = re.sub(re.escape(root) + r"(?:/(?:[^/\s]| (?!/))*)*/", "", text)
    return re.sub(r"(?:/[^\s/:'\"()]+)+/([^\s/:'\"()]+)", r"\1", text)


def _carry_states(folder: Path, old: str, build: str) -> int:
    """The ticks and values of OLD's cheats, by their names, as BUILD's, when
    it has none yet: those nxnative reads (.enabled), the values typed
    (.values) and the ticks an iPhone keeps off for the player's Mac (.kept,
    CartoucheCheats.keptStates). How many cheats are ticked."""
    ticked: set[str] = set()
    for suffix in (".enabled", ".values", ".kept"):
        source, target = file_of(folder, old, suffix), file_of(folder, build, suffix)
        if source is None or target is not None:
            continue
        shutil.copyfile(source, folder / f"{build}{suffix}")
        if suffix != ".values":
            ticked |= {line.strip() for line in source.read_text(encoding="utf-8", errors="replace").splitlines() if line.strip()}
    return len(ticked)


# ---- The game's code ------------------------------------------------------------

def find_code(ctx: batch.Context, title_id: str, wanted: set[str], scratch: Path, say=lambda message: None) -> dict[str, Path]:
    """The ExeFS/main of each build of WANTED that the builder finds of the
    game, by build: what its build folder kept, then its dump or packages in
    the sources folder, read into SCRATCH."""
    found: dict[str, Path] = {}

    def take(main: Path) -> bool:
        build = build_of(main)
        if build in wanted and build not in found:
            found[build] = main
        return wanted <= found.keys()

    extract = ctx.workspace.build_folder(title_id) / "extract"
    if extract.is_dir():
        for main in sorted(extract.glob("v*/ExeFS/main")):
            if take(main):
                return found
    sources = ctx.config.path("sources")
    if sources is None:
        return found
    shares.reconnect([sources], ctx.config.shares)
    if not sources.is_dir():
        return found
    keys = ctx.config.path("keys")
    games = [game for game in library.discover(sources, {}, keys=keys, cache=ctx.paths.identified).games if game.title_id == title_id]
    for game in games:
        if game.kind == "dump":
            for main in sorted(path for path in game.folder.rglob("*") if DUMP_MAIN.search(path.relative_to(game.folder).as_posix())):
                if take(main):
                    return found
        elif game.kind == "zip":
            for main in _zip_mains(game, scratch / f"zip-{len(found)}"):
                if take(main):
                    return found
        elif game.kind == "packages":
            if keys is None or not keys.is_file():
                raise batch.Blocked(t("batch.needs_keys"))
            say(t("cheats.reading_packages"))
            for main in _package_mains(ctx, game, keys, scratch, wanted - found.keys()):
                if take(main):
                    return found
    return found


def _zip_mains(game: library.Game, folder: Path) -> list[Path]:
    """The code of each version of a dump in a ZIP, read out into FOLDER."""
    mains = []
    prefix = game.zip_root.rstrip("/") + "/" if game.zip_root else ""
    with zipfile.ZipFile(game.inputs[0]) as archive:
        for index, name in enumerate(sorted(archive.namelist())):
            if not name.startswith(prefix) or library.mac_metadata(name) or not DUMP_MAIN.search(name[len(prefix):]):
                continue
            target = folder / str(index) / "main"
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(name) as member, target.open("wb") as out:
                shutil.copyfileobj(member, out)
            mains.append(target)
    return mains


def _package_mains(ctx: batch.Context, game: library.Game, keys: Path, scratch: Path, wanted: set[str]):
    """The code of the game's base alone and with each of its updates, the
    newest first, written by nx_extract into SCRATCH: one at a time, as long
    as one of WANTED is missing."""
    nx = ctx.engine.root / toolchain.NATIVE_NX_EXTRACT
    packages = [path for path in game.inputs if path.suffix.lower() in READABLE and not path.name.startswith("._")]
    if not nx.is_file() or not packages:
        return
    env = toolchain.environment(ctx.paths)
    base, updates = _contents(nx, keys, packages, game.title_id, env, scratch)
    if base is None:
        return
    for index, update in enumerate([path for _, path in sorted(updates, reverse=True)] + [None]):
        out = scratch / f"code-{index}"
        try:
            done = subprocess.run([str(nx), str(keys), str(base), str(update) if update else "-", str(out), "--manifest",
                                   "--app", game.title_id.lower()],
                                  env=env, capture_output=True, text=True, timeout=EXTRACT_TIMEOUT)
        except subprocess.TimeoutExpired:
            continue
        main = out / "ExeFS" / "main"
        if done.returncode == 0 and main.is_file():
            yield main
        elif not (update is None and done.returncode == SPARSE):
            print(_without_paths(done.stderr.strip()[-2000:], [scratch, game.folder, Path.home()]), file=sys.stderr, flush=True)
        # Only the code stays: its RomFS's modules go.
        shutil.rmtree(out / "romfs_nro", ignore_errors=True)


def _contents(nx: Path, keys: Path, packages: list[Path], title_id: str, env: dict[str, str], scratch: Path):
    """The game's base package and its updates, by what their content metas
    say (nx_extract --contents), never by their names: (base, [(version,
    update)])."""
    try:
        done = subprocess.run([str(nx), str(keys), "--contents", *map(str, packages)], env=env, capture_output=True, text=True,
                              timeout=EXTRACT_TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, []
    application, patch = int(title_id, 16), int(title_id, 16) | 0x800
    base, updates, current = None, [], None
    for line in done.stdout.splitlines():
        if match := re.match(r"package (\d+) ", line):
            index = int(match.group(1))
            current = packages[index] if index < len(packages) else None
        elif current is not None and (match := re.match(r"content (\w+) ([0-9a-fA-F]{16}) (\d+)$", line)):
            kind, title, version = match.group(1), int(match.group(2), 16), int(match.group(3))
            if kind == "Application" and title == application and base is None:
                base = current
            elif kind == "Patch" and title == patch:
                updates.append((version, current))
    return base, updates
