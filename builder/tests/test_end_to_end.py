"""Cartouche Builder from end to end, as a player uses it: the engine's
commands and batches run as the Mac app runs them, each in a process of its
own, with nxnative the simulated one (simulated_nxnative.py) and the
player's games files of a few bytes in every layout nxnative reads, damaged
ones too (world.py). No game is involved.

What a player goes through: the setup assistant's folders and the look at
their games; a batch that builds every game from the player's own files and
puts its IPA in the games folder; the next batches, which build again only
what nxnative or the player's files changed; a game asked for while a batch
runs, taken out of it, a Stop, a batch killed with the Mac, the nightly run
and Terminal beside the app; a commit of nxnative that does not build,
where the batch goes back to the last commit that built on this Mac, and
one that crashes a game as it starts, which is built from the last that runs
it; and what goes wrong, in the player's words: a full disk, damaged files, a NUP
cut short, nxnative crashing, killed, refusing the builder's options or
ending without an IPA, missing keys, too little room.

On a Mac, a disk image of a few megabytes makes a disk that really fills
up; on the CI's Macs, the simulators' daemon may eject it under the test
(OnADisk). The Mac app's own end-to-end tests, its Engine and its bridge to
Cartouche on the same world, are mac/Tests/BuilderKitTests/EndToEndTests.swift.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import signal
import subprocess
import sys
import time
import unittest
import uuid
from pathlib import Path
from unittest import mock

from cartouche_builder import i18n
from cartouche_builder.build_for import ENGINE_URL
from cartouche_builder.i18n import t

from world import (
    CHAIN,
    COMET,
    DRIFT,
    HARBOR,
    LANTERN,
    NAMES,
    ORCHARD,
    STRAY,
    TWIN_A,
    TWIN_B,
    EngineFailure,
    World,
    alive,
    cartridge,
    dump,
    dlc_id,
    nup,
    packages,
    zipped_dump,
)


def snapshot(folder: Path) -> dict[str, tuple[int, int, str]]:
    """Every file under FOLDER: its size, modification time and SHA-256."""
    found = {}
    for path in sorted(folder.rglob("*")):
        if path.is_file():
            info = path.stat()
            found[path.relative_to(folder).as_posix()] = (info.st_size, info.st_mtime_ns, hashlib.sha256(path.read_bytes()).hexdigest())
    return found


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class EndToEnd(unittest.TestCase):
    """A world of the test's own, its app set up as the setup assistant leaves it."""

    language = "en"
    settings: dict = {}

    def setUp(self) -> None:
        self.new_world()
        i18n.set_language(self.language)
        self.addCleanup(i18n.set_language, "en")

    def new_world(self) -> None:
        self.world = World(language=self.language)
        self.addCleanup(self.world.close)
        self.app = self.world.app

    def set_up(self, **settings) -> dict:
        return self.world.set_up(**{**self.settings, **settings})

    def lantern(self, **options) -> list[Path]:
        """Paper Lantern's packages in a folder of their own: its base game, its update and a DLC."""
        return packages(self.world.sources / f"{NAMES[LANTERN]} [{LANTERN}]", LANTERN, NAMES[LANTERN], **{"update": 65536, "dlc": 1, **options})

    def drift(self, **options) -> Path:
        return dump(self.world.sources / NAMES[DRIFT], DRIFT, **options)

    def comet(self, **options) -> Path:
        return nup(self.world.sources / "Switch 2" / "Comet Rally.nup", COMET, **{"update": 131072, "dlc": 1, **options})

    def checkout(self) -> str:
        """The commit the builder's nxnative is at."""
        return subprocess.run(["git", "-C", str(self.world.home / "nxnative"), "rev-parse", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()

    def built(self, status: dict, *title_ids: str) -> None:
        """The batch ended well, and built TITLE_IDS."""
        self.assertEqual(status["state"], "done", self.app.log()[-3000:])
        states = {g["title_id"]: (g["state"], g["error"]) for g in status["games"]}
        for title_id in title_ids:
            self.assertEqual(states.get(title_id), ("built", ""), self.app.log()[-3000:])


# ---- The games, found -----------------------------------------------------------------


class Discovery(EndToEnd):
    def test_the_setup_assistant_finds_every_layout_nxnative_reads(self):
        world = self.world
        self.lantern()
        self.drift(update=65536, dlc=1)
        zipped_dump(world.sources / "Quiet Orchard.zip", ORCHARD, root="Quiet Orchard")
        # Loose in the sources folder, named without their title ID: the
        # keys read the update's NCAs, a ticket says the base game's.
        packages(world.sources, HARBOR, NAMES[HARBOR], update=65536, tagged=False, ticket=False)
        packages(world.sources, HARBOR, NAMES[HARBOR], tagged=False)
        self.comet()
        cartridge(world.sources / "Cartridges" / "Twin Peaks.xci", [TWIN_A, TWIN_B])
        packages(world.sources / f"Stray [{STRAY}]", STRAY, "Stray")
        (world.sources / "Screenshots").mkdir()
        (world.sources / "Screenshots" / "notes.txt").write_text("not a game")

        config = self.set_up()["config"]
        self.assertEqual((config["sources"], config["games"], config["keys"]), (str(world.sources), str(world.games), str(world.keys)))
        # The setup step: nxnative cloned, its Python ready.
        doctor = self.app.api("setup")
        self.assertTrue(doctor["engine"])
        checks = {c["key"]: c for c in doctor["checks"]}
        self.assertTrue(checks["venv"]["ok"], checks["venv"])
        if sys.platform == "darwin":
            self.assertTrue(doctor["ready"], [c for c in doctor["checks"] if not c["ok"]])

        library = self.app.library(update=True)
        self.assertEqual(library["problems"], [])
        self.assertEqual(library["engine"]["head"], world.nxnative.head)
        self.assertEqual(library["engine"]["short"], world.nxnative.head[:12])
        self.assertTrue(all(library["folders"][name]["present"] for name in ("sources", "games", "keys")))
        games = {g["title_id"]: g for g in library["games"]}
        self.assertEqual(set(games), {LANTERN, DRIFT, ORCHARD, HARBOR, COMET, STRAY})
        expected = {LANTERN: "packages", DRIFT: "dump", ORCHARD: "zip", HARBOR: "packages", COMET: "nup", STRAY: "packages"}
        for title_id, kind in expected.items():
            game = games[title_id]
            self.assertEqual(game["kind"], kind, title_id)
        for title_id in (LANTERN, DRIFT, ORCHARD, HARBOR, COMET):
            game = games[title_id]
            self.assertEqual((game["name"], game["state"], game["due"], game["reasons"]), (NAMES[title_id], "due", True, ["new"]), title_id)
            self.assertTrue(game["profile"] and game["followed"])
            self.assertEqual(game["ipa"]["name"], f"{NAMES[title_id]} [{title_id}].ipa")
            self.assertFalse(game["ipa"]["present"])
        # Where the player finds each in the Finder.
        self.assertEqual(games[LANTERN]["source"], str(world.sources / f"{NAMES[LANTERN]} [{LANTERN}]"))
        self.assertEqual(games[DRIFT]["source"], str(world.sources / NAMES[DRIFT]))
        self.assertEqual(games[ORCHARD]["source"], str(world.sources / "Quiet Orchard.zip"))
        self.assertEqual(games[COMET]["source"], str(world.sources / "Switch 2" / "Comet Rally.nup"))
        self.assertEqual(games[HARBOR]["source"], str(world.sources / f"{NAMES[HARBOR]}.nsp"))
        # A game nxnative has no profile for is shown, never built.
        self.assertEqual((games[STRAY]["state"], games[STRAY]["due"], games[STRAY]["profile"]), ("no_profile", False, False))
        # What kept files out, in plain words.
        issues = "\n".join(library["issues"])
        self.assertIn("Twin Peaks.xci", issues)
        self.assertIn(t("identify.several_games", ids=f"{TWIN_A}, {TWIN_B}"), issues)
        self.assertIn(t("library.nothing", name="Screenshots"), issues)
        # What the app shows at once, at its next start.
        cached = json.loads((world.home / "library.json").read_text())
        self.assertEqual({g["title_id"] for g in cached["games"]}, set(games))

    def test_without_the_keys_a_package_named_without_its_game_is_said(self):
        packages(self.world.sources, HARBOR, NAMES[HARBOR], tagged=False, ticket=False)
        self.drift()
        self.set_up(keys="")
        library = self.app.library(update=True)
        self.assertEqual([g["title_id"] for g in library["games"]], [DRIFT])
        self.assertIn(t("library.needs_keys", name=f"{NAMES[HARBOR]}.nsp"), library["issues"])


# ---- Building ---------------------------------------------------------------------------


class Building(EndToEnd):
    def test_a_batch_builds_every_game_from_the_players_own_files(self):
        world = self.world
        lantern = self.lantern()
        self.drift(update=65536)
        zipped_dump(world.sources / "Quiet Orchard.zip", ORCHARD, root="Quiet Orchard")
        harbor = packages(world.sources, HARBOR, NAMES[HARBOR], update=65536, tagged=False)
        self.comet()
        self.set_up()
        before = snapshot(world.sources)

        status = self.app.finish(self.app.build())
        self.built(status, LANTERN, DRIFT, ORCHARD, HARBOR, COMET)
        head = world.nxnative.head
        self.assertEqual((status["head"], status["latest"], status["fallback"]), (head, head, None))
        self.assertEqual(self.app.batches[-1].returncode, 0)

        for title_id in (LANTERN, DRIFT, ORCHARD, HARBOR, COMET):
            progress = self.app.progress(title_id, status)
            self.assertEqual((progress["commit"], progress["fallback"], progress["cause"]), (head[:12], False, ""), title_id)
            self.assertEqual(progress["ipa"], f"{NAMES[title_id]} [{title_id}].ipa")
            inside = world.inside(title_id)
            info = inside["info"]
            self.assertEqual((info["DMTitleID"], info["DMCommit"], info["DMChain"]), (title_id, head[:12], CHAIN), title_id)
            self.assertEqual(info["CFBundleIdentifier"], f"org.nxnative.{title_id.lower()}")
            self.assertEqual(info["CFBundleDisplayName"], NAMES[title_id])
            args = inside["args"]
            self.assertEqual(args[args.index("--platform") + 1], "ios")
            self.assertEqual(args[args.index("--progress") + 1], "json")
            # Kept for its Mac app, built next of the same files: removed
            # after it, as the settings ask (below).
            self.assertIn("--keep-extracted", args)
            # The keys go to nxnative for packages, and only for them.
            self.assertEqual("-k" in args, title_id in (LANTERN, HARBOR), title_id)
            # Its app for this Mac, of the same files and the same commit, in
            # the games folder beside its IPA, under the game's name; nothing
            # of it left in the workspace.
            self.assertEqual((progress["mac"], progress["mac_app"], progress["mac_error"]), ("built", f"{NAMES[title_id]}.app", ""), title_id)
            mac = world.mac_inside(title_id)
            self.assertEqual(mac["app"], world.games / f"{NAMES[title_id]}.app")
            self.assertEqual((mac["info"]["DMTitleID"], mac["info"]["DMCommit"], mac["info"]["DMChain"]), (title_id, head[:12], CHAIN), title_id)
            self.assertEqual(mac["args"][mac["args"].index("--platform") + 1], "mac-app")
            self.assertEqual(mac["inputs"]["files"], inside["inputs"]["files"], title_id)
            self.assertFalse(list((world.workspace / ".cartouche-builder" / "out").glob(f"{title_id}.app*")), title_id)

        # The games folder on this Mac's disk holds the apps: nothing installed.
        self.assertFalse(world.mac_apps.exists())

        # What reached nxnative is the player's files, byte for byte.
        def given(title_id):
            return {f["name"]: f["sha256"] for f in world.inside(title_id)["inputs"]["files"]}

        self.assertEqual(given(LANTERN), {p.name: sha256(p) for p in lantern})
        self.assertEqual(given(HARBOR), {p.name: sha256(p) for p in harbor})
        self.assertEqual(given(COMET), {"Comet Rally.nup": sha256(world.sources / "Switch 2" / "Comet Rally.nup")})
        self.assertEqual(world.inside(COMET)["inputs"]["dlc"], [dlc_id(COMET)])
        self.assertEqual(world.inside(COMET)["info"]["CFBundleShortVersionString"], "1.2.0")
        drift = {p.relative_to(world.sources / NAMES[DRIFT]).as_posix(): sha256(p) for p in (world.sources / NAMES[DRIFT]).rglob("*") if p.is_file()}
        self.assertEqual({Path(f["path"]).relative_to(world.sources / NAMES[DRIFT]).as_posix(): f["sha256"] for f in world.inside(DRIFT)["inputs"]["files"]}, drift)
        # The zipped dump, unpacked for its build only: its files as zipped.
        orchard = {f["name"]: f["sha256"] for f in world.inside(ORCHARD)["inputs"]["files"]}
        self.assertEqual(orchard["kart.zs"], hashlib.sha256(b"\x28\xb5\x2f\xfd" + b"\x00" * 60).hexdigest())
        self.assertFalse((world.workspace / f"{ORCHARD}_dump").exists())
        # Loose packages, built from a folder of links to them.
        links = world.workspace / ".cartouche-builder" / "sources" / HARBOR
        self.assertEqual(sorted(p.resolve() for p in links.iterdir()), sorted(p.resolve() for p in harbor))

        # The sources are only read, never written.
        self.assertEqual(snapshot(world.sources), before)
        # Each game's build folder keeps its shader cache, not the extracted game.
        for title_id in (LANTERN, DRIFT, COMET):
            folder = world.build_folder(title_id)
            self.assertTrue((folder / "shaders" / f"b-{CHAIN}" / "cache.bin").is_file(), title_id)
            self.assertFalse((folder / "extract").exists(), title_id)
        # Its log, the batch's report, the games' icons for the app.
        for title_id in (LANTERN, DRIFT, ORCHARD, HARBOR, COMET):
            logs = sorted((world.home / "logs" / title_id).glob("*.log"))
            self.assertEqual(len(logs), 1, title_id)
            self.assertIn("# exit 0", logs[0].read_text())
        self.assertTrue(status["report"] and Path(status["report"]).is_file())
        self.assertTrue((world.home / "icons" / f"{LANTERN}.jpg").is_file())
        self.assertFalse(list((world.home / "icons").glob(f"{DRIFT}.*")))  # a dump has no icon of its own

        library = self.app.library()
        for title_id in (LANTERN, DRIFT, ORCHARD, HARBOR, COMET):
            game = self.app.game(title_id, library=library)
            self.assertEqual((game["state"], game["due"], game["build"]["commit"]), ("up_to_date", False, head[:12]), title_id)
            self.assertTrue(game["ipa"]["present"])
            self.assertEqual(game["platforms"], {"ios": True, "mac": True})
            mac = game["mac"]
            self.assertEqual((mac["due"], mac["reason"], mac["build"]["commit"]), (False, "up_to_date", head[:12]), title_id)
            self.assertEqual((mac["app"]["name"], mac["app"]["present"]), (f"{NAMES[title_id]}.app", True), title_id)
        self.assertEqual(self.app.game(LANTERN, library=library)["icon"], str(world.home / "icons" / f"{LANTERN}.jpg"))
        # The engine wrote nothing inside the app: compiled files would break its signature.
        self.assertEqual(list(world.package.rglob("__pycache__")), [])

    def test_the_next_batches_build_again_only_what_changed(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        self.built(self.app.finish(self.app.build()), LANTERN, DRIFT)
        drift_ipa = world.ipa(DRIFT).stat()

        # nxnative changes Paper Lantern's profile, and shared code: only
        # the game it names is due, the other waits a week (engine_policy).
        changed = world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        world.nxnative.change_shared()
        library = self.app.library(update=True)
        self.assertEqual(library["engine"]["head"], world.nxnative.head)
        lantern = self.app.game(LANTERN, library=library)
        self.assertEqual((lantern["state"], lantern["reasons"]), ("due", ["profile"]))
        self.assertIn(changed, [c["sha"] for c in lantern["changes"]])
        self.assertEqual(self.app.game(DRIFT, library=library)["state"], "up_to_date")
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN)
        self.assertEqual([g["title_id"] for g in status["games"]], [LANTERN])
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])
        self.assertEqual(world.ipa(DRIFT).stat().st_mtime_ns, drift_ipa.st_mtime_ns)

        # The player adds an update to the dump: its files changed.
        dump(world.sources / NAMES[DRIFT], DRIFT, update=131072)
        game = self.app.game(DRIFT)
        self.assertEqual((game["state"], game["reasons"]), ("due", ["source"]))
        self.built(self.app.finish(self.app.build()), DRIFT)
        inside = world.inside(DRIFT)
        self.assertEqual(inside["info"]["CFBundleShortVersionString"], "1.2.0")
        self.assertIn(str(world.sources / NAMES[DRIFT] / "updates" / "131072" / "romfs" / "Model" / "kart.zs"), [f["path"] for f in inside["inputs"]["files"]])

        # nothing due: a batch builds nothing, and says so.
        status = self.app.finish(self.app.build())
        self.assertEqual((status["state"], status["games"]), ("done", []))
        self.assertIn(t("cli.nothing_due"), self.app.log())

    def test_a_new_shader_chain_translates_the_shaders_again(self):
        world = self.world
        self.lantern()
        self.set_up(engine_policy="always")
        self.built(self.app.finish(self.app.build()), LANTERN)
        world.nxnative.move_chain("0f1e2d3c4b5a")
        self.assertEqual(self.app.game(LANTERN, update=True)["reasons"], ["shared"])
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertEqual(world.inside(LANTERN)["info"]["DMChain"], "0f1e2d3c4b5a")
        shaders = world.build_folder(LANTERN) / "shaders"
        self.assertEqual([p.name for p in shaders.iterdir()], ["b-0f1e2d3c4b5a"])
        log = sorted((world.home / "logs" / LANTERN).glob("*.log"))[-1].read_text()
        self.assertIn('"ev": "shaders_stale"', log)

    def test_the_extracted_files_kept_and_the_games_language(self):
        world = self.world
        self.lantern()
        self.set_up(keep_extracted=True, game_language="fr")
        self.built(self.app.finish(self.app.build()), LANTERN)
        inside = world.inside(LANTERN)
        self.assertIn("--keep-extracted", inside["args"])
        self.assertEqual(inside["args"][inside["args"].index("-l") + 1], "fr")
        self.assertEqual(inside["info"]["DMLanguage"], "fr")
        self.assertTrue((world.build_folder(LANTERN) / "extract" / "v0" / "RomFS.img").is_file())

    def test_two_games_at_once(self):
        world = self.world
        self.lantern()
        self.drift()
        zipped_dump(world.sources / "Quiet Orchard.zip", ORCHARD, root="Quiet Orchard")
        self.set_up(jobs=2)
        world.scenario(slow={LANTERN: 3, DRIFT: 3})
        process = self.app.build()
        self.app.wait("two games building at once", lambda: sum(g["state"] == "building" for g in (self.app.status() or {}).get("games", [])) == 2)
        self.built(self.app.finish(process), LANTERN, DRIFT, ORCHARD)

    def test_the_app_shows_each_stage_as_nxnative_starts_it(self):
        # Xcode compiles for minutes without a word: the app shows the app
        # build all along, not the stage before it.
        self.lantern()
        self.set_up()
        self.world.scenario(quiet={LANTERN: 8})
        process = self.app.build()
        game = self.app.wait_stage(LANTERN, "app build", timeout=4)
        self.assertEqual(game["k"], game["n"] - 1)
        self.built(self.app.finish(process), LANTERN)


