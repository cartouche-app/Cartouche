"""Tests of upstream.py and of the workflow that runs it, against upstream
repositories made here: no network.

Run from the repository root: python3 -m unittest discover -s .github/upstream -v
(the workflow's own test needs PyYAML).
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import upstream  # noqa: E402
from upstream import Project  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
ENV = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t", "GIT_COMMITTER_NAME": "t",
       "GIT_COMMITTER_EMAIL": "t@t", "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}


def run(*args: str, cwd: Path) -> str:
    return subprocess.run(args, cwd=cwd, env=ENV, check=True, capture_output=True, text=True).stdout


def commit(repo: Path, files: dict[str, str], message: str, date: str = "2026-11-27T10:00:00+00:00") -> str:
    for name, text in files.items():
        (repo / name).parent.mkdir(parents=True, exist_ok=True)
        (repo / name).write_text(text)
    run("git", "add", "-A", cwd=repo)
    subprocess.run(["git", "commit", "-q", "-m", message], cwd=repo, check=True,
                   env={**ENV, "GIT_AUTHOR_DATE": date, "GIT_COMMITTER_DATE": date})
    return run("git", "rev-parse", "HEAD", cwd=repo).strip()


def lines(count: int, changed: dict[int, str] | None = None) -> str:
    changed = changed or {}
    return "".join(changed.get(i, f"line {i}") + "\n" for i in range(1, count + 1))


def patch_of(repo: Path, base: str, head: str, subject: str) -> str:
    """A patch as git format-patch writes it, with its header and signature."""
    text = run("git", "format-patch", "--stdout", "--signature=2.47.0", f"{base}..{head}", cwd=repo)
    assert f"Subject: [PATCH] {subject}" in text
    return text


class Fixture(unittest.TestCase):
    """An upstream with a branch, and a pin on it."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.up = self.tmp / "up"
        self.up.mkdir()
        run("git", "init", "-q", "-b", "main", cwd=self.up)
        run("git", "config", "uploadpack.allowAnySHA1InWant", "true", cwd=self.up)
        run("git", "config", "uploadpack.allowFilter", "true", cwd=self.up)
        self.pin = commit(self.up, {"Sources/a.m": lines(40), "Sources/b.m": lines(10)}, "First")
        self.url = f"file://{self.up}"
        self.project = Project("Fake", "app/Fake", self.url, "main", True, None)
        self.work = self.tmp / "work"
        self.work.mkdir()


class HistoryTests(Fixture):
    def test_counts_the_commits_of_the_branch_since_the_pin(self):
        commit(self.up, {"Sources/b.m": lines(10, {2: "two"})}, "Fix #12 for @someone")
        tip = commit(self.up, {"Sources/c.m": "new\n"}, "Add c", date="2026-11-28T03:00:00+08:00")
        found = upstream.history(self.project, self.pin, self.work)
        self.assertEqual((found.branch, found.tip, found.on_branch, found.pin_found), ("main", tip, True, True))
        self.assertEqual([subject for _, subject in found.commits], ["Add c", "Fix #12 for @someone"])
        self.assertEqual(found.off_branch, 0)
        self.assertEqual(upstream.day(found.tip_date), "27 November 2026")

    def test_a_pin_the_rewritten_branch_no_longer_holds(self):
        commit(self.up, {"Sources/b.m": lines(10, {3: "three"})}, "Ours, before the rewrite")
        orphan = run("git", "rev-parse", "HEAD", cwd=self.up).strip()
        run("git", "reset", "-q", "--hard", self.pin, cwd=self.up)
        commit(self.up, {"Sources/b.m": lines(10, {3: "three"})}, "Ours, after the rewrite")
        found = upstream.history(self.project, orphan, self.work)
        self.assertTrue(found.pin_found)
        self.assertFalse(found.on_branch)
        self.assertEqual(found.off_branch, 1)

    def test_a_pin_the_upstream_no_longer_has(self):
        found = upstream.history(self.project, "1" * 40, self.work)
        self.assertFalse(found.pin_found)
        self.assertFalse(found.on_branch)

    def test_the_default_branch_when_the_submodule_names_none(self):
        project = Project("Fake", "app/Fake", self.url, None)
        self.assertEqual(upstream.branch_of(project), "main")
        self.assertEqual(upstream.tip_of(project), self.pin)


