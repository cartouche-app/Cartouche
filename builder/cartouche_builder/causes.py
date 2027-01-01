"""Why a game was not built, as one name the app's measurements may send.

A cause is a name the builder gives, never the error's words, a path or a
line of a log (docs/privacy.md). The player reads the error itself, which
the builder words for the causes the player can act on (words):

  no_space    a disk filled up (disks.py): skipped, tried again next time
  metal       nxnative refused this Mac's Metal compiler, the selected Xcode's:
              not the one its shaders were tested with (an older Xcode than
              the one it names, most often), or from 15 December 2026 one
              older than its minimum. The Mac's doing, not the game's:
              skipped, tried again next time
  damaged     the game's files are damaged: nxnative's check of a NUP's or a
              dump's files, a NUP's SHA-256, a package's hashes, or a package
              it could not read at all
  old_keys    prod.keys lack the key of a newer firmware, which the game's
              packages need: older than the game. The player's to change, as
              for wrong_keys: tried again once they did (state.Attempt.keys)
  wrong_keys  prod.keys open none of the game's packages: not a console's
              prod.keys, or not all of it
  no_ticket   a package without the ticket its own key is read from
  no_base     an update or DLC, without the game itself
  needs_update  the game in a version nxnative does not build, with an update
              it builds: a 32-bit program, which no iPhone and no Mac with
              Apple silicon runs, a base read only with its update, or a
              profile that asks for one the files lack
  bits        a 32-bit program, of which nxnative knows no other version, and
              which it does not translate (it does for a few games, those of
              its profiles with "arch 32")
  several_games  several games in one folder, or in one file
  no_game     files that hold no game, no update and no DLC nxnative can take
  app_build   nxnative's iOS app did not build (its "app build" stage, Xcode):
              what a commit of nxnative can break for every game (fallback.py)
  tables      nxnative's shader split made other tables of the game's shaders
              than its profile's (its "shader split" stage): what a commit of
              nxnative changing the splitter can break for one game, built
              then from the commit before (fallback.py), or files that are
              not the version the profile registers
  crashed     nxnative's script ended on an exception of its own
  signal      nxnative ended on a signal (killed, out of memory?)
  refused     nxnative refused the builder's options (exit code 2)
  no_start    nxnative's script did not start
  no_ipa      nxnative ended without an IPA
  nxnative    another error nxnative said
  zip         a zipped dump that could not be unpacked, or of another game
  no_room     less room for the build folders than the settings keep
  disk        a disk that did not read or write (an input/output error, a
              drive or a share gone: disks.is_failing), not the builder's
              code
  keys        packages, and no prod.keys
  stopped     stopped by the player
  builder     an error in the builder's own code
"""

from __future__ import annotations

import re
from pathlib import Path

from . import disks
from .failure import name
from .i18n import t

APP_BUILD = "app build"  # nxnative's stage that builds the iOS app with Xcode

# What nxnative says of damaged game files: its check of a NUP's or a dump's
# files (check_formats), a NUP's table of contents or files that do not match
# their SHA-256 or size (pack_nup.py), and a package cut short, or whose
# files fail its NCAs' hashes, which nx_extract finds as it extracts it and
# ends with exit code 3 for (dm/tools/nx_extract/Program.cs), why in the last
# lines of its log: "[RED] the NSP is damaged: 3 files fail the NCA's hash
# check (an incomplete copy or a broken download); ...".
DAMAGED = re.compile(
    r"the game files are damaged|Pack again from a good copy|\(damaged file\)|copied or downloaded partly|NCA hash|nx_extract exit code 3\b",
    re.IGNORECASE,
)
# "v131072: 3 file(s) whose bytes do not start as their names promise": the
# version of the game (v0, its base) whose files are damaged.
DAMAGED_VERSION = re.compile(r"^(v\d+): \d+ file\(s\) whose bytes", re.MULTILINE)
# "[RED] the NSP is damaged: Game [...].nsp: truncated PFS0 header; copy or
# download the complete package again": the package cut short. Of files that
# fail their hashes, it says how many, not in which package.
DAMAGED_PACKAGE = re.compile(r"^\[RED\] the NSP is damaged: (.+?): (?:truncated|invalid|PFS0) ", re.MULTILINE)

