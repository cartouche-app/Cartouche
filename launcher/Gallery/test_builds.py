"""One build for every simulator of a Mac: the gallery's (build.sh), which the
UI tests on the iPhone and on the iPad and the screenshots share on one Mac,
and the harness's, which its iPad's step shares with the iPhone's there. The
CI runs each on a Mac of its own (screens.yml, harness.yml): the harness's
builds once on each, the gallery once for the whole run, on a Mac of its
own, whose build the nine others take (build.sh --pack and --unpack, then
uitests.sh --built and capture.sh --built).

Each was built for the simulator it ran on, and built again for the next:
in the iPad's step, while the iPad booted, until GitHub's Mac was out of
memory and GitHub cancelled the job (run 43602029480, 14 November), and
before the screenshots. The harness copied LiveContainer's files again for
each step, unarchive.h among them, which its bridging header imports: the
whole harness built again for the iPad, 11 minutes before its first line, 5
on the iPhone (run 43578975230).

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'

The scripts' steps run here as the scripts have them, with stand-ins for
xcodebuild, xcrun, xcodegen and uname (test_heartbeat.ScriptsCase).
"""

import os
import re
import shutil
import subprocess
import time
import unittest

from test_heartbeat import HERE, ROOT, ScriptsCase, gallery, step, tools

HARNESS = ROOT / "launcher/Harness/harness.sh"


