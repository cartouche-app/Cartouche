"""The simulators of the UI tests and of the screenshots start, on the CI's
Macs, without iOS's widgets, wallpapers and push service
(launcher/Harness/quiet.py), as the harness's does
(app/tests/test_harness_quiet.py). From 21 to 26 December, the first UI test
came 9 min 44 s after its script had started on an iPhone, in the median, and
9 min 23 s on the iPad, whose tests take a minute and a half: the Mac spent
minutes of it on these three.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'

The scripts' steps run here as the scripts have them, with stand-ins for a
Mac's tools (test_heartbeat.ScriptsCase), and capture.sh's own from its
simulators to its end.
"""

import json
import subprocess
import sys
import unittest

from test_heartbeat import HERE, ScriptsCase, step, tools

SERVICES = ("com.apple.PosterBoard", "com.apple.apsd", "com.apple.chronod")
WITHOUT = "   iOS runs in the simulator without its widgets and its lock screen's wallpapers and its push service"
FAILED = "::warning::the simulator starts with every service of iOS's: quiet.py failed"

RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"
# The two simulators of the screens below, as simctl lists them.
IPAD, DUO = "iPad Pro 13-inch (M5)", "iPhone Duo"
SIMULATORS = {
    "devices": {RUNTIME: [{"name": name, "udid": udid, "deviceTypeIdentifier": udid.lower()}
                          for name, udid in ((IPAD, "IPAD"), (DUO, "DUO"))]},
    "devicetypes": [{"name": IPAD, "identifier": "ipad"}, {"name": DUO, "identifier": "duo"}],
    "runtimes": [{"identifier": RUNTIME, "version": "27.2",
                  "supportedDeviceTypes": [{"name": IPAD, "identifier": "ipad"}, {"name": DUO, "identifier": "duo"}]}],
}


