"""The commits of nxnative that crash a game as it starts (crashing.py): the
project's list of them, what it says of a commit, what the plan makes of it,
and the batches that build a game from an older commit."""

import json
import os
import plistlib
import sys
import threading
import time
import unittest
from dataclasses import replace
from datetime import datetime, timedelta
from pathlib import Path
from unittest import mock

from cartouche_builder import api, batch, batch_room, build_for, crashing, fallback, macapps
from cartouche_builder import queue as queues
from cartouche_builder import status as statuses
from cartouche_builder.crashing import Crashing, Span
from cartouche_builder.engine import Engine, EngineError
from cartouche_builder.paths import Paths
from cartouche_builder.state import attempt_now

from support import HOLLOW, MKW, ODYSSEY, Home, commit, git, make_dump, make_engine_remote, make_ipa, out_of_reach
from test_batch import NAMES, PYTHON, BatchHome
from test_engine_planner import PlanHome

A, B, C = "a" * 40, "b" * 40, "c" * 40


def listing(*spans: dict) -> dict:
    """crashing.json as telemetry/crashing.py writes it."""
    return {"schema": 1, "spans": list(spans)}


def span(title_id: str, since: str, mended: str | None = None, **good: str) -> dict:
    """A span of the list: GOOD by engine, "no_bc" for the fork's."""
    return {"games": [{"titleId": title_id, "name": "A game"}], "since": since, "mended": mended,
            "good": {{"no_bc": "nxnative-nobc"}.get(engine, engine): sha for engine, sha in good.items()}}


class Listed(Home):
    """The list: read with nxnative's newest commit, kept in the builder's folder."""

    def setUp(self):
        super().setUp()
        self.paths = Paths.default()
        self.published = self.tmp / "published.json"
        os.environ[crashing.ADDRESS] = self.published.as_uri()

    def publish(self, *spans: dict) -> None:
        self.published.write_text(json.dumps(listing(*spans)), encoding="utf-8")

    def test_the_projects_list(self):
        """Where the workflow Crashing versions puts it, on nxnative's page's branch."""
        workflow = (Path(__file__).resolve().parents[2] / ".github/workflows/crashing.yml").read_text(encoding="utf-8")
        self.assertIn("nxnative-measurements", workflow)
        self.assertIn("crashing.json", workflow)
        self.assertEqual(crashing.LIST, "https://raw.githubusercontent.com/cartouche-app/Cartouche/refs/heads/nxnative-measurements/crashing.json")

    def test_read_and_kept(self):
        self.publish(span(MKW, A, B, nxnative=C))
        crashing.refresh(self.paths)
        self.assertEqual(crashing.load(self.paths), {MKW: [Span(A, B, {"nxnative": C})]})
        # Out of reach, or not the list: the one read before stays.
        for text in ("not JSON", "[]", json.dumps({"schema": 2, "spans": []}), json.dumps({"schema": 1})):
            self.published.write_text(text)
            crashing.refresh(self.paths)
            self.assertEqual(list(crashing.load(self.paths)), [MKW], text)
        self.published.unlink()
        crashing.refresh(self.paths)
        self.assertEqual(list(crashing.load(self.paths)), [MKW])
        # A crash that left the list is known no more.
        self.publish()
        crashing.refresh(self.paths)
        self.assertEqual(crashing.load(self.paths), {})
        # A Mac without curl, or one that hangs, builds all the same.
        with mock.patch.object(crashing.subprocess, "run", side_effect=FileNotFoundError("curl")):
            crashing.refresh(self.paths)
        with mock.patch.object(crashing.subprocess, "run", side_effect=crashing.subprocess.TimeoutExpired("curl", 30)):
            crashing.refresh(self.paths)

    def test_a_week_at_most(self):
        self.publish(span(MKW, A))
        crashing.refresh(self.paths)
        days = lambda count: time.time() - count * 86400
        os.utime(self.paths.crashing, (days(6.9), days(6.9)))
        self.assertEqual(list(crashing.load(self.paths)), [MKW])
        os.utime(self.paths.crashing, (days(7.1), days(7.1)))
        self.assertEqual(crashing.load(self.paths), {})

    def test_not_asked_of_the_network_by_the_tests(self):
        os.environ[crashing.ADDRESS] = ""
        with mock.patch.object(crashing.subprocess, "run", side_effect=AssertionError("asked")):
            crashing.refresh(self.paths)
        self.assertFalse(self.paths.crashing.exists())
        self.assertEqual(crashing.load(self.paths), {})

    def test_what_is_not_a_commit_or_a_game_is_left_out(self):
        """git gets the commits as arguments: nothing else ever does."""
        odd = [None, "a span", {}, span(MKW, "--upload-pack=touch"), span(MKW, A[:12]), span(MKW, A.upper()), span(MKW, A, "main"), span("--all", A), span("0100", A),
               {"games": MKW, "since": A}, {"games": [None, {"titleId": 4}], "since": A}]
        self.assertEqual(crashing.parse(listing(*odd)), {})
        lower = span(HOLLOW.lower(), A, nxnative="main", no_bc=B)
        self.assertNotEqual(HOLLOW.lower(), HOLLOW)
        self.assertEqual(crashing.parse(listing(*odd, lower, span(HOLLOW, C) | {"good": "none"})), {HOLLOW: [Span(A, None, {"nxnative-nobc": B}), Span(C, None, {})]})


