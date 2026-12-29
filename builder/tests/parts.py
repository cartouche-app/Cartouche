"""The engine's tests in parts that run at the same time, from builder/:

    python3 tests/parts.py [PARTS]

One after the other they took 12 of the 35 minutes that the Builder workflow
keeps one of GitHub's Macs, most of them spent waiting for the programs they
start. A part runs whole files, whose tests may share what they set up: the
longest file first, each to the part with the least so far, by the seconds it
took there (SECONDS); one that is not measured counts for OTHER. Each part is
a process of its own, as each test's player's Mac is a folder of its own
(world.py, support.py).

A part's words come whole, once it ends. A test that fails, or a part that ran
none, fails them all; so does a part still running after LIMIT, whose last
words say which test it was in."""

from __future__ import annotations

import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent

# What each file took on GitHub's Mac, one after the other, in the Builder run
# 52413858321 (29 December 2026): those over 10 seconds.
SECONDS = {
    "test_end_to_end": 156, "test_batch": 90, "test_crashing": 83, "test_fallback": 74, "test_glcapture": 50,
    "test_api": 25, "test_room": 25, "test_checks": 24, "test_handmade": 23, "test_refusals": 23, "test_retitle": 15,
    "test_engine_planner": 13, "test_gone_disks": 11, "test_macapps": 11, "test_queue": 11, "test_shelf": 11,
}
OTHER = 4

# In seconds: about three times what a part takes there.
LIMIT = 15 * 60


def files(folder: Path = HERE) -> list[str]:
    return sorted(path.stem for path in folder.glob("test_*.py"))


def shared(names: list[str], count: int) -> list[list[str]]:
    """NAMES in COUNT parts that take about as long."""
    parts: list[list[str]] = [[] for _ in range(count)]
    seconds = [0] * count
    for name in sorted(names, key=lambda name: (-SECONDS.get(name, OTHER), name)):
        least = seconds.index(min(seconds))
        parts[least].append(name)
        seconds[least] += SECONDS.get(name, OTHER)
    return [part for part in parts if part]


def run(folder: Path, count: int, limit: float = LIMIT) -> bool:
    """Runs the tests of FOLDER, and says whether they all passed."""
    began = time.monotonic()
    running = []
    for names in shared(files(folder), count):
        words = tempfile.TemporaryFile()
        running.append((names, words, subprocess.Popen(
            [sys.executable, str(HERE / "parts.py"), "--run", str(folder), *names], stdout=words, stderr=subprocess.STDOUT)))
    failed = []
    for number, (names, words, process) in enumerate(running, 1):
        try:
            passed = process.wait(timeout=max(0, began + limit - time.monotonic())) == 0
            late = ""
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            passed, late = False, f"\n== Part {number} was still running after {limit:.0f} s: stopped"
        words.seek(0)
        print(f"== Part {number} of {len(running)}: {', '.join(names)}", flush=True)
        sys.stdout.buffer.write(words.read())
        words.close()
        print(late, flush=True)
        if not passed:
            failed.append(number)
    said = f"failed: part {', '.join(map(str, failed))}" if failed else "every part passed"
    print(f"== {len(running)} parts in {time.monotonic() - began:.0f} s, {said}", flush=True)
    return bool(running) and not failed


def part(folder: str, names: list[str]) -> int:
    """One part's own process: its files as "unittest discover -s tests -t tests"
    finds them, with the engine beside them."""
    sys.path[:0] = [folder, str(HERE.parent)]
    tests = unittest.defaultTestLoader.loadTestsFromNames(names)
    result = unittest.TextTestRunner(verbosity=2).run(tests)
    # Python 3.12's own unittest fails when it ran nothing, not its runner.
    return 0 if result.wasSuccessful() and result.testsRun > len(result.skipped) else 1


if __name__ == "__main__":
    if sys.argv[1:2] == ["--run"]:
        sys.exit(part(sys.argv[2], sys.argv[3:]))
    sys.exit(0 if run(HERE, int(sys.argv[1]) if len(sys.argv) > 1 else 3) else 1)
