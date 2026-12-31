"""The app's commands (api.py): one JSON object out, as the Mac app reads it."""

import contextlib
import errno
import io
import json
import os
import signal
import sys
from pathlib import Path
from unittest import mock

from cartouche_builder import api, batch, config as configs, engine, i18n, macapps, schedule
from cartouche_builder.i18n import t
from cartouche_builder.paths import Paths

from support import (HOLLOW, MKW, ODYSSEY, UNREADABLE_INFO_PLIST, Home, commit, make_dump, make_engine_remote, make_ipa, out_of_reach, refused_agent,
                     silent_disk, unplugged_drive)

NAMES = {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey", HOLLOW: "Hollow Knight"}
PYTHON = Path(sys.executable)


class Api(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        self.sources = self.tmp / "sources"
        make_dump(self.sources / "Mario Kart World", MKW)
        self.games = self.tmp / "games"
        self.games.mkdir()
        configs.save(Paths.default(), configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0))

    def call(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = api.main(list(args))
        return code, json.loads(out.getvalue())

    def test_a_check_whose_git_fails_says_which_command_and_why(self):
        """A look at nxnative (the app's background check, library --update)
        whose git command fails: the answer says which command, how it
        ended, its exit status and why, as a word, for the measurements;
        never what git said, which names the checkout's path (telemetry of
        28 November 2026: 16 checks on 7 Macs, "engine.git" alone)."""
        code, data = self.call("library", "--update")
        self.assertEqual(code, 0, data)
        # A git killed in the middle of a checkout leaves its lock.
        (Paths.default().engine / ".git" / "index.lock").write_text("")
        commit(self.remote, "Mario Kart World: the menus (PR #3)", {"dm/host/menu.c": "x"})
        code, data = self.call("library", "--update")
        self.assertEqual((code, data["error"]["kind"]), (3, "engine"), data)
        error = data["error"]
        self.assertEqual({k: error[k] for k in ("exception", "where", "git", "git_ended", "git_exit", "git_reason")},
                         {"exception": "EngineError", "where": "engine.git", "git": "checkout", "git_ended": "failed", "git_exit": 128, "git_reason": "lock"})
        self.assertGreaterEqual(error["git_seconds"], 0)
        self.assertNotIn(str(Paths.default().engine), json.dumps({k: v for k, v in error.items() if k != "message"}))

    def test_a_look_without_a_network_reads_the_library_all_the_same(self):
        """It ended there, on git's words, and the library stayed as it was, a
        game just added missing from it: one Mac in five met it in December
        2026."""
        with out_of_reach():
            code, data = self.call("library", "--update")
        # A Mac that never had nxnative: no game can be told from it.
        self.assertEqual((code, data["error"]["kind"], data["error"]["message"]), (3, "engine", t("engine.unreached")), data)
        reached = "2026-12-27T08:00:00+00:00"
        with mock.patch.object(engine, "now_iso", return_value=reached):
            code, data = self.call("library", "--update")
        self.assertEqual((code, data["updated"], data["unreached"], data["reached"], len(data["games"])), (0, True, None, reached, 1), data)
        head = data["engine"]["head"]
        make_dump(self.sources / "Super Mario Odyssey", ODYSSEY)
        commit(self.remote, "Mario Kart World: the menus (PR #3)", {"dm/host/menu.c": "x"})
        with out_of_reach():
            code, data = self.call("library", "--update")
        self.assertEqual((code, data["updated"], data["reached"], data["engine"]["head"]), (0, False, reached, head), data)
        self.assertEqual({game["title_id"]: game["state"] for game in data["games"]}, {MKW: "due", ODYSSEY: "due"})
        # As an error is said, in the player's words, for the app to show them
        # and to measure it: BuilderKitTests (EngineAnswerTests.swift) reads one.
        self.assertEqual(data["unreached"] | {"git_seconds": 0.1}, {
            "kind": "engine", "message": t("engine.meanwhile", why=t("engine.unreached")), "exception": "EngineError", "where": "engine.git",
            "git": "fetch", "git_ended": "failed", "git_exit": 128, "git_reason": "dns", "git_seconds": 0.1})
        # A read alone says nothing of it, and did not reach nxnative.
        code, data = self.call("library")
        self.assertEqual((code, data["updated"], data["unreached"], data["reached"]), (0, False, None, reached), data)
        # Nor does one whose folder is gone, which plans nothing.
        self.sources.rename(self.sources.with_name("Elsewhere"))
        code, data = self.call("library")
        self.assertEqual((code, len(data["problems"]), data["reached"]), (0, 1, reached), data)
        self.sources.with_name("Elsewhere").rename(self.sources)
        code, data = self.call("library", "--update")
        self.assertEqual((data["updated"], data["unreached"]), (True, None), data)
        self.assertNotEqual((data["engine"]["head"], data["reached"]), (head, reached))

    def build(self, *ids):
        ctx = batch.context()
        return batch.run_due(ctx, python=PYTHON, check_tools=False, only=set(ids) or None)

    def test_library_follows_every_game_and_says_what_changed(self):
        code, data = self.call("library", "--update")
        self.assertEqual(code, 0, data)
        self.assertTrue(data["updated"])
        self.assertEqual(data["engine"]["short"], data["engine"]["head"][:12])
        [game] = data["games"]
        self.assertEqual((game["title_id"], game["name"], game["state"], game["followed"], game["profile"]), (MKW, "Mario Kart World", "due", True, True))
        self.assertEqual(game["reasons"], ["new"])
        # The app shows it at once next time.
        self.assertEqual(json.loads(Paths.default().library.read_text())["games"][0]["title_id"], MKW)
        self.build(MKW)
        code, data = self.call("library")
        [game] = data["games"]
        self.assertEqual(game["state"], "up_to_date")
        self.assertEqual(game["ipa"]["name"], f"Mario Kart World [{MKW}].ipa")
        self.assertTrue(game["icon"].endswith(f"{MKW}.jpg"))
        commit(self.remote, "Mario Kart World: the menus (PR #3)", {"dm/host/menu.c": "x"})
        code, data = self.call("library", "--update")
        [game] = data["games"]
        self.assertEqual(game["state"], "due")
        self.assertEqual([c["subject"] for c in game["changes"]], ["Mario Kart World: the menus (PR #3)"])
        self.assertEqual(game["change_counts"]["named"], 1)

    def test_an_ipa_without_its_sources_is_shown(self):
        make_ipa(self.games / f"Hollow Knight [{HOLLOW}].ipa", {"DMTitleID": HOLLOW, "DMCommit": "0" * 12, "CFBundleDisplayName": "Hollow Knight", "CFBundleShortVersionString": "1.5"})
        code, data = self.call("library")
        self.assertEqual(code, 0, data)
        games = {g["title_id"]: g for g in data["games"]}
        self.assertEqual(set(games), {MKW, HOLLOW})
        self.assertEqual((games[HOLLOW]["kind"], games[HOLLOW]["state"], games[HOLLOW]["build"]["version"]), ("ipa", "no_source", "1.5"))

    def test_follow_and_config(self):
        self.assertEqual(self.call("follow", MKW, "off")[0], 0)
        code, data = self.call("library")
        self.assertEqual((data["games"][0]["state"], data["games"][0]["followed"]), ("not_followed", False))
        self.call("follow", MKW, "on")
        code, data = self.call("config", "--set", json.dumps({"keep_extracted": True, "jobs": 2}))
        self.assertEqual(code, 0, data)
        self.assertEqual((data["config"]["keep_extracted"], data["config"]["jobs"], data["config"]["skip"]), (True, 2, []))
        code, data = self.call("config", "--set", json.dumps({"jobs": "two"}))
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))
        code, data = self.call("config", "--set", json.dumps({"jobs": 9}))
        self.assertEqual((code, data["error"]["kind"]), (3, "failed"))
        code, data = self.call("follow", "nope", "on")
        self.assertEqual(code, 2)

    def test_a_nightly_run_macos_refuses_never_costs_the_settings(self):
        """A Mac whose LaunchAgents folder is another account's: the run
        turned on is refused, and the app opens with its settings all the
        same, the run off as it showed it. Until December 2026 the settings
        said on, the agent was refused again at each opening, and the app
        opened on its setup assistant without a folder or a setting."""
        paths = Paths.default()
        with refused_agent():
            code, data = self.call("config", "--set", json.dumps({"schedule": True}))
            self.assertEqual((code, data["error"]["kind"], data["error"]["errno"], data["error"]["where"]), (3, "failed", 13, "schedule.install"))
            # In the player's words, with what to do, not Python's.
            self.assertEqual(data["error"]["message"], t("schedule.refused"))
            code, data = self.call("config")
            self.assertEqual((code, data["config"]["schedule"], data["config"]["games"], data["builder"]["scheduled"]), (0, False, str(self.games), False))
            # Left on by a version that saved the settings first.
            saved = configs.load(paths)
            saved.schedule = True
            configs.save(paths, saved)
            code, data = self.call("config")
            self.assertEqual((code, data["config"]["schedule"], data["config"]["games"], data["builder"]["scheduled"]), (0, False, str(self.games), False))
            self.assertFalse(configs.load(paths).schedule)
            # Any other setting is changed all the same.
            self.assertEqual(self.call("config", "--set", json.dumps({"jobs": 2}))[0], 0)
        self.assertEqual(self.call("config", "--set", json.dumps({"schedule": True, "schedule_hour": 4}))[0], 0)
        agent = schedule.agent_path().read_bytes()
        # The app elsewhere since, its agent refused: the one there stays.
        with refused_agent(), mock.patch.object(sys, "executable", "/moved/python3"):
            code, data = self.call("config")
        self.assertEqual((code, data["config"]["schedule"], data["builder"]["scheduled"]), (0, True, True))
        self.assertEqual(schedule.agent_path().read_bytes(), agent)
        # Taken again, it follows the app.
        with mock.patch.object(sys, "executable", "/moved/python3"):
            self.call("config")
        self.assertIn("/moved/python3", schedule.installed()["ProgramArguments"])

    def test_the_settings_are_said_without_a_look_at_the_folders(self):
        """A NAS that no longer answers holds whatever looks at it, longer
        than the app waits for its settings."""
        folders = {"sources": self.sources, "games": self.games, "keys": self.tmp / "nas" / "prod.keys", "workspace": self.tmp / "nas" / "Builds",
                   "mac_apps": self.tmp / "nas" / "Applications"}
        looked = []

        def noted(real):
            def look(path=".", *args, **kwargs):
                if isinstance(path, (str, os.PathLike)) and any(str(path).startswith(str(folder)) for folder in folders.values()):
                    looked.append((real.__name__, str(path)))
                return real(path, *args, **kwargs)
            return look

        with contextlib.ExitStack() as watched:
            for name in ("stat", "lstat", "statvfs", "access", "scandir", "listdir", "open"):
                watched.enter_context(mock.patch.object(os, name, noted(getattr(os, name))))
            code, data = self.call("config", "--set", json.dumps({name: str(folder) for name, folder in folders.items()}))
            self.assertEqual((code, looked), (0, []), data)
            code, data = self.call("config")
        self.assertEqual((code, looked), (0, []))
        self.assertEqual({name: data["config"][name] for name in folders}, {name: str(folder) for name, folder in folders.items()})

    def test_the_iphone_and_this_mac_turned_on_or_off_for_a_game(self):
        code, data = self.call("library")
        game = data["games"][0]
        self.assertEqual((game["platforms"], game["mac"]["due"], game["mac"]["reason"]), ({"ios": True, "mac": True}, True, "with_ipa"))
        # Kept in the games folder, as it is on this Mac's own disk.
        self.assertEqual((game["mac"]["folder"], game["mac"]["packed"], game["mac"]["installs"]), (str(self.games), False, str(Path.home() / "Applications")))
        code, data = self.call("platform", MKW.lower(), "mac", "off")
        self.assertEqual((code, data), (0, {"api": 1, "title_id": MKW, "platforms": {"ios": True, "mac": False}, "followed": True}))
        code, data = self.call("library")
        self.assertEqual((data["games"][0]["platforms"], data["games"][0]["mac"]["due"]), ({"ios": True, "mac": False}, False))
        # Never for neither: that is a game no longer followed.
        code, data = self.call("platform", MKW, "ios", "off")
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))
        self.assertIn("stop following it", data["error"]["message"])
        self.assertEqual(configs.load(Paths.default()).skip_ios, [])
        code, data = self.call("platform", MKW, "mac", "on")
        code, data = self.call("platform", MKW, "ios", "off")
        self.assertEqual((code, data["platforms"]), (0, {"ios": False, "mac": True}))
        code, data = self.call("library")
        game = data["games"][0]
        self.assertEqual((game["state"], game["reasons"], game["mac"]["alone"]), ("due", ["new"], True))
        # Turning one on follows the game again.
        self.call("follow", MKW, "off")
        code, data = self.call("platform", MKW, "ios", "on")
        self.assertEqual((data["platforms"], data["followed"]), ({"ios": True, "mac": True}, True))
        code, data = self.call("platform", "nope", "ios", "on")
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))
        code, data = self.call("platform", MKW, "android", "on")
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))

    def test_every_game_built_for_one_of_the_two_at_least(self):
        code, data = self.call("config", "--set", json.dumps({"mac": False}))
        self.assertEqual((code, data["config"]["mac"], data["config"]["ios"]), (0, False, True))
        code, data = self.call("config", "--set", json.dumps({"ios": False}))
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))
        self.assertIn("one of the two stays on", data["error"]["message"])
        self.assertTrue(configs.load(Paths.default()).ios)
        code, data = self.call("config", "--set", json.dumps({"ios": False, "mac": True}))
        self.assertEqual((code, data["config"]["mac"], data["config"]["ios"]), (0, True, False))

    def test_a_game_built_for_neither_says_so(self):
        configs.save(Paths.default(), configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0, ios=False, skip_mac=[MKW]))
        code, data = self.call("library")
        game = data["games"][0]
        self.assertEqual((game["state"], game["reasons"], game["platforms"]), ("not_followed", ["no_platform"], {"ios": False, "mac": False}))
        self.assertIn("neither for the iPhone nor for this Mac", game["detail"])

    def test_the_mac_apps_on_the_storage_page(self):
        self.build(MKW)
        code, data = self.call("storage")
        self.assertEqual(code, 0, data)
        storage = data["storage"]
        [app] = storage["mac_apps"]
        self.assertEqual((app["title_id"], app["name"], app["on"]), (MKW, "Mario Kart World", True))
        self.assertEqual((app["path"], app["packed"]), (str(self.games / "Mario Kart World.app"), False))
        self.assertGreater(app["size"], 0)
        self.assertEqual(storage["totals"]["mac_apps"], app["size"])
        self.assertEqual(storage["disks"]["mac_apps"]["path"], str(self.games))
        # Its game files are clones of the build folder's extracted files
        # only while those are kept: here they went after the build.
        self.assertFalse(app["shares_build"])
        (Path(storage["workspace"]) / f"{MKW}_build" / "extract").mkdir()
        [app] = self.call("storage")[1]["storage"]["mac_apps"]
        self.assertTrue(app["shares_build"])
        # The game's app no longer: what was built stays where it is.
        self.call("platform", MKW, "mac", "off")
        [app] = self.call("storage")[1]["storage"]["mac_apps"]
        self.assertFalse(app["on"])
        # Put in the Trash by the app: no longer listed; an app of the same
        # name that is not the game's is not either.
        import shutil

        shutil.rmtree(app["path"])
        (Path(app["path"]) / "Contents").mkdir(parents=True)
        (Path(app["path"]) / "Contents" / "Info.plist").write_bytes(b"<plist><dict></dict></plist>")
        self.assertEqual(self.call("storage")[1]["storage"]["mac_apps"], [])

    def test_an_app_python_cannot_read_in_the_applications_folder(self):
        """A games folder on a NAS: the library looks for this Mac's copies of
        the games in the Applications folder of the player's session, among
        the player's other apps. One whose Info.plist macOS reads and Python
        does not is no game's, and the library, the Storage page and the
        switches for this Mac work as before (on a player's Mac, the library
        said "ExpatError: not well-formed (invalid token): line 19, column 0"
        instead of the games, and the switch for this Mac came back off)."""
        self.enterContext(mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1"}))
        other = Path.home() / "Applications" / "Some App.app" / "Contents"
        other.mkdir(parents=True)
        (other / "Info.plist").write_bytes(UNREADABLE_INFO_PLIST)
        self.build(MKW)
        code, data = self.call("library")
        self.assertEqual(code, 0, data)
        [game] = data["games"]
        self.assertEqual((game["title_id"], game["mac"]["app"]), (MKW, None))
        code, data = self.call("platform", MKW, "mac", "off")
        self.assertEqual((code, data["platforms"]), (0, {"ios": True, "mac": False}))
        code, data = self.call("platform", MKW, "mac", "on")
        self.assertEqual((code, data["platforms"]), (0, {"ios": True, "mac": True}))
        self.assertEqual(self.call("library")[0], 0)
        code, data = self.call("storage")
        self.assertEqual((code, data["storage"]["mac_apps"]), (0, []))

    def test_a_mac_app_kept_on_a_nas_and_this_macs_copy(self):
        """A games folder on a NAS keeps the game's app in one file: the
        library says so, the app this Mac plays it from once installed, and
        whether that copy is older than the file; the Storage page lists the
        copy, which can go while the NAS keeps the game."""
        self.enterContext(mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1"}))
        self.build(MKW)
        code, data = self.call("library")
        mac = data["games"][0]["mac"]
        kept = self.games / f"Mario Kart World [{MKW}].app.zip"
        self.assertEqual((mac["packed"], mac["folder"], mac["installs"]), (True, str(self.games), str(Path.home() / "Applications")))
        self.assertEqual(mac["library"], {"name": kept.name, "path": str(kept), "size": kept.stat().st_size, "present": True})
        self.assertEqual((mac["app"], mac["behind"], mac["reason"]), (None, False, "up_to_date"))
        self.assertEqual(self.call("storage")[1]["storage"]["mac_apps"], [])
        # Installed: what it said on the way, for the app to show.
        said = io.StringIO()
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(said):
            code = api.main(["mac-install", MKW.lower()])
        answer = json.loads(out.getvalue())
        copy = Path.home() / "Applications" / "Mario Kart World.app"
        self.assertEqual((code, answer["app"]["path"], answer["title_id"]), (0, str(copy), MKW))
        self.assertIn("Installing Mario Kart World on this Mac", said.getvalue())
        mac = self.call("library")[1]["games"][0]["mac"]
        self.assertEqual((mac["app"]["path"], mac["app"]["present"], mac["behind"]), (str(copy), True, False))
        [app] = self.call("storage")[1]["storage"]["mac_apps"]
        self.assertEqual((app["path"], app["packed"]), (str(copy), True))
        # Made of an older build than the NAS's file: behind.
        ctx = batch.context()
        record = ctx.store.get(MKW)
        record.mac_copy.built_at = "2026-01-01T00:00:00+00:00"
        ctx.store.save(record)
        self.assertTrue(self.call("library")[1]["games"][0]["mac"]["behind"])
        # The file gone from the NAS: nothing to install.
        kept.unlink()
        code, data = self.call("mac-install", MKW)
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"))
        code, data = self.call("mac-install", "nope")
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))

    def test_no_install_where_the_games_folder_keeps_the_apps(self):
        self.build(MKW)
        code, data = self.call("mac-install", MKW)
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"))
        self.assertIn("played from there", data["error"]["message"])

    def test_packed_for_the_iphone_and_installed_from_a_fetched_file(self):
        """mac-pack packs the app a games folder on this Mac's disk keeps as it
        is, for the app to send it to the iPhone's games folder; mac-install
        --from installs one the app fetched from there."""
        self.build(MKW)
        out = self.tmp / "Out"
        code, data = self.call("mac-pack", MKW.lower(), "--into", str(out))
        packed = out / f"Mario Kart World [{MKW}].app.zip"
        self.assertEqual((code, data["file"]["path"], data["title_id"]), (0, str(packed), MKW))
        code, data = self.call("mac-install", MKW, "--from", str(packed))
        copy = Path.home() / "Applications" / "Mario Kart World.app"
        self.assertEqual((code, data["app"]["path"], data["title_id"]), (0, str(copy), MKW))
        code, data = self.call("mac-install", MKW, "--from", str(out / "Gone.app.zip"))
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))
        code, data = self.call("mac-pack", MKW)
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"))

    def test_an_install_the_player_stops_leaves_nothing(self):
        """The app's Stop is a SIGTERM: the install ends without an answer,
        what it unpacked is gone, and this Mac's copy, when there is one,
        stays as it was. A signal nobody sent stays an error."""
        self.enterContext(mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1"}))
        self.build(MKW)
        installs = Path.home() / "Applications"
        copy = installs / "Mario Kart World.app"
        handler = signal.getsignal(signal.SIGTERM)

        def stopped() -> list[str]:
            # At the first it says of what it unpacked.
            out = io.StringIO()
            with (mock.patch.object(api, "_say", side_effect=lambda words: os.kill(os.getpid(), signal.SIGTERM)) as said,
                  contextlib.redirect_stdout(out)):
                self.assertEqual(api.main(["mac-install", MKW]), 130)
            self.assertTrue(said.called)
            self.assertEqual(out.getvalue(), "")
            self.assertEqual(signal.getsignal(signal.SIGTERM), handler)
            return sorted(p.name for p in installs.iterdir())

        self.assertEqual(stopped(), [])
        self.assertIsNone(batch.context().store.get(MKW).mac_copy)
        self.assertEqual(self.call("mac-install", MKW)[0], 0)
        (copy / "Contents" / "older").write_text("the copy already here")
        self.assertEqual(stopped(), [copy.name])
        self.assertTrue((copy / "Contents" / "older").is_file())
        with mock.patch.object(macapps, "install", side_effect=InterruptedError(errno.EINTR, "Interrupted system call")):
            code, data = self.call("mac-install", MKW)
        self.assertEqual((code, data["error"]["kind"], data["error"]["exception"]), (3, "failed", "InterruptedError"))

    def test_how_far_an_install_is_takes_the_languages_comma(self):
        self.enterContext(mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1", "CARTOUCHE_BUILDER_LANG": "fr"}))
        self.addCleanup(i18n.set_language, "en")
        self.build(MKW)
        said = []
        with mock.patch.object(api, "_say", side_effect=said.append), mock.patch.object(macapps, "unpacked_size", return_value=3_140_000_000):
            self.assertEqual(self.call("mac-install", MKW)[0], 0)
        self.assertEqual(said[-1], "Installation de Mario Kart World sur ce Mac : 3,1 Go sur 3,1")

    def test_a_packing_the_app_stops_leaves_nothing(self):
        self.build(MKW)
        out = self.tmp / "Out"
        out.mkdir()
        pack = macapps.pack

        def stopped(app, target, stop=None):
            os.kill(os.getpid(), signal.SIGTERM)
            return pack(app, target, stop=stop)

        said = io.StringIO()
        with mock.patch.object(macapps, "pack", side_effect=stopped), contextlib.redirect_stdout(said), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(api.main(["mac-pack", MKW, "--into", str(out)]), 130)
        self.assertEqual((said.getvalue(), list(out.iterdir())), ("", []))

    def test_an_error_says_its_class_where_and_errno_never_its_words(self):
        with mock.patch.object(api, "survey_storage", side_effect=PermissionError(13, "Permission denied", "/Users/player/Jeux")):
            code, data = self.call("storage")
        self.assertEqual((code, data["error"]["kind"]), (3, "failed"))
        self.assertEqual((data["error"]["exception"], data["error"]["where"], data["error"]["errno"]), ("PermissionError", "api.lambda", 13))
        # One the builder does not expect is an answer too, not a traceback alone.
        with mock.patch.object(api, "survey_storage", side_effect=KeyError("/Users/player/Jeux")):
            code, data = self.call("storage")
        self.assertEqual((code, data["error"]["kind"], data["error"]["exception"]), (3, "unexpected", "KeyError"))
        self.assertNotIn("errno", data["error"])
        self.assertEqual(set(data["error"]), {"kind", "message", "exception", "where"})

    def test_blocked_without_folders_says_why(self):
        configs.save(Paths.default(), configs.Config(engine_url=str(self.remote)))
        code, data = self.call("library")
        self.assertEqual(code, 0, data)
        self.assertEqual(len(data["problems"]), 2)
        self.assertEqual(data["games"], [])

    def test_a_drive_or_a_nas_gone_is_said_and_the_rest_is_shown(self):
        self.build(MKW)
        paths = Paths.default()
        config = configs.load(paths)
        config.workspace = str(unplugged_drive() / "Builds")
        configs.save(paths, config)
        # The build folders' drive: the games are here to be looked at.
        code, data = self.call("library")
        self.assertEqual((code, data["problems"]), (0, [f"The build folders {config.workspace} are not there (is their drive connected?)."]))
        self.assertEqual([(game["title_id"], game["state"]) for game in data["games"]], [(MKW, "up_to_date")])
        config.workspace = ""
        configs.save(paths, config)
        # A games folder on a NAS that does not answer, as one not there.
        with silent_disk(self.games):
            code, data = self.call("library")
            self.assertEqual((code, data["problems"], data["games"]), (0, [f"The games folder {self.games} is not there (is the share connected?)."], []))
            self.assertEqual((data["folders"]["sources"]["present"], data["folders"]["games"]["present"]), (True, False))
            code, data = self.call("storage")
            self.assertEqual((code, data["storage"]["disks"]["games"]["present"], data["storage"]["disks"]["sources"]["present"]), (0, False, True))
        code, data = self.call("library")
        self.assertEqual((code, data["problems"], [game["state"] for game in data["games"]]), (0, [], ["up_to_date"]))

    def test_a_disk_that_stopped_answering_is_said_by_its_name(self):
        with mock.patch.object(api, "survey_storage", side_effect=OSError(errno.ENOTCONN, "Socket is not connected", "/Volumes/Games/Odyssey.ipa")):
            code, data = self.call("storage")
        self.assertEqual((code, data["error"]["kind"], data["error"]["message"]), (3, "failed", "The disk “Games” stopped answering. Check that it is connected, then try again."))
        self.assertEqual((data["error"]["exception"], data["error"]["errno"]), ("OSError", errno.ENOTCONN))

    def test_storage_and_freeing(self):
        paths = Paths.default()
        config = configs.load(paths)
        config.keep_extracted = True
        configs.save(paths, config)
        self.build(MKW)
        code, data = self.call("storage")
        self.assertEqual(code, 0, data)
        storage = data["storage"]
        [folder] = storage["folders"]
        self.assertEqual((folder["title_id"], folder["kind"], folder["name"]), (MKW, "build", "Mario Kart World"))
        self.assertGreater(folder["parts"]["extracted"], 0)
        self.assertGreater(folder["parts"]["shaders"], 0)
        [copy] = storage["ipa_copies"]
        self.assertTrue(copy["same_disk"])
        self.assertEqual(storage["totals"]["ipa_copies_freeable"], 0)
        self.assertIsNotNone(storage["disks"]["workspace"]["free"])
        code, data = self.call("clean", "extracted")
        self.assertEqual(code, 0, data)
        self.assertGreater(data["cleaned"]["freed"], 0)
        work = Path(folder["path"])
        self.assertFalse((work / "extract").exists())
        self.assertTrue((work / "shader").is_dir())
        code, data = self.call("clean", "ipa_copies", copy["path"])
        self.assertEqual(code, 0, data)
        self.assertFalse(Path(copy["path"]).exists())
        # Only the builder's own folders and files.
        code, data = self.call("clean", "folders", str(self.sources / "Mario Kart World"))
        self.assertEqual((code, data["error"]["kind"]), (3, "refused"))
        self.assertTrue((self.sources / "Mario Kart World").is_dir())
        code, data = self.call("clean", "folders", folder["path"])
        self.assertEqual(code, 0, data)
        self.assertFalse(work.exists())

    def test_nothing_is_freed_while_a_batch_runs(self):
        ctx = batch.context()
        with batch.batch_lock(ctx.paths):
            code, data = self.call("clean", "extracted")
        self.assertEqual((code, data["error"]["kind"]), (3, "busy"))

    def test_status_of_the_last_batch(self):
        code, data = self.call("status")
        self.assertIsNone(data["status"])
        self.build(MKW)
        code, data = self.call("status")
        self.assertEqual((data["status"]["state"], data["status"]["running"]), ("done", False))

    def test_a_running_batch_shows_on_its_game(self):
        self.call("library")
        ctx = batch.context()
        status = {"state": "building", "pid": 1, "games": [{"title_id": MKW, "state": "building", "stage": "shaders"}]}
        ctx.paths.status.write_text(json.dumps(status))
        with mock.patch("cartouche_builder.status.alive", return_value=True):
            code, data = self.call("library")
        self.assertEqual((data["games"][0]["state"], data["games"][0]["progress"]["stage"]), ("building", "shaders"))

    def test_commit_url(self):
        self.assertEqual(api.commit_url("https://github.com/seedds/nxnative.git"), "https://github.com/seedds/nxnative/commit/{sha}")
        self.assertEqual(api.commit_url("git@github.com:seedds/nxnative.git"), "https://github.com/seedds/nxnative/commit/{sha}")
        self.assertEqual(api.commit_url("/tmp/remote"), "")
