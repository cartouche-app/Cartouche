"""The step a build that did not build ended at, named: nxnative's stage, or
before its first stage, the step it was at (build.py, STEPS), and before
nxnative ran, the builder's own (status.py, OWN_STEPS). From 10 to 19
December 2026, more than a hundred builds failed on more than twenty Macs
before nxnative's first stage, in a second or two, and the measurements
said no step: nobody could tell what to fix (the audit of 19 December, B5).

nxnative's words are its script's (build_ipa_from_nsp.py, its _main, a5e24b80):
its say() puts the time before each message.
"""

from __future__ import annotations

import json
import sys
from types import SimpleNamespace

from cartouche_builder import build, causes
from cartouche_builder import status as statuses
from cartouche_builder.paths import Paths

from support import MKW, Home

# What nxnative says before its first stage, in order, for a game's
# packages built into an IPA.
OUTPUT = "[21:04:09] output IPA: /builds/out/0100152000022000.ipa"
WORK = "[21:04:09] work folder (extracted game files in extract/, deleted after the IPA is built): /builds/0100152000022000"
BASE = "[21:04:10] base: Mario Kart World [0100152000022000][v0].nsp"
UPDATE = "[21:04:10] update v131072: Mario Kart World [0100152000022800][v131072].nsp"


class Steps(Home):
    def nxnative(self, said: list[str], code: int = 1, stages: list[str] = (), stderr: str = "") -> tuple[build.Result, list[str], str]:
        """A build by a stand-in for nxnative that starts STAGES, says SAID
        (each a message; one starting with "[RED] " an error), writes
        STDERR and ends with CODE: its result, the stages the app was told
        of, and the last line of its log."""
        events = [{"ev": "stage", "k": k, "n": len(stages), "name": name, "step": ""} for k, name in enumerate(stages, 1)]
        events += [{"ev": "say", "msg": message} for message in said]
        script = self.tmp / "nxnative.py"
        script.write_text("import json, sys\n"
                          f"for event in json.loads({json.dumps(events)!r}):\n"
                          "    print(json.dumps(event), flush=True)\n"
                          f"sys.stderr.write({stderr!r})\n"
                          f"sys.exit({code})\n")
        told: list[str] = []
        log = self.tmp / "logs" / "build.log"
        result = build.run([sys.executable, str(script)], self.tmp, {"PATH": "/usr/bin:/bin"}, log, on_progress=lambda progress: told.append(progress.stage))
        return result, told, log.read_text().splitlines()[-1]

    def test_before_its_first_stage_the_step_its_last_words_name(self):
        # Reading the game's packages and their keys: nothing said yet.
        keys = ("Mario Kart World [0100152000022800][v131072].nsp (and 1 more files): prod.keys has no key_area_key_application_14 (master key 14, which came with "
                "firmware 21.0.0): the keys are older than the game; dump prod.keys again from a console on firmware 21.0.0 or later")
        result, told, last = self.nxnative(["[21:04:08] skipping Mario Kart World.nsp.part: neither an NSP (PFS0) nor an XCI (HEAD at 0x100)", f"[RED] {keys}"])
        self.assertEqual((result.stage, result.cause, told[-1]), ("read game files", "old_keys", "read game files"))
        self.assertEqual(last, f"# exit 1 after 0 s at the step 'read game files': {keys}")
        # This Mac's tools, once it said its work folder.
        result, told, _ = self.nxnative([OUTPUT, WORK, "[RED] tools not found: zstd (brew install zstd)"])
        self.assertEqual((result.stage, told[-1]), ("check tools", "check tools"))
        # The versions it takes, once it said the base game.
        result, _, _ = self.nxnative([OUTPUT, WORK, BASE, "[RED] no NSP for update v196608 (the game profile needs these versions: v0, v196608)"])
        self.assertEqual(result.stage, "pick versions")
        result, _, _ = self.nxnative([OUTPUT, WORK, BASE, UPDATE, "[RED] nx_extract is missing"])
        self.assertEqual(result.stage, "pick versions")
        # The room the build needs, which a full disk's cause says too.
        result, _, _ = self.nxnative([OUTPUT, WORK, BASE, UPDATE, "[RED] less than 32 GB free on the volume of /builds/0100152000022000"])
        self.assertEqual((result.stage, result.cause), ("check room", "no_space"))
        # Its own exception, its class alone: in the shader translator's
        # first start, among the checks of the tools.
        traceback = "Traceback (most recent call last):\n  File \"build_ipa_from_nsp.py\", line 1640, in check_translator\nTimeoutError: timed out\n"
        result, _, _ = self.nxnative([OUTPUT, WORK, "[RED] TimeoutError: timed out"], stderr=traceback)
        self.assertEqual((result.stage, result.cause, causes.exception_in(result.stderr)), ("check tools", "crashed", "TimeoutError"))

    def test_why_it_left_each_package_out_is_kept_for_the_cause(self):
        """nxnative says why it takes none of the packages before its error,
        a line for each file, with the time as any other: its error says only
        that it found no game (causes.LEFT_OUT)."""
        unread = [f"[RED] skipping Mario Kart World [{MKW}][{version}].nsp: its content meta could not be read: Unable to decrypt NCA header. The file is not "
                  "an NCA file or the header key is incorrect" for version in ("v0", "v131072")]
        empty = "skipping an empty file: Mario Kart World DLC.nsp"
        said = [*(f"[21:04:08] {line}" for line in (empty, *unread)), "[RED] no game package with a readable content meta in /builds/links"]
        result, _, _ = self.nxnative(said)
        self.assertEqual((result.stage, result.cause, result.left_out), ("read game files", "wrong_keys", [empty, *unread]))
        # Said once the build began, the same words are the build's own.
        result, _, _ = self.nxnative(said, stages=["extract v0"])
        self.assertEqual((result.stage, result.cause, result.left_out), ("extract v0", "no_game", []))
        # Of a folder of hundreds of files, the last ones.
        result, _, _ = self.nxnative([f"[21:04:08] skipping an empty file: {i}.nsp" for i in range(200)] + said[-1:])
        self.assertEqual((len(result.left_out), result.left_out[-1]), (60, "skipping an empty file: 199.nsp"))

    def test_a_stage_is_said_by_its_name(self):
        result, told, last = self.nxnative([WORK, BASE, "[RED] xcodebuild failed (exit 65): see the app build's log"], stages=["extract v0", "app build"])
        self.assertEqual((result.stage, result.cause, told), ("app build", "app_build", ["extract v0", "app build"]))
        self.assertTrue(last.startswith("# exit 1 after 0 s at the step 'app build': xcodebuild failed"), last)
        # Built: no step to name.
        result, told, last = self.nxnative([WORK, BASE, "[21:09:12] built /builds/out/0100152000022000.ipa"], code=0, stages=["extract v0", "IPA pack"])
        self.assertEqual((result.ok, result.stage, told, last), (True, "IPA pack", ["extract v0", "IPA pack"], "# exit 0 after 0 s"))

    def test_its_options_refused_and_a_script_that_did_not_start(self):
        result, told, last = self.nxnative([], code=2, stderr="usage: build_ipa_from_nsp.py\nbuild_ipa_from_nsp.py: error: unrecognized arguments: --gpu g18p\n")
        self.assertEqual((result.stage, result.cause, told), ("options", "refused", ["options"]))
        self.assertIn("at the step 'options': ", last)
        told = []
        result = build.run([str(self.tmp / "nowhere" / "python3")], self.tmp, {}, self.tmp / "logs" / "gone.log", on_progress=lambda progress: told.append(progress.stage))
        self.assertEqual((result.started, result.stage, result.cause, told), (False, "start", "no_start", ["start"]))

    def test_words_like_a_milestones_after_another_name_none(self):
        # Said in the middle of a message, or by an error, a step's words
        # are not its start.
        result, _, _ = self.nxnative(["[21:04:08] the work folder (extract/) is on an exFAT drive", "[21:04:08] [RED] skipping a.nsp: base: none",
                                      "[RED] no base game NSP found in /games (title ID 0100152000022000)"])
        self.assertEqual(result.stage, "read game files")


