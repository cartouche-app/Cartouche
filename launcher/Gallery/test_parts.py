"""parts.py: the screenshots and the UI tests on an iPhone, shared between
several of GitHub's Macs (screens.yml), each taken once, none left out, the
UI tests by how long each class takes (uitests-seconds.json), and the
options uitests.sh gives xcodebuild for a part, as it runs them.

    python3 -m unittest discover -s launcher/Gallery -p 'test_*.py'
"""

import json
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import parts  # noqa: E402
from test_heartbeat import step  # noqa: E402

SCENARIOS = json.loads((HERE / "scenarios.json").read_text())["scenarios"]
UITESTS = HERE / "UITests"
TARGET = "CartoucheGalleryUITests"


def shots():
    """How many parts the job of the screenshots takes every screen in, by
    default, and its timeout in minutes, as screens.yml has them."""
    workflow = (HERE.parents[1] / ".github/workflows/screens.yml").read_text()
    block = re.search(r"^  shots:\n(.*?)(?=^  \w+:\n)", workflow, re.M | re.S).group(1)
    every = re.search(r"^ +part: \$\{\{ fromJSON\(needs\.taken\.outputs\.parts \|\| '\[([^\]]*)\]'\) \}\}$", block, re.M)
    timeout = re.search(r"^    timeout-minutes: (\d+)$", block, re.M)
    return len(every.group(1).split(",")), int(timeout.group(1))


def weighed():
    """How long each class of the repository's UI tests takes, as parts.py
    shares them."""
    return parts.weights(parts.classes(UITESTS), parts.seconds())


def stamped(*lines):
    """LINES as GitHub keeps a job's log, each stamped with its time."""
    return "".join(f"2026-12-10T08:{i // 60:02d}:{i % 60:02d}.1234567Z {line}\n" for i, line in enumerate(lines))


def case(name, test, result, seconds):
    """xcodebuild's line at the end of a test."""
    return f"Test Case '-[{TARGET}.{name} {test}]' {result} ({seconds:.3f} seconds)."


def run_by(options, every):
    """The classes of EVERY that xcodebuild runs with OPTIONS."""
    only = {o.split("/", 1)[1] for o in options if o.startswith(f"-only-testing:{TARGET}/")}
    skipped = {o.split("/", 1)[1] for o in options if o.startswith(f"-skip-testing:{TARGET}/")}
    return (only or set(every)) - skipped


class Parse(unittest.TestCase):
    def test_reads_a_part_of_so_many(self):
        self.assertEqual(parts.parse("1/3"), (1, 3))
        self.assertEqual(parts.parse("3/3"), (3, 3))
        self.assertEqual(parts.parse("1/1"), (1, 1))

    def test_refuses_what_is_not_a_part(self):
        for text in ("0/2", "3/2", "1", "1/0", "a/b", "", "1/2/3", "-1/2"):
            with self.assertRaises(ValueError, msg=text):
                parts.parse(text)


