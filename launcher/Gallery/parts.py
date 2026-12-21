"""The part of the gallery's screenshots or UI tests that one Mac takes,
when the CI shares them between several of GitHub's Macs (screens.yml).

On one Mac each, the screenshots took 60 minutes in the Full test pass
43733690016, 79 in the pass of 0.13.1 (43746649258), and the UI tests on an
iPhone 48: a pull request that changed the launcher waited that long for
them. Shared between three Macs each, each part takes about half an hour at
most, the gallery's build and the simulator's boot included; the UI tests in
two parts took up to 50 minutes, and were cut there, and in three up to 58
of their 60 on the Macs of macOS 27.2.1, where they take half as long again
(screens.yml): they ran in five, and in six once five no longer left each
part a quarter of its time to spare (test_parts.py).

capture.sh --part I/N takes the screenshots of part I of N (scenarios()):
the scenarios drawn at their size on the largest iPad, shared one by one
between the parts before the last, and the scenarios of a device of their
own, each on a simulator of that device, in the last. In the pass
43733690016 the sized scenarios took 2099 s, the iPad's boot included, and
the devices' 1375 s, their three boots included.

A pull request's screenshots, once it asks for them with the label
screenshots (screens.yml), are those of the screens that the line
Screenshots: of its description names, each a scenario's name or a pattern
of names, as iphone-sheet-* (asked()); without that line, every screen.
Up to ONE_MAC of them are taken on one Mac, whose job's timeout holds the
slowest of them, every device's included (test_parts.py), and
capture.sh --only takes them alone (only()); more, and every screen is
taken, in parts. parts.py asked SCENARIOS OUTPUT SUMMARY reads the
description on its input and says which screens to the first job of
screens.yml, in OUTPUT, and to the run's summary, in SUMMARY (plan()).

uitests.sh --part I/N runs the UI tests of part I of N (options()): the
classes of UITests but the iPad's, which run on an iPad alone, shared by
how long each takes, the longest first, each to the part with the least so
far. A class takes as many seconds a test as its tests took on the CI's
Macs (uitests-seconds.json, measure()), or, not measured yet, as the
measured ones on average: WatchUITests' two tests launch no gallery and
take less than a second, AmiiboUITests' two take two and a half minutes.
The parts before the last run their classes alone (-only-testing); the
last runs every class the others do not (-skip-testing), so that a class
added later runs there rather than nowhere.

parts.py measure LOG... prints uitests-seconds.json anew from the logs of
jobs of the UI tests on an iPhone, as GitHub keeps them (gh run view
--log, or the API's logs of a job): each class's seconds a test, on
average over the jobs that ran it, its tests run again after failing
counted too.

1/1 is every screenshot, and every UI test but the iPad's.

usage: parts.py tests I/N UITESTS_DIRECTORY
       parts.py measure LOG...
       parts.py asked SCENARIOS OUTPUT SUMMARY
"""

from __future__ import annotations

import fnmatch
import hashlib
import json
import re
import sys
from pathlib import Path

# The UI tests' target, and the class of the iPad's tests (uitests.sh --ipad).
TARGET = "CartoucheGalleryUITests"
IPAD = "IPadUITests"

# A class of tests: final class StorageUITests: ConsoleTestCase {
CLASS = re.compile(r"^\s*(?:final\s+)?class\s+(\w+)\s*:\s*\w*TestCase\b", re.M)
TEST = re.compile(r"\bfunc\s+test\w*\s*\(")

# What each class's tests took on the CI's Macs, a test on average
# (measure()), by which the parts are shared.
SECONDS = Path(__file__).resolve().parent / "uitests-seconds.json"
# A test's end as xcodebuild says it, in a job's log, its time first stamped
# by GitHub: Test Case '-[CartoucheGalleryUITests.HomeUITests testOpens]'
# passed (12.345 seconds).
CASE = re.compile(r"Test Case '-\[\w+\.(\w+) (test\w*)\]' (?:passed|failed) \((\d+(?:\.\d+)?) seconds\)")
# uitests.sh once the tests have run; it tells of them again after.
DONE = re.compile(r"== UI tests: \d+ s in all")
# A job's day and the image of its Mac, as GitHub's log of it begins:
# 2026-12-10T12:04:16.7540580Z Image: xcode-27-arm64, then Version: 20261207.0423.1.
DAY = re.compile(r"^\ufeff?(\d{4}-\d\d-\d\d)T")
IMAGE = re.compile(r"Image: (\S+)\n\S+ Version: (\S+)")
ABOUT = ("The seconds a UI test of each class takes on the CI's Macs, by which launcher/Gallery/parts.py shares the UI "
         "tests on an iPhone between the Macs of screens.yml: what a class's tests took in a job, those run again after "
         "failing included, over how many tests it ran, on average over the jobs that ran it (measured). A class not "
         "listed takes as long a test as those listed on average. Measured anew from the logs of jobs \"UI tests on an "
         "iPhone\", of the image most of them land on: python3 launcher/Gallery/parts.py measure LOG... > "
         "launcher/Gallery/uitests-seconds.json")