class Commits(Home):
    """What the list says of a commit, by nxnative's history."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        self.first = git(self.remote, "rev-parse", "HEAD")
        self.good, self.since, self.between, self.mended, self.after = (
            commit(self.remote, text, {"dm/x.c": text}) for text in ("Faster pools", "Pools again", "Smoother sound", "Pools as they were", "New menus"))
        self.engine = Engine(self.tmp / "engine", str(self.remote), "main")
        self.engine.update()

    def crashing(self, *spans: Span, kind: str = "nxnative") -> Crashing:
        return Crashing(self.engine, {MKW: list(spans)}, kind)

    def crashed(self, found: Crashing, title_id: str = MKW) -> list[bool]:
        return [found.crashes(title_id, sha) for sha in (self.first, self.good, self.since, self.between, self.mended, self.after)]

    def test_from_a_commit_on_until_the_one_that_mended_it(self):
        self.assertEqual(self.crashed(self.crashing(Span(self.since, self.mended))), [False, False, True, True, False, False])
        self.assertEqual(self.crashed(self.crashing(Span(self.since))), [False, False, True, True, True, True])
        # Another game, or none: nothing, and nothing asked of git.
        self.assertEqual(self.crashed(self.crashing(Span(self.since)), ODYSSEY), [False] * 6)
        with mock.patch.object(Engine, "git", side_effect=AssertionError("asked")):
            self.assertFalse(self.crashing(Span(self.since)).crashes(ODYSSEY, self.after))
        # As an IPA says its commit; one the checkout does not have; none.
        found = self.crashing(Span(self.since))
        self.assertTrue(found.crashes(MKW, self.since[:12]))
        self.assertTrue(found.crashes(MKW, self.since[:12] + "+dirty"))
        self.assertFalse(found.crashes(MKW, "0123456789ab"))
        self.assertFalse(found.crashes(MKW, ""))
        self.assertFalse(found.crashes(MKW, None))
        # Twice: one crash mended, another since.
        self.assertEqual(self.crashed(self.crashing(Span(self.good, self.since), Span(self.mended))), [False, True, False, False, True, True])

    def test_a_commit_the_checkout_does_not_have(self):
        self.assertEqual(self.crashed(self.crashing(Span(A))), [False] * 6)
        # Mended by a commit that did not reach the checkout: not mended here.
        self.assertEqual(self.crashed(self.crashing(Span(self.since, A))), [False, False, True, True, True, True])

    def test_nor_is_it_fetched(self):
        """A partial clone, as the builder's, asks its remote for a commit git
        is asked about and it does not have: with all that comes before it,
        each time the library is read, and for nothing."""
        for setting in ("uploadpack.allowFilter", "uploadpack.allowAnySHA1InWant"):
            git(self.remote, "config", setting, "true")
        self.enterContext(mock.patch.dict(os.environ, GIT_ALLOW_PROTOCOL="file"))
        self.engine = Engine(self.tmp / "partial", self.remote.as_uri(), "main")
        self.engine.update()
        git(self.remote, "checkout", "--quiet", "-b", "elsewhere")
        elsewhere = commit(self.remote, "The fork's own pools", {"dm/x.c": "x"})
        found = self.crashing(Span(self.since, elsewhere, {"nxnative": elsewhere}))
        self.assertEqual((self.crashed(found), found.older(MKW, self.after)), ([False, False, True, True, True, True], ""))
        self.assertNotIn(elsewhere, self.engine.git("cat-file", "--batch-all-objects", "--batch-check=%(objectname)"))

    def test_the_last_commit_that_runs_it(self):
        found = self.crashing(Span(self.since, None, {"nxnative": self.first}))
        self.assertEqual(found.older(MKW, self.after), self.first)
        # Its build's own commit when it is newer, and runs it.
        self.assertEqual(found.older(MKW, self.after, self.good[:12]), self.good)
        self.assertEqual(found.older(MKW, self.after, self.between), self.first)
        self.assertEqual(self.crashing(Span(self.since, None, {"nxnative": self.good})).older(MKW, self.after, self.first), self.good)
        self.assertEqual(self.crashing(Span(self.since)).older(MKW, self.after, self.good), self.good)
        self.assertEqual(self.crashing(Span(self.since)).older(MKW, self.after, "0123456789ab"), "")
        self.assertEqual(self.crashing(Span(self.since)).older(MKW, self.after), "")
        # Of the history of the commit the batch builds from alone.
        self.assertEqual(self.crashing(Span(self.since, self.mended, {"nxnative": self.after})).older(MKW, self.between), "")
        # One that another crash of the list is about does not run it.
        self.assertEqual(self.crashing(Span(self.good, self.since, {"nxnative": self.first}), Span(self.mended, None, {"nxnative": self.good})).older(MKW, self.after), self.first)
        # The commit the batch builds from runs it: a build comes from there.
        self.assertEqual(found.older(MKW, self.good), "")
        self.assertEqual(found.older(ODYSSEY, self.after), "")
        self.assertEqual(found.older(MKW, None), "")

    def test_each_nxnative_its_own(self):
        good = {"nxnative": self.good, "nxnative-nobc": self.first}
        self.assertEqual(self.crashing(Span(self.since, None, good), kind="no-bc").older(MKW, self.after), self.first)
        # Another repository or branch the player chose: theirs to judge.
        found = self.crashing(Span(self.since, None, good), kind="custom")
        self.assertEqual((self.crashed(found), found.told(MKW, self.after, self.after, self.after)), ([False] * 6, None))

    def test_what_the_app_says(self):
        found = self.crashing(Span(self.since, self.mended))
        self.assertIsNone(found.told(MKW, self.good[:12], self.good[:12], self.after))
        self.assertIsNone(found.told(ODYSSEY, self.between, self.between, self.between))
        self.assertIsNone(found.told(MKW, None, None, None))
        self.assertEqual(found.told(MKW, self.between, self.good, self.after), {"ipa": True, "mac": False, "newest": False, "older": ""})
        self.assertEqual(found.told(MKW, None, self.between, self.after), {"ipa": False, "mac": True, "newest": False, "older": ""})
        self.assertEqual(found.told(MKW, self.good, None, self.between, self.good), {"ipa": False, "mac": False, "newest": True, "older": self.good[:12]})


class Planning(PlanHome):
    """What the plan makes of the list (planner._spare)."""

    def commits(self, *subjects: str) -> list[str]:
        """Commits of nxnative's, about no game but by their words, the checkout at the last."""
        made = [commit(self.remote, subject, {f"dm/{subject}.c": "x"}) for subject in subjects]
        self.engine.update()
        return made

    def planned(self, *spans: Span, kind: str = "nxnative", **more):
        return self.make_plan(crashing=Crashing(self.engine, {MKW: list(spans)}, kind), **more)[MKW]

    def told(self, crashes: bool, newest: bool, older: str = "") -> dict:
        """What the app says of it, its Mac app built with its IPA."""
        return {"ipa": crashes, "mac": crashes and self.mac, "newest": newest, "older": older[:12]}

    def test_built_from_a_commit_that_crashes_it(self):
        since, mended = self.commits("Pools again", "Pools as they were")
        # Built an hour ago, and shared changes left out: it waits for neither.
        self.config.engine_policy = "never"
        self.built_now(MKW, commit_sha=since)
        self.assertEqual(self.make_plan()[MKW].build, False)
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["crashing"], ""))
        self.assertEqual(entry.detail, "Crashes as it starts with the nxnative it was built from: built again from one that runs it")
        self.assertEqual(entry.crashing, self.told(True, False))
        # With what nxnative changed for it since, and once at each commit.
        head, = self.commits("Mario Kart World's menus")
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.reasons, [c.sha for c in entry.impact.named]), (["crashing", "named"], [head]))
        self.store.failed(MKW, attempt_now(head[:12], "failed", "the build failed", "", "", ""))
        self.assertEqual(self.planned(Span(since, mended)).reasons, ["failed_here"])
        # Built from the newest, it is up to date.
        self.built_now(MKW)
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.reasons, entry.crashing), (["up_to_date"], None))

    def test_the_newest_crashes_it_too(self):
        good, since, head = self.commits("Smoother sound", "Pools again", "Mario Kart World's menus")
        self.built_now(MKW, days_ago=8, commit_sha=since)
        # From the last commit the players played it well from, and not for
        # what the newest changes for it.
        entry = self.planned(Span(since, None, {"nxnative": good}))
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["crashing"], good))
        self.assertIn(f"nxnative {head[:12]} crashes it as it starts: built from {good[:12]}, the last known to run it", entry.detail)
        self.assertEqual(entry.crashing, self.told(True, True, good))
        # None is known: planned as any other, since a fix may be among the
        # commits since before the list knows of it.
        entry = self.planned(Span(since))
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["named"], ""))
        self.assertEqual(entry.crashing, self.told(True, True))
        self.built_now(MKW)
        entry = self.planned(Span(since))
        self.assertEqual((entry.build, entry.older), (False, ""))
        self.assertEqual(entry.crashing, self.told(True, True))

    def test_the_newest_crashes_it_and_its_build_does_not(self):
        good, own, since, head = self.commits("Smoother sound", "Faster pools", "Pools again", "Mario Kart World's menus")
        self.built_now(MKW, days_ago=30, commit_sha=own, toolchain="Xcode 27.2")
        listed = Span(since, None, {"nxnative": good})
        # It stays as it is, whatever nxnative changed, even for it, and
        # whatever Apple's tools are now.
        self.assertEqual(self.make_plan(toolchain="Xcode 27.3")[MKW].reasons, ["toolchain", "named"])
        entry = self.planned(listed, toolchain="Xcode 27.3")
        self.assertEqual((entry.build, entry.reasons, entry.older), (False, ["up_to_date"], own))
        self.assertEqual(entry.detail, f"Up to date: nxnative {head[:12]}, its newest commit, crashes it as it starts, so it stays as it is until nxnative mends it")
        self.assertEqual(entry.crashing, self.told(False, True, own))
        # Asked for, its files changed, or its IPA gone: from its own commit,
        # newer than the last the players played it well from.
        entry = self.planned(listed, force={MKW}, toolchain="Xcode 27.3")
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["forced"], own))
        (self.sources / "Mario Kart World" / "base" / "romfs" / "update.bin").write_bytes(b"an update")
        entry = self.planned(listed)
        self.assertEqual((entry.reasons, entry.older, entry.crashing["older"]), (["source"], own, own[:12]))
        self.assertTrue(entry.detail.endswith(f"; nxnative {head[:12]} crashes it as it starts: built from {own[:12]}, the last known to run it"), entry.detail)
        # From the players' when it is the newer one.
        self.assertEqual(self.planned(Span(since, None, {"nxnative": own})).older, own)
        self.built_now(MKW, commit_sha=good)
        for ipa in self.games.glob("*.ipa"):
            ipa.unlink()
        entry = self.planned(Span(since, None, {"nxnative": own}))
        self.assertEqual((entry.reasons, entry.older), (["missing"], own))
        # Mended: planned as any other again.
        mended, = self.commits("Pools as they were")
        entry = self.planned(replace(listed, mended=mended))
        self.assertEqual((entry.reasons, entry.older, entry.crashing), (["missing", "named"], "", None))

    def test_never_built(self):
        good, since = self.commits("Smoother sound", "Pools again")
        entry = self.planned(Span(since, None, {"nxnative": good}))
        self.assertEqual((entry.reasons, entry.older, entry.crashing), (["new"], good, self.told(False, True, good)))
        entry = self.planned(Span(since))
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["new"], ""))
        self.assertEqual(entry.crashing, self.told(False, True))

    def test_an_ipa_of_a_commit_the_branch_does_not_have(self):
        good, since = self.commits("Smoother sound", "Pools again")
        self.built_now(MKW, commit_sha="0123456789ab")
        listed = Span(since, None, {"nxnative": good})
        self.assertEqual(self.make_plan()[MKW].reasons, ["unknown_base"])
        self.assertEqual((self.planned(listed).build, self.planned(listed).reasons), (False, ["up_to_date"]))
        entry = self.planned(listed, force={MKW})
        self.assertEqual((entry.reasons, entry.older), (["forced"], good))

    def test_an_ipa_of_another_nxnative(self):
        """An iPhone without BC paired since: its own commit is of the
        nxnative that does not run there."""
        good, own, since = self.commits("Smoother sound", "Faster pools", "Pools again")
        self.built_now(MKW, commit_sha=own)
        self.store.built(MKW, replace(self.store.get(MKW).build, engine="https://github.com/seedds/nxnative#main"))
        fork = {"kind": "no-bc", "source": "https://github.com/someone/nxnative#no-bc"}
        entry = self.planned(Span(since, None, {"nxnative": own, "nxnative-nobc": good}), **fork)
        self.assertEqual((entry.reasons, entry.older), (["engine"], good))
        entry = self.planned(Span(since, None, {"nxnative": own}), **fork)
        self.assertEqual((entry.build, entry.reasons[0], entry.older), (True, "engine", ""))

    def test_an_ipa_made_in_terminal_on_its_way_to_the_games_folder(self):
        """nxnative's own commands built it beside its files (handmade.py):
        it is the game the player has, until it is taken in and after."""
        since, mended = self.commits("Pools again", "Pools as they were")
        self.built_now(MKW, 1)
        make_ipa(self.sources / "Mario Kart World" / "MarioKartWorld.ipa", {"DMTitleID": MKW, "DMCommit": since[:12]}, time.localtime()[:6])
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.handmade.due, entry.reasons), ({"ipa"}, ["crashing"]))
        self.assertEqual(entry.crashing, {"ipa": True, "mac": False, "newest": False, "older": ""})

    def test_the_older_commit_does_not_build_it(self):
        good, since = self.commits("Smoother sound", "Pools again")
        listed = Span(since, None, {"nxnative": good})
        self.built_now(MKW, commit_sha=since)
        # Tried again from it once its files, the commit or the list changes.
        self.store.failed(MKW, attempt_now(good[:12], "failed", "the build failed", "", "", ""))
        entry = self.planned(listed)
        self.assertEqual((entry.build, entry.reasons, entry.crashing), (False, ["failed_here"], self.told(True, True, good)))
        mended, = self.commits("Pools as they were")
        self.assertEqual(self.planned(replace(listed, mended=mended)).reasons, ["crashing"])

    def test_the_builder_held_on_a_commit_that_does_not_crash_it(self):
        """The newest commit does not build, and the builder stays on one older
        than the game's build (fallback.py)."""
        good, since = self.commits("Smoother sound", "Pools again")
        self.built_now(MKW, commit_sha=since)
        self.engine.move(good)
        entry = self.planned(Span(since))
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["crashing"], ""))
        # On one that crashes it, the game built from a newer one stays.
        mended, = self.commits("Pools as they were")
        self.built_now(MKW)
        self.engine.move(since)
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.build, entry.reasons, entry.crashing), (False, ["up_to_date"], self.told(False, True)))

    def test_a_game_left_out_says_it_all_the_same(self):
        good, since, mended = self.commits("Smoother sound", "Pools again", "Pools as they were")
        self.built_now(MKW, commit_sha=since)
        self.config.skip = [MKW]
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.build, entry.reasons, entry.crashing), (False, ["not_selected"], self.told(True, False)))
        # And where a build of it comes from, once the player asks for one.
        listed = Span(since, None, {"nxnative": good})
        entry = self.planned(listed)
        self.assertEqual((entry.build, entry.reasons, entry.crashing), (False, ["not_selected"], self.told(True, True, good)))
        entry = self.planned(listed, force={MKW})
        self.assertEqual((entry.build, entry.reasons, entry.older), (True, ["crashing", "forced"], good))