class ReplayTests(Fixture):
    def setUp(self):
        super().setUp()
        self.patches = self.tmp / "patches"
        self.patches.mkdir()
        # Ours: one change to a.m near its middle, one to b.m.
        run("git", "checkout", "-q", "-b", "ours", cwd=self.up)
        ours_a = commit(self.up, {"Sources/a.m": lines(40, {20: "ours 20"})}, "Ours in a")
        (self.patches / "0001-ours-in-a.patch").write_text(patch_of(self.up, self.pin, ours_a, "Ours in a"))
        ours_b = commit(self.up, {"Sources/b.m": lines(10, {5: "ours 5"})}, "Ours in b")
        (self.patches / "0002-ours-in-b.patch").write_text(patch_of(self.up, ours_a, ours_b, "Ours in b"))
        run("git", "checkout", "-q", "main", cwd=self.up)

    def replayed(self, files: dict[str, str]) -> dict[str, upstream.Replay]:
        tip = commit(self.up, files, "Upstream moves")
        tree = upstream.sources_at(self.project, tip, self.work / "tip")
        return {r.patch[:4]: r for r in upstream.replay(self.patches, tree)}

    def test_patches_that_still_apply(self):
        found = self.replayed({"Sources/other.m": "x\n"})
        self.assertEqual({k: r.result for k, r in found.items()}, {"0001": "clean", "0002": "clean"})

    def test_patches_named_from_another_folder_than_the_trees(self):
        tip = commit(self.up, {"Sources/other.m": "x\n"}, "Upstream moves")
        tree = upstream.sources_at(self.project, tip, self.work / "tip")
        here = os.getcwd()
        self.addCleanup(os.chdir, here)
        os.chdir(self.tmp)
        self.assertEqual([r.result for r in upstream.replay(Path("patches"), tree)], ["clean", "clean"])

    def test_a_patch_whose_lines_moved(self):
        found = self.replayed({"Sources/a.m": "header\n" * 5 + lines(40)})
        self.assertEqual(found["0001"].result, "offset")

    def test_a_patch_whose_context_changed(self):
        found = self.replayed({"Sources/a.m": lines(40, {17: "upstream 17"})})
        self.assertEqual(found["0001"].result, "fuzz")
        self.assertEqual(found["0002"].result, "clean")

    def test_a_patch_whose_lines_changed_upstream(self):
        found = self.replayed({"Sources/a.m": lines(40, {19: "x", 20: "upstream 20", 21: "y"})})
        self.assertEqual(found["0001"].result, "fails")
        self.assertEqual(found["0001"].rejected, ["Sources/a.m"])
        self.assertEqual(found["0002"].result, "clean")

    def test_a_patch_whose_file_moved(self):
        run("git", "mv", "Sources/b.m", "Moved.m", cwd=self.up)
        tip = commit(self.up, {}, "Move b.m")
        tree = upstream.sources_at(self.project, tip, self.work / "tip")
        found = {r.patch[:4]: r for r in upstream.replay(self.patches, tree)}
        self.assertEqual(found["0002"].result, "fails")
        self.assertEqual(found["0002"].missing, ["Sources/b.m"])
        self.assertFalse(list(tree.rglob("*.rej")) + list(tree.rglob("*.orig")))

    def test_the_nested_submodules_at_the_commits_the_project_pins(self):
        nested = self.tmp / "nested"
        nested.mkdir()
        run("git", "init", "-q", "-b", "main", cwd=nested)
        run("git", "config", "uploadpack.allowAnySHA1InWant", "true", cwd=nested)
        first = commit(nested, {"Sign.swift": "first\n"}, "first")
        commit(nested, {"Sign.swift": "second\n"}, "second")
        (self.up / ".gitmodules").write_text(f'[submodule "Sign"]\n\tpath = Dependencies/Sign\n\turl = file://{nested}\n')
        run("git", "add", ".gitmodules", cwd=self.up)
        run("git", "update-index", "--add", "--cacheinfo", f"160000,{first},Dependencies/Sign", cwd=self.up)
        run("git", "commit", "-q", "-m", "Add Sign", cwd=self.up)
        tip = run("git", "rev-parse", "HEAD", cwd=self.up).strip()
        project = Project("Fake", "app/Fake", self.url, "main", True, None, ("Dependencies/Sign",))
        tree = upstream.sources_at(project, tip, self.work / "tip")
        self.assertEqual((tree / "Dependencies/Sign/Sign.swift").read_text(), "first\n")


