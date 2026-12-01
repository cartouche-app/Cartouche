"""Checks telemetry/nobc.py, the weekly page for the developers of
nxnative-nobc, a separate fork of nxnative, against the same stand-in for
Cloudflare's API as nxnative's page (test_nxnative.py):

- on an iPhone whose GPU reads no BC texture, only the sessions of a build
  that converts them count, and three installs make a line, as on
  nxnative's page; a session whose build does not convert, one on a GPU
  that reads BC and one on a Mac count for none;
- the sessions without Increased Memory Limit and those of changed builds
  are set apart;
- fewer than three installs say only that they were too few, never how
  many sessions or hours;
- the Macs that build from nxnative-nobc, as each last started, are the
  page's: their plays, their sessions and their builds, by commit; a Mac
  of nxnative or of another fork counts for none;
- the devices: the iPhones without BC, and the models that played a build
  that converts, of three installs or more;
- no install's, session's or report's number is ever written;
- without the secrets, nothing is read.

Run from the repository root: python3 -m unittest discover -s telemetry/test -v
"""

import subprocess
import sys
import unittest

import test_nxnative as nxnative
from standin import ACCOUNT, TOKEN, environment
from test_nxnative import MKW, MKW_NAME, SENTINELS, TODAY, rows

PAGE = nxnative.HERE.parent / "nobc.py"
# An iPhone whose GPU reads no BC texture, and one whose GPU reads them.
WITHOUT_BC = "iPhone15,4"
WITH_BC = "iPhone19,4"