class Quiet(ScriptsCase):
    def setUp(self):
        super().setUp()
        self.launchd, self.calls = self.work / "launchd", self.work / "calls"
        self.launchd.mkdir()
        self.env = {name: value for name, value in self.env.items() if name != "CI"} | {"SIMULATORS_LAUNCHD": str(self.launchd)}
        ready, container = self.work / "ready", self.work / "container"
        (container / "tmp").mkdir(parents=True)
        # What the gallery says once a screen has settled, and what
        # screenshot.swift prints of a screen drawn.
        ready.write_text(json.dumps({"pixels": [2064, 2752], "orientation": "portrait"}))
        drawn = json.dumps({"columns": 2, "rows": 1, "means": [20, 200], "spreads": [9, 9]})
        tools(self.work / "Build", screenshot=f"touch \"$3\"\necho '{drawn}'\n")
        (self.work / "simulators").write_text(json.dumps(SIMULATORS))
        tools(self.work / "bin",
              # A simulator boots without what the file names, should there
              # be one of its own where its launchd looks.
              xcrun=(f'echo "$1 $2 $3" >>"{self.calls}"\n'
                     'case "$2" in\n'
                     f'  list) cat "{self.work}/simulators" ;;\n'
                     f'  boot) file="{self.launchd}/com.apple.CoreSimulator.SimDevice.$3/disabled.plist"\n'
                     f'        for service in {" ".join(SERVICES)}; do\n'
                     '          grep -q "<key>$service</key>" "$file" 2>/dev/null && echo "$3 without $service"\n'
                     f'        done >>"{self.calls}" ;;\n'
                     f'  get_app_container) echo "{container}" ;;\n'
                     f'  launch) while [ "$1" != -GalleryReady ]; do shift; done; cp "{ready}" "{container}/tmp/ready-$2.json"; echo "app: 7" ;;\n'
                     'esac\nexit 0\n'),
              # What runs in the simulator, as ps lists it.
              ps=f'echo ps >>"{self.calls}"; echo /Library/Runtimes/RuntimeRoot/usr/libexec/runningboardd\n')

    def called(self):
        """What the script asked of the simulator, in order, and forgets it."""
        lines = self.calls.read_text().splitlines()
        self.calls.unlink()
        return lines

    def booted(self, device, **env):
        """The UI tests' step to the simulator booted: its calls."""
        products = self.work / "Products"
        (products / "CartoucheGallery.app").mkdir(parents=True, exist_ok=True)
        (products / "CartoucheGallery.xctestrun").write_text("")
        done = self.run_step(f'HERE="{HERE}" UDID={device} DEVICE={device} BUILT=1 PRODUCTS="{products}" '
                             f'APP="{products}/CartoucheGallery.app"\nstarted=$SECONDS',
                             step(HERE / "uitests.sh", "# On the CI's Macs, the simulator starts", 'echo "   booted'), **env)
        self.assertEqual(done.returncode, 0, done.stderr)
        return self.called(), done.stdout

    def without(self, udid):
        """What a simulator that boots without them says of it."""
        return [f"{udid} without {service}" for service in SERVICES]

    def test_the_ui_tests_simulator_starts_without_them_on_the_cis_macs(self):
        for device in ("iPhone", "iPad"):
            calls, _ = self.booted(device, CI="true")
            self.assertEqual(calls[:4], [f"simctl boot {device}", *self.without(device)])
        # On yours, it would start so until you delete it.
        for left_out in self.launchd.iterdir():
            (left_out / "disabled.plist").unlink()
        calls, _ = self.booted("iPhone")
        self.assertEqual([call for call in calls if "without" in call], [])
        self.assertEqual(list(self.launchd.glob("*/disabled.plist")), [])

    def test_the_ui_tests_run_though_the_file_cannot_be_written(self):
        self.launchd.rmdir()
        calls, said = self.booted("iPhone", CI="true")
        self.assertEqual(calls[-1], "simctl bootstatus iPhone")
        self.assertIn(FAILED, said)

    def test_the_ui_tests_say_once_they_ran_whether_ios_ran_without_them(self):
        script = (HERE / "uitests.sh").read_text()
        ended = step(HERE / "uitests.sh", 'echo "== UI tests: ', '# The tests installed the gallery again')
        self.assertLess(script.index("run_tests || status=$?"), script.index(ended))
        self.assertLess(script.index(ended), script.index('xcrun simctl shutdown "$UDID"'))
        before = f'HERE="{HERE}"\nstarted=$SECONDS'
        self.assertEqual(self.run_step(before, ended, CI="true").stdout.splitlines(), ["== UI tests: 0 s in all", WITHOUT])
        self.assertEqual(self.called(), ["ps"])
        self.assertEqual(self.run_step(before, ended).stdout.splitlines(), ["== UI tests: 0 s in all"])
        # Nothing it cannot say fails the tests.
        tools(self.work / "bin", ps="exit 1\n")
        self.assertEqual(self.run_step(before, ended, CI="true").returncode, 0)

    def screenshots(self, **env):
        """capture.sh, once the gallery is built, of one screen drawn on the
        iPad and one on the iPhone Duo: its calls, and what it said."""
        script = (HERE / "capture.sh").read_text().split("<<'PY'\n", 1)[1].split("\nPY\n", 1)[0]
        out = self.work / "out"
        out.mkdir(exist_ok=True)
        done = subprocess.run([sys.executable, "-", str(HERE), str(out), str(self.work / "Build"), "1/1", "iphone-home,duo-sim-home"],
                              input=script, capture_output=True, text=True, timeout=60, env=self.env | env)
        self.assertEqual(done.returncode, 0, done.stderr + done.stdout)
        self.assertEqual(sorted(path.name for path in out.glob("*.png")), ["duo-sim-home.png", "iphone-home.png"])
        return self.called(), done.stdout

    def test_the_screenshots_simulators_start_without_them_on_the_cis_macs(self):
        (self.work / "Build/raw").mkdir()
        calls, said = self.screenshots(CI="true")
        for udid in ("IPAD", "DUO"):
            boot = calls.index(f"simctl boot {udid}")
            self.assertEqual(calls[boot + 1:boot + 4], self.without(udid))
            # Said of each before it is shut down.
            self.assertEqual(calls[calls.index(f"simctl shutdown {udid}") - 2], "ps")
        self.assertEqual(said.splitlines().count(WITHOUT), 2, said)
        # Not on yours.
        for left_out in self.launchd.iterdir():
            (left_out / "disabled.plist").unlink()
        calls, said = self.screenshots()
        self.assertEqual([call for call in calls if "without" in call or call == "ps"], [])
        self.assertNotIn(WITHOUT, said)

    def test_the_screenshots_are_taken_though_the_file_cannot_be_written(self):
        (self.work / "Build/raw").mkdir()
        self.launchd.rmdir()
        _, said = self.screenshots(CI="true")
        self.assertIn(f"::warning::{DUO} starts with every service of iOS's: ", said)


if __name__ == "__main__":
    unittest.main()
