"""A game's pipeline archive, made for the GPUs of the iPhones it is for.

nxnative can make the pipeline bases of an NVN game's shader pairs on the Mac,
with metal-tt, one archive for each GPU architecture, and put them in its IPA
(pso/<architecture>.mtl4a). A device whose GPU has one builds no base at the
game's first start; any other builds them all then, while the player waits
("Preparing pipelines"): from 17 December 2026 to the end of the year, seven
minutes at half of these first starts on an iPhone or an iPad, and more than
fourteen at a quarter.

nxnative makes none by itself, since its commit f7e37e30 of 17 December 2026,
which turned the Metal 4 path, the only one that reads an archive, on for
every NVN game: its build script makes one for the GPUs it is given as --gpu
(docs/development.md, The pipeline archive made offline). Before, it made one
for a game whose profile turned that path on (pso_mtl4), Breath of the Wild
alone, for the profile's pso_gpu, else for g18p; the builder goes by the
profile, as decision 174 has it, when it builds from such a commit
(by_profile): a Mac that has not moved on, or one that stepped back from a
commit that does not build a game (fallback.py).

Cartouche tells its paired Mac its GPU's architecture as Metal names it
("applegpu_g19p") and the major version of its iOS (bridge.json,
BridgeDevices.swift, build_for.Device). The builder asks for the archive of
every game's IPA (Archive.ask):

- for the GPU of the model the player builds for (config.build_for), and of
  each paired iPhone on the iOS the archive is made for: an iPhone opens only
  one made for its own major version, the iOS SDK's by default
  (DM_PSO_IOS_MIN);
- for the GPUs most players have (COMMON) when the Mac knows none of theirs;
- for those the environment names instead, when it does (TOLD): Cartouche
  Cloud builds with this engine, for a player whose iPhone its Mac does not
  know, and on a disk it counts itself;
- for four GPUs at most: each adds its archive to the IPA, 700 MB for Breath
  of the Wild and gigabytes for the largest games, and minutes to a first
  build; the next ones make again only what changed.

A game that does not draw with NVN has no shader pairs: nxnative makes no
archive for it, whatever it is asked, and the IPA says which it holds (held).
A disk with no room for the archive too builds the game without it
(Archive.give_up).

metal-tt fails for a GPU it does not know, or for one it compiles too few of
a game's pipelines for, and nxnative then packs the app with no archive at
all, the other GPUs' neither. The builder then builds the game again at once
for the others (Archive.again), and leaves that GPU out of this game's builds
until Apple's tools change, a month at most (MONTH): a newer nxnative may
have written these shaders otherwise. It leaves it out of every game's, once
SEVERAL had it refused and none an archive for it. nxnative names the GPU
nowhere but in its packer's log, in the build folder (failed_for). Decision
275.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import threading
from dataclasses import dataclass, field
from datetime import date, timedelta
from pathlib import Path
from typing import TYPE_CHECKING, Callable, Iterable, Mapping

from .config import write_json
from .paths import Paths

if TYPE_CHECKING:
    from .build_for import Device
    from .engine import Engine

# nxnative's own default before f7e37e30, for a profile with pso_mtl4 on and
# no pso_gpu: the A19 and A19 Pro of the iPhone 17 family.
DEFAULT_GPU = "g18p"
# The GPUs of an archive made for iPhones the Mac does not know: the A19 of
# the iPhone 17 family and the A20 of the iPhone 18's, half of the devices
# games were played on in the second half of December 2026 (110 of 214).
COMMON = (DEFAULT_GPU, "g19p")
# The variable of the environment that names the GPUs of every archive
# ("g18p,g19p"), or that says to make none ("none").
TOLD = "CARTOUCHE_BUILDER_GPUS"
# As many as a profile's pso_gpu named at most (build_ipa.sh).
MOST = 4
# The first GPU with Metal 4, which alone reads an archive: the A14's.
FIRST = 13
PREFIX = "applegpu_"
# A GPU architecture as Metal names it, with or without its prefix, as
# CartoucheBridgeDevice.isGPUArchitecture takes it.
ARCHITECTURE = re.compile(r"(?:applegpu_)?g([0-9]{1,3})[a-z]{0,3}")
# An archive in an IPA: one file for a GPU, or several when it is big. What
# nxnative makes of players' own pipelines beside it (-prewarm-NN) is not one.
HELD = re.compile(r"Payload/[^/]+\.app/pso/(applegpu_g[0-9]{1,3}[a-z]{0,3})(?:-part-[0-9]+-of-[0-9]+)?\.mtl4a")

# In the build folder: where nxnative makes the archive, what of it goes in
# the IPA, and its packer's log (build_ipa_from_nsp.py, build_ipa.sh).
WORK, BUNDLE, LOG = Path("ipa/build/ios/pso"), Path("ipa/build/ios/pso/bundle"), Path("logs/build_ipa.log")
# What nxnative says when the archive failed as a whole (build_ipa.sh), and
# what that log says of the GPU metal-tt failed for (pso_offline.py
# compile_archive): not of a full disk, which it puts between the two.
ARCHIVE_FAILED = "pipeline archive: pso_offline.py failed"
FAILED_FOR = re.compile(r"^(?:\[[0-9:]+\] )?\[RED\] pso_offline: metal-tt failed for (applegpu_[A-Za-z0-9]+) \(exit -?[0-9]+\): ", re.MULTILINE)

# How many games have a GPU refused, and none an archive for it, before the
# builder takes metal-tt not to know it. A game whose own pipelines fail has
# its archive refused too, and costs the others nothing.
SEVERAL = 3
# How long a GPU refused is left out, in days.
MONTH = 30


def short(name: str) -> str:
    """NAME without its prefix, as nxnative's options write it ("g18p")."""
    name = name.strip()
    return name[len(PREFIX):] if name.startswith(PREFIX) else name