# ---- A batch running: the queue, taking out, Stop ---------------------------------------


class Queue(EndToEnd):
    def test_a_game_asked_for_while_a_batch_runs_waits_its_turn(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        world.scenario(slow={LANTERN: 6})
        batch = self.app.build(LANTERN)
        self.app.wait_stage(LANTERN, "iOS shaders")
        # Built in the batch running, after its own games: no batch of its own.
        self.assertIsNone(self.app.build(DRIFT))
        status = self.app.status()
        self.assertEqual([g["title_id"] for g in self.app.queue()["games"]], [DRIFT])
        self.assertEqual(self.app.queue()["games"][0]["batch"], status["pid"])
        library = self.app.library()
        self.assertEqual(self.app.game(LANTERN, library=library)["state"], "building")
        self.assertEqual(self.app.game(DRIFT, library=library)["state"], "queued")
        status = self.app.finish(batch)
        self.built(status, LANTERN, DRIFT)
        lantern, drift = (self.app.progress(i, status) for i in (LANTERN, DRIFT))
        self.assertLessEqual(lantern["ended"], drift["started"])
        self.assertEqual(len(self.app.batches), 1)
        self.assertFalse((world.home / "queue.json").exists())

        # Asked for once the batch ended: one of its own, forced as asked.
        answer = self.app.api("queue", "add", DRIFT)
        self.assertEqual((answer["queued"], answer["running"]), (False, False))
        status = self.app.finish(self.app.build(DRIFT, force=True))
        self.built(status, DRIFT)
        self.assertEqual(self.app.progress(DRIFT, status)["reasons"], ["forced"])

    def test_taking_out_a_game_waiting_and_the_one_building(self):
        world = self.world
        self.lantern()
        self.drift()
        zipped_dump(world.sources / "Quiet Orchard.zip", ORCHARD, root="Quiet Orchard")
        self.set_up()
        # The smallest game first: Lumen Drift's dump.
        world.scenario(slow={DRIFT: 120})
        batch = self.app.build(LANTERN, DRIFT, ORCHARD)
        self.app.wait_stage(DRIFT, "iOS shaders")
        # The games asked for are in the batch from its start.
        self.assertEqual({g["title_id"]: g["state"] for g in self.app.status()["games"]}, {DRIFT: "building", LANTERN: "queued", ORCHARD: "queued"})
        tool = int(self.app.wait("nxnative's tool", lambda: (world.build_folder(DRIFT) / "tool.pid").is_file() and (world.build_folder(DRIFT) / "tool.pid").read_text()))
        nxnative = int((world.build_folder(DRIFT) / "nxnative.pid").read_text())
        # Nothing is freed while a batch runs: it may be using the folders.
        with self.assertRaises(EngineFailure) as busy:
            self.app.api("clean", "extracted")
        self.assertEqual(busy.exception.kind, "busy")

        # Waiting, it is left out: at once for the app, at its turn for the batch.
        self.app.take_out(ORCHARD)
        self.assertEqual(self.app.queue()["stop"], [ORCHARD])
        self.assertEqual(self.app.game(ORCHARD)["state"], "due")
        asked = time.monotonic()
        self.app.take_out(DRIFT)
        self.app.wait_state(DRIFT, "stopped", timeout=30)
        self.assertLess(time.monotonic() - asked, 20)
        # Its build stopped, with the tool it ran, and the batch goes on.
        self.app.wait("nxnative and its tool gone", lambda: not alive(tool) and not alive(nxnative), timeout=10)
        status = self.app.finish(batch)
        self.built(status, LANTERN)
        self.assertEqual({g["title_id"] for g in status["games"]}, {DRIFT, LANTERN})
        self.assertIsNone(world.ipa(DRIFT))
        self.assertIsNone(world.ipa(ORCHARD))
        self.assertEqual(self.app.progress(DRIFT, status)["cause"], "stopped")
        self.assertEqual(self.app.queue()["stop"], [])
        # Not a failure of the game's: it is due at the next batch.
        library = self.app.library()
        self.assertEqual(self.app.game(DRIFT, library=library)["state"], "due")
        self.assertEqual(self.app.game(ORCHARD, library=library)["state"], "due")

    def test_stop_ends_the_batch_nxnative_and_its_tools(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        world.scenario(slow={DRIFT: 120})
        batch = self.app.build(LANTERN, DRIFT)
        self.app.wait_stage(DRIFT, "iOS shaders")
        tool = int(self.app.wait("nxnative's tool", lambda: (world.build_folder(DRIFT) / "tool.pid").is_file() and (world.build_folder(DRIFT) / "tool.pid").read_text()))
        asked = time.monotonic()
        self.app.stop()
        status = self.app.finish(batch, timeout=60)
        self.assertLess(time.monotonic() - asked, 30)
        self.assertEqual(status["state"], "stopped")
        self.assertEqual(batch.returncode, 130)
        self.assertEqual({g["title_id"]: g["state"] for g in status["games"]}, {LANTERN: "stopped", DRIFT: "stopped"})
        self.assertFalse(alive(tool))
        self.assertEqual(list(world.games.iterdir()), [])
        log = sorted((world.home / "logs" / DRIFT).glob("*.log"))[-1].read_text()
        self.assertIn("[RED] interrupted", log)
        self.assertIn("# exit 130", log)
        library = self.app.library()
        self.assertEqual({self.app.game(i, library=library)["state"] for i in (LANTERN, DRIFT)}, {"due"})

    def test_a_batch_killed_with_the_mac_leaves_the_next_one_free(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        world.scenario(slow={LANTERN: 120})
        batch = self.app.build(LANTERN)
        self.app.wait_stage(LANTERN, "iOS shaders")
        self.assertIsNone(self.app.build(DRIFT))
        nxnative = int((world.build_folder(LANTERN) / "nxnative.pid").read_text())
        os.kill(self.app.status()["pid"], signal.SIGKILL)
        batch.wait(10)
        # The app reads it as stopped: its process is gone.
        status = self.app.status()
        self.assertEqual((status["state"], status["running"]), ("stopped", False))
        # nxnative, left alone, ends at its next word.
        self.app.wait("nxnative gone", lambda: not alive(nxnative), timeout=20)
        world.scenario()
        status = self.app.finish(self.app.build(LANTERN))
        self.built(status, LANTERN)
        # What was asked of the batch that is gone is not built by this one.
        self.assertEqual([g["title_id"] for g in status["games"]], [LANTERN])
        self.assertFalse((world.home / "queue.json").exists())

    def test_one_batch_at_a_time_whoever_starts_it(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        world.scenario(slow={LANTERN: 6})
        batch = self.app.build(LANTERN)
        self.app.wait_stage(LANTERN, "iOS shaders")
        command = [str(world.python), "-m", "cartouche_builder", "build"]
        # The nightly run finds the window's batch running: nothing to do.
        nightly = subprocess.run([*command, "--scheduled"], cwd=world.package, env=self.app.environment, capture_output=True, text=True, timeout=60)
        self.assertEqual(nightly.returncode, 0, nightly.stderr)
        self.assertIn(t("batch.busy"), nightly.stderr)
        # A game asked for in Terminal waits its turn in the batch.
        terminal = subprocess.run([*command, DRIFT], cwd=world.package, env=self.app.environment, capture_output=True, text=True, timeout=60)
        self.assertEqual(terminal.returncode, 0, terminal.stderr)
        self.assertIn(t("cli.queued", count=1), terminal.stdout)
        self.built(self.app.finish(batch), LANTERN, DRIFT)
        self.assertEqual(list(world.package.rglob("__pycache__")), [])


# ---- nxnative's newest commit, when it does not build -------------------------------------


class Fallback(EndToEnd):
    settings = {"engine_policy": "always"}

    def test_a_commit_that_does_not_build_falls_back_to_the_last_that_did(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        self.built(self.app.finish(self.app.build()), LANTERN, DRIFT)
        good = world.nxnative.head

        # As nxnative's main on 11 November 2026: the iOS app no longer links.
        broken = world.nxnative.break_app_build()
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN, DRIFT)
        self.assertEqual((status["head"], status["latest"], status["fallback"]), (good, broken, {"from": broken, "to": good}))
        for title_id in (LANTERN, DRIFT):
            progress = self.app.progress(title_id, status)
            self.assertEqual((progress["commit"], progress["fallback"]), (good[:12], True), title_id)
            self.assertEqual(world.inside(title_id)["info"]["DMCommit"], good[:12])
        said = "\n".join(status["lines"])
        self.assertIn(t("fallback.retry", new=broken[:12], old=good[:12]), said)
        self.assertIn(t("fallback.confirmed", name=NAMES[DRIFT], old=good[:12], new=broken[:12]), said)
        marks = json.loads((world.home / "nxnative.json").read_text())["broken"]
        self.assertEqual(marks[broken]["good"], good)
        self.assertEqual(self.checkout(), good)

        # The next looks at nxnative stay on the commit that builds.
        library = self.app.library(update=True)
        self.assertEqual((library["engine"]["head"], library["engine"]["latest"], library["engine"]["held"]), (good, broken, True))
        self.assertEqual({self.app.game(i, library=library)["state"] for i in (LANTERN, DRIFT)}, {"up_to_date"})
        self.assertEqual(self.checkout(), good)

        # Until nxnative has a newer commit, tried in turn.
        fixed = world.nxnative.fix_app_build()
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN, DRIFT)
        self.assertEqual((status["head"], status["latest"], status["fallback"]), (fixed, fixed, None))
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], fixed[:12])
        self.assertNotIn("held", self.app.library()["engine"])

    def test_a_game_that_fails_at_the_old_commit_too_does_not_blame_the_new_one(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        self.built(self.app.finish(self.app.build()), LANTERN, DRIFT)
        good = world.nxnative.head
        newest = world.nxnative.change_shared()
        world.scenario(app_build=[LANTERN])
        status = self.app.finish(self.app.build())
        self.assertEqual((status["head"], status["latest"], status["fallback"]), (newest, newest, None))
        lantern = self.app.progress(LANTERN, status)
        # Tried last from the commit that built, its failure kept at the newest.
        self.assertEqual((lantern["state"], lantern["cause"], lantern["exit"]), ("failed", "app_build", 1))
        self.assertEqual((lantern["commit"], lantern["fallback"]), (good[:12], True))
        self.assertEqual(self.app.game(LANTERN)["attempt"]["commit"], newest[:12])
        self.assertEqual(self.app.progress(DRIFT, status)["state"], "built")
        self.assertIn(t("fallback.not_the_cause", name=NAMES[LANTERN], old=good[:12], new=newest[:12]), "\n".join(status["lines"]))
        self.assertFalse((world.home / "nxnative.json").exists())
        self.assertEqual(self.checkout(), newest)
        self.assertEqual(self.app.batches[-1].returncode, 1)

        # Not tried again at the same commit with the same files...
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["reasons"]), ("failed", ["failed_here"]))
        status = self.app.finish(self.app.build())
        self.assertEqual(status["games"], [])
        # ...but once nxnative moves.
        world.scenario()
        world.nxnative.change_shared("Fix the probe")
        self.built(self.app.finish(self.app.build()), LANTERN)