class Builds(ScriptsCase):
    def test_the_ui_tests_and_the_screenshots_build_through_build_sh_alone(self):
        for name in ("uitests.sh", "capture.sh"):
            script = (HERE / name).read_text()
            self.assertEqual(re.findall(r'^\s*"\$HERE/(\w+)\.sh"$', script, re.M), ["build"], name)
            # Unless built already, on another Mac.
            self.assertRegex(script, r'(?m)^if \[ "\$BUILT" = 1 \]; then$', name)
            # xcodebuild there only tests what build.sh built, in the shell
            # as in a list of Python's arguments.
            code = "\n".join(line for line in script.splitlines() if not line.lstrip().startswith("#"))
            actions = re.findall(r'(?:^|[\s(;&|"])xcodebuild"?,?\s+"?([\w-]+)', code)
            self.assertEqual(sorted(set(actions) - {"test-without-building"}), [], name)

    def test_the_gallery_builds_for_any_simulator(self):
        here = gallery(self.work)
        for _ in range(2):
            done = subprocess.run(["bash", str(here / "build.sh")], capture_output=True, text=True, timeout=60,
                                  env=dict(self.env, FAKE_SECONDS="0"))
            self.assertEqual(done.returncode, 0, done.stderr)
        builds = (self.work / "xcodebuild-arguments").read_text().splitlines()
        # The same each time, whatever simulator comes next: none named.
        self.assertEqual(len(builds), 2)
        self.assertEqual(builds[0], builds[1])
        self.assertIn(" -destination generic/platform=iOS Simulator ", builds[0])
        self.assertNotIn("id=", builds[0])
        # This Mac's processor alone, as Debug builds for a simulator named.
        self.assertTrue(builds[0].endswith(" ARCHS=arm64"), builds[0])

    def products(self, *xctestruns):
        """A build's products, as build-for-testing leaves them: the gallery,
        and an .xctestrun of each name of XCTESTRUNS, the last the newest."""
        found = self.work / "Products"
        (found / "Debug-iphonesimulator/CartoucheGallery.app").mkdir(parents=True, exist_ok=True)
        for i, name in enumerate(xctestruns):
            (found / name).write_text("<plist/>\n")
            os.utime(found / name, (1_000_000 + i, 1_000_000 + i))
        return found

    def booted(self, device, built=0, products=None):
        """What uitests.sh's step from the boot to bootstatus did, as xcrun's
        calls, with build.sh's among them, and the .xctestrun it found."""
        boot = step(HERE / "uitests.sh", "# The iPhone boots while the gallery builds", 'echo "   booted')
        # build.sh stands in, its call kept with xcrun's.
        tools(self.work / "here", **{"build.sh": f'echo build >> "{self.work}/xcrun-calls"\n'})
        products = products or self.products("CartoucheGallery_iphonesimulator27.2-arm64.xctestrun")
        (self.work / "xcrun-calls").unlink(missing_ok=True)
        before = (f'HERE="{self.work}/here" UDID=UDID DEVICE={device} BUILT={built} PRODUCTS="{products}"\n'
                  f'APP="{products}/Debug-iphonesimulator/CartoucheGallery.app"\nstarted=$SECONDS')
        done = self.run_step(before, boot, 'echo "xctestrun $XCTESTRUN"')
        calls = (self.work / "xcrun-calls").read_text().splitlines() if (self.work / "xcrun-calls").exists() else []
        return done, calls

    def test_the_ipad_boots_once_the_gallery_is_built(self):
        for device in ("iPhone", "iPad"):
            done, calls = self.booted(device)
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertEqual(calls.count("build"), 1, f"{device}: {calls}")
            booted = calls.index("simctl boot UDID")
            if device == "iPhone":
                # While the gallery builds.
                self.assertLess(booted, calls.index("build"), calls)
            else:
                # Once it is built.
                self.assertGreater(booted, calls.index("build"), calls)
            # Booted before the tests, either way.
            self.assertEqual(calls[-1], "simctl bootstatus UDID -b", f"{device}: {calls}")

    def test_built_already_it_builds_nothing_and_boots_at_once(self):
        for device in ("iPhone", "iPad"):
            done, calls = self.booted(device, built=1)
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertNotIn("build", calls, device)
            self.assertIn("built already", done.stdout)
            self.assertEqual(calls[0], "simctl boot UDID", f"{device}: {calls}")
            self.assertEqual(calls[-1], "simctl bootstatus UDID -b", f"{device}: {calls}")

    def test_the_tests_run_as_the_newest_xctestrun_says(self):
        products = self.products("CartoucheGallery_iphonesimulator27.1-arm64.xctestrun",
                                 "CartoucheGallery_iphonesimulator27.2-arm64.xctestrun")
        done, _ = self.booted("iPhone", built=1, products=products)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn(f"xctestrun {products}/CartoucheGallery_iphonesimulator27.2-arm64.xctestrun", done.stdout)
        # The tests themselves run as it says, the project no longer needed.
        script = (HERE / "uitests.sh").read_text()
        start = script.index("\nrun_tests() {\n")
        tests = script[start:script.index("\n}\n", start)]
        self.assertIn('xcodebuild test-without-building -xctestrun "$XCTESTRUN"', tests)
        self.assertNotIn("-project", tests)
        self.assertNotIn("-scheme", tests)

    def test_the_gallery_reads_what_its_first_launch_asks(self):
        # An option it does not read is no error: misspelt here, or renamed
        # there, the tests would start without the wait it asks for.
        script = (HERE / "uitests.sh").read_text()
        launch = script[script.index("simctl launch --terminate-running-process"):script.index("warm=$SECONDS")]
        asked = re.findall(r"-(Gallery\w+) ", launch)
        self.assertIn("GalleryReadyWithIOS", asked)
        read = (HERE / "Sources/GalleryScenario.swift").read_text()
        self.assertEqual([option for option in asked if f'forKey: "{option}"' not in read], [])

    def test_no_build_no_tests(self):
        # Neither an .xctestrun nor the gallery: the script stops before the boot.
        empty = self.work / "Empty"
        empty.mkdir()
        done, calls = self.booted("iPhone", built=1, products=empty)
        self.assertNotEqual(done.returncode, 0)
        self.assertIn("the gallery is not built", done.stdout)
        self.assertNotIn("simctl bootstatus UDID -b", calls)

    def test_the_options_come_in_any_order(self):
        script = HERE / "uitests.sh"
        parse = step(script, "DEVICE=iPhone", '[ "$DEVICE" = iPhone ] || [ "$PART" = 1/1 ] || usage')

        def parsed(*arguments):
            done = subprocess.run(["bash", "-c", "\n".join(["set -euo pipefail", parse,
                                                             'echo "$DEVICE $PART $BUILT $1"']), "uitests.sh",
                                   *arguments], capture_output=True, text=True, timeout=60)
            return done.returncode, done.stdout.strip()

        self.assertEqual(parsed("OUT"), (0, "iPhone 1/1 0 OUT"))
        self.assertEqual(parsed("--part", "2/5", "--built", "OUT"), (0, "iPhone 2/5 1 OUT"))
        self.assertEqual(parsed("--built", "--part", "2/5", "OUT"), (0, "iPhone 2/5 1 OUT"))
        self.assertEqual(parsed("--ipad", "--built", "OUT"), (0, "iPad 1/1 1 OUT"))
        for wrong in ([], ["--built"], ["--ipad"], ["--part", "2/5"], ["--part"], ["--ipad", "--part", "2/5", "OUT"],
                      ["OUT", "MORE"], ["--other", "OUT"]):
            self.assertEqual(parsed(*wrong)[0], 2, wrong)

    def test_the_screenshots_built_already_build_nothing(self):
        script = (HERE / "capture.sh").read_text()
        parse = script[script.index("PART=1/1"):script.index('HERE="$(cd "$(dirname "$0")" && pwd)"')]
        build = script[script.index('if [ "$BUILT" = 1 ]; then'):script.index('rm -rf "$BUILD/raw"')]
        tools(self.work / "here", **{"build.sh": f'echo build >> "{self.work}/calls"\n'})

        def taken(*arguments, app=True):
            (self.work / "calls").unlink(missing_ok=True)
            built = self.work / "Build"
            shutil.rmtree(built, ignore_errors=True)
            if app:
                (built / "DerivedData/Build/Products/Debug-iphonesimulator/CartoucheGallery.app").mkdir(parents=True)
            done = subprocess.run(["bash", "-c", "\n".join([
                "set -euo pipefail", parse, f'HERE="{self.work}/here" BUILD="{built}"', build,
                'echo "part $PART"']), "capture.sh", *arguments], capture_output=True, text=True, timeout=60)
            calls = (self.work / "calls").read_text().split() if (self.work / "calls").exists() else []
            return done, calls

        for wrong in (["--built"], ["--part", "3/3"], ["--other", "OUT"], ["OUT", "MORE"]):
            self.assertEqual(taken(*wrong)[0].returncode, 2, wrong)
        done, calls = taken("--part", "3/3", "OUT")
        self.assertEqual((done.returncode, calls), (0, ["build"]), done.stderr)
        self.assertIn("part 3/3", done.stdout)
        done, calls = taken("--part", "3/3", "--built", "OUT")
        self.assertEqual((done.returncode, calls), (0, []), done.stderr)
        self.assertIn("part 3/3", done.stdout)
        # Built already, but not here: no screenshot.
        done, calls = taken("--built", "OUT", app=False)
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(calls, [])
        self.assertIn("the gallery is not built", done.stdout)

    def test_a_build_packed_on_one_mac_unpacks_on_another(self):
        here = gallery(self.work)
        products = here / "Build/DerivedData/Build/Products"
        runner = products / "Debug-iphonesimulator/CartoucheGalleryUITests-Runner.app"
        runner.mkdir(parents=True)
        (runner / "CartoucheGalleryUITests-Runner").write_text("#!/bin/sh\n")
        (runner / "CartoucheGalleryUITests-Runner").chmod(0o755)
        (runner / "Info.plist").write_text("<plist/>\n")
        (products / "CartoucheGallery_iphonesimulator27.2-arm64.xctestrun").write_text("<plist/>\n")
        archive = self.work / "artifact/gallery.tar"
        packed = subprocess.run(["bash", str(here / "build.sh"), "--pack", str(archive)], capture_output=True,
                                text=True, timeout=60, env=dict(self.env, FAKE_SECONDS="0"))
        self.assertEqual(packed.returncode, 0, packed.stderr)
        self.assertIn(f"packed into {archive}", packed.stdout)
        # Built, then packed.
        self.assertEqual(len((self.work / "xcodebuild-arguments").read_text().splitlines()), 1)

        # Another Mac: no build of its own, an older one's products in the way.
        (self.work / "xcodebuild-arguments").unlink()
        shutil.rmtree(products)
        (products / "Debug-iphonesimulator").mkdir(parents=True)
        (products / "CartoucheGallery_iphonesimulator27.1-arm64.xctestrun").write_text("<plist/>\n")
        unpacked = subprocess.run(["bash", str(here / "build.sh"), "--unpack", str(archive)], capture_output=True,
                                  text=True, timeout=60, env=self.env)
        self.assertEqual(unpacked.returncode, 0, unpacked.stderr)
        self.assertIn("unpacked: CartoucheGallery_iphonesimulator27.2-arm64.xctestrun", unpacked.stdout)
        self.assertFalse((self.work / "xcodebuild-arguments").exists(), "--unpack builds nothing")
        self.assertEqual(sorted(p.name for p in products.glob("*.xctestrun")),
                         ["CartoucheGallery_iphonesimulator27.2-arm64.xctestrun"])
        # The runner's program can still run: the archive kept its mode.
        self.assertTrue(os.access(runner / "CartoucheGalleryUITests-Runner", os.X_OK))
        self.assertEqual((runner / "Info.plist").read_text(), "<plist/>\n")

    def test_what_is_no_build_does_not_unpack(self):
        here = gallery(self.work)
        stray = self.work / "stray"
        (stray / "Products").mkdir(parents=True)
        (stray / "Products/readme.txt").write_text("not a build\n")
        archive = self.work / "stray.tar"
        subprocess.run(["tar", "-cf", str(archive), "-C", str(stray), "Products"], check=True)
        for arguments, code, said in (((["--unpack", str(archive)]), 1, "holds no .xctestrun"),
                                      ((["--unpack", str(self.work / "none.tar")]), 1, "no build in"),
                                      ((["--unpack"]), 2, "usage"), ((["--pack"]), 2, "usage"),
                                      ((["--other", "x"]), 2, "usage")):
            done = subprocess.run(["bash", str(here / "build.sh"), *arguments], capture_output=True, text=True,
                                  timeout=60, env=self.env)
            self.assertEqual(done.returncode, code, arguments)
            self.assertIn(said, done.stderr, arguments)
        self.assertFalse((self.work / "xcodebuild-arguments").exists())

    def test_the_run_builds_once_for_its_nine_macs(self):
        workflow = (ROOT / ".github/workflows/screens.yml").read_text()
        jobs = dict(re.findall(r"(?ms)^  (\w+):\n(.*?)(?=^  \w+:\n|\Z)", workflow.split("\njobs:\n", 1)[1]))
        build = jobs["build"]
        self.assertIn("needs: taken\n", build)
        self.assertIn("run: launcher/Gallery/build.sh --pack build/gallery/gallery.tar\n", build)
        self.assertRegex(build, r"name: launcher-gallery-build\n +path: build/gallery/gallery\.tar\n")
        for job, script in (("screens", "uitests.sh"), ("ipad", "uitests.sh"), ("shots", "capture.sh")):
            block = jobs[job]
            self.assertIn("needs: [taken, build]\n", block, job)
            self.assertIn("needs.build.result == 'success'", block, job)
            self.assertRegex(block, r"name: launcher-gallery-build\n +path: build/gallery\n", job)
            unpack = block.index("launcher/Gallery/build.sh --unpack build/gallery/gallery.tar\n")
            run = re.search(rf"launcher/Gallery/{script} [^\n]*--built ", block)
            self.assertIsNotNone(run, job)
            self.assertLess(unpack, run.start(), job)
            # Nothing else builds there.
            self.assertNotIn("xcodegen", block, job)
        # Every Mac of the run but the build's takes it.
        self.assertEqual(sorted(key for key, block in jobs.items() if "runs-on: xcode-27" in block),
                         ["build", "ipad", "screens", "shots"])
        # A build that fails skips the others, and fails the verdict.
        self.assertIn("needs: [build, screens, ipad, shots]\n", jobs["verdict"])

    def run_harness(self, udid, **env):
        tests = step(HARNESS, 'echo "== building the harness and running its tests"', 'STATUS="${STATUSES[0]}"')
        before = (f'OUT="{self.work}" HERE="{self.work}" BUILD="{self.work}" UDID={udid} VERSION=1.0\n'
                  "ONLY=(-only-testing:CartoucheHarnessTests/IPadTests)")
        (self.work / "xcodebuild-arguments").unlink(missing_ok=True)
        done = self.run_step(before, tests, 'echo "status $STATUS"', FAKE_SECONDS="0", **env)
        self.assertEqual(done.returncode, 0, done.stderr)
        return done.stdout, (self.work / "xcodebuild-arguments").read_text().splitlines()

    def test_the_harness_builds_for_any_simulator_then_tests_on_its_own(self):
        printed, iphone = self.run_harness("IPHONE")
        self.assertIn("status 0", printed)
        self.assertEqual(len(iphone), 2, iphone)
        build, tests = iphone
        self.assertTrue(build.startswith("build-for-testing "), build)
        self.assertIn(" -destination generic/platform=iOS Simulator ", build)
        self.assertNotIn("id=", build)
        self.assertIn(" ARCHS=arm64 ", build)
        self.assertIn(" MARKETING_VERSION=1.0", build)
        self.assertTrue(tests.startswith("test-without-building "), tests)
        self.assertIn(" -destination platform=iOS Simulator,id=IPHONE ", tests)
        self.assertIn(f" -resultBundlePath {self.work}/CartoucheHarness.xcresult ", tests)
        self.assertTrue(tests.endswith(" -only-testing:CartoucheHarnessTests/IPadTests"), tests)
        for both in (build, tests):
            self.assertIn(f" -derivedDataPath {self.work}/DerivedData ", both)

        # The iPad's step builds the same, which it then finds done.
        _, ipad = self.run_harness("IPAD")
        self.assertEqual(ipad[0], build)
        self.assertIn(" -destination platform=iOS Simulator,id=IPAD ", ipad[1])

        # A build that fails tests nothing, and its status is the script's.
        printed, failed = self.run_harness("IPHONE", FAKE_STATUS="65")
        self.assertEqual(failed, [build])
        self.assertIn("status 65", printed)

    def test_the_harness_writes_again_only_the_files_that_changed(self):
        copy = step(HARNESS, 'echo "== LiveContainer\'s files, with Cartouche\'s patches"', 'rm -rf "$BUILD/patched"')
        lc = self.work / "lc"
        files = ["LiveContainerSwiftUI/Models/LCAppModel.swift", "LiveContainerSwiftUI/Models/LCContainer.swift",
                 "LiveContainerSwiftUI/Utilities/unarchive.h", "LiveContainerSwiftUI/Utilities/unarchive.m",
                 "LiveContainerSwiftUI/Utilities/archive.h", "LiveContainerSwiftUI/Utilities/archive_entry.h",
                 "Resources/Localizable.xcstrings"]
        for name in files + ["LiveContainerSwiftUI/Utilities/other.m", "README.md"]:
            (lc / name).parent.mkdir(parents=True, exist_ok=True)
            (lc / name).write_text(f"// {name}\n")
        # A patch of Cartouche's, applied to the copy.
        patches = self.work / "root/app/patches/livecontainer"
        patches.mkdir(parents=True)
        (patches / "0001-model.patch").write_text(
            "--- a/LiveContainerSwiftUI/Models/LCAppModel.swift\n"
            "+++ b/LiveContainerSwiftUI/Models/LCAppModel.swift\n"
            "@@ -1 +1 @@\n"
            "-// LiveContainerSwiftUI/Models/LCAppModel.swift\n"
            "+// LiveContainerSwiftUI/Models/LCAppModel.swift, patched\n")
        built = self.work / "build/LiveContainer"

        def copied():
            done = self.run_step(f'ROOT="{self.work}/root" LC="{lc}" BUILD="{self.work}/build"', copy)
            self.assertEqual(done.returncode, 0, done.stderr)
            found = sorted(str(p.relative_to(built)) for p in built.rglob("*") if p.is_file())
            self.assertEqual(found, sorted(files))
            # A moment, that a file written again shows a later time.
            time.sleep(0.05)
            return {name: (os.stat(built / name).st_ino, os.stat(built / name).st_mtime_ns) for name in files}

        first = copied()
        self.assertEqual((built / files[0]).read_text(), "// LiveContainerSwiftUI/Models/LCAppModel.swift, patched\n")
        # Nothing changed: nothing written.
        self.assertEqual(copied(), first)
        # One file changed: that one alone.
        (lc / files[1]).write_text("// changed\n")
        second = copied()
        self.assertEqual((built / files[1]).read_text(), "// changed\n")
        self.assertEqual({name for name in files if second[name] != first[name]}, {files[1]})
        # A file left from before, as of a list that had it: gone, the
        # others as they were.
        (built / "LiveContainerSwiftUI/Utilities/stale.m").write_text("// stale\n")
        self.assertEqual(copied(), second)


if __name__ == "__main__":
    unittest.main()
