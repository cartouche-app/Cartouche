#!/usr/bin/env python3
"""The licences of the free software each app of Cartouche is built with.

Cartouche, Cartouche for Mac and the Cartouche Installer each have a page,
Licences, with every work they carry and the text of its licence, which most
of those licences ask to go with each copy (docs/decisions/271.md). This
program gathers them as the app is built, out of the very sources it is built
from, so that no list of them is kept by hand and none goes stale:

- the packages Swift resolved, for swift build (--swift, the folder of their
  checkouts) or for Xcode (--xcode, the project): the licence files of each;
- the crates Cargo resolved for the machines the app runs on (--cargo, with
  a --target for each): the licence files of each, as Cargo downloaded it;
- the npm packages the Installer's window is made of (--npm): theirs, in
  node_modules;
- what none of those three names: the works inside LiveContainer's and
  SideStore's sources, and the libraries they link ready built, which
  works.json names (README.md, in this folder).

    collect.py --app APP --out FILE
               [--swift FOLDER]... [--xcode PROJECT]...
               [--cargo Cargo.toml --target TRIPLE...] [--npm FOLDER]
               [--with FILE]...

writes FILE, a JSON object the page of APP, one of works.json's, reads:

    app    the app itself: name, licence, url, texts
    works  the works it is built with, by name: name, version, licence, url,
           texts
    texts  each licence's text once, which "texts" above number from 0

Without --app, it writes the works alone, for a part of an app that is built
apart and kept, such as the built-in SideStore; --with adds such a file to an
app's.

A package without a licence file gets the standard text of the licence it
names (texts/), with its authors. A work whose licence cannot be told, a
library linked ready built that works.json does not name, or names of another
build, and a file of works.json's that is gone stop the build with what to
write there: an app never ships without the licence of a work it carries.
"""

from __future__ import annotations

import argparse
import json
import os
import plistlib
import re
import subprocess
import sys
from collections.abc import Iterable
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORKS = HERE / "works.json"
TEXTS = HERE / "texts"

# A licence file's name, whatever its case, and the endings of files that are
# not one, such as a program that checks licences.
LICENCE_FILE = re.compile(
    r"(?:un)?licen[cs]es?(?:[-_. ].*)?|copying(?:[-_. ].*)?|copyright(?:[-_. ].*)?|notices?(?:[-_. ].*)?"
    r"|.+[-_. ]licen[cs]e(?:\.(?:txt|md|rst))?", re.IGNORECASE)
NOT_A_TEXT = {".c", ".cc", ".cpp", ".h", ".html", ".js", ".json", ".m", ".mm", ".plist", ".png", ".py", ".rs", ".sh",
              ".spdx", ".swift", ".toml", ".ts", ".yaml", ".yml"}
# Folders of a package the app has nothing from.
APART = {".git", ".github", "node_modules", "target", "test", "tests", "testdata", "fixtures", "example", "examples", "bench",
         "benches", "benchmarks", "fuzz"}


class Problems(Exception):
    """What keeps the list from being whole, every problem of it."""

    def __init__(self, problems: list[str]):
        super().__init__("\n".join(problems))
        self.problems = problems


@dataclass
class Work:
    """A work an app is built with."""

    name: str
    licence: str
    texts: list[str]
    url: str = ""
    versions: list[str] = field(default_factory=list)


# MARK: Licence texts


def normal(text: str) -> str:
    """TEXT as the page shows it: the same words, with one kind of line end
    and no space at the end of a line nor blank line around it, so that the
    same licence in two packages is kept once."""
    lines = [line.rstrip() for line in text.lstrip("\ufeff").replace("\r\n", "\n").replace("\r", "\n").split("\n")]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(lines)).strip("\n")


def read_text(path: Path) -> str:
    return normal(path.read_bytes().decode("utf-8", errors="replace"))


def is_licence_file(name: str) -> bool:
    return bool(LICENCE_FILE.fullmatch(name)) and Path(name).suffix.lower() not in NOT_A_TEXT


