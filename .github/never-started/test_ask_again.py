"""Tests of ask_again.py, and of the workflow that runs it.

Run from the repository root: python3 -m unittest discover -s .github/never-started -v
"""

from __future__ import annotations

import io
import os
import re
import subprocess
import sys
import tempfile
import types
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ask_again  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

HEAD = "a" * 40
# What GitHub writes on a job it never started, as its API gives it.
NEVER = [{"path": ".github", "annotation_level": "failure", "title": "",
          "message": "The job was not acquired by Runner of type hosted even after multiple attempts"}]


def job(number: int, name: str, conclusion: str = "success", runner: str = "GitHub Actions 1", notes=()) -> dict:
    return {"id": number, "name": name, "conclusion": conclusion, "runner_name": runner, "notes": list(notes)}


def without_a_mac(number: int, name: str) -> dict:
    return job(number, name, "cancelled", "", NEVER)


def run(number: int = 10, **given) -> dict:
    return {"id": number, "run_number": number, "name": "Launcher screens", "workflow_id": 7, "status": "completed",
            "conclusion": "failure", "run_attempt": 1, "event": "pull_request", "head_branch": "change", "head_sha": HEAD,
            "head_repository": {"full_name": "owner/repo", "owner": {"login": "owner"}}, **given}


VERDICT = job(99, "Launcher screens verdict", "failure")


class Fake:
    """GitHub's API, with these runs of a workflow, these jobs and these open pull requests (whose head is OWNER:BRANCH)."""

    def __init__(self, runs: list[dict], jobs: list[dict], pulls: dict[str, str] | None = None):
        self.runs, self.jobs = runs, jobs
        self.pulls = {"owner:change": HEAD} if pulls is None else pulls
        self.asked: list[str] = []

    def get(self, path: str, **query: str):
        self.asked.append(path)
        if found := re.fullmatch(r"actions/runs/(\d+)", path):
            return next(run for run in self.runs if run["id"] == int(found[1]))
        if re.fullmatch(r"actions/runs/\d+/jobs", path):
            first = (int(query["page"]) - 1) * int(query["per_page"])
            return {"jobs": self.jobs[first:first + int(query["per_page"])]}
        if found := re.fullmatch(r"check-runs/(\d+)/annotations", path):
            return next(job for job in self.jobs if job["id"] == int(found[1]))["notes"]
        if found := re.fullmatch(r"actions/workflows/(\d+)/runs", path):
            return {"workflow_runs": [run for run in self.runs
                                      if run["workflow_id"] == int(found[1]) and run["head_branch"] == query["branch"]]}
        if path == "pulls":
            assert query["state"] == "open"
            return [{"head": {"sha": self.pulls[query["head"]]}}] if query["head"] in self.pulls else []
        raise AssertionError(path)


