"""A game that goes by another title ID than before, its files the same.

The builder keeps what it knows of a game under its title ID: its builds and
what kept it from building (state.py), what the player chose for it, its
icon, its NUP's check. A NUP's game may take another ID with nothing new in
the file (library._nup_id): a Switch 2 Edition went by the Switch game's ID,
or by one no game has, until Cartouche for Mac named it as nxnative does; and
one whose name and table say another ID than its code takes nxnative's once
it is built. What was kept of the game follows it, by the files it was built
from: otherwise it would be built again for nothing, beside its IPA, and what
the player chose for it would be forgotten.

Its build folder stays under the ID it had, until its room is needed, as any
other's does (workspace.py): Xcode's part of it goes by the folder's path.
"""

from __future__ import annotations

import re

from . import checks, news, titles
from . import config as configs
from .library import Game
from .planner import fingerprint
from .state import Record

# The settings that list games, by their title IDs.
CHOICES = ("only", "skip", "skip_ios", "skip_mac")


def follow(ctx, games: list[Game]) -> None:
    """Gives each of GAMES, all those of the library, what the builder kept
    under another title ID of a game built from the same files. Never while a
    batch runs: it records its games by the IDs it started with."""
    records = ctx.store.all()
    for game in games:
        news.at("retitle.follow", game.display_name, game.source)
        files = game.walk.fingerprint if game.walk is not None else fingerprint(game)
        own = records.get(game.title_id)
        if not files or own is not None and files in _built_from(own):
            continue
        old = next((title_id for title_id, record in records.items() if files in _built_from(record)), None)
        if old is None:
            continue
        try:
            # In place of what it kept of the files it had before, if any.
            records[game.title_id] = _move(ctx, records.pop(old), game.title_id)
        except OSError:
            pass  # a disk too full for a few lines: at the next look
    there = {game.title_id for game in games}
    for title_id in there & records.keys():
        _name_its_own(ctx, records[title_id], there)


def _built_from(record: Record) -> set[str]:
    """The files the game's IPA and its Mac app were built from, by their
    fingerprint; those of its attempts, for one that was never built."""
    made = [build for build in (record.build, record.mac) if build is not None]
    made = made or [attempt for attempt in (record.attempt, record.mac_attempt) if attempt is not None]
    return {one.fingerprint for one in made}


def _move(ctx, record: Record, new: str) -> Record:
    """RECORD, and what else is kept by its title ID, under NEW."""
    old, record.title_id = record.title_id, new
    # The old ID keeps the player's choices: it may be another game's, the
    # Switch game's beside its Switch 2 Edition.
    config = ctx.config
    chosen = [name for name in CHOICES if old in getattr(config, name) and new not in getattr(config, name)]
    for name in chosen:
        setattr(config, name, sorted([*getattr(config, name), new]))
    if old in config.aliases and new not in config.aliases:
        chosen.append("aliases")
        config.aliases[new] = list(config.aliases[old])
    if chosen:
        configs.save(ctx.paths, config)
    if record.mac_attempt is not None and record.mac_attempt.cause == "no_app":
        # Its Mac app was built, and refused for the title ID it has now.
        record.mac_attempt = None
    ctx.store.save(record)
    ctx.store.path(old).unlink(missing_ok=True)
    kept = [(icon, new + icon.suffix) for icon in ctx.paths.icons.glob(f"{old}.*")]
    for path, name in [*kept, (checks.log_of(ctx.paths, old), f"{new}.log")]:
        try:
            path.replace(path.with_name(name))
        except OSError:
            pass  # none, or made again: the icon by its next build, the log by its next check
    return record


def _name_its_own(ctx, record: Record, there: set[str]) -> None:
    """Names the game's IPA in the games folder by its own title ID when it is
    named by another's of THERE, the library's games: that one's IPA would
    take its place. Otherwise it keeps the name the player knows it by."""
    games, build = ctx.config.path("games"), record.build
    named = titles.ids_in_name(build.ipa) if build is not None else []
    if games is None or not named or named[0] == record.title_id or named[0] not in there:
        return
    source, target = games / build.ipa, games / re.sub(named[0], record.title_id, build.ipa, flags=re.IGNORECASE)
    try:
        if not source.is_file() or target.exists():
            return
        source.rename(target)
        build.ipa = target.name
        ctx.store.save(record)
    except OSError:
        pass  # a games folder that does not let it: as it was
