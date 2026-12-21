"""Tests of check_rulesets.py, on the repository and on rulesets made up."""

from __future__ import annotations

import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_rulesets  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

CI = """\
name: CI
on:
  pull_request:
jobs:
  test:
    name: Tests
    runs-on: ubuntu-latest
    steps:
      - run: true
"""

RELEASE = """\
name: Release
on:
  workflow_dispatch:
env:
  TAG: ${{ github.event_name == 'workflow_dispatch' && format('v{0}', inputs.version) || github.ref_name }}
jobs:
  publish:
    runs-on: ubuntu-latest
    steps:
      - run: gh release create "$TAG"
"""

APP = """\
name: App
on:
  workflow_dispatch:
jobs:
  publish:
    runs-on: ubuntu-latest
    steps:
      - run: |
          TAG="app-v$VERSION"
          gh release create "$TAG"
"""


def main_ruleset(*contexts: str) -> dict:
    return {"rules": [{"type": "required_status_checks", "parameters": {
        "required_status_checks": [{"context": context, "integration_id": 15368} for context in contexts]}}]}


def tag_ruleset(*include: str, rules=("deletion", "update"), enforcement="active") -> dict:
    return {"name": "Release tags", "target": "tag", "enforcement": enforcement,
            "conditions": {"ref_name": {"include": list(include), "exclude": []}},
            "rules": [{"type": rule} for rule in rules], "bypass_actors": []}