class Judged(unittest.TestCase):
    def judge(self, jobs: list[dict], *others: dict, pulls=None, **given) -> ask_again.Answer:
        this = run(**given)
        self.api = Fake([this, *others], jobs, pulls)
        return ask_again.judge(self.api, this)

    def test_jobs_github_never_started_are_asked_for_again(self):
        answer = self.judge([job(1, "Build the gallery"), without_a_mac(2, "UI tests on an iPhone (2)"),
                             without_a_mac(3, "UI tests on an iPhone (4)"), job(4, "Screenshots", "skipped", ""), VERDICT])
        self.assertTrue(answer.again)
        self.assertEqual(answer.jobs, ("UI tests on an iPhone (2)", "UI tests on an iPhone (4)"))

    def test_as_many_times_as_github_does_it(self):
        self.assertTrue(self.judge([without_a_mac(1, "Mac app")], run_attempt=50).again)
        self.assertFalse(self.judge([without_a_mac(1, "Mac app")], run_attempt=51).again)

    def test_a_job_that_ran_and_failed_is_left_to_whoever_follows_the_run(self):
        # GitHub would run it again with the others.
        answer = self.judge([without_a_mac(1, "UI tests on an iPhone (2)"), job(2, "UI tests on an iPad", "failure"), VERDICT])
        self.assertFalse(answer.again)
        self.assertEqual(answer.jobs, ("UI tests on an iPad",))
        self.assertFalse(self.judge([job(1, "Harness tests", "timed_out")]).again)

    def test_a_job_someone_or_a_newer_run_stopped_is_not_one_github_never_started(self):
        for stopped in (job(1, "Mac app", "cancelled", ""), job(1, "Mac app", "cancelled", "", [{"message": None}]),
                        job(1, "Mac app", "cancelled", "", [{"message": "Canceling since a higher priority waiting request exists"}]),
                        # It ran: a program may write GitHub's words itself.
                        job(1, "Mac app", "cancelled", "GitHub Actions 1", NEVER)):
            self.assertFalse(self.judge([without_a_mac(2, "Signer for the Mac"), stopped]).again)

    def test_a_verdict_that_failed_alone_asks_for_nothing(self):
        self.assertFalse(self.judge([job(1, "Harness tests"), job(2, "Harness verdict", "failure")]).again)

    def test_a_run_that_passed_or_runs_again_already_is_left(self):
        for given in ({"status": "queued", "conclusion": None}, {"status": "in_progress", "conclusion": None}, {"conclusion": "success"}):
            self.assertFalse(self.judge([without_a_mac(1, "Mac app")], **given).again)
            self.assertEqual(self.api.asked, [])

    def test_only_the_newest_run_of_its_workflow_on_its_branch(self):
        jobs = [without_a_mac(1, "Harness tests")]
        self.assertFalse(self.judge(jobs, run(11, status="in_progress")).again)
        # An older one, another workflow's and another branch's do not count.
        self.assertTrue(self.judge(jobs, run(9), run(12, workflow_id=8), run(13, head_branch="other")).again)
        # Nor does one started by hand on the pull request's branch: they do not stop each other.
        self.assertTrue(self.judge(jobs, run(11, event="workflow_dispatch")).again)

    def test_a_forks_branch_named_main_is_not_main(self):
        jobs = [without_a_mac(1, "Harness tests")]
        fork = run(11, head_branch="main", head_sha="b" * 40, head_repository={"owner": {"login": "someone"}})
        self.assertTrue(self.judge(jobs, fork, event="push", head_branch="main").again)
        this = {"head_branch": "main", "head_repository": {"owner": {"login": "someone"}}}
        self.assertTrue(self.judge(jobs, run(11, event="push", head_branch="main"), pulls={"someone:main": HEAD}, **this).again)

    def test_a_pull_request_closed_or_pushed_to_since_is_left(self):
        jobs = [without_a_mac(1, "Harness tests")]
        self.assertFalse(self.judge(jobs, pulls={}).again)
        self.assertFalse(self.judge(jobs, pulls={"owner:change": "b" * 40}).again)
        self.assertFalse(self.judge(jobs, head_repository=None).again)

    def test_a_run_started_by_hand_on_main_is_left_the_full_test_pass_apart(self):
        jobs = [without_a_mac(1, "Mac app")]
        by_hand = {"event": "workflow_dispatch", "head_branch": "main"}
        self.assertFalse(self.judge(jobs, name="Builder", **by_hand).again)
        self.assertTrue(self.judge(jobs, name="Full test pass", **by_hand).again)
        self.assertTrue(self.judge(jobs, name="Builder", event="workflow_dispatch").again)
        self.assertTrue(self.judge(jobs, name="Full test pass", event="push", head_branch="main").again)

    def test_every_job_of_a_long_run_is_read(self):
        many = [job(number, f"Test {number}") for number in range(1, 151)]
        self.assertFalse(self.judge([without_a_mac(200, "First"), *many, job(201, "Last", "failure")]).again)
        self.assertEqual(self.judge([*many, without_a_mac(200, "Last")]).jobs, ("Last",))


