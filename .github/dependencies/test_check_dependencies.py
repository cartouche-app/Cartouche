"""Tests of check_dependencies.py, on the repository and on trees made up."""

from __future__ import annotations

import io
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_dependencies  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

DEPENDABOT = """\
version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
    schedule: {interval: monthly}
  - package-ecosystem: cargo
    directory: /app/backend
    schedule: {interval: monthly}
  - package-ecosystem: npm
    directories: ["/app", "/docs/"]
    schedule: {interval: monthly}
"""

WORKFLOW = """\
name: Build
on: pull_request
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      # npm ci, in a comment, is not an install.
      - run: npm ci --ignore-scripts --no-audit
      - run: npm run build
"""


class DependenciesTests(unittest.TestCase):
    def tree(self, files: dict[str, str]) -> Path:
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for name, text in files.items():
            (root / name).parent.mkdir(parents=True, exist_ok=True)
            (root / name).write_text(text)
        return root

    def check(self, root: Path) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = check_dependencies.main(["check_dependencies.py", str(root)])
        return code, out.getvalue(), err.getvalue()

    def test_the_repository_passes(self):
        code, out, err = self.check(ROOT)
        self.assertEqual(code, 0, err)
        self.assertIn("lock files", out)

    def test_every_kind_of_lock_file_is_found_with_its_ecosystem(self):
        root = self.tree({"app/backend/Cargo.lock": "", "app/package-lock.json": "{}", "docs/package-lock.json": "{}",
                          "mac/Package.resolved": "{}", "mac/dmg/requirements.txt": "", "tests/requirements-ftp.txt": "",
                          # Not the repository's: what an install or a build left in the tree.
                          "app/node_modules/left/package-lock.json": "{}", "mac/.build/checkouts/nio/Package.resolved": "{}",
                          "app/backend/target/Cargo.lock": ""})
        self.assertEqual(check_dependencies.lock_files(root), [
            ("/app", "npm"), ("/app/backend", "cargo"), ("/docs", "npm"), ("/mac", "swift"),
            ("/mac/dmg", "pip"), ("/tests", "pip")])

    def test_passes_when_every_lock_file_is_watched(self):
        root = self.tree({".github/dependabot.yml": DEPENDABOT, ".github/workflows/build.yml": WORKFLOW,
                          "app/backend/Cargo.lock": "", "app/package-lock.json": "{}", "docs/package-lock.json": "{}"})
        code, _, err = self.check(root)
        self.assertEqual(code, 0, err)

    def test_fails_on_a_lock_file_dependabot_does_not_watch(self):
        # As the Installer's, the documentation's and Cartouche for Mac's were, before decision 190.
        root = self.tree({".github/dependabot.yml": DEPENDABOT, ".github/workflows/build.yml": WORKFLOW,
                          "app/package-lock.json": "{}", "mac/Package.resolved": "{}"})
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("/mac has a lock file for swift", err)
        self.assertNotIn("/app has", err)

    def test_fails_on_a_lock_file_watched_for_another_ecosystem(self):
        root = self.tree({".github/dependabot.yml": DEPENDABOT, ".github/workflows/build.yml": WORKFLOW,
                          "app/backend/package-lock.json": "{}"})
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("/app/backend has a lock file for npm", err)

    def test_fails_on_an_npm_install_that_runs_install_scripts(self):
        # As the Installer's build did, before decision 190.
        workflow = WORKFLOW + "      - run: npm ci --no-audit --no-fund\n      - run: npm install left-pad\n"
        root = self.tree({".github/dependabot.yml": DEPENDABOT, ".github/workflows/build.yml": workflow})
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("build.yml:10 installs npm packages with their install scripts", err)
        self.assertIn("build.yml:11 installs npm packages with their install scripts", err)
        # Neither the comment nor the install without scripts.
        self.assertNotIn("build.yml:7", err)
        self.assertNotIn("build.yml:8", err)


if __name__ == "__main__":
    unittest.main()
