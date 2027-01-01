"""nxnative's refusals of the player's keys and files: prod.keys older than the
game or not the console's, a package without its ticket, an update without
its game, a version of the game nxnative does not build, a package cut short.

nxnative says each in English, in a sentence that names its options, a key
or a folder of the builder's, and Cartouche showed it as it was: from 23 to
27 December 2026, 45 builds ended so on 8 Macs as nxnative read their games'
packages, and the measurements said "nxnative" for each. causes.py names
each one, and says what to do in the player's language; a game refused for
its keys is due again once they change (planner.keys_print).

The sentences are nxnative's own (seedds/nxnative 26a80504, 27 December
2026): scripts/build_ipa_from_nsp.py, scripts/pack_nup.py,
scripts/pack_dump.py and dm/tools/nx_extract/Program.cs, the last one's in
LibHac's words when it is LibHac that stops.
"""

from __future__ import annotations

import json
import re
import shutil
import unittest
from pathlib import Path

from cartouche_builder import causes, i18n
from cartouche_builder.build import Result
from cartouche_builder.crashing import Crashing, Span
from cartouche_builder.i18n import t
from cartouche_builder.planner import fingerprint, keys_print
from cartouche_builder.state import attempt_now

from support import MKW, ODYSSEY, commit, make_nsp
from test_end_to_end import EndToEnd
from test_engine_planner import NAMES as PROFILES, PlanHome
from world import DRIFT, LANTERN, NAMES, update_id

GAME = "Mario Kart World [0100152000022000][v0].nsp"
UPDATE = "Mario Kart World [0100152000022800][v131072].nsp"
FOLDER = "/builds/links/0100152000022000"
HEADER = "Unable to decrypt NCA header. The file is not an NCA file or the header key is incorrect"
CUT = f"{GAME}: PFS0 entry 3 lies outside the package payload (offset 65536, size 5368709120, available 1048576); copy or download the complete package again"
NONE_READ = f"no game package with a readable content meta in {FOLDER}"
NO_BASE = f"no base game NSP found in {FOLDER} (title ID 0100152000022000)"
ARM32 = ("is a 32-bit ARM program (main.npdm: the 64-bit instruction flag is clear): Apple silicon cannot run 32-bit ARM code, "
         "and this repository runs a game's own AArch64 code, so it cannot be ported")


def unread(name: str, why: str) -> str:
    return f"[RED] skipping {name}: its content meta could not be read: {why}"


