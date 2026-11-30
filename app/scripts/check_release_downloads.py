#!/usr/bin/env python3
"""Download a version's IPAs again, as iPhones and the Cartouche Installer
download them, and check them against Cartouche's source.

Each IPA comes from the address the source gives, the IPA's (downloadURL)
and, when the version names it, the one for the player's own certificate
(ownCertificateDownloadURL): its size and SHA-256 must be the source's, and
those GitHub gives for the release's asset of that name.

With --signed, each IPA's entry must also carry its signature ("signature",
"ownCertificateSignature"), the one of the name its address ends with and
of the SHA-256 downloaded, by the key the repository gives
(app/update-signing.env, app/scripts/update_signing.py), as Cartouche, Cartouche
for Mac and the Installer check it.

With --player, the source is the one a player adds to their own SideStore
(app/sidestore-player-source.json), and its IPA the one for the player's
SideStore (app/scripts/sidestore_ipa.py).

The Release workflow runs it once the release is published, before it pushes
the branch release/v<version> (.github/workflows/release.yml). The pull
request "Source: Cartouche X" is then checked already, and can be opened as
soon as the run ends. The lines it writes with --summary say what it checked,
for that pull request's "How it was tested".

usage: check_release_downloads.py --version X.Y.Z --release RELEASE.json
                                  [--source FILE] [--summary FILE] [--player] [--signed]

RELEASE.json is GitHub's release, as `gh api repos/OWNER/REPO/releases/tags/TAG`
gives it.
"""

from __future__ import annotations

import argparse
import hashlib
import http.client
import json
import sys
import time
import urllib.request
from pathlib import Path, PurePosixPath
from urllib.parse import urlsplit

import update_signing

ROOT = Path(__file__).resolve().parents[2]
# A download that fails is tried again, WAIT seconds later, ATTEMPTS times in
# all: a size or a SHA-256 that differs is never tried again.
ATTEMPTS = 3
WAIT = 10
CHUNK = 1 << 20


class CheckError(Exception):
    pass


def entry(source: dict, version: str) -> dict:
    """The source's entry for VERSION."""
    for app in source.get("apps", []):
        for release in app.get("versions", []):
            if release.get("version") == version:
                return release
    raise CheckError(f"the source lists no version {version}")


def ipas(release: dict, player: bool = False) -> list[tuple[str, str, str, int, str, str | None]]:
    """Each IPA the entry names: (what, its address's key, address, size, SHA-256, signature)."""
    what = "the IPA for the player's SideStore" if player else "the IPA"
    found = [(what, "downloadURL", release["downloadURL"], release["size"], release["sha256"], release.get("signature"))]
    if "ownCertificateDownloadURL" in release:
        found.append(("the IPA for the player's own certificate", "ownCertificateDownloadURL",
                      release["ownCertificateDownloadURL"], release["ownCertificateSize"],
                      release["ownCertificateSHA256"], release.get("ownCertificateSignature")))
    return found


def download(url: str) -> tuple[int, str]:
    """The size and SHA-256 of what URL serves, its redirects followed."""
    digest, size = hashlib.sha256(), 0
    request = urllib.request.Request(url, headers={"User-Agent": "cartouche-release-check"})
    with urllib.request.urlopen(request, timeout=60) as response:
        while chunk := response.read(CHUNK):
            digest.update(chunk)
            size += len(chunk)
    return size, digest.hexdigest()


def downloaded(url: str, fetch=download, sleep=time.sleep) -> tuple[int, str]:
    """FETCH(URL), tried again on a failed download, ATTEMPTS times in all."""
    for attempt in range(1, ATTEMPTS + 1):
        try:
            return fetch(url)
        except (OSError, http.client.HTTPException) as error:
            if attempt == ATTEMPTS:
                raise CheckError(f"{url} did not download, {ATTEMPTS} times: {error}") from error
            print(f"   {url} did not download ({error}): again in {WAIT} s", file=sys.stderr)
            sleep(WAIT)
    raise AssertionError("unreachable")


def short(sha256: str) -> str:
    return f"{sha256[:8]}…{sha256[-8:]}"


def check(source: dict, version: str, release: dict, fetch=download, sleep=time.sleep,
          player: bool = False, key: bytes | None = None) -> list[str]:
    """Checks each IPA of VERSION, and gives a line for each, in the words of
    the pull request that adds it to the source. PLAYER: the source for the
    player's SideStore. KEY: the public key each IPA's signature must be
    of; without it, signatures are not looked at."""
    assets = {asset.get("name"): asset for asset in release.get("assets", [])}
    lines = []
    for what, field, url, size, sha256, signature in ipas(entry(source, version), player):
        name = PurePosixPath(urlsplit(url).path).name
        got_size, got_sha256 = downloaded(url, fetch, sleep)
        if got_size != size:
            raise CheckError(f"{what}, {name}: {got_size} bytes from {url}, where the source says {size}")
        if got_sha256 != sha256.lower():
            raise CheckError(f"{what}, {name}: SHA-256 {got_sha256} from {url}, where the source says {sha256}")
        asset = assets.get(name)
        if asset is None:
            raise CheckError(f"{what}: the release has no asset {name}")
        if asset.get("size") != size:
            raise CheckError(f"{what}, {name}: GitHub gives {asset.get('size')} bytes for the asset, the source {size}")
        if (asset.get("digest") or "").lower() != f"sha256:{sha256.lower()}":
            raise CheckError(f"{what}, {name}: GitHub gives {asset.get('digest')!r} for the asset, "
                             f"where the source says SHA-256 {sha256}")
        signed = ""
        if key is not None:
            if not signature:
                raise CheckError(f"{what}, {name}: the source gives no signature")
            try:
                update_signing.check(name, got_sha256, signature, key)
            except update_signing.SigningError as error:
                raise CheckError(f"{what}: {error}") from None
            signed = ", signed by the project's key"
        if field != "downloadURL":
            whose = "Its own-certificate"
        else:
            whose = "The SideStore source's" if player else "The entry's"
        lines.append(f"- {whose} size ({size:,} bytes) and SHA-256 (`{short(sha256)}`) are those of `{name}` "
                     f"downloaded again from the release by its `{field}`, and those GitHub gives for the asset"
                     f"{signed}.")
        print(f"{name}: {size} bytes, SHA-256 {sha256}, from {url}: as the source and GitHub say{signed}")
    return lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--version", required=True)
    parser.add_argument("--release", type=Path, required=True, help="GitHub's release, as JSON")
    parser.add_argument("--source", type=Path, default=ROOT / "app" / "sidestore-source.json")
    parser.add_argument("--summary", type=Path, help="where to write the lines for the pull request")
    parser.add_argument("--player", action="store_true", help="the source is the one for the player's SideStore")
    parser.add_argument("--signed", action="store_true", help="each IPA must carry its signature by the project's key")
    parser.add_argument("--signing-settings", type=Path, default=update_signing.SETTINGS)
    args = parser.parse_args(argv)
    try:
        key = None
        if args.signed:
            try:
                key = update_signing.public_key(update_signing.read_settings(args.signing_settings))
            except update_signing.SigningError as error:
                raise CheckError(str(error)) from None
        lines = check(json.loads(args.source.read_text(encoding="utf-8")), args.version,
                      json.loads(args.release.read_text(encoding="utf-8")), player=args.player, key=key)
    except CheckError as error:
        print(f"check_release_downloads.py: {error}", file=sys.stderr)
        return 1
    if args.summary:
        args.summary.write_text("".join(f"{line}\n" for line in lines), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
