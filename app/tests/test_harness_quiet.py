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
        run, and what xcodebuild found each time where launchd looks."""
        script = (HARNESS / "harness.sh").read_text()
        first, last = "# On the CI's Macs, the simulator starts", 'xcrun simctl shutdown "$UDID"'
        self.assertEqual((script.count(first), script.count(last)), (1, 1))
        found, beats = self.work / "found", self.work / "beats"
        found.unlink(missing_ok=True)
        (self.work / "booted").write_text(MACS + runs)
        (self.work / "off").write_text(MACS)
        # The simulator runs as long as the tests do, three of harness.sh's
        # minutes and more: each asks what is free of the Mac's memory.
        self.tool("memory_pressure", f'echo >>"{beats}"; echo "System-wide memory free percentage: 55%"')
        self.tool("xcodebuild", "\n".join([
            f'if [ -f "{self.left_out}" ]; then echo "$1: quiet"; else echo "$1: as it comes"; fi >>"{found}"',
            '[ "$1" = test-without-building ] || exit 0',
            f'mv "{self.work}/booted" "{self.programs}"; : >"{beats}"',
            f'for wait in $(seq 200); do if [ "$(wc -l <"{beats}")" -ge 4 ]; then break; fi; sleep 0.1; done',
            f'mv "{self.work}/off" "{self.programs}"']))
        self.tool("xcrun", "")
        printed = self.run_it("bash", "-c", "\n".join([
            "set -euo pipefail", f'ROOT="{ROOT}" HERE="{HARNESS}" OUT="{self.work}" BUILD="{self.work}" UDID=UDID',
            f'SIMULATORS="{self.work}/Devices" HARNESS_APP=app', script[script.index(first):script.index(last)]]),
            HEARTBEAT_SECONDS="0.1", **variables)
        return ([line for line in printed.splitlines() if "::warning::" in line or "iOS runs" in line],
                found.read_text().splitlines())

    def test_the_harnesss_simulator_starts_without_them_on_the_cis_macs(self):
        # They say so by the variable CI.
        said, found = self.harness(QUIET, CI="true")
        self.assertEqual(found, ["build-for-testing: quiet", "test-without-building: quiet"])
        # Said once, not every minute.
        self.assertEqual(said, [WITHOUT])
        # Should iOS start them all the same.
        said, _ = self.harness(QUIET + LEFT_OUT, CI="true")
        self.assertEqual(said, [ALL_THE_SAME])

    def test_the_simulator_of_anyone_elses_mac_starts_as_it_comes(self):
        # Without them it would start so until it is deleted.
        said, found = self.harness(QUIET + LEFT_OUT)
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertEqual(said, [])

    def test_the_tests_run_though_the_file_cannot_be_written(self):
        self.launchd.rmdir()
        said, found = self.harness(QUIET + LEFT_OUT, CI="true")
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertEqual(said, ["::warning::the simulator starts with every service of iOS's: quiet.py failed", ALL_THE_SAME])


if __name__ == "__main__":
    unittest.main()
