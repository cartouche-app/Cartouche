"""The .nup files that are one game's: its base game, its updates and its DLC,
each in a file of their own.

`nup pack --split` (https://github.com/a55uka/nup) writes a game so, and so
does a player who packs each update as it comes out; an update made with
nupmngr's diff holds only the files that changed since the version below it.
Since its commit a4a3c237 (28 December 2026), nxnative builds one game from
all the .nup files of a folder (scripts/pack_nup.py, Game and scan). Before
it, a folder with two stopped the build: the builder took each file for a
copy of the game and built the biggest alone, which left its update out.

What each file holds is read in its table of contents
(identify.nup_contents). Files go together as nxnative takes them together:
one with the game's base, or an update made to do without one, and others
that hold no version of the game, and no DLC, that it has already. A file
nxnative would refuse beside them, such as a second copy of the game or of an
update, stays out, so that it never stops the game's build; the library says
it, as it does of any copy of a game (library.discover).
"""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, field
from pathlib import Path

from .identify import _NUP_ADDON, _NUP_BASE, _NUP_UPDATE, NupPackage


@dataclass(frozen=True)
class Held:
    """What .nup files hold of a game, as nxnative counts it."""

    # The programs whose base game is there, by their title IDs: one, but
    # for a Nintendo Switch 2 Edition and for a game of several programs.
    bases: frozenset[str] = frozenset()
    # A base game's record is there, be it without a file, as one is beside an
    # update made to do without its base game.
    record: bool = False
    # The updates that hold the game's files whole, by program and version,
    # and whether each says it does without a base game; and those that hold
    # only what changed since the version below them.
    whole: frozenset[tuple[str, int, bool]] = frozenset()
    changes: frozenset[tuple[str, int]] = frozenset()
    dlc: frozenset[str] = frozenset()

    @classmethod
    def of(cls, packages: Sequence[NupPackage]) -> "Held":
        updates = [(_program(p.title_id), p) for p in packages if p.kind == _NUP_UPDATE]
        return cls(
            bases=frozenset(_program(p.title_id) for p in packages if p.kind == _NUP_BASE and not p.empty),
            record=any(p.kind == _NUP_BASE for p in packages),
            whole=frozenset((program, p.version, p.standalone) for program, p in updates if not p.changes),
            changes=frozenset((program, p.version) for program, p in updates if p.changes),
            dlc=frozenset(p.title_id for p in packages if p.kind == _NUP_ADDON),
        )

    def __or__(self, other: "Held") -> "Held":
        return Held(self.bases | other.bases, self.record or other.record, self.whole | other.whole, self.changes | other.changes, self.dlc | other.dlc)

    @property
    def updates(self) -> frozenset[tuple[str, int]]:
        return self.changes | {(program, version) for program, version, _ in self.whole}

    @property
    def newest(self) -> int:
        """The version of the newest update, 0 without one."""
        return max((version for _, version in self.updates), default=0)

    @property
    def builds(self) -> bool:
        """Whether nxnative builds a game from these files and no other: they
        hold its base, or an update that is the whole game and says so; and
        an update of changes alone has its program's files below it."""
        whole = {program for program, *_ in self.whole}
        return bool(self.bases or whole and (self.record or all(standalone for *_, standalone in self.whole))) and {program for program, _ in self.changes} <= self.bases | whole

    def takes(self, other: "Held") -> bool:
        """Whether nxnative reads OTHER's files with these: it refuses a
        program's base game or one of its versions twice, a DLC twice, and an
        update that gives no version."""
        return not (self.bases & other.bases or self.updates & other.updates or self.dlc & other.dlc or any(not version for _, version in other.updates))


def _program(title_id: str) -> str:
    """The program a base game's or an update's title ID is of: an update has
    its program's, plus 0x800."""
    return f"{int(title_id, 16) & ~0x800:016X}"


@dataclass(frozen=True)
class Nup:
    """A .nup file of the sources: the title ID of its game, its size, and
    what it holds."""

    path: Path
    title_id: str
    size: int
    held: Held


@dataclass
class Together:
    """One game: the .nup file it is built from, those nxnative reads with it,
    and those it would refuse beside them, which are left out."""

    first: Nup
    others: list[Nup] = field(default_factory=list)
    copies: list[Nup] = field(default_factory=list)

    def instead_of(self, copy: Nup) -> Nup:
        """The file of the game that holds what COPY, left out, holds too."""
        return next((nup for nup in (self.first, *self.others) if not nup.held.takes(copy.held)), self.first)


def together(nups: Sequence[Nup]) -> list[Together]:
    """The games of NUPS, the .nup files of one application in the order they
    were found: one for each title ID that a file holds the whole of. A file
    that holds no game by itself and could go with two of them is left alone."""
    games: dict[str, Together] = {}
    for title_id in dict.fromkeys(nup.title_id for nup in nups):
        own = [nup for nup in nups if nup.title_id == title_id]
        if based := [nup for nup in own if nup.held.bases]:
            # Of several, the biggest, as of the copies of any game.
            first = max(based, key=lambda nup: nup.size)
            games[title_id] = Together(first, copies=[nup for nup in based if nup is not first])
        elif whole := [nup for nup in own if nup.held.builds]:
            # Each version in a file made to do without the others: the newest.
            games[title_id] = Together(max(whole, key=lambda nup: (nup.held.newest, nup.size)))
    if not games and nups:
        # An update or DLC without the game: together all the same, so that
        # nxnative says what is missing of all that is there.
        first = max(nups, key=lambda nup: (nup.held.newest, nup.size))
        games[first.title_id] = Together(first)
    held = {title_id: game.first.held for title_id, game in games.items()}
    placed = {nup.path for game in games.values() for nup in (game.first, *game.copies)}

    def game_of(nup: Nup) -> str | None:
        """The title ID of the game NUP would go with: its own, else the only one."""
        return nup.title_id if nup.title_id in games else next(iter(games)) if len(games) == 1 else None

    def goes(nup: Nup) -> bool:
        there = held[game_of(nup)]
        return there.takes(nup.held) and ((there | nup.held).builds or not there.builds)

    # The newest versions first, and whole before of what changed alone: of
    # two files that hold the same version, the one nxnative needs less for.
    parts = sorted((nup for nup in nups if nup.path not in placed and game_of(nup)), key=lambda nup: (-nup.held.newest, not nup.held.whole, -nup.size))
    while (nup := next(filter(goes, parts), None)) is not None:
        # One that did not go may, once this one is there.
        parts.remove(nup)
        games[game_of(nup)].others.append(nup)
        held[game_of(nup)] |= nup.held
    for nup in parts:
        games[game_of(nup)].copies.append(nup)
    for game in games.values():
        # As a player reads them: each update after the one below it, then the DLC.
        game.others.sort(key=lambda nup: (not nup.held.updates, nup.held.newest, nup.path.name.casefold()))
    return list(games.values())
