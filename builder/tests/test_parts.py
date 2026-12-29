"""The engine's tests in parts at the same time (parts.py), as the CI's Mac runs
them: every file in one of them, and a failure in any of them told."""

from __future__ import annotations

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import parts

RIGHT = """import unittest
class Right(unittest.TestCase):
    def test_right(self):
        self.assertTrue(True)
"""


class Parts(unittest.TestCase):
    def test_every_file_is_in_one_part(self):
        names = parts.files()
        self.assertIn("test_parts", names)
        for count in (1, 2, 3, 7, len(names) + 5):
            shared = parts.shared(names, count)
            self.assertEqual(sorted(name for part in shared for name in part), names)
            self.assertLessEqual(len(shared), count)

    def test_the_parts_take_about_as_long(self):
        self.assertEqual(sorted(set(parts.SECONDS) - set(parts.files())), [], "measured, and no longer there")
        took = [sum(parts.SECONDS.get(name, parts.OTHER) for name in part) for part in parts.shared(parts.files(), 3)]
        self.assertLess(max(took) - min(took), 20)

    def ran(self, limit: float = 60, **files: str) -> subprocess.CompletedProcess:
        with tempfile.TemporaryDirectory() as folder:
            for name, words in files.items():
                (Path(folder) / f"{name}.py").write_text(words)
            return subprocess.run(
                [sys.executable, "-c", "import sys; from pathlib import Path; sys.path[:0] = [sys.argv[1]]; import parts; "
                                       "sys.exit(0 if parts.run(Path(sys.argv[2]), 2, float(sys.argv[3])) else 1)",
                 str(parts.HERE), folder, str(limit)], capture_output=True, text=True, check=False)

    def test_all_pass(self):
        ended = self.ran(test_a=RIGHT, test_b=RIGHT, test_c=RIGHT)
        self.assertEqual(ended.returncode, 0, ended.stdout + ended.stderr)
        self.assertEqual(ended.stdout.count("test_right "), 3)
        self.assertIn("2 parts in ", ended.stdout)

    def test_one_failure_fails_them_all_and_is_told(self):
        ended = self.ran(test_a=RIGHT, test_b=RIGHT.replace("True(True)", "True(False)"))
        self.assertEqual(ended.returncode, 1)
        # As the week's report of the CI's failures reads it (.github/ci-failures).
        self.assertRegex(ended.stdout, r"(?m)^FAIL: test_right \(test_b\.Right\.test_right\)$")
        self.assertIn("failed: part 2", ended.stdout)

    def test_a_file_that_does_not_load_fails(self):
        self.assertEqual(self.ran(test_a=RIGHT, test_b="import nothing_of_the_sort\n").returncode, 1)

    def test_a_part_that_ran_nothing_fails(self):
        nothing = RIGHT.replace("    def test", "    @unittest.skip('not here')\n    def test")
        self.assertEqual(self.ran(test_a=RIGHT, test_b=nothing).returncode, 1)
        self.assertEqual(self.ran().returncode, 1)

    def test_one_that_waits_for_good_is_stopped_and_named(self):
        waits = RIGHT.replace("self.assertTrue(True)", "__import__('time').sleep(60)")
        ended = self.ran(limit=3, test_a=RIGHT, test_b=waits)
        self.assertEqual(ended.returncode, 1)
        self.assertIn("test_right (test_b.Right.test_right)", ended.stdout)
        self.assertIn("Part 2 was still running after 3 s", ended.stdout)


if __name__ == "__main__":
    unittest.main()
