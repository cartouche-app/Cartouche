#!/usr/bin/env python3
"""Say whether every test job of a workflow's run passed, or had nothing to run.

A workflow that runs only for the files it tests cannot give main a check to
require: a pull request that changes none of them would never report it, and
could never merge. So the Harness, Launcher screens and Builder workflows run
on every pull request, skip their test jobs when it changes none of their
files, or when a run of it passed them already, and end with a verdict job
that main requires (.github/rulesets/main.json). It runs whatever the jobs'
results, and this fails it when a job it needs:

- failed, or was cancelled, which also stands for a run cancelled whole: a
  skipped verdict would count as passed;
- did not end, or ended in a way GitHub may add later.

A job skipped passes: its workflow skipped it for nothing to run. NEEDS is
the needs context of the verdict job, as JSON. It writes each job's result
to the run's summary.

usage: verdict.py --needs JSON [--summary FILE]
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

PASSED = {"success": "passed", "skipped": "nothing to run"}


def verdict(needs: dict) -> tuple[bool, list[str]]:
    lines = []
    passed = bool(needs)
    for job, need in sorted(needs.items()):
        result = (need or {}).get("result") or "not ended"
        said = PASSED.get(result)
        if said is None:
            passed = False
            said = f"{result}: not passed"
        lines.append(f"| {job} | {said} |")
    return passed, lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--needs", required=True)
    parser.add_argument("--summary", type=Path)
    args = parser.parse_args(argv)
    passed, lines = verdict(json.loads(args.needs))
    text = "\n".join(["| Job | Result |", "| --- | --- |", *lines]) + "\n"
    if not lines:
        text = "No job to judge.\n"
    print(text)
    if args.summary:
        with args.summary.open("a") as file:
            file.write(text)
    if not passed:
        print("::error::A test job of this run failed, was cancelled or did not end: see the jobs above")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