class TreeAndRewriteTests(Fixture):
    """Porting a patch: the pinned sources with the patches before it, then
    the patch written again from them."""

    def setUp(self):
        super().setUp()
        self.root = self.tmp / "root"
        (self.root / "app/patches/fake").mkdir(parents=True)
        run("git", "init", "-q", "-b", "main", cwd=self.root)
        run("git", "clone", "-q", self.url, "app/Fake", cwd=self.root)
        run("git", "update-index", "--add", "--cacheinfo", f"160000,{self.pin},app/Fake", cwd=self.root)
        self.project = Project("Fake", "app/Fake", self.url, "main", True, "app/patches/fake")
        run("git", "checkout", "-q", "-b", "ours", cwd=self.up)
        a = commit(self.up, {"Sources/a.m": lines(40, {20: "ours 20"})}, "Ours in a")
        self.first = self.root / "app/patches/fake/0001-ours-in-a.patch"
        self.first.write_text(patch_of(self.up, self.pin, a, "Ours in a"))
        b = commit(self.up, {"Sources/b.m": lines(10, {5: "ours 5"})}, "Ours in b")
        self.second = self.root / "app/patches/fake/0002-ours-in-b.patch"
        self.second.write_text(patch_of(self.up, a, b, "Ours in b"))

    def test_the_sources_with_the_patches_before_the_one_named(self):
        dest = self.tmp / "tree"
        applied = upstream.tree(self.project, dest, "0002", self.root)
        self.assertEqual(applied, ["0001-ours-in-a.patch"])
        self.assertIn("ours 20", (dest / "Sources/a.m").read_text())
        self.assertNotIn("ours 5", (dest / "Sources/b.m").read_text())
        self.assertFalse((dest / ".git").is_file())
        self.assertEqual(run("git", "status", "--porcelain", cwd=dest), "")

    def test_refuses_a_submodule_that_is_not_at_its_pin(self):
        commit(self.root / "app/Fake", {"x": "x\n"}, "elsewhere")
        with self.assertRaisesRegex(upstream.UpstreamError, "not at the pinned"):
            upstream.tree(self.project, self.tmp / "tree", None, self.root)

    def test_a_patch_written_again_keeps_its_header_and_signature(self):
        dest = self.tmp / "tree"
        upstream.tree(self.project, dest, "0002", self.root)
        (dest / "Sources/b.m").write_text(lines(10, {6: "ours 6, ported"}))
        (dest / "Sources/new.m").write_text("new\n")
        before = self.second.read_text()
        upstream.rewrite(self.second, dest)
        after = self.second.read_text()
        header = before[:before.index("\n---\n")]
        self.assertTrue(after.startswith(header + "\n---\n"))
        self.assertIn("Subject: [PATCH] Ours in b", after)
        self.assertIn("+ours 6, ported", after)
        self.assertIn("create mode 100644 Sources/new.m", after)
        self.assertNotIn("+ours 5", after)
        self.assertTrue(after.endswith("-- \n2.47.0\n\n"))
        # It applies as prepare.sh applies it, after the one before it.
        with open(self.tmp / "pin.tar", "wb") as archive:
            subprocess.run(["git", "-C", str(self.up), "archive", self.pin], stdout=archive, check=True)
        clean = self.tmp / "clean"
        clean.mkdir()
        subprocess.run(["tar", "-xf", str(self.tmp / "pin.tar"), "-C", str(clean)], check=True)
        for patch in (self.first, self.second):
            subprocess.run(["patch", "-s", "-N", "-t", "-p1", "-d", str(clean), "-i", str(patch)], check=True)
        self.assertEqual((clean / "Sources/b.m").read_text(), lines(10, {6: "ours 6, ported"}))

    def test_a_header_whose_explanation_runs_up_to_its_stat(self):
        text = ("From 1 Mon Sep 17 00:00:00 2001\nSubject: [PATCH] Body\n\nWhy.\n---\n x | 2 +-\n\n"
                "diff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n-- \n2.43.0\n\n")
        header, signature = upstream.split_patch(text)
        self.assertEqual(header, "From 1 Mon Sep 17 00:00:00 2001\nSubject: [PATCH] Body\n\nWhy.\n")
        self.assertEqual(signature, "-- \n2.43.0\n\n")

    def test_a_patch_without_a_commit_header(self):
        text = "From: Cartouche contributors\nSubject: [PATCH] Plain\n\n--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n"
        header, signature = upstream.split_patch(text)
        self.assertEqual(header, "From: Cartouche contributors\nSubject: [PATCH] Plain\n\n")
        self.assertEqual(signature, "")