class CrashingGames(EndToEnd):
    """A commit of nxnative that builds a game and crashes it as it starts, as
    the players' sessions say in the project's list (crashing.py)."""

    # nxnative's own repository, the only one with a list: this world's, to git.
    settings = {"engine_url": ENGINE_URL}

    def setUp(self) -> None:
        super().setUp()
        self.published = self.world.root / "crashing.json"
        self.world.crashing = self.published.as_uri()
        self.enterContext(mock.patch.dict(os.environ, {"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": f"url.{self.world.nxnative.folder}.insteadOf",
                                                       "GIT_CONFIG_VALUE_0": ENGINE_URL}))

    def publish(self, title_id: str, since: str, mended: str | None, good: str) -> None:
        self.published.write_text(json.dumps({"schema": 1, "spans": [
            {"games": [{"titleId": title_id, "name": NAMES[title_id]}], "since": since, "mended": mended, "good": {"nxnative": good}}]}))

    def test_a_game_is_built_again_from_the_last_commit_that_runs_it(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        good = world.nxnative.head
        self.built(self.app.finish(self.app.build()), LANTERN, DRIFT)
        # The player builds one again at a commit that will prove to crash it:
        # nothing says so yet.
        since = world.nxnative.change_shared("Rewrite the texture pools")
        self.built(self.app.finish(self.app.build(LANTERN, force=True)), LANTERN)
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], since[:12])
        self.assertEqual((self.app.game(LANTERN)["state"], self.app.game(LANTERN)["crashing"]), ("up_to_date", None))

        # Three iPhones later, the next look at nxnative does.
        self.publish(LANTERN, since, None, good)
        library = self.app.library(update=True)
        lantern, drift = (self.app.game(title_id, library=library) for title_id in (LANTERN, DRIFT))
        self.assertEqual((lantern["state"], lantern["reasons"], lantern["crashing"]), ("due", ["crashing"], {"ipa": True, "mac": True, "newest": True, "older": good[:12]}))
        self.assertEqual((drift["state"], drift["crashing"]), ("up_to_date", None))
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN)
        progress = self.app.progress(LANTERN, status)
        self.assertEqual((len(status["games"]), progress["commit"], progress["fallback"], progress["crashing"]), (1, good[:12], True, True))
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], good[:12])
        self.assertIn(t("crashing.moving", name=NAMES[LANTERN], new=since[:12], old=good[:12]), "\n".join(status["lines"]))
        # Not nxnative's fault for the others: back at its newest commit.
        self.assertEqual((status["head"], status["fallback"], self.checkout()), (since, None, since))

        # It stays there, whatever nxnative changes for it, and is built from
        # there when the player asks for it, the others from the newest.
        newest = world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        lantern = self.app.game(LANTERN, update=True)
        self.assertEqual((lantern["state"], lantern["crashing"]), ("up_to_date", {"ipa": False, "mac": False, "newest": True, "older": good[:12]}))
        self.assertEqual(lantern["detail"], t("plan.crashing_kept", new=newest[:12]))
        self.built(self.app.finish(self.app.build(LANTERN, DRIFT, force=True)), LANTERN, DRIFT)
        self.assertEqual([world.inside(title_id)["info"]["DMCommit"] for title_id in (LANTERN, DRIFT)], [good[:12], newest[:12]])

        # Until nxnative mends it: as any other game again.
        mended = world.nxnative.change_shared("The texture pools as they were")
        self.publish(LANTERN, since, mended, good)
        lantern = self.app.game(LANTERN, update=True)
        self.assertEqual((lantern["state"], lantern["reasons"], lantern["crashing"]), ("due", ["profile"], None))
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], mended[:12])