# What nxnative says, before it builds anything, of packages that prod.keys
# do not open (nx_extract, MissingKey and Fit): "Game [...].nsp (and 2 more
# files): prod.keys has no key_area_key_application_14 (master key 14, which
# came with firmware 21.0.0): the keys are older than the game; dump
# prod.keys again from a console on firmware 21.0.0 or later", or "which came
# with a firmware after 21.0.0" for a key newer than those it knows. And of a
# package that has a key of its own, in its ticket: "Game [...].nsp: no title
# key for rights ID 0100...: the package has no common ticket for it". From
# 23 to 27 December 2026, 45 builds of packages ended as nxnative read them,
# on 8 Macs: their players read these words, the measurements "nxnative".
OLD_KEYS = re.compile(r": prod\.keys has no \w+")
KEYS_FIRMWARE = re.compile(r"which came with firmware (\d+(?:\.\d+)*)\)")
NO_TICKET = re.compile(r": no title key for rights ID ")
CLOSED_PACKAGE = re.compile(r"^(?:\[RED\] )?(.+?)(?: \(and \d+ more files\))?: (?:prod\.keys has no|no title key for rights ID) ", re.MULTILINE)

# What it says of a folder of packages when it could read none of them, or
# not the game's own (build_ipa_from_nsp.py, scan_nsps): "no game package
# with a readable content meta in <folder>", "no base game NSP found in
# <folder> (title ID ...)". It said why just before, of each file it left
# out (Result.left_out): "skipping an empty file: X", "skipping X: neither an
# NSP (PFS0) nor an XCI (HEAD at 0x100)", "[RED] skipping X: its content meta
# could not be read: ...", of which LibHac's "Unable to decrypt NCA header.
# The file is not an NCA file or the header key is incorrect" when prod.keys
# are not the console's, and "[RED] skipping X: no base game, update or DLC
# content meta (Delta)".
NO_PACKAGE = re.compile(r"no game package with a readable content meta in ")
NO_BASE_PACKAGE = re.compile(r"no base game NSP found in ")
LEFT_OUT = re.compile(r"(?:\[RED\] )?skipping (?:an empty file: .|.+?: )")
TAGS = re.compile(r"(?:\[[^\[\]]*\]\s*)*(?:\.\w+)?$")  # a package's title ID and version, as its name ends with them
UNREADABLE = re.compile(r"^(?:\[RED\] )?skipping (?:an empty file: (.+)|(.+?): (?:neither an NSP|its content meta could not be read))", re.MULTILINE)
WRONG_KEYS = re.compile(r"Unable to decrypt NCA header|header key is incorrect", re.IGNORECASE)
# The same of a NUP (scripts/pack_nup.py): "<nup>: no base game: add the NUP
# with the base game, ..." since it builds a game from several (its commit
# a4a3c237, 28 December 2026), "pack the base game and its update into one
# NUP, ..." before, and, of an update that only says what it changes, "its
# romfs/ holds only what changed since the version below it: add the NUP with
# that version"; and of a dump that has not both the game's code and its
# files (scripts/pack_dump.py).
NO_BASE_NUP = re.compile(r": no base game: (?:add the NUP with the base game|pack the base game and its update into one NUP)|"
                         r": its romfs/ holds only what changed since the version below it: ")
NO_DUMP = re.compile(r"no base/exefs/main\.npdm with a RomFS in base/")
# "more than one NUP in <folder>" up to that commit too.
SEVERAL_GAMES = re.compile(r"more than one game in the folder: |more than one NUP in |: packages of different applications: ")