class Screenshots(unittest.TestCase):
    def test_every_scenario_once_whatever_the_parts(self):
        names = [s["name"] for s in SCENARIOS]
        for count in range(1, 6):
            taken = [s["name"] for part in range(1, count + 1) for s in parts.scenarios(SCENARIOS, part, count)]
            self.assertEqual(sorted(taken), sorted(names), count)

    def test_one_part_is_every_scenario_in_its_order(self):
        self.assertEqual(parts.scenarios(SCENARIOS, 1, 1), SCENARIOS)

    def test_the_last_part_takes_the_devices_the_others_share_the_sized(self):
        devices = [s for s in SCENARIOS if s.get("device")]
        sized = [s for s in SCENARIOS if not s.get("device")]
        self.assertTrue(devices and sized)
        self.assertEqual(parts.scenarios(SCENARIOS, 3, 3), devices)
        first, second = parts.scenarios(SCENARIOS, 1, 3), parts.scenarios(SCENARIOS, 2, 3)
        # One by one, in their order, so that neither part has more than one more.
        self.assertEqual(first, sized[0::2])
        self.assertEqual(second, sized[1::2])
        self.assertLessEqual(len(first) - len(second), 1)

    def test_each_part_ends_before_its_job_is_cut(self):
        # The slowest parts the CI took. Of the sized scenarios, part 2 of
        # 3 on 28 November: 101 scenarios in 2255 s on the largest iPad,
        # and 794 s more for the rest of its job, the gallery built, the
        # iPad booted and the screenshots uploaded (run 46194074646, 51
        # minutes). Of the devices', part 3 of 3 on 29 November: 23
        # scenarios on 3 devices in 831 s, each device's boot and the
        # gallery's install on it 558 s on average, and 223 s for the rest
        # of its job (run 46259841972, 45 minutes). A quarter more for a
        # Mac slower still.
        count, timeout = shots()
        sized = max(len(parts.scenarios(SCENARIOS, part, count)) for part in range(1, count))
        devices = parts.scenarios(SCENARIOS, count, count)
        for what, seconds in (("sized", 794 + 2255 / 101 * sized),
                              ("devices'", 223 + 558 * len({s["device"] for s in devices}) + 831 / 23 * len(devices))):
            self.assertLessEqual(seconds / 60 * 1.25, timeout,
                                 f"A part of the {what} scenarios takes up to {seconds / 60:.0f} minutes: "
                                 "raise the screenshots' timeout, or share them between more Macs (screens.yml)")

    def test_the_screens_a_pull_request_names_end_on_one_mac_before_its_job_is_cut(self):
        # As many as one Mac takes, the slowest first: every device's, each
        # device booted, then sized ones, at the speeds of the slowest parts
        # above, with the rest of a job of the sized scenarios, the iPad's
        # boot among it.
        _, timeout = shots()
        devices = [s for s in SCENARIOS if s.get("device")]
        named = (devices + [s for s in SCENARIOS if not s.get("device")])[:parts.ONE_MAC]
        devices = [s for s in named if s.get("device")]
        seconds = (794 + 2255 / 101 * (len(named) - len(devices))
                   + 558 * len({s["device"] for s in devices}) + 831 / 23 * len(devices))
        self.assertLessEqual(seconds / 60 * 1.25, timeout,
                             f"{parts.ONE_MAC} screens on one Mac take up to {seconds / 60:.0f} minutes: "
                             "take fewer on one Mac (parts.ONE_MAC), or raise the screenshots' timeout (screens.yml)")

    def test_a_part_without_a_scenario_is_refused(self):
        sized = [{"name": "home"}, {"name": "system"}]
        with self.assertRaisesRegex(ValueError, "part 2 of 2 has no scenario"):
            parts.scenarios(sized, 2, 2)
        with self.assertRaisesRegex(ValueError, "part 3 of 4 has no scenario"):
            parts.scenarios(sized + [{"name": "duo", "device": "iPhone Duo"}], 3, 4)


