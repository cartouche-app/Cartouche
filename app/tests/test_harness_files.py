"""Checks that a change to any file the launcher's harness is built from runs
its tests: each file that launcher/Harness/project.yml and its bridging
header take from the launcher's other folders is in both lists of
.github/workflows/harness.yml, the one that starts a run on main and the one
the first job reads on a pull request, which also says what a run that
passed is remembered by.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import fnmatch
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HARNESS = ROOT / "launcher" / "Harness"
WORKFLOW = ROOT / ".github" / "workflows" / "harness.yml"


def covers(pattern: str, file: str) -> bool:
    """Whether PATTERN, a folder or a file's name with wildcards, takes FILE."""
    pattern = pattern.removesuffix("/**")
    return fnmatch.fnmatchcase(file, pattern) or file.startswith(pattern + "/")


class HarnessFilesTest(unittest.TestCase):
    def test_a_change_to_each_of_them_runs_the_harness(self):
        project = (HARNESS / "project.yml").read_text(encoding="utf-8")
        bridging = (HARNESS / "Sources" / "Harness-Bridging-Header.h").read_text(encoding="utf-8")
        files = ["launcher/" + file for file in re.findall(r"^ *- path: \.\./(\S+)$", project, re.MULTILINE)
                 + re.findall(r'^#import "\.\./\.\./([^"]+)"$', bridging, re.MULTILINE)]
        self.assertGreater(len(files), 10)
        workflow = WORKFLOW.read_text(encoding="utf-8")
        push = workflow.split("  push:\n", 1)[1].split("  pull_request:\n", 1)[0]
        lists = {
            "on main": re.findall(r'^      - "([^"]+)"$', push, re.MULTILINE),
            "on a pull request": [name.strip("'") for name in re.search(r"FILES=\(([^)]+)\)", workflow).group(1).split()],
        }
        for file in files:
            self.assertTrue((ROOT / file).exists(), file)
            for where, patterns in lists.items():
                with self.subTest(file, where=where):
                    self.assertTrue(any(covers(pattern, file) for pattern in patterns),
                                    f"add {file} to the files .github/workflows/harness.yml watches {where}")


if __name__ == "__main__":
    unittest.main()