class Refusals(unittest.TestCase):
    """Each sentence of nxnative's: its cause, and the player's words."""

    def setUp(self):
        i18n.set_language("en")
        self.addCleanup(i18n.set_language, "en")

    def refused(self, *said: str, left_out: tuple[str, ...] = (), tail: str = "", stage: str = "read game files") -> tuple[str, str]:
        result = Result(code=1, ok=False, stage=stage, said=list(said), left_out=list(left_out), tail=tail)
        cause = causes.of_build(result)
        return cause, causes.words(cause, causes.told(result))

    def test_keys_older_than_the_game(self):
        said = (f"{UPDATE} (and 1 more files): prod.keys has no key_area_key_application_14 (master key 14, which came with firmware 21.0.0): the keys are "
                "older than the game; dump prod.keys again from a console on firmware 21.0.0 or later")
        cause, words = self.refused(said)
        self.assertEqual(cause, "old_keys")
        self.assertEqual(words, f"Your prod.keys are older than this game: {UPDATE} needs the keys of firmware 21.0.0 or later. Dump prod.keys again from a "
                                "console on that firmware, choose the new file in Settings › Folders, then build the game again.")
        i18n.set_language("fr")
        self.assertEqual(self.refused(said)[1], f"Vos prod.keys sont plus anciennes que ce jeu : {UPDATE} demande les clés du firmware 21.0.0 ou plus récent. "
                                                "Refaites prod.keys depuis une console à ce firmware, choisissez le nouveau fichier dans Réglages › Dossiers, "
                                                "puis relancez la construction.")
        i18n.set_language("en")
        # A game's own key, a single package, a firmware nxnative does not know yet.
        self.assertEqual(self.refused(f"{GAME}: prod.keys has no titlekek_12 (master key 12, which came with firmware 19.0.0): the keys are older than the game; "
                                      "dump prod.keys again from a console on firmware 19.0.0 or later"),
                         ("old_keys", t("cause.old_keys", file=GAME, firmware="19.0.0")))
        self.assertEqual(self.refused(f"{GAME}: prod.keys has no titlekek_15 (master key 15, which came with a firmware after 21.0.0): the keys are older than "
                                      "the game; dump prod.keys again from a console on a firmware after 21.0.0"),
                         ("old_keys", t("cause.old_keys_newer")))
        # As it extracts the game, in the last lines of nx_extract's log.
        tail = (f"---- last lines of /builds/logs/extract_v0.log ----\n[RED] {GAME}: prod.keys has no key_area_key_application_13 (master key 13, which came with "
                "firmware 20.0.0): the keys are older than the game; dump prod.keys again from a console on firmware 20.0.0 or later")
        self.assertEqual(self.refused("nx_extract exit code 6 (full output: /builds/logs/extract_v0.log)", tail=tail, stage="extract v0"),
                         ("old_keys", t("cause.old_keys", file=GAME, firmware="20.0.0")))

    def test_keys_that_are_not_the_consoles(self):
        # No package is read: LibHac opens none of their heads.
        cause, words = self.refused(NONE_READ, left_out=(unread(GAME, HEADER), unread(UPDATE, HEADER)))
        self.assertEqual((cause, words), ("wrong_keys", t("cause.wrong_keys")))
        self.assertTrue(words.startswith("Your prod.keys do not open this game's files: "), words)
        # Another package was, with the same keys: this one is damaged.
        self.assertEqual(self.refused(NO_BASE, left_out=(unread(GAME, HEADER),)), ("damaged", t("cause.damaged", part=f" ({GAME})")))

    def test_a_package_without_its_ticket(self):
        said = f"{UPDATE}: no title key for rights ID 0100152000022800000000000000000b: the package has no common ticket for it"
        self.assertEqual(self.refused(said), ("no_ticket", t("cause.no_ticket", file=UPDATE)))
        self.assertTrue(self.refused(said)[1].startswith(f"{UPDATE} has no ticket that opens it: "))
        self.assertEqual(self.refused(said.replace(".nsp:", ".nsp (and 2 more files):"))[1], t("cause.no_ticket", file=UPDATE))

    def test_an_update_or_dlc_without_the_game(self):
        self.assertEqual(self.refused(NO_BASE), ("no_base", t("cause.no_base")))
        # Of a NUP, as nxnative said it up to 27 December 2026, and since.
        for advice in ("pack the base game and its update into one NUP", "add the NUP with the base game"):
            nup = f"/dumps/Ocarina of Time.nup: no base game: {advice}, or use updates marked standalone_update with complete exefs/ and romfs/"
            self.assertEqual(self.refused(nup), ("no_base", t("cause.no_base")), advice)
        changes = "An update.nup (update 65536): its romfs/ holds only what changed since the version below it: add the NUP with that version"
        self.assertEqual(self.refused(changes), ("no_base", t("cause.no_base")))
        # What it says of a NUP whose update is the whole game is no refusal.
        self.assertEqual(self.refused("no base game in this NUP: its update is taken as the whole game", "KeyError: 'icon'")[0], "nxnative")

    def test_packages_it_cannot_read(self):
        # Cut short, empty, or no package at all, the file is named.
        self.assertEqual(self.refused(NO_BASE, left_out=(unread(GAME, CUT),)), ("damaged", t("cause.damaged", part=f" ({GAME})")))
        self.assertEqual(self.refused(NO_BASE, left_out=(f"skipping an empty file: {GAME}",)), ("damaged", t("cause.damaged", part=f" ({GAME})")))
        self.assertEqual(self.refused(NONE_READ, left_out=(f"skipping {GAME}: neither an NSP (PFS0) nor an XCI (HEAD at 0x100)",)),
                         ("damaged", t("cause.damaged", part=f" ({GAME})")))
        # A long name keeps its game and what it is.
        long = "A Game With A Very Long Name And Its Subtitle, The Complete Edition [0100152000022000][v0].nsp"
        words = self.refused(NO_BASE, left_out=(f"skipping an empty file: {long}",))[1]
        self.assertIn(" (A Game With A Very Long Name And Its…[0100152000022000][v0].nsp): ", words)
        self.assertEqual(causes._short("x" * 70), "x" * 63 + "…")
        self.assertEqual(causes._short("x" * 60 + ".nsp " + "[" + "y" * 60 + "].nsp"), "x" * 31 + "…" + "y" * 27 + "].nsp")

    def test_a_package_that_fails_its_hashes_as_it_is_extracted(self):
        log = "/builds/logs/extract_v131072.log"
        stopped = f"nx_extract exit code 3 (full output: {log})"
        tail = (f"---- last lines of {log} ----\n[RED] hash check failed: /romfs/Course/lap.bin\n[RED] the NSP is damaged: 3 files fail the NCA's hash check "
                "(an incomplete copy or a broken download); copy or download it again, or pass --allow-damaged to write them as read")
        self.assertEqual(self.refused(stopped, tail=tail, stage="extract v131072"), ("damaged", t("cause.damaged", part="")))
        cut = f"---- last lines of {log} ----\n[RED] the NSP is damaged: {UPDATE}: truncated PFS0 header; copy or download the complete package again"
        self.assertEqual(self.refused(stopped, tail=cut, stage="extract v131072"), ("damaged", t("cause.damaged", part=f" ({UPDATE})")))
        # Another tool's failure after a step nxnative went on without.
        self.assertEqual(self.refused("arm32_xlate exit code 1 on main (full output: /builds/logs/xlate.log)", tail=tail, stage="rewrite")[0], "nxnative")

    def test_files_that_hold_no_game_or_several(self):
        delta = f"[RED] skipping {UPDATE}: no base game, update or DLC content meta (Delta)"
        self.assertEqual(self.refused(NONE_READ, left_out=(delta,)), ("no_game", t("cause.no_game")))
        dump = ("/dumps/Mario Kart World: no base/exefs/main.npdm with a RomFS in base/ or updates/<version>/, nor exefs/main.npdm and romfs in the folder or in "
                "updates/<version>/")
        self.assertEqual(self.refused(dump), ("no_game", t("cause.no_game")))
        for said in (f"more than one game in the folder: 0100152000022000, 0400C3F00006E000; keep one game per folder, or name the one to pack with --title-id / "
                     "TITLE_ID (a cartridge dump that holds two games)",
                     "more than one NUP in /dumps/Mario Kart World: a.nup, b.nup",
                     "/dumps/both.nup: packages of different applications: 0100152000022000, 0400C3F00006E000"):
            self.assertEqual(self.refused(said), ("several_games", t("cause.several_games")), said)

    def test_a_version_nxnative_does_not_build(self):
        # Mario Kart 8 Deluxe before its update 4.0.0: 41 builds on 18 Macs,
        # from 18 November to 27 December 2026.
        deluxe = f"Mario Kart 8 Deluxe v0 (1.0.0) {ARM32}"
        registers = "; game profile 0100152000022000 registers v1441792 4.0.0, v1507328 4.0.1: pack one of those versions (-p / PACKAGE) with its update in the folder"
        cause, words = self.refused(deluxe + registers, stage="check v0 files")
        self.assertEqual((cause, words), ("needs_update", "nxnative builds this game only with its update 4.0.1, which your dumps do not have. Add that update to "
                                                          "your dumps folder, then build the game again."))
        # Its newest, whatever their order; the one version, a version without a name.
        one = "; game profile 0100152000022000 registers {}: pack that version (-p / PACKAGE) with its update in the folder"
        for registered, version in (("v1507328 4.0.1, v1441792 4.0.0", " 4.0.1"), ("v65536 1.1.0", " 1.1.0"), ("v0 1.0.0, v65536 1.1.0", " 1.1.0")):
            self.assertEqual(self.refused(deluxe + one.format(registered)), ("needs_update", t("cause.needs_update", version=version)), registered)
        # No other version, or no profile: there is nothing to add.
        for said in (deluxe, deluxe + one.format("v0 1.0.0"), f"New Super Mario Bros. U Deluxe (0100EA80032EA000) {ARM32}"):
            self.assertEqual(self.refused(said, stage="survey: code modules"), ("bits", t("cause.bits")), said)

    def test_a_game_read_only_with_its_update(self):
        self.assertEqual(self.refused("no NSP for update v196608 (the game profile needs these versions: v0, v196608)", stage="pick versions"),
                         ("needs_update", t("cause.needs_update", version=" v196608")))
        log = "/builds/logs/extract_v0.log"
        for why in ("the base game's program is sparse: it can be read only with its update NSP",
                    "a sparse HtmlDocument NCA of the base game (16384 bytes) has no update patch to read it through: its pages are missing; pack the base game with its "
                    "update NSP"):
            self.assertEqual(self.refused(f"nx_extract exit code 4 (full output: {log})", tail=f"---- last lines of {log} ----\n[RED] {why}", stage="extract v0"),
                             ("needs_update", t("cause.needs_update", version="")), why)

    def test_the_rest_keeps_nxnatives_words(self):
        for said in ("the packages' content metas could not be read (nx_extract exit code 134 (full output: /tmp/title_probe_x/logs/contents.log)):\nAborted",
                     "tools not found: zstd (brew install zstd)",
                     f"no game 0400C3F00006E000 (--title-id / TITLE_ID) in {FOLDER}, which holds 0100152000022000"):
            self.assertEqual(self.refused(said), ("nxnative", None), said)
        # Why it left a file out is nothing to say of a build that stopped elsewhere.
        self.assertEqual(self.refused("tools not found: zstd (brew install zstd)", left_out=(unread(UPDATE, HEADER),)), ("nxnative", None))

    def test_a_result_of_an_older_builder_has_no_file_left_out(self):
        self.assertEqual(self.refused(NONE_READ), ("no_game", t("cause.no_game")))


