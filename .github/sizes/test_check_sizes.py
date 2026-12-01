"""Tests of check_sizes.py: a file over 1,400 lines gets no longer (decision 198)."""

from __future__ import annotations

import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_sizes  # noqa: E402
from check_sizes import LIMIT, judge  # noqa: E402


class JudgeTests(unittest.TestCase):
    def test_a_long_file_at_its_ceiling_and_the_short_ones_pass(self):
        self.assertEqual(judge({"a.swift": 2000, "b.py": 300, "c.md": LIMIT}, {"a.swift": 2000}), [])

    def test_a_long_file_that_grows_is_refused(self):
        [problem] = judge({"a.swift": 2001}, {"a.swift": 2000})
        self.assertIn("a.swift grows from 2,000 lines to 2,001", problem)
        self.assertIn("files of their own", problem)

    def test_a_new_file_over_the_limit_is_refused(self):
        [problem] = judge({"new.py": LIMIT + 1}, {})
        self.assertIn("new.py has 1,401 lines, past 1,400", problem)

    def test_a_file_that_got_shorter_lowers_its_ceiling(self):
        [problem] = judge({"a.swift": 1900}, {"a.swift": 2000})
        self.assertIn("lower its line in .github/sizes/ceilings.json to 1900", problem)

    def test_a_file_back_under_the_limit_or_gone_leaves_the_list(self):
        problems = judge({"a.swift": LIMIT}, {"a.swift": 2000, "gone.swift": 1500})
        self.assertEqual(len(problems), 2)
        self.assertIn("a.swift is down to 1,400 lines: take its line out", problems[0])
        self.assertIn("gone.swift is no longer there", problems[1])


class FileTests(unittest.TestCase):
    def test_counts_what_the_project_writes_and_leaves_the_rest(self):
        for path in ("launcher/Sources/A.swift", "site/index.html", "docs/x.md", ".github/workflows/ci.yml", "b/c.py", "d.rs", "e.sh"):
            self.assertTrue(check_sizes.written(path), path)
        for path in ("catalog/covers.json", "Cargo.lock", "launcher/Sources/Cartouche.xcstrings", "app/patches/x.patch", "i.png", ".gitignore", "Makefile"):
            self.assertFalse(check_sizes.written(path), path)

    def test_counts_lines_as_an_editor_numbers_them(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "a.py"
            for data, lines in ((b"", 0), (b"one\n", 1), (b"one\ntwo", 2), (b"one\n\n", 2), (" \n".encode(), 1)):
                path.write_bytes(data)
                self.assertEqual(check_sizes.length(path), lines, data)

    def test_counts_the_files_git_tracks_and_not_their_links(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "long.swift").write_text("x\n" * (LIMIT + 5), encoding="utf-8")
            (root / "short.py").write_text("x\n", encoding="utf-8")
            (root / "untracked.swift").write_text("x\n" * (LIMIT + 5), encoding="utf-8")
            os.symlink("long.swift", root / "link.swift")
            subprocess.run(["git", "-C", str(root), "add", "long.swift", "short.py", "link.swift"], check=True)
            self.assertEqual(check_sizes.lengths(root), {"long.swift": LIMIT + 5, "short.py": 1})


class CeilingsTests(unittest.TestCase):
    def test_each_ceiling_is_a_files_lines_over_the_limit(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "ceilings.json"
            for ceilings in ({"a.swift": LIMIT}, {"a.swift": "2000"}, {"a.swift": True}, ["a.swift"]):
                path.write_text(json.dumps(ceilings), encoding="utf-8")
                with self.assertRaises(SystemExit):
                    check_sizes.read_ceilings(path)
            path.write_text(json.dumps({"a.swift": 2000}), encoding="utf-8")
            self.assertEqual(check_sizes.read_ceilings(path), {"a.swift": 2000})

    def test_the_check_says_what_to_do_and_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "long.swift").write_text("x\n" * (LIMIT + 5), encoding="utf-8")
            subprocess.run(["git", "-C", str(root), "add", "long.swift"], check=True)
            err = io.StringIO()
            with redirect_stderr(err), redirect_stdout(io.StringIO()):
                code = check_sizes.main(["check_sizes.py", str(root)])
            self.assertEqual(code, 1)
            self.assertIn("long.swift has 1,405 lines, past 1,400", err.getvalue())
            self.assertIn("Decision 198", err.getvalue())


if __name__ == "__main__":
    unittest.main()
