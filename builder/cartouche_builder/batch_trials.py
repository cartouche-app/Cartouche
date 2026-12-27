"""A batch's trials (batch.py): a game built, alone, from an older commit of
nxnative's than the one the batch builds from, while the other games wait
(Runner._next), and nxnative's checkout moved there once no other game
builds. Three cases: the last commit that built on this Mac, after the
game's app did not build at the branch's newest commit, which the batch then
builds from, and the next batches too while the newest is that one; the
commits before changes of nxnative's splitter, one after the other until one
builds it, for a game whose shaders the newest commit splits otherwise than
its profile says (fallback.py); and the last commit a game is known to run
from, which the plan names when the newest crashes it as it starts
(crashing.py). The batch goes back to the newest after either of the last
two. Runner, in batch.py, takes these steps from Trials as its own."""

from __future__ import annotations

from dataclasses import dataclass
from typing import TYPE_CHECKING

from . import build as builds
from . import disks, fallback
from .engine import EngineError
from .i18n import t
from .planner import Entry

if TYPE_CHECKING:
    from .batch import _Stop


@dataclass
class _Trial:
    """A game built from an older commit (GOOD), alone, while the others wait
    (Runner._next): the last commit that built, after its app build failed at
    the branch's newest (BROKEN); or ("split") the commit before nxnative's
    splitter changed, after its split at BROKEN made other tables than its
    profile's; or ("crashing") the last commit it runs from, which BROKEN
    crashes as it starts. The others build from BROKEN again after these two."""

    broken: str
    good: str
    title_id: str
    state: str = "waiting"  # waiting (for the others to end), building, ended
    kind: str = "app_build"  # or "split", "crashing"


