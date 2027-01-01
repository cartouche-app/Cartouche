"""The room a batch's builds take on the build folders' disk (batch.py).

nxnative extracts a game's files in its build folder, makes its shaders
there, then writes its IPA beside them, about as big as they are: a build
takes up to twice the game's size, hours after the batch looked at the room
the settings keep, which says nothing of the game's. From 13 November to 27
December 2026, one Mac in four that built games lost builds to a disk that
filled up on the way, after more than ten minutes, some after hours, while
most of these Macs had other games' build folders, which the builder removes
for a build that has yet to start.

A build now makes its room as it goes, from what other games left in the
builder's own folders (Room._clear):

- as each of nxnative's stages begins, for the IPA, from the size of the
  files extracted and of the game's pipeline archive (Room._following);
- when the disk fills up all the same, or nxnative finds too little room
  before it starts: the game is then built again at once, from what its build
  folder holds, its shaders among it (Room._with_room), and without its
  pipeline archive, which it can do without, when there is nothing else to
  remove.

Runner, in batch.py, takes these steps from Room as its own.
"""

from __future__ import annotations

import os
from pathlib import Path
from typing import TYPE_CHECKING, Callable

from . import causes, disks, freespace, pipelines
from .i18n import t
from .library import walk_size
from .workspace import Workspace, drop_extracted, free_gb

if TYPE_CHECKING:
    from . import build as builds
    from .batch import _Stop
    from .planner import Entry

# What a build keeps free beside what it is about to write, in GB: what
# nxnative asks for before it packs an IPA.
MARGIN_GB = 5.0