# A version of the game nxnative does not build, said once its files are
# extracted (check_versions_aarch64): "Mario Kart 8 Deluxe v0 (1.0.0) is a
# 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear): Apple
# silicon cannot run 32-bit ARM code, ...; game profile 0100152000022000
# registers v1441792 4.0.0, v1507328 4.0.1: pack one of those versions ...".
# From 18 November to 27 December 2026, 59 builds ended there on 24 Macs,
# most of Mario Kart 8 Deluxe without its update 4.0.0 or 4.0.1.
ARM32 = re.compile(r" is a 32-bit ARM program ")
REGISTERED = re.compile(r"game profile \w+ registers (v\d+ .+?): pack ")
# "no NSP for update v196608 (the game profile needs these versions: v0,
# v196608)"; and nx_extract's exit code 4, for a base whose program, or whose
# pages, leave out what its update holds ("sparse").
MISSING_UPDATE = re.compile(r"no NSP for update (v\d+) \(the game profile needs")
SPARSE = re.compile(r"can be read only with its update NSP|pack the base game with its update NSP")
SPARSE_STOP = re.compile(r"nx_extract exit code 4\b")
# What nxnative says, before an NVN game's shaders, of a Metal compiler other
# than the one its shader chain was tested with (dm/gfx/tools/own_compilers.py,
# its check_metal): "this Mac's Metal compiler is not the one the shaders were
# tested with (...). The Metal compiler is the selected Xcode's (selected:
# Xcode 27.1 in /Applications/Xcode.app/Contents/Developer): install Xcode 27.2
# (macOS 26.6 or later) from ...". Its file check came first, so the stage it
# ends at is the game's ("check v131072 files", "unpack v131072"): the
# builder said "nxnative" there before, and the player read nxnative's
# English and its Terminal commands. From nxnative's 15 December 2026, it
# refuses only a compiler older than its minimum, Xcode 27.0's, and builds
# with another with a note: "this Mac's Metal compiler is below the minimum
# 32023.920 (Xcode 27.0): ... (selected: Xcode 26.4 in ...): install Xcode
# 27.2 (macOS 26.6 or later) (recommended; minimum Xcode 27.0) from ...".
# An older commit of nxnative, which a batch may fall back to, says the first.
METAL = re.compile(r"Metal compiler is (?:not the one the shaders were tested with|below the minimum)", re.IGNORECASE)
SELECTED_XCODE = re.compile(r"\(selected: Xcode (\d+(?:\.\d+)*)")
WANTED_XCODE = re.compile(r"install Xcode (\d+(?:\.\d+)*)")
# What nxnative's shader split says when the tables it made of the game's
# shaders are not its profile's (build_ipa_from_nsp.py, split_shaders): "the
# split shader tables differ from game profile 0400C3F00006E000's: ...
# Either these game files are not the versions the profile registers, or
# shader_split.py now reads them differently and the profile's tables were
# not split again".
TABLES = re.compile(r"the split shader tables differ from game profile", re.IGNORECASE)
TRACEBACK = "Traceback (most recent call last):"


def told(result) -> str:
    """What nxnative told of a build.Result that did not build: its last
    errors, the last lines of the step that failed, and of its stderr;
    first, when it found no game in a folder of packages, why it left each
    file out."""
    said = result.said[-3:]
    nothing_left = any(NO_PACKAGE.search(line) or NO_BASE_PACKAGE.search(line) for line in said)
    return "\n".join([*(result.left_out if nothing_left else []), *said, *([result.tail] if getattr(result, "tail", "") else []), *result.stderr[-20:]])


def of_build(result) -> str:
    """The cause of a build.Result that did not build."""
    if result.stopped:
        return "stopped"
    if not result.started:
        return "no_start"
    if result.code == 2:
        return "refused"
    said = told(result)
    if disks.is_full(said):
        return "no_space"
    if METAL.search(said):
        return "metal"
    refused = _refused(said)
    if refused:
        return refused
    if DAMAGED.search(said):
        return "damaged"
    if TABLES.search(said):
        return "tables"
    if result.code < 0 or result.code == 143:
        return "signal"
    if result.stage == APP_BUILD and result.code == 1:
        return "app_build"
    if exception_in(result.stderr):
        return "crashed"
    return "nxnative"


def _refused(said: str) -> str | None:
    """The cause when nxnative takes neither the player's keys nor the files
    it was given, from what it SAID; None when it does not say so."""
    if OLD_KEYS.search(said):
        return "old_keys"
    if NO_TICKET.search(said):
        return "no_ticket"
    if NO_PACKAGE.search(said):
        # None of the packages was read: their keys are wrong when they do
        # not even open the head of one.
        return "wrong_keys" if WRONG_KEYS.search(said) else "damaged" if UNREADABLE.search(said) else "no_game"
    if NO_BASE_PACKAGE.search(said):
        # Another package was, with the same keys: a file left out is damaged,
        # and the game itself may be in it.
        return "damaged" if UNREADABLE.search(said) else "no_base"
    if NO_BASE_NUP.search(said):
        return "no_base"
    if NO_DUMP.search(said):
        return "no_game"
    if SEVERAL_GAMES.search(said):
        return "several_games"
    if ARM32.search(said):
        return "needs_update" if _update(said) else "bits"
    if MISSING_UPDATE.search(said) or SPARSE_STOP.search(said) and SPARSE.search(said):
        return "needs_update"
    return None


