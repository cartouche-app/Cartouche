#!/usr/bin/env python3
"""A simulated nxnative: the scripts/build_ipa_from_nsp.py of a checkout that
builds nothing, for Cartouche Builder's end-to-end tests (test_end_to_end.py,
world.py). No game is involved: what it reads are the tests' files of a few
bytes, and the IPA it writes holds no game.

It is what Cartouche Builder sees of nxnative, as nxnative's front-end page
describes it (docs/frontends.md) and its script does it (seedds/nxnative
547c5db6, 12 November 2026):

- its options, every one of the real script's: one it does not take ends it
  with its usage on stderr, no JSON event, and exit code 2;
- with --progress json, one JSON object per line on stdout (stage, step,
  progress, stage_end, shaders_stale, game, say), each with its time "t";
- its exit code: 0 for a finished build, 1 for an error, said last as a
  message starting with "[RED] " (an unexpected one also prints its
  traceback on stderr), 130 when interrupted (SIGINT), 143 for SIGTERM and
  129 for SIGHUP, the tool it runs stopped with it;
- what it reads, as nxnative reads it: a folder of one game's packages (the
  base game, its update, its DLC; prod.keys needed), a dump
  (base/exefs/main.npdm, updates/<version>/, dlc/), or a NUP, the file or a
  folder holding it, or several, one game's (from seedds/nxnative a4a3c237,
  28 December 2026);
- what it refuses of a folder of packages, before anything else is said
  (seedds/nxnative 26a80504, 27 December 2026): each file it leaves out, and
  why, on a line of its own ("skipping an empty file: ...", "[RED] skipping
  ...: its content meta could not be read: ..."), which are all of them with
  prod.keys that are not the console's; then a folder without a game, without
  its base game, or with several games, and packages that prod.keys do not
  open;
- what it checks before it builds, saying first its work folder: this
  Mac's tools ("tools not found: ..."), then, once it said the base game it
  takes ("base: ..."), the room on the build folder's disk (the
  game's size and some slack: "less than N GB free on the volume of ..."),
  and the files of a NUP or a dump, whose .zs files must be zstd streams
  ("v131072: 3 file(s) whose bytes do not start as their names promise ...",
  as Ocarina of Time's update on a player's NUP), and a NUP's size;
- its build folder (--work-dir, used as given): logs/, the extracted files in
  extract/ (removed after the IPA with --no-keep-extracted), a shader cache
  per translation chain (shaders/b-<chain>: a new chain rebuilds them, which
  shaders_stale says), the app's icon, and for the tests its process number
  (nxnative.pid);
- the IPA at -o, or without it beside the build folder, under the name of
  the profile's ipa, else of the game's name's ASCII words ("PaperLantern.ipa",
  its ipa_name), written whole under another name then renamed: an app of
  Payload/<name>.app whose Info.plist names the game (DMTitleID, its version,
  its bundle ID org.nxnative.<title ID>) and the build (DMCommit, "+dirty"
  for a checkout with changes, DMChain, DMLanguage), with the settings list
  dm/launcher.json, and sim/inputs.json: every file it was given, by name,
  size and SHA-256, for the tests to see what reached nxnative;
- with --platform mac-app, the game's Mac app at -o instead, which must end
  in .app (without it, beside the build folder, "<game name>.app") (stages "Mac shaders", "Mac host" and "Mac app" in place of the
  iOS shaders, the app build and the IPA pack; the extracted files kept
  whatever it is asked, the app being made of clones of them; the Mac
  shaders' cache in mac-shaders/b-<chain>): written as
  nxnative's packer (dm/mac/pack_app.py) writes it, under <app>.partial,
  then in place of the app there, its reuse key in <app>.key; its
  Contents/Info.plist says what an IPA's says (DMTitleID, DMCommit, DMChain,
  DMLanguage, the version, the bundle ID, CFBundleName) and DMSaveSyncChoice,
  its launcher and host in Contents/MacOS (nxnative, a script that runs
  as nxnative's launcher does as far as the builder sees it, LAUNCHER, and
  dmhost), the game's files in Contents/Resources/romfs, sim/inputs.json
  and sim/args.json in Contents/Resources.

What breaks, breaks as with nxnative. The checkout's own commits can break
the app build (a file BROKEN at its root: every game's, or those whose title
IDs it lists, as nxnative's main did on 11 November 2026, "_probe_atrace");
the game's files can be damaged. The rest comes from the tests' scenario,
the JSON file NXSIM_SCENARIO names, read at each build:

  {"slow": {ID: seconds},   the iOS shaders take that long, with a tool of
                            their own running meanwhile (its pid in the build
                            folder's tool.pid)
   "crash": [ID],           an exception of the script's own (KeyError)
   "killed": [ID],          killed by the system (SIGKILL) at the shaders
   "app_build": [ID],       the iOS app does not link, at any commit
   "quiet": {ID: seconds},  the app build takes that long without a word,
                            as Xcode compiling
   "no_ipa": [ID],          ends well without an IPA
   "mac_slow": {ID: seconds},
                            the Mac shaders take that long, with a tool of
                            their own running meanwhile (tool.pid)
   "mac_host": [ID],        the Mac host does not build (clang)
   "mac_room": [ID],        the Mac app's packer finds no room for a copy of
                            the game's files, as on a disk where it cannot
                            clone them
   "ipa_bytes": {ID: n},    an IPA of about n bytes
   "metal": {ID: "26.4"},   this Mac's Metal compiler is that Xcode's, older
                            than nxnative's minimum (Xcode 27.0's; it tested
                            the shaders with Xcode 27.2's): refused after the
                            check of the files, unless --allow-other-metal, as
                            nxnative does from 15 December 2026 (696b723)
   "refused": [option],     options this nxnative does not take, as one
                            from before or after them ("-l")
   "old_keys": [ID],        packages that need a key of firmware 21.0.0
                            (NEW_KEY), which the tests' prod.keys do not hold:
                            refused until a test adds it to them
   "no_ticket": [ID],       a package with a key of its own and no ticket
   "arm32": [ID],           a 32-bit program, which nxnative does not build;
                            or {ID: "v65536 1.1.0"}, at the versions before
                            that one, which the game's profile registers
   "tools": {ID: "zstd"},   a tool of this Mac's that nxnative checks is not
                            there, once it said its work folder
   "slack_gb": n}           nxnative's room on top of the game's size (6 GB
                            in nxnative; 0 here, for the test machines), or
                            {ID: n}

ID is a game's title ID, or "*" for every game. It finds the title IDs of
packages named without them as nxnative does, in their tickets, or in their
NCAs' headers decrypted with prod.keys' header key, with the builder's own
AES (cartouche_builder/identify.py, checked against FIPS 197 by
test_identify.py), from the folder NXSIM_BUILDER names.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import plistlib
import re
import shlex
import shutil
import signal
import struct
import subprocess
import sys
import threading
import time
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
PACKAGES = (".nsp", ".xci", ".nsz", ".xcz")
NEW_KEY = "key_area_key_application_14"  # the one firmware 21.0.0 brought (the scenario's "old_keys")
ZSTD = b"\x28\xb5\x2f\xfd"
LANGUAGES = ("ja", "en-US", "en", "fr", "de", "it", "es", "zh-Hans", "ko", "nl", "pt", "ru", "zh-Hant", "en-GB", "fr-CA", "es-419", "pt-BR")
NUP_SUPER = struct.Struct("<4sHHQQ32sQQII16s32s")
NUP_TOC = struct.Struct("<4sIQQQQQ")
NUP_PACKAGE = struct.Struct("<QIIIIBBHIQI20x")
NUP_FOLDER = struct.Struct("<IIIIQ")
NUP_FILE = struct.Struct("<IIQQQ32sBBH12x")


class BuildError(Exception):
    """An error the build says as its last message, exit code 1."""


class Stopped(BaseException):
    def __init__(self, sig: int):
        super().__init__(sig)
        self.sig = sig


# ---- The events -------------------------------------------------------------------


class Progress:
    """nxnative's PROG in json mode: the stages, numbered k of n."""

    def __init__(self, mode: str):
        self.mode = mode
        self.k = self.n = 0
        self.current: str | None = None
        self.started = 0.0
        self.lock = threading.RLock()

    def _json(self, fields: dict) -> None:
        if self.mode != "json":
            return
        fields.setdefault("t", round(time.time(), 3))
        sys.stdout.write(json.dumps(fields) + "\n")
        sys.stdout.flush()

    def plan(self, n: int) -> None:
        self.k, self.n = 0, n

    def add(self, n: int) -> None:
        self.n += n

    def stage(self, name: str, step: str = "") -> None:
        with self.lock:
            self.end()
            self.k += 1
            self.current, self.started = name, time.time()
            self._json({"ev": "stage", "k": self.k, "n": self.n, "name": name, "step": step})

    def step(self, step: str) -> None:
        with self.lock:
            self._json({"ev": "step", "k": self.k, "name": self.current, "step": step})

    def set(self, done, total, unit: str = "", note: str = "") -> None:
        with self.lock:
            frac = min(done / total, 0.99) if total else None
            elapsed = time.time() - self.started
            eta = round(elapsed / frac - elapsed, 1) if frac else None
            self._json({"ev": "progress", "k": self.k, "name": self.current, "step": "", "done": done, "total": total, "unit": unit,
                        "est": False, "note": note, "frac": frac, "eta": eta, "elapsed": round(elapsed, 3)})

    def end(self, summary: str = "", ok: bool = True, warn: bool = False) -> None:
        with self.lock:
            if self.current is None:
                return
            fields = {"ev": "stage_end", "k": self.k, "name": self.current, "ok": ok, "summary": summary, "elapsed": round(time.time() - self.started, 3)}
            if warn:
                fields["warn"] = True
            self._json(fields)
            self.current = None

    def event(self, ev: str, **fields) -> None:
        self._json({"ev": ev, **fields})

    def say(self, message: str) -> None:
        self._json({"ev": "say", "msg": message})
        if self.mode != "json":
            print(message, flush=True)


