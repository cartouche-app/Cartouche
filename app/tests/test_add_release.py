"""Checks app/scripts/add_release.py, which adds a release of Cartouche to
the source its built-in SideStore reads (app/sidestore-source.json).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import base64
import contextlib
import hashlib
import io
import json
import plistlib
import shutil
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "app" / "scripts"))

import add_release  # noqa: E402
import own_certificate_ipa  # noqa: E402
import sidestore_ipa  # noqa: E402
import update_signing  # noqa: E402

BUNDLE_ID = "io.github.clabeuhtegrite.cartouche"
URL = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v{0}/Cartouche-{0}.ipa"
SOURCE = ROOT / "app" / "sidestore-source.json"
PLAYER_SOURCE = ROOT / "app" / "sidestore-player-source.json"
PLAYER_SOURCE_URL = "https://cartouche.cloud/sidestore.json"
PLAYER_SECOND_SOURCE_URL = "https://source.cartouche.cloud/sidestore.json"


def listed(source):
    """The versions of Cartouche a source lists, newest first."""
    return [release["version"] for app in source["apps"] for release in app.get("versions", [])]


def above(versions):
    """A version higher than every one given. The repository's source gains
    a version at each release, so the tests that read it never assume which."""
    major, minor, patch = max((add_release.parse_version(v) for v in versions), default=(0, 1, 0))
    return f"{major}.{minor}.{patch + 1}"


class ReleaseFiles:
    """IPAs as a release makes them, and their addition to a source."""

    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.made = 0

    def ipa(self, version="0.1.1", bundle_id=BUNDLE_ID, build=None, apps=1):
        self.made += 1
        path = Path(self.directory.name) / f"{self.made}" / f"Cartouche-{version}.ipa"
        path.parent.mkdir()
        info = {
            "CFBundleIdentifier": bundle_id,
            "CFBundleShortVersionString": version,
            "CFBundleVersion": build or version,
            "MinimumOSVersion": "15.0",
        }
        with zipfile.ZipFile(path, "w") as archive:
            for index in range(apps):
                archive.writestr(f"Payload/App{index}.app/Info.plist", plistlib.dumps(info))
            archive.writestr("Payload/App0.app/Frameworks/SideStoreApp.framework/Info.plist", plistlib.dumps({}))
        return path

    def add(self, source, ipa, version="0.1.1", **changes):
        arguments = dict(ipa=ipa, url=URL.format(version), notes="Fixes.\n",
                         date="2026-11-07T08:00:00Z", bundle_id=BUNDLE_ID, version=version)
        arguments.update(changes)
        return add_release.add_release(source, **arguments)


class AddReleaseTest(ReleaseFiles, unittest.TestCase):
    def test_the_repository_source_takes_a_release(self):
        source = json.loads(SOURCE.read_text(encoding="utf-8"))
        before = listed(source)
        released = above(before)
        ipa = self.ipa(released)
        app, = self.add(source, ipa, released)["apps"]
        self.assertEqual(app["bundleIdentifier"], BUNDLE_ID)
        version, *older = app["versions"]
        self.assertEqual([v["version"] for v in older], before[:add_release.KEPT_VERSIONS - 1])
        self.assertEqual(version["version"], released)
        self.assertEqual(version["downloadURL"], URL.format(released))
        self.assertEqual(version["size"], ipa.stat().st_size)
        self.assertEqual(version["sha256"], hashlib.sha256(ipa.read_bytes()).hexdigest())
        self.assertEqual(version["minOSVersion"], "15.0")
        self.assertEqual(version["localizedDescription"], "Fixes.")
        # Every key SideStore requires of an app and of a version.
        for key in ("name", "bundleIdentifier", "developerName", "localizedDescription", "iconURL"):
            self.assertTrue(app[key], key)
        for key in ("version", "date", "downloadURL", "size"):
            self.assertIn(key, version)

    def test_the_newest_release_comes_first(self):
        source = self.add({"apps": []}, self.ipa("0.1.1"), "0.1.1")
        source = self.add(source, self.ipa("0.2.0"), "0.2.0")
        self.assertEqual([v["version"] for v in source["apps"][0]["versions"]], ["0.2.0", "0.1.1"])

    def test_old_releases_are_dropped_after_ten(self):
        source = {"apps": []}
        for patch in range(12):
            version = f"0.1.{patch}"
            source = self.add(source, self.ipa(version), version)
        versions = [v["version"] for v in source["apps"][0]["versions"]]
        self.assertEqual(len(versions), add_release.KEPT_VERSIONS)
        self.assertEqual(versions[0], "0.1.11")

    def test_a_release_must_be_higher_than_the_ones_listed(self):
        source = self.add({"apps": []}, self.ipa("0.2.0"), "0.2.0")
        for version in ("0.2.0", "0.1.9"):
            with self.subTest(version=version), self.assertRaises(add_release.ReleaseError):
                self.add(json.loads(json.dumps(source)), self.ipa(version), version)

    def test_the_ipa_must_be_cartouche_at_the_released_version(self):
        cases = {
            "another app": dict(ipa=self.ipa(bundle_id="com.kdt.livecontainer")),
            "another version": dict(ipa=self.ipa("0.1.2")),
            "another build version": dict(ipa=self.ipa(build="3.8.11")),
            "two apps": dict(ipa=self.ipa(apps=2)),
            "a plain http address": dict(ipa=self.ipa(), url="http://example.com/Cartouche.ipa"),
            "a version SideStore cannot compare": dict(ipa=self.ipa("0.1"), version="0.1"),
        }
        for what, changes in cases.items():
            with self.subTest(what), self.assertRaises(add_release.ReleaseError):
                self.add({"apps": []}, **changes)

    def test_the_source_lists_nothing_but_cartouche(self):
        source = {"apps": [{"bundleIdentifier": "org.example.other", "versions": []}]}
        with self.assertRaises(add_release.ReleaseError):
            self.add(source, self.ipa())

    def test_the_command_writes_the_source(self):
        directory = Path(self.directory.name)
        source = directory / "source.json"
        source.write_text(SOURCE.read_text(encoding="utf-8"), encoding="utf-8")
        released = above(listed(json.loads(source.read_text(encoding="utf-8"))))
        config = directory / "config.env"
        config.write_text(f"CARTOUCHE_BUNDLE_ID={BUNDLE_ID}\nCARTOUCHE_VERSION={released}\n", encoding="utf-8")
        notes = directory / "notes.md"
        notes.write_text("Fixes.\n", encoding="utf-8")
        status = add_release.main([
            "--ipa", str(self.ipa(released)), "--url", URL.format(released), "--notes", str(notes),
            "--source", str(source), "--config", str(config),
        ])
        self.assertEqual(status, 0)
        written = json.loads(source.read_text(encoding="utf-8"))
        self.assertEqual(written["apps"][0]["versions"][0]["version"], released)
        self.assertEqual(written["name"], "Cartouche")


class OwnCertificateEntryTest(ReleaseFiles, unittest.TestCase):
    """The IPA a player signs with their own certificate, beside the one
    SideStore installs (app/scripts/own_certificate_ipa.py)."""

    OWN_URL = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v{0}/Cartouche-{0}-Own-Certificate.ipa"

    def own_ipa(self, version="0.1.1", **changes):
        """The IPA own_certificate_ipa.py makes of self.ipa(VERSION)."""
        release = self.ipa(version)
        # The script checks the build is Cartouche's, as package.sh makes it.
        with zipfile.ZipFile(release) as archive:
            names = archive.namelist()
            entries = {name: archive.read(name) for name in names}
        info_name = "Payload/App0.app/Info.plist"
        info = plistlib.loads(entries[info_name])
        info["CartoucheBundleIdentifier"] = BUNDLE_ID
        info.update(changes)
        entries[info_name] = plistlib.dumps({key: value for key, value in info.items() if value is not None})
        entries["Payload/App0.app/PlugIns/LiveProcess.appex/LiveProcess"] = b"liveprocess"
        with zipfile.ZipFile(release, "w") as archive:
            for name, data in entries.items():
                archive.writestr(name, data)
        out = release.with_name(f"Cartouche-{version}-Own-Certificate.ipa")
        own_certificate_ipa.make(release, out, BUNDLE_ID)
        return out

    def test_the_version_names_the_ipa_for_the_players_own_certificate(self):
        own = self.own_ipa("0.1.1")
        source = self.add({"apps": []}, self.ipa("0.1.1"), "0.1.1",
                          own_certificate_ipa=own, own_certificate_url=self.OWN_URL.format("0.1.1"))
        version, = source["apps"][0]["versions"]
        self.assertEqual(version["ownCertificateDownloadURL"], self.OWN_URL.format("0.1.1"))
        self.assertEqual(version["ownCertificateSize"], own.stat().st_size)
        self.assertEqual(version["ownCertificateSHA256"], hashlib.sha256(own.read_bytes()).hexdigest())
        # What SideStore installs stays the release's own IPA.
        self.assertEqual(version["downloadURL"], URL.format("0.1.1"))

    def test_without_it_the_version_names_none(self):
        version, = self.add({"apps": []}, self.ipa("0.1.1"), "0.1.1")["apps"][0]["versions"]
        self.assertFalse([key for key in version if key.startswith("ownCertificate")])

    def test_only_the_ipa_for_the_players_own_certificate_of_this_version_is_named(self):
        url = self.OWN_URL.format("0.1.1")
        cases = {
            "the file without its address": dict(own_certificate_ipa=self.own_ipa("0.1.1")),
            "the address without its file": dict(own_certificate_url=url),
            "an address that is not https": dict(own_certificate_ipa=self.own_ipa("0.1.1"),
                                                 own_certificate_url=url.replace("https", "http")),
            "another version's": dict(own_certificate_ipa=self.own_ipa("0.1.0"), own_certificate_url=url),
            "the release's own IPA": dict(own_certificate_ipa=self.ipa("0.1.1"), own_certificate_url=url),
            "one the Cartouche Installer signed": dict(
                own_certificate_ipa=self.signed_by_the_installer("0.1.1"), own_certificate_url=url),
        }
        for what, changes in cases.items():
            with self.subTest(what), self.assertRaises(add_release.ReleaseError):
                self.add({"apps": []}, self.ipa("0.1.1"), "0.1.1", **changes)

    def test_the_ipa_sidestore_installs_is_never_the_one_for_the_players_own_certificate(self):
        with self.assertRaises(add_release.ReleaseError):
            self.add({"apps": []}, self.own_ipa("0.1.1"), "0.1.1")

    def signed_by_the_installer(self, version):
        own = self.own_ipa(version)
        signed = own.with_name("signed-" + own.name)
        with zipfile.ZipFile(own) as source, zipfile.ZipFile(signed, "w") as target:
            for entry in source.infolist():
                data = source.read(entry)
                if entry.filename.endswith(".app/Info.plist"):
                    info = plistlib.loads(data)
                    info["CartoucheSigningHandoffKey"] = b"\x00" * 32
                    data = plistlib.dumps(info)
                target.writestr(entry, data)
        return signed

    def test_the_command_names_it(self):
        directory = Path(self.directory.name)
        source = directory / "own-source.json"
        source.write_text('{"apps": []}', encoding="utf-8")
        config = directory / "own-config.env"
        config.write_text(f"CARTOUCHE_BUNDLE_ID={BUNDLE_ID}\nCARTOUCHE_VERSION=0.1.1\n", encoding="utf-8")
        notes = directory / "own-notes.md"
        notes.write_text("Fixes.\n", encoding="utf-8")
        status = add_release.main([
            "--ipa", str(self.ipa("0.1.1")), "--url", URL.format("0.1.1"), "--notes", str(notes),
            "--own-certificate-ipa", str(self.own_ipa("0.1.1")),
            "--own-certificate-url", self.OWN_URL.format("0.1.1"),
            "--source", str(source), "--config", str(config),
        ])
        self.assertEqual(status, 0)
        version, = json.loads(source.read_text(encoding="utf-8"))["apps"][0]["versions"]
        self.assertEqual(version["ownCertificateDownloadURL"], self.OWN_URL.format("0.1.1"))



class SideStoreEntryTest(ReleaseFiles, unittest.TestCase):
    """The IPA a player installs with their own SideStore, in the source
    they add to it (app/scripts/sidestore_ipa.py, docs/decisions/147.md)."""

    SIDESTORE_URL = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v{0}/Cartouche-{0}-SideStore.ipa"

    def sidestore_ipa(self, version="0.1.1", source_url=PLAYER_SOURCE_URL, **changes):
        """An IPA laid out as sidestore_ipa.py leaves it."""
        release = self.ipa(version)
        with zipfile.ZipFile(release) as archive:
            entries = {name: archive.read(name) for name in archive.namelist()}
        info_name = "Payload/App0.app/Info.plist"
        info = plistlib.loads(entries[info_name])
        info.update({
            "CartoucheBundleIdentifier": BUNDLE_ID,
            "CartoucheSideStoreInstall": True,
            "CartoucheAppGroup": sidestore_ipa.GROUP,
            "ALTAppGroups": [sidestore_ipa.GROUP],
            "CartoucheSourceURL": source_url,
            "CartoucheSecondSourceURL": PLAYER_SECOND_SOURCE_URL,
        })
        info.update(changes)
        entries[info_name] = plistlib.dumps({key: value for key, value in info.items() if value is not None})
        out = release.with_name(f"Cartouche-{version}-SideStore.ipa")
        with zipfile.ZipFile(out, "w") as archive:
            for name, data in entries.items():
                archive.writestr(name, data)
        return out

    def add_sidestore(self, source, ipa, version="0.1.1", **changes):
        arguments = dict(ipa=ipa, url=self.SIDESTORE_URL.format(version), notes="Fixes.\n",
                         date="2026-11-07T08:00:00Z", bundle_id=BUNDLE_ID, version=version,
                         source_url=PLAYER_SOURCE_URL, second_source_url=PLAYER_SECOND_SOURCE_URL)
        arguments.update(changes)
        return add_release.add_sidestore_release(source, **arguments)

    def test_the_repository_source_for_sidestore_takes_a_release(self):
        source = json.loads(PLAYER_SOURCE.read_text(encoding="utf-8"))
        released = above(listed(source) + listed(json.loads(SOURCE.read_text(encoding="utf-8"))))
        ipa = self.sidestore_ipa(released)
        app, = self.add_sidestore(source, ipa, released)["apps"]
        self.assertEqual(app["bundleIdentifier"], BUNDLE_ID)
        version = app["versions"][0]
        self.assertEqual(version["downloadURL"], self.SIDESTORE_URL.format(released))
        self.assertEqual(version["size"], ipa.stat().st_size)
        self.assertEqual(version["sha256"], hashlib.sha256(ipa.read_bytes()).hexdigest())
        # SideStore reads neither IPA of the other source.
        self.assertFalse([key for key in version if key.startswith("ownCertificate")])
        self.assertNotEqual(source["identifier"], json.loads(SOURCE.read_text(encoding="utf-8"))["identifier"])

    def test_each_source_names_its_own_ipa(self):
        # The built-in SideStore's source never takes the IPA for the
        # player's SideStore, which carries another app group, nor the
        # other way round.
        with self.assertRaisesRegex(add_release.ReleaseError, "player's SideStore"):
            self.add({"apps": []}, self.sidestore_ipa("0.1.1"), "0.1.1")
        with self.assertRaisesRegex(add_release.ReleaseError, "CartoucheSideStoreInstall"):
            self.add_sidestore({"apps": []}, self.ipa("0.1.1"), "0.1.1")

    def test_only_the_ipa_for_the_players_sidestore_of_this_version_is_listed(self):
        cases = {
            "another version's": dict(ipa=self.sidestore_ipa("0.1.0")),
            "an address that is not https": dict(ipa=self.sidestore_ipa("0.1.1"),
                                                 url=self.SIDESTORE_URL.format("0.1.1").replace("https", "http")),
            "updates from another source": dict(ipa=self.sidestore_ipa(
                "0.1.1", source_url="https://raw.githubusercontent.com/clabeuhtegrite/Cartouche/main/app/sidestore-source.json")),
            "a second address that is another source's": dict(ipa=self.sidestore_ipa(
                "0.1.1", CartoucheSecondSourceURL="https://source.cartouche.cloud/updates.json")),
            "no second address": dict(ipa=self.sidestore_ipa("0.1.1", CartoucheSecondSourceURL=None)),
            "the built-in SideStore's own group": dict(ipa=self.sidestore_ipa(
                "0.1.1", CartoucheAppGroup="group.com.SideStore.SideStore",
                ALTAppGroups=["group.com.SideStore.SideStore"])),
            "another group in ALTAppGroups": dict(ipa=self.sidestore_ipa(
                "0.1.1", ALTAppGroups=[sidestore_ipa.GROUP, "group.com.SideStore.SideStore"])),
            "the mode of the player's own certificate": dict(ipa=self.sidestore_ipa(
                "0.1.1", CartoucheImportedSigning=True)),
        }
        for what, changes in cases.items():
            with self.subTest(what), self.assertRaises(add_release.ReleaseError):
                self.add_sidestore({"apps": []}, **{"ipa": None, **changes})

    def test_the_command_writes_both_sources_or_neither(self):
        directory = Path(self.directory.name)
        source = directory / "both-source.json"
        player = directory / "both-player-source.json"
        source.write_text('{"apps": []}', encoding="utf-8")
        player.write_text('{"name": "Cartouche for SideStore", "apps": []}', encoding="utf-8")
        config = directory / "both-config.env"
        config.write_text(f"CARTOUCHE_BUNDLE_ID={BUNDLE_ID}\nCARTOUCHE_VERSION=0.1.1\n"
                          f"CARTOUCHE_PLAYER_SIDESTORE_SOURCE_URL={PLAYER_SOURCE_URL}\n"
                          f"CARTOUCHE_PLAYER_SIDESTORE_SECOND_SOURCE_URL={PLAYER_SECOND_SOURCE_URL}\n", encoding="utf-8")
        notes = directory / "both-notes.md"
        notes.write_text("Fixes.\n", encoding="utf-8")
        common = ["--ipa", str(self.ipa("0.1.1")), "--url", URL.format("0.1.1"), "--notes", str(notes),
                  "--source", str(source), "--player-source", str(player), "--config", str(config)]
        # A refused IPA for the player's SideStore leaves both as they were.
        self.assertEqual(add_release.main(common + ["--sidestore-ipa", str(self.ipa("0.1.1")),
                                                    "--sidestore-url", self.SIDESTORE_URL.format("0.1.1")]), 1)
        self.assertEqual(json.loads(source.read_text(encoding="utf-8")), {"apps": []})
        self.assertEqual(add_release.main(common + ["--sidestore-ipa", str(self.sidestore_ipa("0.1.1"))]), 1)
        status = add_release.main(common + ["--sidestore-ipa", str(self.sidestore_ipa("0.1.1")),
                                            "--sidestore-url", self.SIDESTORE_URL.format("0.1.1")])
        self.assertEqual(status, 0)
        version, = json.loads(source.read_text(encoding="utf-8"))["apps"][0]["versions"]
        self.assertEqual(version["downloadURL"], URL.format("0.1.1"))
        written = json.loads(player.read_text(encoding="utf-8"))
        self.assertEqual(written["name"], "Cartouche for SideStore")
        player_version, = written["apps"][0]["versions"]
        self.assertEqual(player_version["downloadURL"], self.SIDESTORE_URL.format("0.1.1"))
        self.assertEqual(player_version["version"], "0.1.1")


if __name__ == "__main__":
    unittest.main()


TEST_SEED = bytes.fromhex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60")
OTHER_SEED = bytes.fromhex("4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb")


@unittest.skipUnless(shutil.which("openssl"), "openssl is not installed")
class SignedEntryTest(ReleaseFiles, unittest.TestCase):
    """Each IPA's signature, which the Release workflow's signing job left
    as <published name>.sig, in the entry beside its SHA-256
    (app/scripts/update_signing.py, docs/update-signing.md)."""

    OWN_URL = OwnCertificateEntryTest.OWN_URL
    SIDESTORE_URL = SideStoreEntryTest.SIDESTORE_URL
    own_ipa = OwnCertificateEntryTest.own_ipa
    sidestore_ipa = SideStoreEntryTest.sidestore_ipa
    add_sidestore = SideStoreEntryTest.add_sidestore

    def setUp(self):
        super().setUp()
        self.folder = Path(self.directory.name) / "signatures"
        self.folder.mkdir()
        self.key = base64.b64decode(json.loads((ROOT / "app" / "update-signing-vectors.json").read_text())["key"])

    def sign(self, ipa, name, seed=TEST_SEED):
        message = update_signing.message(name, hashlib.sha256(ipa.read_bytes()).hexdigest())
        text = base64.b64encode(update_signing.sign(seed, message)).decode()
        (self.folder / f"{name}.sig").write_text(text + "\n")
        return text

    def test_every_ipa_carries_its_signature(self):
        ipa, own, store = self.ipa("0.1.1"), self.own_ipa("0.1.1"), self.sidestore_ipa("0.1.1")
        signature = self.sign(ipa, "Cartouche-0.1.1.ipa")
        own_signature = self.sign(own, "Cartouche-0.1.1-Own-Certificate.ipa")
        store_signature = self.sign(store, "Cartouche-0.1.1-SideStore.ipa")
        version, = self.add({"apps": []}, ipa, "0.1.1", own_certificate_ipa=own,
                            own_certificate_url=self.OWN_URL.format("0.1.1"),
                            signatures=(self.folder, self.key))["apps"][0]["versions"]
        self.assertEqual(version["signature"], signature)
        self.assertEqual(version["ownCertificateSignature"], own_signature)
        player, = self.add_sidestore({"apps": []}, store, "0.1.1",
                                     signatures=(self.folder, self.key))["apps"][0]["versions"]
        self.assertEqual(player["signature"], store_signature)
        self.assertNotIn("ownCertificateSignature", player)

    def test_without_signatures_an_entry_has_none(self):
        version, = self.add({"apps": []}, self.ipa("0.1.1"), "0.1.1")["apps"][0]["versions"]
        self.assertNotIn("signature", version)

    def test_only_the_signature_of_this_very_ipa_by_the_repositorys_key(self):
        ipa = self.ipa("0.1.1")
        cases = {
            "no signature": lambda: None,
            "another key's": lambda: self.sign(ipa, "Cartouche-0.1.1.ipa", OTHER_SEED),
            "another version's": lambda: (self.folder / "Cartouche-0.1.1.ipa.sig").write_text(
                self.sign(ipa, "Cartouche-0.1.0.ipa")),
            "another file's": lambda: self.sign(self.ipa("0.1.1"), "Cartouche-0.1.1.ipa") and ipa.write_bytes(
                ipa.read_bytes() + b"\0"),
        }
        for what, prepare in cases.items():
            with self.subTest(what):
                for old in self.folder.glob("*.sig"):
                    old.unlink()
                prepare()
                with self.assertRaises(add_release.ReleaseError):
                    self.add({"apps": []}, ipa, "0.1.1", signatures=(self.folder, self.key))

    def test_an_ipa_published_under_another_name_than_its_signature_signs(self):
        ipa = self.ipa("0.1.1")
        self.sign(ipa, "Cartouche-0.1.1.ipa")
        url = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.1.1/Cartouche.ipa"
        with self.assertRaisesRegex(add_release.ReleaseError, "the name its signature signs"):
            self.add({"apps": []}, ipa, "0.1.1", url=url, signatures=(self.folder, self.key))

    def test_the_command_signs_both_sources(self):
        directory = Path(self.directory.name)
        source, player = directory / "signed-source.json", directory / "signed-player.json"
        source.write_text('{"apps": []}', encoding="utf-8")
        player.write_text('{"apps": []}', encoding="utf-8")
        config = directory / "signed-config.env"
        config.write_text(f"CARTOUCHE_BUNDLE_ID={BUNDLE_ID}\nCARTOUCHE_VERSION=0.1.1\n"
                          f"CARTOUCHE_PLAYER_SIDESTORE_SOURCE_URL={PLAYER_SOURCE_URL}\n"
                          f"CARTOUCHE_PLAYER_SIDESTORE_SECOND_SOURCE_URL={PLAYER_SECOND_SOURCE_URL}\n", encoding="utf-8")
        settings = directory / "update-signing.env"
        settings.write_text("CARTOUCHE_UPDATE_KEY=" + base64.b64encode(self.key).decode() + "\n")
        notes = directory / "signed-notes.md"
        notes.write_text("Fixes.\n", encoding="utf-8")
        ipa, store = self.ipa("0.1.1"), self.sidestore_ipa("0.1.1")
        self.sign(ipa, "Cartouche-0.1.1.ipa")
        command = ["--ipa", str(ipa), "--url", URL.format("0.1.1"), "--notes", str(notes),
                   "--sidestore-ipa", str(store), "--sidestore-url", self.SIDESTORE_URL.format("0.1.1"),
                   "--source", str(source), "--player-source", str(player), "--config", str(config),
                   "--signatures", str(self.folder), "--signing-settings", str(settings)]
        # The IPA for the player's SideStore has no signature yet: neither source changes.
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(add_release.main(command), 1)
        self.assertEqual(json.loads(source.read_text(encoding="utf-8")), {"apps": []})
        self.sign(store, "Cartouche-0.1.1-SideStore.ipa")
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(add_release.main(command), 0)
        self.assertIn("signature", json.loads(source.read_text(encoding="utf-8"))["apps"][0]["versions"][0])
        self.assertIn("signature", json.loads(player.read_text(encoding="utf-8"))["apps"][0]["versions"][0])