class Named(unittest.TestCase):
    """The screens a pull request's description names, on its line
    Screenshots: (screens.yml)."""

    EVERY = [{"name": "iphone-home"}, {"name": "iphone-sheet-saves"}, {"name": "iphone-sheet-saves-newer"},
             {"name": "iphone-system"}, {"name": "tv-paused", "device": "iPhone 17 Pro"}]

    def names(self, text):
        return parts.asked(text, self.EVERY)

    def test_without_the_line_every_screen(self):
        every = [s["name"] for s in self.EVERY]
        for text in ("", None, "Fixes the sign-in.\n\nNo screenshots: nothing shows.", "screenshots: iphone-home"):
            self.assertEqual(self.names(text), (every, []), text)

    def test_the_line_names_scenarios_and_patterns_in_the_galleries_order(self):
        text = "Shows the saves.\n\nScreenshots: `iphone-sheet-saves*`, tv-paused iphone-home\n\nMore."
        self.assertEqual(self.names(text),
                         (["iphone-home", "iphone-sheet-saves", "iphone-sheet-saves-newer", "tv-paused"], []))
        # Each once, whatever names it twice; the first such line alone.
        self.assertEqual(self.names("  Screenshots: iphone-home iphone-h*\nScreenshots: iphone-system"),
                         (["iphone-home"], []))

    def test_a_name_of_no_scenario_is_told(self):
        self.assertEqual(self.names("Screenshots: iphone-home iphone-hom ipad-*"), (["iphone-home"], ["iphone-hom", "ipad-*"]))
        # Naming none, every screen.
        self.assertEqual(self.names("Screenshots: home"), ([s["name"] for s in self.EVERY], ["home"]))
        self.assertEqual(self.names("Screenshots:"), ([s["name"] for s in self.EVERY], []))

    def test_the_pull_request_templates_text_names_none(self):
        template = (HERE.parents[1] / ".github/pull_request_template.md").read_text()
        self.assertIn("Screenshots:", template)
        self.assertEqual(parts.asked(template, SCENARIOS), ([s["name"] for s in SCENARIOS], []))

    def test_only_takes_those_named_in_the_galleries_order(self):
        self.assertEqual(parts.only(self.EVERY, ["tv-paused", "iphone-home"]), [self.EVERY[0], self.EVERY[4]])
        with self.assertRaisesRegex(ValueError, "no scenario is named home, iphone-hom"):
            parts.only(self.EVERY, ["iphone-home", "iphone-hom", "home"])

    def test_what_the_first_job_says(self):
        outputs, warnings, said = parts.plan("Screenshots: tv-paused iphone-home nothing", self.EVERY)
        self.assertEqual(outputs["scenarios"], "iphone-home,tv-paused")
        self.assertEqual(outputs["parts"], "[1]")
        self.assertRegex(outputs["key"], r"^-[0-9a-f]{16}$")
        self.assertEqual(warnings, ["No scenario of launcher/Gallery/scenarios.json is named nothing, as the line "
                                    "Screenshots: of this pull request's description has it"])
        self.assertEqual(said, "Screenshots of the 2 screens the description names, on one Mac: `iphone-home`, `tv-paused`.")
        # The same screens, the same key, however the line names them; other
        # screens, another.
        self.assertEqual(parts.plan("Screenshots: iphone-h* tv-*", self.EVERY)[0], outputs)
        self.assertNotEqual(parts.plan("Screenshots: iphone-home", self.EVERY)[0]["key"], outputs["key"])
        self.assertEqual(parts.plan("Screenshots: iphone-home", self.EVERY)[2],
                         "Screenshots of the 1 screen the description names, on one Mac: `iphone-home`.")

    def test_every_screen_in_the_workflows_parts(self):
        every = {"scenarios": "", "parts": "", "key": ""}
        self.assertEqual(parts.plan("No line.", self.EVERY), (every, [], "Screenshots of every screen, in parts."))
        self.assertEqual(parts.plan("Screenshots: *", self.EVERY)[0], every)
        # More than one Mac takes.
        many = [{"name": f"iphone-{i}"} for i in range(parts.ONE_MAC + 2)]
        self.assertEqual(parts.plan("Screenshots: iphone-1*", many)[0]["parts"], "[1]")
        outputs, _, said = parts.plan(f"Screenshots: {' '.join(f'iphone-{i}' for i in range(parts.ONE_MAC + 1))}", many)
        self.assertEqual(outputs, every)
        self.assertEqual(said, f"The description names {parts.ONE_MAC + 1} screens, more than the {parts.ONE_MAC} one "
                               "Mac takes: screenshots of every screen, in parts.")

    def test_the_command_writes_the_outputs_and_the_summary(self):
        work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, work, True)
        scenarios, output, summary = work / "scenarios.json", work / "output", work / "summary"
        scenarios.write_text(json.dumps({"scenarios": self.EVERY}))
        output.write_text("changes=xcode-27.2-abc\n")
        done = subprocess.run([sys.executable, str(HERE / "parts.py"), "asked", str(scenarios), str(output), str(summary)],
                              input="Screenshots: iphone-home 100%-wrong\n", capture_output=True, text=True, timeout=30)
        self.assertEqual(done.returncode, 0, done.stderr)
        lines = output.read_text().splitlines()
        self.assertEqual(lines[:3], ["changes=xcode-27.2-abc", "scenarios=iphone-home", "parts=[1]"])
        self.assertRegex(lines[3], r"^key=-[0-9a-f]{16}$")
        self.assertEqual(summary.read_text(), "Screenshots of the 1 screen the description names, on one Mac: `iphone-home`.\n")
        self.assertIn("::warning::No scenario of launcher/Gallery/scenarios.json is named 100%25-wrong,", done.stdout)
        # A file it cannot read stops it.
        done = subprocess.run([sys.executable, str(HERE / "parts.py"), "asked", str(work / "none.json"), str(output), str(summary)],
                              input="", capture_output=True, text=True, timeout=30)
        self.assertEqual(done.returncode, 1)
        self.assertIn("parts.py: ", done.stderr)


