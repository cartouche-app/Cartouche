"""The simulator of the harness's tests on the CI's Macs starts without
iOS's widgets, wallpapers and push service (launcher/Harness/quiet.py, which
launcher/Harness/harness.sh runs before it boots). A widget of News held
iOS's RunningBoard, which starts the simulator's programs one after the
other, for 37.9 s on a busy Mac, and the keyboard's program behind it: the
main thread waited 25.6 s, and the harness failed on nothing Cartouche does
(run 51655034429).

Both run here with stand-ins for a Mac's tools.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import os
import plistlib
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HARNESS = ROOT / "launcher/Harness"
SERVICES = ["com.apple.PosterBoard", "com.apple.apsd", "com.apple.chronod"]

RUNTIME = "/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.2.simruntime/Contents/Resources/RuntimeRoot"
# A Mac's programs as ps lists them, its own widgets among them, then a
# simulator's without what quiet.py leaves out, then two of these.
MACS = "/System/Library/PrivateFrameworks/ChronoCore.framework/Support/chronod\n/sbin/launchd\nlaunchd_sim\n"
QUIET = f"{RUNTIME}/usr/libexec/runningboardd\n{RUNTIME}/usr/libexec/apsd-helper\n"
LEFT_OUT = (f"{RUNTIME}/System/Library/PrivateFrameworks/ApplePushService.framework/apsd\n"
            f"{RUNTIME}/Applications/PosterBoard.app/PosterBoard\n")
WITHOUT = "   iOS runs in the simulator without its widgets and its lock screen's wallpapers and its push service"
ALL_THE_SAME = ("::warning::iOS started its lock screen's wallpapers and its push service in the simulator all the same "
                "(com.apple.PosterBoard, com.apple.apsd): its launchd no longer reads what quiet.py writes")


class HarnessQuiet(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.work = Path(folder.name)
        self.launchd = self.work / "tmp"
        self.launchd.mkdir()
        # As the simulator's launchd names its folder.
        self.left_out = self.launchd / "com.apple.CoreSimulator.SimDevice.UDID/disabled.plist"
        self.programs = self.work / "programs"
        self.programs.write_text(MACS)
        self.tool("ps", f'cat "{self.programs}"')

    def tool(self, name, script):
        path = self.work / "bin" / name
        path.parent.mkdir(exist_ok=True)
        path.write_text(f"#!/bin/bash\n{script}\n")
        path.chmod(0o755)

    def run_it(self, *command, **variables):
        """What COMMAND printed, with the stand-ins, once it succeeded."""
        environment = {name: value for name, value in os.environ.items() if name != "CI"}
        environment |= {"SIMULATORS_LAUNCHD": str(self.launchd), "PATH": f"{self.work}/bin:{os.environ['PATH']}"}
        done = subprocess.run(command, capture_output=True, text=True, timeout=60, env=environment | variables)
        self.assertEqual(done.returncode, 0, done.stderr + done.stdout)
        return done.stdout

    def quiet(self, argument):
        return self.run_it(sys.executable, str(HARNESS / "quiet.py"), argument)

    def test_a_simulator_that_never_booted_starts_without_them(self):
        self.assertEqual(self.quiet("UDID"), "")
        self.assertEqual(plistlib.loads(self.left_out.read_bytes()), dict.fromkeys(SERVICES, True))

    def test_what_launchd_wrote_there_stays(self):
        self.left_out.parent.mkdir()
        self.left_out.write_bytes(plistlib.dumps({"com.apple.apsd": False, "com.apple.kept": False, "com.apple.off": True}))
        self.quiet("UDID")
        self.assertEqual(plistlib.loads(self.left_out.read_bytes()),
                         dict.fromkeys(SERVICES, True) | {"com.apple.kept": False, "com.apple.off": True})

    def test_it_says_whether_iOS_runs_without_them(self):
        # macOS has a chronod of its own, and no simulator runs yet.
        self.assertEqual(self.quiet("--check"), "")
        self.programs.write_text(MACS + QUIET)
        self.assertEqual(self.quiet("--check"), WITHOUT + "\n")
        self.programs.write_text(MACS + QUIET + LEFT_OUT)
        self.assertEqual(self.quiet("--check"), ALL_THE_SAME + "\n")

    def harness(self, runs, **variables):
        """What harness.sh says of them, from the simulator it found to its
        end, with RUNS the simulator's programs for as long as the tests
        run; how many of its lines came as a test ran before it said so; and
        what xcodebuild found each time where launchd looks."""
        script = (HARNESS / "harness.sh").read_text()
        first, last = "# On the CI's Macs, the simulator starts", 'xcrun simctl shutdown "$UDID"'
        self.assertEqual((script.count(first), script.count(last)), (1, 1))
        found, minutes = self.work / "found", self.work / "minutes"
        found.unlink(missing_ok=True)
        minutes.write_text("")
        running = self.work / "Devices/UDID/data/Containers/Data/Application/APP/Library/Logs/running.txt"
        running.parent.mkdir(parents=True, exist_ok=True)
        running.unlink(missing_ok=True)

        def pass_by(count):
            return (f'until=$(($(wc -l <"{minutes}") + {count})); for wait in $(seq 200); do '
                    f'if [ "$(wc -l <"{minutes}")" -ge "$until" ]; then break; fi; sleep 0.1; done')

        # Each of harness.sh's minutes asks what is free of the Mac's memory,
        # and this Mac takes two of them to say what runs on it.
        self.tool("memory_pressure", f'echo >>"{minutes}"; echo "System-wide memory free percentage: 55%"')
        self.tool("ps", f'programs="$(cat "{self.programs}")"; {pass_by(2)}; echo "$programs"')
        (self.work / "booted").write_text(MACS + runs)
        (self.work / "off").write_text(MACS)
        # The simulator boots, a test runs in it, whose app writes what it
        # has to say (test_harness_console.py), then it is off.
        self.tool("xcodebuild", "\n".join([
            f'if [ -f "{self.left_out}" ]; then echo "$1: quiet"; else echo "$1: as it comes"; fi >>"{found}"',
            '[ "$1" = test-without-building ] || exit 0',
            f'mv "{self.work}/booted" "{self.programs}"', pass_by(2),
            f'echo "Cartouche: a line" >"{running.with_name("console.txt")}"',
            f'echo "-[SomeTests testSomething]" >"{running}"', pass_by(5),
            f'mv "{self.work}/off" "{self.programs}"']))
        self.tool("xcrun", "")
        printed = self.run_it("bash", "-c", "\n".join([
            "set -euo pipefail", f'ROOT="{ROOT}" HERE="{HARNESS}" OUT="{self.work}" BUILD="{self.work}" UDID=UDID',
            f'SIMULATORS="{self.work}/Devices" HARNESS_APP=app', script[script.index(first):script.index(last)]]),
            HEARTBEAT_SECONDS="0.1", **variables).splitlines()
        said = [line for line in printed if "::warning::" in line or "iOS runs" in line]
        before = printed[:printed.index(said[-1])] if said else printed
        lines = sum("during -[SomeTests testSomething]" in line for line in before)
        return said, lines, found.read_text().splitlines()

    def test_the_harnesss_simulator_starts_without_them_on_the_cis_macs(self):
        # They say so by the variable CI.
        said, lines, found = self.harness(QUIET, CI="true")
        self.assertEqual(found, ["build-for-testing: quiet", "test-without-building: quiet"])
        # Said once, of a simulator that has started, and the line of every
        # minute goes on meanwhile.
        self.assertEqual(said, [WITHOUT])
        self.assertGreaterEqual(lines, 2)
        # Should iOS start them all the same.
        said, _, _ = self.harness(QUIET + LEFT_OUT, CI="true")
        self.assertEqual(said, [ALL_THE_SAME])

    def test_the_simulator_of_anyone_elses_mac_starts_as_it_comes(self):
        # Without them it would start so until it is deleted.
        said, _, found = self.harness(QUIET + LEFT_OUT)
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertEqual(said, [])

    def test_the_tests_run_though_the_file_cannot_be_written(self):
        self.launchd.rmdir()
        said, _, found = self.harness(QUIET + LEFT_OUT, CI="true")
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertEqual(said, ["::warning::the simulator starts with every service of iOS's: quiet.py failed", ALL_THE_SAME])


if __name__ == "__main__":
    unittest.main()
