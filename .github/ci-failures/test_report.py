"""Tests of report.py: what it reads in a job's log, and what it reports.

Run from the repository root: python3 -m unittest discover -s .github/ci-failures -v
"""

from __future__ import annotations

import datetime as dt
import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import report  # noqa: E402

DAY = dt.date(2026, 11, 29)


def stamped(*lines: str) -> str:
    """Lines as GitHub keeps them in a job's log: each after its time."""
    return "".join(f"2026-11-29T10:00:{n % 60:02d}.1234567Z {line}\n" for n, line in enumerate(lines))


class ReadingALog(unittest.TestCase):
    def test_xctest_names_each_test_that_failed_once(self):
        found = report.read_log(stamped(
            "Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' started (Iteration 1 of 2).",
            "Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' failed (12.5 seconds).",
            "Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' started (Iteration 2 of 2).",
            "Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' failed (11.0 seconds).",
            "Test Case '-[CartoucheGalleryUITests.GameUITests testALog]' passed (3.0 seconds).",
        ))
        self.assertEqual(found.tests, ("GuideUITests/testTheMacsStep",))
        self.assertEqual(found.passed_again, ())

    def test_a_test_that_passes_when_tried_again_says_so(self):
        found = report.read_log(stamped(
            "Test Case '-[CartoucheGalleryUITests.GameUITests testALog]' failed (40.1 seconds).",
            "Test Case '-[CartoucheGalleryUITests.GameUITests testALog]' passed (12.0 seconds).",
        ))
        self.assertEqual(found.tests, ("GameUITests/testALog",))
        self.assertEqual(found.passed_again, ("GameUITests/testALog",))

    def test_xctest_in_swifts_words(self):
        found = report.read_log(stamped(
            "Test case 'PlayTests.testPlayStartsTheGame()' failed on 'Clone 1 of iPhone 17 Pro' (1.204 seconds)",
            "Test case 'PlayTests.testAnother()' passed on 'Clone 1 of iPhone 17 Pro' (0.2 seconds)",
        ))
        self.assertEqual(found.tests, ("PlayTests/testPlayStartsTheGame",))

    def test_the_harnesss_list_of_failures(self):
        # As harness.sh writes it: names at the start of a line, messages under them.
        found = report.read_log(stamped(
            "** TEST EXECUTE FAILED **",
            "== failed",
            "PlayTests/testPlayStartsTheGameInCartouchesPlace()",
            '    XCTAssertEqual failed: ("Optional("# Cartouche")") is not equal to',
            "PlayTests/testTheLinesThePlayerWroteInEnvStay()",
            "    XCTAssertEqual failed: (1) is not equal to (2)",
            "##[error]Process completed with exit code 65.",
        ))
        self.assertEqual(found.tests, ("PlayTests/testPlayStartsTheGameInCartouchesPlace",
                                       "PlayTests/testTheLinesThePlayerWroteInEnvStay"))

    def test_unittest_old_and_new_names(self):
        found = report.read_log(stamped(
            "======================================================================",
            "FAIL: test_the_games_folder_that_fills_up_is_named (test_end_to_end.FullDisk.test_the_games_folder_that_fills_up_is_named)",
            "----------------------------------------------------------------------",
            "ERROR: test_a_save (test_saves.Saves)",
            "FAIL: test_each_kind (test_kinds.Kinds.test_each_kind) [kind='smb']",
            "FAILED (failures=2, errors=1)",
        ))
        self.assertEqual(found.tests, ("test_end_to_end.FullDisk/test_the_games_folder_that_fills_up_is_named",
                                       "test_saves.Saves/test_a_save",
                                       "test_kinds.Kinds/test_each_kind"))

    def test_swift_testing_cargo_and_node(self):
        found = report.read_log(stamped(
            "\x1b[91m✘\x1b[0m Test signatureOfAnEmptyFile() failed after 0.010 seconds with 1 issue.",
            "test release::tests::a_bad_signature_is_refused ... FAILED",
            "test release::tests::a_good_one_is_taken ... ok",
            "not ok 4 - a report past its limit is refused",
            "ok 5 - a report is kept",
        ))
        self.assertEqual(found.tests, ("signatureOfAnEmptyFile()", "release::tests::a_bad_signature_is_refused",
                                       "a report past its limit is refused"))

    def test_a_step_cut_at_its_time_limit(self):
        found = report.read_log(stamped(
            "##[error]The action 'Take the screenshots' has timed out after 15 minutes.",
        ))
        self.assertEqual(found.tests, ())
        self.assertEqual(found.timed_out, ("Take the screenshots (cut at 15 min)",))

    def test_a_passing_log_names_nothing(self):
        found = report.read_log(stamped(
            "test_x (mod.Class.test_x) ... ok",
            "Ran 405 tests in 1180.656s",
            "OK (skipped=3)",
            "\t Executed 53 tests, with 0 failures (0 unexpected) in 1.027 (1.045) seconds",
        ))
        self.assertEqual(found, report.Found())


