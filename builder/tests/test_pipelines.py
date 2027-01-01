"""A game's pipeline archive, made for the GPUs of the player's iPhones
(pipelines.py, decisions 174 and 275)."""

import errno
import json
import os
import re
import sys
import unittest
import zipfile
from datetime import date
from pathlib import Path
from unittest import mock

from cartouche_builder import batch, build as builds, build_for, pipelines
from cartouche_builder import config as configs
from cartouche_builder import status as statuses
from cartouche_builder.paths import Paths

from support import MKW, ODYSSEY, Home, commit, make_dump, make_engine_remote

PYTHON = Path(sys.executable)
NAMES = {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"}
TOOLS = "Xcode 27.2 (27C55), iOS SDK 27.2"
# nxnative's table of the players' settings, where the Metal 4 path, which
# alone reads an archive, followed the game's profile on an iPhone until its
# f7e37e30 of 17 December 2026, and is on for every NVN game since.
SETTINGS = "dm/games/settings.tsv"
ROW = "DM_PSO_MTL4\ttoggle\t-\t{default}\tgfxapi:nvn\tPerformance\tMetal 4 pipelines\tKeeps a pipeline archive; uses more memory.\n"
BEFORE, SINCE = ROW.format(default="DM_GAME_PSO_MTL4|1"), ROW.format(default="1")
# Breath of the Wild's profile, as nxnative had it at 2f959ede (26 November
# 2026), the only one with pso_mtl4 on: no pso_gpu, so g18p.
METAL4 = "# a game on the Metal 4 path\ntitle_id\t{id}\nname\t{name}\npresent_snap\ton\npso_mtl4\ton\n"


def device(name="iPhone de Lou", gpu="applegpu_g19p", ios=27, model="iPhone19,1"):
    return build_for.Device(name, model, True, gpu, ios)


def pair(paths: Paths, *devices: dict) -> None:
    """bridge.json as the app writes it (BridgeDevices.swift)."""
    rows = [{"id": f"device-{n}", "key": "c2VjcmV0", "paired": "2026-11-26T10:00:00Z", **d} for n, d in enumerate(devices)]
    paths.bridge.parent.mkdir(parents=True, exist_ok=True)
    paths.bridge.write_text(json.dumps({"mac": "mac-id", "devices": rows}))


class Profiles(Home):
    """What an nxnative from before f7e37e30 makes an archive for by itself."""

    def profile(self, text: str | None) -> Path:
        root = self.tmp / "nxnative"
        folder = root / "dm" / "games" / MKW
        folder.mkdir(parents=True, exist_ok=True)
        if text is not None:
            (folder / "game.tsv").write_text(text)
        return root

    def test_a_profile_on_the_metal_4_path_gets_g18p_by_default(self):
        root = self.profile(METAL4.format(id=MKW, name="Mario Kart World"))
        self.assertEqual(pipelines.profile_default(root, MKW), ["g18p"])
        self.assertEqual(pipelines.profile_default(root, MKW.lower()), ["g18p"])

    def test_its_pso_gpu_names_others(self):
        root = self.profile(METAL4.format(id=MKW, name="Wonder") + "pso_gpu\tg18p applegpu_g17p\n")
        self.assertEqual(pipelines.profile_default(root, MKW), ["g18p", "g17p"])
        # As build_ipa.sh takes it: more than four, or a word that is no
        # GPU, and it is g18p.
        root = self.profile(METAL4.format(id=MKW, name="Wonder") + "pso_gpu\tg15p g16p g17p g18p g19p\n")
        self.assertEqual(pipelines.profile_default(root, MKW), ["g18p"])
        root = self.profile(METAL4.format(id=MKW, name="Wonder") + "pso_gpu\tnone\n")
        self.assertEqual(pipelines.profile_default(root, MKW), ["g18p"])

    def test_no_archive_without_the_metal_4_path_or_a_profile(self):
        """An app that would carry an archive it never reads gets none."""
        self.assertEqual(pipelines.profile_default(self.profile("title_id\tx\nname\tMario Kart World\n"), MKW), [])
        self.assertEqual(pipelines.profile_default(self.profile("pso_mtl4\toff\n"), MKW), [])
        self.assertEqual(pipelines.profile_default(self.profile("# pso_mtl4\ton\n"), MKW), [])
        self.assertEqual(pipelines.profile_default(self.profile(None), MKW), [])

    def test_which_nxnative_goes_by_the_profile(self):
        """One from before f7e37e30. Without that table, nothing says it is."""
        root = self.profile(None)
        self.assertFalse(pipelines.by_profile(root))
        (root / SETTINGS).write_text(SINCE)
        self.assertFalse(pipelines.by_profile(root))
        (root / SETTINGS).write_text(BEFORE)
        self.assertTrue(pipelines.by_profile(root))


class Adding(unittest.TestCase):
    """The player's iPhones, beside what such an nxnative makes an archive for
    by itself (decision 174)."""

    def test_the_paired_iphones_gpus_join_the_profiles(self):
        choice = pipelines.add(["g18p"], [device(), device("iPad", "applegpu_g17g", 27, "iPad17,1")], "27.2")
        self.assertEqual((choice.gpus, choice.added, choice.left_out), (["g18p", "g19p", "g17g"], ["g19p", "g17g"], []))
        self.assertEqual(choice.option, "g18p,g19p,g17g")

    def test_an_iphone_17_adds_nothing_and_nxnative_keeps_its_default(self):
        choice = pipelines.add(["g18p"], [device(gpu="applegpu_g18p"), device(gpu="g18p")], "27.2")
        self.assertEqual((choice.gpus, choice.added), (["g18p"], []))
        self.assertIsNone(choice.option)
        self.assertEqual(choice.words(), "")

    def test_a_game_without_an_archive_gets_none_for_them_either(self):
        choice = pipelines.add([], [device()], "27.2")
        self.assertEqual((choice.gpus, choice.option), ([], None))

    def test_an_iphone_on_another_ios_than_the_archives_is_left_out(self):
        choice = pipelines.add(["g18p"], [device(ios=26), device("iPad", "applegpu_g17g", None, "iPad17,1")], "27.2")
        self.assertEqual((choice.gpus, choice.left_out), (["g18p", "g17g"], [("g19p", "ios")]))

    def test_a_gpu_metal_tt_refused_and_four_at_most(self):
        devices = [device(gpu=f"applegpu_g{n}p") for n in (15, 16, 17, 19, 20)]
        choice = pipelines.add(["g18p"], devices, "27.2", refused={"g20p"})
        self.assertEqual(choice.gpus, ["g18p", "g15p", "g16p", "g17p"])
        self.assertEqual(choice.left_out, [("g19p", "most"), ("g20p", "refused")])


class Choosing(unittest.TestCase):
    """For an nxnative since f7e37e30, which makes an archive for the GPUs it
    is given, and none by itself (decision 275)."""

    def test_the_gpus_of_the_paired_iphones_and_no_other(self):
        choice = pipelines.choose("", [device()], "27.2")
        self.assertEqual((choice.gpus, choice.added, choice.option), (["g19p"], ["g19p"], "g19p"))
        choice = pipelines.choose("", [device(), device("iPad", "applegpu_g17g", 27, "iPad17,1"), device("another")], "27.2")
        self.assertEqual((choice.gpus, choice.option), (["g19p", "g17g"], "g19p,g17g"))
        self.assertEqual(choice.words(), "pipeline archive for g19p, g17g: g19p, g17g for the player's iPhones")

    def test_the_model_chosen_comes_first(self):
        choice = pipelines.choose(build_for.gpu_of("iPhone17,1"), [device()], "27.2")
        self.assertEqual((choice.gpus, choice.added), (["g17p", "g19p"], ["g17p", "g19p"]))
        self.assertEqual(pipelines.choose(build_for.gpu_of("iPhone17,1"), [], "27.2").option, "g17p")

    def test_the_most_common_when_the_mac_knows_no_iphone(self):
        for devices in ([], [device(gpu="", model="", ios=None)]):
            choice = pipelines.choose("", devices, "27.2")
            self.assertEqual((choice.gpus, choice.added, choice.option), (["g18p", "g19p"], [], "g18p,g19p"))
            self.assertEqual(choice.words(), "pipeline archive for g18p, g19p: the most common, as the Mac knows no iPhone of the player's")

    def test_an_iphone_that_told_its_model_alone(self):
        """An older Cartouche, which tells neither its GPU nor its iOS."""
        self.assertEqual(pipelines.choose("", [device(gpu="", ios=None)], "27.2").option, "g19p")

    def test_an_iphone_on_another_ios_than_the_archives_is_left_out(self):
        """It could not open it: an archive is made for the SDK's major
        version (DM_PSO_IOS_MIN). No other GPU takes its place, as no iPhone
        of the player's would read it."""
        choice = pipelines.choose("", [device(ios=26), device("iPad", "applegpu_g17g", None, "iPad17,1")], "27.2")
        self.assertEqual((choice.gpus, choice.left_out), (["g17g"], [("g19p", "ios")]))
        choice = pipelines.choose("", [device(ios=26)], "27.2")
        self.assertEqual((choice.gpus, choice.option), ([], None))
        self.assertEqual(choice.words(), "pipeline archive for no GPU; g19p left out, on another major version of iOS than the archive's")
        # Without the SDK's version (no Xcode), it is not left out for it.
        self.assertEqual(pipelines.choose("", [device(ios=26)], None).gpus, ["g19p"])

    def test_an_iphone_without_metal_4_reads_none(self):
        """The iPhone 11's A13 has no Metal 4, the iPhone 12's A14 has it."""
        older = build_for.gpu_of("iPhone12,1")
        choice = pipelines.choose(older, [device(gpu="applegpu_g12p", model="iPhone12,5"), device(gpu="applegpu_g13p", model="iPhone13,2")], "27.2")
        self.assertEqual((choice.gpus, choice.left_out), (["g13p"], [("g12p", "metal")]))
        self.assertIsNone(pipelines.choose(older, [], "27.2").option)

    def test_a_gpu_metal_tt_refused_and_four_at_most(self):
        devices = [device(gpu=f"applegpu_g{n}p") for n in (18, 15, 16, 17, 19, 20)]
        choice = pipelines.choose("", devices, "27.2", refused={"g20p"})
        self.assertEqual(choice.gpus, ["g18p", "g15p", "g16p", "g17p"])
        self.assertEqual(choice.left_out, [("g19p", "most"), ("g20p", "refused")])
        self.assertEqual(pipelines.choose("", [], "27.2", refused={"g19p"}).option, "g18p")


class Said(Home):
    """What nxnative leaves of an archive: its packer's log, and the IPA."""

    def log(self, *lines: str) -> Path:
        work = self.tmp / f"{MKW}_build"
        (work / "logs").mkdir(parents=True, exist_ok=True)
        (work / "logs" / "build_ipa.log").write_text("".join(f"{line}\n" for line in lines))
        return work

    def test_the_gpu_metal_tt_failed_for(self):
        """pso_offline.py writes it on its stderr, as it stops, and the packer
        puts the time before its own lines alone."""
        work = self.log("[12:00:01] pipeline archive for g19p,g20p (metal-tt; minutes when its inputs changed)",
                        "[12:00:02] pso_offline: applegpu_g19p: 653 MB in 252 s",
                        "[RED] pso_offline: metal-tt failed for applegpu_g20p (exit 1): applegpu-nt: error: unknown target",
                        "[RED] pso_offline: more than 50 pipelines of one group fail",
                        "[12:04:15] [RED] pipeline archive: pso_offline.py failed (its output is above); the app is built without one")
        self.assertEqual(pipelines.failed_for(work), ["g20p"])
        self.assertEqual(pipelines.failed_for(self.log("[12:00:02] [RED] pso_offline: metal-tt failed for applegpu_g20p (exit -9): killed")), ["g20p"])

    def test_what_is_no_gpus_failure(self):
        """A full disk, a pipeline left to the device, and the lists of the
        pipelines players met, which are made apart."""
        self.assertEqual(pipelines.failed_for(self.log(
            "[RED] pso_offline: metal-tt failed for applegpu_g19p (exit 1) (0.5 GB free on the volume of /Builds when it failed: likely out of disk space): applegpu-nt command failed",
            "[12:00:02] pso_offline: applegpu_g19p: metal-tt failed on 1000 pipelines, isolating ...",
            "[12:00:02] [RED] pso_offline: applegpu_g19p: metal-tt cannot compile the base of a + b (LLVM ERROR): left out of the archive, the device builds it",
            "[12:00:02] [RED] pso_offline: prewarm: applegpu_g19p: batch 1/3 failed (metal-tt failed for applegpu_g19p (exit 1): x)")), [])
        self.assertEqual(pipelines.failed_for(self.tmp / "no build folder"), [])

    def test_the_gpus_an_ipa_holds_an_archive_for(self):
        """One file, or several for a big one; not what is beside them."""
        app = "Payload/Game.app/pso/applegpu_"
        self.assertEqual(pipelines.held([
            f"{app}g19p.mtl4a", f"{app}g19p.keys", "Payload/Game.app/pso/prebuilt.tsv", f"{app}g18p-part-01-of-02.mtl4a", f"{app}g18p-part-02-of-02.mtl4a",
            f"{app}g17p-prewarm-00.mtl4a", "Payload/Game.app/romfs/pso/applegpu_g16p.mtl4a", "Payload/Game.app/Info.plist"]), ["g18p", "g19p"])
        self.assertEqual(pipelines.held(["Payload/Game.app/Info.plist"]), [])


class Kept(Home):
    """What metal-tt of the Mac's tools refused, and made (pipelines.json)."""

    def setUp(self):
        super().setUp()
        self.paths = Paths.default()

    def refused(self, title_id=MKW, tools=TOOLS):
        return pipelines.refused(self.paths, tools, title_id)

    def test_a_gpu_refused_for_a_game_is_left_out_of_that_one_alone(self):
        """A game whose own pipelines metal-tt cannot compile costs the others
        nothing."""
        self.assertEqual(self.refused(), set())
        pipelines.refuse(self.paths, TOOLS, MKW, ["applegpu_g20p", "not a gpu"])
        pipelines.refuse(self.paths, TOOLS, MKW, ["g21p"])
        self.assertEqual((self.refused(), self.refused(ODYSSEY)), ({"g20p", "g21p"}, set()))

    def test_until_apples_tools_change(self):
        pipelines.refuse(self.paths, TOOLS, MKW, ["g20p"])
        self.assertEqual(self.refused(), {"g20p"})
        self.assertEqual(self.refused(tools="Xcode 27.3 (27D10), iOS SDK 27.3"), set())
        for data in ("{", [], {"refused": ["g20p"]}, {"refused": {"g20p": [MKW]}, "made": "g20p"}, {"refused": {"g20p": {MKW: 3}}}):
            text = data if isinstance(data, str) else json.dumps({"toolchain": TOOLS, **data} if isinstance(data, dict) else data)
            (self.paths.root / "pipelines.json").write_text(text)
            self.assertEqual(self.refused(), set(), text)

    def test_for_a_month_at_most(self):
        """nxnative writes its shaders otherwise meanwhile, and may have
        worked around what metal-tt failed on."""
        day = date(2027, 1, 2)
        self.enterContext(mock.patch.object(pipelines, "_today", lambda: day))
        pipelines.refuse(self.paths, TOOLS, MKW, ["g20p"])
        day = date(2027, 2, 1)
        pipelines.refuse(self.paths, TOOLS, ODYSSEY, ["g20p"])
        self.assertEqual((self.refused(), self.refused(ODYSSEY)), ({"g20p"}, {"g20p"}))
        day = date(2027, 2, 2)
        self.assertEqual((self.refused(), self.refused(ODYSSEY)), (set(), {"g20p"}))

    def test_a_full_disk_keeps_nothing_and_stops_no_build(self):
        with mock.patch.object(pipelines, "write_json", side_effect=OSError(errno.ENOSPC, os.strerror(errno.ENOSPC))):
            pipelines.refuse(self.paths, TOOLS, MKW, ["g20p"])
            pipelines.made(self.paths, TOOLS, ["g19p"])
        self.assertEqual(self.refused(), set())

    def test_a_gpu_refused_for_several_games_is_one_metal_tt_does_not_know(self):
        """Left out of every game's, unless it was ever made an archive for."""
        for title_id in ("0100000000000001", "0100000000000002"):
            pipelines.refuse(self.paths, TOOLS, title_id, ["g19p", "g20p"])
            pipelines.refuse(self.paths, TOOLS, title_id, ["g20p"])
        self.assertEqual(self.refused(), set())
        pipelines.made(self.paths, TOOLS, ["g19p"])
        pipelines.refuse(self.paths, TOOLS, "0100000000000003", ["g19p", "g20p"])
        self.assertEqual(self.refused(), {"g20p"})
        self.assertEqual(self.refused("0100000000000003"), {"g19p", "g20p"})


class Asked(Home):
    """What the builder tells nxnative."""

    def test_the_paired_iphones_tell_their_gpu_and_ios(self):
        paths = Paths.default()
        pair(paths, {"name": "iPhone de Lou", "model": "iPhone19,1", "readsBC": True, "gpu": "applegpu_g19p", "iOS": 27},
             {"name": "iPhone", "model": "iPhone18,1"},
             {"name": "odd", "gpu": "g19p --platform mac", "iOS": True}, {"name": "odd too", "gpu": 19, "iOS": 0})
        found = build_for.paired(paths)
        self.assertEqual([(d.gpu, d.ios) for d in found], [("applegpu_g19p", 27), ("", None), ("", None), ("", None)])
        self.assertEqual([d.architecture for d in found], ["applegpu_g19p", "g18p", "", ""])

    def test_the_gpus_the_environment_names(self):
        for said, gpus in (("g18p,g19p", ["g18p", "g19p"]), (" applegpu_g15p , --out", ["applegpu_g15p"]), ("none", []), ("", None), ("all", None)):
            self.assertEqual(pipelines.told({pipelines.TOLD: said}), gpus, said)
        self.assertIsNone(pipelines.told({}))

    def test_the_command_names_them_for_the_ipa_only(self):
        ipa = builds.command(PYTHON, Path("b.py"), Path("src"), Path("w"), Path("o.ipa"), None, gpus="g18p,g19p")
        self.assertEqual(ipa[ipa.index("--gpu") + 1], "g18p,g19p")
        self.assertNotIn("--gpu", builds.command(PYTHON, Path("b.py"), Path("src"), Path("w"), Path("o.ipa"), None))
        # For a Mac app, --gpu is the Mac's own archive: left to nxnative.
        self.assertNotIn("--gpu", builds.command(PYTHON, Path("b.py"), Path("src"), Path("w"), Path("o.app"), None, platform="mac-app", gpus="g18p,g19p"))


class BatchHome(Home):
    """Games built with nxnative's fake (support.py)."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        self.sources = self.tmp / "sources"
        make_dump(self.sources / "Mario Kart World", MKW)
        make_dump(self.sources / "Super Mario Odyssey", ODYSSEY)
        self.games = self.tmp / "games"
        self.games.mkdir()
        self.paths = Paths.default()
        self.settings()
        self.events = []
        self.enterContext(mock.patch.object(batch.toolchain, "ios_sdk", return_value="27.2"))

    def settings(self, **values):
        configs.save(self.paths, configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), min_free_gb=0, mac=False, **values))

    def run_due(self, **kwargs):
        follow = lambda kind, title_id, value: self.events.append((kind, title_id, value))
        return batch.run_due(batch.context(), python=PYTHON, check_tools=False, on_event=follow, **kwargs)

    def work(self, title_id=MKW):
        return batch.context().workspace.build_folder(title_id)

    def runs(self, title_id=MKW):
        return (self.work(title_id) / "runs.txt").read_text().count("run")

    def asked(self, title_id=MKW):
        """--gpu, as the last build of the game had it."""
        args = json.loads((self.work(title_id) / "args.json").read_text())
        return args[args.index("--gpu") + 1] if "--gpu" in args else None

    def log(self, title_id=MKW):
        """The game's log of its last build."""
        return sorted((self.paths.logs / title_id).glob("*.log"))[-1].read_text()

    def build(self, title_id=MKW):
        return batch.context().store.get(title_id).build

    def told(self, title_id=MKW):
        """What the app reads of the batch: the GPUs, and how many are the
        player's iPhones'."""
        game = next(g for g in statuses.read(self.paths)["games"] if g["title_id"] == title_id)
        return game["gpus"], game["gpus_added"]

    def archives(self, title_id=MKW):
        with zipfile.ZipFile(self.games / f"{NAMES[title_id]} [{title_id}].ipa") as ipa:
            return sorted(n.rsplit("/", 1)[-1] for n in ipa.namelist() if "/pso/" in n)


class Batches(BatchHome):
    """With an nxnative since f7e37e30, which makes no archive by itself and
    whose profiles say nothing of one."""

    def setUp(self):
        super().setUp()
        commit(self.remote, "ios/pso: enable Metal 4 by default and require explicit GPU args", {SETTINGS: SINCE})

    def test_every_game_gets_an_archive_for_the_paired_iphones_gpu(self):
        """None did since 17 December 2026: 0 of 1,591 builds."""
        pair(self.paths, {"name": "iPhone de Lou", "model": "iPhone19,1", "readsBC": True, "gpu": "applegpu_g19p", "iOS": 27})
        plan, summary = self.run_due()
        self.assertEqual((len(plan.to_build), summary.failed), (2, []))
        for title_id in (MKW, ODYSSEY):
            self.assertEqual((self.asked(title_id), self.archives(title_id), self.build(title_id).gpus, self.told(title_id), self.runs(title_id)),
                             ("g19p", ["applegpu_g19p.mtl4a"], ["g19p"], (["g19p"], 1), 1))
            log = self.log(title_id)
            self.assertIn("# pipeline archive for g19p: g19p for the player's iPhones", log)
            self.assertNotIn("Lou", log)

    def test_without_an_iphone_the_archive_is_for_the_most_common_gpus(self):
        self.run_due(only={MKW})
        self.assertEqual((self.asked(), self.archives()), ("g18p,g19p", ["applegpu_g18p.mtl4a", "applegpu_g19p.mtl4a"]))
        self.assertEqual((self.build().gpus, self.told()), (["g18p", "g19p"], (["g18p", "g19p"], 0)))

    def test_the_model_the_games_are_built_for(self):
        self.settings(build_for="iPhone17,1")
        self.run_due(only={MKW})
        self.assertEqual((self.asked(), self.build().gpus, self.told()), ("g17p", ["g17p"], (["g17p"], 1)))

    def test_the_environment_names_others_or_none(self):
        """Cartouche Cloud builds with this engine, for a player whose iPhone
        its Mac does not know: it says which GPUs, or that its disk has no
        room for an archive."""
        pair(self.paths, {"name": "iPhone", "model": "iPhone18,1", "readsBC": True, "gpu": "applegpu_g18p", "iOS": 27})
        with mock.patch.dict(os.environ, {pipelines.TOLD: "g14p,g15p"}):
            self.run_due(only={MKW})
        self.assertEqual((self.asked(), self.build().gpus, self.told()), ("g14p,g15p", ["g14p", "g15p"], (["g14p", "g15p"], 0)))
        self.assertIn("# pipeline archive for g14p, g15p: as CARTOUCHE_BUILDER_GPUS says", self.log())
        with mock.patch.dict(os.environ, {pipelines.TOLD: "none"}):
            self.run_due(only={MKW}, force={MKW})
        self.assertEqual((self.asked(), self.build().gpus, self.told()), ("none", [], ([], 0)))
        self.assertIn("# no pipeline archive: as CARTOUCHE_BUILDER_GPUS says", self.log())

    def test_no_archive_when_no_iphone_of_the_players_would_open_it(self):
        pair(self.paths, {"name": "iPhone", "model": "iPhone18,1", "readsBC": True, "gpu": "applegpu_g18p", "iOS": 26})
        self.run_due(only={MKW})
        self.assertEqual((self.asked(), self.build().gpus, self.told()), (None, [], ([], 0)))
        self.assertIn("g18p left out, on another major version of iOS than the archive's", self.log())

    def test_a_game_that_does_not_draw_with_nvn_has_none(self):
        """It has no pairs of NVN shaders: asked all the same, nxnative makes
        none, and the build does not say that it did."""
        os.environ["FAKE_GL"] = json.dumps({MKW: {"holds": ["void main() {}"], "makes": []}})
        self.run_due(only={MKW})
        self.assertEqual((self.asked(), self.build().gpus, self.told(), self.runs()), ("g18p,g19p", [], ([], 0), 1))

    def test_a_checkout_that_takes_no_gpu(self):
        script = self.remote / "scripts/build_ipa_from_nsp.py"
        commit(self.remote, "no --gpu", {"scripts/build_ipa_from_nsp.py": re.sub(r'ap\.add_argument\("--gpu"\)', "ap.set_defaults(gpu=None)", script.read_text())})
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.asked(), self.build().gpus), ([], None, []))

    def test_a_gpu_metal_tt_fails_for_is_left_out_and_the_game_built_again(self):
        """nxnative packs the app with no archive at all then, the other
        iPhone's neither: built again at once for that one, as are the next
        builds of the game, until Apple's tools change."""
        pair(self.paths, {"name": "iPhone", "model": "iPhone20,1", "readsBC": True, "gpu": "applegpu_g20p", "iOS": 27},
             {"name": "iPhone", "model": "iPhone19,1", "readsBC": True, "gpu": "applegpu_g19p", "iOS": 27})
        os.environ["FAKE_METAL_TT"] = f"{MKW}:g20p"
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.runs(), self.asked()), ([], 2, "g19p"))
        self.assertEqual((self.build().gpus, self.told(), self.archives()), (["g19p"], (["g19p"], 1), ["applegpu_g19p.mtl4a"]))
        self.assertIn("g20p left out, metal-tt of this Xcode failed for it", self.log())
        # For the tools it was built with: none on a Linux runner, this
        # Mac's Xcode on a Mac.
        tools = self.build().toolchain
        self.assertEqual((pipelines.refused(self.paths, tools, MKW), pipelines.refused(self.paths, tools, ODYSSEY)), ({"g20p"}, set()))
        self.assertEqual(pipelines.refused(self.paths, tools + " and another", MKW), set())
        self.run_due(only={MKW}, force={MKW})
        self.assertEqual((self.runs(), self.asked()), (3, "g19p"))

    def test_each_gpu_it_fails_for_in_turn(self):
        """It names one each time it runs, the first it fails for."""
        pair(self.paths, *({"name": "iPhone", "gpu": f"applegpu_g{n}p", "iOS": 27} for n in (20, 21, 19)))
        os.environ["FAKE_METAL_TT"] = f"{MKW}:g20p,g21p"
        self.run_due(only={MKW})
        self.assertEqual((self.runs(), self.asked(), self.build().gpus), (3, "g19p", ["g19p"]))

    def test_the_only_gpu_it_fails_for_builds_nothing_again(self):
        """The app is what it would be without it."""
        pair(self.paths, {"name": "iPhone", "model": "iPhone20,1", "readsBC": True, "gpu": "applegpu_g20p", "iOS": 27})
        os.environ["FAKE_METAL_TT"] = f"{MKW}:g20p"
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.runs(), self.build().gpus, self.told()), ([], 1, [], ([], 0)))
        self.run_due(only={MKW}, force={MKW})
        self.assertEqual((self.runs(), self.asked()), (2, None))

    def test_a_game_built_again_in_vain_is_delivered(self):
        """Its app was there, without its archive."""
        pair(self.paths, *({"name": "iPhone", "gpu": f"applegpu_g{n}p", "iOS": 27} for n in (20, 19)))
        os.environ["FAKE_METAL_TT"] = f"{MKW}:g20p"
        run, ran = builds.run, []

        def once(args, *rest, **kwargs):
            ran.append(args)
            return run(args, *rest, **kwargs) if len(ran) == 1 else builds.Result(code=1, ok=False, error="it failed", cause="nxnative")

        with mock.patch.object(builds, "run", once):
            plan, summary = self.run_due(only={MKW})
        self.assertEqual((len(ran), summary.failed, self.build().gpus, self.archives()), (2, [], [], []))

    def test_a_disk_without_room_for_the_archive_builds_the_game_without_it(self):
        """The archive spares a wait; the game comes first."""
        os.environ["FAKE_NO_SPACE_FOR_ARCHIVE"] = MKW
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.asked(), self.build().gpus, self.told()), ([], "none", [], ([], 0)))
        self.assertFalse((self.work() / pipelines.WORK).exists())
        self.assertIn("# the disk is full: built once more, without the game's pipeline archive", self.log())
        # Its next build asks for it again.
        del os.environ["FAKE_NO_SPACE_FOR_ARCHIVE"]
        self.run_due(only={MKW}, force={MKW})
        self.assertEqual((self.asked(), self.build().gpus), ("g18p,g19p", ["g18p", "g19p"]))