def licence_files(folder: Path) -> list[Path]:
    """The licence files in FOLDER, those of the works inside it too, such as
    the C library a crate builds: its own first."""
    found = []
    for base, folders, files in os.walk(folder):
        folders[:] = sorted(name for name in folders if name.lower() not in APART)
        found += [Path(base) / name for name in sorted(files) if is_licence_file(name)]
    return sorted(found, key=lambda path: (len(path.relative_to(folder).parts), str(path)))


def unique(texts: list[str]) -> list[str]:
    return list(dict.fromkeys(text for text in texts if text))


GNU = re.compile(r"GNU (AFFERO |LESSER |LIBRARY )?GENERAL PUBLIC LICENSE Version (\d(?:\.\d)?)", re.IGNORECASE)
GNU_NAMES = {"": "GPL", "AFFERO ": "AGPL", "LESSER ": "LGPL", "LIBRARY ": "LGPL"}


def identify(text: str) -> str | None:
    """The SPDX name of the licence TEXT is, or None."""
    words = " ".join(text.split())
    head = words[:600]
    gnu = GNU.search(head)
    if gnu:
        version = gnu.group(2)
        return f"{GNU_NAMES[(gnu.group(1) or '').upper()]}-{version if '.' in version else version + '.0'}"
    if re.search(r"Apache License,? Version 2\.0", head, re.IGNORECASE):
        return "Apache-2.0"
    if re.search(r"Mozilla Public License,? Version 2\.0", head, re.IGNORECASE):
        return "MPL-2.0"
    if "Permission is hereby granted, free of charge, to any person obtaining a copy" in words:
        return "MIT"
    if re.search(r"Redistribution and use in source and binary forms", words, re.IGNORECASE):
        if re.search(r"advertising materials mentioning", words, re.IGNORECASE):
            return "BSD-4-Clause"
        return "BSD-3-Clause" if re.search(r"endorse or promote", words, re.IGNORECASE) else "BSD-2-Clause"
    if re.search(r"Permission to use, copy, modify,? and(?:/or)? distribute this software", words, re.IGNORECASE):
        return "ISC"
    if "This software is provided 'as-is', without any express or implied warranty" in words:
        return "Zlib"
    if "This is free and unencumbered software released into the public domain" in words:
        return "Unlicense"
    return None


def spdx(expression: str) -> str:
    """EXPRESSION, such as a crate's older "MIT/Apache-2.0", as SPDX writes
    it."""
    return re.sub(r"\s*/\s*", " OR ", expression.strip())


def standard(work: str, expression: str, authors: list[str]) -> str | None:
    """The text of the first licence of EXPRESSION that texts/ has, for WORK,
    whose package carries none, with its AUTHORS."""
    for name in re.findall(r"[A-Za-z0-9.-]+", expression):
        path = TEXTS / f"{re.sub(r'-(?:only|or-later)$', '', name)}.txt"
        if not path.is_file():
            continue
        # The names alone, without the addresses some give with them.
        people = ", ".join(filter(None, (re.sub(r"\s*<[^>]*>", "", author).strip() for author in authors)))
        text = read_text(path).replace("<copyright>", f"Copyright (c) {people or f'the authors of {work}'}")
        by = f", by {people}," if people else ""
        return normal(f"{work}{by} names this licence and carries no copy of it.\n\n{text}")
    return None


# MARK: Where the works are


def https(url: str | None) -> str:
    """URL when the page may open it, without the .git of a repository."""
    url = re.sub(r"\.git$", "", (url or "").strip())
    url = re.sub(r"^(?:git\+)?(?:https?|git)://", "https://", url)
    return url if re.fullmatch(r"https://[^\s<>\"]+", url) else ""


def xcode_packages(project: Path) -> Path:
    """The folder of the packages Xcode resolved for PROJECT, in what it
    derived from it, whose info.plist names the project."""
    derived = Path.home() / "Library" / "Developer" / "Xcode" / "DerivedData"
    for info in sorted(derived.glob("*/info.plist")):
        of = plistlib.loads(info.read_bytes()).get("WorkspacePath")
        if of and Path(of).resolve() == project.resolve():
            return info.parent / "SourcePackages"
    raise Problems([f"Xcode has built no {project}: nothing of it in {derived}"])


