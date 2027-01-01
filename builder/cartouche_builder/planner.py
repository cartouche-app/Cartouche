"""What to build, and why: one entry per game of the sources folder.

A game is built when:

- it was never built, or its IPA is gone from the games folder;
- its folder has other files than at its last build (an update, DLC, a new dump);
- a commit since its last build touches it (its profile, or a fix naming it:
  impact.py);
- nxnative's shared code changed since, and the policy says so: "weekly" (a
  game is built again for shared changes once its build is a week old),
  "always" or "never";
- Xcode or the iOS SDK changed since;
- its IPA was made from a commit nxnative's branch does not have (a fork's),
  so what changed since cannot be known;
- its IPA was made from another nxnative than the one the games are built
  from now: nxnative's, and an iPhone paired since reads no BC, which the
  no-bc fork builds for, or the other way round (build_for.py);
- the players' sessions say that the commit it was built from crashes it as
  it starts, and the newest does not, or an older one does not (crashing.py).

A game that the newest commit crashes and its build does not stays as it is:
what the builder does build of it comes from the last commit it is known to
run from (Entry.older), whatever nxnative changed since.

A game whose last build failed at the current commit, with the same files and
the same prod.keys, waits for one of these to change instead of failing again
every night: once the player gives other keys than those nxnative refused,
every game it refused them for is due again.
A game whose NUP was found damaged (checks.py) is not built until its NUP
changes, unless the player asks for it: nxnative would stop on its files.
A game built from a newer commit than the checkout's, which stays on the last
commit that built while the branch's newest does not (fallback.py), is up to
date; so is a game whose shaders the newest commit split otherwise than its
profile says, built since from the commit before nxnative's splitter changed,
with the same files, until nxnative has a newer commit (fallback.py too).

A build nxnative's own commands made beside the game's files (handmade.py)
counts as its build once it is newer than the game's last one: the game is
no longer never built, nor missing from the games folder while the build
goes there, and what nxnative changed since is counted from its commit.

A game is built for the iPhone (its IPA) and for this Mac (its app,
macapps.py), unless one of the two is turned off (config.on_ios, on_mac).
Its Mac app is built in the same batch as its IPA, after it, whenever its
IPA is built. With its IPA up to date, its app alone is built when it was
never built, when the games folder no longer keeps it, or when it is older
than the IPA (built before it, or failed after it); one that failed at the
current commit with the same files waits, as an IPA does. A game built for
this Mac alone is planned as an IPA is, from its app's last build.
"""

from __future__ import annotations

import hashlib
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path

from . import fallback
from . import ipa as ipas
from . import build_for, handmade, macapps, news
from .config import Config
from .crashing import Crashing
from .engine import Commit, Engine, Profile
from .history import History
from .i18n import t
from .impact import Impact, Matcher, analyze
from .library import Game
from .state import Attempt, Build, MacBuild, Record, Store, age_days


@dataclass
class Entry:
    game: Game
    build: bool
    reasons: list[str] = field(default_factory=list)
    detail: str = ""
    base: str | None = None  # the commit the game's IPA was made from
    origin: str = ""  # where that is known from: builder, ipa, handmade
    impact: Impact | None = None
    ipa: Path | None = None  # its IPA in the games folder
    ipa_name: str = ""  # the name its new IPA gets there
    record: Record | None = None
    selected: bool = True
    # Its Mac app (config.mac): built in this batch (after its IPA, or alone),
    # why, in a word and in the player's words, where it is now and the name
    # it has there.
    mac: bool = False
    mac_only: bool = False
    mac_reason: str = ""
    mac_detail: str = ""
    mac_app: Path | None = None  # its app as the games folder keeps it: an app, or its file when packed
    mac_name: str = ""
    # What nxnative's own commands built beside its files (handmade.py), and
    # of it what goes to the games folder (its due).
    handmade: handmade.Handmade = field(default_factory=handmade.Handmade)
    # The older commit a build of it comes from, alone, when the plan's
    # crashes it as it starts ("" for the plan's), and what the app says of
    # that (crashing.py).
    older: str = ""
    crashing: dict | None = None

    @property
    def title_id(self) -> str:
        return self.game.title_id