PROG = Progress("off")


def say(message: str) -> None:
    PROG.say(f"[{time.strftime('%H:%M:%S')}] {message}")


# ---- The options --------------------------------------------------------------------


def parse_args(argv: list[str], refused: set[str] = frozenset()) -> argparse.Namespace:
    """nxnative's options, every one of them, as of 547c5db6, but those
    REFUSED: argparse ends on them, its usage on stderr, exit code 2."""
    parser = argparse.ArgumentParser(prog="build_ipa_from_nsp.py", description="Build an IPA from one game's NSPs, dump or NUP (simulated).")

    class Options:
        @staticmethod
        def add_argument(*names, **options):
            if not set(names) & refused:
                parser.add_argument(*names, **options)

    ap = Options()
    ap.add_argument("nsp_dir", nargs="?")
    ap.add_argument("-k", "--keys")
    ap.add_argument("--title-id")
    ap.add_argument("-p", "--package")
    ap.add_argument("-o", "--out")
    ap.add_argument("--app-name")
    ap.add_argument("--bundle-id")
    ap.add_argument("--romfs", choices=("bundle", "separate"))
    ap.add_argument("--shader-files", action=argparse.BooleanOptionalAction)
    ap.add_argument("--prepare-xcode", action="store_true")
    ap.add_argument("--platform", choices=("ios", "mac", "mac-app"))
    ap.add_argument("--icon")
    ap.add_argument("--fallback-icon")
    ap.add_argument("--mac-sign")
    ap.add_argument("--team-id")
    ap.add_argument("--xcode-workspace")
    ap.add_argument("-l", "--language")
    ap.add_argument("--keep-extracted", action=argparse.BooleanOptionalAction)
    ap.add_argument("--work-dir")
    ap.add_argument("--env-file")
    ap.add_argument("--gpu")
    ap.add_argument("--seen-shaders", action=argparse.BooleanOptionalAction)
    ap.add_argument("--show-fps", action=argparse.BooleanOptionalAction)
    ap.add_argument("--motion", action=argparse.BooleanOptionalAction)
    ap.add_argument("--survey-only", action="store_true")
    ap.add_argument("--program", type=int, default=None)
    ap.add_argument("--allow-damaged", action="store_true")
    ap.add_argument("--allow-shader-regressions", action="store_true")
    ap.add_argument("--allow-other-metal", action="store_true")
    ap.add_argument("--profile-out")
    ap.add_argument("--provisional", action="store_true")
    ap.add_argument("--no-heap-check", action="store_true")
    ap.add_argument("--progress", choices=("auto", "bar", "lines", "json", "off"))
    return parser.parse_args(argv)


# ---- What the tests ask of it -------------------------------------------------------


def scenario() -> dict:
    path = os.environ.get("NXSIM_SCENARIO")
    if not path:
        return {}
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def asked(plan: dict, key: str, title_id: str):
    """What the scenario's KEY says of TITLE_ID: its value, True for a list
    that names it, None when it does not."""
    value = plan.get(key)
    if isinstance(value, dict):
        return value.get(title_id, value.get("*"))
    if isinstance(value, list):
        return True if title_id in value or "*" in value else None
    return None


