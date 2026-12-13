#!/usr/bin/env python3
"""Writes catalog/nxnative.json: every game nxnative has a profile for.

The launcher's catalogue lists each of them, the player's own copies first.
The list comes from nxnative's game profiles at the commit Cartouche pins
(catalog/nxnative.commit), fetched by catalog/tools/fetch_nxnative.sh:

- dm/games/<title ID>/game.tsv: the game's name, App Store category, and
  the profile's opening comment;
- dm/games/<title ID>/README.md: the game's notes, whose opening paragraphs
  say where nxnative plays it now. The opening comment of game.tsv is often
  older ("In bring-up" for a game that plays on the iPhone), so the notes
  come first and the comment only fills in what they do not say;
- dm/games/README.md: the table of games, with the build, SDK, engine and
  graphics API, which tells whether a build that converts BC textures
  covers the game (launcher/Sources/CartoucheBCConversion.swift). Its
  build also marks what was checked of the game on the Mac, which says
  where it plays when neither the notes nor the comment do.

A release for another region with its own profile ("13 Sentinels: Aegis
Rim, Asian release") becomes a variant of the main release, and a program
of another title (the games inside Super Mario 3D All-Stars) is left out:
the player imports the application, not its programs.

The list holds names and facts about the profiles, never where to get a
game, as every catalog file (catalog/README.md).

usage: nxnative_games.py NXNATIVE [--out FILE | --check FILE]
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

GENRES = {
    "action-games": "action",
    "adventure-games": "adventure",
    "board-games": "board",
    "card-games": "card",
    "family-games": "family",
    "music-games": "music",
    "puzzle-games": "puzzle",
    "racing-games": "racing",
    "role-playing-games": "rpg",
    "simulation-games": "simulation",
    "sports-games": "sports",
    "strategy-games": "strategy",
}

REGIONS = {"Asian": "asia", "Japanese": "japan", "Korean": "korea", "Chinese": "china"}

# The table of games (dm/games/README.md): its columns are read by their
# headings, wherever they are, since nxnative adds some (Frame rate, on
# 30 November 2026). A game's row starts with its linked name and its title ID.
TABLE_HEADING = ("Game", "Title ID")
TABLE_COLUMNS = {"Build": "build", "SDK": "sdk", "Engine": "engine", "Graphics": "graphics"}
GAME_LINK = re.compile(r"^\[(?P<name>[^\]]+)\]\((?P<id>[0-9A-F]{16})/README\.md\)$")
VARIANT = re.compile(r"^(?P<base>.+), (?P<region>" + "|".join(REGIONS) + r") release$")


def read_profile(path: Path) -> tuple[dict[str, str], str]:
    """A game.tsv's keys (first value of each) and its opening comment."""
    keys: dict[str, str] = {}
    comment: list[str] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#"):
            # The opening comment runs until the first section heading.
            if not keys and not line.startswith("# ----"):
                comment.append(line[1:].strip())
            continue
        if not line.strip():
            continue
        name, _, value = line.partition("\t")
        keys.setdefault(name, value.split("\t")[0])
    return keys, " ".join(comment)


# Where the notes or the comment say nxnative plays the game on the iPhone.
# Only what says it plays: "the iPhone are not tested" and "iPhone and iPad
# are untested" say nothing of the kind.
IPHONE = re.compile(
    r"\bplay(s|able|ed)? on (the|an) iPhone\b"
    r"|\bon the Mac and (on )?(the )?iPhone\b"
    r"|\bon the iPhone and (on )?the Mac\b"
    r"|\band on the iPhone\b"
    r"|\bMac and iPhone gameplay have been tested\b"
    r"|\bconfirmed playable on the iPhone\b", re.I)
BRINGUP = re.compile(r"\b[Ii]n bring-up\b|\b[Bb]ring-up has just started\b")
MAC = re.compile(r"\bPlays on the Mac\b|\b(tested|played|brought up) on the Mac\b|\bon the Mac\b", re.I)

# What the table of games marks in a game's build of what was checked on the
# Mac, as nxnative has since December 2026, for the profiles it adds and for
# some it had, whose notes often no longer say it: "1.0.1 (provisional Mac
# profile)", which the table says had a successful Mac playtest, "1.0.0 (Mac
# opening verified)", "1.0.3 (Mac tested)". "(Mac boot only)", checked
# through startup alone, and "(Mac bring-up)" are in bring-up.
TABLE_MAC = re.compile(r"\(([^()]*\bMac\b[^()]*)\)")
TABLE_BRINGUP = re.compile(r"\bMac (boot only|bring-up)\b")


def read_notes(readme: Path) -> str:
    """The opening paragraphs of a game's notes, before their first section:
    nxnative's own summary of the game, where it says where it plays it."""
    if not readme.is_file():
        return ""
    lines = readme.read_text(encoding="utf-8").splitlines()[1:]
    intro = []
    for line in lines:
        if line.startswith("## "):
            break
        intro.append(line.strip())
    return " ".join(line for line in intro if line)


