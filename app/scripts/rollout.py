#!/usr/bin/env python3
"""Give a version of Cartouche to a share of the iPhones, or withdraw it
(docs/decisions/204.md).

A version of Cartouche's sources may carry "rollout": the share of the
iPhones it reaches, in percent, from 0 to 99; without it, it reaches them
all. Each copy of Cartouche draws its own number from 0 to 99 once, which it
keeps on the iPhone and never sends, and takes a version given to a share
only when its number is below the share (CartoucheRelease.newest in
launcher/Sources/CartoucheRelease.swift): it neither offers nor installs one
above, and sees the version before it instead. The copies from before that
read no share, and the Installer and Cartouche for Mac, which install the
newest version on a player's demand, take it whatever its share.

The source for the player's own SideStore, which reads no share either, is
published without the versions given to a share (`published`, in the
Showcase site workflow): a version reaches it at 100.

Withdrawing a version takes it out of both sources: no copy, from before or
since, offers or installs it any more, and those that have it see the
version before it, older, as no update. A version that replaces it comes as
any other.

Each command changes app/sidestore-source.json and
app/sidestore-player-source.json, in a pull request of its own.

usage: rollout.py share VERSION PERCENT     give VERSION to PERCENT of the iPhones (100: all)
       rollout.py withdraw VERSION          take VERSION out of both sources
       rollout.py published SOURCE OUT      SOURCE without the versions given to a share
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "app" / "sidestore-source.json"
PLAYER_SOURCE = ROOT / "app" / "sidestore-player-source.json"
KEY = "rollout"


class RolloutError(Exception):
    pass


def percent(text: str) -> int:
    if not text.isdigit() or not 0 <= int(text) <= 100:
        raise RolloutError(f"a share is a whole number from 0 to 100: {text!r}")
    return int(text)


def versions(source: dict) -> list[dict]:
    apps = source.get("apps", [])
    if len(apps) != 1:
        raise RolloutError("the source must list Cartouche and nothing else")
    return apps[0].setdefault("versions", [])


def entry(source: dict, version: str) -> dict | None:
    return next((one for one in versions(source) if one.get("version") == version), None)


def share(source: dict, version: str, value: int) -> bool:
    """SOURCE's VERSION given to VALUE of the iPhones; False when SOURCE
    does not list it."""
    found = entry(source, version)
    if found is None:
        return False
    if value >= 100:
        found.pop(KEY, None)
    else:
        found[KEY] = value
    return True


def withdraw(source: dict, version: str) -> bool:
    """SOURCE without VERSION; False when it does not list it."""
    listed = versions(source)
    kept = [one for one in listed if one.get("version") != version]
    if len(kept) == len(listed):
        return False
    if not kept:
        raise RolloutError(f"{version} is the only version the source lists: a source keeps one")
    listed[:] = kept
    return True


def published(source: dict) -> dict:
    """SOURCE as SideStore is to read it: without the versions given to a
    share."""
    copy = json.loads(json.dumps(source))
    for app in copy.get("apps", []):
        app["versions"] = [one for one in app.get("versions", []) if KEY not in one]
    return copy


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def write(path: Path, source: dict) -> None:
    path.write_text(json.dumps(source, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("share", "withdraw"):
        command = commands.add_parser(name)
        command.add_argument("version")
        if name == "share":
            command.add_argument("percent")
        command.add_argument("--source", type=Path, default=SOURCE)
        command.add_argument("--player-source", type=Path, default=PLAYER_SOURCE)
    command = commands.add_parser("published")
    command.add_argument("source", type=Path)
    command.add_argument("out", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "published":
            write(args.out, published(read(args.source)))
            return 0
        source, player = read(args.source), read(args.player_source)
        if args.command == "share":
            value = percent(args.percent)
            changed = [share(one, args.version, value) for one in (source, player)]
            done = f"Cartouche {args.version} reaches {'every iPhone' if value >= 100 else f'{value} % of the iPhones'}"
        else:
            # The source for the player's SideStore lists the versions since
            # it began, not the older ones.
            changed = [withdraw(one, args.version) for one in (source, player)]
            done = f"Cartouche {args.version} withdrawn"
        if not changed[0]:
            raise RolloutError(f"{args.source.name} lists no version {args.version}")
    except (RolloutError, OSError, json.JSONDecodeError) as error:
        print(f"rollout: {error}", file=sys.stderr)
        return 1
    write(args.source, source)
    if changed[1]:
        write(args.player_source, player)
    print(done)
    return 0


if __name__ == "__main__":
    sys.exit(main())