class NobcPageTest(unittest.TestCase):
    # The stand-in's database and the reports' helpers are nxnative's page's.
    setUp = nxnative.NxnativePageTest.setUp
    session = nxnative.NxnativePageTest.session
    event = nxnative.NxnativePageTest.event
    insert = nxnative.NxnativePageTest.insert
    page = nxnative.NxnativePageTest.page
    output = nxnative.NxnativePageTest.output

    def converted(self, install, device=WITHOUT_BC, **fields):
        """A session of a build that converts, on a GPU without BC."""
        return self.session(install, device=device, bcTextures="converted", **fields)

    def run_page(self, secrets=True):
        values = {"GITHUB_OUTPUT": str(self.work / "output"), "GITHUB_STEP_SUMMARY": str(self.work / "summary.md")}
        if secrets:
            values.update(CLOUDFLARE_API_TOKEN=TOKEN, CLOUDFLARE_ACCOUNT_ID=ACCOUNT)
        result = subprocess.run(
            [sys.executable, str(PAGE), "--catalog", str(self.catalog), "--out", str(self.work / "page"),
             "--today", TODAY],
            env=environment(self.server, **values), capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result

    # MARK: iPhones

    def test_only_the_sessions_of_builds_that_convert_count(self):
        for phone, fps in zip(self.phones[:3], (28.0, 29.0, 30.0)):
            self.converted(phone, fps={"median": fps, "low5": fps - 6})
        # A build that does not convert, which nxnative's check refused.
        for phone in self.phones[3:6]:
            self.session(phone, device=WITHOUT_BC, bcTextures="unconverted", game=SENTINELS)
        # A GPU that reads BC: Cartouche does not read the build, and the session is nxnative's.
        for phone in self.phones[6:9]:
            self.session(phone, device=WITH_BC, bcTextures=None, game=SENTINELS)
        result = self.run_page()
        self.assertEqual(self.output(), "written=true\n")
        page = self.page()
        self.assertTrue(page.startswith("# nxnative-nobc's games on players' iPhones and Macs\n"))
        self.assertIn("[nxnative-nobc](https://github.com/mianmuhammadse/nxnative-nobc), a separate fork of nxnative "
                      "by mianmuhammadse, from 2026-11-10 to 2026-11-11", page)
        self.assertIn("3 game sessions of such builds from 3 installs, 1.8 hours of play. 3 of the 3 sessions that "
                      "count name their commit.", page)
        figures = {"Installs": "3", "Sessions": "3", "FPS median": "29.0", "FPS slowest 5%": "23.0"}
        by_game = rows(page, "By game")
        self.assertEqual([{key: row[key] for key in ["Game", "nxnative-nobc", *figures]} for row in by_game],
                         [{"Game": MKW_NAME, "nxnative-nobc": "`6c3aeb3d70a1`", **figures}])
        self.assertEqual([(row["Model"], row["Installs"]) for row in rows(page, "By game and model")],
                         [(f"`{WITHOUT_BC}`", "3")])
        self.assertEqual([(row["nxnative-nobc"], row["Shader chain"])
                          for row in rows(page, "By game and nxnative-nobc commit")],
                         [("`6c3aeb3d70a1`", "`844bf1a5ea8f`")])
        for left_out in (SENTINELS, "13 Sentinels", WITH_BC):
            self.assertNotIn(left_out, page)
        self.assertIn("The page goes on the branch `nxnative-nobc-measurements`.", result.stdout)
        summary = (self.work / "summary.md").read_text(encoding="utf-8")
        self.assertIn("3 sessions of builds that convert, from 3 installs; 1 games", summary)

    def test_an_ipad_whose_build_converts_counts(self):
        """Cartouche reads the build on any GPU without BC, an iPad's with
        the A16 too, which its model does not tell the server."""
        for tablet in self.phones[:3]:
            self.converted(tablet, device="iPad15,7")
        self.run_page()
        self.assertEqual([(row["Model"], row["Installs"]) for row in rows(self.page(), "By game and model")],
                         [("`iPad15,7`", "3")])

    def test_sessions_that_are_not_the_forks_doing_are_set_apart(self):
        for phone in self.phones[:3]:
            self.converted(phone)
        for phone in self.phones[3:6]:
            self.converted(phone, memoryLimitMiB=6144, process={"limitMiB": 3376, "peakMiB": 3300})
        for phone in self.phones[6:8]:
            self.converted(phone, nxnativeChanged=True)
        self.run_page()
        page = self.page()
        self.assertEqual([(row["Game"], row["Installs"]) for row in rows(page, "By game")], [(MKW_NAME, "3")])
        self.assertIn(
            "Set apart: 3 sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, "
            "from 3 installs; sessions of builds with changes of their own, from fewer than 3 installs.", page)
        self.assertIn("8 game sessions of such builds from 8 installs", page)

    def test_fewer_than_three_installs_say_nothing_of_their_sessions(self):
        """The first days: three iPhones of three models, and two Macs."""
        self.converted(self.phones[0], device="iPhone14,5")
        self.converted(self.phones[0], device="iPhone14,5", game=SENTINELS)
        self.converted(self.phones[1], device="iPhone15,4", game=SENTINELS)
        self.run_page()
        page = self.page()
        self.assertIn("Builds that convert were played on fewer than 3 installs: too few to say more of them.", page)
        self.assertNotIn("game sessions", page)
        self.assertNotIn("hours of play", page)
        self.assertIn("No game was played from a build that converts on 3 installs or more.", page)
        for left_out in ("iPhone14,5", "iPhone15,4", SENTINELS, MKW):
            self.assertNotIn(left_out, page)
        # Nor does the run's summary, which is public too.
        summary = (self.work / "summary.md").read_text(encoding="utf-8")
        self.assertIn("Sessions of builds that convert, from fewer than 3 installs;", summary)
        self.assertNotIn("3 sessions", summary)

    def test_three_installs_of_three_models_name_no_game_and_no_model(self):
        for phone, device, game in zip(self.phones[:3], ("iPhone14,5", "iPhone15,4", "iPad14,1"),
                                       (MKW, SENTINELS, MKW)):
            self.converted(phone, device=device, game=game)
        for phone, device in zip(self.phones[:3], ("iPhone14,5", "iPhone15,4", "iPhone15,4")):
            self.event(phone, "app.opened", device=device, ios="26.1")
        self.run_page()
        page = self.page()
        self.assertIn("3 game sessions of such builds from 3 installs", page)
        self.assertEqual(rows(page, "By game"), [])
        self.assertIn("No game was played from a build that converts on 3 installs or more.", page)
        self.assertIn("The installs on iPhones whose GPU reads no BC texture (A16 and older) that started Cartouche, "
                      "as each last did: 3 installs.", page)
        self.assertIn("- Models: none on 3 installs or more.", page)
        self.assertIn("- iOS: 26.1 3.", page)
        self.assertIn("- The models that played a build that converts: none on 3 installs or more.", page)
        for left_out in ("iPhone14,5", "iPhone15,4", "iPad14,1", SENTINELS, MKW):
            self.assertNotIn(left_out, page)

    def test_devices_name_the_models_three_installs_share(self):
        for phone in self.phones[:3]:
            self.converted(phone)
            self.event(phone, "app.opened", device=WITHOUT_BC, ios="26.2.1")
        # An iPhone whose GPU reads BC is not this page's.
        for phone in self.phones[3:6]:
            self.event(phone, "app.opened", device=WITH_BC, ios="26.2")
        self.run_page()
        page = self.page()
        self.assertIn("as each last did: 3 installs.", page)
        self.assertIn(f"- Models: `{WITHOUT_BC}` 3.", page)
        self.assertIn("- iOS: 26.2 3.", page)
        self.assertIn(f"- The models that played a build that converts: `{WITHOUT_BC}` 3.", page)
        self.assertNotIn(WITH_BC, page)

    # MARK: Macs

    def test_the_macs_that_build_from_the_fork_are_the_pages(self):
        def on_a_mac(mac, **fields):
            self.session(mac, device="Mac16,12", ios="26.6", memoryLimitMiB=None, increasedMemoryLimit=None,
                         thermal=None, bcTextures=None, end={"kind": "quit"}, **fields)

        # Three Macs build from nxnative-nobc, as they last started.
        for mac in self.macs[:3]:
            self.event(mac, "builder.opened", nxnative="bbbbbbbbbbbb", forkOfNxnative=True, noBC=True, seq=5)
        # One built from nxnative before.
        self.event(self.macs[0], "builder.opened", nxnative="aaaaaaaaaaaa", forkOfNxnative=False, noBC=False,
                   day="2026-11-01", seq=1)
        # One built from it before, and from nxnative now; one follows another fork; one, nxnative.
        self.event(self.macs[3], "builder.opened", forkOfNxnative=True, noBC=True, day="2026-11-01", seq=1)
        self.event(self.macs[3], "builder.opened", forkOfNxnative=False, noBC=False, seq=2)
        self.event(self.macs[4], "builder.opened", forkOfNxnative=True, noBC=False)
        self.event(self.macs[5], "builder.opened", forkOfNxnative=False, noBC=False)
        for mac, fps in zip(self.macs, (58.0, 59.0, 60.0, 61.0, 62.0, 63.0)):
            on_a_mac(mac, fps={"median": fps, "low5": fps - 6})
            self.event(mac, "builder.played", game=MKW, ended="quit", seconds=600, seq=6)
            self.event(mac, "builder.built", game=MKW, nxnative="bbbbbbbbbbbb", seconds=1800, seq=7)
            self.event(mac, "builder.macBuilt", game=MKW, nxnative="bbbbbbbbbbbb", seconds=300, seq=8)
        self.run_page()
        page = self.page()
        self.assertIn("The Macs whose Cartouche Builder builds the games from nxnative-nobc, as **Build for** chooses "
                      "it for an iPhone without BC, as each last started: 3 Macs.", page)
        self.assertIn("3 plays of 1 game on 3 Macs, 0.5 hours.", page)
        self.assertEqual([(row["Game"], row["Macs"], row["Plays"]) for row in rows(page, "Played on players' Macs")],
                         [(MKW_NAME, "3", "3")])
        measured = rows(page, "Measured on players' Macs")
        self.assertEqual([(r["Game"], r["nxnative-nobc"], r["Macs"], r["FPS median"]) for r in measured],
                         [(MKW_NAME, "`6c3aeb3d70a1`", "3", "59.0")])
        self.assertNotIn("Reached serious heat", measured[0])
        self.assertEqual(rows(page, "IPAs built on players' Macs, by nxnative-nobc commit"), [
            {"nxnative-nobc": "`bbbbbbbbbbbb`", "Macs": "3", "Built": "3", "Failed": "0", "Regressions": "0",
             "Where they failed": "–"}])
        self.assertIn("In all, from 1 nxnative-nobc commit: 3 IPAs of 1 game built on 3 Macs, in a median of 30 "
                      "minutes; none failed.", page)
        self.assertEqual([(r["nxnative-nobc"], r["Macs"], r["Built"])
                          for r in rows(page, "Mac apps built on players' Macs, by nxnative-nobc commit")],
                         [("`bbbbbbbbbbbb`", "3", "3")])
        # No iPhone played a build that converts.
        self.assertIn("Builds that convert were played on 0 installs: too few to say more of them.", page)
        self.assertNotIn("Mac16,12", page)

    def test_two_macs_on_the_fork_make_no_line(self):
        for mac in self.macs[:2]:
            self.event(mac, "builder.opened", forkOfNxnative=True, noBC=True)
            self.event(mac, "builder.played", game=MKW, ended="quit", seconds=600, seq=2)
            self.event(mac, "builder.built", game=MKW, nxnative="bbbbbbbbbbbb", seconds=1800, seq=3)
        self.run_page()
        page = self.page()
        self.assertIn("as each last started: fewer than 3 Macs.", page)
        summary = (self.work / "summary.md").read_text(encoding="utf-8")
        self.assertIn("fewer than 3 Macs build from nxnative-nobc.", summary)
        self.assertIn("No game was played on 3 Macs or more.", page)
        self.assertIn("No nxnative-nobc commit was built on 3 Macs or more.", page)
        for left_out in ("bbbbbbbbbbbb", MKW):
            self.assertNotIn(left_out, page)

    # MARK: What is never written

    def test_no_installs_sessions_or_reports_number_is_written(self):
        for phone in self.phones[:4]:
            self.converted(phone, end={"kind": "crash", "signal": 11, "pc": "0x1", "lr": "0x2"})
        for mac in self.macs[:3]:
            self.event(mac, "builder.opened", forkOfNxnative=True, noBC=True)
            self.event(mac, "builder.failed", game=MKW, nxnative="bbbbbbbbbbbb", stage="shader split", seq=2)
        self.run_page()
        page = self.page()
        self.assertTrue(self.ids)
        for number in self.ids:
            self.assertNotIn(number, page)
        self.assertEqual([(row["Game"], row["Signal or exit"], row["nxnative-nobc"])
                          for row in nxnative.tables(page, "Crashes")[0]],
                         [(MKW_NAME, "SIGSEGV", "`6c3aeb3d70a1`")])

    def test_a_week_without_sessions_still_makes_a_page(self):
        self.run_page()
        self.assertEqual(self.output(), "written=true\n")
        page = self.page()
        self.assertIn("from 2026-10-15 to 2026-11-11:", page)
        for said in ("Builds that convert were played on 0 installs: too few to say more of them.",
                     "No game was played from a build that converts on 3 installs or more.",
                     "No game crashed with one signal or exit code and cause on 3 installs or more.",
                     "as each last started: 0 Macs.", "No game was played on 3 Macs or more.",
                     "No game was measured on 3 Macs or more.", "No nxnative-nobc commit was built on 3 Macs or more.",
                     "No nxnative-nobc commit was built for the Mac on 3 Macs or more.",
                     "https://github.com/cartouche-app/Cartouche/blob/nxnative-measurements/README.md"
                     "#how-it-is-summed-up"):
            self.assertIn(said, page)

    def test_without_the_secrets_nothing_is_read(self):
        result = self.run_page(secrets=False)
        self.assertEqual(self.output(), "written=false\n")
        self.assertIn("no measurement was read", result.stdout)
        self.assertFalse((self.work / "page").exists())
        self.assertEqual(self.cloudflare.calls, [])


if __name__ == "__main__":
    unittest.main()
