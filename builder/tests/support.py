"""What the tests build on: fake game files, a fake nxnative and a builder home
of their own. Nothing here is a game: the "dumps" are a few bytes with the
layout nxnative reads, and the fake build script writes an IPA of a few bytes."""

from __future__ import annotations

import contextlib
import errno
import hashlib
import os
import plistlib
import struct
import subprocess
import tempfile
import threading
import time
import unicodedata
import unittest
import uuid
import zipfile
from pathlib import Path
from unittest import mock

GIT_ENV = {
    "GIT_AUTHOR_NAME": "Test",
    "GIT_AUTHOR_EMAIL": "test@example.invalid",
    "GIT_COMMITTER_NAME": "Test",
    "GIT_COMMITTER_EMAIL": "test@example.invalid",
    "GIT_CONFIG_GLOBAL": os.devnull,
    "GIT_CONFIG_NOSYSTEM": "1",
}

MKW = "0400C3F00006E000"
ODYSSEY = "0100000000010000"
HOLLOW = "0100A0000E2F0000"

# An app's Info.plist that macOS reads and Python's XML parser does not: a
# stray control character (a vertical tab) begins line 19, in its copyright.
# plistlib raises "ExpatError: not well-formed (invalid token): line 19,
# column 0", which the library said instead of the games on a player's Mac
# with such an app in the Applications folder of their session.
UNREADABLE_INFO_PLIST = b"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleExecutable</key>
	<string>Some App</string>
	<key>CFBundleIdentifier</key>
	<string>com.example.someapp</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Some App</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>NSHumanReadableCopyright</key>
	<string>Some App
\x0b 2024 Some Company</string>
</dict>
</plist>
"""


def npdm(title_id: str) -> bytes:
    """A main.npdm with only what titles.npdm_title_id reads: META, and an
    ACI0 section with the program ID."""
    data = bytearray(0x200)
    data[0:4] = b"META"
    struct.pack_into("<II", data, 0x70, 0x100, 0x40)
    data[0x100:0x104] = b"ACI0"
    struct.pack_into("<Q", data, 0x110, int(title_id, 16))
    return bytes(data)


def make_dump(folder: Path, title_id: str, romfs_file: str = "data.bin") -> Path:
    (folder / "base" / "exefs").mkdir(parents=True, exist_ok=True)
    (folder / "base" / "exefs" / "main.npdm").write_bytes(npdm(title_id))
    (folder / "base" / "exefs" / "main").write_bytes(b"code")
    (folder / "base" / "romfs").mkdir(parents=True, exist_ok=True)
    (folder / "base" / "romfs" / romfs_file).write_bytes(b"romfs")
    return folder


def copied_long_ago(folder: Path, hours: float = 1) -> Path:
    """FOLDER and its folders as a dump copied HOURS ago has them: their
    times then, which no file added, removed or renamed has changed since."""
    when = time.time_ns() - int(hours * 3600 * 1e9)
    for here, _folders, _files in os.walk(folder):
        os.utime(here, ns=(when, when))
    return folder


@contextlib.contextmanager
def files_looked_at(folder: Path, suffix: str = ".bin"):
    """The files under FOLDER, named with SUFFIX, whose size and time the
    code reads meanwhile (os.stat), each time it does: a list, filled as it
    goes."""
    looked: list[str] = []
    real = os.stat
    prefix = str(folder) + os.sep

    def stat(path, *args, **kwargs):
        name = path if isinstance(path, str) else (os.fspath(path) if isinstance(path, os.PathLike) else "")
        if isinstance(name, str) and name.startswith(prefix) and name.endswith(suffix):
            looked.append(name)
        return real(path, *args, **kwargs)

    with mock.patch("os.stat", stat):
        yield looked


def unplugged_drive() -> Path:
    """The place in /Volumes of a drive that is not plugged in: a name no
    disk has, another at each call. macOS lets no app make a folder there."""
    return Path("/Volumes") / f"A drive of the builder's tests {uuid.uuid4().hex[:8]}"


@contextlib.contextmanager
def silent_disk(folder: Path, number: int = errno.ENOTCONN):
    """FOLDER is on a NAS that stopped answering, while the event it yields
    is set, as it is at first: each look at FOLDER, or under it, fails with
    errno NUMBER (ENOTCONN is 57 on a Mac, as its SMB client says it). Under
    a Python up to 3.13 the error goes out of Path.is_dir() and its like;
    from 3.14 on they answer False."""
    silent = threading.Event()
    silent.set()
    top = str(folder)

    def failing(real):
        def look(path=".", *args, **kwargs):
            name = os.fspath(path) if isinstance(path, (str, os.PathLike)) else ""
            if silent.is_set() and isinstance(name, str) and (name == top or name.startswith(top + os.sep)):
                raise OSError(number, os.strerror(number), name)
            return real(path, *args, **kwargs)

        return look

    with contextlib.ExitStack() as patches:
        for call in ("stat", "lstat", "scandir", "listdir", "mkdir"):
            patches.enter_context(mock.patch(f"os.{call}", failing(getattr(os, call))))
        yield silent


def make_zip_dump(path: Path, title_id: str, root: str = "Game") -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    prefix = root + "/" if root else ""
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr(zipfile.ZipInfo(prefix + "base/exefs/main.npdm", (2024, 5, 6, 7, 8, 10)), npdm(title_id))
        archive.writestr(zipfile.ZipInfo(prefix + "base/exefs/main", (2024, 5, 6, 7, 8, 10)), b"code")
        archive.writestr(zipfile.ZipInfo(prefix + "base/romfs/data.bin", (2024, 5, 6, 7, 8, 12)), b"romfs")
        archive.writestr("__MACOSX/" + prefix + "base/exefs/._main.npdm", b"apple double")
    return path


# ---- Packages and NUPs named without their title ID (identify.py) -------------

# A header key of the tests' own, as a prod.keys line gives it: no console's.
HEADER_KEY = bytes(range(32))
ZELDA = "01007EF00011E000"
# A Switch 2 game nxnative builds from a NUP, with a DLC it took from an
# image of its own (--aoc-dir, nxnative PR #2905).
POKOPIA = "0400A3A01EE4C000"
# A Switch game, and the program of its Nintendo Switch 2 Edition.
WONDER = "010015100B514000"
WONDER_2 = "040015100B514001"


def write_keys(path: Path) -> Path:
    path.write_text(f"master_key_00 = {'00' * 16}\nheader_key = {HEADER_KEY.hex()}\n")
    return path


def xts_encrypt(key: bytes, tweak: bytes, data: bytes) -> bytes:
    """AES-128-XTS, the other way from identify.xts_decrypt."""
    from cartouche_builder.identify import AES128, _double

    cipher, step = AES128(key[:16]), AES128(key[16:]).encrypt(tweak)
    out = bytearray()
    for i in range(0, len(data), 16):
        block = bytes(a ^ b for a, b in zip(data[i : i + 16], step))
        out += bytes(a ^ b for a, b in zip(cipher.encrypt(block), step))
        step = _double(step)
    return bytes(out)


def nca(content_type: int, program_id: str, key: bytes = HEADER_KEY) -> bytes:
    """The first 0x400 bytes of an NCA, its header's sector encrypted as a
    console's are: magic, content type and program ID, nothing else."""
    sector = bytearray(0x200)
    sector[0:4] = b"NCA3"
    sector[5] = content_type
    struct.pack_into("<Q", sector, 0x10, int(program_id, 16))
    return bytes(0x200) + xts_encrypt(key, (1).to_bytes(16, "big"), bytes(sector))