# ---- What goes wrong ------------------------------------------------------------------------


class Failures(EndToEnd):
    def failure(self, status: dict, title_id: str, state: str, cause: str) -> dict:
        game = self.app.progress(title_id, status)
        self.assertEqual((game["state"], game["cause"]), (state, cause), json.dumps(game, indent=1))
        return game

    def test_a_full_disk_nxnative_finds_is_said_and_the_game_tried_again(self):
        self.lantern()
        self.set_up()
        self.world.scenario(slack_gb=1_000_000)
        status = self.app.finish(self.app.build())
        game = self.failure(status, LANTERN, "skipped", "no_space")
        self.assertRegex(game["error"], r"^nxnative needs 1000000 GB free on your Mac's disk to build this game, and [\d.]+ GB are left\.")
        # Before nxnative's first stage, at its check of the room.
        self.assertEqual(game["stage"], "check room")
        # A full disk is no failure of the game's: built once there is room.
        self.assertEqual(self.app.game(LANTERN)["state"], "due")
        self.world.scenario()
        self.built(self.app.finish(self.app.build()), LANTERN)

    def test_damaged_files_of_a_nup_are_said_and_a_good_copy_builds(self):
        # As Ocarina of Time's update on a player's NUP (12 November 2026).
        self.comet(damaged="v131072")
        self.set_up()
        status = self.app.finish(self.app.build())
        game = self.failure(status, COMET, "failed", "damaged")
        self.assertEqual(game["error"], t("cause.damaged", part=t("cause.damaged_update", version="v131072")))
        log = sorted((self.world.home / "logs" / COMET).glob("*.log"))[-1].read_text()
        self.assertIn("romfs/Model/kart.zs (64 bytes, starts 000000)", log)
        # Never packed as they are: the game would not run well.
        self.assertNotIn("--allow-damaged", log.splitlines()[0])
        # Not built again from the same files...
        self.assertEqual(self.app.game(COMET)["reasons"], ["failed_here"])
        self.assertEqual(self.app.finish(self.app.build())["games"], [])
        # ...but from a good copy of the game.
        self.comet()
        game = self.app.game(COMET)
        self.assertEqual((game["state"], game["due"]), ("due", True))
        self.built(self.app.finish(self.app.build()), COMET)

    def test_a_nup_cut_short_a_damaged_dump_and_a_package_failing_its_hash(self):
        self.comet(cut=40)
        self.drift(damaged="v0")
        self.lantern(damaged=True)
        self.set_up()
        status = self.app.finish(self.app.build())
        self.assertEqual(self.failure(status, COMET, "failed", "damaged")["error"], t("cause.damaged", part=""))
        self.assertEqual(self.failure(status, DRIFT, "failed", "damaged")["error"], t("cause.damaged", part=t("cause.damaged_base")))
        self.assertEqual(self.failure(status, LANTERN, "failed", "damaged")["error"], t("cause.damaged", part=""))
        self.assertEqual(status["state"], "done")
        self.assertEqual(self.app.batches[-1].returncode, 1)
        self.assertEqual(list(self.world.games.iterdir()), [])

    def test_nxnative_crashing_killed_or_ending_without_an_ipa(self):
        self.lantern()
        self.drift()
        zipped_dump(self.world.sources / "Quiet Orchard.zip", ORCHARD, root="Quiet Orchard")
        self.set_up()
        self.world.scenario(crash=[LANTERN], killed=[DRIFT], no_ipa=[ORCHARD])
        status = self.app.finish(self.app.build())
        crashed = self.failure(status, LANTERN, "failed", "crashed")
        self.assertEqual((crashed["exit"], crashed["failure"].get("exception")), (1, "KeyError"))
        self.assertEqual(crashed["error"], "KeyError: 'icon'")
        killed = self.failure(status, DRIFT, "failed", "signal")
        self.assertEqual(killed["exit"], -signal.SIGKILL)
        ended = self.failure(status, ORCHARD, "failed", "no_ipa")
        self.assertEqual(ended["exit"], 0)
        self.assertTrue(ended["error"].startswith("nxnative ended without an IPA at "))
        self.assertTrue(Path(status["report"]).is_file())
        self.assertEqual(list(self.world.games.iterdir()), [])

    def test_an_nxnative_that_refuses_the_builders_options(self):
        self.lantern()
        self.set_up(game_language="fr")
        self.world.scenario(refused=["-l", "--language"])
        status = self.app.finish(self.app.build())
        game = self.failure(status, LANTERN, "failed", "refused")
        self.assertEqual((game["exit"], game["stage"]), (2, "options"))
        self.assertTrue(game["error"].startswith("nxnative refused the builder's options (build_ipa_from_nsp.py: error: unrecognized arguments: -l fr)"), game["error"])

    def test_packages_without_keys_and_too_little_room(self):
        self.lantern()
        self.drift()
        self.set_up(keys="")
        status = self.app.finish(self.app.build())
        game = self.failure(status, LANTERN, "skipped", "keys")
        self.assertEqual((game["error"], game["stage"]), (t("batch.needs_keys"), "keys"))
        self.assertEqual(self.app.progress(DRIFT, status)["state"], "built")
        self.app.api("config", "--set", json.dumps({"keys": str(self.world.keys), "min_free_gb": 10000}))
        status = self.app.finish(self.app.build())
        game = self.failure(status, LANTERN, "skipped", "no_room")
        self.assertEqual(game["stage"], "room")
        self.assertRegex(game["error"], r"^\d+ GB missing to build this game: Cartouche starts a build only with 10000 GB free on your Mac's disk, "
                                        r"and only \d+ GB are free there\. Free some room there ")
        self.assertEqual(game["room"]["needed_gb"], 10000)
        self.assertEqual(game["room"]["free_gb"] + int(game["error"].split(" ")[0]), 10000)
        self.assertEqual(self.app.game(LANTERN)["state"], "due")
        # Said before the next build too, on the library's card.
        room = self.app.api("library")["room"]
        self.assertEqual((room["keep_gb"], room["title"]), (10000, f"{10000 - room['free_gb']} GB missing to build"))

    def test_where_nxnative_stopped_before_its_first_stage_is_named(self):
        """From 10 to 19 December 2026, more than a hundred builds failed on
        more than twenty Macs before nxnative's first stage, and the
        measurements said no step (the audit of 19 December, B5): the step
        is named from what nxnative said last, in the status the app sends
        and in the game's log."""
        self.lantern()
        self.drift()
        self.set_up()
        self.world.scenario(old_keys=[LANTERN], tools={DRIFT: "zstd"})
        status = self.app.finish(self.app.build())
        keys = self.failure(status, LANTERN, "failed", "old_keys")
        self.assertEqual((keys["stage"], keys["exit"]), ("read game files", 1))
        tools = self.failure(status, DRIFT, "failed", "nxnative")
        self.assertEqual((tools["stage"], tools["error"]), ("check tools", "tools not found: zstd (brew install zstd)"))
        log = sorted((self.world.home / "logs" / DRIFT).glob("*.log"))[-1].read_text().splitlines()
        self.assertRegex(log[-1], r"^# exit 1 after \d+ s at the step 'check tools': tools not found: zstd")

    def test_an_older_xcode_than_nxnatives_is_said_and_the_game_tried_again(self):
        """Ocarina of Time's update on a Mac with Xcode 27.1 (telemetry of
        14 November 2026): nxnative refused its Metal compiler after the
        check of the files, and the builder said "nxnative" nine times.
        From 15 December 2026, nxnative refuses only one older than Xcode
        27.0's, in other words, which the builder said "nxnative" again."""
        self.comet()
        self.set_up()
        self.world.scenario(metal={COMET: "26.4"})
        status = self.app.finish(self.app.build())
        game = self.failure(status, COMET, "skipped", "metal")
        self.assertEqual(game["stage"], "check v131072 files")
        self.assertEqual(game["error"], t("cause.metal_update", mac="Xcode 26.4", wanted="27.2"))
        self.assertEqual(self.app.game(COMET)["state"], "due")
        # Once Xcode is updated, it builds.
        self.world.scenario()
        self.built(self.app.finish(self.app.build()), COMET)