# ---- The game's files -----------------------------------------------------------------


class Family:
    """One game's files: its title ID, the versions packed (the base game
    and its newest update), its DLC, and every file given."""

    def __init__(self, title_id: str, kind: str):
        self.title_id = title_id
        self.kind = kind  # "packages", "dump" or "nup"
        self.version = 0  # the newest version given, packed into the IPA
        self.dlc: list[str] = []
        self.files: list[Path] = []
        self.name = ""  # the game's name, as its files say it
        self.contents: dict[str, dict[str, bytes]] = {}  # a dump's or a NUP's files, by version


def builders_identify():
    """The builder's reader of packages, for its AES (None without one)."""
    builder = os.environ.get("NXSIM_BUILDER")
    if not builder:
        return None
    if builder not in sys.path:
        sys.path.insert(0, builder)
    from cartouche_builder import identify  # noqa: PLC0415 - the builder's AES, for the NCAs' headers

    return identify


def unreadable(path: Path, keys: Path) -> str | None:
    """Why nx_extract cannot read a package's content metas (--contents), in
    its words and LibHac's: an NSP cut short, or NCAs whose headers the
    header key of prod.keys does not open. None when it can."""
    identify = builders_identify()
    if identify is None:
        return None
    again = "copy or download the complete package again"
    key = identify.header_key(keys) or bytes(32)
    with open(path, "rb") as f:
        if f.read(4) == b"PFS0":
            try:
                files = identify._partition(f, 0, b"PFS0", 0x18)
            except identify.Unreadable:
                return f"{path.name}: invalid PFS0 file-name table size; {again}"
            size = path.stat().st_size
            for index, (_, start, length) in enumerate(files):
                if start + length > size:
                    data = min(start for _, start, _ in files)
                    return (f"{path.name}: PFS0 entry {index} lies outside the package payload (offset {start - data}, size {length}, "
                            f"available {max(0, size - data)}); {again}")
        else:
            files = identify._secure_partition(f)
        for name, start, length in files:
            if not name.lower().endswith(".nca") or length < 0x400:
                continue
            f.seek(start + 0x200)
            if identify.xts_decrypt(key[:16], key[16:], identify.nintendo_tweak(1), f.read(0x200))[:4] != b"NCA3":
                return "Unable to decrypt NCA header. The file is not an NCA file or the header key is incorrect"
    return None


def title_ids_of(path: Path, keys: Path | None) -> list[str]:
    """The titles a package holds, as nxnative reads its content metas: by
    the name's tag, its ticket, or its NCAs with the keys."""
    named = re.findall(r"\[([0-9A-Fa-f]{16})\]", path.name)
    if named:
        return [named[0].upper()]
    identify = builders_identify()
    if identify is not None:
        try:
            return identify.Reader(keys).ids(path)
        except identify.Unreadable as error:
            raise BuildError(f"the packages' content metas could not be read ({path.name}: {error})") from error
    raise BuildError(f"{path.name}: no content meta readable without the keys")


def base_of(title_id: str) -> str:
    """The game a title belongs to: an update is the game's ID with 0x800 in
    its low 12 bits, a DLC the game's ID plus 0x1000 and its index."""
    value = int(title_id, 16)
    if not value & 0xFFF:
        return f"{value:016X}"
    if value & 0xFFF == 0x800:
        return f"{value & ~0xFFF:016X}"
    return f"{(value & ~0xFFF) - 0x1000:016X}"


def version_in(path: Path) -> int:
    found = re.search(r"\[v(\d+)\]", path.name)
    return int(found.group(1)) if found else 0


def check_keys(title_id: str, packages: list[Path], keys: Path) -> None:
    """nxnative's check that prod.keys open the game's packages, before
    anything is said of them (nx_extract --keys, its exit code 6): nx_extract's
    line, which nxnative says as it is (KEYS_RED)."""
    more = f" (and {len(packages) - 1} more files)" if len(packages) > 1 else ""
    if asked(scenario(), "old_keys", title_id) and NEW_KEY not in keys.read_text(encoding="utf-8"):
        raise BuildError(f"{packages[0].name}{more}: prod.keys has no {NEW_KEY} (master key 14, which came with firmware 21.0.0): the keys are "
                         "older than the game; dump prod.keys again from a console on firmware 21.0.0 or later")
    if asked(scenario(), "no_ticket", title_id):
        raise BuildError(f"{packages[0].name}{more}: no title key for rights ID {title_id.lower()}{'b':0>16}: the package has no common ticket for it")


def scan_packages(folder: Path, keys: Path | None, want: str | None) -> Family:
    packages = sorted(p for p in folder.iterdir() if p.suffix.lower() in PACKAGES and not p.name.startswith("."))
    if not packages:
        raise BuildError(f"no NSP, XCI, NSZ or XCZ in {folder}")
    if keys is None:
        raise BuildError("prod.keys not given: JSON mode does not prompt; give it on the command line (-h for usage)")
    if not keys.is_file():
        raise BuildError(f"prod.keys: no such file {keys}")
    read = []
    for path in packages:
        # A link the builder made to the player's file: nxnative reads the file.
        if not path.resolve().is_file():
            raise BuildError(f"{path}: no such file")
        with open(path, "rb") as f:
            head = f.read(0x104)
        if not head:
            say(f"skipping an empty file: {path.name}")
        elif head[:4] != b"PFS0" and head[0x100:] != b"HEAD":
            say(f"skipping {path.name}: neither an NSP (PFS0) nor an XCI (HEAD at 0x100)")
        else:
            read.append(path)
    titles: dict[str, list[tuple[Path, str]]] = {}
    for path in read:
        why = unreadable(path, keys)
        if why:
            say(f"[RED] skipping {path.name}: its content meta could not be read: {why}")
            continue
        for title_id in title_ids_of(path, keys):
            titles.setdefault(base_of(title_id), []).append((path, title_id))
    if not titles:
        raise BuildError(f"no game package with a readable content meta in {folder}")
    games = sorted(titles)
    wanted = want.upper() if want else None
    if wanted and wanted not in titles:
        raise BuildError(f"no game {wanted} (--title-id / TITLE_ID) in {folder}, which holds {', '.join(games)}")
    if not wanted and len(games) > 1:
        raise BuildError(f"more than one game in the folder: {', '.join(games)}; keep one game per folder, or name the one to pack with --title-id / TITLE_ID (a cartridge dump that holds two games)")
    title_id = wanted or games[0]
    if all(int(held, 16) & 0xFFF for _, held in titles[title_id]):
        raise BuildError(f"no base game NSP found in {folder} (title ID {title_id})")
    # The base game, its update, its DLC, in that order.
    kinds = sorted(titles[title_id], key=lambda package: (int(package[1], 16) & 0xFFF not in (0, 0x800), int(package[1], 16)))
    check_keys(title_id, [path for path, _ in kinds], keys)
    family = Family(title_id, "packages")
    for path, held in titles[title_id]:
        family.files.append(path)
        value = int(held, 16)
        if value & 0xFFF == 0x800:
            family.version = max(family.version, version_in(path) or 65536)
        elif value & 0xFFF:
            family.dlc.append(held)
    family.name = re.sub(r"\s*\[[^\]]*\]", "", Path(family.files[0].name).stem).strip()
    return family