def partition(magic: bytes, files: list[tuple[str, bytes]]) -> bytes:
    """A PFS0 (NSP) or HFS0 (XCI) partition of FILES."""
    names = b"".join(name.encode() + b"\0" for name, _ in files)
    table, offset, name_offset = b"", 0, 0
    for name, data in files:
        entry = struct.pack("<QQI", offset, len(data), name_offset)
        table += entry + (bytes(4) if magic == b"PFS0" else struct.pack("<I", 0x200) + bytes(40))
        offset += len(data)
        name_offset += len(name.encode()) + 1
    return magic + struct.pack("<III", len(files), len(names), 0) + table + names + b"".join(d for _, d in files)


def make_nsp(path: Path, files: list[tuple[str, bytes]]) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(partition(b"PFS0", files))
    return path


def make_xci(path: Path, title_ids: list[str], key: bytes = HEADER_KEY) -> Path:
    """A cartridge dump: its header, and a secure partition with a content
    meta NCA and a program NCA for each title."""
    secure = []
    for i, title_id in enumerate(title_ids):
        secure.append((f"{i:032x}.cnmt.nca", nca(1, title_id, key)))
        secure.append((f"{i + 100:032x}.nca", nca(0, title_id, key)))
    root = partition(b"HFS0", [("update", partition(b"HFS0", [])), ("secure", partition(b"HFS0", secure))])
    head = bytearray(0x200)
    head[0x100:0x104] = b"HEAD"
    struct.pack_into("<Q", head, 0x130, 0x200)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(head) + root)
    return path


def nup_container(packages: list[tuple]) -> bytes:
    """A NUP as its format has it (https://github.com/a55uka/nup, SPEC v1):
    its superblock, its table of contents and the bytes of its files. Each of
    PACKAGES is its title ID and its kind (0 base, 1 update, 2 DLC), then,
    when they are given, its version, its files by their paths, and its
    flags (1: an update made to do without its base game)."""
    records: list[tuple] = []
    folders: list[tuple] = []
    files: list[tuple] = []
    inside: list[tuple[bool, int]] = []
    names, data = bytearray(), bytearray()

    def name(text: str) -> tuple[int, int]:
        at = len(names)
        names.extend(text.encode())
        return at, len(text.encode())

    def file(text: str, content: bytes) -> int:
        at = len(data) if content else 0
        data.extend(content + bytes(-len(content) % 16))
        files.append((*name(text), len(content), at, len(content), hashlib.sha256(content).digest(), bool(content)))
        return len(files) - 1

    def folder(text: str, held: dict) -> int:
        number = len(folders)
        folders.append(())
        entries = [(True, folder(child, what)) if isinstance(what, dict) else (False, file(child, what)) for child, what in sorted(held.items())]
        folders[number] = (*name(text), len(inside), len(entries), 0)
        inside.extend(entries)
        return number

    for title_id, kind, *more in packages:
        version, held, flags = (*more, *(0, None, 0)[len(more):])
        tree: dict = {}
        for path, content in (nup_files(title_id, kind) if held is None else held).items():
            *above, last = path.split("/")
            here = tree
            for part in above:
                here = here.setdefault(part, {})
            here[last] = content
        root = folder("", tree)
        right_in = {part: number for part, number in zip(sorted(tree), (n for _, n in inside[folders[root][2] :])) if isinstance(tree[part], dict)}
        records.append((int(title_id, 16), root, right_in.get("exefs", 0xFFFFFFFF), right_in.get("romfs", 0xFFFFFFFF), version, kind, flags, 0, 0, 0, 0))
    pool = 0x30 + 0x40 * len(records) + 0x18 * len(folders) + 0x50 * len(files) + 4 * len(inside)
    size = pool + len(names)
    blob = 0x80 + size + (-size % 16)
    toc = b"TOC\x01" + struct.pack("<IQQQQQ", len(records), len(folders), len(files), pool, len(names), 0)
    toc += b"".join(struct.pack("<QIIIIBBHIQI20x", *record) for record in records)
    toc += b"".join(struct.pack("<IIIIQ", *record) for record in folders)
    toc += b"".join(struct.pack("<IIQQQ32sBBH12x", at, length, whole, blob + extent if there else 0, held, digest, 0, 0, 0)
                    for at, length, whole, extent, held, digest, there in files)
    toc += b"".join(struct.pack("<I", number if is_folder else len(folders) + number) for is_folder, number in inside) + names
    head = struct.pack("<4sHHQQ32sQQII16s32s", b"NUP\x01", 0x80, 0, 0x80, len(toc), hashlib.sha256(toc).digest(),
                       blob, blob + len(data), len(records), 0, bytes(16), bytes(32))
    return (head + toc).ljust(blob, b"\0") + data