# ---- The games on this Mac ------------------------------------------------------------------


class MacApps(EndToEnd):
    """Each game's app for this Mac, built after its IPA from the same files
    and the same commit (nxnative's --platform mac-app), or alone, and kept
    in the games folder beside its IPA: as it is on this Mac's disk, in one
    file on a NAS, installed on this Mac to be played. Its two switches, its
    failures, which leave the IPA as it is, a Stop, a game open from it."""

    def test_its_two_switches(self):
        world = self.world
        self.lantern()
        self.drift()
        self.set_up()
        library = self.app.library(update=True)
        for title_id in (LANTERN, DRIFT):
            game = self.app.game(title_id, library=library)
            self.assertEqual((game["state"], game["platforms"], game["mac"]["due"], game["mac"]["reason"]), ("due", {"ios": True, "mac": True}, True, "with_ipa"))
        # Paper Lantern for this Mac alone, Lumen Drift for the iPhone alone.
        answer = self.app.api("platform", LANTERN, "ios", "off")
        self.assertEqual((answer["platforms"], answer["followed"]), ({"ios": False, "mac": True}, True))
        self.app.api("platform", DRIFT, "mac", "off")
        with self.assertRaises(EngineFailure) as refused:
            self.app.api("platform", LANTERN, "mac", "off")
        self.assertEqual(refused.exception.kind, "bad_request")
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN, DRIFT)
        lantern, drift = self.app.progress(LANTERN, status), self.app.progress(DRIFT, status)
        self.assertEqual((lantern["mac"], lantern["mac_only"], lantern["platform"], lantern["ipa"], lantern["mac_app"]), ("built", True, "mac", "", f"{NAMES[LANTERN]}.app"))
        self.assertEqual((drift["mac"], drift["mac_only"], drift["platform"], drift["mac_app"]), ("", False, "ios", ""))
        self.assertEqual(sorted(p.name for p in world.games.iterdir()), [f"{NAMES[DRIFT]} [{DRIFT}].ipa", f"{NAMES[LANTERN]}.app"])
        self.assertFalse(world.mac_apps.exists())
        self.assertEqual(world.mac_inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])
        library = self.app.library()
        for title_id in (LANTERN, DRIFT):
            self.assertEqual(self.app.game(title_id, library=library)["state"], "up_to_date", title_id)
        self.assertEqual(self.app.game(LANTERN, library=library)["mac"]["app"]["present"], True)
        # Moved to the Trash by the player: built again, alone.
        trash = world.user / ".Trash"
        trash.mkdir()
        (world.games / f"{NAMES[LANTERN]}.app").rename(trash / f"{NAMES[LANTERN]}.app")
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["reasons"]), ("due", ["mac_missing"]))
        # The iPhone again: its IPA, then its app of the same commit.
        self.app.api("platform", LANTERN, "ios", "on")
        game = self.app.game(LANTERN)
        self.assertEqual((game["reasons"], game["mac"]["reason"]), (["new"], "with_ipa"))
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN)
        self.assertIsNotNone(world.ipa(LANTERN))
        self.assertEqual(world.mac_inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])

    def test_its_failure_leaves_the_ipa(self):
        world = self.world
        self.lantern()
        self.set_up()
        world.scenario(mac_host=[LANTERN])
        status = self.app.finish(self.app.build())
        self.assertEqual(status["state"], "done")
        game = self.app.progress(LANTERN, status)
        self.assertEqual((game["state"], game["error"], game["mac"], game["mac_cause"], game["mac_exit"]), ("built", "", "failed", "nxnative", 1), game)
        self.assertIn("clang exit code 1", game["mac_error"])
        self.assertTrue(Path(game["mac_log"]).is_file())
        self.assertIn("use of undeclared identifier", Path(game["mac_log"]).read_text())
        self.assertIsNotNone(world.ipa(LANTERN))
        self.assertIsNone(world.mac_app(LANTERN))
        self.assertEqual(self.app.batches[-1].returncode, 1)
        # Not tried again at this commit with these files: the game is up to
        # date for the iPhone, its Mac app says why it is not on this Mac.
        world.scenario()
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["mac"]["due"], game["mac"]["reason"]), ("up_to_date", False, "failed_here"))
        self.assertIn("clang exit code 1", game["mac"]["detail"])
        self.assertEqual(game["mac"]["attempt"]["result"], "failed")
        # A commit of nxnative: built again, both.
        world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["reasons"], game["mac"]["reason"]), (["profile"], "with_ipa"))
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertEqual(world.mac_inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])

    def test_no_room_for_it_is_tried_again_next_time(self):
        world = self.world
        self.lantern()
        self.set_up()
        world.scenario(mac_room=[LANTERN])
        status = self.app.finish(self.app.build())
        game = self.app.progress(LANTERN, status)
        self.assertEqual((game["state"], game["mac"], game["mac_cause"]), ("built", "skipped", "no_space"), game)
        self.assertRegex(game["mac_error"], r"^nxnative needs 12 GB free on your Mac's disk to build this game, and [\d.]+ GB are left\.")
        world.scenario()
        self.assertEqual(self.app.game(LANTERN)["reasons"], ["mac_new"])
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertIsNotNone(world.mac_app(LANTERN))

    def test_stop_while_it_builds(self):
        world = self.world
        self.lantern()
        self.set_up()
        world.scenario(mac_slow={LANTERN: 60})
        self.app.build()
        self.app.wait_stage(LANTERN, "Mac shaders")
        game = self.app.progress(LANTERN)
        self.assertEqual((game["platform"], game["mac"]), ("mac", "building"))
        self.app.stop()
        status = self.app.finish()
        self.assertEqual(status["state"], "stopped")
        game = self.app.progress(LANTERN, status)
        self.assertEqual((game["state"], game["mac"]), ("built", "stopped"), game)
        self.assertIsNotNone(world.ipa(LANTERN))
        self.assertEqual([p.name for p in world.games.iterdir() if ".app" in p.name], [])
        out = world.workspace / ".cartouche-builder" / "out"
        self.assertEqual([p.name for p in out.iterdir() if ".app" in p.name], [])
        # The shaders' tool stopped with the build.
        tool = int((world.build_folder(LANTERN) / "tool.pid").read_text())
        self.app.wait("the Mac shaders' tool gone", lambda: not alive(tool), timeout=20)

    def test_not_in_place_of_the_game_open_from_it(self):
        world = self.world
        self.lantern()
        self.set_up()
        self.built(self.app.finish(self.app.build()), LANTERN)
        app = world.games / f"{NAMES[LANTERN]}.app"
        built = world.mac_inside(LANTERN)["info"]["DMCommit"]
        self.assertEqual(world.mac_app(LANTERN), app)
        # The game open on this Mac: a process running from its app.
        playing = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(120)", f"{app}/Contents/MacOS/nxnative"])
        self.addCleanup(playing.wait)
        self.addCleanup(playing.kill)
        world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        status = self.app.finish(self.app.build())
        game = self.app.progress(LANTERN, status)
        self.assertEqual((game["state"], game["mac"], game["mac_cause"]), ("built", "skipped", "running"), game)
        self.assertIn("is open on this Mac", game["mac_error"])
        self.assertEqual(world.mac_inside(LANTERN)["info"]["DMCommit"], built)
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])
        # Closed: the next batch puts the new one in its place.
        playing.kill()
        playing.wait()
        self.assertEqual(self.app.game(LANTERN)["reasons"], ["mac_behind"])
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertEqual(world.mac_inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])
        self.assertEqual(sorted(p.name for p in world.games.iterdir()), [f"{NAMES[LANTERN]} [{LANTERN}].ipa", app.name])

    def test_kept_in_one_file_on_a_nas(self):
        """A games folder on a NAS (or on a disk that cannot hold an app)
        keeps the game's app in one file beside its IPA; this Mac installs it
        to be played, in the folder the settings name, and makes its copy
        again of each new build, never while the game runs from it."""
        world = self.world
        self.enterContext(mock.patch.dict(os.environ, {"CARTOUCHE_BUILDER_MAC_PACKED": "1"}))
        self.lantern()
        chosen = world.user / "Games on this Mac"
        self.set_up(mac_apps=str(chosen))
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN)
        kept = world.games / f"{NAMES[LANTERN]} [{LANTERN}].app.zip"
        self.assertEqual(sorted(p.name for p in world.games.iterdir()), [f"{NAMES[LANTERN]} [{LANTERN}].app.zip", f"{NAMES[LANTERN]} [{LANTERN}].ipa"])
        self.assertEqual(self.app.progress(LANTERN, status)["mac_app"], kept.name)
        # Nothing on this Mac until the game is played here.
        self.assertFalse(chosen.exists())
        mac = self.app.game(LANTERN)["mac"]
        self.assertEqual((mac["packed"], mac["library"]["name"], mac["app"], mac["installs"]), (True, kept.name, None, str(chosen)))
        # Installed, saying how far it is.
        answer = self.app.api("mac-install", LANTERN)
        app = chosen / f"{NAMES[LANTERN]}.app"
        self.assertEqual((answer["app"]["path"], answer["title_id"]), (str(app), LANTERN))
        self.assertIn(f"Installing {NAMES[LANTERN]} on this Mac", self.app.said[-1])
        self.assertEqual(world.mac_inside(LANTERN, chosen)["info"]["DMCommit"], world.nxnative.head[:12])
        self.assertTrue(os.access(app / "Contents" / "MacOS" / "nxnative", os.X_OK))
        mac = self.app.game(LANTERN)["mac"]
        self.assertEqual((mac["app"]["path"], mac["behind"]), (str(app), False))
        # The game open from its copy: the new build kept in one file, the
        # copy left as it is until the game closes.
        playing = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(120)", f"{app}/Contents/MacOS/nxnative"])
        self.addCleanup(playing.wait)
        self.addCleanup(playing.kill)
        world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        status = self.app.finish(self.app.build())
        self.built(status, LANTERN)
        self.assertEqual(self.app.progress(LANTERN, status)["mac"], "built")
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["mac"]["behind"]), ("up_to_date", True))
        self.assertNotEqual(world.mac_inside(LANTERN, chosen)["info"]["DMCommit"], world.nxnative.head[:12])
        with self.assertRaises(EngineFailure) as refused:
            self.app.api("mac-install", LANTERN)
        self.assertEqual(refused.exception.kind, "blocked")
        playing.kill()
        playing.wait()
        self.app.api("mac-install", LANTERN)
        self.assertEqual(world.mac_inside(LANTERN, chosen)["info"]["DMCommit"], world.nxnative.head[:12])
        self.assertFalse(self.app.game(LANTERN)["mac"]["behind"])
        # Its copy moved to the Trash: the game stays up to date, the NAS keeps it.
        trash = world.user / ".Trash"
        trash.mkdir()
        app.rename(trash / app.name)
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["mac"]["app"], game["mac"]["library"]["present"]), ("up_to_date", None, True))
        self.assertTrue(kept.is_file())


