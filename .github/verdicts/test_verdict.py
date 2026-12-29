"""Tests of verdict.py: a workflow's verdict passes when every job it needs passed or had nothing to run.

Run from the repository root: python3 -m unittest discover -s .github/verdicts -v
"""

from __future__ import annotations

import io
import json
import re
import shlex
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import verdict  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def needs(**results: str | None) -> str:
    return json.dumps({job: ({"result": result, "outputs": {}} if result is not None else {})
                       for job, result in results.items()})


class Verdict(unittest.TestCase):
    def run_verdict(self, given: str) -> tuple[int, str, str]:
        with tempfile.TemporaryDirectory() as folder:
            summary = Path(folder) / "summary.md"
            out = io.StringIO()
            with redirect_stdout(out):
                status = verdict.main(["--needs", given, "--summary", str(summary)])
            return status, out.getvalue(), summary.read_text()

    def test_jobs_that_passed_or_had_nothing_to_run_pass(self):
        status, _, summary = self.run_verdict(needs(harness="success", ipad="skipped"))
        self.assertEqual(status, 0)
        self.assertIn("| harness | passed |", summary)
        self.assertIn("| ipad | nothing to run |", summary)

    def test_a_job_that_failed_fails_it(self):
        status, out, summary = self.run_verdict(needs(harness="success", ipad="failure"))
        self.assertEqual(status, 1)
        self.assertIn("| ipad | failure: not passed |", summary)
        self.assertIn("::error::", out)

    def test_a_cancelled_run_fails_it(self):
        # A run cancelled whole: a verdict skipped then would count as passed.
        self.assertEqual(self.run_verdict(needs(screens="cancelled", ipad="cancelled", shots="skipped"))[0], 1)

    def test_a_job_with_no_result_fails_it(self):
        self.assertEqual(self.run_verdict(needs(mac=None, signer="success"))[0], 1)
        self.assertEqual(self.run_verdict(needs(mac="neutral"))[0], 1)

    def test_no_job_to_judge_fails_it(self):
        status, _, summary = self.run_verdict("{}")
        self.assertEqual(status, 1)
        self.assertEqual(summary, "No job to judge.\n")


def runs(condition: str, needs: dict[str, dict[str, str]]) -> bool:
    """What GitHub makes of a job's CONDITION, written with these words alone."""
    words = condition.removeprefix("${{").removesuffix("}}").replace("!cancelled()", "True").replace("&&", "and").replace("||", "or")
    words = re.sub(r"needs\.([\w-]+)\.(?:outputs\.)?([\w-]+)", lambda name: repr(needs[name[1]].get(name[2], "")), words)
    return bool(eval(words.strip(), {"__builtins__": {}}))


class Workflows(unittest.TestCase):
    """Each verdict main requires needs its workflow's test jobs and runs whatever their results."""

    def test_each_verdict_needs_every_test_job_and_runs_always(self):
        import yaml

        expected = {
            "harness.yml": ("Harness verdict", {"harness", "ipad"}),
            # The gallery's build too, whose failure skips the others.
            "screens.yml": ("Launcher screens verdict", {"build", "screens", "ipad", "shots"}),
            "builder.yml": ("Builder verdict", {"signer", "signer-mac", "mac"}),
        }
        required = {check["context"] for rule in json.loads((ROOT / ".github/rulesets/main.json").read_text())["rules"]
                    if rule["type"] == "required_status_checks" for check in rule["parameters"]["required_status_checks"]}
        for name, (title, jobs) in expected.items():
            with self.subTest(workflow=name):
                workflow = yaml.safe_load((ROOT / ".github/workflows" / name).read_text())
                job = workflow["jobs"]["verdict"]
                self.assertEqual(job["name"], title)
                self.assertIn(title, required)
                self.assertEqual(set(job["needs"]), jobs)
                self.assertEqual(job["if"], "${{ always() }}")
                self.assertIn(".github/verdicts/verdict.py --needs \"$NEEDS\"", job["steps"][-1]["run"])
                self.assertEqual(job["steps"][-1]["env"]["NEEDS"], "${{ toJSON(needs) }}")
                # On every pull request, which may change none of its files,
                # and on each of its pushes: a label may run it again too.
                triggers = workflow.get("on", workflow.get(True))
                filters = triggers["pull_request"] or {}
                self.assertEqual(set(filters) - {"types"}, set())
                self.assertLessEqual({"opened", "synchronize", "reopened"},
                                     set(filters.get("types", ["opened", "synchronize", "reopened"])))

    def test_the_mac_app_is_built_whoever_built_its_signer(self):
        # The verdict passes for a job skipped: the app's must not be, for
        # want of a signer the first job found in the cache.
        import yaml

        jobs = yaml.safe_load((ROOT / ".github/workflows/builder.yml").read_text())["jobs"]

        def built(signer_ends: str = "success", **found: str) -> tuple[bool, bool]:
            needs = {"built": found}
            signer = runs(jobs["signer-mac"]["if"], needs)
            needs["signer-mac"] = {"result": signer_ends if signer else "skipped"}
            return signer, runs(jobs["mac"]["if"], needs)

        self.assertEqual(built(changed="true", signer="false"), (True, True))
        self.assertEqual(built(changed="true", signer="true"), (False, True))
        self.assertEqual(built(changed="false"), (False, False))
        self.assertEqual(built(changed="true", built="true", signer="false"), (False, False))
        # The signer failed, or no Mac came: no app, and the verdict fails.
        for ended in ("failure", "cancelled"):
            self.assertEqual(built(ended, changed="true", signer="false"), (True, False))
        # What is published, and the Full test pass, build theirs: the first
        # job, which alone reads the cache, is a pull request's.
        self.assertEqual(built(), (True, True))
        self.assertEqual(jobs["built"]["if"], "${{ github.event_name == 'pull_request' }}")
        restored = [job for job, steps in jobs.items() for step in steps["steps"] if "actions/cache/restore@" in step.get("uses", "")]
        self.assertEqual(set(restored), {"built"})

    def test_the_harness_looks_at_the_same_files_on_main_and_in_a_pull_request(self):
        # A file added to one list and not to the other would leave its
        # changes untested on main, or in pull requests.
        import yaml

        workflow = yaml.safe_load((ROOT / ".github/workflows/harness.yml").read_text())
        on_main = {path.removesuffix("/**") for path in workflow.get("on", workflow.get(True))["push"]["paths"]}
        script = workflow["jobs"]["tested"]["steps"][1]["run"]
        in_pull_requests = set(shlex.split(re.search(r"FILES=\((.*?)\)", script, re.DOTALL).group(1)))
        self.assertEqual(in_pull_requests, on_main)


if __name__ == "__main__":
    unittest.main()