def parse(text: str) -> tuple[int, int]:
    """(I, N) from "I/N", part I of N."""
    found = re.fullmatch(r"(\d+)/(\d+)", text.strip())
    if not found or not 1 <= int(found.group(1)) <= int(found.group(2)):
        raise ValueError(f"not a part: {text!r}, as 1/3 for the first of three")
    return int(found.group(1)), int(found.group(2))


# The line of a pull request's description that names the screens its label
# screenshots takes, each a scenario's name or a pattern of names, between
# backticks or not: Screenshots: iphone-home `iphone-sheet-*`
SCREENSHOTS = re.compile(r"^[ \t]*Screenshots:[ \t]*(.*)$", re.M)
# The most screens taken on one Mac: its job's timeout holds the slowest of
# them, every device's among them (test_parts.py). More, and every screen is
# taken, in parts.
ONE_MAC = 30


def asked(text: str, every: list[dict]) -> tuple[list[str], list[str]]:
    """The names of the scenarios of EVERY that the line Screenshots: of
    TEXT, a pull request's description, names, in their order in EVERY,
    and the names or patterns on that line that name none. Without that
    line, or a name on it that names a scenario, every scenario's."""
    names = [s["name"] for s in every]
    found = SCREENSHOTS.search(text or "")
    words = [word for word in re.split(r"[\s,`]+", found.group(1)) if word] if found else []
    chosen = {name for word in words for name in names if fnmatch.fnmatchcase(name, word)}
    unknown = [word for word in words if not any(fnmatch.fnmatchcase(name, word) for name in names)]
    return [name for name in names if name in chosen] if chosen else names, unknown


def only(every: list[dict], names: list[str]) -> list[dict]:
    """The scenarios of EVERY that NAMES names, in their order in EVERY."""
    unknown = sorted(set(names) - {s["name"] for s in every})
    if unknown:
        raise ValueError("no scenario is named " + ", ".join(unknown))
    return [s for s in every if s["name"] in set(names)]


def plan(text: str, every: list[dict]) -> tuple[dict[str, str], list[str], str]:
    """What the first job of screens.yml says of the screens a pull request
    asks for, whose description is TEXT: its outputs, scenarios (the names
    of those it takes, comma-separated, none for every one), parts (the
    parts of their job, [1] for those named, none for the workflow's own)
    and key (what their names add to the key of the Actions cache's note
    that they were taken, none for every one); its warnings, a name or a
    pattern that names no scenario; and what the run's summary says."""
    names, unknown = asked(text, every)
    warnings = [f"No scenario of launcher/Gallery/scenarios.json is named {word}, as the line Screenshots: of "
                "this pull request's description has it" for word in unknown]
    every_one = {"scenarios": "", "parts": "", "key": ""}
    if len(names) == len(every):
        return every_one, warnings, "Screenshots of every screen, in parts."
    if len(names) > ONE_MAC:
        return every_one, warnings, (f"The description names {len(names)} screens, more than the {ONE_MAC} one Mac "
                                     "takes: screenshots of every screen, in parts.")
    joined = ",".join(names)
    return ({"scenarios": joined, "parts": "[1]", "key": "-" + hashlib.sha256(joined.encode()).hexdigest()[:16]},
            warnings, f"Screenshots of the {len(names)} screen{'s' if len(names) != 1 else ''} the description "
            "names, on one Mac: " + ", ".join(f"`{name}`" for name in names) + ".")


def scenarios(every: list[dict], part: int, parts: int) -> list[dict]:
    """The scenarios of scenarios.json that part PART of PARTS takes, in
    their order there."""
    if parts == 1:
        chosen = list(every)
    elif part == parts:
        chosen = [s for s in every if s.get("device")]
    else:
        chosen = [s for s in every if not s.get("device")][part - 1::parts - 1]
    if not chosen:
        raise ValueError(f"part {part} of {parts} has no scenario: take the screenshots in fewer parts")
    return chosen


def classes(directory: Path) -> dict[str, int]:
    """Each class of UI tests in DIRECTORY's Swift files, but the iPad's,
    with how many tests it has: those after its line and before the next
    class's."""
    found: dict[str, int] = {}
    for path in sorted(directory.glob("*.swift")):
        text = path.read_text()
        heads = list(CLASS.finditer(text))
        for head, after in zip(heads, heads[1:] + [None]):
            tests = len(TEST.findall(text, head.end(), after.start() if after else len(text)))
            if tests and head.group(1) != IPAD:
                found[head.group(1)] = found.get(head.group(1), 0) + tests
    return found


def seconds(path: Path = SECONDS) -> dict[str, float]:
    """The seconds a test of each class takes, as PATH has them."""
    return {name: float(taken) for name, taken in json.loads(path.read_text())["seconds"].items()}


