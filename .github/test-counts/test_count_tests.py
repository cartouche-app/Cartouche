"""Tests of count_tests.py: a test job that ran no test fails.

Run from the repository root: python3 -m unittest discover -s .github/test-counts -v
"""

from __future__ import annotations

import fnmatch
import io
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import count_tests  # noqa: E402


class Logs(unittest.TestCase):
    def test_swift_test_counts_the_whole_run_not_each_suite(self):
        count = count_tests.count_log(
            "Test Suite 'ConsoleTests' passed at 2026-11-30 15:23:12.\n"
            "\t Executed 5 tests, with 0 failures (0 unexpected) in 0.042 (0.044) seconds\n"
            "Test Suite 'SkippedTests' passed at 2026-11-30 15:23:12.\n"
            "\t Executed 9 tests, with 1 test skipped and 0 failures (0 unexpected) in 0.7 (0.7) seconds\n"
            "Test Suite 'All tests' passed at 2026-11-30 15:23:26.\n"
            "\t Executed 53 tests, with 1 test skipped and 0 failures (0 unexpected) in 1.0 (1.0) seconds\n"
            "\x1b[1m◇\x1b[0m Test run started.\n"
            "\x1b[92m✔\x1b[0m Test run with 4 tests in 2 suites passed after 0.010 seconds.\n")
        self.assertEqual(count_tests.Count(ran=56, skipped=1, found=True), count)

    def test_every_test_skipped_ran_nothing(self):
        # The storage tests without their servers.
        count = count_tests.count_log(
            "2026-11-30T15:23:26.1Z \t Executed 12 tests, with 12 tests skipped and 0 failures (0 unexpected) in 0.1 (0.1) seconds\n"
            "2026-11-30T15:23:26.2Z ✔ Test run with 0 tests passed after 0.001 seconds.\n")
        self.assertEqual(count_tests.Count(ran=0, skipped=12, found=True), count)

    def test_unittest_each_run_added_up(self):
        count = count_tests.count_log(
            "test_a (test_x.X.test_a) ... ok\n"
            "----------------------------------------------------------------------\n"
            "Ran 405 tests in 1180.656s\n"
            "\n"
            "OK (skipped=3)\n"
            "Ran 7 tests in 0.1s\n"
            "\n"
            "FAILED (failures=1, skipped=2)\n"
            "Ran 2 tests in 0.1s\n"
            "\n"
            "OK\n")
        self.assertEqual(count_tests.Count(ran=409, skipped=5, found=True), count)

    def test_cargo_and_node(self):
        count = count_tests.count_log(
            "test result: ok. 42 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 1.2s\n"
            "test result: FAILED. 3 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out\n"
            "# tests 12\n# suites 2\n# pass 10\n# fail 0\n# cancelled 0\n# skipped 1\n# todo 1\n")
        self.assertEqual(count_tests.Count(ran=46 + 10, skipped=3, found=True), count)

    def test_a_log_without_a_count(self):
        count = count_tests.count_log("error: could not build the tests\n** TEST FAILED **\n")
        self.assertFalse(count.found)


class Bundles(unittest.TestCase):
    def test_a_results_bundle(self):
        self.assertEqual(count_tests.Count(ran=4, skipped=2, found=True), count_tests.count_summary(
            {"passedTests": 3, "failedTests": 1, "skippedTests": 2, "expectedFailures": 0, "totalTestCount": 6}))
        self.assertEqual(count_tests.Count(ran=0, skipped=3, found=True), count_tests.count_summary(
            {"passedTests": 0, "failedTests": 0, "skippedTests": 3, "totalTestCount": 3}))
        self.assertFalse(count_tests.count_summary({"title": "?"}).found)


class Main(unittest.TestCase):
    def run_main(self, *argv: str, summary: dict | None = None) -> tuple[int, str, str]:
        with tempfile.TemporaryDirectory() as folder:
            step = Path(folder) / "summary.md"
            step.write_text("")
            out = io.StringIO()
            with mock.patch.dict(os.environ, {"GITHUB_STEP_SUMMARY": str(step)}), redirect_stdout(out), \
                    mock.patch.object(count_tests, "summarise", return_value=summary or {}):
                status = count_tests.main(list(argv))
            return status, out.getvalue(), step.read_text()

    def log(self, text: str) -> str:
        handle = tempfile.NamedTemporaryFile("w", suffix=".log", delete=False)
        handle.write(text)
        handle.close()
        self.addCleanup(os.unlink, handle.name)
        return handle.name

    def test_tests_that_ran_pass(self):
        status, out, summary = self.run_main("--name", "The launcher's tests", "--log",
                                             self.log("\t Executed 3 tests, with 0 failures (0 unexpected) in 1 (1) seconds\n"))
        self.assertEqual(status, 0)
        self.assertIn("The launcher's tests: 3 tests ran", out)
        self.assertIn("3 tests ran", summary)

    def test_no_test_that_ran_fails(self):
        status, out, summary = self.run_main("--name", "The iPad's UI tests", "--xcresult", "UITests.xcresult",
                                             summary={"passedTests": 0, "failedTests": 0, "skippedTests": 3})
        self.assertEqual(status, 1)
        self.assertIn("::error::The iPad's UI tests ran no test (3 skipped)", out)
        self.assertIn("ran no test", summary)

    def test_no_count_fails(self):
        status, out, _ = self.run_main("--name", "Storage", "--log", self.log("Build complete!\n"))
        self.assertEqual(status, 1)
        self.assertIn("no count of the tests", out)

    def test_no_bundle_fails(self):
        with mock.patch.object(count_tests, "summarise", side_effect=FileNotFoundError("xcrun")), \
                redirect_stdout(io.StringIO()) as out:
            status = count_tests.main(["--name", "Harness", "--xcresult", "missing.xcresult"])
        self.assertEqual(status, 1)
        self.assertIn("::error::Harness: no count", out.getvalue())