def nup_files(title_id: str, kind: int) -> dict[str, bytes]:
    """The files of a NUP's package, a few bytes: the code and the files of a
    base game or an update, the files of a DLC; none for a record that names
    no game."""
    if not int(title_id, 16):
        return {}
    if kind > 1:
        return {"romfs/bonus.bin": f"files of {title_id}".encode()}
    program = f"{int(title_id, 16) & ~0x800:016X}"
    return {"exefs/main": b"code", "exefs/main.npdm": npdm(program), "romfs/data.bin": f"files of {title_id}".encode()}


def make_nup(path: Path, packages: list[tuple]) -> Path:
    """The NUP of PACKAGES (nup_container) at PATH."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(nup_container(packages))
    return path


def make_romfs_image(path: Path, payload: bytes = b"dlc data") -> Path:
    """A whole DMROMFS1 image of one file, as nxnative packs a DLC's files
    (dm/tools/romfs_image.py): its header, the file, then the index that
    ends it."""
    index = (struct.pack("<QQIHBB", 1, 1, 0, 0, 0, 0)
             + struct.pack("<QQIHBB", 32, len(payload), 0, 8, 1, 0) + b"data.bin")
    header = struct.pack("<8sQQQ", b"DMROMFS1", 32 + len(payload), len(index), 2)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(header + payload + index)
    return path


def make_game_image(path: Path, names: list[str]) -> Path:
    """A whole DMROMFS1 image of the files NAMES of a game, each empty, as
    nxnative packs those of a version: the entries of each folder in a row,
    sorted by name, the folders in the order they come."""
    tree: dict = {}
    for name in names:
        *folders, file = name.split("/")
        here = tree
        for folder in folders:
            here = here.setdefault(folder, {})
        here[file] = None
    entries, at = [("", tree)], 0
    index, pool = b"", b""
    while at < len(entries):
        name, inside = entries[at]
        first, number = (32, 0) if inside is None else (len(entries), len(inside))
        entries += [] if inside is None else sorted(inside.items(), key=lambda entry: entry[0].encode())
        index += struct.pack("<QQIHBB", first, number, len(pool), len(name.encode()), inside is None, 0)
        pool += name.encode()
        at += 1
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<8sQQQ", b"DMROMFS1", 32, len(index + pool), len(entries)) + index + pool)
    return path


def make_ipa(path: Path, info: dict, when=(2026, 11, 9, 21, 15, 52)) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr(zipfile.ZipInfo("Payload/Game.app/Info.plist", when), plistlib.dumps(info))
        archive.writestr("Payload/Game.app/Game", b"binary")
    return path


FAKE_BUILD = r'''#!/usr/bin/env python3
# A stand-in for nxnative's scripts/build_ipa_from_nsp.py: the same options and
# JSON events, and an IPA of a few bytes; with --platform mac-app, a Mac app
# of a few bytes (Contents/Info.plist, MacOS/dmhost), written as nxnative's
# packer writes it: under <app>.partial, then renamed, its reuse key beside.
import argparse, json, os, plistlib, re, struct, subprocess, sys, time, zipfile
from pathlib import Path

ap = argparse.ArgumentParser()
ap.add_argument("nsp_dir")
ap.add_argument("-k", "--keys")
ap.add_argument("--work-dir")
ap.add_argument("-o", "--out")
ap.add_argument("--platform")
ap.add_argument("--progress")
ap.add_argument("-l", "--language")
ap.add_argument("--keep-extracted", action=argparse.BooleanOptionalAction)
ap.add_argument("--gpu")
ap.add_argument("--env-file")
a = ap.parse_args()
repo = Path(__file__).resolve().parents[1]

def ev(**fields):
    fields.setdefault("t", round(time.time(), 3))
    print(json.dumps(fields), flush=True)

def full():
    """The disk of a game FAKE_NO_SPACE or FAKE_MAC_NO_SPACE names is full:
    always, or while what FAKE_NO_SPACE_WHILE names is there."""
    return not os.environ.get("FAKE_NO_SPACE_WHILE") or Path(os.environ["FAKE_NO_SPACE_WHILE"]).exists()

source = Path(a.nsp_dir)
npdm = source / "base/exefs/main.npdm"
program = json.loads(os.environ.get("FAKE_PROGRAMS") or "{}").get(source.name)
if program:
    # A NUP, by its name in FAKE_PROGRAMS (JSON): the title ID of the code it
    # holds, whatever its name and its table say.
    title_id = program
elif npdm.is_file():
    data = npdm.read_bytes()
    offset = struct.unpack_from("<I", data, 0x70)[0]
    title_id = "%016X" % struct.unpack_from("<Q", data, offset + 0x10)[0]
else:
    names = [source.name] + ([p.name for p in source.iterdir()] if source.is_dir() else [])
    found = [m.group(1) for n in names if (m := re.search(r"\[([0-9A-Fa-f]{16})\]", n))]
    # The builder's folder of links to a game's packages is named by its ID.
    found += [source.name] if re.fullmatch(r"[0-9A-F]{16}", source.name) else []
    title_id = "%016X" % (int(found[0], 16) & ~0xFFF)
name = ""
tsv = repo / "dm/games" / title_id / "game.tsv"
if tsv.is_file():
    for line in tsv.read_text().splitlines():
        if line.startswith("name\t"):
            name = line.split("\t", 1)[1]
name = name or source.name
work = Path(a.work_dir)
work.mkdir(parents=True, exist_ok=True)
mac = a.platform == "mac-app"
# The runs, and the options of the last, of each platform.
prefix = "mac_" if mac else ""
if not mac:
    (work / "had_ipa.txt").write_text("yes" if Path(a.out).exists() else "no")
runs = work / f"{prefix}runs.txt"
runs.write_text(runs.read_text() + "run\n" if runs.exists() else "run\n")
(work / f"{prefix}args.json").write_text(json.dumps(sys.argv[1:]))
# As nxnative: the extracted files, the game's icon among them, and a shader cache.
(work / "extract").mkdir(exist_ok=True)
(work / "extract" / "game.bin").write_bytes(b"extracted" * 100)
(work / "extract" / "icon_AmericanEnglish.jpg").write_bytes(b"\xff\xd8\xff icon")
(work / "shader").mkdir(exist_ok=True)
(work / "shader" / "cache.bin").write_bytes(b"shader" * 50)
ev(ev="stage", k=1, n=2, name="extract", step="")
ev(ev="progress", k=1, name="extract", step="", done=1, total=2, unit="", est=False, note="", frac=0.5, eta=3, elapsed=0.1)
ev(ev="stage_end", k=1, name="extract", ok=True, summary="", elapsed=0.1)
print("not json: a tool's own line", flush=True)
print("a warning on stderr", file=sys.stderr, flush=True)
commit = subprocess.run(["git", "-C", str(repo), "rev-parse", "--short=12", "HEAD"], capture_output=True, text=True).stdout.strip()
ev(ev="game", title_id=title_id, name=name, version="1.0.0", bundle_id="org.nxnative." + title_id.lower(), out=a.out, icon=str(work / "extract" / "icon_AmericanEnglish.jpg"))
# A game whose files FAKE_FILES has (JSON, by its title ID: the path of an image
# of them), in one image for its version, before the first words nxnative says
# once they are unpacked. The rest of a build takes minutes: here, until the
# test has heard them, by the file FAKE_HEARD names, two minutes at most.
image = json.loads(os.environ.get("FAKE_FILES") or "{}").get(title_id)
if image:
    (work / "extract" / "v0").mkdir(exist_ok=True)
    (work / "extract" / "v0" / "RomFS.img").write_bytes(Path(image).read_bytes())
    ev(ev="say", msg=time.strftime("[%H:%M:%S] ") + "game language: en-US (American English)")
    deadline = time.monotonic() + 120
    while os.environ.get("FAKE_HEARD") and not Path(os.environ["FAKE_HEARD"]).exists() and time.monotonic() < deadline:
        time.sleep(0.02)
# An OpenGL game, by its title ID in FAKE_GL (JSON): "holds", the shaders its
# files hold, and "makes", those it puts together as it starts. As nxnative
# does it: a game without a profile, or built from one of another version
# ("derived"), has its own in the build folder; the library has the shaders of
# its files, and those of a capture, the game booted on the Mac, for a profile
# that lists some (gl_capture.tsv) or a game whose files hold none. A capture
# ends once it has those of the list, or without one half a second after the
# last; it fails after "limit" seconds, or when the game ends by itself, for
# want of one of the list, or of any without one, and when the Mac host does
# not build ("no_host"). A game "stops" once it made its own, or where it
# calls a function nxnative does not have, one of those it "needs" (how many
# shaders it made before, by function): at address 0, but with the stand-ins
# of DM_GL_STUBS. Metal takes the shaders of the library but those "refused".
# "fixed": the game draws with fixed-function calls; "programs": it has
# another program.
library = []
gl = json.loads(os.environ.get("FAKE_GL") or "{}").get(title_id)
if gl:
    import hashlib, shutil
    say = lambda message: ev(ev="say", msg=time.strftime("[%H:%M:%S] ") + message)
    key = lambda text: hashlib.sha256(text.encode()).hexdigest()[:16] + ".vert"
    keys = lambda folder: {p.name for p in folder.glob("*") if re.fullmatch(r"[0-9a-f]{16}\.(vert|frag)", p.name)}
    profile, own = tsv.parent, work / "profile" / title_id
    if not tsv.is_file():
        say("[RED] provisional game profile: values guessed from the survey, the game may not boot; bring it up per docs/agents after packing")
        say(f"game profile: {title_id} (provisional: {own})")
        profile = own
    else:
        say(f"game profile: {title_id}")
        if gl.get("derived"):
            say(f"derived game profile for v0 (1.0.0): {own}")
            profile = own
    profile.mkdir(parents=True, exist_ok=True)
    lines = (profile / "gl_capture.tsv").read_text().splitlines() if (profile / "gl_capture.tsv").is_file() else []
    want = {line.strip() for line in lines if line.strip() and not line.startswith("#")}
    if gl.get("programs"):
        say("==== program 1")
    why = "main imports EGL and names OpenGL fixed-function calls, with no GLSL found" if gl.get("fixed") else "EGL and GLSL evidence select the host's OpenGL shader path (dm/gfx/gl/hle_gl.m)"
    say(f"OpenGL game ({why}): gl_shaders.py translates the shaders instead of the NVN shader chain")
    texts, captured = list(gl.get("holds", [])), work / "extract/v0/gl_capture"
    if not gl.get("fixed") and (want or not texts):
        ev(ev="stage", k=2, n=3, name="GL shader capture", step="building the Mac host")
        if want and keys(captured) >= want:
            say(f"reusing the captured run-time shaders: {captured}")
        elif gl.get("no_host"):
            ev(ev="say", msg=f"[RED] build_mac.sh exit code 1 (full output: {work / 'logs' / 'build_mac.log'})")
            sys.exit(1)
        else:
            partial = Path(f"{captured}.partial")
            shutil.rmtree(partial, ignore_errors=True)
            partial.mkdir(parents=True)
            ev(ev="step", k=2, n=3, name="GL shader capture", step="booting the game")
            say(f"booting the game in the Mac host to capture the GLSL shaders it puts together at run time \u2192 {captured}")
            makes, crash = gl.get("makes", []), "addr=0x18 pc=main+0x195500 lr=main+0x279794" if gl.get("stops") else ""
            output = ["[dm] [gl] eglGetProcAddress: 500 names asked, 66 implemented, 434 not implemented (last glWindowPos3sv)"]
            for function, before in gl.get("needs", {}).items():
                if os.environ.get("DM_GL_STUBS") == "1":
                    output.append(f"[dm] [gl] [RED] {function} called: not implemented, returns 0 (x0=0x1 x1=0 x2=0x16f5a8c40)")
                else:
                    makes, crash = makes[:before], "addr=0 pc=0 lr=main+0x237d90"
                    break
            if crash:
                # The host's last words, of which nxnative says twelve lines.
                output += [f"[dm] CRASH sig=11 {crash} sp=0x16f5a8c00"] + [f"[dm] stack +{8 * n:#x}: main+{0x237d44 + n:#x}" for n in range(16)]
            log = work / "logs" / "gl_capture.log"
            log.parent.mkdir(exist_ok=True)
            log.write_text("\n".join(output) + "\n")
            # Each under its name once it is compiled.
            made = [(partial / f"{key(text)}.1.tmp", partial / key(text)) for text in makes]
            for (part, _), text in zip(made, makes):
                part.write_text(text)
            for part, shader in made:
                part.rename(shader)
            began = time.time()
            got = keys(partial)
            while not crash and time.time() - began < gl.get("limit", 60):
                got = keys(partial)
                if got >= want if want else got and time.time() - began > 0.5:
                    break
                time.sleep(0.02)
            if crash and not (want and got >= want):
                ev(ev="say", msg=f"[RED] the game stopped after {time.time() - began:.0f} s in the Mac host (exit 139): its shaders are incomplete and the IPA will not get further; "
                   f"---- last lines of {log} ----\n" + "\n".join(output[-12:]))
            if not got or not got >= want:
                ev(ev="say", msg=f"[RED] captured only {len(got)} run-time shaders" + (f", the profile needs {len(want)}" if want else "") + f" (host output: {log})")
                sys.exit(1)
            shutil.rmtree(captured, ignore_errors=True)
            partial.rename(captured)
        texts += [(captured / name).read_text() for name in keys(captured)]
        ev(ev="stage_end", k=2, n=3, name="GL shader capture", ok=True, summary=f"{len(keys(captured))} shaders", elapsed=0.1)
    ev(ev="stage", k=2, n=2, name="GL shaders", step="checking the inputs")
    if set(texts) & set(gl.get("refused", [])):
        ev(ev="say", msg=f"[RED] gl_shaders.py exit code 1 (full output: {work / 'logs' / 'gl_shaders.log'})")
        sys.exit(1)
    library = sorted({key(text) for text in texts})
    ev(ev="stage_end", k=2, n=2, name="GL shaders", ok=True, summary=f"{len(library)} shaders for the Mac and iOS", elapsed=0.1)
    ev(ev="stage", k=2, n=2, name="prepare Xcode", step="")
# As nxnative's shader split (split_shaders), for an IPA and a Mac app alike:
# the tables it makes of the game's shaders are checked against those of its
# profile. The fake splitter says how it reads them ("reads: last" in
# dm/gfx/tools/shader_split.py), and the profile's tables how they were split
# ("split by: last" in dm/games/<ID>/shader_map.tsv): different, the build
# stops, as Mario Kart World's at nxnative 8d62601f (16 November 2026), whose
# splitter kept the first copy of a shader main holds twice, not the last.
splitter, tables = repo / "dm/gfx/tools/shader_split.py", repo / "dm/games" / title_id / "shader_map.tsv"
if splitter.is_file() and tables.is_file():
    ev(ev="stage", k=2, n=2, name="shader split", step="splitting")
    reads, split_by = re.search(r"reads: (\w+)", splitter.read_text()), re.search(r"split by: (\w+)", tables.read_text())
    if reads and split_by and reads.group(1) != split_by.group(1):
        ev(ev="say", msg=f"[RED] the split shader tables differ from game profile {title_id}'s:\n"
           "shader_map.tsv: 36 row(s) only in the profile, 36 only in the split\n"
           "profile: vs_main.bin\t2\tvertex\tcbc9002c858e8a64\tmain#BNSH@0x3328000#var13 / split: ps_main.bin\t0\tpixel\t2fd34ddcf16ac1a7\tmain#BNSH@0x3328000#var0\n"
           "Either these game files are not the versions the profile registers, or shader_split.py now reads them differently and the profile's tables "
           f"were not split again (the split's tables: {work / 'shaders.partial' / 'tables'})")
        sys.exit(1)
    ev(ev="stage_end", k=2, n=2, name="shader split", ok=True, summary="", elapsed=0.1)
if mac:
    if not a.out.endswith(".app"):
        ev(ev="say", msg=f"[RED] the Mac app (-o / OUT_IPA) must end in .app: {a.out}")
        sys.exit(1)
    if os.environ.get("FAKE_MAC_FAIL") == title_id:
        ev(ev="stage", k=2, n=3, name="Mac host", step="building")
        ev(ev="say", msg="[RED] the Mac host did not build (exit 1): see mac_host.log")
        sys.exit(1)
    if os.environ.get("FAKE_MAC_NO_SPACE") == title_id and full():
        ev(ev="stage", k=3, n=3, name="Mac app", step="starting")
        ev(ev="say", msg=f"---- last lines of mac_app.log ----\nthe app needs 12.3 GB on the volume of {Path(a.out).parent} (no APFS clones from the build there) and 0.1 GB are free")
        ev(ev="say", msg="[RED] pack_app.py failed (exit 1): see mac_app.log")
        sys.exit(1)
    if os.environ.get("FAKE_MAC_SLEEP") and os.environ.get("FAKE_SLEEP_ONLY", title_id) == title_id:
        ev(ev="stage", k=2, n=3, name="Mac shaders", step="")
        for _ in range(int(os.environ["FAKE_MAC_SLEEP"]) * 10):
            time.sleep(0.1)
    ev(ev="stage", k=3, n=3, name="Mac app", step="starting")
    if os.environ.get("FAKE_MAC_NO_APP") == title_id:
        ev(ev="stage_end", k=3, n=3, name="Mac app", ok=True, summary="", elapsed=0.1)
        sys.exit(0)
    import shutil
    app = Path(a.out)
    partial, old = Path(f"{app}.partial"), Path(f"{app}.old")
    shutil.rmtree(partial, ignore_errors=True)
    (partial / "Contents" / "MacOS").mkdir(parents=True)
    (partial / "Contents" / "Resources").mkdir()
    (partial / "Contents" / "Info.plist").write_bytes(plistlib.dumps({
        "DMCommit": commit, "DMChain": "abcdef012345", "DMTitleID": title_id, "DMSaveSyncChoice": 1,
        "CFBundleShortVersionString": "1.0.0", "CFBundleIdentifier": "org.nxnative.mac." + title_id.lower(),
        "CFBundleName": name, "CFBundleExecutable": "nxnative"}))
    (partial / "Contents" / "MacOS" / "nxnative").write_bytes(b"launcher " + commit.encode())
    (partial / "Contents" / "MacOS" / "dmhost").write_bytes(b"host " + commit.encode())
    (partial / "Contents" / "Resources" / "romfs.img").write_bytes((work / "extract" / "game.bin").read_bytes())
    if library:
        (partial / "Contents" / "Resources" / "gl_shaders.tsv").write_text("\n".join(library))
    if a.env_file:
        (partial / "Contents" / "Resources" / "dm").mkdir()
        shutil.copyfile(a.env_file, partial / "Contents" / "Resources" / "dm" / "env.txt")
    if app.exists():
        os.rename(app, old)
    os.rename(partial, app)
    shutil.rmtree(old, ignore_errors=True)
    Path(f"{app}.key").write_text(commit + "\n")
    ev(ev="stage_end", k=3, n=3, name="Mac app", ok=True, summary=app.name, elapsed=0.1)
    ev(ev="say", msg=f"done: {app} (0.0 GB); open it from Finder. Its save is in ~/Library/Application Support/nxnative/{title_id}/")
    sys.exit(0)
if os.environ.get("FAKE_FAIL") == title_id:
    ev(ev="say", msg="[RED] the fake build failed on purpose")
    sys.exit(1)
if os.environ.get("FAKE_NO_SPACE") == title_id and full():
    ev(ev="say", msg="[RED] " + (os.environ.get("FAKE_NO_SPACE_SAYS") or f"less than 32 GB free on the volume of {work}"))
    sys.exit(1)
if os.environ.get("FAKE_DAMAGED") == title_id:
    ev(ev="stage", k=2, n=2, name="unpack v131072", step="")
    ev(ev="say", msg="[RED] v131072: 3 file(s) whose bytes do not start as their names promise (a .zs file that is not a zstd stream), so the game files are damaged:\n"
       "  romfs/Texture/a.zs (12,288 bytes, starts 000000)\nPack again from a good copy of the game (--allow-damaged packs these files as they are)")
    sys.exit(1)
if os.environ.get("FAKE_METAL") == title_id:
    # As nxnative's check_metal, after its check of the files and with no
    # stage of its own, with the Xcode the Mac builds with: FAKE_XCODE.
    ev(ev="stage", k=2, n=2, name="check v131072 files", step="")
    selected = os.environ.get("FAKE_XCODE", "27.1")
    ev(ev="say", msg="[RED] this Mac's Metal compiler is not the one the shaders were tested with (dm/gfx/tools/dmsh_chain.lock): "
       "metal_iphoneos Apple metal version 32023.620 (metalfe-32023.620) (tested: Apple metal version 32023.850 (metalfe-32023.850)). "
       "Untested compilers are unsupported (GitHub issue #242). The Metal compiler is the selected Xcode's "
       f"(selected: Xcode {selected} in /Applications/Xcode.app/Contents/Developer): install Xcode 27.2 (macOS 26.6 or later) "
       "from https://developer.apple.com/download/all/ (beside a newer Xcode, as /Applications/Xcode-27.2.app), select it "
       "(sudo xcode-select -s /Applications/Xcode-27.2.app, or DEVELOPER_DIR=/Applications/Xcode-27.2.app/Contents/Developer for one build), "
       "then download its Metal toolchain (xcodebuild -downloadComponent MetalToolchain), "
       "or ALLOW_OTHER_METAL = True (--allow-other-metal) to build with this one anyway")
    sys.exit(1)
if os.environ.get("FAKE_CRASH") == title_id:
    print("Traceback (most recent call last):\n  File \"build_ipa_from_nsp.py\", line 1, in <module>\nKeyError: 'icon'", file=sys.stderr, flush=True)
    ev(ev="say", msg="[RED] KeyError: 'icon'")
    sys.exit(1)
# As nxnative's commit of 11 November 2026: the iOS app does not link, for
# every game (a BROKEN file in the checkout), or for one at any commit.
broken = (repo / "BROKEN").exists() and os.environ.get("FAKE_BROKEN_ONLY", title_id) == title_id
if broken or os.environ.get("FAKE_APP_BUILD") == title_id:
    ev(ev="stage", k=2, n=2, name="app build", step="starting")
    print("Undefined symbols for architecture arm64: \"_probe_atrace\"", file=sys.stderr, flush=True)
    ev(ev="say", msg="[RED] xcodebuild failed (exit 65): see the app build's log")
    sys.exit(1)
if os.environ.get("FAKE_HOLD") and os.environ.get("FAKE_SLEEP_ONLY", title_id) == title_id:
    # Until the test lets the build go on, by the file FAKE_HOLD names,
    # however long the rest takes on a busy runner; two minutes at most.
    ev(ev="stage", k=2, n=2, name="shaders", step="")
    deadline = time.monotonic() + 120
    while not Path(os.environ["FAKE_HOLD"]).exists() and time.monotonic() < deadline:
        time.sleep(0.05)
if os.environ.get("FAKE_SLEEP") and os.environ.get("FAKE_SLEEP_ONLY", title_id) == title_id:
    ev(ev="stage", k=2, n=2, name="shaders", step="")
    for _ in range(int(os.environ["FAKE_SLEEP"]) * 10):
        time.sleep(0.1)
ev(ev="stage", k=2, n=2, name="pack", step="")
# The pipeline archive of an NVN game, for the GPUs --gpu names. Without it,
# nxnative makes none; before its f7e37e30, whose table of settings has the
# Metal 4 path follow the profile, it made one for a profile with pso_mtl4 on,
# for its pso_gpu, else for g18p (dm/games/game.py). Each GPU in turn
# (pso_offline.py): metal-tt fails for those FAKE_METAL_TT names ("<title
# ID>:g20p,g21p"), and at the first of them the app has no archive at all, as
# build_ipa.sh packs it. nxnative then says that it failed, and not for which
# GPU: only its packer's log has that, as it has all that these two write.
archives, packer, making = [], [], work / "ipa/build/ios/pso"
settings, profile_says = repo / "dm/games/settings.tsv", dict(row.split("\t", 1) for row in tsv.read_text().splitlines() if "\t" in row) if tsv.is_file() else {}
asked = a.gpu or "none"
if not a.gpu and settings.is_file() and "DM_GAME_PSO_MTL4" in settings.read_text() and profile_says.get("pso_mtl4") == "on":
    asked = ",".join(profile_says.get("pso_gpu", "g18p").split())
if asked != "none" and not gl:
    import shutil
    (making / "work").mkdir(parents=True, exist_ok=True)
    (making / "work" / "bases.mtl4-json").write_text("{}")
    who, _, unknown = os.environ.get("FAKE_METAL_TT", "").partition(":")
    ev(ev="say", msg=f"pipeline archive: {asked} (made on this Mac with metal-tt, target iOS SDK major; omit --gpu or pass --gpu none to leave it out)")
    packer.append(f"[12:00:01] pipeline archive for {asked} (metal-tt; minutes when its inputs changed)")
    for g in dict.fromkeys("applegpu_" + g.removeprefix("applegpu_") for g in asked.split(",")):
        packer.append(f"[12:00:02] pso_offline: {g}: metal-tt, 15767 bases, 68 compute pipelines (minutes) ...")
        if who == title_id and g.removeprefix("applegpu_") in unknown.split(","):
            failed = "[RED] pipeline archive: pso_offline.py failed (its output is above); the app is built without one and the device builds its pipeline bases on its first start (DM_PSO_GPUS=none skips this step)"
            packer += [f"[RED] pso_offline: metal-tt failed for {g} (exit 1): applegpu-nt: error: unknown target {g}", "[12:00:03] " + failed]
            ev(ev="say", msg=failed)
            archives = []
            break
        archives.append(g)
        packer.append(f"[12:00:04] pso_offline: {g}: 653 MB in 252 s")
    shutil.rmtree(making / "bundle", ignore_errors=True)
    if archives:
        (making / "bundle").mkdir()
        for g in archives:
            (making / "bundle" / f"{g}.mtl4a").write_bytes(b"archive of " + g.encode())
    if os.environ.get("FAKE_NO_SPACE_FOR_ARCHIVE") == title_id and full():
        # The disk fills up as the IPA takes the archive too.
        ev(ev="say", msg=f"[RED] less than 5 GB free on the volume of {work}")
        sys.exit(1)
(work / "logs").mkdir(exist_ok=True)
(work / "logs" / "build_ipa.log").write_text("".join(line + "\n" for line in [*packer, "[12:00:05] xcodebuild (Release, unsigned, iPhone + iPad)"]))
# The commit the IPA says it was built from, as nxnative's packer reads it:
# the checkout's at the end of the build, as at its start, unless something
# moved the checkout while the game built.
commit = subprocess.run(["git", "-C", str(repo), "rev-parse", "--short=12", "HEAD"], capture_output=True, text=True).stdout.strip()
if os.environ.get("FAKE_NO_IPA") == title_id:
    ev(ev="stage_end", k=2, n=2, name="pack", ok=True, summary="", elapsed=0.1)
    sys.exit(0)
out = Path(a.out)
out.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(out, "w") as archive:
    archive.writestr("Payload/Game.app/Info.plist", plistlib.dumps({
        "DMCommit": commit, "DMChain": "abcdef012345", "DMTitleID": title_id,
        "CFBundleShortVersionString": "1.0.0", "CFBundleIdentifier": "org.nxnative." + title_id.lower(),
        "CFBundleDisplayName": name}))
    archive.writestr("Payload/Game.app/Game", b"binary " + commit.encode())
    for g in archives:
        archive.write(making / "bundle" / f"{g}.mtl4a", f"Payload/Game.app/pso/{g}.mtl4a")
    if library:
        archive.writestr("Payload/Game.app/msl/gl/gl_shaders.tsv", "\n".join(library))
    if a.env_file:
        archive.write(a.env_file, "Payload/Game.app/dm/env.txt")
ev(ev="stage_end", k=2, n=2, name="pack", ok=True, summary="", elapsed=0.1)
if a.keep_extracted is False:
    # Minutes after the game event in a real build: time for the builder to
    # read it, and keep the icon it names.
    import shutil
    time.sleep(0.3)
    shutil.rmtree(work / "extract")
sys.exit(0)
'''


def git(repo: Path, *args: str) -> str:
    return subprocess.run(["git", *args], cwd=repo, capture_output=True, text=True, check=True, env={**os.environ, **GIT_ENV}).stdout.strip()


def commit(repo: Path, message: str, files: dict[str, str | None]) -> str:
    """Commits FILES, by their text; None removes one."""
    for name, text in files.items():
        path = repo / name
        if text is None:
            path.unlink()
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "-m", message)
    return git(repo, "rev-parse", "HEAD")


def make_engine_remote(folder: Path, games: dict[str, str]) -> Path:
    """A git repository laid out as nxnative: its build script, profiles and
    Python requirements."""
    folder.mkdir(parents=True)
    git(folder, "init", "-q", "-b", "main")
    files = {
        "scripts/build_ipa_from_nsp.py": FAKE_BUILD,
        ".github/requirements/tools.txt": "# none for the fake\n",
        "dm/host/host.c": "int main(void) { return 0; }\n",
        "dm/gfx/nvn/dmsh_chain.h": "#define DMSH_CHAIN \"abcdef012345\"\n",
        "README.md": "# nxnative (fake)\n",
    }
    for title_id, name in games.items():
        files[f"dm/games/{title_id}/game.tsv"] = f"# {name}\ntitle_id\t{title_id}\nname\t{name}\nipa\t{name.replace(' ', '')}.ipa\n"
    commit(folder, "Initial commit", files)
    return folder


# What git says of nxnative out of reach (LC_ALL=C).
NO_NETWORK = "fatal: unable to access 'https://github.com/seedds/nxnative.git/': Could not resolve host: github.com\n"


def out_of_reach(said: str = NO_NETWORK):
    """nxnative's repository out of reach: git fetch fails, saying SAID, and
    everything else is as it was."""
    run = subprocess.run

    def cut(args, *rest, **options):
        if list(args[:2]) == ["git", "fetch"]:
            return subprocess.CompletedProcess(args, 128, "", said)
        return run(args, *rest, **options)

    return mock.patch.object(subprocess, "run", cut)


# What makes the fake nxnative fail, sleep, wait for the test (FAKE_HOLD,
# FAKE_HEARD) or end without an IPA (or a Mac app), for a game, or build an
# OpenGL one, one with files of its own (FAKE_FILES), or another program than
# the one a NUP is named after.
FAKES = ("FAKE_FAIL", "FAKE_SLEEP", "FAKE_SLEEP_ONLY", "FAKE_HOLD", "FAKE_NO_IPA", "FAKE_NO_SPACE", "FAKE_NO_SPACE_WHILE", "FAKE_NO_SPACE_SAYS",
         "FAKE_DAMAGED", "FAKE_METAL", "FAKE_XCODE", "FAKE_CRASH", "FAKE_APP_BUILD", "FAKE_BROKEN_ONLY", "FAKE_MAC_FAIL", "FAKE_MAC_NO_SPACE",
         "FAKE_MAC_SLEEP", "FAKE_MAC_NO_APP", "FAKE_METAL_TT", "FAKE_NO_SPACE_FOR_ARCHIVE", "FAKE_GL", "FAKE_PROGRAMS", "FAKE_FILES", "FAKE_HEARD")


class _ListedOtherwise:
    """An entry of listed_otherwise's disk."""

    def __init__(self, entry: os.DirEntry) -> None:
        self.entry = entry
        self.name = unicodedata.normalize("NFD", entry.name)

    def is_dir(self, *, follow_symlinks: bool = True) -> bool:
        return self.entry.is_dir(follow_symlinks=follow_symlinks)

    def stat(self, *, follow_symlinks: bool = True) -> os.stat_result:
        if self.name != self.entry.name:
            raise FileNotFoundError(errno.ENOENT, os.strerror(errno.ENOENT), self.name)
        return self.entry.stat(follow_symlinks=follow_symlinks)


