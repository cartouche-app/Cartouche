"""Tests of summary.py, on reports made up as llvm-cov and coverage.py write
them, and on the workflows that measure the coverage.

Run from the repository root: python3 -m unittest discover -s .github/coverage -v
"""

from __future__ import annotations

import io
import json
import re
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import summary  # noqa: E402

ROOT = summary.REPOSITORY


def llvm_cov(**files: tuple[int, int]) -> dict:
    return {"type": "llvm.coverage.json.export", "version": "2.0.1", "data": [{
        "files": [{"filename": str(ROOT / path), "summary": {"lines": {"covered": c, "count": n, "percent": 0}}}
                  for path, (c, n) in files.items()],
        "totals": {}}]}


def coverage_py(**files: tuple[int, int]) -> dict:
    return {"meta": {"format": 3}, "files": {path: {"summary": {"covered_lines": c, "num_statements": n}}
                                             for path, (c, n) in files.items()}, "totals": {}}


class Summary(unittest.TestCase):
    def run_summary(self, flag: str, report: dict, *more: str) -> tuple[int, str, str]:
        with tempfile.TemporaryDirectory() as folder:
            given = Path(folder) / "report.json"
            given.write_text(json.dumps(report))
            written = Path(folder) / "summary.md"
            out = io.StringIO()
            with redirect_stdout(out):
                status = summary.main(["--name", "The tests", flag, str(given), "--summary", str(written), *more])
            return status, out.getvalue(), written.read_text() if written.exists() else ""

    def test_says_the_share_of_the_lines_run_by_folder(self):
        status, _, text = self.run_summary("--llvm-cov", llvm_cov(**{
            "launcher/Sources/CartoucheZip.swift": (30, 40),
            "launcher/Sources/CartoucheNaming.swift": (10, 60),
            "builder/mac/Sources/BuilderKit/Engine.swift": (5, 10)}))
        self.assertEqual(status, 0)
        self.assertIn("### The tests: 40.9 % of the lines run", text)
        self.assertIn("45 of 110 lines, in 3 files", text)
        self.assertIn("| `launcher/Sources` | 40 | 100 | 40.0 % |", text)
        # The folders with the most lines first.
        self.assertLess(text.index("`launcher/Sources`"), text.index("`builder/mac/Sources/BuilderKit`"))
        # Then the files with the most lines no test runs.
        self.assertLess(text.index("- `launcher/Sources/CartoucheNaming.swift`: 50 of 60"),
                        text.index("- `launcher/Sources/CartoucheZip.swift`: 10 of 40"))

    def test_leaves_out_the_tests_the_checkouts_and_what_is_not_under_the_roots(self):
        report = llvm_cov(**{
            "launcher/Sources/CartoucheZip.swift": (30, 40),
            "launcher/Tests/CartoucheZipTests.swift": (100, 100),
            "launcher/.build/checkouts/swift-nio/Sources/NIO/Channel.swift": (1, 1000),
            "builder/mac/Sources/BuilderKit/Engine.swift": (5, 10)})
        report["data"][0]["files"].append({"filename": "/usr/lib/swift/Foundation.swift",
                                           "summary": {"lines": {"covered": 1, "count": 2}}})
        _, _, text = self.run_summary("--llvm-cov", report, "--root", "launcher/Sources")
        self.assertIn("30 of 40 lines, in 1 files", text)
        self.assertNotIn("Tests", text.split("\n", 1)[1])

    def test_reads_coverage_py_relative_to_where_it_ran(self):
        report = coverage_py(**{"builder/cartouche_builder/engine.py": (8, 10),
                                "builder/tests/test_engine.py": (50, 50),
                                ".github/coverage/test_summary.py": (9, 9)})
        status, _, text = self.run_summary("--coverage-py", report)
        self.assertEqual(status, 0)
        self.assertIn("| `builder/cartouche_builder` | 8 | 10 | 80.0 % |", text)
        self.assertIn("8 of 10 lines, in 1 files", text)

    def test_a_report_it_cannot_read_warns_and_never_fails(self):
        status, out, text = self.run_summary("--llvm-cov", {"data": [{"files": [{"filename": "x"}]}]})
        self.assertEqual(status, 0)
        self.assertIn("::warning::The tests: no coverage to read", out)
        self.assertEqual(text, "")
        status, out, _ = self.run_summary("--coverage-py", coverage_py(**{"/elsewhere/code.py": (1, 2)}))
        self.assertEqual(status, 0)
        self.assertIn("has none of the code's files", out)
        out = io.StringIO()
        with redirect_stdout(out):
            self.assertEqual(summary.main(["--name", "The tests", "--llvm-cov", "/no/such/report.json"]), 0)
        self.assertIn("::warning::", out.getvalue())


class Workflows(unittest.TestCase):
    """Each swift test the CI runs for the project's own code measures what it runs."""

    MEASURED = {
        "app.yml": ("launcher", "launcher/Sources"),
        "builder.yml": ("builder/mac", "builder/mac/Sources"),
        "storage.yml": ("launcher/StorageTests", "launcher/Sources"),
    }

    def test_the_swift_tests_measure_their_coverage(self):
        for name, (package, root) in self.MEASURED.items():
            with self.subTest(workflow=name):
                text = (ROOT / ".github/workflows" / name).read_text()
                self.assertTrue(re.search(rf"swift test --package-path {re.escape(package)} --enable-code-coverage\b", text))
                self.assertTrue(f'--llvm-cov "$(swift test --package-path {package} --show-codecov-path)"' in text)
                self.assertTrue(f"--root {root}" in text)

    def test_the_python_tests_measure_theirs(self):
        text = (ROOT / ".github/workflows/ci.yml").read_text()
        self.assertTrue("-m coverage run" in text)
        self.assertTrue(".github/coverage/summary.py --name" in text)
        self.assertTrue("--require-hashes -r .github/coverage/requirements.txt" in text)


if __name__ == "__main__":
    unittest.main()