class InFrench(EndToEnd):
    language = "fr"

    def test_what_goes_wrong_said_in_french(self):
        self.lantern()
        self.comet(damaged="v131072")
        self.set_up()
        self.world.scenario(slack_gb={LANTERN: 1_000_000})
        status = self.app.finish(self.app.build())
        lantern, comet = (self.app.progress(i, status) for i in (LANTERN, COMET))
        self.assertRegex(lantern["error"], r"^nxnative a besoin de 1000000 Go libres sur le disque du Mac pour construire ce jeu, et il en reste [\d,]+ Go\.")
        self.assertTrue(comet["error"].startswith("Des fichiers de ce jeu sont abîmés (sa mise à jour v131072) : "), comet["error"])


class InGerman(EndToEnd):
    language = "de"

    def test_what_goes_wrong_said_in_german(self):
        self.lantern()
        self.comet(damaged="v131072")
        self.set_up()
        self.world.scenario(slack_gb={LANTERN: 1_000_000})
        status = self.app.finish(self.app.build())
        lantern, comet = (self.app.progress(i, status) for i in (LANTERN, COMET))
        self.assertRegex(lantern["error"], r"^nxnative braucht 1000000 GB freien Platz auf der Festplatte des Mac, um dieses Spiel zu erstellen, und [\d,]+ GB sind übrig\.")
        self.assertTrue(comet["error"].startswith("Einige Dateien dieses Spiels sind beschädigt (sein Update v131072): "), comet["error"])