def swift_works(folder: Path, known: dict) -> list[Work]:
    """The works of the packages Swift resolved in FOLDER, Xcode's
    SourcePackages or swift build's .build, and of the libraries they bring
    ready built. KNOWN is works.json."""
    state = json.loads((folder / "workspace-state.json").read_text(encoding="utf-8"))["object"]
    problems, found = [], []
    local = [Path(package["packageRef"]["location"]) for package in state["dependencies"]
             if package["packageRef"]["kind"] in ("fileSystem", "localSourceControl")]
    for package in state["dependencies"]:
        reference = package["packageRef"]
        location = reference["location"]
        named = known["packages"].get(reference["identity"], {})
        if named.get("own"):
            continue
        if Path(location) in local:
            sources, version = Path(location), ""
            if not licence_files_at(sources) and not named and any(other in sources.parents for other in local):
                continue  # a part of the package its folder is in, which has the licence
        else:
            sources = folder / "checkouts" / package["subpath"]
            checkout = package["state"].get("checkoutState") or {}
            version = checkout.get("version") or checkout.get("revision", "")[:7]
        texts = [read_text(path) for path in licence_files(sources)]
        licence = named.get("licence") or next(filter(None, map(identify, texts)), None)
        texts += texts_of(named, problems)
        if not licence or not texts:
            problems.append(f"the Swift package {reference['name']} ({location}): no licence found in it. Say it in "
                            f'works.json, under "packages", as "{reference["identity"]}"')
            continue
        found.append(Work(named.get("name", reference["name"]), licence, unique(texts), https(named.get("url") or location),
                          [version] if version else []))
    for artifact in state["artifacts"]:
        name, source = artifact["targetName"], artifact["source"].get("url", "")
        library = known["ready_built"].get(name)
        if library is None:
            problems.append(f"the library {name} of the Swift package {artifact['packageRef']['name']}, ready built: say "
                            'whose work it is in works.json, under "ready_built"')
        elif library["of"] not in source:
            problems.append(f"the library {name}, ready built, is another build than works.json's, of {library['of']}: "
                            f"{source}. See what changed in what it is made of, then say so there (README.md)")
        else:
            found += ready_built_works(library, known, problems)
    if problems:
        raise Problems(problems)
    return found


def ready_built_works(library: dict, known: dict, problems: list[str]) -> list[Work]:
    """The works of LIBRARY, of works.json's "ready_built": those it names,
    and the crates ready_built.py found in it."""
    found = named_works(library.get("works", []), problems)
    if library.get("crates"):
        found += works_in(ROOT / library["crates"]) + named_works(known["rust"], problems)
    return found


def licence_files_at(folder: Path) -> list[Path]:
    return [path for path in licence_files(folder) if path.parent == folder]


def cargo_works(manifest: Path, targets: list[str]) -> list[Work]:
    """The works of the crates MANIFEST's program is built with for TARGETS:
    those it links, not those its build and its tests alone run."""
    command = ["cargo", "metadata", "--format-version", "1", "--locked", "--manifest-path", str(manifest)]
    for target in targets:
        command += ["--filter-platform", target]
    # Cargo writes UTF-8 whatever the computer's own encoding, Windows' too.
    run = subprocess.run(command, capture_output=True, encoding="utf-8")
    if run.returncode:
        raise Problems([f"cargo metadata, of {manifest}: {run.stderr.strip()}"])
    return works_of_metadata(json.loads(run.stdout))


