"""A pull request's screenshots, only once it asks for them (Launcher screens,
.github/workflows/screens.yml; docs/decisions/233.md): with the label
screenshots, which a pull request that changes what players see takes when
its screens are ready for Ad to look at. Its UI tests run whatever its
labels, once for what it changes in the gallery's files; the screenshots
too, once it asks for them. The three Macs of the screenshots took about two
hours of each run, for every change to the launcher, whose screens most do
not change.

    python3 -m unittest discover -s launcher/Gallery -p 'test_screens_asked.py'

The first job's step that says what runs runs here as the workflow has it.
"""

import os
import re
import subprocess
import tempfile
import textwrap
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/screens.yml"


def jobs(text: str) -> dict[str, str]:
    """Each job's block, by its key."""
    return dict(re.findall(r"(?ms)^  ([\w-]+):\n(.*?)(?=^  [\w-]+:\n|\Z)", text.split("\njobs:\n", 1)[1]))


def steps(block: str) -> dict[str, str]:
    """Each step of a job's block, by its name."""
    return dict(re.findall(r"(?ms)^      - name: ([^\n]+)\n(.*?)(?=^      - |\Z)", block))


def script(step: str) -> str:
    """A step's script, as the runner gets it."""
    run = re.search(r"(?m)^        run: \|\n((?:(?:          [^\n]*)?\n)*)", step)
    return textwrap.dedent(run.group(1))


def condition(block: str) -> str:
    return re.search(r"(?m)^    if: \$\{\{ (.*) \}\}$", block).group(1)


class Asked(unittest.TestCase):
    def setUp(self):
        self.workflow = WORKFLOW.read_text()
        self.jobs = jobs(self.workflow)

    def plan(self, **env) -> tuple[dict[str, str], str]:
        """The outputs and the summary of the first job's step What runs."""
        run = script(steps(self.jobs["taken"])["What runs"])
        with tempfile.TemporaryDirectory() as work:
            output, summary = Path(work, "output"), Path(work, "summary")
            output.touch()
            summary.touch()
            values = {"CHANGED": "true", "ASKED": "false", "TESTED": "", "SHOT": "",
                      "BRANCH": "launcher-screens/claude/a-change", **env}
            done = subprocess.run(["bash", "--noprofile", "--norc", "-eo", "pipefail", "-c", run],
                                  capture_output=True, text=True, timeout=30,
                                  env=dict(os.environ, GITHUB_OUTPUT=str(output), GITHUB_STEP_SUMMARY=str(summary),
                                           **values))
            self.assertEqual(done.returncode, 0, done.stderr)
            outputs = dict(line.split("=", 1) for line in output.read_text().splitlines())
            return outputs, summary.read_text()

    def test_the_ui_tests_run_and_the_screenshots_wait_for_the_label(self):
        outputs, summary = self.plan()
        self.assertEqual(outputs, {"tests": "true", "shots": "false"})
        self.assertIn("does not carry the label `screenshots`", summary)
        # Asked for, both, as before.
        outputs, _ = self.plan(ASKED="true", TESTED="false", SHOT="false")
        self.assertEqual(outputs, {"tests": "true", "shots": "true"})

    def test_the_label_added_once_the_tests_passed_takes_the_screenshots_alone(self):
        outputs, summary = self.plan(ASKED="true", TESTED="true", SHOT="false")
        self.assertEqual(outputs, {"tests": "false", "shots": "true"})
        self.assertIn("The UI tests of these very changes passed already.", summary)

    def test_screenshots_taken_already_are_not_taken_again(self):
        outputs, summary = self.plan(ASKED="true", TESTED="true", SHOT="true")
        self.assertEqual(outputs, {"tests": "false", "shots": "false"})
        self.assertIn("are on `launcher-screens/claude/a-change` already", summary)

    def test_nothing_runs_for_a_pull_request_that_changes_none_of_the_gallerys_files(self):
        for asked in ("true", "false"):
            outputs, _ = self.plan(CHANGED="false", ASKED=asked)
            self.assertEqual(outputs, {"tests": "false", "shots": "false"}, asked)

    def test_the_label_and_each_push_run_the_workflow(self):
        types = re.search(r"(?m)^  pull_request:\n    types: \[([^\]]*)\]$", self.workflow).group(1)
        self.assertEqual({name.strip() for name in types.split(",")}, {"opened", "synchronize", "reopened", "labeled"})
        # The first job reads the label from the event, as the label stood
        # when it ran.
        taken = self.jobs["taken"]
        asked = "contains(github.event.pull_request.labels.*.name, 'screenshots')"
        self.assertIn(f"ASKED: ${{{{ {asked} }}}}\n", taken)
        self.assertIn(asked, steps(taken)["Were their screenshots taken already?"])

    def test_the_jobs_run_unless_the_first_job_said_they_need_not(self):
        # Whatever that job's result: a failure there runs them all.
        self.assertIn("needs.taken.outputs.tests != 'false'", condition(self.jobs["build"]))
        self.assertIn("needs.taken.outputs.shots != 'false'", condition(self.jobs["build"]))
        for job in ("screens", "ipad"):
            self.assertIn("needs.taken.outputs.tests != 'false'", condition(self.jobs[job]), job)
            self.assertNotIn("shots", condition(self.jobs[job]), job)
        self.assertIn("needs.taken.outputs.shots != 'false'", condition(self.jobs["shots"]))
        self.assertNotIn("outputs.tests", condition(self.jobs["shots"]))
        for job in ("build", "screens", "ipad", "shots"):
            self.assertTrue(condition(self.jobs[job]).startswith("!cancelled() && "), job)
            self.assertNotIn("'true'", condition(self.jobs[job]), job)

    def test_each_note_goes_where_the_first_job_looks_for_it(self):
        def notes(block: str, prefix: str) -> set[tuple[str, str]]:
            return set(re.findall(rf"(?m)^          path: (build/[\w-]+)\n          key: ([\w-]+)-\$\{{\{{ {prefix}\.changes \}}\}}$",
                                  block))
        looked_for = notes(self.jobs["taken"], r"steps\.changes\.outputs")
        kept = notes(self.jobs["memo"], r"needs\.taken\.outputs")
        self.assertEqual(looked_for, {("build/ui-tests-passed", "ui-tests"), ("build/screenshots-taken", "ui-shots")})
        self.assertEqual(kept, looked_for)
        # The UI tests' note once both of their jobs passed, the screenshots'
        # once they were all taken: each apart.
        memo = steps(self.jobs["memo"])
        self.assertIn("needs.screens.result == 'success' && needs.ipad.result == 'success'",
                      memo["Note that the UI tests passed"])
        self.assertIn("needs.shots.result == 'success'", memo["Note that the screenshots are taken"])


if __name__ == "__main__":
    unittest.main()
