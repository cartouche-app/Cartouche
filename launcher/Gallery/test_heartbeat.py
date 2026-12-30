"""A line a minute while a build says nothing, with what the Mac has left of
its memory and disk: heartbeat.py, which build.sh builds the gallery
through, for uitests.sh and capture.sh, and the harness's own in
launcher/Harness/harness.sh, which also shuts its simulator down for the
iPad's step after it. A step silent for 9 or 10 minutes was taken for a
stuck run and cancelled by hand, on 13 and 14 November, and runs went on
being cancelled in their iPad step on GitHub's Macs, by no one known.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'

The scripts' steps run here as the scripts have them, with a stand-in
xcodebuild that says nothing for a while, a stand-in memory_pressure, and a
fifth of a second for a minute.
"""

import io
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))

import heartbeat  # noqa: E402

# The seconds that stand for a minute here.
PERIOD = 0.2


def said_lines(printed, what):
    """(seconds, what the Mac has left) of each line that says WHAT goes on."""
    return [(int(seconds), left) for seconds, left
            in re.findall(rf"^   still {re.escape(what)}: (\d+) s(?: \(([^()]*)\))?$", printed, re.M)]


def beats(printed, what):
    """The seconds of each line that says WHAT goes on."""
    return [seconds for seconds, _ in said_lines(printed, what)]


def lefts(printed, what):
    """What each line that says WHAT goes on says the Mac has left."""
    return [left for _, left in said_lines(printed, what)]


def tools(directory, **scripts):
    """Stand-ins in DIRECTORY, a shell script each, for PATH."""
    directory.mkdir(exist_ok=True)
    for name, script in scripts.items():
        (directory / name).write_text("#!/bin/sh\n" + script)
        (directory / name).chmod(0o755)
    return directory


# memory_pressure as macOS prints it, its free memory from FAKE_MEMORY; none
# when FAKE_MEMORY is empty.
MEMORY_PRESSURE = ('echo "The system has 7516192768 (1835008 pages with a page size of 4096)."\n'
                   'echo "Pages free: 12345"\n'
                   '[ -n "$FAKE_MEMORY" ] && echo "System-wide memory free percentage: $FAKE_MEMORY"\n'
                   'exit 0\n')
LEFT = r"^memory free 41%, disk free \d+\.\d GB$"
# top as macOS prints it with -l 1 -o mem -n 3 -stats command,mem: the
# processes that hold the most memory, under the Mac's own lines.
TOP_PRINTS = ("Processes: 512 total, 3 running, 509 sleeping, 2716 threads \n"
              "2026/12/01 08:34:57\n"
              "Load Avg: 5.01, 4.10, 3.00 \n"
              "PhysMem: 6900M used (1200M wired, 3000M compressor), 100M unused.\n"
              "\n"
              "COMMAND          MEM   \n"
              "launchd_sim      2155M+\n"
              "Simulator        912M  \n"
              "Google Chrome He 640M- \n")
TOP = f"printf '%s' '{TOP_PRINTS}'\n"
HELD = "launchd_sim 2155M, Simulator 912M, Google Chrome He 640M"
# Under 30 % of the memory free, what holds the most of it.
LOW_LEFT = rf"^memory free 9%, disk free \d+\.\d GB, the most held by {re.escape(HELD)}$"
# xcresulttool's summaries of a run whose tests ran, and of one where none did.
TESTS_RAN = '{"passedTests": 2, "failedTests": 1, "skippedTests": 0, "totalTestCount": 3}'
NO_TEST_RAN = '{"passedTests": 0, "failedTests": 0, "skippedTests": 4, "totalTestCount": 4}'
DISK_ALONE = r"^disk free \d+\.\d GB$"
# sw_vers and sysctl as a Mac of GitHub's prints them, of macOS 27.2.1 with
# 7 GB and 3 processors.
SW_VERS = 'case "$1" in -productVersion) echo 27.2.1 ;; -buildVersion) echo 26B131 ;; esac\n'
SYSCTL = 'case "$2" in hw.memsize) echo 7516192768 ;; hw.ncpu) echo 3 ;; esac\n'
# Which Mac that is, as heartbeat.py --mac says it, its memory free 41 %.
MAC = "macOS 27.2.1 (26B131), image 20261207.0423.1, 7168 MB, 3 processors, memory free 41%"