def _update(said: str) -> str:
    """The update nxnative asks for in what it SAID, as the player knows it
    ("4.0.1"), the newest when its profile names several; its number
    ("v196608") when it says no other; "" for none."""
    registered = REGISTERED.search(said)
    if registered:
        versions = [version.split(" ", 1) for version in registered.group(1).split(", ")]
        updates = [(int(number[1:]), shown[0] if shown else number) for number, *shown in versions if number[1:].isdigit() and number != "v0"]
        return max(updates)[1] if updates else ""
    missing = MISSING_UPDATE.search(said)
    return missing.group(1) if missing else ""


def exception_in(lines: list[str]) -> str | None:
    """The class of the exception the last traceback of LINES ends on
    ("KeyError"), never its words."""
    starts = [i for i, line in enumerate(lines) if line.startswith(TRACEBACK)]
    if not starts:
        return None
    for line in lines[starts[-1] + 1 :]:
        if line and not line.startswith((" ", "\t")):
            head = line.split(":", 1)[0].strip()
            return name(head.rpartition(".")[2])
    return None


def words(cause: str, said: str, folder: Path | None = None) -> str | None:
    """The player's words for CAUSE, when the builder has some: SAID is what
    nxnative said, FOLDER where the build was writing."""
    if cause == "no_space":
        return disks.message(folder, said)
    said = said or ""
    if cause == "damaged":
        return t("cause.damaged", part=_damaged_part(said))
    if cause == "old_keys":
        firmware, package = KEYS_FIRMWARE.search(said), CLOSED_PACKAGE.search(said)
        if firmware and package:
            return t("cause.old_keys", file=_short(package.group(1)), firmware=firmware.group(1))
        return t("cause.old_keys_newer")
    if cause == "no_ticket":
        package = CLOSED_PACKAGE.search(said)
        return t("cause.no_ticket", file=_short(package.group(1)) if package else t("cause.a_package"))
    if cause == "needs_update":
        version = _update(said)
        return t("cause.needs_update", version=f" {version}" if version else "")
    if cause == "metal":
        selected = SELECTED_XCODE.search(said)
        wanted = WANTED_XCODE.search(said)
        return metal_words(selected.group(1) if selected else None, wanted.group(1) if wanted else None)
    if cause in ("tables", "wrong_keys", "no_base", "bits", "several_games", "no_game"):
        return t(f"cause.{cause}")
    return None


def _damaged_part(said: str) -> str:
    """Which of the game's files are damaged, when nxnative SAID it: " (its
    update v131072)", " (Game [...].nsp)"."""
    found = DAMAGED_VERSION.search(said)
    if found:
        return t("cause.damaged_base") if found.group(1) == "v0" else t("cause.damaged_update", version=found.group(1))
    package = DAMAGED_PACKAGE.search(said) or UNREADABLE.search(said)
    return f" ({_short(package.group(package.lastindex))})" if package else ""


def _short(file: str, limit: int = 64) -> str:
    """FILE, a package's name, as the player's words show it: a long one
    without its middle, its game's name first and the tags that say what it
    is last ("[0100152000022800][v131072].nsp")."""
    if len(file) <= limit:
        return file
    end = TAGS.search(file).group()[-(limit // 2) :]
    return f"{file[: limit - 1 - len(end)].rstrip()}…{end}"


def metal_words(selected: str | None, wanted: str | None) -> str:
    """The player's words for nxnative's refusal of this Mac's Metal
    compiler: SELECTED is the Xcode the Mac builds with ("27.1"), WANTED the
    one nxnative names ("27.2"), when it said them. An older Xcode is updated
    in the App Store, which the app's page of the Mac's tools does with the
    player; with another one, nxnative has not tested it yet."""
    if not wanted:
        return t("cause.metal")
    if not selected or older(selected, wanted):
        mac = f"Xcode {selected}" if selected else t("cause.metal_another")
        return t("cause.metal_update", mac=mac, wanted=wanted)
    return t("cause.metal_other", selected=selected, wanted=wanted)


def older(version: str, than: str) -> bool:
    """Whether VERSION ("27.1", "27.1 (27B44)") is older than THAN ("27.2"),
    number by number: 27.10 is newer than 27.2. False when either says no
    number."""
    def numbers(text: str) -> tuple[int, ...]:
        found = re.match(r"\s*(\d+(?:\.\d+)*)", text or "")
        return tuple(int(n) for n in found.group(1).split(".")) if found else ()

    mine, theirs = numbers(version), numbers(than)
    if not mine or not theirs:
        return False
    width = max(len(mine), len(theirs))
    return mine + (0,) * (width - len(mine)) < theirs + (0,) * (width - len(theirs))
