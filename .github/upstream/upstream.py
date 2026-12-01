#!/usr/bin/env python3
"""Cartouche's upstream projects against the commits it pins (decision 194).

Cartouche pins four projects as submodules (app/README.md#pinned-sources)
and nxnative's game profiles by a commit (catalog/nxnative.commit). Each
month they move to their upstream's newest commit, in a pull request of
their own, once our patches are replayed on it and the Full test pass has
passed on its branch (.github/upstream/README.md). This script does the
mechanical part:

- status: for each project, the pinned commit, the tip of the branch
  Cartouche follows, how many commits apart, whether the branch still holds
  the pinned commit (a branch rewritten upstream leaves it orphaned, as
  SideStore's was on 7 November 2026), which of our patches still apply to
  the tip as app/scripts/prepare.sh applies them, and the games nxnative's
  tip adds or removes. It only reads: the Upstream workflow runs it on the
  first of each month (.github/workflows/upstream.yml).
- move: moves a pin to the tip, or to a given commit: the submodule and the
  table of app/README.md, or catalog/nxnative.commit and
  catalog/nxnative.json.
- tree: a copy of a project's pinned sources, as a git repository with each
  patch before a given one applied and committed, to port that patch in.
- rewrite: writes a patch again from such a copy, keeping its header (its
  author, date and explanation) and its signature.

It needs git and GNU patch, and the network for status and move.

usage:
  upstream.py status [--work DIR] [--summary FILE] [--markdown FILE] [--json FILE] [--only NAME ...]
  upstream.py move NAME [--to COMMIT] [--work DIR]
  upstream.py tree NAME DIR [--before PATCH]
  upstream.py rewrite PATCH DIR
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# nxnative's repository, as catalog/tools/fetch_nxnative.sh fetches it.
NXNATIVE_URL = "https://github.com/seedds/nxnative.git"
NXNATIVE_PIN = "catalog/nxnative.commit"

MONTHS = ("January", "February", "March", "April", "May", "June", "July",
          "August", "September", "October", "November", "December")


@dataclass(frozen=True)
class Project:
    name: str
    # The submodule's path, or the file that holds the pinned commit.
    pin: str
    url: str
    # The branch Cartouche follows; None for the upstream's default branch.
    branch: str | None
    submodule: bool = True
    # Our patches to it, which prepare.sh applies in name order.
    patches: str | None = None
    # Its own submodules that the patches reach into or the build needs.
    nested: tuple[str, ...] = ()


def git(*args: str, cwd: Path | None = None, check: bool = True) -> str:
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    if check and result.returncode != 0:
        raise UpstreamError(f"git {' '.join(args)}: {result.stderr.strip() or result.stdout.strip()}")
    return result.stdout


class UpstreamError(Exception):
    pass


def gitmodules(root: Path, file: str = ".gitmodules") -> dict[str, dict[str, str]]:
    """The submodules a .gitmodules declares, by path."""
    out = git("config", "-f", str(root / file), "--get-regexp", r"^submodule\.", check=False)
    by_name: dict[str, dict[str, str]] = {}
    for line in out.splitlines():
        key, _, value = line.partition(" ")
        name, _, setting = key[len("submodule."):].rpartition(".")
        by_name.setdefault(name, {})[setting] = value
    return {module["path"]: module for module in by_name.values() if "path" in module}


def projects(root: Path = ROOT) -> list[Project]:
    modules = gitmodules(root)

    def submodule(name: str, path: str, patches: str | None = None, nested: tuple[str, ...] = ()) -> Project:
        module = modules[path]
        return Project(name, path, module["url"], module.get("branch"), True, patches, nested)

    return [
        submodule("LiveContainer", "app/LiveContainer", "app/patches/livecontainer"),
        # prepare.sh's patches reach into SideSign; the build needs minimuxer.
        submodule("SideStore", "app/SideStore", "app/patches/sidestore",
                  ("Dependencies/SideSign", "Dependencies/minimuxer")),
        submodule("dylibify", "app/tools/dylibify"),
        submodule("SMBClient", "app/SMBClient"),
        Project("nxnative", NXNATIVE_PIN, NXNATIVE_URL, "main", submodule=False),
    ]


def find(name: str, root: Path = ROOT) -> Project:
    for project in projects(root):
        if project.name.lower() == name.lower():
            return project
    raise UpstreamError(f"no project named {name}: {', '.join(p.name for p in projects(root))}")


def pinned(project: Project, root: Path = ROOT) -> str:
    """The commit the repository pins, as staged: a moved pin counts."""
    if not project.submodule:
        return (root / project.pin).read_text().strip()
    out = git("ls-files", "-s", "--", project.pin, cwd=root).split()
    if len(out) < 2 or out[0] != "160000":
        raise UpstreamError(f"{project.pin} is not a submodule")
    return out[1]


def default_branch(url: str) -> str:
    out = git("ls-remote", "--symref", url, "HEAD")
    match = re.search(r"^ref: refs/heads/(\S+)\tHEAD$", out, re.M)
    if not match:
        raise UpstreamError(f"{url} names no default branch")
    return match.group(1)


def branch_of(project: Project) -> str:
    return project.branch or default_branch(project.url)


def tip_of(project: Project) -> str:
    branch = branch_of(project)
    out = git("ls-remote", project.url, f"refs/heads/{branch}").split()
    if not out:
        raise UpstreamError(f"{project.url} has no branch {branch}")
    return out[0]


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def day(iso: str) -> str:
    """2026-11-27T10:12:00+08:00 → 27 November 2026, in UTC."""
    when = datetime.fromisoformat(iso).astimezone(timezone.utc)
    return f"{when.day} {MONTHS[when.month - 1]} {when.year}"


# What the branch holds of the pin.

@dataclass
class History:
    branch: str
    tip: str
    tip_date: str
    # Whether the upstream still has the pinned commit, and the branch holds it.
    pin_found: bool
    on_branch: bool
    # Commits of the branch since the pin, newest first, as (short hash, subject).
    commits: list[tuple[str, str]]
    # Commits of the pin that the branch does not hold (a rewritten branch).
    off_branch: int


def history(project: Project, pin: str, work: Path) -> History:
    """Fetches the branch's history without its files, and the pin's."""
    branch = branch_of(project)
    repo = work / f"{slug(project.name)}.git"
    if repo.exists():
        shutil.rmtree(repo)
    git("init", "-q", "--bare", str(repo))
    git("fetch", "-q", "--no-tags", "--filter=tree:0", project.url,
        f"+refs/heads/{branch}:refs/heads/upstream", cwd=repo)
    tip = git("rev-parse", "refs/heads/upstream", cwd=repo).strip()
    tip_date = git("log", "-1", "--format=%cI", tip, cwd=repo).strip()
    found = subprocess.run(["git", "cat-file", "-e", f"{pin}^{{commit}}"], cwd=repo).returncode == 0
    if not found:
        # Not on the branch: the upstream may still serve it by its hash.
        found = subprocess.run(["git", "fetch", "-q", "--no-tags", "--filter=tree:0", project.url, pin],
                               cwd=repo, capture_output=True).returncode == 0
    if not found:
        return History(branch, tip, tip_date, False, False, [], 0)
    on_branch = subprocess.run(["git", "merge-base", "--is-ancestor", pin, tip], cwd=repo).returncode == 0
    log = git("log", "--format=%h%x00%s", f"{pin}..{tip}", cwd=repo)
    commits = [tuple(line.split("\0", 1)) for line in log.splitlines() if line]
    off_branch = int(git("rev-list", "--count", f"{tip}..{pin}", cwd=repo).strip())
    return History(branch, tip, tip_date, True, on_branch, commits, off_branch)


# Our patches, replayed as prepare.sh applies them.

@dataclass
class Replay:
    patch: str
    # clean, offset, fuzz (applies, but its context moved: write it again)
    # or fails.
    result: str
    # Files the patch changes that the sources no longer have.
    missing: list[str] = field(default_factory=list)
    # Files where a part of the patch no longer applies.
    rejected: list[str] = field(default_factory=list)


def apply(patch: Path, tree: Path) -> Replay:
    """Applies one patch with GNU patch, as prepare.sh does, and says how."""
    # patch opens the file once in the tree (-d): a path from here would not be found there.
    run = subprocess.run(
        ["patch", "-p1", "-N", "-t", "--no-backup-if-mismatch", "-r", "-", "-d", str(tree), "-i", str(patch.resolve())],
        capture_output=True, text=True)
    out = run.stdout + run.stderr
    missing: list[str] = []
    rejected: list[str] = []
    current = None
    target = None
    for line in out.splitlines():
        if line.startswith("patching file "):
            current = line[len("patching file "):].strip().strip("'")
        elif line.startswith("|+++ b/") or line.startswith("|--- a/"):
            target = line.split("/", 1)[1].split("\t")[0].strip()
        elif "No file to patch" in line and target:
            if target not in missing:
                missing.append(target)
        elif re.search(r"Hunk #\d+ FAILED", line) and current and current not in rejected:
            rejected.append(current)
        elif "Reversed (or previously applied) patch detected" in line and current and current not in rejected:
            rejected.append(current)
    if run.returncode != 0 or missing or rejected:
        result = "fails"
    elif "with fuzz" in out:
        result = "fuzz"
    elif "offset" in out:
        result = "offset"
    else:
        result = "clean"
    return Replay(patch.name, result, missing, rejected)


def replay(patches: Path, tree: Path) -> list[Replay]:
    """Every patch in name order, the next ones after one that fails too."""
    return [apply(patch, tree) for patch in sorted(patches.glob("*.patch"))]


def checkout(url: str, commit: str, dest: Path) -> None:
    """The files of one commit, without its history."""
    git("init", "-q", str(dest))
    git("fetch", "-q", "--depth", "1", "--no-tags", url, commit, cwd=dest)
    git("checkout", "-q", "FETCH_HEAD", cwd=dest)


def sources_at(project: Project, commit: str, dest: Path) -> Path:
    """The project at a commit, with its nested submodules at the commits it pins."""
    if dest.exists():
        shutil.rmtree(dest)
    checkout(project.url, commit, dest)
    if project.nested:
        modules = gitmodules(dest)
        for path in project.nested:
            out = git("ls-tree", "HEAD", "--", path, cwd=dest).split()
            if len(out) < 3 or path not in modules:
                raise UpstreamError(f"{project.name} at {commit[:8]} has no submodule {path}")
            target = dest / path
            if target.exists():
                shutil.rmtree(target)
            checkout(modules[path]["url"], out[2], target)
    return dest


# nxnative's games at the tip.

def games_at(commit: str, work: Path, root: Path = ROOT, out: Path | None = None) -> dict:
    """catalog/nxnative.json as nxnative_games.py writes it at a commit, in
    out, or in the work folder."""
    profiles = work / "nxnative"
    if profiles.exists():
        shutil.rmtree(profiles)
    run = subprocess.run([str(root / "catalog/tools/fetch_nxnative.sh"), str(profiles), commit],
                         capture_output=True, text=True)
    if run.returncode != 0:
        raise UpstreamError(f"fetch_nxnative.sh: {last_lines(run.stderr or run.stdout)}")
    out = out or work / "nxnative.json"
    run = subprocess.run([sys.executable, str(root / "catalog/tools/nxnative_games.py"), str(profiles), "--out", str(out)],
                         capture_output=True, text=True)
    if run.returncode != 0:
        raise UpstreamError(f"nxnative_games.py: {last_lines(run.stderr or run.stdout)}")
    return json.loads(out.read_text())


def last_lines(text: str, count: int = 3) -> str:
    return " / ".join(line.strip() for line in text.strip().splitlines()[-count:])


def games_diff(old: dict, new: dict) -> dict:
    """The games a new catalog/nxnative.json adds, removes, or tells otherwise."""
    before = {game["titleId"]: game for game in old.get("games", [])}
    after = {game["titleId"]: game for game in new.get("games", [])}
    return {
        "added": sorted((after[t]["name"] for t in after.keys() - before.keys()), key=str.lower),
        "removed": sorted((before[t]["name"] for t in before.keys() - after.keys()), key=str.lower),
        "changed": sum(1 for t in after.keys() & before.keys() if after[t] != before[t]),
        "count": len(after),
    }


# status

def status(work: Path, only: list[str] | None = None, root: Path = ROOT) -> dict:
    work.mkdir(parents=True, exist_ok=True)
    report = {"checked": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), "projects": []}
    for project in projects(root):
        if only and project.name.lower() not in {name.lower() for name in only}:
            continue
        pin = pinned(project, root)
        entry: dict = {"name": project.name, "pin": pin, "url": project.url}
        try:
            found = history(project, pin, work)
        except UpstreamError as error:
            entry["error"] = str(error)
            report["projects"].append(entry)
            continue
        entry.update({
            "branch": found.branch, "tip": found.tip, "tipDate": found.tip_date,
            "pinFound": found.pin_found, "onBranch": found.on_branch,
            "behind": len(found.commits), "offBranch": found.off_branch,
            # nxnative's subjects stay out of the report: they name the apps
            # that run its games, which this repository never names (AGENTS.md).
            "commits": [] if not project.submodule else [list(c) for c in found.commits],
        })
        if found.tip != pin:
            try:
                if project.patches:
                    tree = sources_at(project, found.tip, work / f"{slug(project.name)}-tip")
                    entry["patches"] = [vars(r) for r in replay(root / project.patches, tree)]
                if not project.submodule:
                    current = json.loads((root / "catalog/nxnative.json").read_text())
                    entry["games"] = games_diff(current, games_at(found.tip, work, root))
            except UpstreamError as error:
                entry["error"] = str(error)
        report["projects"].append(entry)
    return report


def plain(text: str) -> str:
    """An upstream's words, kept from linking or mentioning anything here."""
    text = text.replace("|", "\\|").replace("<", "&lt;").replace(">", "&gt;")
    text = re.sub(r"(?<![\w`])([\w.-]+/[\w.-]+)?#(\d+)", lambda m: f"`{m.group(0)}`", text)
    return re.sub(r"(?<![\w`])@([\w-]+)", r"`@\1`", text)