def run(id: int, name: str, conclusion: str, *, attempt: int = 1, event: str = "pull_request",
        branch: str = "claude/a", status: str = "completed") -> dict:
    return {"id": id, "name": name, "conclusion": conclusion, "run_attempt": attempt, "event": event,
            "head_branch": branch, "status": status, "html_url": f"https://github.test/runs/{id}",
            "created_at": "2026-11-29T10:00:00Z"}


def job(id: int, name: str, conclusion: str, *, failed_step: str | None = None, started: str = "2026-11-29T10:00:00Z") -> dict:
    steps = [{"name": "Set up job", "conclusion": "success"}]
    if failed_step:
        steps.append({"name": failed_step, "conclusion": "failure"})
    return {"id": id, "name": name, "conclusion": conclusion, "steps": steps, "started_at": started,
            "html_url": f"https://github.test/runs/1/job/{id}"}


class FakeApi:
    def __init__(self, runs: dict[dt.date, list[dict]], jobs: dict, logs: dict[int, str]):
        self._runs, self._jobs, self._logs = runs, jobs, logs
        self.read: list[int] = []
        self.listed: list[tuple[int, int | None]] = []

    def runs(self, day: dt.date) -> list[dict]:
        return self._runs.get(day, [])

    def jobs(self, run_id: int, attempt: int | None) -> list[dict]:
        self.listed.append((run_id, attempt))
        listed = self._jobs.get((run_id, attempt), [])
        if isinstance(listed, Exception):
            raise listed
        return listed

    def log(self, job_id: int) -> str:
        self.read.append(job_id)
        if job_id not in self._logs:
            raise RuntimeError("gone")
        return self._logs[job_id]


def week() -> FakeApi:
    ui_failed = stamped("Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' failed (1.0 seconds).")
    return FakeApi(
        runs={
            DAY: [
                # Failed at its first try, passed at its second.
                run(1, "Launcher screens", "success", attempt=2),
                # Passed: its UI tests' log is read all the same.
                run(2, "Launcher screens", "success"),
                # Passed, in a workflow with no UI tests: not even listed.
                run(3, "CI", "success", event="push", branch="main"),
                # Failed on main, at a step with no test.
                run(4, "Builder", "failure", event="workflow_dispatch", branch="main"),
                # Dependabot's graph, and a run still going: left out.
                run(5, "cargo in /installer", "failure", event="dynamic", branch="main"),
                run(6, "Harness", "failure", status="in_progress"),
                # The Full test pass, whose harness failed a test.
                run(7, "Full test pass", "failure", event="push", branch="main"),
            ],
        },
        jobs={
            (1, None): [job(11, "UI tests on an iPhone (1)", "success")],
            (1, 1): [job(10, "UI tests on an iPhone (1)", "failure", failed_step="UI tests")],
            (2, None): [job(20, "UI tests on an iPhone (2)", "success"), job(21, "Screenshots (1)", "success")],
            (4, None): [job(40, "Mac app", "failure", failed_step="Take the screenshots")],
            (7, None): [job(70, "Launcher harness / Harness tests", "failure", failed_step="Build the harness and run its tests"),
                        job(71, "Launcher screens / UI tests on an iPad", "failure", failed_step="UI tests on an iPad")],
        },
        logs={
            10: ui_failed,
            11: stamped("Test Case '-[CartoucheGalleryUITests.GuideUITests testTheMacsStep]' passed (1.0 seconds)."),
            20: stamped("Test Case '-[CartoucheGalleryUITests.GameUITests testALog]' failed (1.0 seconds).",
                        "Test Case '-[CartoucheGalleryUITests.GameUITests testALog]' passed (1.0 seconds)."),
            40: stamped("##[error]The action 'Take the screenshots' has timed out after 15 minutes."),
            70: stamped("== failed", "PlayTests/testPlay()", "    XCTAssertTrue failed"),
            # 71's log is gone.
        },
    )