def gallery(work):
    """build.sh, project.sh and heartbeat.py copied into WORK, where they
    live in the repository, beside a catalogue of one game, the release
    notes of one version and the licences, which project.sh puts in the
    gallery: the gallery's directory."""
    found = work / "repository/launcher/Gallery"
    found.mkdir(parents=True)
    for name in ("build.sh", "project.sh", "heartbeat.py"):
        shutil.copy2(HERE / name, found / name)
    catalog = work / "repository/catalog"
    (catalog / "games").mkdir(parents=True)
    for name in ("devices.json", "nxnative.json", "covers.json", "games/0100000000010000.json"):
        (catalog / name).write_text("{}\n")
    releases = work / "repository/app/releases"
    releases.mkdir(parents=True)
    (releases / "0.3.0.md").write_text("What the gallery's version brings.\n\n- Games: one item.\n")
    shutil.copytree(ROOT / "app/licences", work / "repository/app/licences")
    shutil.copy2(ROOT / "LICENSE", work / "repository/LICENSE")
    return found


def step(script, first, last):
    """The lines of SCRIPT from the one that starts with FIRST to the one
    that starts with LAST."""
    lines = script.read_text().splitlines()
    starts = [i for i, line in enumerate(lines) if line.startswith(first)]
    ends = [i for i, line in enumerate(lines) if line.startswith(last)]
    if len(starts) != 1 or len(ends) != 1 or ends[0] < starts[0]:
        raise AssertionError(f"{script.name} no longer has the step from {first!r} to {last!r}")
    return "\n".join(lines[starts[0]:ends[0] + 1])