def npdm_title_id(npdm: Path) -> str:
    data = npdm.read_bytes()
    if data[:4] != b"META":
        raise BuildError(f"{npdm}: not a main.npdm")
    offset = struct.unpack_from("<I", data, 0x70)[0]
    return f"{struct.unpack_from('<Q', data, offset + 0x10)[0]:016X}"


def files_of(folder: Path) -> dict[str, bytes]:
    return {p.relative_to(folder).as_posix(): p.read_bytes() for p in sorted(folder.rglob("*")) if p.is_file()}


def scan_dump(folder: Path) -> Family:
    """A dump as nxnative's scripts/pack_dump.py lays it out."""
    base = folder / "base" if (folder / "base").is_dir() else folder
    npdm = base / "exefs" / "main.npdm"
    if not npdm.is_file():
        raise BuildError(f"{folder}: no exefs/main.npdm, the dump's code is missing")
    family = Family(npdm_title_id(npdm), "dump")
    family.contents["v0"] = files_of(base / "romfs") if (base / "romfs").is_dir() else {}
    for update in sorted((folder / "updates").iterdir()) if (folder / "updates").is_dir() else []:
        number = int(update.name.lstrip("v")) if update.name.lstrip("v").isdigit() else 0
        family.version = max(family.version, number)
        family.contents[f"v{number}"] = files_of(update / "romfs") if (update / "romfs").is_dir() else {}
    family.dlc = sorted(p.name for p in (folder / "dlc").iterdir()) if (folder / "dlc").is_dir() else []
    family.files = sorted(p for p in folder.rglob("*") if p.is_file())
    family.name = folder.name
    return family


def nup_files(path: Path) -> list[Path]:
    """The NUPs of one game: PATH when it is one, else every one of the
    folder when no package is beside them (from seedds/nxnative a4a3c237, 28
    December 2026: a folder that held two was refused before)."""
    if path.is_file():
        return [path] if path.suffix.lower() == ".nup" else []
    inside = [p for p in sorted(path.iterdir()) if not p.name.startswith(".")]
    return [] if any(p.suffix.lower() in PACKAGES for p in inside) else [p for p in inside if p.suffix.lower() == ".nup"]


def nup_packages(path: Path) -> list[tuple[str, int, int, dict[str, bytes]]]:
    """The packages of a NUP, as the format has them: the title ID of each,
    its kind, its version and its files by their paths."""
    data = path.read_bytes()
    if len(data) < NUP_SUPER.size or data[:3] != b"NUP":
        raise BuildError(f"{path}: not a NUP")
    _, _, _, toc, _, _, _, file_size, *_ = NUP_SUPER.unpack_from(data)
    if len(data) != file_size:
        raise BuildError(f"{path.name}: {len(data):,} bytes, its header says {file_size:,} (copied or downloaded partly?)")
    _, count, folders, files, pool, _, _ = NUP_TOC.unpack_from(data, toc)
    packages = toc + NUP_TOC.size
    folder_at = packages + count * NUP_PACKAGE.size
    file_at = folder_at + folders * NUP_FOLDER.size
    children = file_at + files * NUP_FILE.size

    def named(at: int, length: int) -> str:
        return data[toc + pool + at : toc + pool + at + length].decode()

    def held(folder: int, above: str = "") -> dict[str, bytes]:
        _, _, first, number, _ = NUP_FOLDER.unpack_from(data, folder_at + folder * NUP_FOLDER.size)
        found: dict[str, bytes] = {}
        for (child,) in struct.iter_unpack("<I", data[children + 4 * first : children + 4 * (first + number)]):
            if child < folders:
                at, length, *_ = NUP_FOLDER.unpack_from(data, folder_at + child * NUP_FOLDER.size)
                found.update(held(child, f"{above}{named(at, length)}/"))
            else:
                at, length, size, start, *_ = NUP_FILE.unpack_from(data, file_at + (child - folders) * NUP_FILE.size)
                found[above + named(at, length)] = data[start : start + size]
        return found

    found = [NUP_PACKAGE.unpack_from(data, packages + i * NUP_PACKAGE.size) for i in range(count)]
    return [(f"{title_id:016X}", kind, version, held(root)) for title_id, root, _, _, version, kind, *_ in found]


def scan_nups(files: list[Path], name: str) -> Family:
    """A game's NUPs, read as one (pack_nup.py, Game and scan): its base
    game, its updates and its DLC, in whichever file each is."""
    packages = [package for path in files for package in nup_packages(path)]
    where = files[0] if len(files) == 1 else files[0].parent
    bases = [title_id for title_id, kind, _, _ in packages if kind == 0]
    if not bases:
        raise BuildError(f"{where}: no base game: add the NUP with the base game, or use updates marked standalone_update with complete exefs/ and romfs/")
    if len(bases) > 1:
        raise BuildError(f"{where}: {len(bases)} base packages of program {bases[0]}")
    family = Family(bases[0], "nup")
    family.files, family.name = files, name
    for title_id, kind, version, held in packages:
        if kind == 2 and title_id in family.dlc:
            raise BuildError(f"{where}: DLC {title_id} more than once")
        if kind == 2:
            family.dlc.append(title_id)
        elif f"v{version}" in family.contents:
            raise BuildError(f"{where}: two updates of version {version}")
        else:
            family.contents[f"v{version}"] = held
            family.version = max(family.version, version)
    return family