class Gathering(unittest.TestCase):
    def test_what_a_week_says(self):
        api = week()
        found = report.gather(api, DAY, DAY, most_logs=100)
        self.assertEqual(found.runs, 5)
        self.assertEqual(found.failed_jobs, 4)
        self.assertEqual(sorted(found.tests), ["GameUITests/testALog", "GuideUITests/testTheMacsStep", "PlayTests/testPlay"])
        self.assertEqual(found.passed_again, {"GameUITests/testALog": 1})
        self.assertEqual([job.where for job in found.tests["PlayTests/testPlay"]], ["full pass"])
        self.assertEqual([job.attempt for job in found.tests["GuideUITests/testTheMacsStep"]], [1])
        self.assertEqual(sorted(found.others), ["Builder / Mac app", "Full test pass / Launcher screens / UI tests on an iPad"])
        self.assertEqual(found.others["Builder / Mac app"][0][1], "Take the screenshots (cut at 15 min)")
        self.assertIn("no log to read", found.others["Full test pass / Launcher screens / UI tests on an iPad"][0][1])
        self.assertEqual(list(found.again), [1])
        # Neither the CI's run that passed, nor Dependabot's, nor the one going.
        self.assertNotIn(3, [run for run, _ in api.listed])
        self.assertNotIn(5, [run for run, _ in api.listed])
        self.assertNotIn(6, [run for run, _ in api.listed])
        # The screenshots that passed are not read.
        self.assertNotIn(21, api.read)

    def test_the_failed_jobs_are_read_first_when_logs_run_short(self):
        api = week()
        found = report.gather(api, DAY, DAY, most_logs=2)
        self.assertEqual(found.logs, 2)
        self.assertEqual(found.logs_left, 4)
        self.assertNotIn(11, api.read)
        self.assertNotIn(20, api.read)

    def test_the_report_ranks_the_tests_and_says_where(self):
        text = report.markdown(report.gather(week(), DAY, DAY, most_logs=100))
        self.assertTrue(text.startswith(f"# {report.TITLE}\n"))
        self.assertIn("From 2026-11-29 to 2026-11-29, UTC: 5 runs read, 4 jobs failed, 1 runs run again", text)
        self.assertIn("| `GameUITests/testALog` | 1 | 1 | 1 pull request | Launcher screens / UI tests on an iPhone (2) |", text)
        self.assertIn("| `PlayTests/testPlay` | 1 | 0 | 1 full pass |", text)
        self.assertIn("| Builder / Mac app | 1 | Take the screenshots (cut at 15 min) | 1 main |", text)
        self.assertIn("| [Launcher screens](https://github.test/runs/1) | 2 | UI tests on an iPhone (1) | pull request |", text)
        self.assertNotIn("did not list", text)

    def test_a_run_github_did_not_list_is_said_and_the_rest_read(self):
        api = week()
        api._jobs[(4, None)] = report.GhError("repos/o/r/actions/runs/4/jobs?per_page=100&page=1",
                                              "gh: Server Error (HTTP 502)\n", 1)
        with redirect_stderr(io.StringIO()) as said:
            found = report.gather(api, DAY, DAY, most_logs=100)
        self.assertEqual([(run.workflow, run.where, what) for run, what in found.unlisted],
                         [("Builder", "main", "Server Error (HTTP 502)")])
        self.assertIn("::warning::The jobs of run 4 were not listed: Server Error (HTTP 502)", said.getvalue())
        # The other runs are read all the same.
        self.assertEqual(sorted(found.tests), ["GameUITests/testALog", "GuideUITests/testTheMacsStep", "PlayTests/testPlay"])
        self.assertEqual(sorted(found.others), ["Full test pass / Launcher screens / UI tests on an iPad"])
        text = report.markdown(found)
        self.assertIn(", 1 runs whose jobs GitHub did not list.", text)
        self.assertIn("## Runs GitHub did not list", text)
        self.assertIn("| [Builder](https://github.test/runs/4) | 1 | main | Server Error (HTTP 502) |", text)
        self.assertEqual(report.as_json(found)["runs_not_listed"][0]["said"], "Server Error (HTTP 502)")

    def test_a_test_that_fails_most_comes_first_and_cells_stay_short(self):
        found = report.Report(DAY, DAY)
        a = report.Job(1, "x", "W", 1, 1, "pull_request", "b", "failure", "https://github.test/j/1", "2026-11-29T01:00:00Z")
        found.tests["often"] = [a, a, a]
        found.tests["once " + "y" * 400] = [a]
        text = report.markdown(found)
        self.assertLess(text.index("`often`"), text.index("`once"))
        self.assertIn("…", text)
        self.assertIn("3 pull requests", text)

    def test_the_report_fits_in_an_issue(self):
        found = report.Report(DAY, DAY)
        long = "https://github.test/" + "j" * 140
        for n in range(300):
            a = report.Job(n, "x" * 200, "W" * 200, n, 1, "pull_request", "b", "failure", long, "2026-11-29T01:00:00Z")
            found.tests[f"test {n} " + "z" * 300] = [a]
            found.others[f"job {n} " + "o" * 300] = [(a, "w" * 300)]
            found.again[n] = [a]
        self.assertLessEqual(len(report.markdown(found)), 65_536)
        # Should the tables' rows ever outgrow it, the end is cut.
        longest, report.LONGEST = report.LONGEST, 5_000
        try:
            text = report.markdown(found)
        finally:
            report.LONGEST = longest
        self.assertLessEqual(len(text), 5_000)
        self.assertTrue(text.endswith("|\n\nThe rest is in the JSON of the run.\n"))

    def test_main_writes_the_markdown_the_summary_and_the_json(self):
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder)
            (out / "summary.md").write_text("Before.\n")
            with redirect_stdout(io.StringIO()):
                status = report.main(["--days", "1", "--until", DAY.isoformat(), "--markdown", str(out / "report.md"),
                                      "--json", str(out / "report.json"), "--summary", str(out / "summary.md")],
                                     api=week())
            self.assertEqual(status, 0)
            self.assertTrue((out / "report.md").read_text().startswith(f"# {report.TITLE}"))
            self.assertTrue((out / "summary.md").read_text().startswith("Before.\n# "))
            data = json.loads((out / "report.json").read_text())
            self.assertEqual(data["tests"]["GameUITests/testALog"]["passed_again"], 1)
            self.assertEqual(data["runs_run_again"]["1"][0]["attempt"], 1)