class Heartbeat(unittest.TestCase):
    def setUp(self):
        self.work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.work, True)
        self.path = f"{tools(self.work / 'bin', memory_pressure=MEMORY_PRESSURE, top=TOP)}:{os.environ['PATH']}"

    def run_heartbeat(self, *command, seconds=PERIOD, memory="41%"):
        return subprocess.run([sys.executable, str(HERE / "heartbeat.py"), "building", *command],
                              capture_output=True, text=True, timeout=60,
                              env=dict(os.environ, HEARTBEAT_SECONDS=str(seconds), PATH=self.path,
                                       FAKE_MEMORY=memory))

    def test_says_every_minute_that_a_silent_command_goes_on(self):
        done = self.run_heartbeat("sh", "-c", "sleep 1.2")
        self.assertEqual(done.returncode, 0, done.stderr)
        said = beats(done.stdout, "building")
        self.assertGreaterEqual(len(said), 3, done.stdout)
        self.assertEqual(said, sorted(said))
        self.assertEqual(len(done.stdout.splitlines()), len(said), done.stdout)
        # With what the Mac has left.
        for left in lefts(done.stdout, "building"):
            self.assertRegex(left, LEFT)
        # The disk alone where memory_pressure says nothing.
        done = self.run_heartbeat("sh", "-c", "sleep 0.5", memory="")
        self.assertTrue(lefts(done.stdout, "building"), done.stdout)
        for left in lefts(done.stdout, "building"):
            self.assertRegex(left, DISK_ALONE)
        # Under 30 % free, what holds the most of it; not at 41 %, above.
        done = self.run_heartbeat("sh", "-c", "sleep 0.5", memory="9%")
        self.assertTrue(lefts(done.stdout, "building"), done.stdout)
        for left in lefts(done.stdout, "building"):
            self.assertRegex(left, LOW_LEFT)

    def test_names_what_holds_the_most_memory_as_top_says_it(self):
        with mock.patch.object(heartbeat.subprocess, "run", return_value=mock.Mock(stdout=TOP_PRINTS)) as run:
            self.assertEqual(heartbeat.most(), HELD)
        self.assertEqual(run.call_args.args[0], ["top", "-l", "1", "-o", "mem", "-n", "3", "-stats", "command,mem"])
        # Three at most, and nothing where top lists none or cannot be run.
        more = TOP_PRINTS + "WindowServer     300M\n"
        with mock.patch.object(heartbeat.subprocess, "run", return_value=mock.Mock(stdout=more)):
            self.assertEqual(heartbeat.most(), HELD)
        with mock.patch.object(heartbeat.subprocess, "run", return_value=mock.Mock(stdout="Processes: 512 total\n")):
            self.assertEqual(heartbeat.most(), "")
        with mock.patch.object(heartbeat.subprocess, "run", side_effect=subprocess.TimeoutExpired("top", 30)):
            self.assertEqual(heartbeat.most(), "")

    def test_says_what_the_mac_has_left_of_what_it_can_tell(self):
        printed = "Pages free: 12345\nSystem-wide memory free percentage: 23%\n"
        with mock.patch.object(heartbeat.subprocess, "run", return_value=mock.Mock(stdout=printed)), \
                mock.patch.object(heartbeat.shutil, "disk_usage", return_value=mock.Mock(free=12_400_000_000)):
            self.assertEqual(heartbeat.left(), " (memory free 23%, disk free 12.4 GB)")
        with mock.patch.object(heartbeat.subprocess, "run", side_effect=FileNotFoundError("memory_pressure")), \
                mock.patch.object(heartbeat.shutil, "disk_usage", return_value=mock.Mock(free=3_000_000_000)):
            self.assertEqual(heartbeat.left(), " (disk free 3.0 GB)")
        with mock.patch.object(heartbeat.subprocess, "run",
                               side_effect=subprocess.TimeoutExpired("memory_pressure", 30)), \
                mock.patch.object(heartbeat.shutil, "disk_usage", side_effect=OSError("no disk")):
            self.assertEqual(heartbeat.left(), "")

    def test_says_which_mac_this_is_and_what_it_has_left_of_its_memory(self):
        # GitHub's Macs of macOS 27.2.1, from 10 December, keep 30 % of
        # their memory free once an iPhone simulator has booted, and those
        # of 27.0.1 63 % (Mac image probe, run 48553560562).
        said = {("sw_vers", "-productVersion"): "27.2.1\n", ("sw_vers", "-buildVersion"): "26B131\n",
                ("sysctl", "-n", "hw.memsize"): "7516192768\n", ("sysctl", "-n", "hw.ncpu"): "3\n",
                ("memory_pressure",): "Pages free: 4669\nSystem-wide memory free percentage: 30%\n"}

        def run(command, **_):
            if tuple(command) not in said:
                raise FileNotFoundError(command[0])
            return mock.Mock(stdout=said[tuple(command)])

        with mock.patch.object(heartbeat.subprocess, "run", side_effect=run), \
                mock.patch.dict(os.environ, ImageVersion="20261207.0423.1"):
            self.assertEqual(heartbeat.mac(),
                             "macOS 27.2.1 (26B131), image 20261207.0423.1, 7168 MB, 3 processors, memory free 30%")
        # Of what it can tell: no image off GitHub's Macs, no memory_pressure.
        del said[("memory_pressure",)]
        with mock.patch.object(heartbeat.subprocess, "run", side_effect=run), mock.patch.dict(os.environ):
            os.environ.pop("ImageVersion", None)
            self.assertEqual(heartbeat.mac(), "macOS 27.2.1 (26B131), 7168 MB, 3 processors")
        with mock.patch.object(heartbeat.subprocess, "run", side_effect=subprocess.TimeoutExpired("sw_vers", 30)), \
                mock.patch.dict(os.environ):
            os.environ.pop("ImageVersion", None)
            self.assertEqual(heartbeat.mac(), "")

        # As the command prints it.
        path = f"{tools(self.work / 'bin', sw_vers=SW_VERS, sysctl=SYSCTL)}:{os.environ['PATH']}"
        done = subprocess.run([sys.executable, str(HERE / "heartbeat.py"), "--mac"], capture_output=True, text=True,
                              timeout=60, env=dict(os.environ, PATH=path, FAKE_MEMORY="41%",
                                                   ImageVersion="20261207.0423.1"))
        self.assertEqual((done.returncode, done.stdout, done.stderr), (0, MAC + "\n", ""))

    def test_a_minute_unless_told_otherwise(self):
        with mock.patch.dict(os.environ):
            os.environ.pop("HEARTBEAT_SECONDS", None)
            self.assertEqual(heartbeat.every(), 60)

    def test_says_nothing_of_a_command_done_within_the_minute(self):
        done = self.run_heartbeat("true", seconds=30)
        self.assertEqual((done.returncode, done.stdout, done.stderr), (0, "", ""))

    def test_the_command_prints_as_it_would(self):
        done = self.run_heartbeat("sh", "-c", "echo built; echo warning >&2", seconds=30)
        self.assertEqual((done.stdout, done.stderr), ("built\n", "warning\n"))

    def test_exits_as_the_command_did(self):
        self.assertEqual(self.run_heartbeat("sh", "-c", "exit 65").returncode, 65)
        # A command a signal ended, as the shell gives it.
        self.assertEqual(self.run_heartbeat("sh", "-c", "kill -TERM $$").returncode, 143)

    def test_stops_with_its_block_even_when_it_fails(self):
        printed = io.StringIO()
        with mock.patch.dict(os.environ, HEARTBEAT_SECONDS=str(PERIOD)), redirect_stdout(printed):
            with self.assertRaises(RuntimeError):
                with heartbeat.beating("building"):
                    time.sleep(PERIOD * 5.5)
                    raise RuntimeError("the build failed")
            said = printed.getvalue()
            time.sleep(PERIOD * 4)
        self.assertGreaterEqual(len(beats(said, "building")), 3, said)
        self.assertEqual(printed.getvalue(), said, "a line after the block ended")