class Trials:
    """The steps of a batch's trials, which Runner (batch.py) takes as its
    own: they use its context, its events, its commits and the condition of
    its turns."""

    # ---- nxnative's newest commit, when it does not build (fallback.py) ----

    def _engine(self) -> dict:
        return {"head": self.commit, "latest": self.latest, "fallback": self.fallback}

    def _fall_back(self, title_id: str, stop: "_Stop") -> _Trial | None:
        """After TITLE_ID's app build failed at the branch's newest commit:
        the trial of the last commit that built on this Mac, once no other
        game builds and the checkout went to it. None when the batch builds
        from an older commit already, tried one, or knows none."""
        ctx = self.ctx
        with self._turns:
            if self._trial is not None or self._split is not None or self.commit != self.latest:
                return None
            try:
                good = fallback.good(ctx.engine, ctx.store, ctx.paths, self.commit)
            except (EngineError, OSError) as error:
                self.log(str(error))
                return None
            # One that crashes this game would build it, for nothing: the next
            # game whose app does not build tries it.
            if not good or self.plan.crashing is not None and self.plan.crashing.crashes(title_id, good):
                return None
            trial = self._trial = _Trial(self.commit, good, title_id)
            try:
                self.on_event("message", title_id, t("fallback.retry", new=trial.broken[:12], old=good[:12]))
                # The games building end first, at the commit they started from.
                while self._building - {title_id} and not stop.is_set():
                    self._turns.wait(timeout=1.0)
                if stop.is_set() or not self._move(good, t("fallback.moving", old=good[:12])):
                    trial.state = "ended"
                    return None
                trial.state = "building"
                return trial
            finally:
                if trial.state != "building":
                    trial.state = "ended"
                    self._turns.notify_all()

    def _end_trial(self, trial: _Trial, built: bool, name: str, stopped: bool) -> None:
        """The trial's end: its game BUILT from the good commit, which the
        batch builds from, and the next batches while the branch's newest is
        the broken one; or not, and the batch goes back to the newest."""
        with self._turns:
            try:
                if built:
                    self.fallback = {"from": trial.broken, "to": trial.good}
                    self.log(t("fallback.confirmed", name=name, old=trial.good[:12], new=trial.broken[:12]), trial.title_id)
                    try:
                        fallback.mark_broken(self.ctx.paths, trial.broken, trial.good)
                    except OSError as error:
                        self.log(f"{self.ctx.paths.engine_state.name}: {disks.describe(error, self.ctx.paths.root)}")
                    self.on_event("engine", "", self._engine())
                else:
                    if not stopped:
                        self.log(t("fallback.not_the_cause", name=name, old=trial.good[:12], new=trial.broken[:12]), trial.title_id)
                    self._move(trial.broken, t("fallback.back", new=trial.broken[:12]))
            finally:
                trial.state = "ended"
                self._turns.notify_all()

    def _alone(self) -> _Trial | None:
        """The trial of the game that builds alone now, if one does."""
        for trial in (self._trial, self._split, self._older):
            if trial is not None and trial.state != "ended":
                return trial
        return None

    # ---- One game's shaders, split otherwise than its profile says ----------

    def _split_back(self, entry: Entry, at: str, older: str, print_: str, identity: str, stop: "_Stop", mac: bool = False) -> _Trial | None:
        """After ENTRY's shader split at AT made other tables than its
        profile's: the trial of OLDER, a commit before a change of
        nxnative's splitter (fallback.split_order), once no other game
        builds and the checkout went there; None while another game builds
        alone. _Skipped when the game's IPA (its Mac app, for this Mac
        alone: MAC) is from there or newer."""
        from .batch import _Skipped  # batch.py imports this module first

        ctx, title_id, name = self.ctx, entry.title_id, entry.game.display_name
        built = self._built_from(entry, older, print_, identity, mac)
        if built:
            # The newest that builds it is what the player has: nothing to
            # build again, and nothing failed of the game's own.
            self._mark_split(title_id, at, built, True, print_)
            words = t("split.kept_mac" if mac else "split.kept", new=at[:12], old=built[:12])
            self.log(f"{name}: {words}", title_id)
            raise _Skipped(words, "tables")
        with self._turns:
            if self._alone() is not None:
                return None
            trial = self._split = _Trial(at, older, title_id, kind="split")
            try:
                self.on_event("message", title_id, t("split.retry", new=at[:12], old=older[:12]))
                # The games building end first, at the commit they started from.
                while self._building - {title_id} and not stop.is_set():
                    self._turns.wait(timeout=1.0)
                if stop.is_set() or not self._move(older, t("split.moving", name=name, old=older[:12])):
                    return None
                trial.state = "building"
                return trial
            finally:
                if trial.state != "building":
                    trial.state = "ended"
                    self._split = None
                    self._turns.notify_all()

    def _split_built_here(self, entry: Entry, print_: str) -> list[str]:
        """The commits the game's IPA and Mac app were built from on this Mac,
        with the files of PRINT_ and an nxnative of its own: their splits
        made the profile's tables of these files."""
        record = self.ctx.store.get(entry.title_id)
        return [build.commit for build in (record.build, record.mac)
                if build is not None and not build.dirty and (not build.fingerprint or build.fingerprint == print_)]

    def _built_from(self, entry: Entry, older: str, print_: str, identity: str, mac: bool) -> str | None:
        """The commit the game's IPA (its Mac app: MAC) was built from, its
        full SHA, when that is OLDER or a newer one, from the same files and
        tools, and the games folder still has it."""
        ctx = self.ctx
        record = ctx.store.get(entry.title_id)
        build = record.mac if mac else record.build
        there = entry.mac_app if mac else entry.ipa
        if build is None or there is None or not there.exists():
            return None
        if (build.fingerprint and build.fingerprint != print_) or (build.toolchain and identity and build.toolchain != identity):
            return None
        base = ctx.engine.resolve(build.commit)
        if base and (base == older or ctx.engine.is_ancestor(older, base)):
            return base
        return None

    def _split_walk(self, entry: Entry, at: str, nxnative, failed: builds.Result, print_: str, identity: str, stop: "_Stop",
                    mac: bool = False) -> tuple[builds.Result, str, _Trial | None]:
        """ENTRY built again by NXNATIVE from commits before changes of
        nxnative's splitter, in the order fallback.split_order gives, after
        its split at AT made other tables than its profile's (FAILED), until
        one builds it: the result that counts, the commit it is recorded at,
        and the trial that built it, which goes on for its Mac app
        (_split_over). One that fails otherwise than by its split ends the
        walk, but for the commit this Mac built these files from, whose IPA
        stays. FAILED, the newer commit's result, counts when none builds
        it, unless it was stopped, or failed for the Mac's sake (a full
        disk): that is said, and the commit tried again at the next batch.
        A commit that did not build these files is not tried again for
        them."""
        ctx, title_id, name = self.ctx, entry.title_id, entry.game.display_name
        mark = fallback.splits(ctx.paths).get(title_id)
        try:
            candidates = fallback.split_back(ctx.engine, title_id, at)
            order, built = fallback.split_order(ctx.engine, title_id, at, candidates, mark, print_, self._split_built_here(entry, print_))
        except (EngineError, OSError) as error:
            self.log(str(error), title_id)
            return failed, at, None
        if candidates and not order:
            tried = set(fallback.tried(mark, print_))
            said = [older for older in candidates if older in tried][: fallback.DEPTH] or candidates[: fallback.DEPTH]
            self.log(t("split.tried", name=name, old=", ".join(older[:12] for older in said)), title_id)
        # Each commit once, even if nxnative.json could not keep it.
        while order and not stop.is_set():
            trial = self._split_back(entry, at, order.pop(0), print_, identity, stop, mac=mac)
            if trial is None:
                break
            self.on_event("commit", title_id, {"commit": trial.good[:12], "fallback": True, "split": True})
            again: builds.Result | None = None
            try:
                again = nxnative()
            finally:
                if again is None or not again.ok:
                    stopped = stop.is_set() or (again is not None and again.stopped)
                    # A full disk: not these files' failure.
                    full = again is not None and again.cause == "no_space"
                    if again is not None and not stopped and not full:
                        self._mark_split(title_id, at, trial.good, False, print_, split=again.cause == "tables")
                    self._split_over(trial, name, built=False, stopped=stopped or full)
                    self.on_event("commit", title_id, {"commit": at[:12], "fallback": self.fallback is not None})
            if again.ok:
                return again, trial.good, trial
            if again.stopped or again.cause == "no_space":
                # Stopped, or the Mac's disk, not its files': said as it is,
                # and tried again at the next batch.
                return again, at, None
            if again.cause != "tables":
                # It failed otherwise than by its split (its app build, an
                # Xcode it was not tested with): older commits are likelier
                # to fail too. None is tried, but the one this Mac built
                # these files from, whose IPA stays as it is.
                order = [built] if built and built in order else []
        return failed, at, None

    def _split_built(self, trial: _Trial, name: str, print_: str) -> None:
        """The game built from the trial's older commit: held there until
        nxnative has a newer commit than the trial's (planner.py)."""
        self._mark_split(trial.title_id, trial.broken, trial.good, True, print_)
        self.log(t("split.built", name=name, old=trial.good[:12], new=trial.broken[:12]), trial.title_id)

    def _split_over(self, trial: _Trial, name: str, built: bool, stopped: bool) -> None:
        """The split trial's end: the checkout goes back to the commit the
        others build from, and they go on."""
        with self._turns:
            try:
                if not built and not stopped:
                    self.log(t("split.not_built", name=name, old=trial.good[:12], new=trial.broken[:12]), trial.title_id)
                self._move(trial.broken, t("fallback.back", new=trial.broken[:12]))
            finally:
                trial.state = "ended"
                self._split = None
                self._turns.notify_all()

    def _mark_split(self, title_id: str, newest: str, older: str, built: bool, print_: str, split: bool = True) -> None:
        try:
            fallback.mark_split(self.ctx.paths, title_id, newest, older, built, print_, split=split)
        except OSError as error:
            self.log(f"{self.ctx.paths.engine_state.name}: {disks.describe(error, self.ctx.paths.root)}")

    # ---- A game the newest commit crashes as it starts (crashing.py) ---------

    def _turn(self) -> Entry | None:
        """The next of the games waiting: the first one, but one built from
        an older commit than the batch's waits until no other game builds, and
        the others wait for it."""
        for at, entry in enumerate(self._pending):
            if entry.older and self._building:
                continue
            del self._pending[at]
            if entry.older:
                self._older = _Trial(self.commit, entry.older, entry.title_id, state="building", kind="crashing")
            return entry
        return None

    def _spared(self, entry: Entry) -> None:
        """_Skipped when the commit the batch builds from crashes ENTRY's game
        as it starts, which the plan did not know: the batch went to an older
        commit than the plan's since (_fall_back)."""
        from .batch import _Skipped  # batch.py imports this module first

        known = entry.older or entry.crashing and entry.crashing["newest"]
        if not known and self.plan.crashing is not None and self.plan.crashing.crashes(entry.title_id, self.commit):
            raise _Skipped(t("crashing.skipped", old=self.commit[:12], new=self.latest[:12]), "engine")

    def _go_older(self, entry: Entry) -> None:
        """The checkout moved to the older commit ENTRY's game is built from,
        if it is: _Skipped when it cannot go there."""
        from .batch import _Skipped

        if entry.older and not self._move(entry.older, t("crashing.moving", name=entry.game.display_name, new=self.commit[:12], old=entry.older[:12])):
            raise _Skipped(t("crashing.not_moved", old=entry.older[:12]), "engine")

    def _older_over(self, entry: Entry) -> None:
        """ENTRY's build ended: when it was from an older commit, the checkout
        goes back to the one the others build from, and they go on."""
        trial = self._older
        if trial is None or trial.title_id != entry.title_id:
            return
        try:
            if self.commit != trial.broken:
                self._move(trial.broken, t("fallback.back", new=trial.broken[:12]))
        finally:
            self._older = None

    def _move(self, commit: str, saying: str) -> bool:
        """Moves nxnative's checkout to COMMIT, while no game builds from it."""
        self.log(saying)
        try:
            self.commit = self.ctx.engine.move(commit) or commit
        except EngineError as error:
            self.log(t("fallback.move_failed", commit=commit[:12], error=error))
            return False
        self.on_event("engine", "", self._engine())
        return True
