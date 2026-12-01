#!/usr/bin/env python3
"""Fail a test job that ran no test.

A test job is green when nothing failed, and nothing fails when nothing ran:
the iPad's tests skip themselves anywhere but on an iPad, the storage tests
without their servers, and xcodebuild's -only-testing runs nothing, and
passes, for a class that no longer exists. This counts the tests that ran,
passed or failed, from what the tests left, and fails when there were none,
or when it finds no count at all:

- --xcresult PATH: the results bundle of xcodebuild's tests, as xcresulttool
  sums it up (passed, failed, expected failures; skipped ones do not count);
- --log PATH: a log of swift test (XCTest's "Executed N tests, with S tests
  skipped", and Swift Testing's "Test run with N tests"), of unittest ("Ran
  N tests", "skipped=S"), of cargo test ("N passed; F failed") or of node
  --test ("# tests N", "# skipped S"), each of the log's runs added up.

It prints what it counted, and writes it to the step's summary when there is
one. NAME says which tests, in what it prints.

usage: count_tests.py --name NAME (--xcresult PATH | --log PATH)
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

STAMP = re.compile(r"^\ufeff?\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z ?")
COLOUR = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")

# XCTest prints one line a suite, the whole run's last: the largest count is
# the run's. "Executed 1 test, with 1 test skipped and 0 failures (0 unexpected)"
XCTEST = re.compile(r"\bExecuted (\d+) tests?, with (?:(\d+) tests? skipped and )?(\d+) failures?")
# Swift Testing: "✔ Test run with 12 tests in 3 suites passed after 0.5 seconds."
SWIFT_TESTING = re.compile(r"\bTest run with (\d+) tests?\b(?: in \d+ suites?)? (?:passed|failed)")
# unittest: "Ran 405 tests in 1180.656s", then "OK (skipped=3)" or "FAILED (failures=1, skipped=2)".
UNITTEST_RAN = re.compile(r"^Ran (\d+) tests? in ")
UNITTEST_END = re.compile(r"^(?:OK|FAILED)(?: \((.*)\))?$")
# cargo test: "test result: ok. 42 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out"
CARGO = re.compile(r"^test result: \w+\. (\d+) passed; (\d+) failed; (\d+) ignored")
# node --test: "# tests 12", "# skipped 1", "# todo 0"
NODE = re.compile(r"^# (tests|skipped|todo) (\d+)$")


@dataclass(frozen=True)
class Count:
    ran: int
    skipped: int
    found: bool


def clean(line: str) -> str:
    return COLOUR.sub("", STAMP.sub("", line.rstrip("\r\n"))).strip()


def count_log(text: str) -> Count:
    ran = skipped = 0
    found = False
    xctest: tuple[int, int] | None = None
    unittest_ran: int | None = None
    node: dict[str, int] = {}
    for raw in text.splitlines():
        line = clean(raw)
        if match := XCTEST.search(line):
            executed, skips = int(match.group(1)), int(match.group(2) or 0)
            if xctest is None or executed >= xctest[0]:
                xctest = (executed, skips)
            continue
        if match := SWIFT_TESTING.search(line):
            ran += int(match.group(1))
            found = True
            continue
        if match := UNITTEST_RAN.match(line):
            unittest_ran = int(match.group(1))
            continue
        if unittest_ran is not None and (match := UNITTEST_END.match(line)):
            skipping = re.search(r"\bskipped=(\d+)", match.group(1) or "")
            skips = int(skipping.group(1)) if skipping else 0
            ran += unittest_ran - skips
            skipped += skips
            unittest_ran = None
            found = True
            continue
        if match := CARGO.match(line):
            ran += int(match.group(1)) + int(match.group(2))
            skipped += int(match.group(3))
            found = True
            continue
        if match := NODE.match(line):
            node[match.group(1)] = int(match.group(2))
            if match.group(1) == "todo":
                ran += node.get("tests", 0) - node.get("skipped", 0) - node["todo"]
                skipped += node.get("skipped", 0) + node["todo"]
                node = {}
                found = True
    if xctest is not None:
        ran += xctest[0] - xctest[1]
        skipped += xctest[1]
        found = True
    return Count(ran, skipped, found)


def count_summary(summary: dict) -> Count:
    """xcresulttool's summary of a results bundle."""
    if not any(key in summary for key in ("passedTests", "failedTests", "totalTestCount")):
        return Count(0, 0, False)
    ran = int(summary.get("passedTests", 0)) + int(summary.get("failedTests", 0)) + int(summary.get("expectedFailures", 0))
    return Count(ran, int(summary.get("skippedTests", 0)), True)


def summarise(bundle: Path) -> dict:
    out = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", str(bundle)],
                         check=True, capture_output=True, text=True).stdout
    return json.loads(out)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--name", required=True)
    what = parser.add_mutually_exclusive_group(required=True)
    what.add_argument("--xcresult", type=Path)
    what.add_argument("--log", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.xcresult:
            count = count_summary(summarise(args.xcresult))
        else:
            count = count_log(args.log.read_text(errors="replace"))
    except (OSError, subprocess.CalledProcessError, json.JSONDecodeError) as error:
        print(f"::error::{args.name}: no count of the tests to read ({error})")
        return 1
    if not count.found:
        said = f"{args.name}: no count of the tests in what they left, so nothing says that any ran"
    elif count.ran == 0:
        said = f"{args.name} ran no test ({count.skipped} skipped): nothing was tested"
    else:
        said = None
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if said:
        print(f"::error::{said}")
        if summary:
            with open(summary, "a") as file:
                file.write(f"**{said}.**\n")
        return 1
    line = f"{args.name}: {count.ran} tests ran" + (f", {count.skipped} skipped" if count.skipped else "")
    print(line)
    if summary:
        with open(summary, "a") as file:
            file.write(line + ".\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