class ScriptsCase(unittest.TestCase):
    """The scripts' steps, run with stand-ins for the tools of a Mac."""

    def setUp(self):
        self.work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.work, True)
        found = tools(
            self.work / "bin",
            # xcodebuild says nothing for FAKE_SECONDS, then what FAKE_SAYS
            # says, and ends with FAKE_STATUS; it keeps its arguments, a
            # line for each time it runs.
            xcodebuild=(f'echo "$@" >> "{self.work}/xcodebuild-arguments"\n'
                        'sleep "$FAKE_SECONDS"\n'
                        'printf "%b" "${FAKE_SAYS:-}"\n'
                        'exit "${FAKE_STATUS:-0}"\n'),
            # xcrun keeps what it was asked, one line each, and gives the
            # summary of a results bundle FAKE_SUMMARY has, and the app's
            # container FAKE_DATA names, once installed, after
            # FAKE_BOOT_SECONDS, as simctl waits while a simulator boots.
            xcrun=(f'echo "$@" >> "{self.work}/xcrun-calls"\n'
                   'case "$*" in\n'
                   '  *"test-results summary"*) printf "%s" "${FAKE_SUMMARY:-}" ;;\n'
                   '  *"get_app_container"*) sleep "${FAKE_BOOT_SECONDS:-0}"\n'
                   '                         [ -n "${FAKE_DATA:-}" ] && echo "$FAKE_DATA" ;;\n'
                   'esac\n'
                   'exit 0\n'),
            xcodegen="exit 0\n",
            # The processor of an Apple silicon Mac.
            uname='[ "$1" = -m ] && echo arm64 || echo Darwin\n',
            memory_pressure=MEMORY_PRESSURE, top=TOP, sw_vers=SW_VERS, sysctl=SYSCTL)
        self.env = dict(os.environ, PATH=f"{found}:{os.environ['PATH']}", HEARTBEAT_SECONDS=str(PERIOD),
                        FAKE_SECONDS=str(PERIOD * 6), FAKE_MEMORY="41%", ImageVersion="20261207.0423.1",
                        GITHUB_STEP_SUMMARY=str(self.work / "summary.md"))

    def run_step(self, before, script, after="", **env):
        return subprocess.run(["bash", "-c", "\n".join(["set -euo pipefail", before, script, after])],
                              capture_output=True, text=True, timeout=60, env=dict(self.env, **env))