class UITests(unittest.TestCase):
    def setUp(self):
        self.work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.work, True)

    def test_finds_each_class_with_its_tests(self):
        (self.work / "ConsoleTestCase.swift").write_text(
            "class ConsoleTestCase: XCTestCase {\n    func tap() {}\n}\n")
        (self.work / "HomeUITests.swift").write_text(
            "final class HomeUITests: ConsoleTestCase {\n"
            "    func testOpens() throws {}\n    func testScrolls() {}\n    private func helper() {}\n}\n"
            "final class SheetUITests: ConsoleTestCase {\n    func testCloses() async throws {}\n}\n")
        (self.work / "IPadUITests.swift").write_text(
            "final class IPadUITests: ConsoleTestCase {\n    func testSideBySide() {}\n}\n")
        # The base class, without a test, and the iPad's, which run on an iPad alone, are not shared.
        self.assertEqual(parts.classes(self.work), {"HomeUITests": 2, "SheetUITests": 1})

    def test_the_classes_of_the_repository(self):
        found = parts.classes(UITESTS)
        files = {path.stem for path in UITESTS.glob("*UITests.swift")} - {"IPadUITests"}
        self.assertEqual(set(found), files)
        self.assertTrue(all(count > 0 for count in found.values()), found)

    def test_every_class_runs_once_whatever_the_parts(self):
        found = weighed()
        every = set(found) | {"IPadUITests"}
        for count in range(1, 7):
            runs = [run_by(parts.options(found, part, count), every) for part in range(1, count + 1)]
            self.assertEqual(sorted(name for names in runs for name in names), sorted(found), count)
            self.assertTrue(all(runs), count)

    def test_a_class_it_does_not_know_runs_in_the_last_part(self):
        found = weighed()
        every = set(found) | {"IPadUITests", "NewUITests"}
        self.assertIn("NewUITests", run_by(parts.options(found, 2, 2), every))
        self.assertNotIn("NewUITests", run_by(parts.options(found, 1, 2), every))

    def test_a_class_weighs_its_tests_times_the_seconds_a_test_of_it_takes(self):
        # A class not measured yet, as one just added, takes as long a test
        # as the measured ones on average: (2 × 10 + 3 × 1) / 5 s here.
        self.assertEqual(parts.weights({"HomeUITests": 2, "SheetUITests": 3, "NewUITests": 4},
                                       {"HomeUITests": 10.0, "SheetUITests": 1.0, "GoneUITests": 99.0}),
                         {"HomeUITests": 20.0, "SheetUITests": 3.0, "NewUITests": 4 * 23 / 5})
        # A test as long as another where none is measured.
        self.assertEqual(parts.weights({"HomeUITests": 2, "SheetUITests": 3}, {}),
                         {"HomeUITests": 2.0, "SheetUITests": 3.0})

    def test_the_longest_classes_go_first_each_to_the_part_that_has_the_least(self):
        # By their seconds, not by how many tests they have: two tests that
        # launch no gallery weigh next to nothing.
        self.assertEqual(parts.shared({"AmiiboUITests": 150.0, "ShortcutUITests": 140.0, "WatchUITests": 0.2,
                                       "ImportUITests": 100.0}, 2),
                         [["AmiiboUITests", "WatchUITests"], ["ImportUITests", "ShortcutUITests"]])

    def test_the_measured_classes_are_the_repositorys(self):
        # A class renamed or removed leaves uitests-seconds.json with it.
        document = json.loads(parts.SECONDS.read_text())
        self.assertEqual(document["about"], parts.ABOUT)
        measured = parts.seconds()
        self.assertLessEqual(set(measured), set(parts.classes(UITESTS)))
        self.assertTrue(all(taken > 0 for taken in measured.values()), measured)

    def test_measures_each_class_from_the_jobs_logs(self):
        first = stamped(
            "Image: xcode-27-arm64", "Version: 20261123.0387.2",
            case("HomeUITests", "testOpens", "passed", 10),
            # Failed, then run again: both count, for one test.
            case("HomeUITests", "testScrolls", "failed", 20), case("HomeUITests", "testScrolls", "passed", 22),
            case("WatchUITests", "testSplits", "passed", 0.2),
            # The iPad's, which run on an iPad alone.
            case("IPadUITests", "testSideBySide", "passed", 50),
            "== UI tests: 900 s in all",
            # What uitests.sh tells again of the tests that failed.
            case("HomeUITests", "testScrolls", "failed", 20))
        second = stamped("Image: xcode-27-arm64", "Version: 20261207.0423.1",
                         case("HomeUITests", "testOpens", "passed", 12),
                         case("HomeUITests", "testScrolls", "passed", 18))
        self.assertEqual(parts.measure([first, second]),
                         {"HomeUITests": (52 / 2 + 30 / 2) / 2, "WatchUITests": 0.2})
        self.assertEqual(parts.measured([first, second, stamped("No test here")]),
                         "2 jobs of 2026-12-10, on xcode-27-arm64 20261123.0387.2, xcode-27-arm64 20261207.0423.1")
        self.assertEqual(parts.measure([stamped("No test here")]), {})

        # The command prints the file anew, from logs on disk.
        (self.work / "1.log").write_text(first)
        (self.work / "2.log").write_text(second)
        done = subprocess.run([sys.executable, str(HERE / "parts.py"), "measure",
                               str(self.work / "1.log"), str(self.work / "2.log")],
                              capture_output=True, text=True, timeout=60)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(json.loads(done.stdout),
                         {"about": parts.ABOUT, "measured": parts.measured([first, second]),
                          "seconds": parts.measure([first, second])})
        (self.work / "none.log").write_text(stamped("No test here"))
        for wrong, code in ((["measure", str(self.work / "none.log")], 1),
                            (["measure", str(self.work / "gone.log")], 1), (["measure"], 2)):
            done = subprocess.run([sys.executable, str(HERE / "parts.py"), *wrong],
                                  capture_output=True, text=True, timeout=60)
            self.assertEqual(done.returncode, code, wrong)

    def test_the_parts_take_about_as_long(self):
        workflow = (HERE.parents[1] / ".github/workflows/screens.yml").read_text()
        block = re.search(r"^  screens:\n(.*?)(?=^  \w+:\n)", workflow, re.M | re.S).group(1)
        count = len(re.search(r"^ +part: \[([^\]]*)\]", block, re.M).group(1).split(","))
        found = weighed()
        loads = [sum(found[name] for name in names) for names in parts.shared(found, count)]
        self.assertLessEqual(max(loads) - min(loads), max(found.values()), loads)

    def test_each_part_ends_before_its_job_is_cut(self):
        # A part of the UI tests on an iPhone at the slowest the CI ran
        # them. From the job's start to the first test, the gallery built
        # once for the whole run (screens.yml, Build the gallery): 903 s,
        # the slowest of the 83 jobs of 20 to 22 December, which took 256
        # to 903 s (Full test pass 50679690360, part 1 of 5: the simulator
        # booted in 248 s, the gallery's first launch settled in 245 s, and
        # xcodebuild took four minutes more to the first test); each job
        # built the gallery itself before, and took up to 1316 s (run
        # 48499594632, part 1 of 3). Then its tests 1.58 times as long as
        # uitests-seconds.json had them, on the Macs of macOS 27.2.1 (image
        # 20261207.0423 of xcode-27, from 10 December), whose memory a
        # booted iPhone left 30 % free rather than 63 % (part 1 of 3 of run
        # 48499594632's second attempt: 2145 s for 1360); of the 78 jobs of
        # 17 to 29 December it has been measured on since, on the image
        # that followed, the slowest took 1.52 times as long as it says,
        # two of its tests run again after failing (Full test pass
        # 51853983562, part 4 of 5). And 82 s after the last for what the
        # log tells of them (run 47976923645, part 1 of 3). In three parts,
        # a part took 58 of its job's 60 minutes on the Macs of 27.2.1 (run
        # 48499594632), and in two, of 37 tests and 36, a part was cut at
        # its job's 50 minutes with every test passed (runs 46264241055,
        # 46427676291 and 46437743263). A quarter more for a Mac slower
        # still.
        workflow = (HERE.parents[1] / ".github/workflows/screens.yml").read_text()
        block = re.search(r"^  screens:\n(.*?)(?=^  \w+:\n)", workflow, re.M | re.S).group(1)
        count = len(re.search(r"^ +part: \[([^\]]*)\]", block, re.M).group(1).split(","))
        timeout = int(re.search(r"^    timeout-minutes: (\d+)$", block, re.M).group(1))
        found = weighed()
        most = max(sum(found[name] for name in names) for names in parts.shared(found, count))
        minutes = (903 + 1.58 * most + 82) / 60
        self.assertLessEqual(minutes * 1.25, timeout,
                             f"{count} parts, of {most:.0f} s of tests at most, take up to {minutes:.0f} minutes: "
                             "share the UI tests between more Macs (screens.yml)")

    def test_one_part_is_every_test_but_the_ipads(self):
        self.assertEqual(parts.options({"HomeUITests": 2}, 1, 1), [f"-skip-testing:{TARGET}/IPadUITests"])

    def test_a_part_without_a_class_is_refused(self):
        with self.assertRaisesRegex(ValueError, "part 2 of 3 has no UI test"):
            parts.options({"HomeUITests": 2}, 2, 3)
        # The last runs whatever the others do not, none here.
        self.assertEqual(parts.options({"HomeUITests": 2}, 3, 3),
                         [f"-skip-testing:{TARGET}/IPadUITests", f"-skip-testing:{TARGET}/HomeUITests"])

    def test_uitests_sh_gives_xcodebuild_the_options_of_its_part(self):
        tests = step(HERE / "uitests.sh", "# The tests of this run:", 'echo "   tests:')
        found = weighed()

        def given(device, part):
            done = subprocess.run(["bash", "-c", "\n".join([
                "set -euo pipefail", f'HERE="{HERE}" DEVICE={device} PART={part}', tests,
                'printf "%s\\n" "${TESTS[@]}"'])], capture_output=True, text=True, timeout=60)
            return done.returncode, done.stdout.splitlines(), done.stderr

        for part in ("1/2", "2/2", "1/1"):
            code, printed, said = given("iPhone", part)
            self.assertEqual(code, 0, said)
            self.assertEqual(printed[0], "   tests: " + " ".join(parts.options(found, *parts.parse(part))))
            self.assertEqual(printed[1:], parts.options(found, *parts.parse(part)))
        code, printed, said = given("iPad", "1/1")
        self.assertEqual((code, printed[1:]), (0, [f"-only-testing:{TARGET}/IPadUITests"]), said)
        # A part that is none stops the script before its tests.
        code, printed, said = given("iPhone", "3/2")
        self.assertNotEqual(code, 0)
        self.assertEqual(printed, [])
        self.assertIn("not a part", said)

    def test_the_command_prints_one_option_a_line(self):
        done = subprocess.run([sys.executable, str(HERE / "parts.py"), "tests", "1/2", str(UITESTS)],
                              capture_output=True, text=True, timeout=60)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.splitlines(), parts.options(weighed(), 1, 2))
        for wrong, code in ((["tests", "1/2"], 2), (["tests", "0/2", str(UITESTS)], 1),
                            (["tests", "1/2", str(self.work)], 1)):
            done = subprocess.run([sys.executable, str(HERE / "parts.py"), *wrong],
                                  capture_output=True, text=True, timeout=60)
            self.assertEqual(done.returncode, code, wrong)