def works_of_metadata(metadata: dict) -> list[Work]:
    packages = {package["id"]: package for package in metadata["packages"]}
    nodes = {node["id"]: node for node in metadata["resolve"]["nodes"]}
    roots = set(metadata["workspace_members"])
    linked, waiting = set(), list(roots)
    while waiting:
        crate = waiting.pop()
        if crate in linked:
            continue
        linked.add(crate)
        waiting += [dependency["pkg"] for dependency in nodes[crate]["deps"]
                    if any(kind["kind"] is None for kind in dependency["dep_kinds"])]
    problems, found = [], []
    for crate in sorted(linked - roots):
        package = packages[crate]
        name, version = package["name"], package["version"]
        folder = Path(package["manifest_path"]).parent
        files = licence_files(folder)
        if package.get("license_file") and (folder / package["license_file"]).is_file():
            files.insert(0, folder / package["license_file"])
        texts = unique([read_text(path) for path in files])
        licence = spdx(package["license"]) if package.get("license") else next(filter(None, map(identify, texts)), None)
        if licence and not licence_files_at(folder) and not package.get("license_file"):
            texts = unique([standard(f"The crate {name}", licence, package["authors"]) or "", *texts])
        if not licence or not texts:
            problems.append(f"the crate {name} {version}: no licence file in it, and texts/ has no text of "
                            f"{package.get('license') or 'its licence, which it does not name'}")
            continue
        url = https(package.get("repository")) or f"https://crates.io/crates/{name}"
        found.append(Work(name, licence, texts, url, [version]))
    if problems:
        raise Problems(problems)
    return found


def npm_works(folder: Path) -> list[Work]:
    """The works of the npm packages of FOLDER's package.json that its window
    is made of: its dependencies and theirs, not what builds it, nor what one
    of them only works with."""
    packages = json.loads((folder / "package-lock.json").read_text(encoding="utf-8"))["packages"]

    def place(name: str, asking: str) -> str | None:
        """Where the package NAME is for the package at ASKING, as Node looks
        for it: in its own node_modules, then in each one above."""
        while True:
            here = f"{asking}/node_modules/{name}" if asking else f"node_modules/{name}"
            if here in packages:
                return here
            if not asking:
                return None
            asking = asking.rpartition("node_modules/")[0].rstrip("/")

    problems, found = [], []
    seen, waiting = set(), [("", name) for name in packages[""].get("dependencies", {})]
    while waiting:
        asking, name = waiting.pop()
        where = place(name, asking)
        if where is None or where in seen:
            continue
        seen.add(where)
        waiting += [(where, dependency) for dependency in packages[where].get("dependencies", {})]
        package = json.loads((folder / where / "package.json").read_text(encoding="utf-8"))
        texts = unique([read_text(path) for path in licence_files(folder / where)])
        licence = package.get("license") or next(filter(None, map(identify, texts)), None)
        author = package.get("author") or ""
        authors = [author if isinstance(author, str) else author.get("name", "")]
        if licence and not texts:
            texts = unique([standard(f"The npm package {name}", licence, authors) or ""])
        if not licence or not texts:
            problems.append(f"the npm package {name}: no licence file in it, and texts/ has no text of {licence or 'its licence'}")
            continue
        found.append(Work(name, spdx(licence), texts, f"https://www.npmjs.com/package/{name}", [package["version"]]))
    if problems:
        raise Problems(problems)
    return found


def texts_of(entry: dict, problems: list[str]) -> list[str]:
    """The texts of the licence of ENTRY, of works.json, files of the
    repository or of its submodules, with who has the copyright: where a
    standard text says it, or else before them."""
    paths = entry.get("texts", [])
    gone = [path for path in paths if not (ROOT / path).is_file()]
    if gone:
        problems.append(f"{entry.get('name') or paths[0]}, in works.json: no file {', '.join(gone)}")
        return []
    texts, holder = [read_text(ROOT / path) for path in paths], entry.get("copyright", "")
    if holder and not any("<copyright>" in text for text in texts):
        texts.insert(0, holder)
    return [text.replace("<copyright>", holder) for text in texts]


def named_works(entries: list[dict], problems: list[str]) -> list[Work]:
    """The works ENTRIES of works.json name."""
    return [Work(entry["name"], entry["licence"], unique(texts_of(entry, problems)), https(entry["url"]),
                 [entry["version"]] if entry.get("version") else []) for entry in entries]


# MARK: The file