def markdown(report: dict) -> str:
    checked = report["checked"]
    lines = [f"## Upstream, {day(checked.replace('Z', '+00:00'))}", "",
             "| Project | Pinned | Upstream | Since the pin | Ours |", "| --- | --- | --- | --- | --- |"]
    details: list[str] = []
    for entry in report["projects"]:
        name, pin = entry["name"], entry["pin"]
        if "tip" not in entry:
            lines.append(f"| {name} | `{pin[:8]}` | could not be read | | |")
            details += [f"### {name}", "", f"Could not be read: {plain(entry.get('error', ''))}", ""]
            continue
        upstream = f"`{entry['tip'][:8]}`, {entry['branch']}, {day(entry['tipDate'])}"
        if not entry["pinFound"]:
            since = "**the pinned commit is gone upstream**"
        elif not entry["onBranch"]:
            since = f"**the branch no longer holds the pin** ({entry['offBranch']} of its commits are off it)"
        elif entry["behind"] == 0:
            since = "up to date"
        else:
            since = f"{entry['behind']} commit{'s' if entry['behind'] != 1 else ''}"
        ours = ""
        patches = entry.get("patches", [])
        failing = [p for p in patches if p["result"] == "fails"]
        fuzzy = [p for p in patches if p["result"] == "fuzz"]
        if patches:
            ours = (f"{len(failing)} of {len(patches)} patches no longer apply" if failing
                    else f"all {len(patches)} patches apply")
            if fuzzy:
                ours += f", {len(fuzzy)} with fuzz"
        games = entry.get("games")
        if games:
            ours = (f"{games['count']} games: {len(games['added'])} added, {len(games['removed'])} removed, "
                    f"{games['changed']} told otherwise")
        if entry.get("error"):
            ours = "**could not be checked**"
        lines.append(f"| {name} | `{pin[:8]}` | {upstream} | {since} | {ours} |")
        if entry["tip"] == pin:
            continue
        details += [f"### {name}", ""]
        if entry.get("error"):
            details += [f"Could not be checked: {plain(entry['error'])}", ""]
        if entry["commits"]:
            details += [f"- `{h}` {plain(s)}" for h, s in entry["commits"][:60]]
            if len(entry["commits"]) > 60:
                details.append(f"- and {len(entry['commits']) - 60} older")
            details.append("")
        if failing:
            details += ["Patches that no longer apply to the tip, to port (.github/upstream/README.md):", ""]
            for p in failing:
                where = []
                if p["missing"]:
                    where.append("files gone: " + ", ".join(f"`{f}`" for f in p["missing"]))
                if p["rejected"]:
                    where.append("parts refused in " + ", ".join(f"`{f}`" for f in p["rejected"]))
                details.append(f"- `{p['patch']}`: {'; '.join(where) or 'refused'}")
            details.append("")
        if fuzzy:
            details += ["Patches that apply only with fuzz, to write again as the pin moves:", ""]
            details += [f"- `{p['patch']}`" for p in fuzzy] + [""]
        if games and (games["added"] or games["removed"]):
            if games["added"]:
                details += ["Games added: " + ", ".join(plain(g) for g in games["added"]) + ".", ""]
            if games["removed"]:
                details += ["Games removed: " + ", ".join(plain(g) for g in games["removed"]) + ".", ""]
    return "\n".join(lines + [""] + details).rstrip() + "\n"


