#!/usr/bin/env python3
"""Sign and check the files a release publishes, with the project's Ed25519 key.

Every file a release of Cartouche, of Cartouche for Mac or of the Cartouche
Installer publishes is signed (docs/update-signing.md, decision 191). A
signature signs the file's published name and its SHA-256, as these bytes:

    Cartouche signed file 1\\n<name>\\n<sha256, 64 lowercase hex digits>\\n

such as "Cartouche-0.19.0.ipa" or "Cartouche-Builder-0.12.0.dmg" for the
name, which holds the version: a signature cannot pass for another file nor
for another version. It is 64 bytes, given in base64, in the source beside
the SHA-256 for Cartouche's IPAs, and in <name>.sig beside the file for the
others. Cartouche, Cartouche for Mac, its signer and the Installer check it
with the public half of the key, CARTOUCHE_UPDATE_KEY in
app/update-signing.env, before they take the file, and take a signature of
the backup key too, CARTOUCHE_UPDATE_BACKUP_KEY, whose private half is kept
away from GitHub until it replaces the key (decision 230).

The private half is the secret CARTOUCHE_UPDATE_SIGNING_KEY, the key's 32
bytes in base64, of the GitHub environment update-signing, which main alone
reaches. The workflows' signing jobs give it to this script's `sign`, which
signs with openssl and nothing installed, then checks each signature with
the public half the repository has: a secret that is not that key's other
half, be it the backup key's, stops the release before anything is
published.

usage: update_signing.py sign --out DIR FILE...       (key in CARTOUCHE_UPDATE_SIGNING_KEY)
       update_signing.py verify FILE [--signature FILE.sig] [--name NAME]
"""

from __future__ import annotations

import argparse
import base64
import binascii
import hashlib
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SETTINGS = ROOT / "app" / "update-signing.env"
SECRET = "CARTOUCHE_UPDATE_SIGNING_KEY"
KEY = "CARTOUCHE_UPDATE_KEY"
BACKUP_KEY = "CARTOUCHE_UPDATE_BACKUP_KEY"
HEADER = "Cartouche signed file 1"
NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,199}")
SHA256 = re.compile(r"[0-9a-f]{64}")
POLICIES = ("accept", "require")
# DER before the key's 32 bytes: PKCS#8 for the private half, SubjectPublicKeyInfo
# for the public one (RFC 8410), which openssl reads.
PRIVATE_PREFIX = bytes.fromhex("302e020100300506032b657004220420")
PUBLIC_PREFIX = bytes.fromhex("302a300506032b6570032100")


class SigningError(Exception):
    pass


def read_settings(path: Path = SETTINGS) -> dict[str, str]:
    settings = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            key, _, value = line.partition("=")
            settings[key.strip()] = value.strip()
    return settings


def decode(text: str, size: int, what: str) -> bytes:
    """TEXT in standard base64, SIZE bytes long."""
    try:
        data = base64.b64decode(text.strip(), validate=True)
    except (binascii.Error, ValueError) as exc:
        raise SigningError(f"{what} is not base64: {exc}") from None
    if len(data) != size:
        raise SigningError(f"{what} is {len(data)} bytes, not {size}")
    return data


def public_key(settings: dict[str, str] | None = None) -> bytes:
    """The public half of the key, CARTOUCHE_UPDATE_KEY."""
    settings = read_settings() if settings is None else settings
    text = settings.get(KEY, "")
    if not text:
        raise SigningError(f"app/update-signing.env has no {KEY}")
    return decode(text, 32, KEY)


def backup_key(settings: dict[str, str] | None = None) -> bytes | None:
    """The public half of the backup key, CARTOUCHE_UPDATE_BACKUP_KEY, if
    there is one."""
    settings = read_settings() if settings is None else settings
    text = settings.get(BACKUP_KEY, "")
    return decode(text, 32, BACKUP_KEY) if text else None


def public_keys(settings: dict[str, str] | None = None) -> list[bytes]:
    """The keys whose signature the copies take: the key, then the backup key."""
    settings = read_settings() if settings is None else settings
    backup = backup_key(settings)
    return [public_key(settings)] + ([backup] if backup else [])


def policy(settings: dict[str, str] | None = None) -> str:
    settings = read_settings() if settings is None else settings
    value = settings.get("CARTOUCHE_UPDATE_SIGNATURES", "")
    if value not in POLICIES:
        raise SigningError(f"CARTOUCHE_UPDATE_SIGNATURES is {value!r}, not one of {', '.join(POLICIES)}")
    return value


def message(name: str, sha256: str) -> bytes:
    """What the signature of the file published as NAME, of SHA256, signs."""
    if not NAME.fullmatch(name):
        raise SigningError(f"{name!r} is not a published file's name")
    if not SHA256.fullmatch(sha256):
        raise SigningError(f"{sha256!r} is not a SHA-256 in lowercase hexadecimal")
    return f"{HEADER}\n{name}\n{sha256}\n".encode("ascii")


def file_sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def _pem(kind: str, der: bytes) -> bytes:
    return (f"-----BEGIN {kind}-----\n".encode() + base64.encodebytes(der) + f"-----END {kind}-----\n".encode())


def _openssl(arguments: list[str]) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(["openssl", *arguments], capture_output=True, check=False)
    except FileNotFoundError:
        raise SigningError("openssl is not installed") from None