@dataclass
class Plan:
    head: str
    entries: list[Entry]
    notes: list[tuple[str, str, str]] = field(default_factory=list)
    issues: list[str] = field(default_factory=list)
    profiles: dict[str, Profile] = field(default_factory=dict)  # nxnative's games, by title ID
    crashing: Crashing | None = None  # the commits that crash a game, for the batch (batch.py)
    # nxnative's history up to the head, and the games its commits touch, as
    # the plan read them.
    history: History | None = None
    matcher: Matcher | None = None

    @property
    def to_build(self) -> list[Entry]:
        return [e for e in self.entries if e.build]


def _damaged(found: dict) -> str:
    """Why a game whose NUP was FOUND damaged (checks.damaged) is not built,
    and what to do; of a game split over several, which one it is."""
    text = "plan.damaged_nup" if "nup" in found else "plan.damaged"
    if not found.get("damaged"):
        return t(f"{text}_container", nup=found.get("nup", ""))
    return t(text, count=found["damaged"], files=found.get("files") or 0, nup=found.get("nup", ""))


def plan(
    games: list[Game],
    engine: Engine,
    head: str,
    profiles: dict[str, Profile],
    store: Store,
    config: Config,
    games_folder: Path | None,
    toolchain: str = "",
    force: set[str] | None = None,
    now: float | None = None,
    mac: macapps.Place | None = None,
    held: dict[str, dict] | None = None,
    source: str = "",
    damaged: dict[str, dict] | None = None,
    crashing: Crashing | None = None,
) -> Plan:
    """HELD: the games whose split differed from their profile's, as
    fallback.splits() gives them. SOURCE: the nxnative the games are built
    from now, as build_for.key() says it ("" leaves it out). DAMAGED: the
    games whose NUP was found damaged, as checks.damaged() gives them.
    CRASHING: the commits that crash a game as it starts (crashing.py)."""
    force = {f.upper() for f in force or set()}
    held = held or {}
    damaged = damaged or {}
    crashing = crashing or Crashing(engine)
    prints: dict[str, str] = {}
    matcher = Matcher({tid: p.name for tid, p in profiles.items()}, config.aliases)
    history = History(engine, head)
    entries: list[Entry] = []
    notes: dict[tuple[str, str, str], None] = {}
    kept = mac.index() if mac else {}
    finder = handmade.Finder([games_folder] + ([mac.library, mac.installs] if mac else []))
    delivered = ipas.Finder(games_folder) if games_folder is not None else None
    for game in games:
        news.at("planner.plan", game.display_name)
        record = store.get(game.title_id)
        entry = Entry(game=game, build=False, record=record, selected=config.selected(game.title_id))
        entries.append(entry)
        _locate(entry, delivered, profiles)
        made = entry.handmade = finder.find(game.folder, game.title_id)
        if made:
            app_kept = mac.find(game.title_id, record.mac.app if record.mac else "", kept) if mac else None
            handmade.due(made, record, entry.ipa, app_kept, ios=config.on_ios(game.title_id) and games_folder is not None,
                         mac=config.on_mac(game.title_id) and mac is not None)
        if not entry.selected and game.title_id not in force:
            built = record.build
            entry.reasons = ["not_selected"]
            entry.detail = t("plan.not_selected_built", commit=built.commit[:12]) if built else t("plan.not_selected")
            entry.older = crashing.older(game.title_id, head, built.commit if built else None)  # once asked for
            continue
        if game.title_id not in profiles and not config.unprofiled and game.title_id not in force:
            entry.reasons, entry.detail = ["no_profile"], t("plan.no_profile_handmade" if made or (record.build and record.build.origin == "handmade") else "plan.no_profile")
            continue
        ios = config.on_ios(game.title_id)
        if not ios and not config.on_mac(game.title_id):
            entry.reasons, entry.detail = ["no_platform"], t("plan.no_platform")
            continue
        if game.title_id in damaged and game.title_id not in force:
            # nxnative would stop on its files, after the night's minutes.
            entry.reasons, entry.detail = ["damaged"], _damaged(damaged[game.title_id])
            continue

        build: Build | MacBuild | None
        if ios:
            build = record.build
            if "ipa" in made.due:
                # Built with nxnative's commands, on its way to the games folder.
                build = made.build()
            elif build is None and entry.ipa is not None:
                build = _from_ipa(entry.ipa)
                if build:
                    record = store.built(game.title_id, build)
                    entry.record = record
            attempt = record.attempt
        else:
            # For this Mac alone: planned from its app's last build.
            build = made.mac_build() if "app" in made.due else record.mac
            entry.mac_app = mac.find(game.title_id, build.app if build else "", kept) if mac else None
            attempt = record.mac_attempt
        reasons: list[str] = []
        details: list[str] = []
        if game.title_id in force:
            reasons.append("forced")
            details.append(t("plan.forced"))
        if build is None:
            reasons.append("new")
            details.append(t("plan.new"))
            _spare(entry, crashing, head, None, reasons, details)
            _finish(entry, reasons, details, head, prints, config, attempt, None)
            continue
        entry.base, entry.origin = build.commit, getattr(build, "origin", "builder")
        if ios and entry.ipa is None and games_folder is not None and "ipa" not in made.due:
            reasons.append("missing")
            details.append(t("plan.missing", name=build.ipa or entry.ipa_name))
        elif not ios and entry.mac_app is None and mac is not None and "app" not in made.due:
            reasons.append("mac_missing")
            details.append(t("plan.mac_missing", name=build.app, folder=mac.library))
        if _changed(build.fingerprint, game, prints):
            reasons.append("source")
            details.append(t("plan.source"))
        if build.toolchain and toolchain and build.toolchain != toolchain:
            reasons.append("toolchain")
            details.append(t("plan.toolchain", old=build.toolchain, new=toolchain))
        made_from = build_for.recorded(build.engine, config)
        # nxnative's own commands say not which nxnative they were: no claim.
        if ios and source and made_from != source and build.origin != "handmade":
            # The fork converts the BC textures an iPhone without BC cannot
            # read: an IPA from nxnative's says Not supported there.
            reasons.append("engine")
            details.append(t("plan.engine", old=build_for.label(made_from), new=build_for.label(source)))

        base = history.resolve(build.commit)
        if base is not None and base not in history and engine.is_ancestor(head, base):
            # Built from a newer commit than the checkout's, which stays on
            # the last one that built while the branch's newest does not
            # (fallback.py): nothing of the commits since is missing from it.
            if not reasons:
                entry.reasons, entry.detail = ["up_to_date"], t("plan.newer", commit=build.commit[:12])
        elif base is None or base not in history:
            reasons.append("unknown_base")
            details.append(t("plan.unknown_base", commit=build.commit[:12]))
        elif fallback.held_split(held.get(game.title_id), head, base, _cached(game, prints)):
            # Built from the commit before nxnative's splitter changed, the
            # newest splitting its shaders otherwise than its profile says: the
            # commits since are not missing from it, they do not build it.
            if not reasons:
                entry.reasons, entry.detail = ["up_to_date"], t("plan.split_held", old=build.commit[:12], new=head[:12])
        else:
            impact = analyze(history.since(base), [game.title_id], matcher)[game.title_id]
            entry.impact = impact
            for note in impact.notes:
                notes[note] = None
            if impact.profile:
                reasons.append("profile")
                details.append(t("plan.profile", count=len(impact.profile), subject=_subject(impact.profile[-1])))
            if impact.named:
                reasons.append("named")
                details.append(t("plan.named", count=len(impact.named), subject=_subject(impact.named[-1])))
            if impact.shared and not impact.touched:
                due = _shared_due(config, build, now)
                if due is True:
                    reasons.append("shared")
                    details.append(t("plan.shared", count=len(impact.shared), age=t("plan.age", count=int(age_days(build, now)))))
                elif not reasons:
                    entry.detail = (
                        t("plan.shared_never", count=len(impact.shared))
                        if due is None
                        else t("plan.shared_waiting", count=len(impact.shared), date=due.strftime("%Y-%m-%d"))
                    )
        _spare(entry, crashing, head, base, reasons, details)
        _finish(entry, reasons, details, head, prints, config, attempt, build)
    for entry in entries:
        _mac(entry, config, mac, kept, head, prints, history, crashing)
        ipa, app = _builds(entry, config)
        entry.crashing = crashing.told(entry.title_id, ipa and ipa.commit, app and app.commit, head, entry.older)
    return Plan(head=head, entries=entries, notes=list(notes), profiles=profiles, crashing=crashing, history=history, matcher=matcher)