class ReadmeTests(unittest.TestCase):
    TABLE = ("| Submodule | Repository | Commit |\n| --- | --- | --- |\n"
             "| `LiveContainer` | [LiveContainer/LiveContainer](https://x) | `9108ae62` (17 October 2026) |\n"
             "| `tools/dylibify` | [LiveContainer/dylibify](https://x) | `5daf713d` |\n")

    def test_the_row_of_a_moved_submodule_names_its_new_commit(self):
        project = Project("LiveContainer", "app/LiveContainer", "u", None)
        text = upstream.readme_row(self.TABLE, project, "f7965ef83fe2" + "0" * 28, "27 November 2026")
        self.assertIn("| `LiveContainer` | [LiveContainer/LiveContainer](https://x) | `f7965ef8` (27 November 2026) |",
                      text)
        self.assertIn("| `tools/dylibify` | [LiveContainer/dylibify](https://x) | `5daf713d` |", text)
        dylibify = Project("dylibify", "app/tools/dylibify", "u", None)
        self.assertIn("| `0123abcd` (1 June 2026) |",
                      upstream.readme_row(self.TABLE, dylibify, "0123abcd" + "0" * 32, "1 June 2026"))

    def test_app_readme_names_the_commits_the_repository_pins(self):
        readme = (ROOT / "app/README.md").read_text()
        for project in upstream.projects(ROOT):
            if not project.submodule:
                continue
            pin = upstream.pinned(project, ROOT)
            key = project.pin[len("app/"):]
            row = next((line for line in readme.splitlines() if line.startswith(f"| `{key}` |")), None)
            self.assertIsNotNone(row, f"app/README.md has no row for {key}")
            self.assertIn(f"| `{pin[:8]}`", row, f"app/README.md does not name {key}'s pin, {pin[:8]}")


class ProjectsTests(unittest.TestCase):
    def test_the_projects_cartouche_pins(self):
        found = {p.name: p for p in upstream.projects(ROOT)}
        self.assertEqual(list(found), ["LiveContainer", "SideStore", "dylibify", "SMBClient", "nxnative"])
        self.assertEqual(found["SideStore"].branch, "LiveContainerSupport")
        self.assertEqual(found["LiveContainer"].patches, "app/patches/livecontainer")
        self.assertIn("Dependencies/SideSign", found["SideStore"].nested)
        # Every submodule of the repository is followed.
        self.assertEqual({p.pin for p in found.values() if p.submodule}, set(upstream.gitmodules(ROOT)))

    def test_nxnative_is_fetched_from_where_the_catalog_fetches_it(self):
        self.assertIn(upstream.NXNATIVE_URL, (ROOT / "catalog/tools/fetch_nxnative.sh").read_text())
        self.assertEqual(upstream.pinned(upstream.find("nxnative", ROOT), ROOT),
                         json.loads((ROOT / "catalog/nxnative.json").read_text())["nxnative"])