def warnings(report: dict) -> list[str]:
    """What needs a look, as workflow annotations."""
    out = []
    for entry in report["projects"]:
        name = entry["name"]
        if "tip" not in entry or entry.get("error"):
            out.append(f"{name}: could not be checked")
        elif not entry["pinFound"] or not entry["onBranch"]:
            out.append(f"{name}: its branch no longer holds the pinned commit {entry['pin'][:8]}")
        failing = [p for p in entry.get("patches", []) if p["result"] == "fails"]
        if failing:
            out.append(f"{name}: {len(failing)} patches no longer apply to {entry['tip'][:8]}")
    return out


# move

README = "app/README.md"


def readme_row(text: str, project: Project, commit: str, date: str) -> str:
    """app/README.md with the project's row naming the new commit."""
    key = project.pin[len("app/"):]
    pattern = re.compile(rf"^(\| `{re.escape(key)}` \|[^\n]*\| )`[0-9a-f]+`[^|\n]*(\|)$", re.M)
    if not pattern.search(text):
        raise UpstreamError(f"{README} has no row for `{key}` in its table of pinned sources")
    return pattern.sub(lambda m: f"{m.group(1)}`{commit[:8]}` ({date}) {m.group(2)}", text, count=1)


def move(project: Project, to: str | None, work: Path, root: Path = ROOT) -> str:
    commit = to or tip_of(project)
    if not project.submodule:
        (root / project.pin).write_text(commit + "\n")
        work.mkdir(parents=True, exist_ok=True)
        games_at(commit, work, root, out=root / "catalog/nxnative.json")
        return commit
    path = root / project.pin
    git("submodule", "update", "--init", "--", project.pin, cwd=root)
    git("fetch", "-q", "origin", f"+refs/heads/{branch_of(project)}:refs/remotes/origin/{branch_of(project)}", cwd=path)
    if subprocess.run(["git", "cat-file", "-e", f"{commit}^{{commit}}"], cwd=path).returncode != 0:
        git("fetch", "-q", "origin", commit, cwd=path)
    git("checkout", "-q", commit, cwd=path)
    for nested in project.nested:
        git("submodule", "update", "--init", "--", nested, cwd=path)
    git("add", "--", project.pin, cwd=root)
    date = day(git("log", "-1", "--format=%cI", commit, cwd=path).strip())
    readme = root / README
    readme.write_text(readme_row(readme.read_text(), project, commit, date))
    return commit