# What nxnative's newer commits bring a game that has its build: it waits for
# them while the newest crashes it as it starts.
NEWER = ("profile", "named", "shared", "toolchain", "unknown_base")


def _spare(entry: Entry, crashing: Crashing, head: str, base: str | None, reasons: list[str], details: list[str]) -> None:
    """What the commits that crash a game as it starts (crashing.py) change of
    the REASONS to build ENTRY, whose build is of BASE (None: it has none, or
    of a commit the checkout does not have). Built from one, it is due at
    once. The newest commit being one, a build comes from the last it is
    known to run from, and only for what a build of an older one gives."""
    crashes = crashing.crashes(entry.title_id, base)
    if not crashing.crashes(entry.title_id, head):
        if crashes:
            reasons.insert(0, "crashing")
            details.insert(0, t("plan.crashing"))
        return
    # Its build's own commit is of another nxnative than now's ("engine").
    entry.older = crashing.older(entry.title_id, head, None if "engine" in reasons else base)
    needed = [(reason, detail) for reason, detail in zip(reasons, details) if reason not in NEWER]
    if crashes:
        needed.insert(0, ("crashing", t("plan.crashing")))
    elif not needed:
        reasons.clear()
        entry.reasons, entry.detail = ["up_to_date"], t("plan.crashing_kept", new=head[:12])
        return
    if entry.older:
        reasons[:] = [reason for reason, _ in needed]
        details[:] = [detail for _, detail in needed] + [t("plan.crashing_from", new=head[:12], old=entry.older[:12])]
    # None is known: planned as any other game, since a fix may be among the
    # commits since before the list knows of it.


