"""Checks telemetry/crashing.py, the list of nxnative's commits that crash a
game as it starts, against a stand-in for Cloudflare's API (standin.py)
whose D1 database holds sessions and builds as the Worker keeps them, and a
repository made here with a main and a fork's branch that merges it.

- a game three copies crash at one place, which an older commit ran, is
  listed since the first commit that crashes it, with the last it was
  played well from, as Hollow Knight: Silksong was on 25 December 2026;
- two copies, a game nobody played well before in that version, a game
  someone played well in between, and a crash later in the game list nothing;
- it is mended once three copies played it well from later commits, and a
  crash nobody met for a week leaves the list;
- a commit fewer than three copies share is never named, nor a copy, nor how
  many there are;
- the fork's own crash is its own, and its sessions count beside nxnative's;
- what the project read in nxnative's history (crashing-known.json) is
  listed as it is, and the sessions do not say it again; its form and its
  order are checked;
- without the secrets nothing is read; an export is read for the project
  alone, on as few copies as asked, and writes nothing;
- the workflow puts crashing.json, alone, beside nxnative's page.

Run from the repository root: python3 -m unittest discover -s telemetry/test -v
"""

import copy
import datetime as dt
import json
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
import uuid
from pathlib import Path

from standin import ACCOUNT, TOKEN, Cloudflare, environment, serve

HERE = Path(__file__).resolve().parent
SCRIPT = HERE.parent / "crashing.py"
KNOWN = HERE.parent / "crashing-known.json"
SCHEMA = HERE.parent / "schema.sql"
WORKFLOW = HERE.parents[1] / ".github" / "workflows" / "crashing.yml"
sys.path.insert(0, str(HERE.parent))
import crashing  # noqa: E402

SILKSONG = "010013C00E930000"
SENTINELS = "01003FC01670C000"
SENTINELS_JAPAN = "010045C014650000"
TODAY = "2026-12-25"
TEMPLATE = next(r for r in json.loads((HERE / "app-reports.json").read_text(encoding="utf-8"))["reports"]
                if r["kind"] == "session")
NXNATIVE = {"schema": 1, "nxnative": "0" * 40, "games": [
    {"titleId": SILKSONG, "name": "Hollow Knight: Silksong"},
    {"titleId": SENTINELS, "name": "13 Sentinels: Aegis Rim", "variants": [{"titleId": SENTINELS_JAPAN, "region": "japan"}]},
]}
# Where Silksong crashed from 24 to 27 December 2026, on an iPhone and on a Mac.
FILL = {"kind": "crash", "signal": 10, "pc": "tex_init_fill+0x170", "lr": "tex_init_fill+0xec"}
FILL_ON_A_MAC = {"kind": "crash", "signal": 10, "pc": "tex_init_fill+0x194"}