class Answer:
    """What gh did, as subprocess.run tells it."""

    def __init__(self, returncode: int = 0, stdout: str = "", stderr: str = ""):
        self.returncode, self.stdout, self.stderr = returncode, stdout, stderr


class FakeGh:
    """gh's answers to each path, in turn, and the report's waits."""

    def __init__(self, answers: dict[str, list[Answer]]):
        self.answers = answers
        self.asked: list[str] = []
        self.args: list[list[str]] = []
        self.slept: list[float] = []

    def run(self, args: list[str], **_) -> Answer:
        self.args.append(args)
        self.asked.append(args[-1])
        return self.answers[args[-1]].pop(0)

    def api(self) -> report.GhApi:
        return report.GhApi("o/r", run=self.run, sleep=self.slept.append, now=lambda: 1_000.0)


JOBS = "repos/o/r/actions/runs/1/jobs?per_page=100&page=1"
LOG = "repos/o/r/actions/jobs/7/logs"


class AskingGitHub(unittest.TestCase):
    def test_an_error_of_githubs_own_is_asked_again(self):
        gh = FakeGh({JOBS: [Answer(1, stderr="gh: Server Error (HTTP 502)\n"),
                            Answer(1, stderr="error connecting to api.github.com\n"),
                            Answer(0, stdout=json.dumps({"jobs": [{"id": 5}]}))]})
        with redirect_stderr(io.StringIO()) as said:
            self.assertEqual(gh.api().jobs(1, None), [{"id": 5}])
        self.assertEqual(gh.slept, [10, 30])
        self.assertIn(f"::warning::{JOBS}: Server Error (HTTP 502); asked again in 10 s", said.getvalue())

    def test_an_answer_that_will_not_change_is_not_asked_again(self):
        gh = FakeGh({LOG: [Answer(1, stderr="gh: Not Found (HTTP 404)\n")]})
        with self.assertRaises(report.GhError) as raised:
            gh.api().log(7)
        self.assertEqual((raised.exception.status, raised.exception.said), (404, "Not Found (HTTP 404)"))
        self.assertEqual(str(raised.exception), f"{LOG}: Not Found (HTTP 404)")
        self.assertEqual(gh.slept, [])

    def test_the_token_past_its_limit_waits_for_the_reset(self):
        spent = Answer(1, stderr="gh: API rate limit exceeded for installation ID 1. (HTTP 403)\n")
        gh = FakeGh({JOBS: [spent, spent, Answer(0, stdout='{"jobs": []}')],
                     "rate_limit": [Answer(0, stdout=json.dumps({"resources": {"core": {"remaining": 0, "reset": 1_100}}})),
                                    Answer(0, stdout=json.dumps({"resources": {"core": {"remaining": 0, "reset": 9_000}}}))]})
        with redirect_stderr(io.StringIO()):
            self.assertEqual(gh.api().jobs(1, None), [])
        # Until the reset, and LONGEST_WAIT at most.
        self.assertEqual(gh.slept, [101, report.LONGEST_WAIT])

    def test_asking_too_fast_waits_a_minute(self):
        fast = Answer(1, stderr="gh: You have exceeded a secondary rate limit. (HTTP 403)\n")
        gh = FakeGh({LOG: [fast, Answer(0, stdout="the log")],
                     "rate_limit": [Answer(0, stdout=json.dumps({"resources": {"core": {"remaining": 4_000, "reset": 1_100}}}))]})
        with redirect_stderr(io.StringIO()):
            self.assertEqual(gh.api().log(7), "the log")
        self.assertEqual(gh.slept, [60])

    def test_gh_writes_the_logs_with_their_colours(self):
        # The runners' gh refuses an answer with a terminal's escape
        # sequences, as nearly every log holds, unless told it may.
        gh = FakeGh({LOG: [Answer(0, stdout="\x1b[31mred\x1b[0m")]})
        self.assertEqual(gh.api().log(7), "\x1b[31mred\x1b[0m")
        self.assertEqual(gh.args, [["gh", "api", "--allow-escape-sequences", LOG]])

    def test_a_gh_from_before_that_flag_is_asked_without_it(self):
        gh = FakeGh({LOG: [Answer(1, stderr="unknown flag: --allow-escape-sequences\n\nUsage:  gh api <endpoint> [flags]\n"),
                           Answer(0, stdout="the log"), Answer(0, stdout="the log again")]})
        api = gh.api()
        self.assertEqual(api.log(7), "the log")
        self.assertEqual(api.log(7), "the log again")
        self.assertEqual(gh.args[1:], [["gh", "api", LOG]] * 2)
        self.assertEqual(gh.slept, [])

    def test_what_gh_refuses_to_write_is_not_asked_again(self):
        refused = "the response contains terminal escape sequences; pass --allow-escape-sequences to output it anyway"
        gh = FakeGh({LOG: [Answer(1, stderr=refused + "\n")]})
        with self.assertRaises(report.GhError) as raised:
            gh.api().log(7)
        self.assertTrue(raised.exception.refused)
        self.assertEqual(gh.slept, [])

    def test_the_waits_end(self):
        down = Answer(1, stderr="gh: Bad Gateway (HTTP 502)\n")
        gh = FakeGh({LOG: [down] * 4})
        with redirect_stderr(io.StringIO()), self.assertRaises(report.GhError):
            gh.api().log(7)
        self.assertEqual(gh.slept, list(report.WAITS))
        # And all the waits of a run stay under WAITED.
        gh = FakeGh({LOG: [down] * 2})
        api = gh.api()
        api.waited = report.WAITED - 20
        with redirect_stderr(io.StringIO()), self.assertRaises(report.GhError):
            api.log(7)
        self.assertEqual(gh.slept, [10])


if __name__ == "__main__":
    unittest.main()
