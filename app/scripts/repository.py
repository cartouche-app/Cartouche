#!/usr/bin/env python3
"""Cartouche's repository on GitHub, as app/repository.env gives it.

The project's repository, where every release is published, and the one it
moved from, which GitHub redirects to it (decision 111). The copies given
out before decision 203 take Cartouche's IPA from the former's address
alone, so the sources give it, CARTOUCHE_DOWNLOADS=former, until they are
gone; those built since take it from either and download it from the
project's (docs/decisions/203.md), as release_download does here and
installer/src-tauri/src/repository.rs does for the Installer and Cartouche
for Mac.

usage: repository.py downloads    the address the sources give a release's
                                  IPAs under, before <tag>/<name>
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SETTINGS = ROOT / "app" / "repository.env"
NAME = re.compile(r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+")
DOWNLOADS = ("former", "project")


class RepositoryError(Exception):
    pass


def read_settings(path: Path = SETTINGS) -> dict[str, str]:
    settings = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            key, _, value = line.partition("=")
            settings[key.strip()] = value.strip()
    for key in ("CARTOUCHE_REPOSITORY", "CARTOUCHE_FORMER_REPOSITORY"):
        if not NAME.fullmatch(settings.get(key, "")):
            raise RepositoryError(f"{key} is not owner/name in {path.name}: {settings.get(key)!r}")
    if settings.get("CARTOUCHE_DOWNLOADS") not in DOWNLOADS:
        raise RepositoryError(f"CARTOUCHE_DOWNLOADS is neither {' nor '.join(DOWNLOADS)} in {path.name}")
    return settings


def releases(repository: str) -> str:
    """The address of REPOSITORY's releases' files, before <tag>/<name>."""
    return f"https://github.com/{repository}/releases/download/"


def source_url(settings: dict[str, str]) -> str:
    """Cartouche's source on main of the project's repository, where the
    Installer and Cartouche for Mac read it."""
    return f"https://raw.githubusercontent.com/{settings['CARTOUCHE_REPOSITORY']}/main/app/sidestore-source.json"


def downloads(settings: dict[str, str]) -> str:
    """The address the sources give a release's IPAs under."""
    key = "CARTOUCHE_FORMER_REPOSITORY" if settings["CARTOUCHE_DOWNLOADS"] == "former" else "CARTOUCHE_REPOSITORY"
    return releases(settings[key])


def release_download(url: str, settings: dict[str, str]) -> str | None:
    """URL among the project's releases, under either repository, at the
    project's own address; None outside them."""
    for key in ("CARTOUCHE_REPOSITORY", "CARTOUCHE_FORMER_REPOSITORY"):
        prefix = releases(settings[key])
        if url.startswith(prefix) and len(url) > len(prefix):
            return releases(settings["CARTOUCHE_REPOSITORY"]) + url[len(prefix):]
    return None


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    if argv != ["downloads"]:
        print("usage: repository.py downloads", file=sys.stderr)
        return 2
    try:
        print(downloads(read_settings()))
    except RepositoryError as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