def history(folder: Path) -> tuple[list[str], list[str]]:
    """A repository in FOLDER whose main has ten commits, one after the
    other, and whose no-bc, the fork's branch, starts from the third,
    merges the seventh, then the last: its three commits of its own."""

    def git(*arguments: str) -> str:
        return subprocess.run(["git", "-C", str(folder), "-c", "user.name=nxnative", "-c", "user.email=nxnative@example.com", *arguments],
                              check=True, capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout.strip()

    folder.mkdir()
    git("init", "-q", "--bare")
    tree = git("hash-object", "-t", "tree", "-w", "/dev/null")
    main: list[str] = []
    for number in range(10):
        main.append(git("commit-tree", tree, "-m", f"nxnative {number}", *(["-p", main[-1]] if main else [])))
    fork = [git("commit-tree", tree, "-m", "no-bc 0", "-p", main[2])]
    fork.append(git("commit-tree", tree, "-m", "merge: nxnative 6", "-p", fork[0], "-p", main[6]))
    fork.append(git("commit-tree", tree, "-m", "merge: nxnative 9", "-p", fork[1], "-p", main[9]))
    git("update-ref", "refs/heads/main", main[-1])
    git("update-ref", "refs/heads/no-bc", fork[-1])
    return main, fork


class CrashingTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.place = Path(tempfile.mkdtemp())
        cls.addClassCleanup(shutil.rmtree, cls.place)
        cls.main, cls.fork = history(cls.place / "history")

    def setUp(self):
        self.cloudflare = Cloudflare()
        self.cloudflare.databases.append({"uuid": "d1-0", "name": "cartouche-telemetry", "jurisdiction": "eu"})
        lines = SCHEMA.read_text(encoding="utf-8").splitlines()
        self.cloudflare.sql.executescript("\n".join(line for line in lines if not line.lstrip().startswith("--")))
        self.server = serve(self.cloudflare)
        self.addCleanup(self.cloudflare.sql.close)
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.work)
        (self.work / "catalog").mkdir()
        (self.work / "catalog" / "nxnative.json").write_text(json.dumps(NXNATIVE), encoding="utf-8")
        # What the project read in the history: nothing, unless a test says so.
        self.know()
        self.copies = [str(uuid.uuid4()) for _ in range(12)]
        self.numbers = list(self.copies)

    # MARK: Helpers

    def know(self, *spans):
        self.known = self.work / "known.json"
        self.known.write_text(json.dumps({"schema": 1, "spans": list(spans)}), encoding="utf-8")

    def insert(self, report, day):
        self.numbers += [report["id"]] + ([report["session"]] if report.get("session") else [])
        self.cloudflare.sql.execute(
            "INSERT INTO reports (id, kind, install, day, seq, cartouche, device, ios, game, name, session, body) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (report["id"], report["kind"], report["install"], day, report["seq"], report["cartouche"], report["device"],
             report["ios"], report.get("game"), report.get("name"), report.get("session"), json.dumps(report)))

    def session(self, install, commit, day="2026-12-24", device="iPhone19,4", game=SILKSONG, version="1.0.27776", **fields):
        """A session of a game built from COMMIT, as the Worker keeps it."""
        report = copy.deepcopy(TEMPLATE)
        report.update(id=str(uuid.uuid4()), install=install, device=device, game=game, seq=1, session=str(uuid.uuid4()),
                      nxnative=commit[:12], gameVersion=version, end={"kind": "quit"}, minutes=30.0, frames=54000, reader=5)
        for key, value in fields.items():
            if value is None:
                report.pop(key, None)
            else:
                report[key] = value
        self.insert(report, day)

    def crash(self, install, commit, end=None, **fields):
        """A game that crashed on its first frame, as Silksong did."""
        self.session(install, commit, end=end or FILL, **{"minutes": 0.0, "frames": None, "fps": None, **fields})

    def built(self, install, commit, day="2026-12-24"):
        self.insert({"schema": 1, "kind": "event", "id": str(uuid.uuid4()), "install": install, "seq": 1, "cartouche": "0.16.0",
                     "device": "Mac16,12", "ios": "27.2", "language": "en", "name": "builder.built", "game": SENTINELS,
                     "fields": {"nxnative": commit[:12]}}, day)

    def silksong(self):
        """Silksong as three copies met it: played well by them all from
        main's third commit, then crashing from its fifth on, in three
        versions of the game, on two iPhones and a Mac."""
        for mine, version, end, device in zip(self.copies, ("1.0.27776", "1.0.28324", "1.1.33182"), (FILL, FILL, FILL_ON_A_MAC),
                                              ("iPhone18,2", "iPhone19,4", "Mac16,12")):
            self.session(mine, self.main[2], day="2026-12-17", version=version, device=device)
            self.crash(mine, self.main[4], end=end, version=version, device=device)

    def run_script(self, *arguments, secrets=True, code=0):
        values = {"GITHUB_OUTPUT": str(self.work / "output"), "GITHUB_STEP_SUMMARY": str(self.work / "summary.md")}
        if secrets:
            values.update(CLOUDFLARE_API_TOKEN=TOKEN, CLOUDFLARE_ACCOUNT_ID=ACCOUNT)
        # The list of what is known is the module's own: a test's in its place.
        start = f"import sys; sys.path.insert(0, {str(HERE.parent)!r}); import crashing, pathlib; " \
                f"crashing.listed.__defaults__ = (crashing.COPIES, pathlib.Path({str(self.known)!r})); sys.exit(crashing.main())"
        result = subprocess.run([sys.executable, "-c", start, "--catalog", str(self.work / "catalog"), "--history", str(self.place / "history"),
                                 "--today", TODAY, "--out", str(self.work / "list"), *arguments],
                                env=environment(self.server, **values), capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, code, result.stderr)
        return result

    def spans(self, *arguments):
        """The list, once the script ran; what it says and prints names no
        copy, session or report, nor how many there were."""
        shutil.rmtree(self.work / "list", ignore_errors=True)
        result = self.run_script(*arguments)
        text = (self.work / "list" / "crashing.json").read_text(encoding="utf-8")
        said = text + result.stdout + result.stderr + (self.work / "summary.md").read_text(encoding="utf-8")
        for number in self.numbers:
            self.assertNotIn(number, said)
            self.assertNotIn(number[:8], said)
        self.assertNotRegex(said, r"\d+ (copies|sessions|crashes|iPhones|Macs)")
        found = json.loads(text)
        self.assertEqual(found["schema"], 1)
        return found["spans"]

    def listed_as(self, since, mended=None, good=None, game=SILKSONG, name="Hollow Knight: Silksong"):
        return {"games": [{"titleId": game, "name": name}], "since": since, "mended": mended, "good": good or {}}

    # MARK: A game that crashes

    def test_a_game_three_copies_crash_that_an_older_commit_ran_is_listed(self):
        self.silksong()
        self.assertEqual(self.spans(), [self.listed_as(self.main[4], good={"nxnative": self.main[2]})])
        self.assertEqual((self.work / "output").read_text(encoding="utf-8"), "written=true\n")
        self.assertIn(f"| Hollow Knight: Silksong `{SILKSONG}` | `{self.main[4][:12]}` | not yet | `{self.main[2][:12]}` of nxnative |",
                      (self.work / "summary.md").read_text(encoding="utf-8"))

    def test_two_copies_are_too_few_and_nothing_is_said_of_them(self):
        for mine in self.copies[:2]:
            self.session(mine, self.main[2])
            for _ in range(5):
                self.crash(mine, self.main[4])
        self.session(self.copies[2], self.main[2])
        self.assertEqual(self.spans(), [])
        said = (self.work / "summary.md").read_text(encoding="utf-8")
        self.assertIn("None is known.", said)
        self.assertNotIn("Silksong", said)

    def test_a_game_nobody_played_well_before_in_that_version_is_not_the_commits(self):
        """Hollow Knight 1.3.2, on 4 December 2026: the game without its
        update crashed at one address of its own code, where 1.5 ran."""
        end = {"kind": "crash", "signal": 11, "pc": "sdk+0x3970d0"}
        for mine in self.copies[:3]:
            self.session(mine, self.main[2], version="1.5.12620")
            self.crash(mine, self.main[4], end=end, version="1.3.2")
        self.assertEqual(self.spans(), [])

    def test_one_address_of_the_games_own_code_is_another_place_in_another_version(self):
        for mine, version in zip(self.copies, ("1.0", "1.1", "1.2")):
            self.session(mine, self.main[2], version=version)
            self.crash(mine, self.main[4], end={"kind": "crash", "signal": 11, "pc": "main+0x6da824"}, version=version)
        self.assertEqual(self.spans(), [])
        # In one version of the game, it is one place.
        for mine in self.copies[:3]:
            self.crash(mine, self.main[4], end={"kind": "crash", "signal": 11, "pc": "main+0x6da824"}, version="1.1")
        self.assertEqual(self.spans(), [self.listed_as(self.main[4], good={"nxnative": self.main[2]})])

    def test_a_game_someone_played_well_in_between_is_not_the_commits(self):
        self.silksong()
        self.crash(self.copies[0], self.main[6])
        self.session(self.copies[3], self.main[5], version="1.0.30000")
        self.assertEqual(self.spans(), [])

    def test_a_crash_later_in_the_game_or_for_want_of_room_does_not_count(self):
        for fields in ({"minutes": 12.0, "frames": 4000, "end": FILL}, {"minutes": 4.0, "frames": 14000, "end": FILL},
                       {"minutes": 0.0, "frames": None, "end": {**FILL, "cause": "diskFull"}}, {"minutes": 0.0, "frames": None}):
            with self.subTest(fields=fields):
                self.cloudflare.sql.execute("DELETE FROM reports")
                for mine in self.copies[:3]:
                    self.session(mine, self.main[2])
                    self.session(mine, self.main[4], **fields)
                self.assertEqual(self.spans(), [])

    def test_the_sessions_that_say_nothing_of_nxnative_do_not_count(self):
        for mine in self.copies[:3]:
            self.session(mine, self.main[2])
        self.crash(self.copies[0], self.main[4])
        # An iPhone without BC textures, a game without the memory it needs, a build with changes of its own, and a
        # commit that is neither nxnative's nor its fork's.
        self.crash(self.copies[4], self.main[4], device="iPhone15,4")
        self.crash(self.copies[5], self.main[4], memoryLimitMiB=8192, process={"limitMiB": 3376, "peakMiB": 3300})
        self.crash(self.copies[6], self.main[4], nxnativeChanged=True)
        self.crash(self.copies[7], "f" * 40)
        self.assertEqual(self.spans(), [])

    def test_a_game_without_frames_was_played_well_once_it_ran_long(self):
        for mine in self.copies[:3]:
            self.session(mine, self.main[2], frames=None, fps=None, minutes=20.0)
            self.crash(mine, self.main[4])
        self.assertEqual(self.spans(), [self.listed_as(self.main[4], good={"nxnative": self.main[2]})])

    def test_a_copy_of_another_region_crashes_as_its_game_does(self):
        for mine, title in zip(self.copies, (SENTINELS, SENTINELS_JAPAN, SENTINELS)):
            self.session(mine, self.main[2], game=title)
            self.crash(mine, self.main[4], game=title)
        [span] = self.spans()
        self.assertEqual(span["games"], [{"titleId": SENTINELS, "name": "13 Sentinels: Aegis Rim"},
                                         {"titleId": SENTINELS_JAPAN, "name": "13 Sentinels: Aegis Rim"}])

    # MARK: The end of it

    def test_it_is_mended_once_three_copies_played_it_well_from_later_commits(self):
        self.silksong()
        self.crash(self.copies[0], self.main[5])
        for mine in self.copies[:2]:
            self.session(mine, self.main[7], day="2026-12-25")
        self.assertEqual([span["mended"] for span in self.spans()], [None])
        # A version of the game that never crashed says nothing of the crash.
        self.session(self.copies[3], self.main[7], day="2026-12-25", version="1.0.30000")
        self.assertEqual([span["mended"] for span in self.spans()], [None])
        self.session(self.copies[2], self.main[8], day="2026-12-25", version="1.1.33182")
        # The seventh commit, that three copies share, is the first that ran it.
        self.assertEqual(self.spans(), [self.listed_as(self.main[4], mended=self.main[7], good={"nxnative": self.main[2]})])

    def test_a_crash_nobody_met_for_a_week_leaves_the_list_unless_it_is_mended(self):
        self.silksong()
        self.assertEqual(len(self.spans("--today", "2026-12-31")), 1)
        self.assertEqual(self.spans("--today", "2027-01-01"), [])
        # The first crash that says it is not over puts it back.
        self.crash(self.copies[1], self.main[8], day="2027-01-02", version="1.0.28324")
        self.assertEqual([span["since"] for span in self.spans("--today", "2027-01-02")], [self.main[4]])
        for mine in self.copies[:3]:
            self.session(mine, self.main[9], day="2027-01-03")
        self.assertEqual([span["mended"] for span in self.spans("--today", "2027-01-12")], [self.main[9]])
        # Only the sessions of the last 28 days are read.
        self.assertEqual(self.spans("--today", "2027-02-20"), [])

    # MARK: What is named

    def test_a_commit_fewer_than_three_copies_share_is_not_named(self):
        for mine, commit in zip(self.copies, (self.main[4], self.main[5], self.main[6])):
            self.session(mine, self.main[1], day="2026-12-17")
            self.session(mine, self.main[2] if mine == self.copies[0] else self.main[0], day="2026-12-17")
            self.crash(mine, commit)
        # Each crashed from a commit of its own: no commit can be named, nor is one.
        self.assertEqual(self.spans(), [])
        # Three Macs built other games from the eighth: the oldest that can be named.
        for mine in self.copies[4:7]:
            self.built(mine, self.main[7])
        self.assertEqual(self.spans(), [self.listed_as(self.main[7], good={"nxnative": self.main[1]})])
        text = (self.work / "list" / "crashing.json").read_text(encoding="utf-8")
        for commit in (self.main[2], self.main[4], self.main[5], self.main[6]):
            self.assertNotIn(commit[:12], text)

    def test_what_fewer_than_three_copies_played_well_from_is_not_said(self):
        self.silksong()
        self.cloudflare.sql.execute("DELETE FROM reports WHERE day = '2026-12-17'")
        self.session(self.copies[0], self.main[2])
        for mine in self.copies[4:7]:
            self.built(mine, self.main[2])
        self.assertEqual(self.spans(), [self.listed_as(self.main[4])])

    # MARK: nxnative's fork

    def test_the_forks_sessions_count_beside_nxnatives(self):
        """An iPhone without BC plays what the fork builds, which has the
        commit that crashes once it merged it."""
        self.silksong()
        self.cloudflare.sql.execute("DELETE FROM reports WHERE install = ?", (self.copies[2],))
        self.assertEqual(self.spans(), [])
        for mine in self.copies[4:7]:
            self.session(mine, self.fork[0], device="iPhone15,4", bcTextures="converted", day="2026-12-17")
        self.crash(self.copies[4], self.fork[1], device="iPhone15,4", bcTextures="converted")
        # The fork's commit is shared, nxnative's that crashes is not: a later one of nxnative's own is named, since a
        # Mac that builds from nxnative's main has none of the fork's.
        for mine in self.copies[5:8]:
            self.built(mine, self.fork[1])
            self.built(mine, self.main[8])
        self.assertEqual(self.spans(), [self.listed_as(self.main[8], good={"nxnative-nobc": self.fork[0]})])
        self.built(self.copies[8], self.main[4])
        # Since nxnative's commit, for the fork too; it ran the game before it merged it.
        self.assertEqual(self.spans(), [self.listed_as(self.main[4], good={"nxnative-nobc": self.fork[0]})])

    def test_what_the_fork_runs_still_crashes_from_nxnatives_commit(self):
        self.silksong()
        self.crash(self.copies[0], self.main[8])
        self.session(self.copies[4], self.fork[1], device="iPhone15,4", bcTextures="converted")
        self.assertEqual([span["since"] for span in self.spans()], [self.main[4]])

    def test_a_crash_of_the_forks_own_is_its_own(self):
        for mine in self.copies[:3]:
            self.session(mine, self.fork[0], device="iPhone15,4", bcTextures="converted", day="2026-12-17")
            self.crash(mine, self.fork[1], device="iPhone15,4", bcTextures="converted")
            # nxnative's builds run it, of the same commits.
            self.session(self.copies[4], self.main[6])
        self.assertEqual(self.spans(), [self.listed_as(self.fork[1], good={"nxnative-nobc": self.fork[0]})])

    def test_nxnatives_history_is_enough_when_the_forks_is_missing(self):
        self.silksong()
        alone = self.work / "alone"
        shutil.copytree(self.place / "history", alone)
        subprocess.run(["git", "-C", str(alone), "update-ref", "-d", "refs/heads/no-bc"], check=True)
        self.assertEqual([span["since"] for span in self.spans("--history", str(alone))], [self.main[4]])

    # MARK: What the project read in nxnative's history

    def test_what_is_known_is_listed_as_it_is_and_not_told_again(self):
        self.silksong()
        self.know({"games": [{"titleId": SILKSONG, "name": "Hollow Knight: Silksong"}, {"titleId": "01007A101AD02000", "name": "SULFUR"}],
                   "since": self.main[3], "mended": self.main[7], "why": "seedds/nxnative#4528"})
        known = {"games": [{"titleId": SILKSONG, "name": "Hollow Knight: Silksong"}, {"titleId": "01007A101AD02000", "name": "SULFUR"}],
                 "since": self.main[3], "mended": self.main[7], "good": {}}
        self.assertEqual(self.spans(), [known])
        # A crash after the commit said to mend it is another one.
        for mine in self.copies[:3]:
            self.crash(mine, self.main[8], day="2026-12-25")
        self.assertEqual(self.spans(), [known, self.listed_as(self.main[8], good={"nxnative": self.main[2]})])

    def test_what_is_known_is_in_its_form_and_in_the_historys_order(self):
        game = [{"titleId": SILKSONG, "name": "Hollow Knight: Silksong"}]
        good = {"games": game, "since": self.main[4], "mended": self.main[7], "good": {"nxnative": self.main[3]}}
        self.know(good)
        found = crashing.known(self.known, crashing.History(self.place / "history"))
        self.assertEqual([span["since"] for span in found], [self.main[4]])
        for wrong, said in (({"since": self.main[4][:12]}, "of another form"), ({"games": []}, "of another form"),
                            ({"games": [{"titleId": "Silksong", "name": "Silksong"}]}, "of another form"),
                            ({"good": {"another": self.main[3]}}, "of another form"),
                            ({"since": "f" * 40}, "does not have"), ({"mended": self.main[3]}, "does not come after"),
                            ({"mended": self.main[4]}, "does not come after"), ({"good": {"nxnative": self.main[5]}}, "it says they ran from")):
            with self.subTest(wrong=wrong):
                self.know({**good, **wrong})
                result = self.run_script(code=1)
                self.assertIn("::error::known.json", result.stderr)
                self.assertIn(said, result.stderr)
                self.assertFalse((self.work / "list").exists())

    def test_the_projects_own_file_is_in_its_form(self):
        spans = crashing.known(KNOWN)
        self.assertEqual([[game["titleId"] for game in span["games"]] for span in spans][:2],
                         [["01004D300C5AE000"], [SILKSONG, "01007A101AD02000"]])
        for span in spans:
            self.assertTrue(span["why"].endswith("."), span)

    # MARK: The secrets, an export, the workflow

    def test_without_the_secrets_nothing_is_read(self):
        self.silksong()
        result = self.run_script(secrets=False)
        self.assertIn("not set", result.stdout)
        self.assertEqual((self.work / "output").read_text(encoding="utf-8"), "written=false\n")
        self.assertEqual(self.cloudflare.calls, [])
        self.assertFalse((self.work / "list").exists())

    def test_fewer_copies_are_never_asked_of_the_database(self):
        self.assertIn("--copies is for an export", self.run_script("--copies", "1", code=2).stderr)
        self.assertEqual(self.cloudflare.calls, [])

    def test_an_export_tells_the_project_what_one_player_met(self):
        """Too few copies had measured Kirby's crash, in December 2026."""
        kirby, end = "01004D300C5AE000", {"kind": "crash", "signal": 11, "pc": "main+0x6da824"}
        self.session(self.copies[0], self.main[2], game=kirby, version="1.1.0")
        for _ in range(5):
            self.crash(self.copies[0], self.main[4], game=kirby, version="1.1.0", end=end)
        path = self.work / "telemetry.sqlite"
        export = sqlite3.connect(path)
        export.execute("CREATE TABLE reports (n INTEGER PRIMARY KEY, kind, day, install, seq, cartouche, device, ios, game, name, session, body)")
        rows = self.cloudflare.sql.execute("SELECT kind, day, install, seq, cartouche, device, ios, game, name, session, body FROM reports")
        export.executemany("INSERT INTO reports (kind, day, install, seq, cartouche, device, ios, game, name, session, body) "
                           "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", [tuple(row) for row in rows])
        export.commit()
        export.close()
        self.assertEqual(self.run_script("--export", str(path), secrets=False).stdout, "")
        said = self.run_script("--export", str(path), "--copies", "1", secrets=False).stdout
        self.assertIn("5 crashes on 1 copies from 2026-12-24 to 2026-12-24", said)
        self.assertIn(kirby, said)
        self.assertIn(self.main[4], said)
        self.assertFalse((self.work / "list").exists())

    def test_the_workflow_puts_the_list_alone_beside_nxnatives_page(self):
        text = WORKFLOW.read_text(encoding="utf-8")
        nxnatives = (WORKFLOW.parent / "nxnative.yml").read_text(encoding="utf-8")
        branch, group = "BRANCH: nxnative-measurements\n", "group: nxnative-page\n"
        for said in (branch, group):
            self.assertIn(said, text)
            self.assertIn(said, nxnatives)
        self.assertEqual(re.findall(r"git add (.*)", text), ["crashing.json"])
        # The secret goes to the step that reads the database, not to the one that reads nxnative's history.
        steps = text.split("      - ")
        self.assertEqual([("CLOUDFLARE_D1_READ_TOKEN }}" in step, "seedds/nxnative.git" in step) for step in steps
                          if "CLOUDFLARE_D1_READ_TOKEN }}" in step or "seedds/nxnative.git" in step], [(False, True), (True, False)])
        # Cartouche Cloud looks at four in the morning, UTC (its worker/updates.js, LOOK_HOUR): after the list, with
        # the time a schedule of GitHub's may be late.
        hours = [int(hour) for hour in re.findall(r'- cron: "\d+ (\d+) \* \* \*"', text)]
        self.assertTrue(any(1 <= hour <= 2 for hour in hours), hours)


if __name__ == "__main__":
    unittest.main()
