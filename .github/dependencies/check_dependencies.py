#!/usr/bin/env python3
"""Check that every package the repository pins is watched, and that CI installs packages without their scripts.

- Each lock file of the repository, Cargo.lock, package-lock.json,
  Package.resolved or requirements*.txt, is in a folder that
  .github/dependabot.yml watches with that file's ecosystem, so that its
  packages' new versions, and their fixes, come as pull requests.
- Each `npm ci` or `npm install` of a workflow passes --ignore-scripts: a
  package's install script runs with the job's token and secrets, before any
  test.

usage: check_dependencies.py [REPOSITORY_ROOT]
"""

from __future__ import annotations

import fnmatch
import re
import subprocess
import sys
from pathlib import Path

import yaml

# The ecosystem Dependabot names each kind of lock file by.
ECOSYSTEMS = {
    "Cargo.lock": "cargo",
    "package-lock.json": "npm",
    "Package.resolved": "swift",
    "requirements*.txt": "pip",
}
# What a lock file found there belongs to something else: packages
# installed, or built, in a working tree.
SKIPPED = {".git", "node_modules", ".build", "target", "build", ".venv", "dist"}
NPM_INSTALL = re.compile(r"\bnpm\s+(ci|install|i)\b")


def ecosystem(name: str) -> str | None:
    for pattern, kind in ECOSYSTEMS.items():
        if fnmatch.fnmatchcase(name, pattern):
            return kind
    return None


def tracked_files(root: Path) -> list[str]:
    """The repository's files, as git tracks them, or as they are when it is not a repository."""
    try:
        out = subprocess.run(["git", "-C", str(root), "ls-files", "-z"], capture_output=True, check=True)
        return [name for name in out.stdout.decode().split("\0") if name]
    except (OSError, subprocess.CalledProcessError):
        files = []
        for path in sorted(root.rglob("*")):
            relative = path.relative_to(root)
            if path.is_file() and not SKIPPED.intersection(relative.parts[:-1]):
                files.append(relative.as_posix())
        return files


def lock_files(root: Path) -> list[tuple[str, str]]:
    """(folder, ecosystem) of each lock file, the folder as dependabot.yml writes it."""
    found = set()
    for name in tracked_files(root):
        kind = ecosystem(Path(name).name)
        if kind:
            folder = Path(name).parent.as_posix()
            found.add(("/" if folder == "." else f"/{folder}", kind))
    return sorted(found)


def watched(root: Path) -> set[tuple[str, str]]:
    config = yaml.safe_load((root / ".github/dependabot.yml").read_text()) or {}
    pairs = set()
    for update in config.get("updates") or []:
        folders = update.get("directories") or [update.get("directory", "/")]
        for folder in folders:
            pairs.add(("/" + folder.strip("/") if folder.strip("/") else "/", update.get("package-ecosystem")))
    return pairs


def unwatched(root: Path) -> list[str]:
    pairs = watched(root)
    return [f"{folder} has a lock file for {kind}, which .github/dependabot.yml does not watch"
            for folder, kind in lock_files(root) if (folder, kind) not in pairs]


def installs_with_scripts(root: Path) -> list[str]:
    problems = []
    for path in sorted((root / ".github/workflows").glob("*.yml")):
        for number, line in enumerate(path.read_text().splitlines(), 1):
            code = line.split("#", 1)[0]
            if NPM_INSTALL.search(code) and "--ignore-scripts" not in code:
                problems.append(f"{path.name}:{number} installs npm packages with their install scripts: {line.strip()}")
    return problems


def main(argv: list[str]) -> int:
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[2]
    problems = unwatched(root) + installs_with_scripts(root)
    for problem in problems:
        print(problem, file=sys.stderr)
    if not problems:
        locks = lock_files(root)
        print(f"Dependabot watches the {len(locks)} lock files of the repository, "
              "and no npm install of the workflows runs an install script")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
