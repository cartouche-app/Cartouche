#!/usr/bin/env python3
"""Say, test by test, what failed in the CI over the last days.

The CI failures workflow runs this every Monday. It reads the runs of the
repository's workflows over the days before (7 by default) with GitHub's API,
the jobs of each run that did not pass at its first try, and the jobs that
try a failed test again by themselves, the UI tests' (launcher/Gallery/
uitests.sh), whatever their result. It reads each one's log for the tests
that failed: XCTest's, Swift Testing's, the harness's list of failures,
unittest's, cargo's and node's. A failed job whose log names no test failed
is counted by the step that failed, and a step cut at its time limit says so.

It writes the tests that failed, the most often first, then the jobs that
failed without a test, then the runs that were run again and why, as
Markdown, to FILE and to the run's summary, and all of it as JSON. The
workflow puts the Markdown in the issue "CI failures, test by test"
(.github/ci-failures/README.md).

A run cancelled whole, as a newer push of its branch cancels it, says
nothing of a test: only its jobs that failed before it was are read. The
Dependabot runs of the dependency graph, which test nothing, are left out.

usage: report.py [--days N] [--until YYYY-MM-DD] [--repository OWNER/NAME]
                 [--markdown FILE] [--json FILE] [--summary FILE]
                 [--most-logs N]
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import subprocess
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from typing import Iterable, Protocol

TITLE = "CI failures, test by test"

# The events whose runs test something: not Dependabot's "dynamic" runs.
EVENTS = {"pull_request", "push", "workflow_dispatch", "schedule", "merge_group", "workflow_run"}

# Jobs that try a failed test again by themselves, and pass when it passes
# the second time: their logs are read whatever their result. They are in
# these workflows' runs alone.
TRIES_AGAIN = re.compile(r"\bUI tests\b")
TRIES_AGAIN_IN = {"Launcher screens", "Full test pass"}

# The longest a cell of the report's tables gets, how many rows a table has
# at most, and the longest the report gets: an issue's body holds 65,536
# characters.
CELL = 160
ROWS = 60
OTHER_ROWS = 30
LONGEST = 64_000

# A log line, without the time GitHub puts before it, nor the colours of a
# terminal.
STAMP = re.compile(r"^\ufeff?\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z ?")
COLOUR = re.compile(r"\x1b\[[0-9;]*[A-Za-z]|\x1b\]8;;[^\x1b\x07]*(?:\x1b\\|\x07)")

# XCTest: Test Case '-[Module.Class testName]' failed (1.234 seconds).
XCTEST_OBJC = re.compile(r"^Test [Cc]ase '-\[(?:[\w]+\.)?(\w+) (\w+)\]' (failed|passed)\b")
# XCTest in Swift's words: Test case 'Class.testName()' failed on 'iPhone' (1.2 seconds)
XCTEST_SWIFT = re.compile(r"^Test [Cc]ase '(?:[\w]+\.)?(\w+)\.(\w+)\(\)' (failed|passed)\b")
# Swift Testing: ✘ Test testName() failed after 0.1 seconds with 1 issue.
SWIFT_TESTING = re.compile(r"^\S*\s*✘ Test (.+?) (?:failed|recorded an issue)\b")
# The harness's list of the tests that failed (launcher/Harness/harness.sh):
# "== failed", then Class/testName() a line, each with its messages under it.
HARNESS_FAILED = re.compile(r"^(\w+)/(\w+)\(\)$")
# unittest: FAIL: test_name (module.Class.test_name), ERROR: the same; the
# name in parentheses was module.Class before Python 3.11.
UNITTEST = re.compile(r"^(FAIL|ERROR): (\w+) \(([\w.]+?)\)(?: \[.*\])?\s*$")
# cargo test: test path::to::name ... FAILED
CARGO = re.compile(r"^test (\S+) \.\.\. FAILED\b")
# node --test, TAP: not ok 3 - name
NODE = re.compile(r"^\s*not ok \d+ - (.+?)(?: # .*)?$")
# A step GitHub cut at its time limit.
TIMED_OUT = re.compile(r"^##\[error\]The action '(.+)' has timed out after (\d+) minutes")


@dataclass(frozen=True)
class Job:
    id: int
    name: str
    workflow: str
    run_id: int
    attempt: int
    event: str
    branch: str
    conclusion: str
    url: str
    started_at: str
    failed_steps: tuple[str, ...] = ()

    @property
    def where(self) -> str:
        """Where the job ran: in a pull request, on main, or in the Full test pass."""
        if self.workflow == "Full test pass":
            return "full pass"
        if self.event == "pull_request":
            return "pull request"
        if self.branch == "main":
            return "main"
        return "branch"

    @property
    def label(self) -> str:
        return f"{self.workflow} / {self.name}"


@dataclass(frozen=True)
class Found:
    """What a log says failed."""

    tests: tuple[str, ...] = ()
    # Tests that failed, then passed when tried again in the same job.
    passed_again: tuple[str, ...] = ()
    timed_out: tuple[str, ...] = ()


def clean(line: str) -> str:
    return COLOUR.sub("", STAMP.sub("", line.rstrip("\r\n")))


def read_log(text: str) -> Found:
    """The tests a job's log says failed, and those that passed when tried again."""
    failed: dict[str, None] = {}
    passed: set[str] = set()
    timed_out: dict[str, None] = {}
    in_harness_list = False
    for raw in text.splitlines():
        line = clean(raw)
        stripped = line.strip()
        if stripped == "== failed":
            in_harness_list = True
            continue
        if in_harness_list:
            found = HARNESS_FAILED.match(stripped)
            if found and not line.startswith((" ", "\t")):
                failed[f"{found.group(1)}/{found.group(2)}"] = None
                continue
            if line.startswith((" ", "\t")) or not stripped:
                continue
            in_harness_list = False
        for pattern in (XCTEST_OBJC, XCTEST_SWIFT):
            found = pattern.match(stripped)
            if found:
                name = f"{found.group(1)}/{found.group(2)}"
                if found.group(3) == "failed":
                    failed[name] = None
                else:
                    passed.add(name)
                break
        else:
            found = UNITTEST.match(stripped)
            if found:
                test, where = found.group(2), found.group(3)
                if where.endswith(f".{test}"):
                    where = where[: -len(test) - 1]
                failed[f"{where}/{test}"] = None
                continue
            for pattern in (SWIFT_TESTING, CARGO, NODE):
                found = pattern.match(stripped)
                if found:
                    failed[found.group(1)] = None
                    break
            else:
                found = TIMED_OUT.match(stripped)
                if found:
                    timed_out[f"{found.group(1)} (cut at {found.group(2)} min)"] = None
    again = tuple(name for name in failed if name in passed)
    return Found(tuple(failed), again, tuple(timed_out))