class ByTheProfile(BatchHome):
    """With an nxnative from before f7e37e30, where a Mac may be still, or go
    back to (fallback.py): Mario Kart World's profile on the Metal 4 path,
    Odyssey's not."""

    def setUp(self):
        super().setUp()
        commit(self.remote, "Mario Kart World: the Metal 4 path", {SETTINGS: BEFORE, f"dm/games/{MKW}/game.tsv": METAL4.format(id=MKW, name="Mario Kart World")})

    def test_the_archive_is_made_for_a_paired_iphones_gpu_too(self):
        pair(self.paths, {"name": "iPhone de Lou", "model": "iPhone19,1", "readsBC": True, "gpu": "applegpu_g19p", "iOS": 27})
        plan, summary = self.run_due()
        self.assertEqual((len(plan.to_build), summary.failed), (2, []))
        self.assertEqual((self.asked(), self.archives()), ("g18p,g19p", ["applegpu_g18p.mtl4a", "applegpu_g19p.mtl4a"]))
        self.assertEqual((self.build().gpus, self.told()), (["g18p", "g19p"], (["g18p", "g19p"], 1)))
        # Odyssey's profile asks for no archive: none for the iPhone either.
        self.assertEqual((self.asked(ODYSSEY), self.build(ODYSSEY).gpus, self.told(ODYSSEY)), (None, [], ([], 0)))
        log = self.log()
        self.assertIn("# pipeline archive for g18p, g19p: g19p for the player's iPhones", log)
        self.assertNotIn("Lou", log)

    def test_without_an_iphone_that_adds_one_nxnative_keeps_its_default(self):
        pair(self.paths, {"name": "iPhone 17 Pro", "model": "iPhone18,1", "readsBC": True, "gpu": "applegpu_g18p", "iOS": 27},
             {"name": "iPhone 18 Pro", "model": "iPhone19,1", "readsBC": True, "gpu": "applegpu_g19p", "iOS": 28})
        self.run_due()
        self.assertEqual((self.asked(), self.build().gpus), (None, ["g18p"]))
        self.assertIn("g19p left out, on another major version of iOS than the archive's", self.log())

    def test_a_gpu_metal_tt_does_not_know_is_left_out_and_the_game_built_again(self):
        """nxnative packs the app with no archive at all then, g18p's too."""
        pair(self.paths, {"name": "iPhone", "model": "iPhone20,1", "readsBC": True, "gpu": "applegpu_g20p", "iOS": 27})
        os.environ["FAKE_METAL_TT"] = f"{MKW}:g20p"
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.runs(), self.asked(), self.build().gpus), ([], 2, None, ["g18p"]), "built again with nxnative's own default")
        self.assertEqual(pipelines.refused(self.paths, self.build().toolchain, MKW), {"g20p"})

    def test_the_gpus_the_environment_names(self):
        """In place of the profile's, for a game whose profile asks for an
        archive, and never for another: its app would not read it."""
        with mock.patch.dict(os.environ, {pipelines.TOLD: "g19p"}):
            self.run_due()
        self.assertEqual((self.asked(), self.build().gpus, self.asked(ODYSSEY), self.build(ODYSSEY).gpus), ("g19p", ["g19p"], None, []))

    def test_a_disk_without_room_for_nxnatives_own_archive(self):
        """Told to make none, as it would make that one again."""
        os.environ["FAKE_NO_SPACE_FOR_ARCHIVE"] = MKW
        plan, summary = self.run_due(only={MKW})
        self.assertEqual((summary.failed, self.asked(), self.build().gpus), ([], "none", []))


if __name__ == "__main__":
    unittest.main()
