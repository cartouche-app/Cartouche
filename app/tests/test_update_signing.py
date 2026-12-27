"""Checks app/scripts/update_signing.py, which signs the files a release
publishes and checks their signatures (docs/update-signing.md), against the
signatures every checker of the project agrees on,
app/update-signing-vectors.json, and the key the repository gives.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import base64
import contextlib
import io
import json
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "app" / "scripts"))

import update_signing  # noqa: E402

VECTORS = json.loads((ROOT / "app" / "update-signing-vectors.json").read_text(encoding="utf-8"))
# RFC 8032's first test key, whose public half the vectors give: never the project's.
TEST_SEED = bytes.fromhex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60")
TEST_SEED_TEXT = base64.b64encode(TEST_SEED).decode()
TEST_KEY = base64.b64decode(VECTORS["key"])
OTHER_SEED = bytes.fromhex("4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb")
# RFC 8032's third test key, whose public half the vectors give as the backup key.
BACKUP_SEED = bytes.fromhex("c5aa8df43f9f837bedb7442f31dcb7b166d38535076f094b85ce3a2e0b4458f7")
BACKUP_TEST_KEY = base64.b64decode(VECTORS["backupKey"])

needs_openssl = unittest.skipUnless(shutil.which("openssl"), "openssl is not installed")


def settings(key: bytes = TEST_KEY, policy: str = "accept", backup: bytes | None = None) -> dict[str, str]:
    given = {"CARTOUCHE_UPDATE_KEY": base64.b64encode(key).decode(), "CARTOUCHE_UPDATE_SIGNATURES": policy}
    if backup:
        given["CARTOUCHE_UPDATE_BACKUP_KEY"] = base64.b64encode(backup).decode()
    return given


def checks(case: dict, keys) -> bool:
    try:
        update_signing.check(case["name"], case["sha256"], case["signature"], keys)
        return True
    except update_signing.SigningError:
        return False


class MessageTests(unittest.TestCase):
    def test_the_message_is_the_one_every_checker_builds(self):
        given = VECTORS["message"]
        self.assertEqual(update_signing.message(given["name"], given["sha256"]), given["text"].encode("ascii"))

    def test_only_a_published_name_and_a_lowercase_sha256(self):
        sha = "a" * 64
        for name in ("", "../Cartouche.ipa", "Cartouche/0.19.0.ipa", "Cartouche 0.19.0.ipa", "Cartouche.ipa\n", ".hidden"):
            with self.subTest(name=name), self.assertRaises(update_signing.SigningError):
                update_signing.message(name, sha)
        for sha256 in ("", "A" * 64, "a" * 63, "g" * 64, "a" * 64 + "\n"):
            with self.subTest(sha256=sha256), self.assertRaises(update_signing.SigningError):
                update_signing.message("Cartouche-0.19.0.ipa", sha256)


@needs_openssl
class VectorTests(unittest.TestCase):
    def test_every_case_checks_as_the_vectors_say(self):
        for case in VECTORS["cases"]:
            with self.subTest(case["why"]):
                self.assertIs(checks(case, TEST_KEY), case["valid"])
                # The backup key takes nothing more.
                self.assertIs(checks(case, [TEST_KEY, BACKUP_TEST_KEY]), case["valid"])

    def test_a_signature_of_the_backup_key_is_taken_beside_the_key(self):
        for case in VECTORS["backupCases"]:
            with self.subTest(case["why"]):
                self.assertIs(checks(case, [TEST_KEY, BACKUP_TEST_KEY]), case["valid"])
                self.assertIs(checks(case, [BACKUP_TEST_KEY, TEST_KEY]), case["valid"])
                self.assertFalse(checks(case, TEST_KEY), "a copy without the backup key takes none")

    def test_openssl_signs_as_the_vectors_were_signed(self):
        # Ed25519 gives one signature for one key and one message.
        for seed, case in [(TEST_SEED, case) for case in VECTORS["cases"][:3]] + \
                          [(BACKUP_SEED, case) for case in VECTORS["backupCases"][:3]]:
            with self.subTest(case["name"]):
                signed = update_signing.sign(seed, update_signing.message(case["name"], case["sha256"]))
                self.assertEqual(base64.b64encode(signed).decode(), case["signature"])


@needs_openssl
class SignFilesTests(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)
        self.dmg = self.folder / "Cartouche-Builder-0.12.0.dmg"
        self.dmg.write_bytes(b"disk image" * 1000)
        self.sha = self.folder / "Cartouche-Builder-0.12.0.dmg.sha256"
        self.sha.write_text(update_signing.file_sha256(self.dmg) + "  Cartouche-Builder-0.12.0.dmg\n")

    def test_each_file_gets_its_signature_beside_its_name(self):
        out = self.folder / "signatures"
        with contextlib.redirect_stdout(io.StringIO()):
            written = update_signing.sign_files([self.dmg, self.sha], out, TEST_SEED_TEXT, settings())
        self.assertEqual(sorted(path.name for path in written),
                         ["Cartouche-Builder-0.12.0.dmg.sha256.sig", "Cartouche-Builder-0.12.0.dmg.sig"])
        signature = (out / "Cartouche-Builder-0.12.0.dmg.sig").read_text()
        update_signing.check(self.dmg.name, update_signing.file_sha256(self.dmg), signature, TEST_KEY)
        self.assertEqual(update_signing.signature_of(out, self.dmg.name, update_signing.file_sha256(self.dmg), TEST_KEY),
                         signature.strip())

    def test_a_secret_that_is_not_the_repositorys_key_signs_nothing(self):
        out = self.folder / "signatures"
        with self.assertRaisesRegex(update_signing.SigningError, "not the other half"):
            update_signing.sign_files([self.dmg], out, base64.b64encode(OTHER_SEED).decode(), settings())
        self.assertFalse(list(out.glob("*.sig")))

    def test_the_backup_key_signs_nothing_until_it_is_the_key(self):
        out = self.folder / "signatures"
        with self.assertRaisesRegex(update_signing.SigningError, "signs nothing until"):
            update_signing.sign_files([self.dmg], out, base64.b64encode(BACKUP_SEED).decode(),
                                      settings(backup=BACKUP_TEST_KEY))
        self.assertFalse(list(out.glob("*.sig")))
        # Once app/update-signing.env gives it as the key, it signs.
        with contextlib.redirect_stdout(io.StringIO()):
            written = update_signing.sign_files([self.dmg], out, base64.b64encode(BACKUP_SEED).decode(),
                                                settings(key=BACKUP_TEST_KEY))
        update_signing.check(self.dmg.name, update_signing.file_sha256(self.dmg), written[0].read_text(),
                             [TEST_KEY, BACKUP_TEST_KEY])

    def test_a_secret_that_is_not_a_key_signs_nothing(self):
        for text in ("", "not base64!", base64.b64encode(b"short").decode()):
            with self.subTest(text=text), self.assertRaises(update_signing.SigningError):
                update_signing.sign_files([self.dmg], self.folder / "out", text, settings())

    def test_signatures_are_never_signed_again(self):
        out = self.folder / "signatures"
        (self.folder / "old.sig").write_text("x")
        with contextlib.redirect_stdout(io.StringIO()):
            written = update_signing.sign_files([self.folder / "old.sig"], out, TEST_SEED_TEXT, settings())
        self.assertEqual(written, [])

    def test_the_command_reads_the_key_from_the_environment_alone(self):
        out = self.folder / "signatures"
        with mock.patch.dict(os.environ, {update_signing.SECRET: ""}), contextlib.redirect_stderr(io.StringIO()) as err:
            self.assertEqual(update_signing.main(["sign", "--out", str(out), str(self.dmg)]), 1)
        self.assertIn("environment update-signing", err.getvalue())

    def test_verify_says_whether_a_file_is_the_one_signed(self):
        env = self.folder / "update-signing.env"
        env.write_text("CARTOUCHE_UPDATE_KEY=" + VECTORS["key"] + "\nCARTOUCHE_UPDATE_SIGNATURES=accept\n")
        with contextlib.redirect_stdout(io.StringIO()):
            update_signing.sign_files([self.dmg], self.folder, TEST_SEED_TEXT, settings())
        with contextlib.redirect_stdout(io.StringIO()) as said:
            self.assertEqual(update_signing.main(["verify", str(self.dmg), "--settings", str(env)]), 0)
        self.assertIn("signed by the project's key", said.getvalue())
        self.dmg.write_bytes(b"another disk image")
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(update_signing.main(["verify", str(self.dmg), "--settings", str(env)]), 1)

    def test_verify_takes_the_backup_keys_signature_as_the_copies_do(self):
        env = self.folder / "update-signing.env"
        env.write_text("CARTOUCHE_UPDATE_KEY=" + VECTORS["key"] + "\nCARTOUCHE_UPDATE_BACKUP_KEY=" + VECTORS["backupKey"]
                       + "\nCARTOUCHE_UPDATE_SIGNATURES=require\n")
        with contextlib.redirect_stdout(io.StringIO()):
            update_signing.sign_files([self.dmg], self.folder, base64.b64encode(BACKUP_SEED).decode(),
                                      settings(key=BACKUP_TEST_KEY))
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(update_signing.main(["verify", str(self.dmg), "--settings", str(env)]), 0)
        env.write_text("CARTOUCHE_UPDATE_KEY=" + VECTORS["key"] + "\nCARTOUCHE_UPDATE_SIGNATURES=require\n")
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(update_signing.main(["verify", str(self.dmg), "--settings", str(env)]), 1)


class RepositoryKeyTests(unittest.TestCase):
    """The key and the rule the copies are built with."""

    def test_the_repository_gives_a_public_key(self):
        key = update_signing.public_key()
        self.assertEqual(len(key), 32)
        self.assertNotIn(key, (TEST_KEY, BACKUP_TEST_KEY), "the vectors' test keys are public: never the project's")

    def test_the_repository_gives_a_backup_key_of_its_own(self):
        backup = update_signing.backup_key()
        self.assertIsNotNone(backup, "app/update-signing.env gives CARTOUCHE_UPDATE_BACKUP_KEY")
        self.assertEqual(len(backup), 32)
        self.assertNotEqual(backup, update_signing.public_key(), "a backup that is the key backs nothing up")
        for public in (TEST_KEY, BACKUP_TEST_KEY):
            self.assertNotEqual(backup, public, "the vectors' test keys are public: never the project's")
        self.assertEqual(update_signing.public_keys(), [update_signing.public_key(), backup])

    def test_the_repository_says_what_to_do_without_a_signature(self):
        self.assertIn(update_signing.policy(), update_signing.POLICIES)


if __name__ == "__main__":
    unittest.main()