@contextlib.contextmanager
def listed_otherwise():
    """A disk that lists a name with an accent in another form (decomposed)
    than the one it opens, as shutil.rmtree reads a folder: what it holds by
    that name is not there when it goes to remove it."""
    scandir = os.scandir

    @contextlib.contextmanager
    def listed(folder: int):
        with scandir(folder) as entries:
            yield [_ListedOtherwise(entry) for entry in entries]

    with mock.patch.object(os, "scandir", lambda folder=".": listed(folder) if isinstance(folder, int) else scandir(folder)):
        yield


def refused_agent():
    """macOS refusing the nightly run's agent: the LaunchAgents folder of the
    player's session is another account's, as an app's installer may leave
    it. (The tests may run as root, which writes everywhere.)"""
    def refuse(path: Path, data: bytes) -> None:
        raise PermissionError(errno.EACCES, "Permission denied", str(path))

    return mock.patch.object(Path, "write_bytes", refuse)


class Home(unittest.TestCase):
    """A test with a builder home, a home folder and a launch agents folder of its own."""

    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = Path(self._tmp.name)
        self._env = {k: os.environ.get(k) for k in ("HOME", "CARTOUCHE_BUILDER_HOME", "CARTOUCHE_BUILDER_AGENTS", "CARTOUCHE_BUILDER_LANG", "CARTOUCHE_BUILDER_QUIET",
                                                  "CARTOUCHE_BUILDER_CRASHING", *FAKES)}
        # A home folder of the test's own: what another app left in the
        # player's Library is never read, and the tests show it.
        os.environ["HOME"] = str(self.tmp / "user")
        os.environ["CARTOUCHE_BUILDER_HOME"] = str(self.tmp / "home")
        os.environ["CARTOUCHE_BUILDER_AGENTS"] = str(self.tmp / "agents")
        os.environ["CARTOUCHE_BUILDER_LANG"] = "en"
        os.environ["CARTOUCHE_BUILDER_QUIET"] = "1"
        # The project's list of the commits that crash a game is not read:
        # a test that wants one gives its own (crashing.py).
        os.environ["CARTOUCHE_BUILDER_CRASHING"] = ""
        for fake in FAKES:
            os.environ.pop(fake, None)
        from cartouche_builder import i18n, macapps, shares

        i18n.set_language("en")
        # On a Mac, macOS is asked neither to mount a test's NAS, which is on
        # no network and holds the test two minutes, nor for Time Machine's
        # mark, about eleven seconds each time on the CI's. Their own tests
        # ask for them (test_shares.py, test_macapps.py), and the end-to-end
        # tests run the engine as a program, with the mark.
        self.enterContext(mock.patch.object(shares, "reconnect", lambda paths, known, wait=60.0, log=None: None))
        self.enterContext(mock.patch.object(macapps, "TMUTIL", str(self.tmp / "no tmutil")))

    def tearDown(self) -> None:
        for key, value in self._env.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        self._tmp.cleanup()
