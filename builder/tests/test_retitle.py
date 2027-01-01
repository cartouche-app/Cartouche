"""A game whose title ID changes while its files stay (retitle.py): a NUP that
holds the Nintendo Switch 2 Edition of a Switch game, which nxnative builds
under the title ID of the edition's own program."""

import errno
import json
import os
import unittest
from unittest import mock

from cartouche_builder import batch, checks, config as configs, identify, macapps
from cartouche_builder.paths import Paths
from cartouche_builder.state import Attempt, Build, Record, now_iso

from support import MKW, WONDER, WONDER_2, commit, make_ipa, make_nsp, make_nup
from test_batch import BatchHome

SWITCH, SWITCH_2 = "Wonder", "Wonder for Switch 2"


class SwitchTwoEditions(BatchHome):
    def setUp(self):
        super().setUp()
        profiles = {WONDER: SWITCH, WONDER_2: SWITCH_2}
        commit(self.remote, "Wonder's profiles", {f"dm/games/{i}/game.tsv": f"# {name}\ntitle_id\t{i}\nname\t{name}\n" for i, name in profiles.items()})
        self.nup = self.sources / f"Wonder [{WONDER}].nup"
        os.environ["FAKE_PROGRAMS"] = json.dumps({self.nup.name: WONDER_2})

    def names(self) -> list[str]:
        return sorted(p.name for p in self.games.iterdir())

    def entry(self, plan, title_id: str):
        return next(e for e in plan.entries if e.title_id == title_id)

    def kept(self) -> dict[str, Record]:
        return batch.context().store.all()

    def known_before(self) -> batch.Context:
        """What an earlier version kept of the game, its file's name saying
        the Switch game's title ID: its IPA, its icon and the log of its
        file's check under it, its Mac app refused for the one it has."""
        make_nup(self.nup, [(WONDER, 0), (WONDER_2, 0)])
        ctx = batch.context()
        game = next(e.game for e in batch.survey(ctx).entries if e.game.source == self.nup)
        made = {"commit": ctx.engine.head()[:12], "fingerprint": game.fingerprint()}
        ctx.store.save(Record(
            title_id=WONDER,
            build=Build(built_at=now_iso(), ipa=f"{SWITCH} [{WONDER}].ipa", engine=ctx.source_key, **made),
            mac_attempt=Attempt(at=now_iso(), result="failed", error="nxnative ended without a Mac app", cause="no_app", **made),
        ))
        make_ipa(self.games / f"{SWITCH} [{WONDER}].ipa", {"DMTitleID": WONDER_2, "DMCommit": made["commit"], "CFBundleName": SWITCH_2})
        for path in (ctx.paths.icons / f"{WONDER}.jpg", ctx.paths.logs / "checks" / f"{WONDER}.log", checks.log_of(ctx.paths, WONDER, self.nup)):
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(WONDER)
        return ctx

    def test_its_mac_app_goes_by_the_program_it_was_made_of(self, app: str = f"{SWITCH_2}.app"):
        # Its file's name and table say the Switch game's title ID: the code
        # in it, which nxnative reads, is the edition's.
        make_nup(self.nup, [(WONDER, 0)])
        _, summary = self.run_due(only={WONDER})
        self.assertEqual((summary.failed, summary.mac_failed), ([], []))
        self.assertEqual(self.names(), [f"{SWITCH} [{WONDER}].ipa", app])
        # From then on it goes by that one, with what was built of it, and
        # nothing is built again.
        entry = self.entry(batch.survey(batch.context()), WONDER_2)
        self.assertEqual((entry.reasons, entry.mac_reason), (["up_to_date"], "up_to_date"))
        self.assertEqual((entry.ipa, entry.mac_app), (self.games / f"{SWITCH} [{WONDER}].ipa", self.games / app))
        self.assertEqual(list(self.kept()), [WONDER_2])

    def test_so_does_the_one_kept_in_one_file(self):
        with mock.patch.dict(os.environ, {macapps.PACKED_ENV: "1"}):
            self.test_its_mac_app_goes_by_the_program_it_was_made_of(f"{SWITCH_2} [{WONDER_2}].app.zip")

    def test_what_was_kept_of_it_follows(self):
        ctx = self.known_before()
        self.settings(only=[MKW, WONDER], skip=[WONDER], skip_ios=[WONDER], skip_mac=[MKW], aliases={WONDER: ["smbw"]})
        entry = self.entry(batch.survey(batch.context()), WONDER_2)
        self.assertEqual((entry.record.build.ipa, entry.record.mac_attempt), (f"{SWITCH} [{WONDER}].ipa", None))
        self.assertEqual((list(self.kept()), self.kept()[WONDER_2].title_id), ([WONDER_2], WONDER_2))
        config = configs.load(Paths.default())
        self.assertEqual((config.only, config.skip, config.skip_ios, config.skip_mac), ([WONDER, WONDER_2, MKW], [WONDER, WONDER_2], [WONDER, WONDER_2], [MKW]))
        self.assertEqual(config.aliases, {WONDER: ["smbw"], WONDER_2: ["smbw"]})
        self.assertEqual([p.name for p in ctx.paths.icons.iterdir()], [f"{WONDER_2}.jpg"])
        # Its file's log, and the one an earlier version named after the game.
        self.assertEqual(checks.logs_of(ctx.paths, WONDER), [])
        self.assertEqual(checks.logs_of(ctx.paths, WONDER_2), [checks.log_of(ctx.paths, WONDER_2, self.nup), ctx.paths.logs / "checks" / f"{WONDER_2}.log"])

    def test_its_mac_app_alone_is_built(self):
        # Refused by the earlier version once built, at this same commit.
        self.known_before()
        _, summary = self.run_due(only={WONDER_2})
        self.assertEqual(([e.title_id for e, _ in summary.built], [e.title_id for e, _ in summary.mac_built], summary.mac_failed), ([], [WONDER_2], []))
        self.assertEqual(self.names(), [f"{SWITCH} [{WONDER}].ipa", f"{SWITCH_2}.app"])

    def test_a_game_that_never_built_keeps_its_failure(self):
        ctx = self.known_before()
        failed = self.kept()[WONDER]
        failed.build, failed.mac_attempt = None, None
        failed.attempt = Attempt(commit=ctx.engine.head()[:12], at=now_iso(), result="failed", error="the build failed", fingerprint=self.entry(batch.survey(ctx, trust=True), WONDER_2).game.fingerprint())
        ctx.store.save(failed)
        for ipa in self.games.iterdir():
            ipa.unlink()
        entry = self.entry(batch.survey(batch.context()), WONDER_2)
        self.assertEqual((entry.build, entry.reasons), (False, ["failed_here"]))

    def test_beside_the_switch_game_each_has_its_ipa(self):
        # The Switch game's packages, which an earlier version left aside as
        # the same game's: they are built, and take the edition's IPA's name.
        self.known_before()
        packages = self.sources / "Wonder"
        make_nsp(packages / f"Wonder [{WONDER}][v0].nsp", [("x.nca", b"")])
        _, summary = self.run_due(only={WONDER, WONDER_2})
        self.assertEqual((summary.failed, summary.mac_failed), ([], []))
        self.assertEqual(self.names(), [f"{SWITCH} [{WONDER}].ipa", f"{SWITCH} [{WONDER_2}].ipa", f"{SWITCH_2}.app", f"{SWITCH}.app"])
        kept = self.kept()
        self.assertEqual({i: (kept[i].build.ipa, kept[i].mac.app) for i in (WONDER, WONDER_2)},
                         {WONDER: (f"{SWITCH} [{WONDER}].ipa", f"{SWITCH}.app"), WONDER_2: (f"{SWITCH} [{WONDER_2}].ipa", f"{SWITCH_2}.app")})
        entries = {e.title_id: e.reasons for e in batch.survey(batch.context()).entries}
        self.assertEqual((entries[WONDER], entries[WONDER_2]), (["up_to_date"], ["up_to_date"]))

    def test_what_was_kept_of_other_files_stays(self):
        # The Switch game's packages were built, and are gone from the library.
        ctx = self.known_before()
        record = self.kept()[WONDER]
        record.build.fingerprint = record.mac_attempt.fingerprint = "of the packages"
        ctx.store.save(record)
        self.assertEqual(self.entry(batch.survey(batch.context()), WONDER_2).record.build, None)
        self.assertEqual(list(self.kept()), [WONDER])

    def test_built_under_its_old_id_again(self):
        # What nxnative named it is forgotten (the cache of the files read),
        # and a newer version of the game is built by its file's name: it is
        # not built once more for what was kept of the version before.
        make_nup(self.nup, [(WONDER, 0)])
        self.run_due(only={WONDER})
        batch.survey(batch.context())
        self.assertEqual(list(self.kept()), [WONDER_2])
        batch.context().paths.identified.unlink()
        make_nup(self.nup, [(WONDER, 0), ("010015100B514800", 1)])
        self.run_due(only={WONDER})
        entry = self.entry(batch.survey(batch.context()), WONDER_2)
        self.assertEqual((entry.reasons, entry.mac_reason, list(self.kept())), (["up_to_date"], "up_to_date", [WONDER_2]))
        self.assertEqual(self.names(), [f"{SWITCH} [{WONDER}].ipa", f"{SWITCH_2}.app"])  # each in place of the one before

    def test_a_full_disk_leaves_it_for_the_next_look(self):
        self.known_before()
        self.settings(skip_mac=[WONDER])
        full = OSError(errno.ENOSPC, os.strerror(errno.ENOSPC))
        for write in ("cartouche_builder.config.save", "cartouche_builder.state.Store.save"):
            with mock.patch(write, side_effect=full):
                self.entry(batch.survey(batch.context()), WONDER_2)
            self.assertEqual(list(self.kept()), [WONDER])
        self.entry(batch.survey(batch.context()), WONDER_2)
        self.assertEqual((list(self.kept()), configs.load(Paths.default()).skip_mac), ([WONDER_2], [WONDER, WONDER_2]))

    def test_nothing_moves_while_a_batch_runs(self):
        self.known_before()
        batch.survey(batch.context(), trust=True)
        self.assertEqual(list(self.kept()), [WONDER])

    def test_a_file_named_after_another_game(self):
        # nxnative builds the game it finds, not the one its name says: its
        # app is not that game's, as before.
        wrong = make_nup(self.sources / f"Odyssey 2 [{WONDER}].nup", [(WONDER, 0)])
        os.environ["FAKE_PROGRAMS"] = json.dumps({wrong.name: MKW})
        _, summary = self.run_due(only={WONDER})
        self.assertEqual([e.title_id for e, _, _ in summary.mac_failed], [WONDER])
        self.assertEqual(identify.Reader(cache=batch.context().paths.identified).built_as(WONDER), WONDER)


if __name__ == "__main__":
    unittest.main()