class MacPlanning(Planning):
    """The game's Mac app (planner._mac). Planning's own tests run here too,
    each game built for this Mac as well."""

    mac = True

    def built_now(self, title_id, days_ago=0.0, commit_sha=None, toolchain=""):
        # Its Mac app with its IPA, from the same commit, as a batch builds them.
        super().built_now(title_id, days_ago, commit_sha, toolchain)
        if self.with_app:
            self.mac_built(title_id, days_ago, commit_sha)

    with_app = True

    def test_alone_from_its_ipas_commit(self):
        self.with_app = False
        good, own, since, head = self.commits("Smoother sound", "Faster pools", "Pools again", "Faster fonts")
        listed = Span(since, None, {"nxnative": good})
        self.built_now(MKW, commit_sha=own)
        entry = self.planned(listed)
        self.assertEqual((entry.build, entry.reasons, entry.mac_only, entry.older), (True, ["mac_new"], True, own))
        self.assertIn(f"built from {own[:12]}", entry.detail)
        # Failed there: not tried again each night.
        self.store.mac_failed(MKW, attempt_now(own[:12], "failed", "the Mac host did not build", "", "", ""))
        self.assertEqual((self.planned(listed).build, self.planned(listed).mac_reason), (False, "failed_here"))
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_new"])

    def test_alone_when_its_ipas_commit_left_the_branch(self):
        """nxnative's branch written again since: from the last commit the
        game is known to run from, in the branch as it is now."""
        self.with_app = False
        good, own = self.commits("Smoother sound", "Faster pools")
        git(self.remote, "reset", "-q", "--hard", good)
        since, = self.commits("Pools again")
        self.assertFalse(self.engine.is_ancestor(own, since))
        self.built_now(MKW, commit_sha=own)
        entry = self.planned(Span(since, None, {"nxnative": good}))
        self.assertEqual((entry.reasons, entry.mac_only, entry.older), (["mac_new"], True, good))

    def test_an_app_made_in_terminal_on_its_way_to_the_games_folder(self):
        since, mended = self.commits("Pools again", "Pools as they were")
        self.built_now(MKW, 1)
        contents = self.sources / "Mario Kart World" / "Mario Kart World.app" / "Contents"
        contents.mkdir(parents=True)
        (contents / "Info.plist").write_bytes(plistlib.dumps({"DMTitleID": MKW, "DMCommit": since[:12]}))
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.handmade.due, entry.mac_reason), ({"app"}, "handmade"))
        self.assertEqual(entry.crashing, {"ipa": False, "mac": True, "newest": False, "older": ""})

    def test_its_app_crashes_and_its_ipa_does_not(self):
        own, since, mended = self.commits("Faster pools", "Pools again", "Pools as they were")
        super().built_now(MKW, 2, own)
        self.mac_built(MKW, 1, since)
        entry = self.planned(Span(since, mended))
        self.assertEqual((entry.build, entry.reasons, entry.mac_only, entry.older), (True, ["mac_crashing"], True, ""))
        self.assertEqual(entry.detail, "Its Mac app crashes as it starts with the nxnative it was built from: built again from one that runs it")
        self.assertEqual(entry.crashing, {"ipa": False, "mac": True, "newest": False, "older": ""})
        entry = self.planned(Span(since))
        self.assertEqual((entry.reasons, entry.mac_only, entry.older), (["mac_crashing"], True, own))
        # Not built for this Mac any longer: its app counts no more.
        self.config.mac = False
        entry = self.planned(Span(since))
        self.assertEqual((entry.build, entry.crashing), (False, {"ipa": False, "mac": False, "newest": True, "older": own[:12]}))

    def test_a_game_built_for_this_mac_alone(self):
        good, since, head = self.commits("Smoother sound", "Pools again", "Faster fonts")
        self.config.ios = False
        self.mac_built(MKW, commit_sha=since)
        entry = self.planned(Span(since, None, {"nxnative": good}))
        self.assertEqual((entry.build, entry.reasons, entry.mac_only, entry.older), (True, ["crashing"], True, good))
        entry = self.planned(Span(since, head))
        self.assertEqual((entry.build, entry.reasons, entry.mac_only, entry.older), (True, ["crashing"], True, ""))


