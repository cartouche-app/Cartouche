#!/usr/bin/env python3
"""The crates inside the libraries the built-in SideStore links ready built.

Two of them are written in Rust: IDevice, which is idevice, the services of
an iPhone, and EMProxy, which is WireGuard by boringtun. SideStore downloads
them built, so no file of its sources names the crates they hold, whose
licences ask for the same as the others: collect.py reads them in
ready-built/SideStore-crates.json, which this program writes, by hand, once
SideStore has moved to another build of one of them. collect.py stops the
app's build then (works.json, "ready_built").

    ready_built.py FILE...

FILE is each library, out of its xcframework, or the SideStore they are
linked in: Frameworks/SideStoreApp.framework/SideStore, in Cartouche.ipa.

What stops a Rust program tells where, so a library keeps the path of the
sources of the crates it is made of, .../registry/src/<registry>/NAME-VERSION/.
This program has Cargo resolve LIBRARIES, below, with the crates at those
versions, for an iPhone, and gathers the licences of all of them. A crate FILE
names that LIBRARIES does not bring stops it: what they are made of changed.
A crate that no path names is of a version nothing tells: its version stays
out of the file.

Needs the network and Cargo.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import collect

OUT = collect.HERE / "ready-built" / "SideStore-crates.json"
TARGET = "aarch64-apple-ios"

# What the two libraries ask of Cargo: idevice with all it can do, and what
# its functions for C add to it; boringtun.
LIBRARIES = {
    "idevice": 'version = "=0.1.68", features = ["full"]',
    "plist_ffi": 'version = "*"',
    "plist-macro": 'version = "*"',
    "tokio": 'version = "1", features = ["full"]',
    "tracing-appender": 'version = "*"',
    "tracing-subscriber": 'version = "*", features = ["env-filter"]',
    "boringtun": 'version = "*"',
}

CRATE = re.compile(rb"/registry/src/[^/\x00]+/([A-Za-z0-9_-]+?)-(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.+-]+)?)/")


def named(data: bytes) -> dict[str, set[str]]:
    """The crates whose sources DATA, a library, names, with their versions."""
    found: dict[str, set[str]] = {}
    for name, version in CRATE.findall(data):
        found.setdefault(name.decode(), set()).add(version.decode())
    return found


def line(version: str) -> tuple[str, ...]:
    """What the versions Cargo takes for one another have in common."""
    parts = version.split(".")
    return tuple(parts[:1] if parts[0] != "0" else parts[:2])


def manifest(crates: dict[str, set[str]], yanked: set[tuple[str, str]]) -> str:
    """A package of LIBRARIES, held to the versions of CRATES: the newest of
    those Cargo takes for one another, as two libraries may hold two; or one
    it takes for it, for a version of YANKED, which its author withdrew."""
    asked = dict(LIBRARIES)
    for name in sorted(crates):
        newest = {line(version): version for version in collect.in_order(crates[name])}
        for version in newest.values():
            wanted = f'version = "{"" if (name, version) in yanked else "="}{version}"'
            if name in asked:
                asked[name] = re.sub(r'version = "[^"]*"', wanted, asked[name])
            else:
                held = re.sub(r"[^0-9a-z]", "_", f"held_{name}_{version}".lower())
                asked[held] = f'package = "{name}", {wanted}, default-features = false'
    head = ["[package]", 'name = "ready-built"', 'version = "0.0.0"', 'edition = "2021"', "", "[dependencies]"]
    return "\n".join(head + [f"{name} = {{ {what} }}" for name, what in asked.items()]) + "\n"


def resolved(crates: dict[str, set[str]]) -> dict:
    """What Cargo says of LIBRARIES at the versions of CRATES."""
    yanked: set[tuple[str, str]] = set()
    with tempfile.TemporaryDirectory() as folder:
        package = Path(folder)
        (package / "src").mkdir()
        (package / "src" / "lib.rs").touch()
        while True:
            (package / "Cargo.toml").write_text(manifest(crates, yanked), encoding="utf-8")
            run = subprocess.run(["cargo", "metadata", "--format-version", "1", "--manifest-path", str(package / "Cargo.toml"),
                                  "--filter-platform", TARGET], capture_output=True, encoding="utf-8")
            if run.returncode == 0:
                return json.loads(run.stdout)
            withdrawn = re.search(r'requirement `(\S+) = "=(\S+)"`\s+version \2 is yanked', run.stderr)
            if withdrawn is None or withdrawn.groups() in yanked:
                raise collect.Problems([run.stderr.strip()])
            yanked.add(withdrawn.groups())


def works(metadata: dict, crates: dict[str, set[str]]) -> list[collect.Work]:
    """The works METADATA brings, asked for LIBRARIES alone and not for what
    holds them to their versions, each with the versions CRATES, or
    LIBRARIES, tells of it."""
    root = next(node for node in metadata["resolve"]["nodes"] if node["id"] in metadata["workspace_members"])
    root["deps"] = [dependency for dependency in root["deps"] if not dependency["name"].startswith("held_")]
    found = collect.works_of_metadata(metadata)
    gone = sorted(set(crates) - {work.name for work in found})
    if gone:
        raise collect.Problems([f"the library names {name}, which LIBRARIES, in ready_built.py, does not bring" for name in gone])
    for work in found:
        asked = re.findall(r'version = "=([^"]+)"', LIBRARIES.get(work.name, ""))
        same = [version for version in crates.get(work.name, asked) if line(version) == line(work.versions[0])]
        work.versions = collect.in_order(same)
    return collect.merged(found)


def main(files: list[str]) -> int:
    if not files:
        print(__doc__, file=sys.stderr)
        return 2
    crates: dict[str, set[str]] = {}
    for file in files:
        for name, versions in named(Path(file).read_bytes()).items():
            crates.setdefault(name, set()).update(versions)
    try:
        found = works(resolved(crates), crates)
    except collect.Problems as problems:
        print(problems, file=sys.stderr)
        return 1
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(collect.by_line(collect.as_json(None, found)), encoding="utf-8")
    print(f"{OUT.name}: {len(found)} works, {sum(bool(work.versions) for work in found)} of them at a version the library names")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
