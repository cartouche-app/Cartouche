#!/usr/bin/env python3
"""Check that no file the project writes grows past 1,400 lines (decision 198).

- A file of code, a page, a style, a script, a workflow or a document that
  git tracks, over LIMIT lines, has its line in ceilings.json, which is its
  length: it may get no longer. A change that would add to it first moves a
  part of it into files of their own, in a pull request of its own.
- A file that got shorter lowers its line; one back under LIMIT, or gone,
  leaves the list. A new file is never over LIMIT.
- Data, lock files, the strings' catalog and patches of other projects are
  left out, as are links, which count as the file they point to.

usage: check_sizes.py [REPOSITORY_ROOT]
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

LIMIT = 1400
CEILINGS = Path(__file__).with_name("ceilings.json")
# What the project writes by hand: the files of these kinds are counted.
WRITTEN = {
    "astro", "c", "cjs", "css", "h", "html", "js", "m", "md", "mdx", "mjs", "mm",
    "py", "rs", "sh", "sql", "swift", "toml", "ts", "tsx", "yaml", "yml",
}


def written(path: str) -> bool:
    name = path.rsplit("/", 1)[-1]
    return "." in name.strip(".") and name.rsplit(".", 1)[-1] in WRITTEN


def tracked(root: Path) -> list[str]:
    """The files git tracks as files: not links, not other repositories."""
    out = subprocess.run(["git", "-C", str(root), "ls-files", "-s", "-z"], capture_output=True, check=True).stdout
    files = []
    for entry in out.decode().split("\0"):
        if not entry:
            continue
        meta, path = entry.split("\t", 1)
        if meta.split()[0] in ("100644", "100755"):
            files.append(path)
    return files


def length(path: Path) -> int:
    """Its lines, as an editor numbers them."""
    data = path.read_bytes()
    return data.count(b"\n") + (1 if data and not data.endswith(b"\n") else 0)


def lengths(root: Path) -> dict[str, int]:
    return {path: length(root / path) for path in tracked(root) if written(path)}


def judge(found: dict[str, int], ceilings: dict[str, int]) -> list[str]:
    """What is wrong with the files' lengths against their ceilings, a sentence each."""
    problems = []
    for path in sorted(set(found) | set(ceilings)):
        lines = found.get(path)
        ceiling = ceilings.get(path)
        if ceiling is None:
            if lines > LIMIT:
                problems.append(
                    f"{path} has {lines:,} lines, past {LIMIT:,}: move a part of it into files of their own, "
                    "or, for a fix that cannot wait, give it its line in .github/sizes/ceilings.json, and split it right after"
                )
        elif lines is None:
            problems.append(f"{path} is no longer there: take its line out of .github/sizes/ceilings.json")
        elif lines <= LIMIT:
            problems.append(f"{path} is down to {lines:,} lines: take its line out of .github/sizes/ceilings.json")
        elif lines > ceiling:
            problems.append(
                f"{path} grows from {ceiling:,} lines to {lines:,}: first move a part of it into files of their own, "
                "in a pull request of its own; for a fix that cannot wait, raise its line in .github/sizes/ceilings.json, "
                "and split it right after"
            )
        elif lines < ceiling:
            problems.append(f"{path} is down from {ceiling:,} lines to {lines:,}: lower its line in .github/sizes/ceilings.json to {lines}")
    return problems


def read_ceilings(path: Path) -> dict[str, int]:
    ceilings = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(ceilings, dict) or not all(isinstance(k, str) and type(v) is int and v > LIMIT for k, v in ceilings.items()):
        raise SystemExit(f"{path.name}: each file's path and its lines, over {LIMIT:,}")
    return ceilings


def main(argv: list[str]) -> int:
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[2]
    found = lengths(root)
    problems = judge(found, read_ceilings(CEILINGS))
    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        print(f"Decision 198: a file over {LIMIT:,} lines gets no longer (.github/sizes/README.md)", file=sys.stderr)
        return 1
    over = sum(1 for lines in found.values() if lines > LIMIT)
    print(f"{len(found):,} files, {over} over {LIMIT:,} lines, none longer than its ceiling")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
