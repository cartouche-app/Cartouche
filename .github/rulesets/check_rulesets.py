#!/usr/bin/env python3
"""Check the rulesets against the workflows they protect.

A required check that no workflow reports on a pull request, because its job
was renamed or its workflow only runs for some paths, would block every pull
request into main. Each context in .github/rulesets/main.json must be the name
of a job in a workflow that runs on every pull request.

GitHub counts a required check that was skipped as passed. A required job
that needs others must run whatever their results (always() or
!cancelled() in its condition), or need only jobs main requires as well:
otherwise a job it needs that fails skips it, and the pull request merges.
And every job of a pull request that runs on the CI's Macs, the tests of the
app, the harness, the gallery, the storage code and the Builder, must be
one main requires or one a required job needs, directly or through others:
main requires their verdicts (.github/verdicts/verdict.py).

And every tag a workflow publishes a release under, `v<version>` for
Cartouche, `builder-v<version>` and `installer-v<version>` for its Mac app and
its Installer, must be one release-tags.json keeps from being moved or
deleted: the copies already installed find their updates by these tags.

And no workflow pushes to a branch frozen-branches.json freezes, which no
one may make, move or delete: the branches GitHub Pages and Cartouche read
before the site and the covers were published from main
(docs/decisions/199.md).

usage: check_rulesets.py [REPOSITORY_ROOT]
"""

from __future__ import annotations

import fnmatch
import json
import re
import sys
from pathlib import Path

import yaml

# How the workflows name the tag of a release: in a script,
# TAG="builder-v$VERSION"; in an expression, format('v{0}', inputs.version).
TAG_IN_SCRIPT = re.compile(r'\bTAG="([A-Za-z0-9._-]*)\$VERSION"')
TAG_IN_EXPRESSION = re.compile(r"\bTAG:.*format\('([A-Za-z0-9._-]*)\{0\}'")
# How a workflow pushes a branch: git push "$URL" "HEAD:refs/heads/<branch>".
PUSH = re.compile(r"\bgit push\b[^\n]*\brefs/heads/([A-Za-z0-9._/-]+)")
FROZEN = {"creation", "update", "non_fast_forward", "deletion"}
# The activities of a pull request that run its workflows when the workflow
# names none: each push, and its opening, again or not. A workflow that names
# its own must keep them, a label for one (screens.yml).
EVERY_PUSH = {"opened", "synchronize", "reopened"}


def pull_request_jobs(workflows: Path) -> set[str]:
    names = set()
    for path in sorted(workflows.glob("*.yml")):
        workflow = yaml.safe_load(path.read_text())
        # PyYAML reads the key "on" as True.
        triggers = workflow.get("on", workflow.get(True))
        if isinstance(triggers, str):
            triggers = {triggers: None}
        elif isinstance(triggers, list):
            triggers = dict.fromkeys(triggers)
        if "pull_request" not in (triggers or {}):
            continue
        filters = triggers["pull_request"] or {}
        if any(key in filters for key in ("paths", "paths-ignore", "branches", "branches-ignore")):
            continue
        types = filters.get("types", sorted(EVERY_PUSH))
        if not EVERY_PUSH <= set([types] if isinstance(types, str) else types):
            continue
        for key, job in workflow.get("jobs", {}).items():
            names.add(job.get("name", key))
    return names


# The label of the CI's Macs (.github/actionlint.yaml).
MAC = "xcode-27"


def triggers_of(workflow: dict) -> dict:
    # PyYAML reads the key "on" as True.
    triggers = workflow.get("on", workflow.get(True))
    if isinstance(triggers, str):
        return {triggers: None}
    if isinstance(triggers, list):
        return dict.fromkeys(triggers)
    return triggers or {}


def needs_of(job: dict) -> list[str]:
    value = job.get("needs") or []
    return [value] if isinstance(value, str) else list(value)