class Scripts(ScriptsCase):
    """Each build that says nothing, as its script runs it."""

    def test_the_gallery_says_its_build_goes_on(self):
        here = gallery(self.work)
        done = subprocess.run(["bash", str(here / "build.sh")], capture_output=True, text=True, timeout=60,
                              env=self.env)
        self.assertEqual(done.returncode, 0, done.stderr)
        said = beats(done.stdout, "building the gallery and its UI tests")
        self.assertGreaterEqual(len(said), 3, done.stdout)
        for left in lefts(done.stdout, "building the gallery and its UI tests"):
            self.assertRegex(left, LEFT)
        # For any simulator of this Mac, whichever runs the UI tests or the
        # screenshots (test_builds.py).
        self.assertEqual((self.work / "xcodebuild-arguments").read_text().splitlines(),
                         [f"build-for-testing -quiet -project {here}/CartoucheGallery.xcodeproj "
                          "-scheme CartoucheGallery -destination generic/platform=iOS Simulator "
                          f"-derivedDataPath {here}/Build/DerivedData ARCHS=arm64"])

        # A build that fails ends the script, with its status.
        failed = subprocess.run(["bash", str(here / "build.sh")], capture_output=True, text=True, timeout=60,
                                env=dict(self.env, FAKE_STATUS="65"))
        self.assertEqual(failed.returncode, 65)

    def test_the_screenshots_say_what_the_mac_has_left_while_a_simulator_boots(self):
        # GitHub cancelled a job of the screenshots as the iPad's install
        # went unanswered after a boot of 253 s, and its log said nothing of
        # the Mac's memory (run 43755743324).
        lines = (HERE / "capture.sh").read_text().split("<<'PY'", 1)[1].splitlines()
        for silent in ('run("xcrun", "simctl", "bootstatus", udid', "install.install(run, Failure",
                       'launch(udid, scenarios[0], "warm-up"'):
            found = [i for i, line in enumerate(lines) if silent in line]
            self.assertEqual(len(found), 1, silent)
            self.assertIn("with heartbeat.beating(", lines[found[0] - 1], silent)

    def test_the_harness_says_its_build_and_tests_go_on(self):
        tests = step(ROOT / "launcher/Harness/harness.sh",
                     'echo "== building the harness and running its tests"', 'STATUS="${STATUSES[0]}"')
        before = (f'OUT="{self.work}" HERE="{self.work}" BUILD="{self.work}" SIMULATORS="{self.work}/Devices" UDID=UDID '
                  'VERSION=1.0\nONLY=()')
        after = f'echo "status $STATUS"\nsleep {PERIOD * 4}\necho "== after"'
        done = self.run_step(before, tests, after, FAKE_STATUS="65",
                             FAKE_SAYS="Compiling Console.swift\\n** TEST FAILED **\\nTesting done\\n")
        self.assertEqual(done.returncode, 0, done.stderr)
        what = "building the harness and running its tests"
        said = beats(done.stdout, what)
        self.assertGreaterEqual(len(said), 3, done.stdout)
        for left in lefts(done.stdout, what):
            self.assertRegex(left, LEFT)
        # Beside the filter, which lets through what it did, and xcodebuild's
        # status, the script's.
        lines = done.stdout.splitlines()
        self.assertEqual([line for line in lines if not line.startswith(f"   still {what}: ")],
                         ["== building the harness and running its tests", "** TEST FAILED **", "status 65",
                          "== after"])
        # None once xcodebuild has ended.
        self.assertTrue(lines.index("status 65") > max(i for i, line in enumerate(lines) if "still" in line))
        # Nor in test.log, xcodebuild's own.
        self.assertEqual((self.work / "test.log").read_text(),
                         "Compiling Console.swift\n** TEST FAILED **\nTesting done\n")

        # The disk alone where memory_pressure says nothing.
        done = self.run_step(before, tests, after, FAKE_MEMORY="")
        self.assertTrue(lefts(done.stdout, what), done.stdout)
        for left in lefts(done.stdout, what):
            self.assertRegex(left, DISK_ALONE)

        # Under 30 % free, what holds the most of it, as heartbeat.py
        # says it: the iPad's step was cancelled once it fell to 9 % (run
        # 46603328306).
        done = self.run_step(before, tests, after, FAKE_MEMORY="9%")
        self.assertTrue(lefts(done.stdout, what), done.stdout)
        for left in lefts(done.stdout, what):
            self.assertRegex(left, LOW_LEFT)

        # And the test that runs, as HarnessCase writes it in the app's
        # container (Sources/HarnessRunning.swift): GitHub's log keeps the
        # line when it cancels the job, and Xcode's names no test. Found
        # where the simulator keeps the container, among the other apps'.
        apps = self.work / "Devices/UDID/data/Containers/Data/Application"
        (apps / "OTHER/Library/Logs").mkdir(parents=True)
        data = apps / "CONTAINER"
        (data / "Library/Logs").mkdir(parents=True)
        (data / "Library/Logs/running.txt").write_text("-[TVTests testQuitClosesTheGamesSceneOnTheTV]")
        (self.work / "xcrun-calls").unlink(missing_ok=True)
        done = self.run_step(before, tests, after, FAKE_MEMORY="9%", FAKE_DATA=str(data),
                             FAKE_BOOT_SECONDS=str(PERIOD * 50))
        self.assertGreaterEqual(len(lefts(done.stdout, what)), 3, done.stdout)
        for left in lefts(done.stdout, what):
            self.assertRegex(left, LOW_LEFT[:-1] + re.escape("; during -[TVTests testQuitClosesTheGamesSceneOnTheTV]") + "$")
        # Never asking simctl, which waits while xcodebuild boots the
        # simulator: the lines stopped for 5 min 38 s (run 46679628522).
        self.assertFalse((self.work / "xcrun-calls").exists())
        # Nothing of a test before the app has one.
        (data / "Library/Logs/running.txt").unlink()
        done = self.run_step(before, tests, after)
        self.assertGreaterEqual(len(lefts(done.stdout, what)), 3, done.stdout)
        for left in lefts(done.stdout, what):
            self.assertRegex(left, LEFT)

    def test_the_harness_shuts_its_simulator_down_for_the_ipads_step(self):
        end = step(ROOT / "launcher/Harness/harness.sh",
                   "# What the app wrote to its standard error", 'exit "$STATUS"')
        done = self.run_step(f'OUT="{self.work}" ROOT="{ROOT}" UDID=UDID HARNESS_APP=app DEVICE=iPhone STATUS=0', end,
                             FAKE_SUMMARY=TESTS_RAN)
        self.assertEqual(done.returncode, 0, done.stderr + done.stdout)
        calls = (self.work / "xcrun-calls").read_text().splitlines()
        self.assertIn("simctl shutdown UDID", calls)
        # Once what the app wrote is read from it.
        self.assertGreater(calls.index("simctl shutdown UDID"),
                           next(i for i, call in enumerate(calls) if call.startswith("simctl get_app_container UDID")))

    def test_a_harness_run_that_tested_nothing_fails(self):
        # The iPad's tests skip themselves anywhere but on an iPad.
        end = step(ROOT / "launcher/Harness/harness.sh",
                   "# What the app wrote to its standard error", 'exit "$STATUS"')
        before = f'OUT="{self.work}" ROOT="{ROOT}" UDID=UDID HARNESS_APP=app DEVICE=iPad STATUS=0'
        done = self.run_step(before, end, FAKE_SUMMARY=NO_TEST_RAN)
        self.assertEqual(done.returncode, 1, done.stdout)
        self.assertIn("::error::The harness's tests on the iPad ran no test (4 skipped)", done.stdout)
        # Nor any results to read.
        self.assertEqual(self.run_step(before, end).returncode, 1)
        # A failed run keeps xcodebuild's status.
        done = self.run_step(before.replace("STATUS=0", "STATUS=65"), end, FAKE_SUMMARY=NO_TEST_RAN)
        self.assertEqual(done.returncode, 65, done.stdout)
        done = self.run_step(before, end, FAKE_SUMMARY=TESTS_RAN)
        self.assertEqual(done.returncode, 0, done.stdout)
        self.assertIn("The harness's tests on the iPad: 3 tests ran", done.stdout)

    def test_ui_tests_that_tested_nothing_fail(self):
        end = step(HERE / "uitests.sh", 'echo "== The summary"', 'exit "$status"')
        before = f'OUT="{self.work}" HERE="{HERE}" UDID=UDID KEPT=kept'
        for device, part, summary, status, said in (
                ("iPad", "1/1", NO_TEST_RAN, 1, "::error::The UI tests on the iPad ran no test (4 skipped)"),
                ("iPhone", "2/3", NO_TEST_RAN, 1, "::error::The UI tests on the iPhone, part 2/3 ran no test"),
                ("iPhone", "1/1", TESTS_RAN, 0, "The UI tests on the iPhone: 3 tests ran")):
            with self.subTest(device=device, part=part):
                done = self.run_step(f"{before} DEVICE={device} PART={part} status=0", end, FAKE_SUMMARY=summary)
                self.assertEqual(done.returncode, status, done.stdout + done.stderr)
                self.assertIn(said, done.stdout)
        # A failed run stays failed, with its status.
        done = self.run_step(f"{before} DEVICE=iPad PART=1/1 status=65", end, FAKE_SUMMARY=TESTS_RAN)
        self.assertEqual(done.returncode, 65, done.stdout)

    def test_ui_tests_say_which_mac_they_ran_on(self):
        # On GitHub's Macs of macOS 27.2.1 a booted iPhone leaves 30 % of
        # the memory free, and the gallery's main thread was held past 2 s
        # in a test's run out of six rather than one out of twenty-four,
        # failing part 1 of 3 of three jobs (runs 48499594632 and
        # 48532969307): the job says which Mac it ran on as it starts,
        # before its tests, in its summary and where they fail.
        script = (HERE / "uitests.sh").read_text().splitlines()
        first = script.index('echo "== The Mac: $(python3 "$HERE/heartbeat.py" --mac)"')
        self.assertLess(first, next(i for i, line in enumerate(script) if line.startswith("UDID=")))
        tests = step(HERE / "uitests.sh", 'MAC="$(python3 "$HERE/heartbeat.py" --mac)"', "run_tests || status=$?")
        self.assertLess(script.index(tests.splitlines()[0]), script.index("run_tests || status=$?"))
        done = self.run_step(f'HERE="{HERE}"\nrun_tests() {{ echo "testing"; }}', tests, 'echo "MAC=$MAC"')
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.splitlines(), [f"== The Mac before the tests: {MAC}", "testing", f"MAC={MAC}"])

        end = step(HERE / "uitests.sh", 'echo "== The summary"', 'exit "$status"')
        before = f'OUT="{self.work}" HERE="{HERE}" UDID=UDID KEPT=launcher-ui-tests-1 DEVICE=iPhone PART=1/5'
        done = self.run_step(f'{before} status=65 MAC="{MAC}"', end, FAKE_SUMMARY=TESTS_RAN)
        self.assertEqual(done.returncode, 65, done.stdout)
        self.assertIn(f"::error::UI tests failed on the iPhone, on a Mac of {MAC} before the tests: the end of the log "
                      "shows each failed test and what it found on the screen; launcher-ui-tests-1 keeps the results",
                      done.stdout)
        self.assertIn(f"The UI tests on the iPhone, part 1/5 ran on a Mac of {MAC} before the tests.\n",
                      (self.work / "summary.md").read_text())
        # A Mac that said nothing of itself, as one that stopped before.
        (self.work / "summary.md").unlink()
        done = self.run_step(f"{before} status=0", end, FAKE_SUMMARY=TESTS_RAN)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("The UI tests on the iPhone, part 1/5 ran on a Mac that said nothing of itself.\n",
                      (self.work / "summary.md").read_text())


if __name__ == "__main__":
    unittest.main()