class Said(unittest.TestCase):
    def say(self, api: Fake, number: int = 10) -> tuple[str, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            with redirect_stdout(out), redirect_stderr(err):
                self.assertEqual(ask_again.main([str(number), "--repository", "owner/repo", "--summary", str(summary)], api), 0)
            return out.getvalue(), err.getvalue(), summary.read_text()

    def test_the_number_alone_when_it_is_to_be_asked_for_again(self):
        out, err, summary = self.say(Fake([run(run_attempt=3)], [without_a_mac(1, "UI tests on an iPhone (2)"), VERDICT]))
        self.assertEqual(out, "10\n")
        self.assertEqual(err, "Launcher screens, try 3: asked for again, GitHub never started what did not pass: UI tests on an iPhone (2)\n")
        self.assertEqual(summary, "[Run 10](https://github.com/owner/repo/actions/runs/10) of " + err)

    def test_nothing_when_it_is_left_and_why(self):
        out, err, _ = self.say(Fake([run()], [job(1, "Harness tests", "failure")]))
        self.assertEqual(out, "")
        self.assertEqual(err, "Launcher screens, try 1: left as it is, a job ran and did not pass, or was stopped: Harness tests\n")

    def test_a_name_a_fork_writes_stays_text(self):
        # GitHub reads a line that begins with :: as a command, and the summary as Markdown and HTML.
        out, err, _ = self.say(Fake([run()], [job(1, "a\n::error::b <img src=x> [c](d) `e`" + "f" * 200, "failure")]))
        self.assertEqual(out, "")
        self.assertEqual(len(err.splitlines()), 1)
        self.assertNotRegex(err, r"[<>`\[\]|]")
        self.assertLess(len(err), 200)


class Asked(unittest.TestCase):
    def github(self, *answers: tuple[int, str]) -> ask_again.GitHub:
        self.commands: list[list[str]] = []
        self.waited: list[float] = []
        left = list(answers)

        def answer(command, **_):
            self.commands.append(command)
            code, text = left.pop(0)
            return types.SimpleNamespace(returncode=code, stdout=text if code == 0 else "", stderr=text)

        return ask_again.GitHub("owner/repo", answer, self.waited.append)

    def test_the_branch_is_a_value_of_the_question_never_a_part_of_its_address(self):
        github = self.github((0, '{"workflow_runs": []}'))
        self.assertEqual(github.get("actions/workflows/7/runs", branch="a&b=c d", per_page="100"), {"workflow_runs": []})
        self.assertEqual(self.commands, [["gh", "api", "-X", "GET", "repos/owner/repo/actions/workflows/7/runs",
                                          "-f", "branch=a&b=c d", "-f", "per_page=100"]])

    def test_what_github_does_not_answer_is_asked_again_a_few_times(self):
        github = self.github((1, "HTTP 502"), (1, "HTTP 502"), (0, "[]"))
        with redirect_stderr(io.StringIO()):
            self.assertEqual(github.get("pulls"), [])
        self.assertEqual(self.waited, [5, 20])
        github = self.github(*[(1, "HTTP 404")] * 4)
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            github.get("pulls")


class Workflows(unittest.TestCase):
    """The workflow asks again for the runs of each workflow that wants a Mac, and its token writes from one job alone."""

    def setUp(self):
        try:
            import yaml
        except ImportError:
            self.skipTest("PyYAML is not installed (the Workflow audit installs it)")
        self.workflows = {path.name: yaml.safe_load(path.read_text()) for path in sorted((ROOT / ".github/workflows").glob("*.yml"))}
        self.workflow = self.workflows["never-started.yml"]
        # YAML 1.1 reads the key on as true.
        self.on = self.workflow[True]

    def test_every_workflow_that_wants_a_mac_is_followed_but_the_release(self):
        def wants_a_mac(workflow: dict) -> bool:
            return any("ubuntu" not in str(job["runs-on"]) for job in workflow["jobs"].values() if "runs-on" in job)

        wanted = {workflow["name"] for workflow in self.workflows.values() if wants_a_mac(workflow)}
        # A release's own thread runs its jobs again: it publishes.
        self.assertIn("Release", wanted)
        self.assertEqual(set(self.on["workflow_run"]["workflows"]), wanted - {"Release"} | {ask_again.FULL_PASS},
                         "the workflows of never-started.yml's workflow_run")
        self.assertEqual(self.on["workflow_run"]["types"], ["completed"])

    def test_the_jobs_that_judge_the_others_are_known_by_their_names(self):
        judging, others = set(), set()
        for workflow in self.workflows.values():
            if workflow["name"] not in self.on["workflow_run"]["workflows"]:
                continue
            for key, job in workflow["jobs"].items():
                judges = any("verdict.py" in step.get("run", "") for step in job.get("steps", []))
                (judging if judges else others).add(job.get("name", key))
        self.assertGreaterEqual(judging, {"Harness verdict", "Every test passed"})
        self.assertEqual({name for name in judging if not ask_again.JUDGES.fullmatch(name)}, set())
        self.assertEqual({name for name in others if ask_again.JUDGES.fullmatch(name)}, set())
        self.assertTrue(ask_again.JUDGES.fullmatch("Harness / Harness verdict"))

    def test_only_the_job_that_runs_nothing_from_the_repository_can_write(self):
        jobs = self.workflow["jobs"]
        self.assertEqual(self.workflow["permissions"], {"contents": "read"})
        self.assertEqual(jobs["again"]["permissions"], {"actions": "write"})
        self.assertEqual(set(jobs["read"]["permissions"].values()), {"read"})
        self.assertFalse([step for step in jobs["again"]["steps"] if "uses" in step], "the job that asks checks nothing out")

    def test_what_a_fork_writes_never_reaches_a_script(self):
        # Of the run, only its number and how it ended.
        text = (ROOT / ".github/workflows/never-started.yml").read_text()
        self.assertEqual(set(re.findall(r"github\.event\.workflow_run\.(\w+)", text)), {"id", "conclusion"})
        for job in self.workflow["jobs"].values():
            for step in job["steps"]:
                self.assertNotIn("${{", step.get("run", ""))
                # main's own files: the commit of the run is never checked out.
                self.assertNotIn("ref", step.get("with", {}))

    def ask(self, status: str, *answers: str) -> tuple[int, str, list[str]]:
        """What the script of the job that asks does, when GitHub gives these answers in turn, and this status of the run."""
        script = self.workflow["jobs"]["again"]["steps"][0]["run"]
        with tempfile.TemporaryDirectory() as folder:
            asked = Path(folder) / "asked"
            asked.touch()
            (Path(folder) / "answers").write_text("\n".join(answers) + "\n")
            for name, stand_in in (("sleep", "exit 0"), ("gh", """echo "$*" >> "$HERE/asked"
                case "$*" in
                  "api -X POST "*)
                    answer="$(sed -n "$(grep -c POST "$HERE/asked")p" "$HERE/answers")"
                    [ "$answer" = ok ] || { echo "gh: $answer" >&2; exit 1; } ;;
                  *) [ "$STATUS" ] || exit 1; echo "$STATUS" ;;
                esac""")):
                (Path(folder) / name).write_text(f"#!/bin/bash\n{stand_in}\n")
                (Path(folder) / name).chmod(0o755)
            done = subprocess.run(["bash", "-e", "-c", script], capture_output=True, text=True, env={
                "PATH": f"{folder}:{os.environ['PATH']}", "HERE": folder, "STATUS": status, "RUN": "10", "GITHUB_REPOSITORY": "owner/repo"})
            return done.returncode, done.stdout, [line for line in asked.read_text().splitlines() if "POST" in line]

    def test_the_job_that_asks_asks_until_github_answers_or_someone_asked_before(self):
        code, said, asked = self.ask("completed", "ok")
        self.assertEqual((code, said, asked), (0, "", ["api -X POST repos/owner/repo/actions/runs/10/rerun-failed-jobs"]))
        code, said, asked = self.ask("completed", "HTTP 502", "ok")
        self.assertEqual((code, len(asked)), (0, 2))
        code, said, asked = self.ask("queued", "This workflow run is already running (HTTP 403)")
        self.assertEqual((code, len(asked)), (0, 1))
        self.assertIn("::notice::", said)
        code, said, asked = self.ask("completed", *["HTTP 403"] * 9)
        self.assertEqual((code, len(asked)), (1, 4))
        self.assertIn("::error::", said)
        # GitHub answers nothing at all: red, not "someone asked before".
        code, said, _ = self.ask("", "HTTP 502")
        self.assertEqual(code, 1)
        self.assertNotIn("::notice::", said)

    def test_asks_only_on_main_and_not_in_a_dry_run(self):
        condition = self.workflow["jobs"]["again"]["if"]
        self.assertIn("github.ref == 'refs/heads/main'", condition)
        self.assertIn("!inputs.dry-run", condition)


if __name__ == "__main__":
    unittest.main()