class Named(unittest.TestCase):
    """The names of the causes, which others read: causes.py's, as its
    first lines list them."""

    REPO = Path(__file__).resolve().parents[2]
    NAMES = set(re.findall(r"^  ([a-z_]+)  ", causes.__doc__, re.MULTILINE))

    def test_each_has_its_words_on_the_projects_dashboard(self):
        page = (self.REPO / "telemetry" / "dashboard" / "blocks.page.js").read_text(encoding="utf-8")
        labels = page.split("const BUILD_CAUSES = {", 1)[1].split("};", 1)[0]
        self.assertEqual(self.NAMES - set(re.findall(r"([a-z_]+): \"", labels)), set())

    def test_the_app_knows_those_of_the_players_keys_and_files_by_the_same_names(self):
        source = (self.REPO / "builder" / "mac" / "Sources" / "BuilderKit" / "Refusals.swift").read_text(encoding="utf-8")
        listed = {name for line in re.findall(r"\[(\"[^]]+)\]\.contains\(cause", source) for name in re.findall(r"\"([a-z_]+)\"", line)}
        self.assertEqual(listed, {"keys", "old_keys", "wrong_keys", "damaged", "no_ticket", "no_base", "needs_update", "bits", "several_games", "no_game"})
        self.assertEqual(listed - self.NAMES, set())