def scan(source: Path, keys: Path | None, want: str | None) -> Family:
    if source.is_file():
        if nup_files(source):
            return scan_nups([source], re.sub(r"\s*\[[^\]]*\]", "", source.stem).strip())
        raise BuildError(f"{source}: give the folder that holds the game's files")
    if not source.is_dir():
        raise BuildError(f"{source}: no such folder")
    if (source / "base" / "exefs").is_dir() or (source / "exefs").is_dir():
        return scan_dump(source)
    nups = nup_files(source)
    return scan_nups(nups, source.name) if nups else scan_packages(source, keys, want)


def other_metal(selected: str) -> str:
    """nxnative's words for a Metal compiler older than its minimum, as
    dm/gfx/tools/own_compilers.py words them (other_metal_message, from 15
    December 2026) and the build script raises them (check_metal), the
    selected Xcode SELECTED."""
    app = "/Applications/Xcode-27.2.app"
    return ("this Mac's Metal compiler is below the minimum 32023.920 (Xcode 27.0): "
            "metal_iphoneos Apple metal version 32023.620 (metalfe-32023.620) (minimum: 32023.920; "
            "recommended/tested: Apple metal version 32023.922 (metalfe-32023.922.4)). "
            "Untested compilers are unsupported (GitHub issue #242). The Metal compiler is the selected Xcode's"
            f" (selected: Xcode {selected} in /Applications/Xcode.app/Contents/Developer): install Xcode 27.2 (macOS 26.6 or later) "
            f"(recommended; minimum Xcode 27.0) from https://developer.apple.com/download/all/ (beside another Xcode, as {app}), "
            f"select it (sudo xcode-select -s {app}, or DEVELOPER_DIR={app}/Contents/Developer for one build), then download its Metal toolchain "
            "(xcodebuild -downloadComponent MetalToolchain), or ALLOW_OTHER_METAL = True (--allow-other-metal) to build with this one anyway")


def check_files(family: Family, allow: bool) -> None:
    """nxnative's check of a NUP's or a dump's files, which carry no hashes:
    a .zs file must be a zstd stream."""
    for version, files in family.contents.items():
        PROG.add(1)
        PROG.stage(f"check {version} files", step="reading file heads")
        bad = [(name, len(data), data[:3].hex()) for name, data in files.items() if name.lower().endswith(".zs") and not data.startswith(ZSTD)]
        PROG.end(f"{len(bad)} damaged" if bad else "ok")
        if not bad:
            continue
        rows = "\n".join(f"  {name} ({size:,} bytes, starts {head or '(nothing)'})" for name, size, head in bad[:20])
        message = f"{version}: {len(bad)} file(s) whose bytes do not start as their names promise (a .zs file that is not a zstd stream), so the game files are damaged:\n{rows}"
        if not allow:
            raise BuildError(f"{message}\nPack again from a good copy of the game (--allow-damaged packs these files as they are)")
        say(f"[RED] {message}\npacked as they are (--allow-damaged)")


def check_hashes(family: Family, version: int, log: Path) -> None:
    """nx_extract's hash check of a package's files as it extracts them (its
    exit code 3), and what nxnative says of a tool that failed (run)."""
    if family.kind != "packages" or not any(b"BAD-NCA-HASH" in path.read_bytes()[:1 << 16] for path in family.files):
        return
    log.write_text(f"v{version}: {len(family.files)} packages\n[RED] hash check failed: /Data/level.bin\n"
                   "[RED] the NSP is damaged: 1 files fail the NCA's hash check (an incomplete copy or a broken download); "
                   "copy or download it again, or pass --allow-damaged to write them as read\n", encoding="utf-8")
    PROG.end(ok=False)
    PROG.say(f"---- last lines of {log} ----\n" + log.read_text(encoding="utf-8").rstrip("\n"))
    raise BuildError(f"nx_extract exit code 3 (full output: {log})")


def check_aarch64(family: Family, registered) -> None:
    """nxnative's check, once the files are extracted, that the version it
    packs is a 64-bit program (check_versions_aarch64), but for the game the
    scenario says is not: at no version (REGISTERED True), or before the one
    its profile registers ("v65536 1.1.0")."""
    if not registered:
        return
    hint = ""
    if isinstance(registered, str):
        if family.version >= int(registered.split(" ")[0].lstrip("v")):
            return
        hint = f"; game profile {family.title_id} registers {registered}: pack that version (-p / PACKAGE) with its update in the folder"
    if family.kind == "packages":
        PROG.add(1)
        PROG.stage(f"check v{family.version} files", step="reading file heads")
        PROG.end("ok")
    raise BuildError(f"{family.name} v{family.version} (1.0.0) is a 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear): Apple silicon "
                     f"cannot run 32-bit ARM code, and this repository runs a game's own AArch64 code, so it cannot be ported{hint}")


# ---- The build ---------------------------------------------------------------------------


def git(*args: str) -> str:
    done = subprocess.run(["git", "-C", str(REPO), *args], capture_output=True, text=True)
    return done.stdout.strip() if done.returncode == 0 else ""


def profile(title_id: str) -> dict[str, str]:
    values: dict[str, str] = {}
    try:
        for line in (REPO / "dm" / "games" / title_id / "game.tsv").read_text(encoding="utf-8").splitlines():
            key, _, value = line.partition("\t")
            if key and not key.startswith("#"):
                values.setdefault(key, value)
    except OSError:
        pass
    return values


def ipa_name(name: str, title_id: str) -> str:
    """nxnative's name for a game's IPA, from its name (ipa_name): its ASCII
    words joined, the title ID when none is left."""
    words = re.findall(r"[A-Za-z0-9]+", name.replace("'", "").replace("\u2019", ""))
    words = [w.capitalize() if w.isupper() and len(w) > 1 else w[:1].upper() + w[1:] for w in words]
    return ("".join(words)[:48] or title_id) + ".ipa"


def chain() -> str:
    try:
        found = re.search(r'DMSH_CHAIN\s+"([0-9a-f]+)"', (REPO / "dm/gfx/nvn/dmsh_chain.h").read_text(encoding="utf-8"))
    except OSError:
        found = None
    return found.group(1) if found else "000000000000"


def free_gb(path: Path) -> float:
    path.mkdir(parents=True, exist_ok=True)
    return shutil.disk_usage(path).free / 2**30


def broken_for(title_id: str) -> bool:
    """A file BROKEN at the checkout's root: the iOS app does not link, for
    every game, or for those whose title IDs it lists."""
    marker = REPO / "BROKEN"
    if not marker.is_file():
        return False
    named = re.findall(r"[0-9A-Fa-f]{16}", marker.read_text(encoding="utf-8", errors="replace"))
    return not named or title_id in {n.upper() for n in named}


