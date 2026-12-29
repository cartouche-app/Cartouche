import contextlib
import errno
import io
import json
import plistlib
import re
import string
import unittest
from pathlib import Path
from unittest import mock

from cartouche_builder import cli, config as configs, schedule
from cartouche_builder.paths import Paths
from cartouche_builder.i18n import TEXTS, t

from support import MKW, UNREADABLE_INFO_PLIST, Home, make_dump, make_engine_remote, refused_agent

PACKAGE = Path(__file__).resolve().parent.parent / "cartouche_builder"


class Texts(unittest.TestCase):
    def test_every_text_in_the_four_languages(self):
        fields = lambda text: sorted({f for _, f, _, _ in string.Formatter().parse(text) if f})
        for key, (english, *others) in TEXTS.items():
            self.assertEqual(len(others), 3, key)
            for other in others:
                self.assertTrue(english and other, key)
                self.assertEqual(fields(english), fields(other), key)
                # A text that starts with a space follows another: so do its
                # translations.
                self.assertEqual(english.startswith(" "), other.startswith(" "), key)

    def test_one_and_none_have_words_of_their_own(self):
        """"1 games built, 1 failed", "0 games built": a text that counts has
        another for one, and may have one for none."""
        self.assertEqual([t("plan.age", count=days) for days in (2, 1, 0)], ["2 days", "1 day", "less than a day"])
        self.assertEqual(t("notify.built", count=0), "0 games built.")
        # Only a value named count finds it. The others are never one.
        never = {"minutes", "files"}
        for key, (english, *_) in TEXTS.items():
            for name in re.findall(r"\{(\w+)\} (?:other |more )?(?:games?|days?|files?|minutes?|hours?|folders?|commits?|times?)\b", english):
                self.assertTrue(name == "count" or name in never, f"{key}: {name}")
                if name == "count":
                    self.assertIn(f"{key}.one", TEXTS)

    def test_every_key_used_exists(self):
        used = set()
        for path in PACKAGE.glob("*.py"):
            used |= set(re.findall(r"""\bt\(["']([a-z_]+\.[a-z_.]+)["']""", path.read_text()))
        dynamic = {
            "check": ("macos", "rosetta", "git", "xcode", "ios_sdk", "metal", "homebrew_tools", "dotnet", "python", "venv"),
            "config.field": ("sources", "games", "keys", "workspace"),
            "origin": ("builder", "ipa"),
            "kind": ("packages", "nup", "dump", "zip"),
        }
        used |= {f"{prefix}.{name}" for prefix, names in dynamic.items() for name in names}
        missing = sorted(used - set(TEXTS))
        self.assertEqual(missing, [])


