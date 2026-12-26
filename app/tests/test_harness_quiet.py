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
# A Mac's programs as ps lists them: macOS's own widgets, and in the
# simulator what quiet.py keeps out of it, or not.
MACS = "/System/Library/PrivateFrameworks/ChronoCore.framework/Support/chronod\n/sbin/launchd\nlaunchd_sim\n"
IOS = (f"{RUNTIME}/usr/libexec/runningboardd\n{RUNTIME}/System/Library/PrivateFrameworks/ApplePushService.framework/apsd\n"
       f"{RUNTIME}/System/Library/PrivateFrameworks/ApplePushService.framework/apsd-helper\n"
       f"{RUNTIME}/Applications/PosterBoard.app/PosterBoard\n")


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

    def test_those_that_run_in_a_simulator_all_the_same_are_warned_of(self):
        # macOS has a chronod of its own.
        self.assertEqual(self.quiet("--check"), "")
        self.programs.write_text(MACS + IOS)
        warned = self.quiet("--check").splitlines()
        self.assertEqual([line.split(" ran in the simulator")[0] for line in warned],
                         ["::warning::iOS's lock screen's wallpapers (com.apple.PosterBoard)",
                          "::warning::iOS's push service (com.apple.apsd)"])

    def harness(self, **variables):
        """harness.sh from the simulator it found to its end, and what its
        xcodebuild found of the simulator's launchd each time."""
        script = (HARNESS / "harness.sh").read_text()
        first, last = "# On the CI's Macs, the simulator starts", 'xcrun simctl shutdown "$UDID"'
        self.assertEqual((script.count(first), script.count(last)), (1, 1))
        found = self.work / "found"
        self.tool("xcodebuild", f'if [ -f "{self.left_out}" ]; then echo "$1: quiet"; else echo "$1: as it comes"; fi >>"{found}"')
        self.tool("xcrun", "")
        printed = self.run_it("bash", "-c", "\n".join([
            "set -euo pipefail", f'ROOT="{ROOT}" HERE="{HARNESS}" OUT="{self.work}" BUILD="{self.work}" UDID=UDID',
            f'SIMULATORS="{self.work}/Devices" HARNESS_APP=app', script[script.index(first):script.index(last)]]), **variables)
        return printed.splitlines(), found.read_text().splitlines()

    def test_the_harnesss_simulator_starts_without_them_on_the_cis_macs(self):
        # They say so by the variable CI.
        printed, found = self.harness(CI="true")
        self.assertEqual(found, ["build-for-testing: quiet", "test-without-building: quiet"])
        self.assertEqual([line for line in printed if "::warning::" in line], [])
        # Said, should iOS start them all the same.
        self.programs.write_text(IOS)
        printed, _ = self.harness(CI="true")
        self.assertEqual(len([line for line in printed if "::warning::" in line]), 2, printed)

    def test_the_simulator_of_anyone_elses_mac_starts_as_it_comes(self):
        # Without them it would start so until it is deleted.
        self.programs.write_text(IOS)
        printed, found = self.harness()
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertEqual([line for line in printed if "::warning::" in line], [])

    def test_the_tests_run_though_the_file_cannot_be_written(self):
        self.launchd.rmdir()
        printed, found = self.harness(CI="true")
        self.assertEqual(found, ["build-for-testing: as it comes", "test-without-building: as it comes"])
        self.assertIn("::warning::the simulator starts with every service of iOS's: quiet.py failed", printed)


if __name__ == "__main__":
    unittest.main()