class Api(Protocol):
    def runs(self, day: dt.date) -> list[dict]: ...
    def jobs(self, run_id: int, attempt: int | None) -> list[dict]: ...
    def log(self, job_id: int) -> str: ...


@dataclass
class Report:
    since: dt.date
    until: dt.date
    runs: int = 0
    logs: int = 0
    logs_left: int = 0
    # test -> the jobs it failed in, and in how many it passed when tried again
    tests: dict[str, list[Job]] = field(default_factory=lambda: defaultdict(list))
    passed_again: dict[str, int] = field(default_factory=lambda: defaultdict(int))
    # job without a test -> its jobs, with what failed
    others: dict[str, list[tuple[Job, str]]] = field(default_factory=lambda: defaultdict(list))
    # runs tried more than once: run -> the jobs that failed before
    again: dict[int, list[Job]] = field(default_factory=lambda: defaultdict(list))
    failed_jobs: int = 0


def to_job(run: dict, job: dict) -> Job:
    steps = tuple(step.get("name", "?") for step in job.get("steps") or [] if step.get("conclusion") == "failure")
    return Job(
        id=job["id"],
        name=job.get("name", "?"),
        workflow=run.get("name", "?"),
        run_id=run["id"],
        attempt=job.get("run_attempt") or run.get("run_attempt") or 1,
        event=run.get("event", ""),
        branch=run.get("head_branch") or "",
        conclusion=job.get("conclusion") or "",
        url=job.get("html_url") or run.get("html_url", ""),
        started_at=job.get("started_at") or run.get("created_at", ""),
        failed_steps=steps,
    )


def days(since: dt.date, until: dt.date) -> Iterable[dt.date]:
    day = since
    while day <= until:
        yield day
        day += dt.timedelta(days=1)


