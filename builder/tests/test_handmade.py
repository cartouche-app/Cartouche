"""The builds a player makes with nxnative's own commands, in Terminal, as the
builder takes them in (handmade.py, decision 209): found beside the game's
files, counted as its build, copied into the games folder in the background
as the builder puts its own there, and never touched; the newest build wins,
whoever made it. End to end, as test_end_to_end.py: the engine's commands
run as the Mac app runs them, nxnative the simulated one (world.py)."""

from __future__ import annotations

import os
import sys
import time
from pathlib import Path
from unittest import mock

from cartouche_builder import handmade
from cartouche_builder.i18n import t
from cartouche_builder.paths import Paths

from support import Home, make_ipa
from test_end_to_end import EndToEnd, sha256, snapshot
from world import DRIFT, LANTERN, NAMES, STRAY, packages


class Finding(Home):
    def test_never_in_the_games_folder_whatever_link_leads_there(self):
        """The builder's own IPAs are no builds made by hand, wherever the
        sources lead to them. Each folder's links are followed once: a NAS
        was asked for them again for each game."""
        games, sources = self.tmp / "games", self.tmp / "sources"
        folders = [sources / "Lantern", games / "Lantern", sources / "Linked"]
        for folder in folders[:2]:
            make_ipa(folder / "Lantern.ipa", {"DMTitleID": LANTERN, "DMCommit": "0123456789ab"})
        folders[2].symlink_to(games / "Lantern")
        links = self.tmp / "links"
        links.symlink_to(games)
        with mock.patch.object(Path, "resolve", autospec=True, side_effect=Path.resolve) as resolved:
            finder = handmade.Finder([links, links, None, self.tmp / "Applications"])
            found = [bool(finder.find(folder, LANTERN)) for folder in folders + folders]
        self.assertEqual(found, [True, False, False] * 2)
        self.assertEqual(resolved.call_count, 3 + 3)