def is_architecture(name: object) -> bool:
    return isinstance(name, str) and len(name) <= 32 and bool(ARCHITECTURE.fullmatch(name))


def by_profile(engine_root: Path) -> bool:
    """Whether the nxnative at ENGINE_ROOT, its checkout as it is now, makes
    an archive as a game's profile says: one from before its f7e37e30, whose
    table of the players' settings has the Metal 4 path follow the profile."""
    try:
        return "DM_GAME_PSO_MTL4" in (engine_root / "dm/games/settings.tsv").read_text(encoding="utf-8", errors="replace")
    except OSError:
        return False


def profile_default(engine_root: Path, title_id: str) -> list[str]:
    """The GPUs such an nxnative makes the archive of TITLE_ID's IPA for by
    itself, as its profile in the checkout at ENGINE_ROOT says: its pso_gpu
    (one to four), else g18p, for a profile with pso_mtl4 on; none for
    another, or a game without a profile."""
    path = engine_root / "dm" / "games" / title_id.upper() / "game.tsv"
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return []
    rows: dict[str, str] = {}
    for line in lines:
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        key, _, rest = line.partition("\t")
        rows.setdefault(key.strip(), rest)
    if rows.get("pso_mtl4", "off").split("\t")[0].strip() != "on":
        return []
    named = rows.get("pso_gpu", "").split()
    if 1 <= len(named) <= MOST and all(is_architecture(name) for name in named):
        return list(dict.fromkeys(short(name) for name in named))
    return [DEFAULT_GPU]


# Why a GPU is left out, in the game's log.
WHY = {
    "ios": "on another major version of iOS than the archive's",
    "metal": "without Metal 4, which reads it",
    "refused": "metal-tt of this Xcode failed for it",
    "most": f"{MOST} GPUs already",
}
# Why an archive is for GPUs that are not the player's iPhones', or for none.
AS_TOLD = f"as {TOLD} says"
AS_COMMON = "the most common, as the Mac knows no iPhone of the player's"
AS_FULL = "the disk had no room for it"


@dataclass
class Choice:
    """The GPUs a game's archive is made for: GPUS, and ADDED, those of the
    player's iPhones among them; LEFT_OUT, those that are not, each with why
    (WHY). NAMED: nxnative is told them, the builder's choice and not its
    profile's. NONE: it is told to make no archive. REASON: why, when they
    are not the player's iPhones'."""

    gpus: list[str] = field(default_factory=list)
    added: list[str] = field(default_factory=list)
    left_out: list[tuple[str, str]] = field(default_factory=list)
    named: bool = False
    none: bool = False
    reason: str = ""

    @property
    def option(self) -> str | None:
        """--gpu for nxnative's script, or None to leave its own default."""
        if self.none:
            return "none"
        return ",".join(self.gpus) if self.gpus and (self.named or self.added) else None

    def words(self) -> str:
        """The choice, as the game's log has it, never by an iPhone's name;
        "" when nxnative's default stands and no iPhone had a say in it."""
        if self.none:
            return f"no pipeline archive: {self.reason}"
        if not (self.named or self.added or self.left_out):
            return ""
        line = f"pipeline archive for {', '.join(self.gpus) or 'no GPU'}"
        if self.added or not self.named:
            line += f": {', '.join(self.added) or 'no GPU'} for the player's iPhones"
        elif self.gpus:
            line += f": {self.reason}"
        return line + "".join(f"; {name} left out, {WHY[reason]}" for name, reason in self.left_out)

    def take(self, gpu: str, ios: int | None, sdk: int | None, refused: set[str], added: bool = True) -> None:
        """Makes the archive for GPU too, an iPhone's on the major version
        IOS of iOS (None when it is not known), unless something rules it
        out: SDK, the version the archive is made for, or REFUSED."""
        name = short(gpu)
        if name in self.gpus or any(name == left for left, _ in self.left_out):
            return
        if int(ARCHITECTURE.fullmatch(name).group(1)) < FIRST:
            self.left_out.append((name, "metal"))
        elif sdk is not None and ios is not None and ios != sdk:
            self.left_out.append((name, "ios"))
        elif name in refused:
            self.left_out.append((name, "refused"))
        elif len(self.gpus) >= MOST:
            self.left_out.append((name, "most"))
        else:
            self.gpus.append(name)
            if added:
                self.added.append(name)