def skipped_requirements(workflows: Path, required: set[str]) -> list[str]:
    """Required jobs a failure can skip, and Mac jobs no required job judges."""
    problems = []
    for path in sorted(workflows.glob("*.yml")):
        workflow = yaml.safe_load(path.read_text())
        if "pull_request" not in triggers_of(workflow):
            continue
        jobs = workflow.get("jobs") or {}
        names = {key: str(job.get("name", key)) for key, job in jobs.items()}
        judged: set[str] = set()
        for key, job in jobs.items():
            if names[key] not in required:
                continue
            judged.add(key)
            stack = list(needs_of(job))
            while stack:
                need = stack.pop()
                if need not in judged:
                    judged.add(need)
                    stack += needs_of(jobs.get(need) or {})
            condition = str(job.get("if", ""))
            unrequired = [names.get(need, need) for need in needs_of(job) if names.get(need, need) not in required]
            if unrequired and "always()" not in condition and "!cancelled()" not in condition:
                problems.append(f"main.json requires {names[key]!r} ({path.name}), which a failure of "
                                f"{', '.join(repr(name) for name in unrequired)} would skip, and a skipped check "
                                "counts as passed: run it with always(), or require those too")
        for key, job in jobs.items():
            on_mac = MAC in str(job.get("runs-on", ""))
            if on_mac and key not in judged and "github.event_name != 'pull_request'" not in str(job.get("if", "")):
                problems.append(f"{path.name}: {names[key]!r} runs on the CI's Macs for pull requests, and no check "
                                "main requires judges it: add it to its workflow's verdict (.github/verdicts/verdict.py)")
    return problems


def published_tags(workflows: Path) -> dict[str, str]:
    """A tag of each kind the workflows publish, as of version 1.2.3, with the workflow."""
    tags = {}
    for path in sorted(workflows.glob("*.yml")):
        text = path.read_text()
        for pattern in (TAG_IN_SCRIPT, TAG_IN_EXPRESSION):
            for prefix in pattern.findall(text):
                tags.setdefault(f"{prefix}1.2.3", path.name)
    return tags


def unprotected_tags(root: Path) -> list[str]:
    ruleset = json.loads((root / ".github/rulesets/release-tags.json").read_text())
    kept = ruleset["conditions"]["ref_name"]["include"]
    rules = {rule["type"] for rule in ruleset["rules"]}
    problems = []
    if ruleset.get("enforcement") != "active" or not {"deletion", "update"} <= rules:
        problems.append("release-tags.json must be active and refuse both deleting and moving a tag")
    tags = published_tags(root / ".github/workflows")
    if not tags:
        problems.append("no workflow publishes a release under a tag")
    for tag, workflow in sorted(tags.items()):
        if not any(fnmatch.fnmatchcase(f"refs/tags/{tag}", pattern) for pattern in kept):
            problems.append(f"{workflow} publishes releases under tags such as {tag!r}, which release-tags.json does not keep")
    return problems


def pushed_frozen(root: Path) -> list[str]:
    """What is wrong with frozen-branches.json, and each push of a workflow to a branch it freezes."""
    path = root / ".github/rulesets/frozen-branches.json"
    if not path.exists():
        return []
    ruleset = json.loads(path.read_text())
    frozen = ruleset["conditions"]["ref_name"]["include"]
    problems = []
    if ruleset.get("enforcement") != "active" or not FROZEN <= {rule["type"] for rule in ruleset["rules"]} \
            or ruleset.get("bypass_actors"):
        problems.append("frozen-branches.json must be active, refuse making, moving and deleting a branch, and let no one past")
    for workflow in sorted((root / ".github/workflows").glob("*.yml")):
        for branch in PUSH.findall(workflow.read_text()):
            if any(fnmatch.fnmatchcase(f"refs/heads/{branch}", pattern) for pattern in frozen):
                problems.append(f"{workflow.name} pushes to {branch}, which frozen-branches.json freezes")
    return problems


def main(argv: list[str]) -> int:
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[2]
    unkept = unprotected_tags(root) + pushed_frozen(root)
    for problem in unkept:
        print(problem, file=sys.stderr)
    ruleset = json.loads((root / ".github/rulesets/main.json").read_text())
    required = [
        check["context"]
        for rule in ruleset["rules"]
        if rule["type"] == "required_status_checks"
        for check in rule["parameters"]["required_status_checks"]
    ]
    reported = pull_request_jobs(root / ".github/workflows")
    missing = [context for context in required if context not in reported]
    for context in missing:
        print(f"main.json requires {context!r}, which no workflow reports on every pull request", file=sys.stderr)
    if not required:
        print("main.json requires no check", file=sys.stderr)
        return 1
    skipped = skipped_requirements(root / ".github/workflows", set(required))
    for problem in skipped:
        print(problem, file=sys.stderr)
    if not missing and not skipped:
        print(f"main.json requires {len(required)} checks, all reported on every pull request, none skipped by a "
              "failure, and they judge every job on the CI's Macs")
    if not unkept:
        print(f"release-tags.json keeps every tag the workflows publish: {', '.join(sorted(published_tags(root / '.github/workflows')))}")
    return 1 if missing or unkept or skipped else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