def gather(api: Api, since: dt.date, until: dt.date, most_logs: int) -> Report:
    report = Report(since, until)
    to_read: list[tuple[Job, bool]] = []
    for day in days(since, until):
        for run in api.runs(day):
            if run.get("event") not in EVENTS or run.get("status") != "completed":
                continue
            report.runs += 1
            attempt = run.get("run_attempt") or 1
            # A run that passed at its first try, with no job that tries a test
            # again, has nothing to say.
            if attempt == 1 and run.get("conclusion") == "success" and run.get("name") not in TRIES_AGAIN_IN:
                continue
            tries = [(attempt, api.jobs(run["id"], None))] + [(n, api.jobs(run["id"], n)) for n in range(1, attempt)]
            for number, listed in tries:
                for raw in listed:
                    job = to_job(run, raw)
                    if number < attempt:
                        job = Job(**{**job.__dict__, "attempt": number})
                    failed = job.conclusion in ("failure", "timed_out")
                    if failed:
                        report.failed_jobs += 1
                        if number < attempt:
                            report.again[run["id"]].append(job)
                    if failed or (TRIES_AGAIN.search(job.name) and job.conclusion == "success"):
                        to_read.append((job, failed))
    # The failed jobs first, then the jobs that passed, the newest first in each.
    to_read.sort(key=lambda item: (item[1], item[0].started_at), reverse=True)
    for index, (job, failed) in enumerate(to_read):
        if report.logs >= most_logs:
            report.logs_left = len(to_read) - index
            break
        try:
            found = read_log(api.log(job.id))
        except Exception as error:  # A log GitHub no longer has, or did not keep.
            found = Found()
            if failed:
                report.others[job.label].append((job, f"no log to read ({type(error).__name__})"))
            report.logs += 1
            continue
        report.logs += 1
        for test in found.tests:
            if test in found.passed_again:
                report.passed_again[test] += 1
            report.tests[test].append(job)
        if failed and not set(found.tests) - set(found.passed_again):
            what = "; ".join(found.timed_out) or ", ".join(job.failed_steps) or "no step named"
            report.others[job.label].append((job, what))
    return report


def cell(text: str) -> str:
    text = text.replace("|", "\\|").replace("\n", " ")
    return text if len(text) <= CELL else text[: CELL - 1] + "…"


def counted(jobs: list[Job]) -> str:
    places: dict[str, int] = defaultdict(int)
    for job in jobs:
        places[job.where] += 1
    plural = {"pull request": "pull requests", "full pass": "full passes", "branch": "branches", "main": "main"}
    return ", ".join(f"{count} {plural[where] if count > 1 else where}" for where, count in sorted(places.items()))


def link(job: Job) -> str:
    return f"[{job.started_at[:10] or 'job'}]({job.url})"


def markdown(report: Report) -> str:
    lines = [
        f"# {TITLE}",
        "",
        f"From {report.since.isoformat()} to {report.until.isoformat()}, UTC: {report.runs} runs read, "
        f"{report.failed_jobs} jobs failed, {len(report.again)} runs run again, {report.logs} logs read"
        + (f", {report.logs_left} more not read" if report.logs_left else "")
        + ". Written by the CI failures workflow (.github/ci-failures/README.md); each week replaces it.",
        "",
        "## Tests that failed",
        "",
    ]
    ranked = sorted(report.tests.items(), key=lambda item: (-len(item[1]), item[0]))
    if ranked:
        lines += [
            "| Test | Failed | Passed when tried again | Where | Jobs | Last |",
            "| --- | ---: | ---: | --- | --- | --- |",
        ]
        for test, jobs in ranked[:ROWS]:
            newest = max(jobs, key=lambda job: job.started_at)
            labels = ", ".join(sorted({job.label for job in jobs}))
            lines.append(f"| `{cell(test)}` | {len(jobs)} | {report.passed_again.get(test, 0)} | "
                         f"{counted(jobs)} | {cell(labels)} | {link(newest)} |")
        if len(ranked) > ROWS:
            lines.append(f"\nAnd {len(ranked) - ROWS} other tests, once or twice each: the JSON of the run lists them.")
    else:
        lines.append("None.")
    lines += ["", "## Jobs that failed without a failed test", ""]
    others = sorted(report.others.items(), key=lambda item: (-len(item[1]), item[0]))
    if others:
        lines += ["| Job | Failed | What failed | Where | Last |", "| --- | ---: | --- | --- | --- |"]
        for label, found in others[:OTHER_ROWS]:
            jobs = [job for job, _ in found]
            whats = defaultdict(int)
            for _, what in found:
                whats[what] += 1
            said = "; ".join(f"{what} ({count})" if count > 1 else what
                             for what, count in sorted(whats.items(), key=lambda item: -item[1]))
            newest = max(jobs, key=lambda job: job.started_at)
            lines.append(f"| {cell(label)} | {len(found)} | {cell(said)} | {counted(jobs)} | {link(newest)} |")
    else:
        lines.append("None.")
    lines += ["", "## Runs run again", ""]
    if report.again:
        lines += ["| Run | Tries | Failed before | Where |", "| --- | ---: | --- | --- |"]
        for run_id, jobs in sorted(report.again.items(), key=lambda item: -item[0])[:OTHER_ROWS]:
            first = jobs[0]
            failed = ", ".join(sorted({job.name for job in jobs}))
            url = re.sub(r"/job/\d+$", "", first.url)
            lines.append(f"| [{cell(first.workflow)}]({url}) | {max(job.attempt for job in jobs) + 1} | "
                         f"{cell(failed)} | {first.where} |")
    else:
        lines.append("None.")
    text = "\n".join(lines) + "\n"
    if len(text) > LONGEST:
        cut = "\n\nThe rest is in the JSON of the run.\n"
        text = text[: text.rindex("\n", 0, LONGEST - len(cut))] + cut
    return text