def status(comment: str, notes: str = "", build: str = "") -> str:
    """Where nxnative says the game plays: "iphone", "mac", "bringup", or
    "unknown" when neither its notes, its profile's opening comment nor its
    build in the table of games say. The notes are the newer of the two, so
    they come first: a game they say plays on the iPhone, is in bring-up or
    plays on the Mac does, whatever the comment says. The table's build
    comes last, as it only says what was checked on the Mac (TABLE_MAC)."""
    for text in (notes, comment):
        if IPHONE.search(text):
            return "iphone"
    for text in (notes, comment):
        if BRINGUP.search(text):
            return "bringup"
        if MAC.search(text):
            return "mac"
    marks = TABLE_MAC.findall(build)
    if marks:
        return "bringup" if any(TABLE_BRINGUP.search(mark) for mark in marks) else "mac"
    return "unknown"


def table_cells(line: str) -> list[str] | None:
    """The cells of a line of a Markdown table, or None for another line."""
    line = line.strip()
    if not (line.startswith("|") and line.endswith("|")):
        return None
    return [cell.strip() for cell in line[1:-1].split("|")]


def read_table(readme: Path) -> dict[str, dict[str, str] | None]:
    """The table of games, by title ID: each game's name, build, SDK, engine
    and graphics API, or None for a row with more or fewer cells than the
    table has columns, which cannot be read without guessing which is
    missing."""
    rows: dict[str, dict[str, str] | None] = {}
    heading: list[str] | None = None
    for line in readme.read_text(encoding="utf-8").splitlines():
        cells = table_cells(line)
        if cells is None:
            heading = None
            continue
        if tuple(cells[:len(TABLE_HEADING)]) == TABLE_HEADING:
            missing = [column for column in TABLE_COLUMNS if column not in cells]
            if missing:
                raise SystemExit(f"{readme}: the table of games has no column {', '.join(missing)}")
            heading = cells
            continue
        if heading is None or len(cells) < len(TABLE_HEADING):
            continue
        link = GAME_LINK.match(cells[0])
        if not link or cells[1] != f"`{link['id']}`":
            continue
        if len(cells) != len(heading):
            rows[link["id"]] = None
            continue
        rows[link["id"]] = {"name": link["name"].strip(),
                            **{key: cells[heading.index(column)] for column, key in TABLE_COLUMNS.items()}}
    return rows


def games(nxnative: Path) -> list[dict]:
    root = nxnative / "dm" / "games"
    table = read_table(root / "README.md")
    profiles = {}
    for tsv in sorted(root.glob("*/game.tsv")):
        title_id = tsv.parent.name
        keys, comment = read_profile(tsv)
        if keys.get("title_id", title_id).upper() != title_id:
            raise SystemExit(f"{tsv}: title_id {keys.get('title_id')} is not its folder's")
        if "program_of" in keys:
            continue
        if title_id not in table:
            raise SystemExit(f"{title_id}: not in the table of {root / 'README.md'}")
        row = table[title_id]
        if row is None:
            # Left out until nxnative's row is whole: its facts would be guesses.
            print(f"{title_id}: its row of {root / 'README.md'} does not have a cell for each column; "
                  "left out", file=sys.stderr)
            continue
        category = keys.get("app_category", "").removeprefix("public.app-category.")
        game = {
            "titleId": title_id,
            "name": keys.get("name") or row["name"],
            "platform": "switch2" if title_id.startswith("04") else "switch",
            "genre": GENRES.get(category, "other"),
            "status": status(comment, read_notes(tsv.parent / "README.md"), row["build"]),
            "engine": row["engine"],
            "build": row["build"],
            "sdk": row["sdk"],
            "graphics": row["graphics"],
        }
        profiles[title_id] = (row["name"], game)

    by_table_name = {name: game for name, game in profiles.values()}
    result = []
    for table_name, game in profiles.values():
        variant = VARIANT.match(table_name)
        main = by_table_name.get(variant["base"]) if variant else None
        if main is not None and main is not game:
            main.setdefault("variants", []).append({
                "titleId": game["titleId"],
                "region": REGIONS[variant["region"]],
                "build": game["build"],
            })
            continue
        result.append(game)
    for game in result:
        game.get("variants", []).sort(key=lambda v: v["titleId"])
    result.sort(key=lambda g: (g["name"].casefold(), g["titleId"]))
    return result


def document(nxnative: Path) -> str:
    commit = subprocess.run(["git", "-C", str(nxnative), "rev-parse", "HEAD"],
                            check=True, capture_output=True, text=True).stdout.strip()
    data = {"schema": 1, "nxnative": commit, "games": games(nxnative)}
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("nxnative", type=Path, help="nxnative at the pinned commit")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--out", type=Path, help="write the list there")
    group.add_argument("--check", type=Path, help="fail unless this file is the list")
    args = parser.parse_args()

    text = document(args.nxnative)
    if args.check:
        if args.check.read_text(encoding="utf-8") != text:
            print(f"{args.check} is not nxnative's list at this commit: run "
                  f"catalog/tools/nxnative_games.py NXNATIVE --out {args.check}", file=sys.stderr)
            return 1
        print(f"{args.check}: {len(json.loads(text)['games'])} games, up to date")
        return 0
    if args.out:
        args.out.write_text(text, encoding="utf-8")
        print(f"{args.out}: {len(json.loads(text)['games'])} games")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