def add(default: list[str], devices: Iterable["Device"], sdk: str | None, refused: set[str] = frozenset()) -> Choice:
    """The GPUs of an archive nxnative makes for DEFAULT by itself, as the
    game's profile says ([] for a game it makes none for: none), and for
    those of the paired iPhones DEVICES, with an iOS SDK of version SDK
    ("27.2"), metal-tt of these tools having failed for REFUSED."""
    choice = Choice(gpus=list(default))
    for device in devices if default else ():
        if is_architecture(device.gpu):
            choice.take(device.gpu, device.ios, _major(sdk), refused)
    return choice


def choose(model_gpu: str, devices: Iterable["Device"], sdk: str | None, refused: set[str] = frozenset()) -> Choice:
    """The GPUs of an archive nxnative makes for those it is given alone:
    MODEL_GPU, that of the model the games are built for ("" for none
    chosen), and those of the paired iPhones DEVICES, each told or its
    model's; the most common ones when none of them is known."""
    known = [(gpu, ios) for gpu, ios in ((model_gpu, None), *((device.architecture, device.ios) for device in devices)) if is_architecture(gpu)]
    if not known:
        return these(COMMON, AS_COMMON, refused)
    choice = Choice(named=True)
    for gpu, ios in known:
        choice.take(gpu, ios, _major(sdk), refused)
    return choice


def these(gpus: Iterable[str], reason: str, refused: set[str] = frozenset()) -> Choice:
    """An archive for GPUS, which are not the player's iPhones' as far as the
    Mac knows, for REASON."""
    choice = Choice(named=True, reason=reason)
    for gpu in gpus:
        choice.take(gpu, None, None, refused, added=False)
    return choice


def told(environment: Mapping[str, str] = os.environ) -> list[str] | None:
    """The GPUs the variable TOLD names, [] for "none", None when it names
    none that is a GPU."""
    words = [word.strip() for word in environment.get(TOLD, "").split(",")]
    if words == ["none"]:
        return []
    return [word for word in words if is_architecture(word)] or None


def _major(version: str | None) -> int | None:
    found = re.match(r"\s*([0-9]+)", version or "")
    return int(found.group(1)) if found else None


def held(names: Iterable[str]) -> list[str]:
    """The GPUs an IPA holds a pipeline archive for, by the NAMES of its
    files."""
    return sorted({short(found.group(1)) for name in names if (found := HELD.fullmatch(name))})


def failed_for(work: Path) -> list[str]:
    """The GPUs metal-tt failed for in the last build of the folder WORK, as
    the log of nxnative's packer has them."""
    try:
        text = (work / LOG).read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []
    return list(dict.fromkeys(short(name) for name in FAILED_FOR.findall(text)))


def weight(work: Path) -> int:
    """The bytes of the archive nxnative last made in the build folder WORK,
    which its next IPA holds beside the game's files."""
    try:
        with os.scandir(work / BUNDLE) as entries:
            return sum(entry.stat().st_size for entry in entries if entry.is_file())
    except OSError:
        return 0