class Scripts(unittest.TestCase):
    def test_capture_sh_takes_its_part_alone(self):
        script = (HERE / "capture.sh").read_text()
        python = script[script.index("<<'PY'"):]
        named = python.index('document["scenarios"] = parts.only(document["scenarios"], sys.argv[5].split(","))')
        chosen = python.index('document["scenarios"] = parts.scenarios(document["scenarios"], PART, PARTS)')
        # Read before those named are, and this part's chosen among them, the
        # scenarios are its own after.
        self.assertLess(python.index('document = json.loads((HERE / "scenarios.json").read_text())'), named)
        self.assertLess(named, chosen)
        self.assertEqual(python.count('document["scenarios"] = '), 2)
        self.assertIn('python3 -u - "$HERE" "$OUT" "$BUILD" "$PART" "$ONLY" <<\'PY\'', script)
        self.assertIn('--only) [ $# -ge 2 ] || usage; ONLY="$2"; shift 2 ;;', script)

    def test_the_workflow_runs_each_part(self):
        workflow = (HERE.parents[1] / ".github/workflows/screens.yml").read_text()
        for script, job in (("uitests.sh", "screens"), ("capture.sh", "shots")):
            self.assertIn(f'launcher/Gallery/{script} --part "$PART" ', workflow)
            block = re.search(rf"^  {job}:\n(.*?)(?=^  \w+:\n)", workflow, re.M | re.S).group(1)
            self.assertIn("PART: ${{ matrix.part }}/${{ strategy.job-total }}", block, job)
            self.assertIn("fail-fast: false", block, job)


if __name__ == "__main__":
    unittest.main()
