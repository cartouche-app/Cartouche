"""A version of Cartouche given to a share of the iPhones, or withdrawn
(app/scripts/rollout.py, docs/decisions/204.md).

The Release workflow adds a version to the sources for every iPhone, or, in
doubt, for a share of them; a pull request raises it with rollout.py, or
withdraws the version from both sources. Cartouche takes a version only when its own number is
below its share (CartoucheReleaseTests.swift); the site publishes the source
for the player's own SideStore, which reads no share, without the versions
given to one.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import contextlib
import io
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "app" / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import rollout  # noqa: E402
from test_add_release import ReleaseFiles  # noqa: E402

BUNDLE_ID = "io.github.clabeuhtegrite.cartouche"


def source(*versions, **shares):
    return {"name": "Cartouche", "apps": [{"bundleIdentifier": BUNDLE_ID, "versions": [
        {"version": version, **({"rollout": shares[version.replace(".", "_")]} if version.replace(".", "_") in shares else {})}
        for version in versions]}]}


def listed(document):
    return [(one["version"], one.get("rollout")) for one in document["apps"][0]["versions"]]


class RolloutTest(unittest.TestCase):
    def test_a_share_is_given_raised_and_ended(self):
        document = source("0.20.0", "0.19.0")
        self.assertTrue(rollout.share(document, "0.20.0", 25))
        self.assertEqual(listed(document), [("0.20.0", 25), ("0.19.0", None)])
        self.assertTrue(rollout.share(document, "0.20.0", 0))
        self.assertEqual(listed(document), [("0.20.0", 0), ("0.19.0", None)])
        # At 100, every iPhone: no share left, as before shares.
        self.assertTrue(rollout.share(document, "0.20.0", 100))
        self.assertEqual(listed(document), [("0.20.0", None), ("0.19.0", None)])
        self.assertFalse(rollout.share(document, "0.21.0", 50))

    def test_a_share_is_a_whole_number_from_0_to_100(self):
        self.assertEqual([rollout.percent(text) for text in ("0", "25", "100")], [0, 25, 100])
        for text in ("-1", "101", "25.5", "half", ""):
            with self.subTest(text), self.assertRaises(rollout.RolloutError):
                rollout.percent(text)

    def test_a_withdrawn_version_leaves_the_source(self):
        document = source("0.20.0", "0.19.0", **{"0_20_0": 25})
        self.assertTrue(rollout.withdraw(document, "0.20.0"))
        self.assertEqual(listed(document), [("0.19.0", None)])
        self.assertFalse(rollout.withdraw(document, "0.20.0"))
        # A source keeps one version.
        with self.assertRaises(rollout.RolloutError):
            rollout.withdraw(document, "0.19.0")

    def test_the_players_sidestore_reads_no_version_given_to_a_share(self):
        document = source("0.20.0", "0.19.0", **{"0_20_0": 25})
        self.assertEqual(listed(rollout.published(document)), [("0.19.0", None)])
        # The repository's file keeps it.
        self.assertEqual(listed(document), [("0.20.0", 25), ("0.19.0", None)])
        self.assertEqual(rollout.published(source("0.20.0", "0.19.0")), source("0.20.0", "0.19.0"))

    def run_command(self, *arguments):
        said, errors = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(said), contextlib.redirect_stderr(errors):
            code = rollout.main([str(argument) for argument in arguments])
        return code, said.getvalue() + errors.getvalue()

    def test_the_command_changes_both_sources(self):
        with tempfile.TemporaryDirectory() as folder:
            main, player = Path(folder) / "source.json", Path(folder) / "player.json"
            rollout.write(main, source("0.20.0", "0.19.0", "0.15.0"))
            rollout.write(player, source("0.20.0", "0.19.0"))
            files = ["--source", main, "--player-source", player]
            self.assertEqual(self.run_command("share", "0.20.0", "50", *files)[0], 0)
            self.assertEqual(listed(rollout.read(main))[0], ("0.20.0", 50))
            self.assertEqual(listed(rollout.read(player))[0], ("0.20.0", 50))
            # A version the source for the player's SideStore never listed.
            before = player.read_text(encoding="utf-8")
            self.assertEqual(self.run_command("withdraw", "0.15.0", *files)[0], 0)
            self.assertEqual([one for one, _ in listed(rollout.read(main))], ["0.20.0", "0.19.0"])
            self.assertEqual(player.read_text(encoding="utf-8"), before)
            self.assertEqual(self.run_command("withdraw", "0.20.0", *files)[0], 0)
            self.assertEqual(listed(rollout.read(main)), [("0.19.0", None)])
            self.assertEqual(listed(rollout.read(player)), [("0.19.0", None)])
            # A version the source does not list, a share out of range:
            # nothing written.
            before = main.read_text(encoding="utf-8")
            for arguments in (("share", "0.21.0", "50"), ("share", "0.19.0", "150"), ("withdraw", "0.19.0")):
                code, said = self.run_command(*arguments, *files)
                self.assertEqual(code, 1, arguments)
                self.assertIn("rollout:", said)
            self.assertEqual(main.read_text(encoding="utf-8"), before)
            out = Path(folder) / "sidestore.json"
            rollout.write(player, source("0.20.0", "0.19.0", **{"0_20_0": 25}))
            self.assertEqual(self.run_command("published", player, out)[0], 0)
            self.assertEqual(listed(rollout.read(out)), [("0.19.0", None)])

    def test_the_repositorys_sources_give_shares_cartouche_reads(self):
        # Cartouche reads a share as a whole number: one of 100 is no share.
        for path in (rollout.SOURCE, rollout.PLAYER_SOURCE):
            for one in rollout.read(path)["apps"][0]["versions"]:
                if "rollout" in one:
                    with self.subTest(path=path.name, version=one["version"]):
                        self.assertIs(type(one["rollout"]), int)
                        self.assertIn(one["rollout"], range(0, 100))

    def test_the_release_workflow_gives_a_version_to_every_iphone_unless_chosen(self):
        workflow = (ROOT / ".github" / "workflows" / "release.yml").read_text(encoding="utf-8")
        field = re.search(r"^      rollout:\n(.*?)(?=^      \w|^\S)", workflow, re.M | re.S)
        self.assertIsNotNone(field, "the Release workflow asks for the first share")
        # Ad's choice: each version reaches every iPhone at once, as before;
        # a share is for a version in doubt (docs/decisions/204.md).
        self.assertIn('default: "100"', field.group(1))
        self.assertIn("type: choice", field.group(1))
        self.assertIn('options: ["100", "50", "25"]', field.group(1))
        self.assertIn("ROLLOUT: ${{ inputs.rollout }}", workflow)
        self.assertIn('--rollout "$ROLLOUT"', workflow)


class AddReleaseShareTest(ReleaseFiles, unittest.TestCase):
    def test_add_release_gives_the_version_to_its_share(self):
        added = self.add({"apps": []}, self.ipa("0.2.0"), "0.2.0", rollout=25)
        self.assertEqual(added["apps"][0]["versions"][0]["rollout"], 25)
        for share in (None, 100):
            added = self.add({"apps": []}, self.ipa("0.2.0"), "0.2.0", rollout=share)
            self.assertNotIn("rollout", added["apps"][0]["versions"][0])


if __name__ == "__main__":
    unittest.main()
