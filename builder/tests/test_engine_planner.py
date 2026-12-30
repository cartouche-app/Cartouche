import errno
import plistlib
import shutil
import subprocess
import time
import unittest
from dataclasses import replace
from unittest import mock

from cartouche_builder import config as configs
from cartouche_builder import library, macapps
from cartouche_builder import engine, failure
from cartouche_builder.engine import GIT_REASONS, Engine, EngineError, git_reason
from cartouche_builder.i18n import t
from cartouche_builder.paths import Paths
from cartouche_builder.planner import plan
from cartouche_builder.state import Build, MacBuild, Store, attempt_now
from cartouche_builder.planner import fingerprint

from support import MKW, ODYSSEY, Home, commit, make_dump, make_engine_remote, make_ipa, out_of_reach, silent_disk

NAMES = {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"}


class EngineTests(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        self.engine = Engine(self.tmp / "engine", str(self.remote), "main")

    def test_clone_update_and_history(self):
        before, first = self.engine.update()
        self.assertIsNone(before)
        self.assertEqual(set(self.engine.profiles()), {MKW, ODYSSEY})
        self.assertEqual(self.engine.profiles()[MKW].name, "Mario Kart World")
        second = commit(self.remote, "Mario Kart World's karts", {"dm/host/kart.c": "x"})
        (self.engine.root / "dm/gfx/nvn/dmsh_chain.h").write_text("changed by a build\n")
        old, new = self.engine.update()
        self.assertEqual((old, new), (first, second))
        self.assertEqual((self.engine.root / "dm/gfx/nvn/dmsh_chain.h").read_text(), '#define DMSH_CHAIN "abcdef012345"\n')
        self.assertEqual(self.engine.parents(second), {second: [first], first: []})
        [made] = self.engine.commits([second])
        self.assertEqual((made.sha, made.subject, made.files), (second, "Mario Kart World's karts", ["dm/host/kart.c"]))
        self.assertEqual(self.engine.commits([]), [])
        self.assertEqual(self.engine.resolve(first[:12] + "+dirty"), first)
        self.assertIsNone(self.engine.resolve("0123456789ab"))
        self.assertTrue(self.engine.is_ancestor(first, second))
        self.assertFalse(self.engine.is_ancestor(second, first))

    def test_a_move_cut_on_the_way_leaves_the_checkout_as_it_was(self):
        """nxnative's checkout is a partial clone, which asks for the files of
        a new commit it still lacks as it moves there, once git took out those
        the commit no longer has: a network lost by then left the checkout
        without them."""
        for setting in ("uploadpack.allowFilter", "uploadpack.allowAnySHA1InWant"):
            subprocess.run(["git", "config", setting, "true"], cwd=self.remote, check=True)
        self.engine = Engine(self.tmp / "partial", f"file://{self.remote}", "main")
        _, first = self.engine.update()
        self.assertTrue(self.engine.on_its_branch)
        commit(self.remote, "The host's files move", {"dm/host/host.c": None, "dm/host/main.c": "int main(void) { return 1; }\n"})
        git = Engine.git

        def cut(engine, *args, **options):
            if args[0] == "checkout" and self.remote.exists():
                self.remote.rename(self.tmp / "gone")
            return git(engine, *args, **options)

        with mock.patch.object(Engine, "git", cut), mock.patch.object(Engine, "bring"), self.assertRaises(EngineError) as raised:
            self.engine.update()
        self.assertEqual((raised.exception.git, raised.exception.reason, raised.exception.out_of_reach), ("checkout", "promisor", True))
        self.assertEqual((self.engine.head(), self.engine.git("status", "--porcelain")), (first, ""))
        self.assertTrue((self.engine.root / "dm/host/host.c").is_file())
        self.assertTrue(self.engine.on_its_branch)

        # Not put back either (a full disk): nothing builds from what is there.
        def stuck(engine, *args, **options):
            if args[0] == "checkout":
                raise EngineError("git checkout failed", git="checkout", ended="failed", exit=128, reason="promisor")
            return git(engine, *args, **options)

        with mock.patch.object(Engine, "git", stuck), self.assertRaises(EngineError):
            self.engine.move(first)
        self.assertFalse(self.engine.on_its_branch)

    def test_the_branch_its_commit_came_from(self):
        """Told apart from the repository followed before: a batch out of
        reach of the fork an iPhone needs builds nothing from nxnative's own."""
        self.assertFalse(self.engine.on_its_branch)  # no checkout yet
        self.engine.update()
        self.assertTrue(self.engine.on_its_branch)
        fork = Engine(self.engine.root, str(self.tmp / "fork"), "no-bc")
        with self.assertRaises(EngineError):
            fork.update()
        self.assertFalse(fork.on_its_branch)
        self.assertTrue(self.engine.on_its_branch)

    def test_when_it_was_last_reached(self):
        """Not when the app last read the library, which said nxnative was
        checked just now without a network."""
        self.assertIsNone(self.engine.reached)  # no checkout yet
        with mock.patch.object(engine, "now_iso", return_value="2026-12-27T08:00:00+00:00"):
            self.engine.update()
        self.assertEqual(self.engine.reached, "2026-12-27T08:00:00+00:00")
        # Out of reach since, then back: nothing new there counts too.
        with out_of_reach(), self.assertRaises(EngineError):
            self.engine.update()
        self.assertEqual(self.engine.reached, "2026-12-27T08:00:00+00:00")
        # Nor a newer commit whose files did not come.
        with mock.patch.object(Engine, "move", side_effect=EngineError("cut", git="checkout", ended="failed", exit=128, reason="transfer")), \
             self.assertRaises(EngineError):
            self.engine.update()
        self.assertEqual(self.engine.reached, "2026-12-27T08:00:00+00:00")
        with mock.patch.object(engine, "now_iso", return_value="2026-12-28T08:00:00+00:00"):
            self.engine.update()
        self.assertEqual(self.engine.reached, "2026-12-28T08:00:00+00:00")
        # Another repository chosen since: that one never was.
        self.assertIsNone(Engine(self.engine.root, str(self.tmp / "fork"), "no-bc").reached)

    def test_a_git_command_out_of_time(self):
        self.engine.update()
        with mock.patch("subprocess.run", side_effect=subprocess.TimeoutExpired(["git", "fetch"], 600)):
            with self.assertRaises(EngineError) as raised:
                self.engine.git("fetch", "--prune", "origin")
        error = raised.exception
        self.assertEqual((error.git, error.ended, error.exit, error.reason, error.out_of_reach), ("fetch", "timeout", None, None, True))
        self.assertEqual(error.words, t("engine.unreached"))
        self.assertEqual(failure.describe(error) | {"where": None}, {"exception": "EngineError", "where": None, "git": "fetch", "git_ended": "timeout",
                                                                      "git_seconds": error.seconds})

    def test_a_git_command_that_fails_says_why_in_a_word(self):
        self.engine.update()
        with self.assertRaises(EngineError) as raised:
            self.engine.git("log", "-1", "0123456789abcdef0123456789abcdef01234567")
        error = raised.exception
        self.assertEqual((error.git, error.ended, error.exit, error.reason), ("log", "failed", 128, "revision"))
        # A command the builder does not run is never named.
        with self.assertRaises(EngineError) as raised:
            self.engine.git("frobnicate")
        self.assertEqual((raised.exception.git, raised.exception.ended), ("other", "failed"))
        with mock.patch("subprocess.run", side_effect=FileNotFoundError("git")):
            with self.assertRaises(EngineError) as raised:
                self.engine.git("fetch")
        self.assertEqual((raised.exception.git, raised.exception.ended), ("fetch", "missing"))

    def test_why_git_failed_as_a_word(self):
        """What git says (LC_ALL=C) of the failures a Mac may meet, each as
        one word: never its words, which name the path and the remote."""
        said = {
            "lock": "fatal: Unable to create '/Users/player/Library/Application Support/Cartouche Builder/nxnative/.git/index.lock': File exists.\n\n"
                    "Another git process seems to be running in this repository",
            "dns": "fatal: unable to access 'https://github.com/seedds/nxnative.git/': Could not resolve host: github.com",
            "connect": "fatal: unable to access 'https://github.com/seedds/nxnative.git/': Failed to connect to github.com port 443 after 75004 ms: Couldn't connect to server",
            "transfer": "error: RPC failed; curl 92 HTTP/2 stream 5 was not closed cleanly: CANCEL (err 8)\nerror: 4096 bytes of body are still expected\n"
                        "fetch-pack: unexpected disconnect while reading sideband packet\nfatal: early EOF\nfatal: fetch-pack: invalid index-pack output",
            "server": "error: RPC failed; HTTP 500 curl 22 The requested URL returned error: 500\nfatal: the remote end hung up unexpectedly",
            "limited": "fatal: unable to access 'https://github.com/seedds/nxnative.git/': The requested URL returned error: 429",
            "refused": "remote: Repository not found.\nfatal: repository 'https://github.com/someone/nxnative.git/' not found",
            "promisor": "fatal: could not fetch 4b825dc642cb6eb9a060e54bf8d69288fbee4904 from promisor remote",
            "disk": "error: unable to write file dm/games/0100152000022000/pso_manifest.tsv: No space left on device",
            "worktree": "error: The following untracked working tree files would be overwritten by checkout:\n\tdm/x\nPlease move or remove them",
            "revision": "fatal: bad revision '0123456789ab..4b825dc642cb'",
            "corrupt": "error: object file .git/objects/4b/825dc6 is empty\nfatal: loose object 4b825dc642cb6eb9a060e54bf8d69288fbee4904 is corrupt",
            "permission": "error: unable to unlink old 'dm/x' (Permission denied)",
            "io": "fatal: unable to read tree 4b825dc6: Input/output error",
            "other": "fatal: something git never said before",
        }
        for reason, text in said.items():
            self.assertEqual(git_reason(text), reason, text)
            # Out of reach, or this Mac's own trouble.
            away = reason in ("dns", "connect", "transfer", "server", "limited", "refused", "promisor")
            error = EngineError(text, git="checkout", ended="failed", exit=128, reason=reason)
            self.assertEqual(error.out_of_reach, away, reason)
            # What to do about it, for the player; git's words of the rest.
            words = {"limited": "engine.unanswered", "server": "engine.unanswered", "refused": "engine.refused"}.get(reason, "engine.unreached")
            self.assertEqual(error.words, t(words) if away else text)
        self.assertEqual(git_reason(""), "other")
        # The lazy fetch of a partial clone says the network's words first.
        self.assertEqual(git_reason("fatal: unable to access 'https://github.com/x/': Could not resolve host: github.com\n"
                                    "fatal: could not fetch 4b825dc6 from promisor remote"), "dns")
        for reason, _ in GIT_REASONS:
            self.assertEqual(failure.name(reason), reason)


class PlanHome(Home):
    """Two games' dumps, nxnative's checkout, and the plan of their builds."""

    mac = False  # whether the games are built for this Mac too (the default)

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        self.engine = Engine(self.tmp / "engine", str(self.remote), "main")
        self.engine.update()
        self.paths = Paths.default()
        self.store = Store(self.paths)
        self.sources = self.tmp / "sources"
        make_dump(self.sources / "Mario Kart World", MKW)
        make_dump(self.sources / "Odyssey", ODYSSEY)
        self.games = self.tmp / "games"
        self.games.mkdir()
        self.mac_apps = self.tmp / "Applications"
        self.config = configs.Config(sources=str(self.sources), games=str(self.games), mac=self.mac, mac_apps=str(self.mac_apps))
        # The games folder keeps the Mac apps, as they are on this Mac's disk.
        self.place = macapps.Place(library=self.games, packed=False, installs=self.mac_apps)

    def make_plan(self, force=None, now=None, toolchain="", **more):
        found = library.discover(self.sources, NAMES)
        entries = plan(found.games, self.engine, self.engine.head(), self.engine.profiles(), self.store, self.config, self.games, toolchain, force, now, mac=self.place,
                       **more).entries
        return {e.title_id: e for e in entries}

    def built_now(self, title_id, days_ago=0.0, commit_sha=None, toolchain=""):
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == title_id)
        name = f"{NAMES[title_id]} [{title_id}].ipa"
        make_ipa(self.games / name, {"DMTitleID": title_id, "DMCommit": (commit_sha or self.engine.head())[:12]})
        when = time.strftime("%Y-%m-%dT%H:%M:%S+00:00", time.gmtime(time.time() - days_ago * 86400))
        self.store.built(title_id, Build(commit=(commit_sha or self.engine.head())[:12], built_at=when, ipa=name, fingerprint=fingerprint(game), toolchain=toolchain))

    def mac_built(self, title_id, days_ago=0.0, commit_sha=None, name=None):
        """The game's Mac app as the games folder keeps it (in one file when
        the place is packed), and its record."""
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == title_id)
        sha = (commit_sha or self.engine.head())[:12]
        when = time.strftime("%Y-%m-%dT%H:%M:%S+00:00", time.gmtime(time.time() - days_ago * 86400))
        if self.place.packed:
            app = self.games / (name or macapps.packed_name(NAMES[title_id], title_id))
            app.write_bytes(b"PK")
        else:
            app = self.games / (name or f"{NAMES[title_id]}.app")
            (app / "Contents").mkdir(parents=True, exist_ok=True)
            (app / "Contents" / "Info.plist").write_bytes(plistlib.dumps({"DMTitleID": title_id, "DMCommit": sha}))
        self.store.mac_built(title_id, MacBuild(commit=sha, built_at=when, app=app.name, folder=str(self.games), fingerprint=fingerprint(game), packed=self.place.packed))
        return app