class Archive:
    """The pipeline archive of one game's IPA, from the GPUs nxnative is asked
    for each time it runs (ask) to those the IPA holds (kept)."""

    def __init__(self, paths: Paths, title_id: str, toolchain: str, work: Path):
        self.paths, self.title_id, self.toolchain, self.work = paths, title_id, toolchain, work
        self.choice = Choice()
        # nxnative said that the archive failed as a whole.
        self.failed = False
        # The GPUs metal-tt failed for since this build began.
        self._refused: set[str] = set()
        self._no_room = False

    def ask(self, engine: "Engine", model_gpu: str, devices: list["Device"], sdk: Callable[[], str | None]) -> Choice:
        """The GPUs to ask the nxnative of ENGINE for, its checkout as it is
        now. SDK gives the version of the iOS SDK."""
        self.failed = False
        self.choice = self._choice(engine, model_gpu, devices, sdk)
        return self.choice

    def _choice(self, engine: "Engine", model_gpu: str, devices: list["Device"], sdk: Callable[[], str | None]) -> Choice:
        old = by_profile(engine.root)
        default = profile_default(engine.root, self.title_id) if old else []
        if not engine.supports("--gpu"):
            return Choice(gpus=default)
        named, left_out = told(), self._refused | refused(self.paths, self.toolchain, self.title_id)
        if self._no_room or named == []:
            return Choice(none=True, reason=AS_FULL if self._no_room else AS_TOLD)
        if old and not default:
            return Choice()  # not on the Metal 4 path: it would carry an archive it never reads
        if named:
            return these(named, AS_TOLD, left_out)
        return add(default, devices, sdk(), left_out) if old else choose(model_gpu, devices, sdk(), left_out)

    def read(self, message: str) -> None:
        """What nxnative says while it builds."""
        if ARCHIVE_FAILED in message:
            self.failed = True

    def again(self) -> bool:
        """Whether the game just built is built again at once: metal-tt failed
        for a GPU, which is left out from now on, and took the archive of the
        others with it. With no other, the app is what it would be again."""
        if not self.failed:
            return False
        ours = self.choice.gpus if self.choice.named else self.choice.added
        names = [name for name in failed_for(self.work) if name in ours and name not in self._refused]
        if not names:
            return False
        self._refused.update(names)
        refuse(self.paths, self.toolchain, self.title_id, names)
        return any(name not in self._refused for name in self.choice.gpus)

    def give_up(self) -> bool:
        """Whether the game, which the disk had no room for, is built once
        more without its archive, what there was of it gone: the archive
        spares a wait, the game comes first. Not when nxnative had yet to
        make any of it: the disk was full without it."""
        if self._no_room or not self.choice.gpus or not (self.work / WORK).is_dir():
            return False
        self._no_room = True
        shutil.rmtree(self.work / WORK, ignore_errors=True)
        return True

    def kept(self, gpus: list[str]) -> dict:
        """GPUS, those the IPA built holds an archive for (held), for the
        batch's status, with how many are the player's iPhones'."""
        made(self.paths, self.toolchain, gpus)
        return {"gpus": gpus, "added": sum(name in self.choice.added for name in gpus)}


# ---- What metal-tt of these tools refused, and made -------------------------

_KEEPING = threading.Lock()  # two games may build at the same time


def _file(paths: Paths) -> Path:
    return paths.root / "pipelines.json"


def _today() -> date:
    return date.today()


def _known(paths: Paths, toolchain: str) -> tuple[dict[str, dict[str, str]], set[str]]:
    """With the tools TOOLCHAIN (toolchain.identity), the GPUs metal-tt failed
    for, each with the games it failed in and the day it last did, a MONTH
    ago at most, and those it made an archive for: nothing once the tools
    changed."""
    try:
        data = json.loads(_file(paths).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}, set()
    if not isinstance(data, dict) or data.get("toolchain") != toolchain:
        return {}, set()
    first, last = (_today() - timedelta(days=MONTH)).isoformat(), _today().isoformat()
    games, done = data.get("refused"), data.get("made")
    return (
        {short(name): {title: day for title, day in days.items() if isinstance(day, str) and first <= day <= last}
         for name, days in (games.items() if isinstance(games, dict) else ()) if is_architecture(name) and isinstance(days, dict)},
        {short(name) for name in (done if isinstance(done, list) else ()) if is_architecture(name)},
    )


def _keep(paths: Paths, toolchain: str, games: dict[str, dict[str, str]], done: set[str]) -> None:
    try:
        write_json(_file(paths), {"toolchain": toolchain, "refused": {name: days for name, days in games.items() if days}, "made": sorted(done)})
    except OSError:
        pass  # a full disk: what is not kept is asked for again, and stops no build


def refused(paths: Paths, toolchain: str, title_id: str) -> set[str]:
    """The GPUs to leave out of the archive of TITLE_ID's game: those
    metal-tt of TOOLCHAIN failed for in it, and those it does not know."""
    games, done = _known(paths, toolchain)
    return {name for name, days in games.items() if title_id in days or len(days) >= SEVERAL and name not in done}


def refuse(paths: Paths, toolchain: str, title_id: str, names: Iterable[str]) -> None:
    """Keeps that metal-tt of TOOLCHAIN failed for NAMES in TITLE_ID's game."""
    with _KEEPING:
        games, done = _known(paths, toolchain)
        for name in names:
            if is_architecture(name):
                games.setdefault(short(name), {})[title_id] = _today().isoformat()
        _keep(paths, toolchain, games, done)


def made(paths: Paths, toolchain: str, names: Iterable[str]) -> None:
    """Keeps that metal-tt of TOOLCHAIN made an archive for NAMES."""
    with _KEEPING:
        games, done = _known(paths, toolchain)
        more = {short(name) for name in names if is_architecture(name)} - done
        if more:
            _keep(paths, toolchain, games, done | more)
