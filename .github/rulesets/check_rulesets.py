#!/usr/bin/env python3
"""Check the rulesets against the workflows they protect.

A required check that no workflow reports on a pull request, because its job
was renamed or its workflow only runs for some paths, would block every pull
request into main. Each context in .github/rulesets/main.json must be the name
of a job in a workflow that runs on every pull request.

And every tag a workflow publishes a release under, `v<version>` for
Cartouche, `builder-v<version>` and `installer-v<version>` for its Mac app and
its Installer, must be one release-tags.json keeps from being moved or
deleted: the copies already installed find their updates by these tags.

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
        for key, job in workflow.get("jobs", {}).items():
            names.add(job.get("name", key))
    return names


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


def main(argv: list[str]) -> int:
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[2]
    unkept = unprotected_tags(root)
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
    if not missing:
        print(f"main.json requires {len(required)} checks, all reported on every pull request")
    if not unkept:
        print(f"release-tags.json keeps every tag the workflows publish: {', '.join(sorted(published_tags(root / '.github/workflows')))}")
    return 1 if missing or unkept else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