class Handmade(EndToEnd):
    def lantern_folder(self) -> Path:
        return self.world.sources / f"{NAMES[LANTERN]} [{LANTERN}]"

    def taken_in(self, title_id: str, *what: str) -> dict:
        """The game once the take-in the library's look started copied WHAT
        ("ipa", "app") of it into the games folder, and ended."""
        paths = Paths(self.world.home)

        def done():
            game = self.app.game(title_id)
            made = game["handmade"] or {}
            if handmade.running(paths) or any((made.get(w) or {}).get("due") for w in what):
                return None
            return game

        return self.app.wait(f"{', '.join(what)} of {title_id} taken in", done, timeout=60, every=0.5)

    def test_a_game_built_with_nxnatives_commands_is_taken_in_as_it_is(self):
        """Built by the player in Terminal, its IPA and its Mac app beside its
        packages: no longer never built, nor built again; copied into the
        games folder, under the names Cartouche gives them, and its own files
        left as they were."""
        world = self.world
        self.lantern()
        self.set_up()
        folder = self.lantern_folder()
        world.by_hand(folder)
        world.by_hand(folder, "--platform", "mac-app")
        ipa, app = folder / "PaperLantern.ipa", folder / f"{NAMES[LANTERN]}.app"
        self.assertTrue(ipa.is_file() and app.is_dir() and (folder / f"{LANTERN}_build").is_dir())
        before = snapshot(folder)

        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["state"], game["reasons"], game["due"]), ("up_to_date", ["up_to_date"], False), game["detail"])
        self.assertEqual((game["build"]["origin"], game["build"]["source"], game["build"]["commit"]), ("handmade", str(ipa), world.nxnative.head[:12]))
        self.assertEqual(game["ipa"]["path"], str(ipa))
        self.assertEqual((game["mac"]["due"], game["mac"]["reason"], game["mac"]["build"]["origin"]), (False, "handmade", "handmade"))
        made = game["handmade"]
        self.assertEqual((made["ipa"]["path"], made["ipa"]["due"], made["app"]["path"], made["app"]["due"]), (str(ipa), True, str(app), True))

        game = self.taken_in(LANTERN, "ipa", "app")
        kept = world.games / f"{NAMES[LANTERN]} [{LANTERN}].ipa"
        self.assertEqual(world.ipa(LANTERN), kept)
        self.assertEqual(sha256(kept), sha256(ipa))
        self.assertEqual(world.mac_app(LANTERN), world.games / f"{NAMES[LANTERN]}.app")
        self.assertEqual({k: v[2] for k, v in snapshot(world.mac_app(LANTERN)).items()}, {k: v[2] for k, v in snapshot(app).items()})
        self.assertEqual(snapshot(folder), before)
        self.assertEqual(sorted(p.name for p in world.games.iterdir()), [kept.name, f"{NAMES[LANTERN]}.app"])
        # Its build as the library shows it now: the games folder's, made by nxnative's commands.
        self.assertEqual((game["state"], game["due"], game["ipa"]["path"], game["build"]["origin"], game["build"]["source"]),
                         ("up_to_date", False, str(kept), "handmade", str(ipa)))
        self.assertEqual((game["mac"]["app"]["present"], game["mac"]["reason"], game["mac"]["build"]["source"]), (True, "up_to_date", str(app)))
        self.assertEqual((game["handmade"]["ipa"]["due"], game["handmade"]["app"]["due"]), (False, False))
        # A batch has nothing of it to build.
        self.assertEqual(self.app.finish(self.app.build())["games"], [])
        # Its IPA gone from the games folder: the same one taken in again, never built.
        kept.unlink()
        self.assertEqual(self.app.game(LANTERN)["handmade"]["ipa"]["due"], True)
        self.taken_in(LANTERN, "ipa")
        self.assertEqual(sha256(kept), sha256(ipa))

    def test_the_newest_build_wins_whoever_made_it(self):
        """The builder's build, then the player's own, from a commit of
        theirs, taken in in its place; then nxnative's change, built by the
        builder, whose build is the newer one and wins again: the player's
        IPA, older, stays beside the game's files, never taken in again."""
        world = self.world
        self.lantern()
        self.set_up()
        folder = self.lantern_folder()
        self.built(self.app.finish(self.app.build()), LANTERN)
        builders = sha256(world.ipa(LANTERN))
        # Built by hand since, from a commit of the player's own: in its place.
        time.sleep(3)
        nxnative = world.nxnative
        nxnative.commit("Paper Lantern: the player's fix", {nxnative.profile_path(LANTERN): nxnative.profile_text(LANTERN, NAMES[LANTERN], resolution="900p")})
        world.by_hand(folder)
        world.by_hand(folder, "--platform", "mac-app")
        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["state"], game["build"]["origin"], game["build"]["commit"]), ("up_to_date", "handmade", world.nxnative.head[:12]), game["detail"])
        self.assertEqual((game["handmade"]["ipa"]["due"], game["handmade"]["app"]["due"]), (True, True))
        game = self.taken_in(LANTERN, "ipa", "app")
        self.assertNotEqual(sha256(world.ipa(LANTERN)), builders)
        self.assertEqual(sha256(world.ipa(LANTERN)), sha256(folder / "PaperLantern.ipa"))
        self.assertEqual(world.ipa(LANTERN).name, f"{NAMES[LANTERN]} [{LANTERN}].ipa")
        self.assertEqual((game["build"]["origin"], game["mac"]["build"]["origin"]), ("handmade", "handmade"))
        # nxnative changes it since: due, built by the builder, whose build wins again.
        world.nxnative.change_profile(LANTERN, NAMES[LANTERN])
        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["state"], game["reasons"]), ("due", ["profile"]))
        self.built(self.app.finish(self.app.build(LANTERN)), LANTERN)
        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["state"], game["build"]["origin"], game["mac"]["build"]["origin"]), ("up_to_date", "builder", "builder"))
        self.assertEqual((game["handmade"]["ipa"]["due"], game["handmade"]["app"]["due"]), (False, False))
        self.assertFalse(handmade.running(Paths(world.home)))
        self.assertEqual(world.inside(LANTERN)["info"]["DMCommit"], world.nxnative.head[:12])

    def test_a_game_nxnative_has_no_profile_for_surveyed_and_built_by_hand(self):
        world = self.world
        folder = world.sources / f"Stray Comet [{STRAY}]"
        packages(folder, STRAY, "Stray Comet")
        self.set_up()
        world.by_hand(folder)
        game = self.app.game(STRAY, update=True)
        self.assertEqual((game["state"], game["detail"], game["build"]["origin"]), ("no_profile", t("plan.no_profile_handmade"), "handmade"))
        game = self.taken_in(STRAY, "ipa")
        self.assertEqual(game["state"], "no_profile")
        self.assertEqual(sha256(world.ipa(STRAY)), sha256(folder / "StrayComet.ipa"))

    def test_a_dump_built_by_hand_in_its_own_folder_is_the_same_dump(self):
        """nxnative writes its build folder, its IPA and its app in a dump's
        folder: no new files of the dump, which is not built again for them."""
        world = self.world
        self.drift()
        self.set_up()
        self.built(self.app.finish(self.app.build()), DRIFT)
        game = self.app.game(DRIFT)
        size = game["source_size"]
        time.sleep(3)
        world.by_hand(world.sources / NAMES[DRIFT])
        game = self.app.game(DRIFT)
        self.assertNotIn("source", game["reasons"])
        self.assertEqual(game["source_size"], size)
        self.assertEqual(game["build"]["origin"], "handmade")
        self.taken_in(DRIFT, "ipa")

    def test_kept_in_one_file_on_a_nas(self):
        world = self.world
        self.enterContext(mock.patch.dict(os.environ, {"CARTOUCHE_BUILDER_MAC_PACKED": "1"}))
        self.lantern()
        self.set_up(skip_ios=[LANTERN])
        folder = self.lantern_folder()
        world.by_hand(folder, "--platform", "mac-app")
        game = self.app.game(LANTERN, update=True)
        self.assertEqual((game["platforms"], game["state"], game["mac"]["build"]["origin"]), ({"ios": False, "mac": True}, "up_to_date", "handmade"))
        game = self.taken_in(LANTERN, "app")
        packed = world.games / f"{NAMES[LANTERN]} [{LANTERN}].app.zip"
        self.assertEqual(sorted(p.name for p in world.games.iterdir()), [packed.name])
        self.assertEqual((game["mac"]["library"]["path"], game["mac"]["packed"], game["mac"]["build"]["source"]),
                         (str(packed), True, str(folder / f"{NAMES[LANTERN]}.app")))
        self.assertEqual(game["mac"]["app"], None)

    def test_no_room_in_the_games_folder_is_said(self):
        """A copy that does not fit leaves the game as it is and says why; an
        APFS clone on the same volume of a Mac takes no room, and fits."""
        world = self.world
        self.lantern()
        self.set_up(min_free_gb=10000)
        world.by_hand(self.lantern_folder())
        if sys.platform == "darwin":
            self.taken_in(LANTERN, "ipa")
            self.assertIsNotNone(world.ipa(LANTERN))
            return
        self.app.library(update=True)
        game = self.app.wait("the take-in's note", lambda: (g := self.app.game(LANTERN))["handmade"]["ipa"]["last"] and g, timeout=60, every=0.5)
        last = game["handmade"]["ipa"]["last"]
        self.assertEqual((last["result"], game["handmade"]["ipa"]["due"]), ("no_room", True))
        self.assertGreater(last["needed"], last["free"])
        self.assertIsNone(world.ipa(LANTERN))