def weights(tests: dict[str, int], measured: dict[str, float]) -> dict[str, float]:
    """How long each class of TESTS, with how many tests it has, takes: its
    tests times the MEASURED seconds a test of it takes, or, for a class not
    measured, the seconds a measured test takes on average."""
    known = [name for name in tests if name in measured]
    count = sum(tests[name] for name in known)
    average = sum(measured[name] * tests[name] for name in known) / count if count else 1.0
    return {name: tests[name] * measured.get(name, average) for name in tests}


def measure(logs: list[str]) -> dict[str, float]:
    """The seconds a test of each class takes in LOGS, logs of jobs of the
    UI tests: all its tests' runs of a job added up, those run again after
    failing too, over how many tests it ran, on average over the jobs that
    ran it."""
    jobs: dict[str, list[float]] = {}
    for log in logs:
        taken: dict[str, float] = {}
        ran: dict[str, set[str]] = {}
        for line in log.splitlines():
            if DONE.search(line):
                break
            found = CASE.search(line)
            if found and found.group(1) != IPAD:
                taken[found.group(1)] = taken.get(found.group(1), 0.0) + float(found.group(3))
                ran.setdefault(found.group(1), set()).add(found.group(2))
        for name in taken:
            jobs.setdefault(name, []).append(taken[name] / len(ran[name]))
    return {name: round(sum(each) / len(each), 1) for name, each in sorted(jobs.items())}


def measured(logs: list[str]) -> str:
    """Which jobs LOGS are, those that ran a UI test: how many, of which
    days, on which images, "20 jobs of 2026-12-08 to 2026-12-10, on
    xcode-27-arm64 20261123.0387.2"."""
    ran = [log for log in logs if measure([log])]
    days = sorted({found.group(1) for log in ran for found in [DAY.match(log)] if found})
    images = sorted({" ".join(found.groups()) for log in ran for found in [IMAGE.search(log)] if found})
    said = f"{len(ran)} job{'s' if len(ran) != 1 else ''}"
    if days:
        said += f" of {days[0]}" if len(days) == 1 else f" of {days[0]} to {days[-1]}"
    if images:
        said += ", on " + ", ".join(images)
    return said


def shared(weights: dict[str, float], parts: int) -> list[list[str]]:
    """The classes of each part, PARTS of them: the one that weighs the most
    first, each to the part that weighs the least so far."""
    loads = [0.0] * parts
    chosen: list[list[str]] = [[] for _ in range(parts)]
    for name in sorted(weights, key=lambda name: (-weights[name], name)):
        least = loads.index(min(loads))
        chosen[least].append(name)
        loads[least] += weights[name]
    return [sorted(names) for names in chosen]


def options(weights: dict[str, float], part: int, parts: int) -> list[str]:
    """xcodebuild's options for the UI tests of part PART of PARTS."""
    every = shared(weights, parts)
    if part < parts:
        if not every[part - 1]:
            raise ValueError(f"part {part} of {parts} has no UI test: run them in fewer parts")
        return [f"-only-testing:{TARGET}/{name}" for name in every[part - 1]]
    others = sorted(name for names in every[:-1] for name in names)
    return [f"-skip-testing:{TARGET}/{name}" for name in [IPAD, *others]]


def main(argv: list[str]) -> int:
    usage = __doc__[__doc__.index("usage:"):].rstrip()
    if len(argv) == 5 and argv[1] == "asked":
        try:
            every = json.loads(Path(argv[2]).read_text())["scenarios"]
            outputs, warnings, said = plan(sys.stdin.read(), every)
            with open(argv[3], "a") as output:
                output.writelines(f"{key}={value}\n" for key, value in outputs.items())
            with open(argv[4], "a") as summary:
                summary.write(said + "\n")
        except (OSError, ValueError, KeyError) as error:
            print(f"parts.py: {error}", file=sys.stderr)
            return 1
        for warning in warnings:
            # A workflow command's message, its percent signs escaped.
            print("::warning::" + warning.replace("%", "%25"))
        print(said)
        return 0
    if len(argv) >= 3 and argv[1] == "measure":
        try:
            logs = [Path(name).read_text(errors="replace") for name in argv[2:]]
        except OSError as error:
            print(f"parts.py: {error}", file=sys.stderr)
            return 1
        taken = measure(logs)
        if not taken:
            print("parts.py: no UI test in these logs", file=sys.stderr)
            return 1
        print(json.dumps({"about": ABOUT, "measured": measured(logs), "seconds": taken}, indent=2))
        return 0
    if len(argv) != 4 or argv[1] != "tests":
        print(usage, file=sys.stderr)
        return 2
    try:
        part, parts = parse(argv[2])
        tests = classes(Path(argv[3]))
        if not tests:
            raise ValueError(f"no class of UI tests in {argv[3]}")
        print("\n".join(options(weights(tests, seconds()), part, parts)))
    except ValueError as error:
        print(f"parts.py: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