class Room:
    """The steps a batch takes for its builds' room, which Runner (batch.py)
    takes as its own: they use its log, its lock and its turns."""

    def _batch_folders(self, workspace: Workspace) -> set[Path]:
        """The folders this batch still needs: the build folders of its games
        waiting or building, whose caches make their build faster, and what
        the zipped dump of one building was unpacked to. Those of its games
        that ended (built, failed, skipped) may go as older ones do: a game
        that failed after hours of shaders keeps a large folder, which left
        no room for the games after it."""
        with self._turns:
            building = set(self._building)
            needed = {entry.title_id for entry in self._pending} | building
        return {workspace.build_folder(title_id) for title_id in needed} | {workspace.dump_folder(title_id) for title_id in building}

    def _make_room(self, workspace: Workspace, needed_gb: float, title_id: str) -> float:
        """The room in the workspace for TITLE_ID, after removing what other
        games left there while it is under NEEDED_GB (_clear): their caches
        make a build faster, the disk filling up stops it."""
        room = free_gb(workspace.root)
        if room < needed_gb:
            self._clear(workspace, title_id, lambda: free_gb(workspace.root) >= needed_gb)
            room = free_gb(workspace.root)
        return room

    def _clear(self, workspace: Workspace, title_id: str, enough: Callable[[], bool]) -> bool:
        """Removes what games left in the workspace, one folder after the
        other until ENOUGH(), and says whether anything went. First what
        their next build makes again in minutes: a dump's files, unpacked for
        a batch that was killed, and the files nxnative extracted, those of a
        game that failed or was stopped. Then the build folders, with their
        shaders, but those of this batch's games still waiting. The one used
        longest ago goes first, and nothing of TITLE_ID, nor of a game
        building now."""
        def remove(folder: Path, whole: bool) -> int:
            """The bytes FOLDER took, removed (WHOLE), or its extracted files
            alone; 0 when a game needs it."""
            with self._turns:  # its game does not start to build meanwhile
                if _game(folder) in self._building | {title_id} or whole and folder in self._batch_folders(workspace):
                    return 0
                return workspace.forget_sized(folder) if whole else sum(size for _part, size in drop_extracted(folder))

        left = [folder for _used, folder in workspace.noted()]
        dumps, builds = ([folder for folder in left if folder.name.endswith(kind)] for kind in ("_dump", "_build"))
        cleared = False
        with self._lock:
            for folder, whole in (*((folder, True) for folder in dumps), *((folder, False) for folder in builds), *((folder, True) for folder in builds)):
                try:
                    size = remove(folder, whole)
                except OSError as error:
                    # What cannot go keeps no game from building.
                    self.log(f"{folder.name}: {disks.describe(error, folder)}")
                    continue
                if size:
                    cleared = True
                    self.log(t("batch.freed", folder=folder.name if whole else f"{folder.name}/extract", gb=f"{size / 2**30:.1f}"))
                    if enough():
                        break
        return cleared

    def _following(self, workspace: Workspace, work: Path, title_id: str) -> Callable[["builds.Progress"], None]:
        """What follows the progress of TITLE_ID's build in WORK
        (build.run's ON_PROGRESS). As each of nxnative's stages begins, room
        is made for the IPA, which holds the files extracted and the game's
        pipeline archive: before the disk is full, which stops more than a
        build."""
        stage, versions, size = "", None, 0

        def follow(progress: "builds.Progress") -> None:
            nonlocal stage, versions, size
            self.on_event("progress", title_id, progress)
            if progress.stage == stage:
                return
            stage = progress.stage
            try:
                # One folder for each version of the game, under its name once whole.
                found = sorted(os.listdir(work / "extract"))
                if found != versions:
                    versions, size = found, walk_size(work / "extract")
                self._make_room(workspace, (size + pipelines.weight(work)) / 2**30 + MARGIN_GB, title_id)
            except OSError:
                pass  # nothing extracted yet, or a disk that nxnative finds full too

        return follow

    def _with_room(self, build: Callable[[], "builds.Result"], entry: "Entry", workspace: Workspace, work: Path, stop: "_Stop",
                   note: Callable[[str], None], do_without: Callable[[], bool] = lambda: False) -> "builds.Result":
        """The result of BUILD, which builds ENTRY's game in WORK, run once
        more each time it ended on a full disk that has room again
        (_room_again), or that has more of it once the build does without
        something (DO_WITHOUT, which says whether it does from now on), with
        the time of all of them. NOTE writes a line in the game's log."""
        result, again = build(), False
        while result.cause == "no_space" and not stop.is_set():
            if self._room_again(workspace, work, entry, result, again):
                note("the disk was full and has room again: built once more, from what the build folder holds")
            elif do_without():
                note("the disk is full: built once more, without the game's pipeline archive")
            else:
                break
            duration = result.duration
            result, again = build(), True
            result.duration += duration
        return result

    def _room_again(self, workspace: Workspace, work: Path, entry: "Entry", result: "builds.Result", again: bool) -> bool:
        """Whether the build folders' disk has room again after a build of
        ENTRY's game ended on a full disk (RESULT), for the files extracted
        or the IPA, whichever it was at. The first time, it may have it at
        once: what nxnative had half written is gone, and a full disk makes
        macOS free what it can do without. Else once other games' folders
        went, counted in blocks free now: macOS had been slow to free the
        rest. AGAIN: it was built once more already, and the disk filled up
        all the same."""
        said, root = causes.told(result), workspace.root
        full = disks.path_in(said)
        if full is not None and _volume(full) != _volume(root):
            return False  # another disk than the build folders'
        asked = disks.NEEDED.search(said)
        needed = max(float(asked.group(1)) if asked else 0.0, walk_size(work / "extract") / 2**30, entry.game.size / 2**30) + MARGIN_GB
        needed += pipelines.weight(work) / 2**30
        try:
            usable, free = free_gb(root), _free_now_gb(root)
            if not again and usable >= needed:
                return True
            if free >= needed:
                return False  # another disk again, which nxnative did not name
            # A snapshot keeps the room of what is removed, for macOS to free.
            return self._clear(workspace, entry.title_id, lambda: _free_now_gb(root) >= needed or free_gb(root) - usable >= needed - free)
        except OSError:
            return False


def _game(folder: Path) -> str:
    """The title ID of the game a folder of the workspace is of."""
    return folder.name.partition("_")[0]


def _free_now_gb(path: Path) -> float:
    """What is free now on PATH's disk, in GB, without what macOS would free."""
    return freespace.blocks(path) / 2**30


def _volume(path: Path) -> str:
    """The name of the disk PATH is on, wherever its links lead."""
    return disks.volume(Path(os.path.realpath(path)))