class RulesetsTests(unittest.TestCase):
    def repository(self, workflows: dict[str, str], main: dict, tags: dict) -> Path:
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        (root / ".github/workflows").mkdir(parents=True)
        (root / ".github/rulesets").mkdir(parents=True)
        for name, text in workflows.items():
            (root / ".github/workflows" / name).write_text(text)
        (root / ".github/rulesets/main.json").write_text(json.dumps(main))
        (root / ".github/rulesets/release-tags.json").write_text(json.dumps(tags))
        return root

    def check(self, root: Path) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = check_rulesets.main(["check_rulesets.py", str(root)])
        return code, out.getvalue(), err.getvalue()

    def test_the_repository_rulesets_pass(self):
        code, out, err = self.check(ROOT)
        self.assertEqual(code, 0, err)
        self.assertIn("v1.2.3", out)
        self.assertIn("builder-v1.2.3", out)
        self.assertIn("installer-v1.2.3", out)

    def test_finds_the_tag_of_a_script_and_of_an_expression(self):
        root = self.repository({"release.yml": RELEASE, "app.yml": APP}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*", "refs/tags/app-v*"))
        self.assertEqual(check_rulesets.published_tags(root / ".github/workflows"),
                         {"v1.2.3": "release.yml", "app-v1.2.3": "app.yml"})

    def test_passes_when_every_published_tag_is_kept(self):
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE, "app.yml": APP}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*", "refs/tags/app-v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 0, err)

    def test_fails_on_a_tag_a_workflow_publishes_that_no_rule_keeps(self):
        # As builder-v* and installer-v* were, before decision 190.
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE, "app.yml": APP}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("app.yml publishes releases under tags such as 'app-v1.2.3'", err)
        self.assertNotIn("'v1.2.3'", err)

    def test_fails_when_the_tags_can_be_moved(self):
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*", rules=("deletion",)))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("refuse both deleting and moving", err)

    def frozen(self, root: Path, *include: str, rules=("creation", "update", "non_fast_forward", "deletion"), bypass=()) -> None:
        (root / ".github/rulesets/frozen-branches.json").write_text(json.dumps({
            "name": "Frozen branches", "target": "branch", "enforcement": "active",
            "conditions": {"ref_name": {"include": list(include), "exclude": []}},
            "rules": [{"type": rule} for rule in rules], "bypass_actors": list(bypass)}))

    def test_fails_on_a_workflow_that_pushes_to_a_frozen_branch(self):
        # As the Live covers workflow did before decision 199.
        covers = CI + """      - run: git push -q -f "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY.git" "HEAD:refs/heads/live-covers"\n"""
        root = self.repository({"ci.yml": covers, "release.yml": RELEASE}, main_ruleset("Tests"), tag_ruleset("refs/tags/v*"))
        self.frozen(root, "refs/heads/gh-pages", "refs/heads/live-covers")
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("ci.yml pushes to live-covers, which frozen-branches.json freezes", err)

    def test_passes_when_the_workflows_push_to_other_branches(self):
        sheets = CI + """      - run: git push origin "HEAD:refs/heads/catalog-measurements"\n"""
        root = self.repository({"ci.yml": sheets, "release.yml": RELEASE}, main_ruleset("Tests"), tag_ruleset("refs/tags/v*"))
        self.frozen(root, "refs/heads/gh-pages", "refs/heads/live-covers")
        code, _, err = self.check(root)
        self.assertEqual(code, 0, err)

    def test_fails_when_someone_may_still_push_to_a_frozen_branch(self):
        for rules, bypass in ((("creation", "deletion"), ()),
                              (("creation", "update", "non_fast_forward", "deletion"),
                               ({"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"},))):
            root = self.repository({"ci.yml": CI, "release.yml": RELEASE}, main_ruleset("Tests"), tag_ruleset("refs/tags/v*"))
            self.frozen(root, "refs/heads/live-covers", rules=rules, bypass=bypass)
            code, _, err = self.check(root)
            self.assertEqual(code, 1)
            self.assertIn("let no one past", err)

    def test_fails_when_the_tag_rules_are_not_enforced(self):
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*", enforcement="evaluate"))
        self.assertEqual(self.check(root)[0], 1)

    def test_fails_on_a_required_check_no_pull_request_reports(self):
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE}, main_ruleset("Tests", "Build"),
                               tag_ruleset("refs/tags/v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("main.json requires 'Build'", err)

    def test_fails_on_a_required_check_that_some_pushes_do_not_report(self):
        # A pull request pushed to again runs only the workflows whose types
        # have synchronize: the check stays as it was, or waits for ever.
        labelled = CI.replace("  pull_request:\n", "  pull_request:\n    types: [opened, labeled]\n")
        root = self.repository({"ci.yml": labelled, "release.yml": RELEASE}, main_ruleset("Tests"),
                               tag_ruleset("refs/tags/v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("main.json requires 'Tests', which no workflow reports on every pull request", err)
        # Each push and a label, it passes.
        for types in ("[opened, synchronize, reopened, labeled]", "[reopened, synchronize, opened]"):
            text = CI.replace("  pull_request:\n", f"  pull_request:\n    types: {types}\n")
            root = self.repository({"ci.yml": text, "release.yml": RELEASE}, main_ruleset("Tests"),
                                   tag_ruleset("refs/tags/v*"))
            self.assertEqual(self.check(root)[0], 0, self.check(root)[2])

    def test_fails_on_a_required_job_a_failure_skips(self):
        # GitHub counts a skipped check as passed.
        skippable = CI + """\
  verdict:
    name: Verdict
    needs: test
    runs-on: ubuntu-latest
    steps:
      - run: true
"""
        root = self.repository({"ci.yml": skippable, "release.yml": RELEASE}, main_ruleset("Verdict"), tag_ruleset("refs/tags/v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("main.json requires 'Verdict' (ci.yml), which a failure of 'Tests' would skip", err)
        # Run always, or with the job it needs required too, it passes.
        for text, required in ((skippable.replace("    needs: test\n", "    needs: test\n    if: ${{ always() }}\n"),
                                ("Verdict",)),
                               (skippable, ("Verdict", "Tests"))):
            root = self.repository({"ci.yml": text, "release.yml": RELEASE}, main_ruleset(*required), tag_ruleset("refs/tags/v*"))
            self.assertEqual(self.check(root)[0], 0, self.check(root)[2])

    def test_fails_on_a_job_of_the_macs_no_required_check_judges(self):
        mac = """\
name: Harness
on:
  pull_request:
jobs:
  tested:
    name: Tested already?
    runs-on: ubuntu-latest
    steps:
      - run: true
  harness:
    name: Harness tests
    needs: tested
    runs-on: xcode-27
    steps:
      - run: true
  publish:
    name: Publish
    if: ${{ github.event_name != 'pull_request' }}
    runs-on: xcode-27
    steps:
      - run: true
  verdict:
    name: Harness verdict
    needs: [harness]
    if: ${{ always() }}
    runs-on: ubuntu-latest
    steps:
      - run: true
"""
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE, "harness.yml": mac}, main_ruleset("Tests"), tag_ruleset("refs/tags/v*"))
        code, _, err = self.check(root)
        self.assertEqual(code, 1)
        self.assertIn("harness.yml: 'Harness tests' runs on the CI's Macs for pull requests, and no check main requires judges it", err)
        self.assertNotIn("'Publish'", err)
        root = self.repository({"ci.yml": CI, "release.yml": RELEASE, "harness.yml": mac}, main_ruleset("Tests", "Harness verdict"),
                               tag_ruleset("refs/tags/v*"))
        self.assertEqual(self.check(root)[0], 0, self.check(root)[2])


if __name__ == "__main__":
    unittest.main()