class Batches(BatchHome):
    """A batch that builds a game from an older commit than the others, since
    the newest crashes it as it starts: alone, nxnative's checkout there and
    back. The tests' nxnative stands in for its own repository, the only one
    with a list."""

    def setUp(self):
        super().setUp()
        self.enterContext(mock.patch.object(build_for, "ENGINE_URL", str(self.remote)))
        self.settings(mac=False)
        self.published = self.tmp / "published.json"
        os.environ[crashing.ADDRESS] = self.published.as_uri()
        self.good = git(self.remote, "rev-parse", "HEAD")

    def publish(self, *spans: dict) -> None:
        self.published.write_text(json.dumps(listing(*spans)), encoding="utf-8")

    def commits(self) -> dict[str, str]:
        """The commit each game's IPA was built from."""
        return {title_id: record.build.commit for title_id, record in batch.context().store.all().items() if record.build}

    def said(self) -> list[tuple[str, object]]:
        """What the batch said of the commits: where the checkout went, and
        each game's as its turn came and as it ended."""
        return [(title_id or "engine", value["head"][:12] if kind == "engine" else value["commit"] if kind == "commit" else kind)
                for kind, title_id, value in self.events if kind in ("engine", "commit", "built", "failed")]

    def states(self) -> dict[str, tuple]:
        status = statuses.read(Paths.default())
        return {g["title_id"]: (g["state"], g["commit"], g["fallback"], g["crashing"]) for g in status["games"]}

    def test_alone_from_the_last_commit_that_runs_it(self):
        self.run_due()
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.run_due(only={MKW}, force={MKW})
        self.assertEqual(self.commits(), {MKW: since[:12], ODYSSEY: self.good[:12], HOLLOW: self.good[:12]})
        head = commit(self.remote, "Hollow Knight's and Super Mario Odyssey's menus", {"dm/menus.c": "x"})
        # On three iPhones, it crashed as it started: the list says so before
        # the next batch, which reads it as it moves nxnative.
        self.publish(span(MKW, since, nxnative=self.good))
        self.events.clear()
        plan, summary = self.run_due()
        self.assertEqual((summary.failed, len(summary.built)), ([], 3))
        self.assertEqual(self.commits(), {MKW: self.good[:12], ODYSSEY: head[:12], HOLLOW: head[:12]})
        # First, then the checkout back at the newest for the others.
        self.assertEqual(self.said()[:5], [("engine", head[:12]), (MKW, self.good[:12]), ("engine", self.good[:12]), (MKW, "built"), ("engine", head[:12])])
        self.assertEqual(batch.context().engine.head(), head)
        self.assertEqual(self.states(), {MKW: ("built", self.good[:12], True, True), ODYSSEY: ("built", head[:12], False, False), HOLLOW: ("built", head[:12], False, False)})
        self.assertEqual(summary.head, head)
        self.assertIn(f"built from {self.good[:12]}, the last known to run it", summary.report.read_text(encoding="utf-8"))
        # It stays there until nxnative mends it, then comes from the newest.
        plan, summary = self.run_due()
        self.assertEqual(plan.to_build, [])
        mended = commit(self.remote, "Pools as they were", {"dm/pools.c": "y"})
        self.publish(span(MKW, since, mended, nxnative=self.good))
        plan, summary = self.run_due(force={MKW}, only={MKW})
        self.assertEqual((self.commits()[MKW], self.states()[MKW]), (mended[:12], ("built", mended[:12], False, False)))

    def test_built_again_from_the_newest_that_mended_it(self):
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.run_due()
        mended = commit(self.remote, "Pools as they were", {"dm/pools.c": "y"})
        plan, _ = self.run_due()
        self.assertEqual(plan.to_build, [])
        self.publish(span(HOLLOW, since, mended))
        plan, summary = self.run_due()
        self.assertEqual([(e.title_id, e.reasons) for e, _ in summary.built], [(HOLLOW, ["crashing"])])
        self.assertEqual(self.commits()[HOLLOW], mended[:12])
        # Out of nxnative's reach, the list says it all the same.
        self.publish(span(HOLLOW, since, mended), span(ODYSSEY, since, mended))
        with out_of_reach():
            plan, summary = self.run_due()
        self.assertEqual([(e.title_id, e.reasons) for e, _ in summary.built], [(ODYSSEY, ["crashing"])])

    def test_its_mac_app_from_there_too(self):
        self.settings(mac=True)
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, summary.mac_failed), ([], []))
        record = batch.context().store.get(MKW)
        self.assertEqual((record.build.commit, record.mac.commit), (self.good[:12], self.good[:12]))
        self.assertEqual(macapps.read_info(self.games / "Mario Kart World.app").commit, self.good[:12])
        self.assertEqual(batch.context().engine.head(), since)
        # Its app gone, it is made again of its IPA's commit.
        self.assertEqual({e.title_id for e in self.run_due()[0].to_build}, {HOLLOW, ODYSSEY})
        macapps.shutil.rmtree(self.games / "Mario Kart World.app")
        plan, summary = self.run_due()
        self.assertEqual([(e.title_id, e.reasons, build.commit) for e, build in summary.mac_built], [(MKW, ["mac_missing"], self.good[:12])])

    def test_two_at_once_it_waits_for_the_other_and_the_other_for_it(self):
        self.settings(jobs=2)
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        # Super Mario Odyssey builds, and Mario Kart World is asked for
        # meanwhile, for the batch's other place; then Hollow Knight, while
        # Mario Kart World builds. Each builds long enough for that place to
        # look at what waits for it.
        def held(title_id: str) -> threading.Timer:
            release = self.tmp / f"release-{title_id}"
            os.environ["FAKE_HOLD"], os.environ["FAKE_SLEEP_ONLY"] = str(release), title_id
            timer = threading.Timer(1.5, release.touch)
            self.addCleanup(timer.cancel)
            return timer

        first = held(ODYSSEY)

        def follow(kind, title_id, value):
            self.events.append((kind, title_id, value))
            if (kind, title_id) == ("commit", ODYSSEY):
                self.assertTrue(queues.add(Paths.default(), [MKW]))
            if (kind, title_id) == ("queued", MKW):
                first.start()
            if (kind, title_id) == ("commit", MKW):
                queues.add(Paths.default(), [HOLLOW])
                held(MKW).start()

        plan, summary = batch.run_due(batch.context(), python=PYTHON, check_tools=False, on_event=follow, only={ODYSSEY})
        self.assertEqual((summary.failed, len(summary.built)), ([], 3))
        self.assertEqual(self.commits(), {MKW: self.good[:12], ODYSSEY: since[:12], HOLLOW: since[:12]})
        self.assertEqual(self.said(), [("engine", since[:12]), (ODYSSEY, since[:12]), (ODYSSEY, "built"), (MKW, self.good[:12]), ("engine", self.good[:12]), (MKW, "built"),
                                       ("engine", since[:12]), (HOLLOW, since[:12]), (HOLLOW, "built")])
        self.assertEqual(batch.context().engine.head(), since)

    def test_stopped_as_it_builds(self):
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        os.environ["FAKE_HOLD"], os.environ["FAKE_SLEEP_ONLY"] = str(self.tmp / "never"), MKW
        stop = threading.Event()

        def follow(kind, title_id, value):
            self.events.append((kind, title_id, value))
            if kind == "progress" and title_id == MKW:
                stop.set()

        plan, summary = batch.run_due(batch.context(), python=PYTHON, check_tools=False, on_event=follow, stop=stop, only={MKW})
        self.assertTrue(summary.stopped)
        self.assertEqual((batch.context().engine.head(), batch.context().store.get(MKW).attempt.result), (since, "stopped"))

    def test_a_failure_there_is_the_games_own(self):
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        os.environ["FAKE_FAIL"] = MKW
        plan, summary = self.run_due()
        self.assertEqual(([e.title_id for e, _, _ in summary.failed], len(summary.built)), ([MKW], 2))
        attempt = batch.context().store.get(MKW).attempt
        self.assertEqual((attempt.commit, attempt.result), (self.good[:12], "failed"))
        self.assertEqual(batch.context().engine.head(), since)
        # Not every night: once its files, the list or nxnative changes.
        plan, summary = self.run_due()
        self.assertEqual((plan.to_build, next(e for e in plan.entries if e.title_id == MKW).reasons), ([], ["failed_here"]))

    def test_a_disk_that_fills_up_there(self):
        """Built once more as the disk has room again (batch_room.py), from the
        same older commit."""
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        full = self.tmp / "full"
        full.touch()
        os.environ["FAKE_NO_SPACE"], os.environ["FAKE_NO_SPACE_WHILE"] = MKW, str(full)

        def freed(path):
            full.unlink(missing_ok=True)
            return 90.0

        with mock.patch.object(batch_room, "free_gb", lambda path: 90.0), mock.patch.object(batch_room, "_free_now_gb", freed):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.commits()), ([], {MKW: self.good[:12]}))
        self.assertEqual((batch.context().workspace.build_folder(MKW) / "runs.txt").read_text().count("run"), 2)
        self.assertEqual(self.said(), [("engine", since[:12]), (MKW, self.good[:12]), ("engine", self.good[:12]), (MKW, "built"), ("engine", since[:12])])

    def test_a_games_folder_gone_as_it_builds_there(self):
        """The batch ends before the next game, this one not failed, and
        nxnative's checkout is back at the newest."""
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.run_due()
        self.publish(span(MKW, since, nxnative=self.good))
        away = self.tmp / "unplugged"

        def follow(kind, title_id, value):
            if (kind, title_id) == ("progress", MKW) and not away.exists():
                self.games.rename(away)

        with self.assertRaises(batch.Blocked):
            batch.run_due(batch.context(), python=PYTHON, check_tools=False, on_event=follow, force={ODYSSEY})
        attempt = batch.context().store.get(MKW).attempt
        self.assertEqual((attempt.result, attempt.cause, attempt.commit), ("skipped", "disk", self.good[:12]))
        self.assertEqual(batch.context().engine.head(), since)
        away.rename(self.games)
        plan, summary = self.run_due()
        self.assertEqual((summary.failed, [entry.title_id for entry, _ in summary.built], self.commits()[MKW]), ([], [MKW], self.good[:12]))

    def test_the_older_commit_out_of_reach(self):
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.publish(span(MKW, since, nxnative=self.good))
        move = Engine.move

        def cut(engine, sha):
            if sha == self.good:
                raise EngineError("could not fetch", git="checkout", ended="failed", exit=128, reason="promisor")
            return move(engine, sha)

        with mock.patch.object(Engine, "move", cut):
            plan, summary = self.run_due()
        self.assertEqual({ODYSSEY: since[:12], HOLLOW: since[:12]}, self.commits())
        attempt = batch.context().store.get(MKW).attempt
        self.assertEqual((attempt.result, attempt.error), ("skipped", f"This Mac could not go to nxnative {self.good[:12]}, the last known to run this game: the next build tries again."))
        self.assertEqual(self.states()[MKW][0], "skipped")
        plan, summary = self.run_due()
        self.assertEqual(self.commits()[MKW], self.good[:12])

    def fallen_back(self) -> tuple[str, str]:
        """nxnative's newest commit does not build, and the last that built on
        this Mac, which the batch goes back to, crashes Mario Kart World as it
        starts: (that one, the newest)."""
        self.run_due()
        # An hour ago: the last commit that built is the next batch's, which
        # may otherwise end within the same second.
        store = batch.context().store
        for record in store.all().values():
            record.build.built_at = (datetime.fromisoformat(record.build.built_at) - timedelta(hours=1)).isoformat()
            store.save(record)
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.run_due(only={ODYSSEY}, force={ODYSSEY})
        newest = commit(self.remote, "Pools as they were, and a probe", {"dm/pools.c": "y", "BROKEN": "x\n"})
        self.publish(span(MKW, since, newest, nxnative=self.good))
        self.events.clear()
        return since, newest

    def test_a_batch_that_falls_back_to_a_commit_that_crashes_it(self):
        since, newest = self.fallen_back()
        plan, summary = self.run_due(force=set(NAMES))
        # Hollow Knight did not build at the newest, and did at the other;
        # Mario Kart World stays as it is, and is tried again.
        self.assertEqual(self.commits(), {HOLLOW: since[:12], ODYSSEY: since[:12], MKW: self.good[:12]})
        attempt = batch.context().store.get(MKW).attempt
        self.assertEqual((attempt.result, attempt.commit), ("skipped", since[:12]))
        self.assertIn("which crashes this one as it starts", attempt.error)
        self.assertEqual((batch.context().workspace.build_folder(MKW) / "runs.txt").read_text().count("run"), 1)
        # The next batch knows it from its start: from the last that runs it.
        plan, summary = self.run_due(force={MKW}, only={MKW})
        self.assertEqual(([(e.reasons, e.older) for e, _ in summary.built], self.commits()[MKW]), ([(["forced"], self.good)], self.good[:12]))
        self.assertEqual(batch.context().engine.head(), since)

    def test_the_older_commit_is_tried_with_a_game_it_does_not_crash(self):
        since, newest = self.fallen_back()
        plan, summary = self.run_due(force={MKW}, only={MKW})
        # Not built from the one that crashes it: its failure is the newest's.
        self.assertEqual((summary.built, self.commits()[MKW]), ([], self.good[:12]))
        attempt = batch.context().store.get(MKW).attempt
        self.assertEqual((attempt.result, attempt.commit), ("failed", newest[:12]))
        self.assertEqual((batch.context().engine.head(), fallback.broken(Paths.default())), (newest, {}))
        # Nor held there: another game finds that the newest does not build.
        plan, summary = self.run_due(force={HOLLOW}, only={HOLLOW})
        self.assertEqual((self.commits()[HOLLOW], list(fallback.broken(Paths.default()))), (since[:12], [newest]))


if __name__ == "__main__":
    unittest.main()