def run_tool(seconds: float, work: Path, name: str) -> None:
    """A tool of the build, running for SECONDS in the script's process group
    (as Xcode or the shader translator do), its pid in the build folder."""
    tool = subprocess.Popen([sys.executable, "-c", f"import time; time.sleep({seconds})"], stdin=subprocess.DEVNULL)
    (work / "tool.pid").write_text(f"{tool.pid}\n")
    started = time.time()
    try:
        while tool.poll() is None:
            done = min(time.time() - started, seconds)
            PROG.set(done=round(done, 1), total=seconds, note=name)
            time.sleep(0.1)
    finally:
        if tool.poll() is None:
            tool.terminate()
            tool.wait()
    if tool.returncode:
        raise BuildError(f"{name} failed (exit {tool.returncode})")


def main(args: argparse.Namespace) -> None:
    global PROG
    PROG = Progress(args.progress or "off")
    plan = scenario()
    if not args.nsp_dir:
        raise BuildError("NSP folder not given: JSON mode does not prompt; give it on the command line (-h for usage)")
    if args.language and args.language not in LANGUAGES:
        raise BuildError(f"--language / LANGUAGE: no language {args.language}; one of {', '.join(LANGUAGES)}")
    if args.title_id and not re.fullmatch(r"[0-9A-Fa-f]{16}", args.title_id):
        raise BuildError(f"--title-id / TITLE_ID takes a title ID, 16 hex digits: {args.title_id}")
    source = Path(args.nsp_dir)
    keys = Path(args.keys) if args.keys else None
    family = scan(source, keys, args.title_id)
    title_id = family.title_id
    work = Path(args.work_dir) if args.work_dir else (source.parent if source.is_file() else source) / f"{title_id}_build"
    # Without -o, beside the build folder (the NSP folder), named once the
    # game's name is known, as nxnative names them.
    out = Path(args.out) if args.out else None
    logs = work / "logs"
    logs.mkdir(parents=True, exist_ok=True)
    # For the tests, which stop what a batch killed left running.
    (work / "nxnative.pid").write_text(f"{os.getpid()}\n")
    keep = args.keep_extracted is not False
    mac_app = args.platform == "mac-app"
    if mac_app and out is not None and out.suffix != ".app":
        raise BuildError(f"the Mac app (-o / OUT_IPA) must end in .app: {out}")
    if mac_app and not keep:
        say("keeping the extracted game files all the same: the game runs from them on the Mac and the app is made of clones of them")
        keep = True
    say("Mac app: the Mac shaders and the Mac host, packed into a Mac app; no iOS shaders, Xcode project or IPA" if mac_app else f"output IPA: {out or 'beside the build folder'}")
    say(f"work folder (extracted game files in extract/, {'kept for the next build' if keep else 'deleted after the IPA is built'}): {work}")
    # This Mac's tools (check_prereqs), then the base game it takes (pick_nsps).
    missing = asked(plan, "tools", title_id)
    if missing:
        raise BuildError(f"tools not found: {missing} (brew install {missing})")
    say(f"base: {family.files[0].name if family.files else source.name}")

    # The room the build needs, as nxnative counts it: the game's size and some slack.
    size = sum(p.stat().st_size for p in family.files)
    slack = asked(plan, "slack_gb", title_id) if isinstance(plan.get("slack_gb"), dict) else plan.get("slack_gb")
    needed = size / 2**30 + float(slack or 0)
    if free_gb(work) < needed:
        raise BuildError(f"less than {needed:.0f} GB free on the volume of {work}")

    versions = sorted({0, family.version})
    PROG.plan(len(versions) + bool(family.dlc) + 4)
    extract = work / "extract"
    extract.mkdir(parents=True, exist_ok=True)
    verb = {"packages": "extract", "dump": "pack", "nup": "unpack"}[family.kind]
    with open(logs / "extract.log", "a", encoding="utf-8") as log:
        for version in versions:
            PROG.stage(f"{verb} v{version}")
            for done in range(1, 3):
                PROG.set(done=done * size // 2, total=size, unit="B")
            check_hashes(family, version, logs / f"extract_v{version}.log")
            folder = extract / f"v{version}"
            folder.mkdir(parents=True, exist_ok=True)
            (folder / "RomFS.img").write_bytes(hashlib.sha256(f"{title_id} v{version}".encode()).digest() * 64)
            log.write(f"v{version}: {size} bytes\n")
        if family.dlc:
            PROG.stage("extract DLC" if family.kind == "packages" else "unpack DLC")
            (extract / "dlc.txt").write_text("\n".join(family.dlc) + "\n")
    if family.kind in ("dump", "nup"):
        check_files(family, args.allow_damaged)
    check_aarch64(family, asked(plan, "arm32", title_id))
    # nxnative's check of the Metal compiler, before the shaders: no stage of
    # its own, the files' check ends where it stops.
    selected = asked(plan, "metal", title_id)
    if selected and not args.allow_other_metal:
        raise BuildError(other_metal(str(selected)))

    # The game event, once its name, version and bundle ID are settled.
    values = profile(title_id)
    name = args.app_name or values.get("name") or family.name or title_id
    if out is None:
        # The profile's ipa (ipa_name of its name), or the app as the game is
        # named, ":" and "/" as " - " (mac_app_name).
        out = work.parent / (re.sub(r"\s*[:/]\s*", " - ", name) + ".app" if mac_app else values.get("ipa") or ipa_name(name, title_id))
    version = "1.0.0" if not family.version else f"1.{family.version // 65536}.0"
    bundle_id = args.bundle_id or f"org.nxnative.{title_id.lower()}"
    icon = None
    if family.kind != "dump":
        icon = extract / "icon.jpg"
        icon.write_bytes(b"\xff\xd8\xff\xe0 icon of " + title_id.encode())
    elif args.fallback_icon:
        icon = Path(args.fallback_icon)
    PROG.event("game", title_id=title_id, name=name, version=version, bundle_id=bundle_id, out=str(out), icon=str(icon) if icon else None)
    say(f"game: {name} {version} ({bundle_id})")

    PROG.stage("rewrite", step="checking the inputs")
    if asked(plan, "crash", title_id):
        modules = {}
        modules["icon"]  # an error of the script's own: KeyError, its traceback on stderr
    if mac_app:
        build_mac_app(args, plan, family, work, out, name, version, bundle_id)
        return
    PROG.stage("iOS shaders", step="checking the inputs")
    current = chain()
    shaders = work / "shaders"
    old = sorted(p.name for p in shaders.glob("b-*")) if shaders.is_dir() else []
    if old and f"b-{current}" not in old:
        PROG.event("shaders_stale", reason="chain", old=old, new=f"b-{current}", count=3)
        say(f"shaders of another translation chain ({', '.join(old)}): rebuilt for b-{current}")
        for stale in old:
            shutil.rmtree(shaders / stale, ignore_errors=True)
    cache = shaders / f"b-{current}"
    reused = cache.is_dir()
    cache.mkdir(parents=True, exist_ok=True)
    (cache / "cache.bin").write_bytes(b"shaders " + current.encode())
    PROG.step("translating" if not reused else "reusing the library")
    if asked(plan, "killed", title_id):
        os.kill(os.getpid(), signal.SIGKILL)
    slow = asked(plan, "slow", title_id)
    if slow:
        run_tool(float(slow), work, "dmsh_xlate")
    PROG.end("reused" if reused else "3 translated")

    PROG.stage("app build", step="starting")
    with open(logs / "xcodebuild.log", "a", encoding="utf-8") as log:
        if broken_for(title_id) or asked(plan, "app_build", title_id):
            log.write('Undefined symbols for architecture arm64:\n  "_probe_atrace", referenced from: dm_host_main\n')
            print('Undefined symbols for architecture arm64: "_probe_atrace"', file=sys.stderr, flush=True)
            raise BuildError("xcodebuild failed (exit 65): see the app build's log")
        quiet = asked(plan, "quiet", title_id)
        if quiet:
            time.sleep(float(quiet))
        log.write("** BUILD SUCCEEDED **\n")

    PROG.stage("IPA pack", step="listing the files")
    if asked(plan, "no_ipa", title_id):
        PROG.end("no IPA (simulated)")
        return
    commit = git("rev-parse", "--short=12", "HEAD")
    if git("status", "--porcelain", "--untracked-files=no"):
        commit += "+dirty"
    info = {
        "CFBundleDisplayName": name,
        "CFBundleName": name,
        "CFBundleIdentifier": bundle_id,
        "CFBundleShortVersionString": version,
        "CFBundleVersion": str(family.version),
        "CFBundleExecutable": "nxnative",
        "DMTitleID": title_id,
        "DMCommit": commit,
        "DMChain": current,
        "DMLanguage": args.language or "en-US",
        "UISupportedInterfaceOrientations": ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"],
    }
    inputs = [{"name": p.name, "path": str(p), "size": p.stat().st_size, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()} for p in family.files]
    app = f"Payload/{re.sub(r'[^A-Za-z0-9]', '', name) or 'Game'}.app/"
    partial = out.with_name(f".{out.name}.partial")
    out.parent.mkdir(parents=True, exist_ok=True)
    now = time.localtime()[:6]
    with zipfile.ZipFile(partial, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr(zipfile.ZipInfo(app + "Info.plist", now), plistlib.dumps(info))
        archive.writestr(zipfile.ZipInfo(app + "nxnative", now), b"\xcf\xfa\xed\xfe simulated host of " + title_id.encode())
        archive.writestr(zipfile.ZipInfo(app + "dm/launcher.json", now), json.dumps({"schema": 1, "game": title_id, "settings": []}))
        archive.writestr(zipfile.ZipInfo(app + "sim/inputs.json", now), json.dumps({"kind": family.kind, "files": inputs, "dlc": family.dlc}, indent=1))
        archive.writestr(zipfile.ZipInfo(app + "sim/args.json", now), json.dumps(sys.argv[1:]))
        padding = asked(plan, "ipa_bytes", title_id)
        if padding:
            entry = zipfile.ZipInfo(app + "sim/padding.bin", now)
            entry.compress_type = zipfile.ZIP_STORED
            archive.writestr(entry, os.urandom(int(padding)))
    os.replace(partial, out)
    PROG.end(f"{out.stat().st_size:,} bytes")
    if not keep:
        shutil.rmtree(extract, ignore_errors=True)
    say(f"built {out}")


# The launcher of a game's Mac app, a script that runs as nxnative's
# (dm/mac/launcher.c) does as far as the builder sees it: its log in
# ~/Library/Logs/nxnative/<ID>.log, the one before kept as <ID>.prev.log,
# ending with the line saying how the game ended; no settings window with
# DM_LAUNCHER=0 or --no-launcher; the game's save in DM_SAVE, else in
# ~/Library/Application Support/nxnative/<ID>/save. The game plays once
# more: its save's progress.txt gains " +mac". Beside the save, played.txt
# says what the game found: its window, DM_FULLSCREEN, DM_SAVE_SYNC,
# DM_STICK_MOTION, the title of the Home button's prompt, its progress. For
# the tests, NXSIM_LOGS puts the log elsewhere, NXSIM_PLAY makes the game last
# that many seconds, NXSIM_EXIT is the host's exit code (0, a quit).
LAUNCHER = """#!/bin/sh
ID=@ID@
NAME=@NAME@
LOGS="${NXSIM_LOGS:-$HOME/Library/Logs/nxnative}"
SAVE="${DM_SAVE:-$HOME/Library/Application Support/nxnative/$ID/save}"
mkdir -p "$LOGS" "$SAVE" || exit 1
[ -f "$LOGS/$ID.log" ] && mv -f "$LOGS/$ID.log" "$LOGS/$ID.prev.log"
exec >"$LOGS/$ID.log" 2>&1
echo "launcher: $NAME ($ID), host $(dirname "$0")/dmhost"
WINDOW=1
[ "$DM_LAUNCHER" = 0 ] && WINDOW=0
for ARG in "$@"; do [ "$ARG" = --no-launcher ] && WINDOW=0; done
[ "$WINDOW" = 0 ] && echo "launcher: no settings window (DM_LAUNCHER=0 or --no-launcher)"
FOUND=$(cat "$SAVE/progress.txt" 2>/dev/null)
{
  echo "window=$WINDOW"
  echo "fullscreen=${DM_FULLSCREEN-unset}"
  echo "save_sync=${DM_SAVE_SYNC-unset}"
  echo "stick_motion=${DM_STICK_MOTION-unset}"
  echo "quit_title=$(printf '%s\\n' "$DM_HOME_QUIT_TEXT" | sed -n 2p)"
  echo "found=$FOUND"
} > "$SAVE/../played.txt"
echo "[host] playing from: $FOUND"
printf '%s +mac\\n' "$FOUND" > "$SAVE/progress.txt"
sleep "${NXSIM_PLAY:-0}"
CODE="${NXSIM_EXIT:-0}"
echo "launcher: the host exited with $CODE"
exit "$CODE"
"""


def build_mac_app(args: argparse.Namespace, plan: dict, family: Family, work: Path, out: Path, name: str, version: str, bundle_id: str) -> None:
    """The stages of --platform mac-app after the rewrite: the Mac shaders,
    the Mac host and the app, packed as dm/mac/pack_app.py packs it."""
    title_id = family.title_id
    logs = work / "logs"
    PROG.stage("Mac shaders", step="checking the inputs")
    current = chain()
    shaders = work / "mac-shaders"
    for stale in sorted(shaders.glob("b-*")) if shaders.is_dir() else []:
        if stale.name != f"b-{current}":
            shutil.rmtree(stale, ignore_errors=True)
    cache = shaders / f"b-{current}"
    reused = cache.is_dir()
    cache.mkdir(parents=True, exist_ok=True)
    (cache / "cache.bin").write_bytes(b"Mac shaders " + current.encode())
    slow = asked(plan, "mac_slow", title_id)
    if slow:
        run_tool(float(slow), work, "dmsh_xlate")
    PROG.end("reused" if reused else "3 translated")

    PROG.stage("Mac host", step="building")
    host_log = logs / "mac_host.log"
    if asked(plan, "mac_host", title_id):
        host_log.write_text("dm/host/mac/host.m:12:5: error: use of undeclared identifier 'probe_atrace'\n1 error generated.\n", encoding="utf-8")
        PROG.end(ok=False)
        PROG.say(f"---- last lines of {host_log} ----\n" + host_log.read_text(encoding="utf-8").rstrip("\n"))
        raise BuildError(f"clang exit code 1 (full output: {host_log})")
    (work / "tools").mkdir(parents=True, exist_ok=True)
    (work / "tools" / "dmhost").write_bytes(b"\xcf\xfa\xed\xfe simulated Mac host of " + title_id.encode())
    PROG.end(str(work / "tools" / "dmhost"))

    PROG.stage("Mac app", step="starting")
    app_log = logs / "mac_app.log"
    if asked(plan, "mac_room", title_id):
        app_log.write_text(f"step: checking the room\nthe app needs 12.3 GB on the volume of {out.parent} (no APFS clones from the build there) and 0.4 GB are free\n", encoding="utf-8")
        PROG.end(ok=False)
        PROG.say(f"---- last lines of {app_log} ----\n" + app_log.read_text(encoding="utf-8").rstrip("\n"))
        raise BuildError(f"pack_app.py exit code 1 (full output: {app_log})")
    commit = git("rev-parse", "--short=12", "HEAD")
    if git("status", "--porcelain", "--untracked-files=no"):
        commit += "+dirty"
    current = chain()
    info = {
        "CFBundleName": name,
        "CFBundleDisplayName": name,
        "CFBundleIdentifier": bundle_id,
        "CFBundleShortVersionString": version,
        "CFBundleVersion": version,
        "CFBundlePackageType": "APPL",
        "CFBundleExecutable": "nxnative",
        "LSApplicationCategoryType": "public.app-category.games",
        # This launcher is a script, which says no architecture: macOS starts
        # it natively on Apple silicon, as it does nxnative's own launcher,
        # instead of asking for Rosetta.
        "LSArchitecturePriority": ["arm64", "x86_64"],
        "DMTitleID": title_id,
        "DMLanguage": args.language or "en-US",
        "DMSaveSyncChoice": 1,
        "DMCommit": commit,
        "DMChain": current,
    }
    inputs = [{"name": p.name, "path": str(p), "size": p.stat().st_size, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()} for p in family.files]
    partial = out.with_name(out.name + ".partial")
    aside = out.with_name(out.name + ".old")
    shutil.rmtree(partial, ignore_errors=True)
    contents = partial / "Contents"
    (contents / "MacOS").mkdir(parents=True)
    (contents / "Resources" / "sim").mkdir(parents=True)
    PROG.step("launcher and host (clones of the game files)")
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))
    launcher = contents / "MacOS" / "nxnative"
    launcher.write_text(LAUNCHER.replace("@ID@", shlex.quote(title_id)).replace("@NAME@", shlex.quote(name)), encoding="utf-8")
    launcher.chmod(0o755)
    (contents / "MacOS" / "dmhost").write_bytes((work / "tools" / "dmhost").read_bytes())
    PROG.step("game files")
    shutil.copytree(work / "extract", contents / "Resources" / "romfs")
    (contents / "Resources" / "sim" / "inputs.json").write_text(json.dumps({"kind": family.kind, "files": inputs, "dlc": family.dlc}, indent=1))
    (contents / "Resources" / "sim" / "args.json").write_text(json.dumps(sys.argv[1:]))
    # In place of the app there once whole, as RENAME_SWAP or its moves do.
    if out.exists():
        shutil.rmtree(aside, ignore_errors=True)
        os.rename(out, aside)
    os.rename(partial, out)
    shutil.rmtree(aside, ignore_errors=True)
    out.with_name(out.name + ".key").write_text(hashlib.sha256(json.dumps([commit, current, inputs]).encode()).hexdigest() + "\n")
    if not (out / "Contents" / "MacOS" / "dmhost").is_file():
        raise BuildError(f"no app at {out}")
    PROG.end(f"{out.name}, {sum(p.stat().st_size for p in out.rglob('*') if p.is_file()):,} bytes")
    say(f"done: {out} (0.0 GB); open it from Finder. Its save is in ~/Library/Application Support/nxnative/{title_id}/, "
        f"its log in ~/Library/Logs/nxnative/{title_id}.log")


def stop(sig, frame):
    raise Stopped(sig)


def cli(argv: list[str]) -> int:
    for sig in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, stop)
    refused = {str(option) for option in scenario().get("refused") or []}
    try:
        main(parse_args(argv, refused))
    except BuildError as error:
        PROG.end(ok=False)
        PROG.say(f"[RED] {error}")
        return 1
    except KeyboardInterrupt:
        PROG.end(ok=False)
        PROG.say("[RED] interrupted")
        return 130
    except Stopped as stopped:
        PROG.end(ok=False)
        PROG.say(f"[RED] stopped ({signal.Signals(stopped.sig).name})")
        return 128 + int(stopped.sig)
    except Exception as error:
        PROG.end(ok=False)
        if PROG.mode == "json":
            PROG.say(f"[RED] {type(error).__name__}: {error}")
        raise
    return 0


if __name__ == "__main__":
    sys.exit(cli(sys.argv[1:]))