def _builds(entry: Entry, config: Config) -> tuple[Build | None, MacBuild | None]:
    """The game's IPA and its Mac app, as the player has them: what nxnative's
    own commands built, on its way to the games folder, or the last build of
    each, None for a platform it is not built for."""
    made, record = entry.handmade, entry.record
    ipa = made.build() if "ipa" in made.due else record.build if record else None
    app = made.mac_build() if "app" in made.due else record.mac if record else None
    return ipa if config.on_ios(entry.title_id) else None, app if config.on_mac(entry.title_id) else None


def _finish(entry: Entry, reasons: list[str], details: list[str], head: str, prints: dict[str, str], config: Config, attempt, build) -> None:
    """The entry due for REASONS, unless ATTEMPT (its last that did not
    build) failed as it would again (_failed_here); else up to date with
    BUILD (the IPA's, or the Mac app's for a game built for this Mac alone)."""
    head = entry.older or head
    if reasons and "forced" not in reasons and _failed_here(attempt, entry.game, head, prints, config):
        entry.reasons = ["failed_here"]
        entry.detail = t("plan.failed_here_keys" if attempt.keys else "plan.failed_here", error=_first_line(attempt.error))
        return
    if reasons:
        entry.build = True
        entry.reasons = reasons
        entry.detail = "; ".join(details)
    elif not entry.detail:
        entry.reasons = ["up_to_date"]
        entry.detail = t("plan.up_to_date", commit=(build.commit[:12] if build else head[:12]))


def _failed_here(attempt: Attempt | None, game: Game, head: str, prints: dict[str, str], config: Config) -> bool:
    """Whether ATTEMPT, GAME's last that did not build, failed at this commit
    of nxnative, with the same files and the same prod.keys: built again, it
    would fail as it did."""
    return (
        attempt is not None
        and attempt.result == "failed"
        and attempt.commit[:12] == head[:12]
        and not _changed(attempt.fingerprint, game, prints)
        and (not attempt.keys or attempt.keys == keys_print(config, game))
    )