class Schedule(Home):
    def test_agent(self):
        paths = Paths.default()
        data = schedule.agent(paths, 3, 30, python="/opt/homebrew/bin/python3")
        self.assertEqual(data["Label"], schedule.LABEL)
        self.assertEqual(data["ProgramArguments"][:2], ["/usr/bin/caffeinate", "-i"])
        self.assertEqual(data["ProgramArguments"][2:], ["/opt/homebrew/bin/python3", "-m", "cartouche_builder", "build", "--scheduled"])
        self.assertEqual(data["StartCalendarInterval"], {"Hour": 3, "Minute": 30})
        self.assertEqual(data["EnvironmentVariables"]["PYTHONPATH"], str(PACKAGE.parent))
        self.assertEqual(data["EnvironmentVariables"]["CARTOUCHE_BUILDER_HOME"], str(paths.root))

    def test_on_and_off(self):
        paths = Paths.default()
        schedule.sync(paths, True, 4, 5)
        written = plistlib.loads(schedule.agent_path().read_bytes())
        self.assertEqual(written["StartCalendarInterval"], {"Hour": 4, "Minute": 5})
        self.assertEqual(schedule.installed()["Label"], schedule.LABEL)
        schedule.sync(paths, False, 4, 5)
        self.assertFalse(schedule.agent_path().exists())
        self.assertIsNone(schedule.installed())
        # A file there Python cannot read, or no dictionary: none.
        schedule.agent_path().write_bytes(UNREADABLE_INFO_PLIST)
        self.assertIsNone(schedule.installed())
        schedule.agent_path().write_bytes(plistlib.dumps(["a list"]))
        self.assertIsNone(schedule.installed())

    def test_a_run_refused_is_not_in_the_settings(self):
        """macOS refuses the agent, in a LaunchAgents folder that is another
        account's: the settings stay as they were, and never say on for a
        run that is not there."""
        paths = Paths.default()
        configs.save(paths, configs.Config(sources="/dumps", games="/games"))
        config, before = configs.load(paths), configs.load(paths)
        config.schedule, config.schedule_hour = True, 4
        with refused_agent(), self.assertRaises(PermissionError):
            schedule.save(paths, config)
        self.assertEqual(configs.load(paths), before)
        self.assertIsNone(schedule.installed())
        schedule.save(paths, config)
        self.assertEqual((configs.load(paths).schedule, schedule.installed()["StartCalendarInterval"]), (True, {"Hour": 4, "Minute": 30}))
        # Another time refused: the run stays at the one it had, in both.
        config.schedule_hour = 5
        with refused_agent(), self.assertRaises(PermissionError):
            schedule.save(paths, config)
        self.assertEqual((configs.load(paths).schedule_hour, schedule.installed()["StartCalendarInterval"]["Hour"]), (4, 4))
        # A setting out of range: neither.
        config.schedule_hour = 24
        with self.assertRaises(ValueError):
            schedule.save(paths, config)
        self.assertEqual((configs.load(paths).schedule_hour, schedule.installed()["StartCalendarInterval"]["Hour"]), (4, 4))

    def test_what_the_player_reads_of_a_run_refused(self):
        """macOS's refusal of the agent alone: the folder that is not there
        yet, the file beside it, the one it takes the place of."""
        folder = schedule.agent_path().parent
        fresh = str(folder / ".agent.tmp")
        for refused in (PermissionError(errno.EACCES, "Permission denied", str(folder)), PermissionError(errno.EPERM, "Operation not permitted", fresh),
                        PermissionError(errno.EACCES, "Permission denied", fresh, None, str(schedule.agent_path()))):
            with self.subTest(error=refused):
                self.assertEqual(schedule.refused(refused), t("schedule.refused"))
        for other in (PermissionError(errno.EACCES, "Permission denied", str(self.tmp / "games" / "Odyssey.ipa")), PermissionError(errno.EACCES, "Permission denied"),
                      OSError(errno.ENOSPC, "No space left on device", fresh), ValueError("Permission denied")):
            with self.subTest(error=other):
                self.assertEqual(schedule.refused(other), "")

    def test_settings_a_full_disk_keeps_from_being_saved(self):
        """The run goes back to what the settings still say."""
        paths = Paths.default()
        configs.save(paths, configs.Config(sources="/dumps"))
        config = configs.load(paths)
        config.schedule = True
        full = mock.patch.object(configs, "save", side_effect=OSError(errno.ENOSPC, "No space left on device"))
        with full, self.assertRaises(OSError):
            schedule.save(paths, config)
        self.assertEqual((configs.load(paths).schedule, schedule.installed()), (False, None))

    def test_an_agent_is_written_whole_or_not_at_all(self):
        """A disk that fills up as the agent is written: the one that was
        there goes on, and nothing else is left in the folder."""
        paths = Paths.default()
        schedule.sync(paths, True, 4, 5)
        before = schedule.agent_path().read_bytes()

        def cut_short(path, data):
            path.touch()
            with path.open("wb"):
                raise OSError(errno.ENOSPC, "No space left on device")

        with mock.patch.object(Path, "write_bytes", cut_short), self.assertRaises(OSError):
            schedule.sync(paths, True, 6, 0)
        self.assertEqual(schedule.agent_path().read_bytes(), before)
        self.assertEqual([p.name for p in schedule.agent_path().parent.iterdir()], [schedule.agent_path().name])
        # With none there, the settings still ask for it at the next opening.
        schedule.sync(paths, False, 4, 5)
        config = configs.Config(schedule=True)
        configs.save(paths, config)
        with mock.patch.object(Path, "write_bytes", cut_short):
            schedule.follow_app(paths, config)
        self.assertEqual((config.schedule, configs.load(paths).schedule, schedule.installed()), (True, True, None))
        schedule.follow_app(paths, config)
        self.assertIsNotNone(schedule.installed())


class Commands(Home):
    def run_cli(self, *args):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = cli.main(list(args))
        return code, out.getvalue(), err.getvalue()

    def test_config_and_plan(self):
        remote = make_engine_remote(self.tmp / "remote", {MKW: "Mario Kart World"})
        sources, games = self.tmp / "sources", self.tmp / "games"
        make_dump(sources / "Mario Kart World", MKW)
        games.mkdir()
        self.assertEqual(self.run_cli("config", "sources", str(sources))[0], 0)
        self.assertEqual(self.run_cli("config", "games", str(games))[0], 0)
        self.assertEqual(self.run_cli("config", "engine_url", str(remote))[0], 0)
        self.assertEqual(self.run_cli("config", "jobs", "9")[0], 2)
        code, out, _ = self.run_cli("config", "sources")
        self.assertEqual(json.loads(out), str(sources))
        code, out, _ = self.run_cli("plan", "--json")
        self.assertEqual(code, 0, out)
        data = json.loads(out)
        self.assertEqual([g["title_id"] for g in data["games"]], [MKW])
        self.assertTrue(data["games"][0]["build"])
        code, out, _ = self.run_cli("status")
        self.assertIn("Mario Kart World", out)

    def test_blocked_without_folders(self):
        code, _, err = self.run_cli("plan")
        self.assertEqual(code, 3)
        self.assertIn("sources", err)

    def test_bad_title_ids(self):
        self.assertEqual(self.run_cli("build", "nope")[0], 2)

    def test_schedule(self):
        code, out, _ = self.run_cli("schedule", "on", "--at", "02:15")
        self.assertEqual(code, 0)
        self.assertIn("02:15", out)
        self.assertEqual(self.run_cli("schedule", "off")[0], 0)
        self.assertFalse(schedule.agent_path().exists())

    def test_the_nightly_run_by_its_settings(self):
        self.assertEqual(self.run_cli("config", "schedule", "true")[0], 0)
        self.assertEqual(self.run_cli("config", "schedule_hour", "25")[0], 2)
        self.assertEqual(self.run_cli("config", "schedule_hour", "5")[0], 0)
        self.assertEqual(schedule.installed()["StartCalendarInterval"], {"Hour": 5, "Minute": 30})
        with refused_agent():
            self.assertEqual(self.run_cli("schedule", "on", "--at", "02:15"), (3, "", t("schedule.refused") + "\n"))
        self.assertEqual(configs.load(Paths.default()).schedule_hour, 5)


if __name__ == "__main__":
    unittest.main()