def in_order(versions: Iterable[str]) -> list[str]:
    """VERSIONS, each once, the oldest first."""
    return sorted(set(versions), key=lambda version: ([int(part) for part in re.findall(r"\d+", version)], version))


def merged(works: list[Work]) -> list[Work]:
    """WORKS by name, a work found twice under the same licence once, with
    its versions and the texts of each: two versions may differ by the years
    of their copyright."""
    kept: dict[tuple, Work] = {}
    for work in works:
        same = kept.setdefault((work.name.lower(), work.licence), Work(work.name, work.licence, [], work.url))
        same.versions = in_order(same.versions + work.versions)
        same.texts = unique(same.texts + work.texts)
    return sorted(kept.values(), key=lambda work: (work.name.lower().lstrip("@"), work.licence))


def as_json(app: Work | None, works: list[Work]) -> dict:
    texts: dict[str, int] = {}

    def written(work: Work) -> dict:
        return {"name": work.name, "version": ", ".join(work.versions), "licence": work.licence, "url": work.url,
                "texts": [texts.setdefault(text, len(texts)) for text in work.texts]}

    file = {} if app is None else {"app": written(app)}
    file["works"] = [written(work) for work in merged(works)]
    file["texts"] = list(texts)
    return file


def by_line(file: dict) -> str:
    """FILE as JSON, a line to each work and to each text, for a file the
    repository keeps."""
    def line(value: object) -> str:
        return json.dumps(value, ensure_ascii=False)

    parts = [f"{line(name)}: [\n" + ",\n".join(map(line, value)) + "\n]" if isinstance(value, list) else f"{line(name)}: {line(value)}"
             for name, value in file.items()]
    return "{\n" + ",\n".join(parts) + "\n}\n"


def works_in(path: Path) -> list[Work]:
    """The works of a file this program wrote."""
    file = json.loads(path.read_text(encoding="utf-8"))
    return [Work(work["name"], work["licence"], [file["texts"][number] for number in work["texts"]], work["url"],
                 [version for version in work["version"].split(", ") if version]) for work in file["works"]]


def main(arguments: list[str]) -> int:
    known = json.loads(WORKS.read_text(encoding="utf-8"))
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--app", choices=known["apps"])
    parser.add_argument("--swift", type=Path, action="append", default=[], metavar="FOLDER")
    parser.add_argument("--xcode", type=Path, action="append", default=[], metavar="PROJECT")
    parser.add_argument("--cargo", type=Path, metavar="Cargo.toml")
    parser.add_argument("--target", action="append", default=[], metavar="TRIPLE")
    parser.add_argument("--npm", type=Path, metavar="FOLDER")
    parser.add_argument("--with", type=Path, action="append", default=[], metavar="FILE", dest="parts")
    parser.add_argument("--out", type=Path, required=True, metavar="FILE")
    options = parser.parse_args(arguments)
    if (options.cargo is None) != (not options.target):
        parser.error("--cargo and --target go together")

    app, works, problems = None, [], []
    if options.app:
        named = known["apps"][options.app]
        app = named_works([named["app"]], problems)[0]
        works += ready_built_works(named, known, problems)
    steps = [lambda folder=folder: swift_works(folder, known) for folder in options.swift]
    steps += [lambda project=project: swift_works(xcode_packages(project), known) for project in options.xcode]
    if options.cargo:
        steps.append(lambda: cargo_works(options.cargo, options.target) + named_works(known["rust"], problems))
    if options.npm:
        steps.append(lambda: npm_works(options.npm))
    steps += [lambda part=part: works_in(part) for part in options.parts]
    for step in steps:
        try:
            works += step()
        except Problems as found:
            problems += found.problems
    if problems:
        for problem in problems:
            print(f"licences: {problem}", file=sys.stderr)
        return 1
    file = as_json(app, works)
    options.out.parent.mkdir(parents=True, exist_ok=True)
    options.out.write_text(json.dumps(file, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"licences: {len(file['works'])} works, {len(file['texts'])} texts, "
          f"{options.out.stat().st_size // 1024} KB, in {options.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
