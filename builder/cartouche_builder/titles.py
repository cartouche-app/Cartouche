"""Title IDs: in file names, in a game's NPDM, and the base game they belong to."""

from __future__ import annotations

import re
import struct

# 16 hex digits standing alone, as in "Game [0100152000022000][v0].nsp".
BRACKETED = re.compile(r"\[([0-9A-Fa-f]{16})\]")
BARE = re.compile(r"(?<![0-9A-Fa-f])([0-9A-Fa-f]{16})(?![0-9A-Fa-f])")
# A tag one digit short, as some folder names have it: resolved only when
# nxnative has a profile for the ID with a 0 added (never guessed).
SHORT_BRACKETED = re.compile(r"\[([0-9A-Fa-f]{15})\]")
TAGS = re.compile(r"\s*\[[^\]]*\]")
# How a Switch 2 program's title ID starts, where a Switch game's has 01.
SWITCH_2 = "04"


def is_title_id(text: str) -> bool:
    return len(text) == 16 and all(c in "0123456789abcdefABCDEF" for c in text)


def base_title_id(title_id: str) -> str:
    """The application a package's title ID belongs to.

    An update is the application's ID with 0x800 in its low 12 bits; add-on
    content is the application's ID plus 0x1000, plus its index.
    """
    value = int(title_id, 16)
    low = value & 0xFFF
    if low == 0:
        return f"{value:016X}"
    if low == 0x800:
        return f"{value & ~0xFFF:016X}"
    return f"{(value & ~0xFFF) - 0x1000:016X}"


def game_title_id(title_id: str) -> str:
    """The title ID nxnative gives the game a package of TITLE_ID is part of:
    its application's, or, for a Switch 2 program, that program's own.

    An application may hold several programs, each under its ID plus the
    program's index. A Switch game's Switch 2 program is one of them, with 04
    for 01 (0400000000010000 for 0100000000010000), and with the index of its
    upgrade pack for a game that has a Nintendo Switch 2 Edition
    (040015100B514001 for 010015100B514000); its DLC keep the Switch game's
    ID, the upgrade pack too
    (https://switchbrew.org/wiki/Switch_2:_Title_list/Games).
    """
    value = int(title_id, 16)
    if value & 0x1000:
        return base_title_id(title_id)  # a DLC's
    program = f"{value & ~0x800:016X}"  # an update has its program's, plus 0x800
    return program if program.startswith(SWITCH_2) else f"{value & ~0xFFF:016X}"


def application_id(title_id: str) -> str:
    """What all the packages of one game share, whatever console each is for:
    the ID its application has, or would have, on the Switch."""
    return f"{0x0100_0000_0000_0000 | int(title_id, 16) & 0x00FF_FFFF_FFFF_E000:016X}"


def ids_in_name(name: str) -> list[str]:
    """The title IDs a file or folder name carries, bracketed ones first."""
    found = [m.upper() for m in BRACKETED.findall(name)]
    found += [m.upper() for m in BARE.findall(name) if m.upper() not in found]
    return found


def label(name: str) -> str:
    """A folder or file name without its [tags] and extension, for display."""
    stem = name
    for suffix in (".nsp", ".xci", ".nsz", ".xcz", ".nup", ".zip", ".ipa"):
        if stem.lower().endswith(suffix):
            stem = stem[: -len(suffix)]
            break
    cleaned = TAGS.sub("", stem).strip(" ._-")
    return cleaned or stem


def npdm_title_id(data: bytes) -> str | None:
    """The program ID in the ACI0 section of a main.npdm, or None: an
    application's, or a Switch 2 program's (game_title_id)."""
    if len(data) < 0x78 or data[:4] != b"META":
        return None
    offset, size = struct.unpack_from("<II", data, 0x70)
    if size < 0x18 or offset + 0x18 > len(data) or data[offset : offset + 4] != b"ACI0":
        return None
    program_id = struct.unpack_from("<Q", data, offset + 0x10)[0]
    title_id = f"{program_id:016X}"
    return title_id if program_id and game_title_id(title_id) == title_id else None
