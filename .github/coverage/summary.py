#!/usr/bin/env python3
"""Say how much of the code its tests run, from a coverage report: measured,
with no threshold.

The project's tests are many, and some of them read the code as text rather
than run it: the share of each folder's lines that the tests run shows the
code no test runs, and whether a test that runs it, in place of one that
reads it, runs more. This writes it to the run's summary, the folders with
the most lines first, then the files with the most lines no test runs. It
never fails a run: a report it cannot read is a warning.

It reads one of:

- --llvm-cov: llvm-cov's export, as swift test --enable-code-coverage
  writes it (swift test --show-codecov-path);
- --coverage-py: coverage.py's JSON report (coverage json).

--root DIR, repeated, keeps only the files under those folders of the
repository; the tests themselves, and what SwiftPM checked out, are left out
whatever the roots.

usage: summary.py --name NAME (--llvm-cov FILE | --coverage-py FILE)
                  [--root DIR]... [--summary FILE]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from collections import defaultdict
from pathlib import Path, PurePosixPath

REPOSITORY = Path(__file__).resolve().parents[2]

# Tests, and the code of others: SwiftPM's checkouts and build, a venv.
NOT_THE_CODE = re.compile(r"(^|/)(\.build|\.venv|Tests?|tests?|DerivedData)/|(^|/)test_[^/]*\.py$|Tests?\.swift$")

# The files listed with the most lines no test runs.
FILES = 10


def lines_of(kind: str, report: dict) -> dict[str, tuple[int, int]]:
    """Each file of REPORT with its lines the tests ran and its lines."""
    found: dict[str, tuple[int, int]] = {}
    if kind == "llvm-cov":
        for export in report.get("data", []):
            for entry in export.get("files", []):
                lines = entry["summary"]["lines"]
                found[entry["filename"]] = (int(lines["covered"]), int(lines["count"]))
    else:
        for name, entry in report.get("files", {}).items():
            summary = entry["summary"]
            found[name] = (int(summary["covered_lines"]), int(summary["num_statements"]))
    return found


def in_repository(path: str, base: Path) -> str | None:
    """PATH relative to the repository, as a POSIX path, or None when it is
    outside it. A relative path is BASE's, where the report was made."""
    whole = Path(path) if os.path.isabs(path) else base / path
    try:
        return PurePosixPath(Path(os.path.normpath(whole)).relative_to(REPOSITORY)).as_posix()
    except ValueError:
        return None


def kept(files: dict[str, tuple[int, int]], roots: list[str], base: Path) -> dict[str, tuple[int, int]]:
    """The files of the repository under ROOTS that are code, not tests."""
    found = {}
    roots = [root.strip("/") for root in roots]
    for path, counts in files.items():
        relative = in_repository(path, base)
        if relative is None or NOT_THE_CODE.search(relative):
            continue
        if roots and not any(relative == root or relative.startswith(root + "/") for root in roots):
            continue
        found[relative] = counts
    return found


def share(covered: int, lines: int) -> str:
    return f"{100 * covered / lines:.1f} %" if lines else "no line"


def markdown(name: str, files: dict[str, tuple[int, int]]) -> str:
    covered = sum(c for c, _ in files.values())
    lines = sum(n for _, n in files.values())
    out = [f"### {name}: {share(covered, lines)} of the lines run",
           "",
           f"{covered:,} of {lines:,} lines, in {len(files)} files. Measured, with no threshold "
           "(.github/coverage/README.md).",
           "",
           "| Folder | Lines run | Lines | Share |",
           "| --- | ---: | ---: | ---: |"]
    folders: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    for path, (c, n) in files.items():
        folder = folders[str(PurePosixPath(path).parent)]
        folder[0] += c
        folder[1] += n
    for folder, (c, n) in sorted(folders.items(), key=lambda item: (-item[1][1], item[0])):
        out.append(f"| `{folder}` | {c:,} | {n:,} | {share(c, n)} |")
    missed = sorted(((n - c, path, c, n) for path, (c, n) in files.items() if n > c), key=lambda m: (-m[0], m[1]))
    if missed:
        out += ["", "Most lines no test runs:", ""]
        out += [f"- `{path}`: {left:,} of {n:,}" for left, path, c, n in missed[:FILES]]
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--name", required=True)
    given = parser.add_mutually_exclusive_group(required=True)
    given.add_argument("--llvm-cov", type=Path)
    given.add_argument("--coverage-py", type=Path)
    parser.add_argument("--root", action="append", default=[])
    parser.add_argument("--summary", type=Path)
    args = parser.parse_args(argv)
    kind, path = ("llvm-cov", args.llvm_cov) if args.llvm_cov else ("coverage-py", args.coverage_py)
    try:
        files = kept(lines_of(kind, json.loads(path.read_text())), args.root, Path.cwd())
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"::warning::{args.name}: no coverage to read in {path}: {error}")
        return 0
    if not files:
        print(f"::warning::{args.name}: the coverage report in {path} has none of the code's files")
        return 0
    text = markdown(args.name, files)
    print(text)
    if args.summary:
        with args.summary.open("a") as summary:
            summary.write(text + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