def sign(seed: bytes, data: bytes) -> bytes:
    """DATA signed with the private key whose 32 bytes are SEED."""
    if len(seed) != 32:
        raise SigningError("the private key is not 32 bytes")
    with tempfile.TemporaryDirectory() as folder:
        key, text, signature = Path(folder, "key.pem"), Path(folder, "message"), Path(folder, "signature")
        descriptor = os.open(key, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(descriptor, "wb") as handle:
            handle.write(_pem("PRIVATE KEY", PRIVATE_PREFIX + seed))
        text.write_bytes(data)
        done = _openssl(["pkeyutl", "-sign", "-inkey", str(key), "-rawin", "-in", str(text), "-out", str(signature)])
        key.unlink()
        if done.returncode != 0 or not signature.exists():
            raise SigningError("openssl could not sign: " + done.stderr.decode(errors="replace").strip()[-300:])
        result = signature.read_bytes()
    if len(result) != 64:
        raise SigningError(f"openssl gave a signature of {len(result)} bytes")
    return result


def verify(public: bytes, data: bytes, signature: bytes) -> bool:
    """Whether SIGNATURE is the signature of DATA by the key whose public half is PUBLIC."""
    if len(public) != 32 or len(signature) != 64:
        return False
    with tempfile.TemporaryDirectory() as folder:
        key, text, signed = Path(folder, "key.pem"), Path(folder, "message"), Path(folder, "signature")
        key.write_bytes(_pem("PUBLIC KEY", PUBLIC_PREFIX + public))
        text.write_bytes(data)
        signed.write_bytes(signature)
        done = _openssl(["pkeyutl", "-verify", "-pubin", "-inkey", str(key), "-rawin", "-in", str(text),
                         "-sigfile", str(signed)])
    if done.returncode not in (0, 1):
        raise SigningError("openssl could not check the signature: " + done.stderr.decode(errors="replace").strip()[-300:])
    return done.returncode == 0


def check(name: str, sha256: str, signature: str, public: bytes | list[bytes]) -> None:
    """Raises unless SIGNATURE, in base64, signs NAME and SHA256 with the key
    PUBLIC, or one of the keys PUBLIC."""
    keys = [public] if isinstance(public, bytes) else public
    data, signed = message(name, sha256), decode(signature, 64, f"the signature of {name}")
    if not any(verify(key, data, signed) for key in keys):
        raise SigningError(f"the signature of {name} is not the project's key's")


def signature_of(folder: Path, name: str, sha256: str, public: bytes | list[bytes]) -> str:
    """The signature of NAME that the signing job left in FOLDER, as NAME.sig, checked."""
    path = folder / f"{name}.sig"
    if not path.is_file():
        raise SigningError(f"no signature of {name} in {folder}")
    text = path.read_text(encoding="ascii").strip()
    check(name, sha256, text, public)
    return text


def sign_files(paths: list[Path], out: Path, seed_text: str, settings: dict[str, str] | None = None) -> list[Path]:
    """Writes OUT/<name>.sig for each file, signed by the key SEED_TEXT, and
    checked against the public half the repository has."""
    seed = decode(seed_text, 32, SECRET)
    public, backup = public_key(settings), backup_key(settings)
    out.mkdir(parents=True, exist_ok=True)
    written = []
    for path in paths:
        if path.name.endswith(".sig"):
            continue
        sha256 = file_sha256(path)
        signed = sign(seed, message(path.name, sha256))
        if not verify(public, message(path.name, sha256), signed):
            if backup and verify(backup, message(path.name, sha256), signed):
                # The backup signs a release only once it has become the key,
                # in app/update-signing.env (docs/update-signing.md#the-backup-key).
                raise SigningError(f"{SECRET} is the other half of {BACKUP_KEY}, which signs nothing until it is "
                                   f"{KEY} in app/update-signing.env: nothing was signed")
            raise SigningError(f"{SECRET} is not the other half of {KEY} in app/update-signing.env: "
                               "nothing was signed")
        target = out / f"{path.name}.sig"
        target.write_text(base64.b64encode(signed).decode("ascii") + "\n", encoding="ascii")
        written.append(target)
        print(f"{path.name}: SHA-256 {sha256}, signed")
    return written


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    signing = commands.add_parser("sign", help=f"sign each FILE into DIR/<name>.sig, with the key in {SECRET}")
    signing.add_argument("--out", type=Path, required=True)
    signing.add_argument("files", type=Path, nargs="+")
    checking = commands.add_parser("verify", help="check FILE against its signature, FILE.sig unless given")
    checking.add_argument("file", type=Path)
    checking.add_argument("--signature", type=Path)
    checking.add_argument("--name", help="the file's published name, when it was saved under another")
    checking.add_argument("--settings", type=Path, default=SETTINGS)
    args = parser.parse_args(argv)
    try:
        if args.command == "sign":
            seed_text = os.environ.get(SECRET, "")
            if not seed_text:
                raise SigningError(f"{SECRET} is empty: the job is not in the environment update-signing, "
                                   "or the environment has no such secret")
            sign_files(args.files, args.out, seed_text)
        else:
            name = args.name or args.file.name
            signature = (args.signature or args.file.with_name(args.file.name + ".sig")).read_text(encoding="ascii")
            check(name, file_sha256(args.file), signature, public_keys(read_settings(args.settings)))
            print(f"{name}: signed by the project's key")
    except (SigningError, OSError) as exc:
        print(f"update_signing: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