# tree and rewrite

def tree(project: Project, dest: Path, before: str | None = None, root: Path = ROOT) -> list[str]:
    """The pinned sources in dest, a git repository with a commit for each
    patch applied: every patch, or those before the one named."""
    if not project.patches:
        raise UpstreamError(f"{project.name} has no patches")
    source = root / project.pin
    pin = pinned(project, root)
    head = git("rev-parse", "HEAD", cwd=source, check=False).strip()
    if head != pin:
        raise UpstreamError(f"{project.pin} is at {head[:8] or 'nothing'}, not at the pinned {pin[:8]}: "
                            f"git submodule update --init --recursive {project.pin}")
    if dest.exists() and any(dest.iterdir()):
        raise UpstreamError(f"{dest} is not empty")
    shutil.copytree(source, dest, symlinks=True, ignore=lambda _d, names: [n for n in names if n == ".git"],
                    dirs_exist_ok=True)
    who = ["-c", "user.name=upstream.py", "-c", "user.email=upstream.py@localhost", "-c", "commit.gpgsign=false"]
    git("init", "-q", str(dest))
    git("add", "-A", "-f", cwd=dest)
    git(*who, "commit", "-q", "-m", f"{project.name} at {pin}", cwd=dest)
    applied = []
    for patch in sorted((root / project.patches).glob("*.patch")):
        if before and (patch.name == before or patch.name.startswith(before)):
            break
        run = subprocess.run(["patch", "-s", "-N", "-t", "-p1", "-d", str(dest), "-i", str(patch.resolve())],
                             capture_output=True, text=True)
        if run.returncode != 0:
            raise UpstreamError(f"{patch.name} does not apply: {last_lines(run.stdout + run.stderr)}")
        git("add", "-A", "-f", cwd=dest)
        git(*who, "commit", "-q", "--allow-empty", "-m", patch.name, cwd=dest)
        applied.append(patch.name)
    return applied