class HeldForTheKeys(PlanHome):
    """A game nxnative refused waits for the player's keys to change too, as
    it waits for its files and for nxnative's next commit."""

    def setUp(self):
        super().setUp()
        shutil.rmtree(self.sources / PROFILES[MKW])
        make_nsp(self.sources / PROFILES[MKW] / f"{PROFILES[MKW]} [{MKW}][v0].nsp", [("a.nca", b"nca")])
        self.keys = self.tmp / "prod.keys"
        self.keys.write_text("header_key = 00\n")
        self.config.keys = str(self.keys)

    def refused(self, keys: str) -> None:
        game = self.make_plan()[MKW].game
        self.assertTrue(game.needs_keys)
        self.store.failed(MKW, attempt_now(self.engine.head()[:12], "failed", "no keys", fingerprint(game), "", "/log", "old_keys", keys))

    def test_until_prod_keys_change(self):
        game = self.make_plan()[MKW].game
        tried = keys_print(self.config, game)
        self.assertRegex(tried, r"^[0-9a-f]{24}$")
        self.refused(tried)
        held = self.make_plan()[MKW]
        self.assertEqual((held.reasons, held.detail), (["failed_here"], t("plan.failed_here_keys", error="no keys")))
        # Dumped again in their place, or chosen elsewhere.
        self.keys.write_text("header_key = 00\nmaster_key_14 = 00\n")
        self.assertTrue(self.make_plan()[MKW].build)
        self.refused(keys_print(self.config, game))
        self.assertFalse(self.make_plan()[MKW].build)
        other = self.tmp / "other" / "prod.keys"
        other.parent.mkdir()
        shutil.copy2(self.keys, other)
        self.config.keys = str(other)
        self.assertTrue(self.make_plan()[MKW].build)

    def test_an_attempt_that_says_no_keys_waits_as_before(self):
        # An older builder's, whose state.json says none.
        self.refused("")
        self.keys.write_text("header_key = 00\nmaster_key_14 = 00\n")
        held = self.make_plan()[MKW]
        self.assertEqual((held.reasons, held.detail), (["failed_here"], t("plan.failed_here", error="no keys")))

    def test_its_app_for_this_mac_as_its_ipa(self):
        self.config.mac = True
        self.built_now(MKW)
        game = self.make_plan()[MKW].game
        self.store.mac_failed(MKW, attempt_now(self.engine.head()[:12], "failed", "no keys", fingerprint(game), "", "/log", "old_keys",
                                               keys_print(self.config, game)))
        held = self.make_plan()[MKW]
        self.assertEqual((held.build, held.mac_reason, held.mac_detail), (False, "failed_here", t("plan.mac_failed_here_keys", error="no keys")))
        self.keys.write_text("header_key = 00\nmaster_key_14 = 00\n")
        self.assertEqual(self.make_plan()[MKW].reasons, ["mac_new"])

    def test_from_the_older_commit_that_runs_a_game_too(self):
        # The newest commit crashes the game as it starts (crashing.py): it
        # was refused as it was built from the last one known to run it.
        good = self.engine.head()
        since = commit(self.remote, "Pools again", {"dm/pools.c": "x"})
        self.engine.update()
        crashing = Crashing(self.engine, {MKW: [Span(since, None, {"nxnative": good})]})
        game = self.make_plan()[MKW].game

        def attempt():
            return attempt_now(good[:12], "failed", "no keys", fingerprint(game), "", "/log", "old_keys", keys_print(self.config, game))

        self.built_now(MKW, commit_sha=since)
        self.store.failed(MKW, attempt())
        held = self.make_plan(crashing=crashing)[MKW]
        self.assertEqual((held.build, held.detail), (False, t("plan.failed_here_keys", error="no keys")))
        self.keys.write_text("header_key = 00\nmaster_key_14 = 00\n")
        again = self.make_plan(crashing=crashing)[MKW]
        self.assertEqual((again.build, again.reasons, again.older), (True, ["crashing"], good))
        # Its app for this Mac alone, its IPA built since.
        self.config.mac = True
        self.built_now(MKW, commit_sha=good)
        self.store.mac_failed(MKW, attempt())
        held = self.make_plan(crashing=crashing)[MKW]
        self.assertEqual((held.build, held.mac_reason, held.mac_detail), (False, "failed_here", t("plan.mac_failed_here_keys", error="no keys")))
        self.keys.write_text("header_key = 00\nmaster_key_14 = 00\nmaster_key_15 = 00\n")
        again = self.make_plan(crashing=crashing)[MKW]
        self.assertEqual((again.build, again.reasons, again.older), (True, ["mac_new"], good))

    def test_a_game_that_needs_no_keys_has_no_mark_of_them(self):
        self.assertEqual(keys_print(self.config, self.make_plan()[ODYSSEY].game), "")
        game = self.make_plan()[MKW].game
        self.keys.unlink()
        self.assertEqual(keys_print(self.config, game), "")
        self.config.keys = ""
        self.assertEqual(keys_print(self.config, game), "")