class Planning(PlanHome):
    def test_never_built(self):
        entries = self.make_plan()
        self.assertTrue(entries[MKW].build)
        self.assertEqual(entries[MKW].reasons, ["new"])
        self.assertEqual(entries[MKW].ipa_name, f"Mario Kart World [{MKW}].ipa")

    def test_up_to_date(self):
        self.built_now(MKW)
        self.assertEqual(self.make_plan()[MKW].reasons, ["up_to_date"])

    def test_a_commit_naming_the_game(self):
        self.built_now(MKW)
        self.built_now(ODYSSEY)
        commit(self.remote, "Mario Kart World's shadows no longer flicker (PR #12)", {"dm/gfx/nvn/shadow.c": "x"})
        self.engine.update()
        entries = self.make_plan()
        self.assertEqual(entries[MKW].reasons, ["named"])
        self.assertTrue(entries[MKW].build)
        self.assertFalse(entries[ODYSSEY].build)
        self.assertIn("weekly", entries[ODYSSEY].detail)

    def test_a_profile_change(self):
        self.built_now(ODYSSEY)
        commit(self.remote, "Registers 1.3", {f"dm/games/{ODYSSEY}/game.tsv": "name\tSuper Mario Odyssey\n"})
        self.engine.update()
        self.assertEqual(self.make_plan()[ODYSSEY].reasons, ["profile"])

    def test_docs_only_changes_nothing(self):
        self.built_now(MKW)
        commit(self.remote, "Mario Kart World's page", {"docs/games.md": "x", "README.md": "y"})
        self.engine.update()
        self.assertEqual(self.make_plan()[MKW].reasons, ["up_to_date"])

    def test_shared_changes_by_policy(self):
        self.built_now(MKW, days_ago=8)
        commit(self.remote, "A shared fix", {"dm/host/shared.c": "x"})
        self.engine.update()
        self.assertEqual(self.make_plan()[MKW].reasons, ["shared"])
        self.config.engine_policy = "never"
        entry = self.make_plan()[MKW]
        self.assertFalse(entry.build)
        self.config.engine_policy = "always"
        self.built_now(MKW, days_ago=0, commit_sha=self.engine.git("rev-parse", "HEAD~1").strip())
        self.assertEqual(self.make_plan()[MKW].reasons, ["shared"])
        self.config.engine_policy = "weekly"
        self.assertFalse(self.make_plan()[MKW].build)

    def test_new_files_in_the_folder(self):
        self.built_now(MKW)
        (self.sources / "Mario Kart World" / "updates" / "65536" / "exefs").mkdir(parents=True)
        (self.sources / "Mario Kart World" / "updates" / "65536" / "exefs" / "main").write_bytes(b"update")
        self.assertEqual(self.make_plan()[MKW].reasons, ["source"])

    def test_files_a_disk_does_not_let_read_have_not_changed(self):
        """A NAS that stops answering for a moment as the look walks a dump:
        the files it did not show made another fingerprint, and the game was
        built again, for an hour, though none had changed. Nor is a game that
        failed at this commit tried again for it."""
        course = self.sources / "Mario Kart World" / "base" / "romfs" / "Course"
        course.mkdir()
        (course / "course.bin").write_bytes(b"course")
        shutil.rmtree(self.sources / "Odyssey")
        packages = self.sources / "Super Mario Odyssey"
        packages.mkdir()
        (packages / f"Super Mario Odyssey [{ODYSSEY}][v0].nsp").write_bytes(b"nsp")
        self.built_now(MKW)
        self.built_now(ODYSSEY)
        broken = OSError(errno.EIO, "Input/output error")
        with silent_disk(course), mock.patch.object(library.Game, "fingerprint", side_effect=broken):
            self.assertEqual({title_id: entry.reasons for title_id, entry in self.make_plan().items()}, {MKW: ["up_to_date"], ODYSSEY: ["up_to_date"]})
        (self.games / f"Mario Kart World [{MKW}].ipa").unlink()
        self.store.failed(MKW, attempt_now(self.engine.head()[:12], "failed", "boom", self.store.get(MKW).build.fingerprint, "", "/log"))
        with silent_disk(course):
            self.assertEqual(self.make_plan()[MKW].reasons, ["failed_here"])

    def test_missing_ipa(self):
        self.built_now(MKW)
        (self.games / f"Mario Kart World [{MKW}].ipa").unlink()
        self.assertEqual(self.make_plan()[MKW].reasons, ["missing"])

    def test_toolchain_change(self):
        self.built_now(MKW, toolchain="Xcode 27.1")
        self.assertEqual(self.make_plan(toolchain="Xcode 27.2")[MKW].reasons, ["toolchain"])

    def test_a_fork_commit(self):
        self.built_now(MKW, commit_sha="52124866abcd")
        self.assertEqual(self.make_plan()[MKW].reasons, ["unknown_base"])

    def test_an_ipa_built_elsewhere_is_taken_as_the_base(self):
        make_ipa(self.games / "MarioKartWorld.ipa", {"DMTitleID": MKW, "DMCommit": self.engine.head()[:12]})
        entry = self.make_plan()[MKW]
        self.assertEqual(entry.reasons, ["up_to_date"])
        self.assertEqual(entry.ipa_name, "MarioKartWorld.ipa")
        self.assertEqual(self.store.get(MKW).build.origin, "ipa")

    def test_failure_waits_for_a_change(self):
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == MKW)
        self.store.failed(MKW, attempt_now(self.engine.head()[:12], "failed", "boom", fingerprint(game), "", "/log"))
        entry = self.make_plan()[MKW]
        self.assertFalse(entry.build)
        self.assertEqual(entry.reasons, ["failed_here"])
        self.assertTrue(self.make_plan(force={MKW})[MKW].build)
        commit(self.remote, "Mario Kart World boots", {"dm/host/boot.c": "x"})
        self.engine.update()
        self.assertTrue(self.make_plan()[MKW].build)

    def test_selection_and_profiles(self):
        self.config.skip = [MKW]
        entries = self.make_plan()
        self.assertEqual(entries[MKW].reasons, ["not_selected"])
        make_dump(self.sources / "Unknown game", "0100A0000E2F0000")
        entries = self.make_plan()
        self.assertEqual(entries["0100A0000E2F0000"].reasons, ["no_profile"])
        self.config.unprofiled = True
        self.assertEqual(self.make_plan()["0100A0000E2F0000"].reasons, ["new"])