def _mac(entry: Entry, config: Config, mac: macapps.Place | None, kept: dict[str, Path], head: str, prints: dict[str, str], history: History,
         crashing: Crashing) -> None:
    """The game's Mac app: where the games folder keeps it, and whether this
    batch builds it, after the IPA or alone (macapps.py). KEPT: the apps the
    games folder keeps (mac.index())."""
    record = entry.record
    built: MacBuild | None = record.mac if record else None
    entry.mac_app = mac.find(entry.title_id, built.app if built else "", kept) if mac else None
    folder = mac.library if mac else None
    entry.mac_name = entry.mac_app.name if entry.mac_app else (built.app if built else "")
    if not config.on_mac(entry.title_id):
        return
    first = entry.reasons[0] if entry.reasons else ""
    if first in ("not_selected", "no_profile", "damaged"):
        entry.mac_reason, entry.mac_detail = first, entry.detail
        return
    if not config.on_ios(entry.title_id):
        # For this Mac alone: planned as an IPA is (plan).
        entry.mac = entry.mac_only = entry.build
        entry.mac_reason, entry.mac_detail = first, entry.detail
        return
    if entry.build:
        entry.mac, entry.mac_reason, entry.mac_detail = True, "with_ipa", t("plan.mac_with_ipa")
        return
    if "app" in entry.handmade.due:
        # Built with nxnative's commands, on its way to the games folder.
        entry.mac_reason, entry.mac_detail = "handmade", t("plan.mac_handmade")
        return
    ipa = (entry.handmade.build() if "ipa" in entry.handmade.due else None) or (record.build if record else None)
    if first == "failed_here" or ipa is None:
        entry.mac_reason, entry.mac_detail = "after_ipa", t("plan.mac_after_ipa")
        return
    if built is None:
        reason, detail = "mac_new", t("plan.mac_new")
    elif entry.mac_app is None:
        reason, detail = "mac_missing", t("plan.mac_missing", name=built.app, folder=folder)
    elif crashing.crashes(entry.title_id, built.commit) and not crashing.crashes(entry.title_id, ipa.commit):
        reason, detail = "mac_crashing", t("plan.mac_crashing")
    elif _older(built, ipa, history):
        reason, detail = "mac_behind", t("plan.mac_behind")
    else:
        entry.mac_reason, entry.mac_detail = "up_to_date", t("plan.mac_up_to_date", commit=built.commit[:12])
        return
    if crashing.crashes(entry.title_id, head):
        # From its IPA's commit, which runs it, or else the last known to.
        ran = None if crashing.crashes(entry.title_id, ipa.commit) else history.resolve(ipa.commit)
        entry.older = ran if ran and ran in history else crashing.older(entry.title_id, head)
        if entry.older:
            detail += "; " + t("plan.crashing_from", new=head[:12], old=entry.older[:12])
    attempt = record.mac_attempt if record else None
    if _failed_here(attempt, entry.game, entry.older or head, prints, config):
        entry.mac_reason = "failed_here"
        entry.mac_detail = t("plan.mac_failed_here_keys" if attempt.keys else "plan.mac_failed_here", error=_first_line(attempt.error))
        return
    entry.build = entry.mac = entry.mac_only = True
    entry.reasons, entry.detail = [reason], detail
    entry.mac_reason, entry.mac_detail = reason, detail


def _older(app: MacBuild, ipa: Build, history: History) -> bool:
    """Whether the game's Mac APP is older than its IPA: made before it, of
    other files, or of a commit that is not the IPA's nor comes after it. An
    app built alone after its IPA, from the newer commit the batch had, is
    not: it would be built again at each batch, never of its IPA's commit.
    One nxnative's own commands made (handmade.py) is judged by its commit
    alone."""
    if app.origin != "handmade" and (app.time < ipa.time or ipa.fingerprint and app.fingerprint and app.fingerprint != ipa.fingerprint):
        return True
    if app.commit[:12] == ipa.commit[:12]:
        return False
    made, of = history.resolve(app.commit), history.resolve(ipa.commit)
    return made is None or of is None or not history.is_ancestor(of, made)


