"""What the harness's app writes to its standard error, the launcher's own
lines among them, is kept beside the results of its tests, in console.txt
(launcher/Harness/harness.sh): Xcode's log has none of it. The CI's runs kept
none, from 17 December 2026 at the latest to the 31st: xcodebuild boots the
simulator for the tests, simctl no longer says where the app's container is
once they are done, and nothing said so.

The script's own step runs here, with a stand-in for simctl.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "launcher/Harness/harness.sh"
# What simctl says of a simulator that is off.
OFF = 'echo "Unable to lookup in current state: Shutdown" >&2; exit 149'


class HarnessConsole(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.work = Path(folder.name)
        self.console = self.work / "console.txt"
        self.containers = self.work / "Devices/UDID/data/Containers/Data/Application"

    def container(self, name, console=None):
        """An app's container in the simulator, with what it wrote there."""
        logs = self.containers / name / "Library/Logs"
        logs.mkdir(parents=True)
        if console is not None:
            (logs / "console.txt").write_text(console)
        return self.containers / name

    def once_the_tests_are_done(self, simctl):
        """What harness.sh prints as it keeps what the app wrote, SIMCTL
        answering where the app's container is."""
        script = SCRIPT.read_text()
        first, last = "# What the app wrote to its standard error, from", 'xcrun simctl shutdown "$UDID"'
        self.assertEqual((script.count(first), script.count(last)), (1, 1))
        (self.work / "bin").mkdir(exist_ok=True)
        (self.work / "bin/xcrun").write_text(f"#!/bin/bash\n{simctl}\n")
        (self.work / "bin/xcrun").chmod(0o755)
        done = subprocess.run(
            ["bash", "-c", "\n".join([
                "set -euo pipefail", f'OUT="{self.work}" SIMULATORS="{self.work}/Devices" UDID=UDID HARNESS_APP=app',
                script[script.index(first):script.index(last)]])],
            capture_output=True, text=True, timeout=60,
            env=dict(os.environ, PATH=f"{self.work}/bin:{os.environ['PATH']}"))
        self.assertEqual((done.returncode, done.stderr), (0, ""))
        return done.stdout

    def test_it_is_kept_though_simctl_no_longer_says_where_it_is(self):
        self.container("ANOTHER-APP")
        self.container("HARNESS", "Cartouche: a line\n")
        self.container("THE-LAST-APP")
        self.assertEqual(self.once_the_tests_are_done(OFF), "")
        self.assertEqual(self.console.read_text(), "Cartouche: a line\n")

    def test_simctl_says_where_it_is_while_the_simulator_runs(self):
        # As on a Mac where it was open before the tests.
        self.container("A-COPY-LEFT-THERE", "an older line\n")
        named = self.container("HARNESS", "Cartouche: a line\n")
        self.assertEqual(self.once_the_tests_are_done(f'echo "{named}"'), "")
        self.assertEqual(self.console.read_text(), "Cartouche: a line\n")

    def test_a_run_that_kept_none_says_so(self):
        # The one of an earlier run is not taken for this run's.
        self.console.write_text("an earlier run's\n")
        self.container("ANOTHER-APP")
        self.assertRegex(self.once_the_tests_are_done(OFF), r"\A::warning::no console\.txt: [^\n]+\n\Z")
        self.assertFalse(self.console.exists())


if __name__ == "__main__":
    unittest.main()