def as_json(report: Report) -> dict:
    def job(job: Job) -> dict:
        return {"workflow": job.workflow, "job": job.name, "where": job.where, "url": job.url,
                "started_at": job.started_at, "attempt": job.attempt}

    return {
        "since": report.since.isoformat(),
        "until": report.until.isoformat(),
        "runs": report.runs,
        "failed_jobs": report.failed_jobs,
        "logs": report.logs,
        "logs_left": report.logs_left,
        "tests": {test: {"failed": [job(j) for j in jobs], "passed_again": report.passed_again.get(test, 0)}
                  for test, jobs in sorted(report.tests.items())},
        "jobs_without_a_test": {label: [{**job(j), "what": what} for j, what in found]
                                for label, found in sorted(report.others.items())},
        "runs_run_again": {str(run): [job(j) for j in jobs] for run, jobs in sorted(report.again.items())},
    }


class GhApi:
    """GitHub's API through gh, which the workflow's token signs in."""

    def __init__(self, repository: str):
        self.repository = repository

    def get(self, path: str) -> dict | list:
        out = subprocess.run(["gh", "api", path], check=True, capture_output=True, text=True).stdout
        return json.loads(out)

    def runs(self, day: dt.date) -> list[dict]:
        found: list[dict] = []
        page = 1
        while True:
            # At most 1,000 runs a search: a day is far from that.
            listed = self.get(f"repos/{self.repository}/actions/runs?created={day.isoformat()}&per_page=100&page={page}")
            runs = listed.get("workflow_runs", []) if isinstance(listed, dict) else []
            found += runs
            if len(runs) < 100:
                return found
            page += 1

    def jobs(self, run_id: int, attempt: int | None) -> list[dict]:
        path = (f"repos/{self.repository}/actions/runs/{run_id}/attempts/{attempt}/jobs" if attempt
                else f"repos/{self.repository}/actions/runs/{run_id}/jobs")
        found: list[dict] = []
        page = 1
        while True:
            listed = self.get(f"{path}?per_page=100&page={page}")
            jobs = listed.get("jobs", []) if isinstance(listed, dict) else []
            found += jobs
            if len(jobs) < 100:
                return found
            page += 1

    def log(self, job_id: int) -> str:
        return subprocess.run(["gh", "api", f"repos/{self.repository}/actions/jobs/{job_id}/logs"],
                              check=True, capture_output=True, text=True, errors="replace").stdout


def main(argv: list[str] | None = None, api: Api | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--until", type=dt.date.fromisoformat,
                        default=dt.datetime.now(dt.timezone.utc).date() - dt.timedelta(days=1),
                        help="the last day read, yesterday by default")
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--markdown", type=Path)
    parser.add_argument("--json", type=Path)
    parser.add_argument("--summary", type=Path)
    parser.add_argument("--most-logs", type=int, default=800)
    args = parser.parse_args(argv)
    if api is None:
        if not args.repository:
            parser.error("--repository, or GITHUB_REPOSITORY")
        api = GhApi(args.repository)
    since = args.until - dt.timedelta(days=args.days - 1)
    report = gather(api, since, args.until, args.most_logs)
    text = markdown(report)
    for path in (args.markdown, args.summary):
        if path:
            with path.open("a" if path == args.summary else "w") as file:
                file.write(text)
    if args.json:
        args.json.write_text(json.dumps(as_json(report), indent=2) + "\n")
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