class ReportTests(unittest.TestCase):
    def report(self, **entry) -> dict:
        base = {"name": "LiveContainer", "pin": "a" * 40, "url": "u", "branch": "main", "tip": "b" * 40,
                "tipDate": "2026-11-27T10:00:00+00:00", "pinFound": True, "onBranch": True, "behind": 2,
                "offBranch": 0, "commits": [["bbbbbbb", "Fix #1743 for @someone"], ["ccccccc", "a | b <i>"]]}
        return {"checked": "2026-12-01T04:23:00Z", "projects": [{**base, **entry}]}

    def test_says_which_patches_to_port(self):
        report = self.report(patches=[
            {"patch": "0001-a.patch", "result": "fails", "missing": [], "rejected": ["LiveContainer/LCSharedUtils.m"]},
            {"patch": "0002-b.patch", "result": "fuzz", "missing": [], "rejected": []},
            {"patch": "0003-c.patch", "result": "clean", "missing": [], "rejected": []}])
        text = upstream.markdown(report)
        self.assertIn("## Upstream, 1 December 2026", text)
        self.assertIn("| LiveContainer | `aaaaaaaa` | `bbbbbbbb`, main, 27 November 2026 | 2 commits | "
                      "1 of 3 patches no longer apply, 1 with fuzz |", text)
        self.assertIn("- `0001-a.patch`: parts refused in `LiveContainer/LCSharedUtils.m`", text)
        self.assertIn("- `0002-b.patch`", text)
        self.assertEqual(upstream.warnings(report), ["LiveContainer: 1 patches no longer apply to bbbbbbbb"])

    def test_an_upstreams_words_link_and_mention_nothing_here(self):
        text = upstream.markdown(self.report())
        self.assertIn("- `bbbbbbb` Fix `#1743` for `@someone`", text)
        self.assertIn("- `ccccccc` a \\| b &lt;i&gt;", text)

    def test_a_pin_its_branch_no_longer_holds(self):
        report = self.report(onBranch=False, offBranch=3, behind=0, commits=[])
        self.assertIn("**the branch no longer holds the pin** (3 of its commits are off it)", upstream.markdown(report))
        self.assertEqual(upstream.warnings(report),
                         ["LiveContainer: its branch no longer holds the pinned commit aaaaaaaa"])

    def test_nxnatives_games_without_its_commits(self):
        report = self.report(name="nxnative", commits=[], behind=1600,
                             games={"added": ["Game B", "Game A"], "removed": [], "changed": 4, "count": 160})
        text = upstream.markdown(report)
        self.assertIn("| 1600 commits | 160 games: 2 added, 0 removed, 4 told otherwise |", text)
        self.assertIn("Games added: Game B, Game A.", text)

    def test_the_games_a_new_list_adds_and_removes(self):
        old = {"games": [{"titleId": "1", "name": "One"}, {"titleId": "2", "name": "Two"}]}
        new = {"games": [{"titleId": "2", "name": "Two", "status": "iphone"}, {"titleId": "3", "name": "Three"}]}
        self.assertEqual(upstream.games_diff(old, new),
                         {"added": ["Three"], "removed": ["One"], "changed": 1, "count": 2})


class WorkflowTests(unittest.TestCase):
    def test_runs_each_month_and_only_reads(self):
        try:
            import yaml
        except ImportError:
            self.skipTest("PyYAML")
        workflow = yaml.safe_load((ROOT / ".github/workflows/upstream.yml").read_text())
        triggers = workflow[True]
        self.assertEqual(set(triggers), {"schedule", "workflow_dispatch"})
        minute, hour, day_of_month, month, weekday = triggers["schedule"][0]["cron"].split()
        self.assertEqual((day_of_month, month, weekday), ("1", "*", "*"))
        self.assertEqual(workflow["permissions"], {"contents": "read"})
        for job in workflow["jobs"].values():
            self.assertNotIn("permissions", job)
            self.assertNotIn("environment", job)
            script = "\n".join(step.get("run", "") for step in job["steps"])
            self.assertNotIn("secrets.", json.dumps(job))
            self.assertIn(".github/upstream/upstream.py status", script)


if __name__ == "__main__":
    unittest.main()