# ---- A disk that really fills up ----------------------------------------------------------

# What CoreSimulator's simdiskimaged says, in `log show --style compact`,
# when it ejects a disk by the BSD name one of the simulators' runtimes had:
# "Ejecting disk17"; when that fails (no disk17 then), "Failed to eject
# disk17, will retry" every two seconds, then "Falling back to IOCTL eject
# for disk17". A disk attached meanwhile under that name is the one ejected.
SIMULATORS_EJECT = re.compile(r"\bsimdiskimaged\[\d+:[0-9a-f]+\] (?:Ejecting|Failed to eject|Falling back to IOCTL eject for) (disk\d+)\b")


def ejected_by_the_simulators(said: str, disk: str) -> bool:
    """Whether simdiskimaged, in SAID, ejected DISK ("disk15")."""
    return disk in SIMULATORS_EJECT.findall(said)


def logged_by(process: str, since: float) -> str:
    """What PROCESS wrote in the Mac's log since SINCE (a time.time()), its
    info messages included: `log show`, which an administrator of the Mac
    may run, as the CI's runner is."""
    start = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(since - 2))
    command = ["log", "show", "--info", "--style", "compact", "--start", start, "--predicate", f'process == "{process}"']
    try:
        shown = subprocess.run(command, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError) as error:
        return f"log show: {error}"
    return shown.stdout + shown.stderr


class OnADisk:
    """A case played on a disk of its own, a disk image.

    On the CI's Macs, CoreSimulator's simdiskimaged, about ten minutes
    after `swift test` mounted the simulators' runtimes, unmounts the ones
    it no longer needs, and ejects their disks by the BSD names they had
    (diskN), names a disk image attached since may have taken. The disk
    then goes away under the case, which says nothing of the builder
    (game None, a full disk without its room left): the case plays again,
    in a new world, on a new disk. A disk gone that simdiskimaged did not
    eject fails the test.

    The log is read from LOG_BEFORE seconds before the disk was attached:
    simdiskimaged may have begun ejecting its name before, when no disk had
    it, and goes on trying for about six seconds. It is read again for a
    minute: on a busy Mac, a line comes to it late."""

    attempts = 3
    log_waits = (0, 1, 2, 4, 8, 15, 30)  # seconds before each read of the log
    log_before = 30

    def on_a_disk(self, case):
        """What CASE returned, given the mount point of a disk of its own."""
        for attempt in range(self.attempts):
            if attempt:
                self.new_world()
            since = time.time()
            mount, disk = self.volume()
            try:
                return case(mount)
            except Exception as failure:
                if self.mounted(mount):
                    raise
                for wait in self.log_waits:
                    time.sleep(wait)
                    said = self.simulators_said(since - self.log_before)
                    if ejected_by_the_simulators(said, disk):
                        break
                else:
                    lines = said.splitlines()
                    ejects = "\n".join([line for line in lines if "eject" in line.lower()][-40:]) or "nothing"
                    raise AssertionError(
                        f"The disk “{mount.name}” ({disk}) went away during the case, and simdiskimaged did not eject it."
                        f" Its ejects:\n{ejects}\nIts last lines:\n" + "\n".join(lines[-10:])
                    ) from failure
        raise AssertionError(f"simdiskimaged ejected the case's disk {self.attempts} times in a row")

    def volume(self) -> tuple[Path, str]:
        """The mount point of a new disk, and its BSD name ("disk15")."""
        raise NotImplementedError

    def mounted(self, mount: Path) -> bool:
        raise NotImplementedError

    def simulators_said(self, since: float) -> str:
        return logged_by("simdiskimaged", since)

    # And new_world(), EndToEnd's.