ROOT = Path(__file__).resolve().parents[2]
# Steps that run tests without counting them here, and why.
COUNTED_ELSEWHERE = {
    # One test, by name, whose pass the step greps for itself.
    ("builder.yml", "An installed copy updates itself to this disk image"),
}


# A line of a step's script that runs swift test, after its variables.
SWIFT_TEST = re.compile(r"^\s*(?:[A-Z_]+=\S+\s+)*swift test\b(.*)$", re.MULTILINE)
# Python tests, all of a folder's or the ones -p names, and the JavaScript ones of a package.
DISCOVER = re.compile(r"-m unittest discover -s (\S+)(?: -t \S+)?(?: -p '([^']+)')?")
NPM_TEST = re.compile(r"\bnpm test\b")
TEE = re.compile(r'2>&1 \\?\s*\|\s*tee "(\$RUNNER_TEMP/[\w-]+\.log)"')


class Workflows(unittest.TestCase):
    def test_every_step_of_swift_test_counts_its_tests(self):
        import yaml

        found = []
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            for job in (yaml.safe_load(path.read_text()).get("jobs") or {}).values():
                for step in job.get("steps") or []:
                    run = str(step.get("run", ""))
                    if not SWIFT_TEST.search(run) or (path.name, step.get("name")) in COUNTED_ELSEWHERE:
                        continue
                    found.append(step.get("name"))
                    with self.subTest(workflow=path.name, step=step.get("name")):
                        self.assertIn("set -o pipefail", run)
                        log = TEE.search(run)
                        self.assertIsNotNone(log, "swift test ... 2>&1 | tee \"$RUNNER_TEMP/<name>.log\"")
                        self.assertIn('.github/test-counts/count_tests.py --name "', run)
                        self.assertIn(f'--log "{log.group(1)}"', run)
        self.assertGreaterEqual(len(found), 3)

    def test_every_file_of_tests_is_run(self):
        # The tests of .github/verdicts ran nowhere, and nothing said so (decision 265).
        import yaml

        listed = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z"], capture_output=True, text=True, check=True).stdout
        files = {name for name in listed.split("\0") if re.search(r"(?:^|/)(?:test_[^/]+\.py|[^/]+\.test\.js)$", name)}
        ran = set()
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            for job in (yaml.safe_load(path.read_text()).get("jobs") or {}).values():
                folder_of_job = ((job.get("defaults") or {}).get("run") or {}).get("working-directory", ".")
                for step in job.get("steps") or []:
                    run, where = str(step.get("run", "")), step.get("working-directory", folder_of_job)
                    if NPM_TEST.search(run):
                        run += "\n" + json.loads((ROOT / where / "package.json").read_text())["scripts"]["test"]
                    ran |= {os.path.normpath(f"{where}/{word}") for word in run.split()}
                    for folder, pattern in DISCOVER.findall(run):
                        ran |= {name for name in files if os.path.dirname(name) == os.path.normpath(f"{where}/{folder}")
                                and fnmatch.fnmatch(os.path.basename(name), pattern or "test*.py")}
        self.assertGreater(len(files), 100)
        self.assertEqual(files - ran, set(), "run them in a workflow")

    def test_the_scripts_of_xcodebuilds_tests_count_theirs(self):
        for script, bundle in (("launcher/Harness/harness.sh", "CartoucheHarness.xcresult"),
                               ("launcher/Gallery/uitests.sh", "UITests.xcresult")):
            with self.subTest(script=script):
                text = (ROOT / script).read_text()
                self.assertIn(".github/test-counts/count_tests.py", text)
                self.assertIn(f'--xcresult "$OUT/{bundle}"', text)


if __name__ == "__main__":
    unittest.main()