class MacPlanning(PlanHome):
    """A game built for the iPhone and for this Mac, as by default: its Mac
    app after its IPA, or alone (planner._mac)."""

    mac = True

    def test_both_by_default(self):
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_only, entry.mac_reason), (True, ["new"], True, False, "with_ipa"))
        self.assertIsNone(entry.mac_app)

    def test_its_mac_app_alone_when_its_ipa_is_up_to_date(self):
        self.built_now(MKW)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_only), (True, ["mac_new"], True, True))
        self.assertEqual(entry.detail, "Not on this Mac yet: its Mac app is built")

    def test_up_to_date_on_both(self):
        self.built_now(MKW, days_ago=1)
        app = self.mac_built(MKW)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_reason), (False, ["up_to_date"], False, "up_to_date"))
        self.assertEqual((entry.mac_app, entry.mac_name), (app, "Mario Kart World.app"))

    def test_its_mac_app_gone_or_older_than_its_ipa(self):
        self.built_now(MKW, days_ago=1)
        app = self.mac_built(MKW)
        shutil.rmtree(app)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac_only, entry.mac_name), (["mac_missing"], True, "Mario Kart World.app"))
        # Another app of that name is not the game's.
        (app / "Contents").mkdir(parents=True)
        (app / "Contents" / "Info.plist").write_bytes(plistlib.dumps({"CFBundleName": "Mario Kart World"}))
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_missing"])
        shutil.rmtree(app)
        # Built before its IPA: built again from the IPA's commit and files.
        self.mac_built(MKW, days_ago=2)
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_behind"])

    def test_its_mac_app_built_alone_from_a_newer_commit(self):
        # Its IPA made two days ago, its Mac app since, alone, from the
        # commit nxnative had by then: it was built again at every batch,
        # each time from a commit that was not its IPA's.
        self.built_now(MKW, days_ago=2)
        newer = commit(self.remote, "Faster texture uploads", {"dm/gfx/upload.c": "x"})
        self.engine.update()
        self.mac_built(MKW, days_ago=1)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.mac_reason, entry.mac_detail), (False, "up_to_date", f"On this Mac too (nxnative {newer[:12]})"))

    def test_a_mac_app_built_by_hand_from_another_commit(self):
        # nxnative's own commands made it (handmade.py), of a commit that
        # comes after its IPA's: as new as the IPA, made before it or not.
        old = self.engine.head()
        commit(self.remote, "Faster texture uploads", {"dm/gfx/upload.c": "x"})
        self.engine.update()
        self.built_now(MKW, days_ago=1, commit_sha=old)
        self.mac_built(MKW, days_ago=2)
        self.store.mac_built(MKW, replace(self.store.get(MKW).mac, origin="handmade"))
        self.assertEqual(self.make_plan()[MKW].mac_reason, "up_to_date")
        # Of an older commit than its IPA's, or of one nxnative's branch does
        # not have: built again.
        self.built_now(MKW, days_ago=1)
        for sha in (old, "0123456789ab"):
            self.mac_built(MKW, commit_sha=sha)
            self.store.mac_built(MKW, replace(self.store.get(MKW).mac, origin="handmade"))
            self.assertEqual(self.make_plan()[MKW].reasons, ["mac_behind"])

    def test_kept_in_one_file_on_a_nas(self):
        # The games folder on a NAS keeps the game's app in one file, beside
        # its IPA: the file is what the plan looks for.
        self.place = macapps.Place(library=self.games, packed=True, installs=self.mac_apps)
        self.built_now(MKW, days_ago=1)
        kept = self.mac_built(MKW)
        self.assertEqual(kept.name, f"Mario Kart World [{MKW}].app.zip")
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac_reason, entry.mac_app, entry.mac_name), (["up_to_date"], "up_to_date", kept, kept.name))
        # This Mac's copy of it does not count: gone from the NAS, it is built again.
        (self.mac_apps / "Mario Kart World.app" / "Contents").mkdir(parents=True)
        (self.mac_apps / "Mario Kart World.app" / "Contents" / "Info.plist").write_bytes(plistlib.dumps({"DMTitleID": MKW}))
        kept.unlink()
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac_only, entry.mac_app), (["mac_missing"], True, None))
        # Found by the title ID its name ends with, under another name.
        (self.games / f"MKW [{MKW}].app.zip").write_bytes(b"PK")
        self.assertEqual(self.make_plan()[MKW].mac_app, self.games / f"MKW [{MKW}].app.zip")

    def test_an_app_kept_as_it_is_before_the_games_folder_went_to_a_nas(self):
        self.built_now(MKW, days_ago=1)
        self.mac_built(MKW)
        self.place = macapps.Place(library=self.games, packed=True, installs=self.mac_apps)
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_missing"])

    def test_its_mac_app_found_under_another_name(self):
        self.built_now(MKW, days_ago=1)
        self.mac_built(MKW)
        # Renamed by the player in the Finder: its Info.plist still names the game.
        (self.games / "Mario Kart World.app").rename(self.games / "MKW.app")
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac_app, entry.mac_name), (["up_to_date"], self.games / "MKW.app", "MKW.app"))

    def test_with_its_ipa_when_its_ipa_is_due(self):
        self.built_now(MKW, days_ago=1)
        self.mac_built(MKW)
        commit(self.remote, "Mario Kart World's shadows no longer flicker (PR #12)", {"dm/gfx/nvn/shadow.c": "x"})
        self.engine.update()
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac, entry.mac_only, entry.mac_reason), (["named"], True, False, "with_ipa"))

    def test_after_its_ipa_when_its_ipa_failed_here(self):
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == MKW)
        self.store.failed(MKW, attempt_now(self.engine.head()[:12], "failed", "boom", fingerprint(game), "", "/log"))
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_reason), (False, ["failed_here"], False, "after_ipa"))

    def test_a_mac_app_that_failed_waits_for_a_change(self):
        self.built_now(MKW)
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == MKW)
        self.store.mac_failed(MKW, attempt_now(self.engine.head()[:12], "failed", "the Mac host did not build\nmore", fingerprint(game), "", "/log"))
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_reason), (False, ["up_to_date"], False, "failed_here"))
        self.assertIn("the Mac host did not build", entry.mac_detail)
        # Not a failure of the game's: a full disk, a game open on this Mac.
        self.store.mac_failed(MKW, attempt_now(self.engine.head()[:12], "skipped", "full", fingerprint(game), "", ""))
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_new"])
        # Tried again when nxnative changes.
        self.store.mac_failed(MKW, attempt_now(self.engine.head()[:12], "failed", "boom", fingerprint(game), "", "/log"))
        commit(self.remote, "Mario Kart World boots", {"dm/host/boot.c": "x"})
        self.engine.update()
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.reasons, entry.mac_reason), (["named"], "with_ipa"))

    def test_a_game_built_for_this_mac_alone(self):
        self.config.set_platform(MKW, "ios", False)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_only), (True, ["new"], True, True))
        # Planned from its app's build, as an IPA is: no IPA is missing.
        self.mac_built(MKW)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac_reason, entry.base), (False, ["up_to_date"], "up_to_date", self.engine.head()[:12]))
        commit(self.remote, "Mario Kart World's shadows no longer flicker (PR #12)", {"dm/gfx/nvn/shadow.c": "x"})
        self.engine.update()
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac_only, entry.mac_reason), (True, ["named"], True, "named"))
        shutil.rmtree(self.games / "Mario Kart World.app")
        self.assertEqual(self.make_plan()[MKW].reasons[:2], ["mac_missing", "named"])
        # Its failure waits for a change, as an IPA's does.
        game = next(g for g in library.discover(self.sources, NAMES).games if g.title_id == MKW)
        self.store.mac_failed(MKW, attempt_now(self.engine.head()[:12], "failed", "boom", fingerprint(game), "", "/log"))
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac), (False, ["failed_here"], False))

    def test_a_game_built_for_the_iphone_alone(self):
        self.config.set_platform(MKW, "mac", False)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac, entry.mac_reason), (True, ["new"], False, ""))
        self.built_now(MKW)
        self.assertEqual(self.make_plan()[MKW].reasons, ["up_to_date"])
        # For every game, in the settings.
        self.config.mac = False
        self.built_now(ODYSSEY)
        self.assertEqual(self.make_plan()[ODYSSEY].reasons, ["up_to_date"])

    def test_built_for_neither(self):
        self.config.ios = False
        self.config.set_platform(MKW, "mac", False)
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.reasons, entry.mac), (False, ["no_platform"], False))
        self.assertTrue(self.make_plan()[ODYSSEY].mac_only)

    def test_a_game_not_followed_is_built_for_neither(self):
        self.config.skip = [MKW]
        entry = self.make_plan()[MKW]
        self.assertEqual((entry.build, entry.mac, entry.mac_reason), (False, False, "not_selected"))


if __name__ == "__main__":
    unittest.main()