class RefusedFiles(EndToEnd):
    """The same, as a player meets them: from the app's button to its card."""

    def refused(self, status: dict, title_id: str, cause: str, words: str, stage: str = "read game files") -> dict:
        game = self.app.progress(title_id, status)
        self.assertEqual((game["state"], game["cause"], game["stage"], game["error"]), ("failed", cause, stage, words), json.dumps(game, indent=1))
        # The library's card says the same, and why by its name.
        library = self.app.game(title_id)
        self.assertEqual((library["state"], library["reasons"]), ("failed", ["failed_here"]))
        self.assertEqual((library["attempt"]["cause"], library["attempt"]["error"]), (cause, words))
        # Not built again from the same keys and the same files.
        self.assertEqual(self.app.finish(self.app.build())["games"], [])
        return game

    def log(self, title_id: str) -> str:
        return sorted((self.world.home / "logs" / title_id).glob("*.log"))[-1].read_text()

    def test_keys_older_than_a_game_and_the_ones_that_open_it(self):
        base = self.lantern()[0].name
        self.drift()
        self.set_up()
        self.world.scenario(old_keys=[LANTERN])
        status = self.app.finish(self.app.build())
        self.assertEqual(self.app.progress(DRIFT, status)["state"], "built")
        self.refused(status, LANTERN, "old_keys", t("cause.old_keys", file=base, firmware="21.0.0"))
        # nxnative's own words stay in the game's log.
        self.assertIn("prod.keys has no key_area_key_application_14 (master key 14, which came with firmware 21.0.0)", self.log(LANTERN))
        # Dumped again from a console up to date: the game is due, alone.
        with self.world.keys.open("a") as keys:
            keys.write(f"key_area_key_application_14 = {'14' * 16}\n")
        game = self.app.game(LANTERN)
        self.assertEqual((game["state"], game["due"]), ("due", True))
        self.assertEqual(self.app.game(DRIFT)["state"], "up_to_date")
        self.built(self.app.finish(self.app.build()), LANTERN)

    def test_keys_that_are_not_the_consoles_then_the_right_ones(self):
        self.lantern()
        self.set_up()
        other = self.world.user / "Downloads" / "prod.keys"
        other.parent.mkdir()
        other.write_text(f"master_key_00 = {'00' * 16}\nheader_key = {'5A' * 32}\n")
        self.app.api("config", "--set", json.dumps({"keys": str(other)}))
        self.refused(self.app.finish(self.app.build()), LANTERN, "wrong_keys", t("cause.wrong_keys"))
        self.app.api("config", "--set", json.dumps({"keys": str(self.world.keys)}))
        self.built(self.app.finish(self.app.build()), LANTERN)

    def test_a_package_without_its_ticket(self):
        base = self.lantern()[0].name
        self.set_up()
        self.world.scenario(no_ticket=[LANTERN])
        self.refused(self.app.finish(self.app.build()), LANTERN, "no_ticket", t("cause.no_ticket", file=base))

    def test_an_update_without_its_game_then_the_game(self):
        base = self.lantern()[0]
        aside = shutil.move(base, self.world.user / base.name)
        self.set_up()
        self.refused(self.app.finish(self.app.build()), LANTERN, "no_base", t("cause.no_base"))
        shutil.move(aside, base)
        self.built(self.app.finish(self.app.build()), LANTERN)

    def test_a_package_cut_short_is_named_and_a_whole_copy_builds(self):
        base = self.lantern()[0]
        whole = base.read_bytes()
        base.write_bytes(whole[:-512])
        self.set_up()
        self.refused(self.app.finish(self.app.build()), LANTERN, "damaged", t("cause.damaged", part=f" ({base.name})"))
        self.assertIn(f"[RED] skipping {base.name}: its content meta could not be read: {base.name}: PFS0 entry ", self.log(LANTERN))
        base.write_bytes(whole)
        self.built(self.app.finish(self.app.build()), LANTERN)

    def test_a_32_bit_version_then_the_update_nxnative_builds(self):
        """Mario Kart 8 Deluxe without its update, as 18 Macs had it."""
        update = self.lantern()[1]
        self.assertIn(update_id(LANTERN), update.name)
        aside = shutil.move(update, self.world.user / update.name)
        self.drift()
        self.set_up()
        self.world.scenario(arm32={LANTERN: "v65536 1.1.0", DRIFT: True})
        status = self.app.finish(self.app.build())
        self.refused(status, LANTERN, "needs_update", t("cause.needs_update", version=" 1.1.0"), stage="check v0 files")
        self.assertEqual((self.app.progress(DRIFT, status)["cause"], self.app.progress(DRIFT, status)["error"]), ("bits", t("cause.bits")))
        shutil.move(aside, update)
        self.built(self.app.finish(self.app.build()), LANTERN)
        self.assertEqual(self.world.inside(LANTERN)["info"]["CFBundleVersion"], "65536")
        self.assertIn(NAMES[LANTERN], self.world.inside(LANTERN)["info"]["CFBundleName"])


if __name__ == "__main__":
    unittest.main()