def split_patch(text: str) -> tuple[str, str]:
    """A patch's header (author, date, explanation, up to its ---) and its
    signature (from the last "-- " line), without its diff."""
    lines = text.splitlines(keepends=True)
    start = next((i for i, line in enumerate(lines)
                  if line.startswith("diff --git ") or line.startswith("--- a/") or line.startswith("--- /dev/null")),
                 None)
    if start is None:
        raise UpstreamError("the patch has no diff")
    header = lines[:start]
    # The stat that follows "---" is written again with the diff.
    cut = next((i for i, line in enumerate(header) if line.rstrip("\n") == "---"), None)
    header = header[:cut] if cut is not None else header
    signature = ""
    ends = [i for i, line in enumerate(lines) if line.rstrip("\n") == "-- "]
    if ends and ends[-1] > start:
        signature = "".join(lines[ends[-1]:])
    return "".join(header), signature


def rewrite(patch: Path, dest: Path) -> None:
    """The patch written again: the changes in dest since its last commit."""
    header, signature = split_patch(patch.read_text())
    git("add", "-A", "-f", cwd=dest)
    options = ["--no-ext-diff", "--no-renames", "--src-prefix=a/", "--dst-prefix=b/", "--cached", "HEAD"]
    diff = git("-c", "core.quotePath=false", "diff", *options, cwd=dest)
    if not diff.strip():
        raise UpstreamError(f"{dest} has no change since its last commit")
    stat = git("-c", "core.quotePath=false", "diff", "--stat=80", "--summary", *options, cwd=dest)
    body = header + "---\n" + stat + "\n" + diff
    patch.write_text(body + (signature if signature else ""))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    s = sub.add_parser("status")
    s.add_argument("--work", type=Path)
    s.add_argument("--summary", type=Path, help="the run's summary, to add the report to")
    s.add_argument("--markdown", type=Path)
    s.add_argument("--json", type=Path)
    s.add_argument("--only", nargs="*")
    m = sub.add_parser("move")
    m.add_argument("name")
    m.add_argument("--to")
    m.add_argument("--work", type=Path)
    t = sub.add_parser("tree")
    t.add_argument("name")
    t.add_argument("dest", type=Path)
    t.add_argument("--before")
    r = sub.add_parser("rewrite")
    r.add_argument("patch", type=Path)
    r.add_argument("dest", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "status":
            work = args.work or Path(tempfile.mkdtemp(prefix="upstream-"))
            report = status(work, args.only)
            text = markdown(report)
            if args.json:
                args.json.parent.mkdir(parents=True, exist_ok=True)
                args.json.write_text(json.dumps(report, indent=2) + "\n")
            if args.markdown:
                args.markdown.parent.mkdir(parents=True, exist_ok=True)
                args.markdown.write_text(text)
            if args.summary:
                with args.summary.open("a") as summary:
                    summary.write(text)
            print(text)
            for warning in warnings(report):
                print(f"::warning::{warning}")
        elif args.command == "move":
            project = find(args.name)
            work = args.work or Path(tempfile.mkdtemp(prefix="upstream-"))
            commit = move(project, args.to, work)
            print(f"{project.name} now pins {commit}.")
            if project.patches:
                print(f"Next: app/scripts/prepare.sh, and port each patch of {project.patches} that no longer "
                      "applies (.github/upstream/README.md).")
        elif args.command == "tree":
            applied = tree(find(args.name), args.dest, args.before)
            print(f"{args.dest}: the pinned sources with {len(applied)} patches applied"
                  + (f", ready for {args.before}." if args.before else "."))
        elif args.command == "rewrite":
            rewrite(args.patch, args.dest)
            print(f"{args.patch} written again from {args.dest}.")
    except UpstreamError as error:
        print(f"upstream.py: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