def _shared_due(config: Config, build: Build, now: float | None):
    """True when shared changes are a reason now, a date when they will be, None never."""
    if config.engine_policy == "always":
        return True
    if config.engine_policy == "never":
        return None
    if age_days(build, now) >= config.refresh_days:
        return True
    return datetime.fromtimestamp(build.time) + timedelta(days=config.refresh_days)


def fingerprint(game: Game) -> str:
    """The game's files as they are now ("" when they cannot be read)."""
    try:
        return game.fingerprint()
    except OSError:
        return ""


def keys_print(config: Config, game: Game) -> str:
    """The prod.keys GAME is built with as they are now, by their place, size
    and modification time: the player chooses others, or dumps them again in
    their place, when nxnative refused them. "" for a game that needs none,
    and when there are none."""
    keys = config.path("keys") if game.needs_keys else None
    if keys is None:
        return ""
    try:
        info = keys.stat()
    except OSError:
        return ""
    return hashlib.sha256(f"{keys}\0{info.st_size}\0{info.st_mtime_ns}".encode()).hexdigest()[:24]


def _changed(kept: str, game: Game, prints: dict[str, str]) -> bool:
    """Whether the game's files are no longer those of KEPT, the fingerprint
    of a build or of a try. Files a disk does not let read now are not
    known to have changed: no reason to build the game again."""
    now = _cached(game, prints) if kept else ""
    return bool(now) and now != kept


def _cached(game: Game, prints: dict[str, str]) -> str:
    if game.title_id not in prints:
        # A dump's, from the look's walk through its files (library.DumpWalks).
        prints[game.title_id] = game.walk.fingerprint if game.walk is not None else fingerprint(game)
    return prints[game.title_id]


def _locate(entry: Entry, delivered: ipas.Finder | None, profiles: dict[str, Profile]) -> None:
    """The game's IPA in the games folder (DELIVERED: its IPAs), and the name
    its next one gets."""
    game, record = entry.game, entry.record
    recorded = record.build.ipa if record and record.build and record.build.ipa else ""
    if delivered is None:
        entry.ipa_name = recorded or ipas.file_name(game.display_name, game.title_id)
        return
    if recorded and (delivered.folder / recorded).is_file():
        entry.ipa, entry.ipa_name = delivered.folder / recorded, recorded
        return
    # A game built before, whose IPA is not where it was, is looked for again:
    # a disk that stopped answering since the first look must not say it is gone.
    found = ipas.find_in_folder(delivered.folder, game.title_id, read=False) if recorded else delivered.find(game.title_id)
    if found:
        tagged = [p for p in found if game.title_id in p.name.upper()]
        chosen = (tagged or sorted(found, key=lambda p: p.stat().st_mtime, reverse=True))[0]
        entry.ipa, entry.ipa_name = chosen, chosen.name
        return
    name = profiles[game.title_id].name if game.title_id in profiles and profiles[game.title_id].name else game.display_name
    entry.ipa_name = recorded or ipas.file_name(name, game.title_id)


def _from_ipa(path: Path) -> Build | None:
    """A build record from an IPA the builder did not make (one built by
    hand, or by another tool): its commit and date are in it."""
    info = ipas.read_info(path)
    if not info or not info.commit:
        return None
    built = info.built or datetime.fromtimestamp(path.stat().st_mtime)
    return Build(
        commit=info.commit,
        built_at=built.astimezone().isoformat(),
        ipa=path.name,
        size=path.stat().st_size,
        chain=info.chain or "",
        version=info.version or "",
        name=info.name or "",
        origin="ipa",
        dirty=info.dirty,
    )


def _subject(commit: Commit) -> str:
    subject = commit.subject
    return subject if len(subject) <= 110 else subject[:107].rstrip() + "…"


def _first_line(text: str) -> str:
    line = (text or "").strip().splitlines()[0] if (text or "").strip() else ""
    return line if len(line) <= 160 else line[:157] + "…"