class SimulatorsEjectingTheDisk(unittest.TestCase):
    """OnADisk, on any computer: a case plays again only when simdiskimaged
    ejected its disk, and the rest fails as it did."""

    # What simdiskimaged said on a Mac of the CI, 30 November: disk15 was the
    # watchOS runtime's, gone since, and the test's disk image by then.
    SAID = """\
2026-11-30 14:11:50.799 E  simdiskimaged[1127:e46e] Failed to unmount '/Library/Developer/CoreSimulator/Volumes/watchOS_24R362', will retry: {
2026-11-30 14:11:52.815 E  simdiskimaged[1127:e46e] Can't remove old mount point
2026-11-30 14:11:52.815 I  simdiskimaged[1127:e46e] Ejecting disk15
2026-11-30 14:11:52.818 Df simdiskimaged[1127:e46e] [com.apple.xpc:connection] [0x7a4d0b8640] activating connection: mach=true listener=false peer=false name=com.apple.storagekitd.dm
2026-11-30 14:11:52.898 I  simdiskimaged[1127:e46c] Disk unmount requested at /Volumes/Cartouche E2E eca7a048, cancelling any dyld cache updates
2026-11-30 14:11:59.320 I  simdiskimaged[1127:e46e] Ejecting disk7
2026-11-30 14:15:32.756 I  simdiskimaged[1127:f113] Disk unmount requested at /Volumes/Cartouche E2E d52b44e0, cancelling any dyld cache updates
"""
    # When the name was no disk's then, it tries again, by an ioctl at last
    # (its lines for disk7 that day, under other names).
    RETRIED = """\
2026-11-30 14:12:07.685 Df simdiskimaged[1127:e46e] [com.apple.diskmanagement:] DMManager(Mount) ejectDisk IntErr=1=0x1 retSuccess=0 outDict=(ptrtofill=0x16f7c5ff0)={
2026-11-30 14:12:07.685 E  simdiskimaged[1127:e46e] Failed to eject disk8, will retry: {
2026-11-30 14:12:11.716 I  simdiskimaged[1127:e46e] Falling back to IOCTL eject for disk9
2026-11-30 14:12:11.716 F  simdiskimaged[1127:e46e] Cannot eject, unable to open devnode for disk10: (2) No such file or directory
"""

    def test_what_simdiskimaged_ejected_is_read(self):
        self.assertTrue(ejected_by_the_simulators(self.SAID, "disk15"))
        self.assertTrue(ejected_by_the_simulators(self.SAID, "disk7"))
        for disk in ("disk1", "disk16", "disk150", "disk30"):  # disk30: only unmounted, by the test itself
            self.assertFalse(ejected_by_the_simulators(self.SAID, disk), disk)
        self.assertFalse(ejected_by_the_simulators("2026-11-30 14:11:52.815 I  hdiejectd[88:e46e] Ejecting disk15", "disk15"))
        self.assertTrue(ejected_by_the_simulators(self.RETRIED, "disk8"))
        self.assertTrue(ejected_by_the_simulators(self.RETRIED, "disk9"))
        self.assertFalse(ejected_by_the_simulators(self.RETRIED, "disk10"))  # it did not

    class Disks(OnADisk):
        """Disks whose fates a test writes: each stays, is ejected by
        simdiskimaged, or goes away without it."""

        log_waits = (0,)

        def __init__(self, *fates: str):
            self.fates, self.disks, self.worlds, self.reads, self.since, self.attached = list(fates), [], 1, 0, [], []

        def volume(self) -> tuple[Path, str]:
            disk = f"disk{15 + len(self.disks)}"
            self.disks.append(disk)
            self.attached.append(time.time())
            return Path(f"/Volumes/Cartouche E2E {disk}"), disk

        def mounted(self, mount: Path) -> bool:
            return self.fates[len(self.disks) - 1] == "stays"

        def simulators_said(self, since: float) -> str:
            self.reads += 1
            self.since.append(since)
            disk = self.disks[-1]
            if self.fates[len(self.disks) - 1] == "ejected":
                return f"2026-11-30 14:11:52.815 I  simdiskimaged[1127:e46e] Ejecting {disk}\n"
            if self.fates[len(self.disks) - 1] == "retried":  # its "Ejecting" before the window
                return f"2026-11-30 18:46:52.010 I  simdiskimaged[1576:195c7] Falling back to IOCTL eject for {disk}\n"
            return f"2026-11-30 14:11:52.898 I  simdiskimaged[1127:e46c] Disk unmount requested at /Volumes/Cartouche E2E {disk}, cancelling any dyld cache updates\n"

        def new_world(self) -> None:
            self.worlds += 1

        def case(self, mount: Path) -> str:
            """A FullDisk case on a disk gone: the batch's game None."""
            if not self.mounted(mount):
                raise TypeError("'NoneType' object is not subscriptable")
            return mount.name

    def test_a_disk_simdiskimaged_ejected_plays_the_case_again(self):
        disks = self.Disks("ejected", "stays")
        self.assertEqual(disks.on_a_disk(disks.case), "Cartouche E2E disk16")
        self.assertEqual((disks.disks, disks.worlds), (["disk15", "disk16"], 2))
        disks = self.Disks("ejected", "ejected", "stays")
        self.assertEqual(disks.on_a_disk(disks.case), "Cartouche E2E disk17")

    def test_a_disk_simdiskimaged_ejected_by_its_retries_plays_the_case_again(self):
        """#427's full pass, 30 November: simdiskimaged began ejecting disk17
        a few seconds before the disk image took that name, and ejected it on
        a retry. The log is read from half a minute before the disk."""
        disks = self.Disks("retried", "stays")
        self.assertEqual(disks.on_a_disk(disks.case), "Cartouche E2E disk16")
        self.assertLessEqual(disks.since[0], disks.attached[0] - 30)

    def test_a_disk_gone_otherwise_fails(self):
        disks = self.Disks("gone", "stays")
        with self.assertRaisesRegex(AssertionError, r"^The disk “Cartouche E2E disk15” \(disk15\) went away during the case, and simdiskimaged did not eject it\. Its ejects:\nnothing\nIts last lines:\n.*Disk unmount requested at") as raised:
            disks.on_a_disk(disks.case)
        self.assertIsInstance(raised.exception.__cause__, TypeError)
        self.assertEqual((disks.disks, disks.worlds), (["disk15"], 1))

    def test_a_case_that_fails_on_its_disk_fails(self):
        disks = self.Disks("stays")

        def case(mount: Path) -> None:
            raise AssertionError("the builder's own failure")

        with self.assertRaisesRegex(AssertionError, "^the builder's own failure$"):
            disks.on_a_disk(case)
        self.assertEqual((disks.disks, disks.reads), (["disk15"], 0))

    def test_ejected_again_and_again_fails(self):
        disks = self.Disks("ejected", "ejected", "ejected", "stays")
        with self.assertRaisesRegex(AssertionError, "^simdiskimaged ejected the case's disk 3 times in a row$"):
            disks.on_a_disk(disks.case)
        self.assertEqual((len(disks.disks), disks.worlds), (3, 3))


@unittest.skipUnless(sys.platform == "darwin", "a disk that really fills up: a disk image, on a Mac")
class FullDisk(OnADisk, EndToEnd):
    """A disk of a few megabytes, as an external drive the player chose, that
    really fills up: the builder's own copy of an IPA to the games folder,
    and nxnative writing its IPA in the build folders."""

    def volume(self, megabytes: int = 16) -> tuple[Path, str]:
        name = f"Cartouche E2E {uuid.uuid4().hex[:8]}"
        image = self.world.root / "disk.dmg"
        subprocess.run(["hdiutil", "create", "-size", f"{megabytes}m", "-fs", "HFS+", "-volname", name, str(image)], check=True, capture_output=True)
        attached = subprocess.run(["hdiutil", "attach", "-nobrowse", str(image)], check=True, capture_output=True, text=True).stdout
        mount = Path("/Volumes") / name
        self.addCleanup(subprocess.run, ["hdiutil", "detach", "-force", str(mount)], capture_output=True)
        # "/dev/disk15s1  Apple_HFS  /Volumes/Cartouche E2E eca7a048"
        found = re.search(rf"^/dev/(disk\d+)s\d+\s+\S+\s+{re.escape(str(mount))}\s*$", attached, re.MULTILINE)
        self.assertIsNotNone(found, attached)
        return mount, found.group(1)

    def mounted(self, mount: Path) -> bool:
        return os.path.ismount(mount)

    def test_the_games_folder_that_fills_up_is_named(self):
        def case(mount: Path) -> None:
            games = mount / "Cartouche"
            games.mkdir()
            self.lantern()
            self.set_up(games=str(games))
            self.world.scenario(ipa_bytes={LANTERN: 40 << 20})
            status = self.app.finish(self.app.build())
            game = self.app.progress(LANTERN, status)
            self.assertEqual((game["state"], game["cause"]), ("skipped", "no_space"), game)
            self.assertRegex(game["error"], rf"^The disk “{mount.name}” is full \([\d.]+ GB left\)\. Free some room on it, then try again\.$")
            self.assertEqual([p.name for p in games.iterdir()], [])  # no half IPA left there

        self.on_a_disk(case)

    def test_a_build_folder_that_fills_up_is_named(self):
        def case(mount: Path) -> None:
            self.lantern()
            self.set_up(workspace=str(mount / "Builds"))
            self.world.scenario(ipa_bytes={LANTERN: 40 << 20})
            status = self.app.finish(self.app.build())
            game = self.app.progress(LANTERN, status)
            self.assertEqual((game["state"], game["cause"]), ("skipped", "no_space"), game)
            # The disk that filled up, not the Mac's, where nxnative's code is.
            self.assertRegex(game["error"], rf"^The disk “{mount.name}” is full \([\d.]+ GB left\)\. Free some room on it, then try again\.$")

        self.on_a_disk(case)

    def test_the_disk_and_the_log_are_read(self):
        """What OnADisk reads on this Mac: the disk image's BSD name, and what
        a process wrote in the log (logger here, simdiskimaged when it ejects)."""
        mount, disk = self.volume()
        self.assertTrue(self.mounted(mount))
        mounted = subprocess.run(["mount"], capture_output=True, text=True).stdout
        self.assertRegex(mounted, rf"(?m)^/dev/{disk}s\d+ on {re.escape(str(mount))} \(")
        since = time.time()
        marker = f"Cartouche E2E {uuid.uuid4().hex}"
        subprocess.run(["logger", marker], check=True)
        # On 29 December, a busy Mac of the CI had not a word of it 13 seconds later.
        said = ""
        for wait in self.log_waits:
            time.sleep(wait)
            said = logged_by("logger", since)
            if marker in said:
                break
        self.assertIn(marker, said)


if __name__ == "__main__":
    unittest.main()
