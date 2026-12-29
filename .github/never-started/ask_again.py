#!/usr/bin/env python3
"""Say whether GitHub is to be asked again for the jobs of a run it never started.

When GitHub has no Mac to give, it cancels a job it never started, 15 minutes
or more after the job asked for one: no test ran, and the run is red all the
same (decision 263). The Jobs never started workflow runs this on each run of
the workflows that ask for Macs that ended red. It prints the run's number
when every job that did not pass is one GitHub never started, and the
workflow's second job has GitHub run those again; else it prints nothing. Why,
in both cases, goes to the error output and to the workflow's summary.

A run is asked for again only when:

- it has ended: someone may have asked again before this did;
- GitHub still runs it again: it does 50 times at most (MOST_TIMES);
- it is the newest of its workflow on its branch: most of these workflows run
  one at a time on a branch, the last run started stopping the others;
- its pull request, when it has one, is still open and at the run's commit;
- on main, nobody started it by hand, the Full test pass apart: the Builder
  and the Installer publish from there, and whoever started them follows them;
- each of its jobs that did not pass never started: no machine took it, and it
  has the words GitHub writes on it then (NEVER_STARTED), which a job that
  someone or a newer run stopped does not have. The jobs that judge the others
  (JUDGES) do not count: they are red because the others are. A job that ran
  and failed has a log to read, and GitHub runs again every job that did not
  pass, or none: such a run is left to whoever follows it.

usage: ask_again.py RUN [--repository OWNER/NAME] [--summary FILE]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Protocol

NEVER_STARTED = "The job was not acquired by Runner of type hosted"
JUDGES = re.compile(r"(?:.+ / )?(?:.+ verdict|Every test passed)")
PASSED = {"success", "skipped", "neutral"}
FULL_PASS = "Full test pass"
MOST_TIMES = 50

# GitHub answers an error of its own now and then: asked again after each of
# these waits, in seconds.
WAITS = (5, 20, 60)


class Api(Protocol):
    def get(self, path: str, **query: str) -> Any: ...


@dataclass(frozen=True)
class Answer:
    again: bool
    why: str
    jobs: tuple[str, ...] = ()


def jobs_of(api: Api, run: int) -> list[dict]:
    """The jobs of a run, the latest try of each."""
    found: list[dict] = []
    page = 1
    while True:
        jobs = api.get(f"actions/runs/{run}/jobs", per_page="100", page=str(page))["jobs"]
        found += jobs
        if len(jobs) < 100:
            return found
        page += 1


def never_started(api: Api, job: dict) -> bool:
    """Whether GitHub gave up on a job that no machine had taken."""
    if job.get("runner_name"):
        return False
    return any(NEVER_STARTED in (note.get("message") or "") for note in api.get(f"check-runs/{job['id']}/annotations"))


def is_newest(api: Api, run: dict) -> bool:
    """Whether no newer run of its workflow is on its branch.

    The runs of pull requests are compared with each other alone: a fork may
    name its branch main.
    """
    of_a_pull_request = run["event"] == "pull_request"
    listed = api.get(f"actions/workflows/{run['workflow_id']}/runs", branch=run["head_branch"], per_page="100")
    return not any(other["run_number"] > run["run_number"] for other in listed["workflow_runs"]
                   if (other["event"] == "pull_request") == of_a_pull_request)


def is_open(api: Api, run: dict) -> bool:
    """Whether an open pull request is still at the commit the run tested."""
    owner = ((run.get("head_repository") or {}).get("owner") or {}).get("login")
    if not owner:
        return False  # The fork is gone.
    pulls = api.get("pulls", state="open", head=f"{owner}:{run['head_branch']}", per_page="100")
    return any(pull["head"]["sha"] == run["head_sha"] for pull in pulls)


def judge(api: Api, run: dict, default: str = "main") -> Answer:
    def left(why: str, *jobs: str) -> Answer:
        return Answer(False, why, jobs)

    if run["status"] != "completed":
        return left("it is running again already")
    if run["conclusion"] in PASSED:
        return left("it passed")
    if run["run_attempt"] > MOST_TIMES:
        return left(f"GitHub runs a run again {MOST_TIMES} times at most")
    if run["event"] == "workflow_dispatch" and run["head_branch"] == default and run["name"] != FULL_PASS:
        return left(f"someone started it by hand on {default}, where it may publish")
    if not is_newest(api, run):
        return left("a newer run of its workflow is on its branch")
    if run["event"] == "pull_request" and not is_open(api, run):
        return left("its pull request is closed, or at another commit")
    red = [job for job in jobs_of(api, run["id"]) if job["conclusion"] not in PASSED and not JUDGES.fullmatch(job["name"])]
    ended = [job["name"] for job in red if not never_started(api, job)]
    if ended:
        return left("a job ran and did not pass, or was stopped", *ended)
    if not red:
        return left("GitHub started each of its jobs")
    return Answer(True, "GitHub never started what did not pass", tuple(job["name"] for job in red))


def plain(text: str) -> str:
    """A name the run gives, which a fork writes as it likes, as text and nothing else."""
    return re.sub(r"[^\w .,:()/+-]", "?", text)[:100]


def said(run: dict, answer: Answer) -> str:
    """The answer in a line: 'App, try 2: asked for again, GitHub never started …: Build Cartouche.ipa'."""
    line = f"{plain(run['name'])}, try {run['run_attempt']}: {'asked for again' if answer.again else 'left as it is'}, {answer.why}"
    if answer.jobs:
        line += ": " + ", ".join(plain(job) for job in answer.jobs)
    return line


class GitHub:
    """GitHub's API through gh, which the workflow's token signs in."""

    def __init__(self, repository: str, run=subprocess.run, sleep=time.sleep):
        self.repository = repository
        self._run, self._sleep = run, sleep

    def get(self, path: str, **query: str) -> Any:
        command = ["gh", "api", "-X", "GET", f"repos/{self.repository}/{path}"]
        for name, value in query.items():
            command += ["-f", f"{name}={value}"]
        for wait in (*WAITS, None):
            done = self._run(command, capture_output=True, text=True)
            if done.returncode == 0:
                return json.loads(done.stdout)
            print(f"GitHub did not answer {path}: {done.stderr.strip()}", file=sys.stderr)
            if wait is not None:
                self._sleep(wait)
        raise SystemExit(f"GitHub does not answer {path}")


def main(argv: list[str] | None = None, api: Api | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("run", type=int, help="the run's number")
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", ""), help="OWNER/NAME")
    parser.add_argument("--summary", type=Path, help="a Markdown file to add the answer to")
    args = parser.parse_args(argv)
    api = api or GitHub(args.repository)
    run = api.get(f"actions/runs/{args.run}")
    answer = judge(api, run)
    line = said(run, answer)
    print(line, file=sys.stderr)
    if args.summary:
        url = f"{os.environ.get('GITHUB_SERVER_URL', 'https://github.com')}/{args.repository}/actions/runs/{run['id']}"
        with args.summary.open("a") as out:
            out.write(f"[Run {run['id']}]({url}) of {line}\n")
    if answer.again:
        print(run["id"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