class OwnSteps(Home):
    """A game the builder did not build before nxnative ran: the step is
    the builder's own, by its cause."""

    def ended(self, cause: str, stage: str = "", mac: bool = False) -> dict:
        paths = Paths.default()
        status = statuses.Status(paths)
        entry = SimpleNamespace(title_id=MKW, game=SimpleNamespace(display_name="Mario Kart World"), reasons=[], detail="", mac=mac, mac_only=mac)
        status.event("queued", MKW, entry)
        if mac:
            status.event("mac_start", MKW, None)
        if stage:
            status.event("progress", MKW, build.Progress(stage=stage))
        status.event("mac_cause" if mac else "cause", MKW, {"cause": cause, "seconds": 0.1})
        status.event("mac_failed" if mac else "failed", MKW, "error")
        return statuses.read(paths)["games"][0]

    def test_the_builders_own_steps(self):
        self.assertEqual(self.ended("no_room")["stage"], "room")
        self.assertEqual(self.ended("keys")["stage"], "keys")
        self.assertEqual(self.ended("zip")["stage"], "unpack")
        self.assertEqual(self.ended("disk")["stage"], "prepare")
        self.assertEqual(self.ended("builder")["stage"], "prepare")
        self.assertEqual(self.ended("no_room", mac=True)["stage"], "room")
        # Its stage, when it had one, stays.
        self.assertEqual(self.ended("zip", stage="unpack")["stage"], "unpack")
        self.assertEqual(self.ended("disk", stage="deliver")["stage"], "deliver")
        self.assertEqual(self.ended("nxnative", stage="read game files")["stage"], "read game files")

