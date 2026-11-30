#!/usr/bin/env python3
"""The list of the decisions that are files of docs/decisions/, written into
its README from each file's title and date (README.md#the-list).

    python3 docs/decisions/index.py           # prints the list
    python3 docs/decisions/index.py --write   # writes it into README.md

A decision's file is named by its number on three digits, and has its number
and the decision in a line as its title, then its date, then what was decided
and why, with **Why.** before its reasons.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
README = HERE / "README.md"
BEGIN = "<!-- index.py writes the list below, from each decision's file: python3 docs/decisions/index.py --write -->"
END = "<!-- end of the list -->"
HEADER = ("| Decision | Date | What was decided |", "| --- | --- | --- |")
NAME = re.compile(r"(\d{3})\.md")
TITLE = re.compile(r"# (\d+)\. (\S.*)")
DATE = re.compile(r"\d{4}-\d{2}-\d{2}")
ROW = re.compile(r"\| \[(\d+)\]\((\d{3})\.md\) \| ")


class Problem(Exception):
    """A decision's file that is not as README.md says it is."""


def decision(path: Path) -> tuple[int, str, str]:
    """A decision's number, date and title, from its file."""
    number = int(NAME.fullmatch(path.name).group(1))
    lines = path.read_text(encoding="utf-8").split("\n")
    title = TITLE.fullmatch(lines[0].rstrip()) if lines else None
    if not title or int(title.group(1)) != number:
        raise Problem(f"{path.name}: its first line is its number and the decision, as # {number}. What was decided")
    if len(lines) < 3 or lines[1].strip() or not DATE.fullmatch(lines[2].strip()):
        raise Problem(f"{path.name}: its third line is its date, as 2026-11-30, after a blank line")
    if "**Why.**" not in "\n".join(lines[3:]):
        raise Problem(f"{path.name}: it says why, after **Why.**")
    return number, lines[2].strip(), title.group(2).strip()


def decisions(folder: Path = HERE) -> list[tuple[int, str, str]]:
    return sorted(decision(path) for path in folder.iterdir() if NAME.fullmatch(path.name))


def row(number: int, date: str, title: str) -> str:
    return f"| [{number}]({number:03d}.md) | {date} | {title.replace('|', chr(92) + '|')} |"


def table(found: list[tuple[int, str, str]]) -> list[str]:
    return [*HEADER, *(row(*entry) for entry in found)]


def listed(readme: str) -> list[str]:
    """The lines of README.md's list, between its marks."""
    if readme.count(BEGIN) != 1 or readme.count(END) != 1 or readme.index(BEGIN) > readme.index(END):
        raise Problem("README.md has the list between its two marks, once")
    return readme[readme.index(BEGIN) + len(BEGIN):readme.index(END)].strip("\n").split("\n")


def check(readme: str, found: list[tuple[int, str, str]]) -> None:
    """Problem unless each row of README.md's list says what its file says, by
    number, each once. A decision merged since the list was written is not a
    row yet, whatever its number: threads take their numbers before they
    merge, and merge in any order."""
    lines = listed(readme)
    if tuple(lines[:2]) != HEADER:
        raise Problem("README.md's list starts with its header: " + " ".join(HEADER))
    files = {number: (number, date, title) for number, date, title in found}
    numbers = []
    for line in lines[2:]:
        match = ROW.match(line)
        if not match or int(match.group(1)) != int(match.group(2)):
            raise Problem(f"not a row of the list: {line}")
        number = int(match.group(1))
        if number not in files:
            raise Problem(f"decision {number} is in the list, and has no file")
        if line != row(*files[number]):
            raise Problem(f"the row of decision {number} is not what its file says: {row(*files[number])}")
        numbers.append(number)
    if numbers != sorted(set(numbers)):
        raise Problem("the list goes by number, each once")


def write(readme: str, found: list[tuple[int, str, str]]) -> str:
    listed(readme)
    before, after = readme.split(BEGIN)[0], readme.split(END)[1]
    return before + BEGIN + "\n" + "\n".join(table(found)) + "\n" + END + after


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="The list of the decisions that are files of docs/decisions/.")
    parser.add_argument("--write", action="store_true", help="write it into README.md, between its marks")
    args = parser.parse_args(argv)
    try:
        found = decisions()
        if args.write:
            README.write_text(write(README.read_text(encoding="utf-8"), found), encoding="utf-8")
            print(f"README.md lists {len(found)} decisions, up to {found[-1][0]}.")
        else:
            print("\n".join(table(found)))
    except Problem as problem:
        print(f"::error::{problem}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
