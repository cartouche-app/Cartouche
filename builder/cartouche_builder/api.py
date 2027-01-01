"""The app's way into the builder: `cartouche-builder api <command>`, JSON out.

Cartouche Builder's Mac app runs these with the builder's Python and reads
one JSON object on stdout; what a command says along the way goes to
stderr. A command that cannot be done answers {"error": {"kind", "message"}}
with exit code 3 (2 for a request it does not understand); when the cause
is not one the builder knows ("engine", "failed", "unexpected"), the error
also says the exception's class, where the builder's code met it and its
errno (failure.py), which the app's measurements send. A full disk is
"no_space", in the player's words (disks.py). The looks at the library and at
the storage last as long as they have to, and say where they are as they go
(news.py). An install of a Mac app and its packing stop at the app's SIGTERM,
once what they wrote is removed: exit code 130, without an answer. The batches
themselves run as `cartouche-builder build`, which the app starts and follows
through status.json (status.py).

  library [--update]     the games, what is due and why, nxnative's commits;
                         starts the check of the NUPs new or changed (checks.py)
  status                 the batch running now, or the last one
  storage                what the builder keeps on the Mac, by size
  clean WHAT [PATH ...]  frees extracted files, IPA copies, folders or logs
  doctor                 this Mac's tools
  setup                  nxnative's checkout and its Python environment
  config [--set JSON]    the settings, changed by the keys of JSON
  follow ID on|off       follows a game, or leaves it out
  platform ID ios|mac on|off
                         builds a game for the iPhone (its IPA) or for this
                         Mac (its app) again, or no longer: never for neither
                         (what was built stays where it is)
  mount [sources|games]  connects the shares of the folders again, or that of
                         one alone
  mac-install TITLE_ID [--from FILE]
                         installs on this Mac the game's app a NAS keeps in one file,
                         or the one in FILE, which the app fetched from the iPhone's
                         games folder on one of the player's connections
  mac-pack TITLE_ID --into FOLDER
                         packs in one file in FOLDER the game's app the games folder
                         keeps as it is, for the app to send it to the iPhone's
                         games folder
  cheats-carry TITLE_ID --folder FOLDER --build BUILD --from OLD
                         makes the game's cheats of build OLD, in its cheats
                         FOLDER, for BUILD, the one installed on this Mac, with
                         nxnative's cheat_anchor.py and the game's code of both
                         (cheats.py)
  bundle-romfs --ipa IPA --romfs IMAGE
                         packages matching external game data without compiling
  queue                  the games asked for while a batch runs (queue.py)
  queue add [--force] ID ...
                         adds games to the batch running, after its own; it
                         answers "queued": false when none runs, for the app
                         to start one
  queue remove ID ...    takes games out of the queue, or of the batch: one
                         waiting is left out, one building stops
  prepare-mod FOLDER [--build COMMIT]
                         rewrites the code plugins of the mod in FOLDER for
                         the game's app nxnative's COMMIT built (modcode.py)
"""

from __future__ import annotations

import argparse
import contextlib
import json
import os
import signal
import sys
import threading
import time
import traceback
import zipfile
from dataclasses import asdict, fields
from pathlib import Path

from . import __version__, batch, checks, cheats, config as configs, disks, failure, fallback, handmade, ipa as ipas, macapps, modcode, news, schedule, shares, storage, build_for, titles, toolchain
from . import queue as queues
from . import status as statuses
from .engine import Commit, EngineError
from .i18n import language, t
from .impact import analyze
from .paths import Paths
from .planner import Plan
from .state import MacCopy, now_iso
from .workspace import free_gb

API_VERSION = 1
CHANGES_SHOWN = 40  # the newest commits shown for a game, of each kind


class BadRequest(Exception):
    pass


class Stopped(Exception):
    """The app stopped the command under way, which left nothing half done."""


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="cartouche-builder api", add_help=True)
    commands = parser.add_subparsers(dest="command", required=True)
    library_parser = commands.add_parser("library")
    library_parser.add_argument("--update", action="store_true")
    commands.add_parser("status")
    commands.add_parser("storage")
    clean_parser = commands.add_parser("clean")
    clean_parser.add_argument("what", choices=("extracted", "ipa_copies", "folders", "logs"))
    clean_parser.add_argument("paths", nargs="*")
    commands.add_parser("doctor")
    commands.add_parser("setup")
    config_parser = commands.add_parser("config")
    config_parser.add_argument("--set", metavar="JSON")
    follow_parser = commands.add_parser("follow")
    follow_parser.add_argument("title_id")
    follow_parser.add_argument("state", choices=("on", "off"))
    platform_parser = commands.add_parser("platform")
    platform_parser.add_argument("title_id")
    platform_parser.add_argument("platform", choices=("ios", "mac"))
    platform_parser.add_argument("state", choices=("on", "off"))
    mount_parser = commands.add_parser("mount")
    mount_parser.add_argument("folder", nargs="?", choices=("sources", "games"))
    install_parser = commands.add_parser("mac-install")
    install_parser.add_argument("title_id")
    install_parser.add_argument("--from", dest="source", type=Path)
    pack_parser = commands.add_parser("mac-pack")
    pack_parser.add_argument("title_id")
    pack_parser.add_argument("--into", required=True, type=Path)
    cheats_parser = commands.add_parser("cheats-carry")
    cheats_parser.add_argument("title_id")
    cheats_parser.add_argument("--folder", required=True, type=Path)
    cheats_parser.add_argument("--build", required=True)
    cheats_parser.add_argument("--from", dest="old", required=True)
    bundle_parser = commands.add_parser("bundle-romfs")
    bundle_parser.add_argument("--ipa", required=True, type=Path)
    bundle_parser.add_argument("--romfs", required=True, type=Path)
    queue_parser = commands.add_parser("queue")
    queue_actions = queue_parser.add_subparsers(dest="action")
    add_parser = queue_actions.add_parser("add")
    add_parser.add_argument("--force", action="store_true")
    add_parser.add_argument("title_ids", nargs="+")
    remove_parser = queue_actions.add_parser("remove")
    remove_parser.add_argument("title_ids", nargs="+")
    mod_parser = commands.add_parser("prepare-mod")
    mod_parser.add_argument("folder", type=Path)
    mod_parser.add_argument("--build")
    try:
        args = parser.parse_args(argv)
    except SystemExit as exit_:
        if exit_.code:
            return _answer({"error": {"kind": "bad_request", "message": "usage: cartouche-builder api " + " ".join(argv)}}, 2)
        return 0
    try:
        ctx = batch.context()
        handler = {
            "library": lambda: library(ctx, update=args.update),
            "status": lambda: {"status": statuses.read(ctx.paths)},
            "storage": lambda: survey_storage(ctx),
            "clean": lambda: clean(ctx, args.what, args.paths),
            "doctor": lambda: doctor(ctx),
            "setup": lambda: setup(ctx),
            "config": lambda: config(ctx, args.set),
            "follow": lambda: follow(ctx, args.title_id, args.state == "on"),
            "platform": lambda: platform(ctx, args.title_id, args.platform, args.state == "on"),
            "mount": lambda: mount(ctx, args.folder),
            "mac-install": lambda: mac_install(ctx, args.title_id, args.source),
            "mac-pack": lambda: mac_pack(ctx, args.title_id, args.into),
            "cheats-carry": lambda: cheats_carry(ctx, args.title_id, args.folder, args.build, args.old),
            "bundle-romfs": lambda: bundle_romfs(ctx, args.ipa, args.romfs),
            "queue": lambda: queue(ctx, args.action, getattr(args, "title_ids", []), getattr(args, "force", False)),
            "prepare-mod": lambda: prepare_mod(ctx, args.folder, args.build),
        }[args.command]
        with news.told() if args.command in ("library", "storage") else contextlib.nullcontext():
            return _answer({"api": API_VERSION, **handler()})
    except Stopped:
        # Without an answer: the app, which stopped it, waits for none
        # (Engine.decode).
        return 130
    except BadRequest as error:
        return _answer({"error": {"kind": "bad_request", "message": str(error)}}, 2)
    except batch.Busy as error:
        return _answer({"error": {"kind": "busy", "message": str(error)}}, 3)
    except batch.Blocked as error:
        return _answer({"error": {"kind": "blocked", "message": str(error)}}, 3)
    except EngineError as error:
        if disks.is_full(error):
            return _no_space(error, Paths.default().engine)
        return _answer({"error": {"kind": "engine", "message": error.words, **failure.describe(error)}}, 3)
    except modcode.NotReady as error:
        return _answer({"error": {"kind": "blocked", "message": str(error)}}, 3)
    except modcode.Failed as error:
        return _answer({"error": {"kind": "mod_code", "message": str(error)}}, 3)
    except storage.Refused as error:
        return _answer({"error": {"kind": "refused", "message": t("api.refused", path=error)}}, 3)
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as error:
        if disks.is_full(error):
            return _no_space(error, Paths.default().root)
        said = disks.lost(error) or schedule.refused(error) or f"{type(error).__name__}: {error}"
        return _answer({"error": {"kind": "failed", "message": said, **failure.describe(error)}}, 3)
    except Exception as error:  # noqa: BLE001 - the app reads an answer whatever went wrong
        # Its traceback goes where the app keeps what the engine says.
        traceback.print_exc(file=sys.stderr)
        return _answer({"error": {"kind": "unexpected", "message": f"{type(error).__name__}: {error}", **failure.describe(error)}}, 3)


def _no_space(error: BaseException, where: Path) -> int:
    """A full disk, in the player's words: which disk, and what is left on
    it. WHERE is what the builder was writing, when the error names nothing."""
    return _answer({"error": {"kind": "no_space", "message": disks.describe(error, where), **failure.describe(error)}}, 3)


def _answer(data: dict, code: int = 0) -> int:
    sys.stdout.write(json.dumps(data, ensure_ascii=False, default=str) + "\n")
    sys.stdout.flush()
    return code


def _say(message: str) -> None:
    print(message, file=sys.stderr, flush=True)


@contextlib.contextmanager
def _stoppable():
    """What the app stops with SIGTERM once the player presses Stop: the
    event it gives is set then, and the work, which looks at it, removes what
    it was writing and ends (Stopped). SIGTERM alone would end Python where
    it is: ditto would go on unpacking a game nobody waits for, and what it
    wrote would stay on the Mac."""
    stop = threading.Event()
    before = {number: signal.signal(number, lambda *_: stop.set()) for number in (signal.SIGTERM, signal.SIGINT)}
    try:
        yield stop
    except InterruptedError as error:
        if stop.is_set():
            raise Stopped from error
        raise
    finally:
        for number, handler in before.items():
            signal.signal(number, handler)


def cheats_carry(ctx: batch.Context, title_id: str, folder: Path, build: str, old: str) -> dict:
    """The game's cheats of build OLD, in FOLDER, made for BUILD, the one
    installed on this Mac (cheats.py): what it says along the way goes to
    stderr, for the app to show."""
    try:
        return cheats.carry(ctx, title_id, folder, build, old, log=_say)
    except cheats.Unasked as error:
        raise BadRequest(str(error)) from error


def prepare_mod(ctx: batch.Context, folder: Path, build: str | None) -> dict:
    """Rewrites the code plugins of the mod in FOLDER for the game's app that
    nxnative's commit BUILD made (its DMCommit): what the app's Mods page
    asks once a mod with code is added, and before a game starts whose app
    was built anew since (MacModCode.swift). It takes no lock: it changes
    nothing of the builder's, and a batch may run meanwhile."""
    if not folder.is_dir():
        raise BadRequest(f"no such folder: {folder}")
    prepared = modcode.prepare(ctx.paths, ctx.engine, folder, build, log=_say)
    return {"plugins": prepared.plugins, "nxnative": prepared.nxnative, "matched": prepared.matched}


def bundle_romfs(ctx: batch.Context, source: Path, image: Path) -> dict:
    """Import without a sources folder, nxnative checkout or build tools."""
    folder = ctx.config.path("games")
    if not folder:
        raise batch.Blocked(t("bundle.no_folder"))
    with batch.batch_lock(ctx.paths):
        shares.reconnect([folder], ctx.config.shares, log=lambda address: _say(t("batch.mounting", share=address)))
        if not os.path.isdir(folder):
            raise ValueError(t("bundle.no_folder"))
        target = ipas.bundle_romfs(source, image, folder, progress=_say)
    # For the app's measurements: the game by its title ID, the nxnative it
    # was built with and the complete IPA's size, never its name or path.
    info = ipas.read_info(target)
    try:
        size = target.stat().st_size
    except OSError:
        size = None
    return {"ipa": str(target), "title_id": info.title_id if info else None,
            "nxnative": info.short_commit if info else None, "bytes": size}


def mac_install(ctx: batch.Context, title_id: str, source: Path | None = None) -> dict:
    """Installs on this Mac the game's app the games folder keeps in one file
    (a NAS's), or makes this Mac's copy of it again of the newest build: in
    the Mac apps folder, in place of the game's app there, never while the
    game runs from it. What it does goes to stderr, for the app to show.

    With SOURCE, the game's app kept in that file, which the app fetched
    from the iPhone's games folder on one of the player's connections, where
    another Mac sent it: installed the same way, wherever the games folder
    keeps its own apps, and recorded nowhere, the builder having built
    nothing of it."""
    title_id = title_id.upper()
    if not titles.is_title_id(title_id):
        raise BadRequest(f"not a title ID: {title_id}")
    place = macapps.place(ctx.config)
    if source is not None:
        if not source.is_file():
            raise BadRequest(f"no such file: {source}")
        stem = source.name[: -len(macapps.PACKED_SUFFIX)] if source.name.endswith(macapps.PACKED_SUFFIX) else source.stem
        return _install_packed(ctx, place, title_id, source, macapps.find(place.installs, title_id), titles.label(stem))
    if not place.packed:
        raise batch.Blocked(t("mac.not_kept_packed"))
    shares.reconnect([place.library], ctx.config.shares, log=lambda address: _say(t("batch.mounting", share=address)))
    record = ctx.store.get(title_id)
    built, copied = record.mac, record.mac_copy
    packed = place.find(title_id, built.app if built else "")
    if packed is None:
        raise batch.Blocked(t("mac.no_packed"))
    copy = place.copy(title_id, copied.app if copied else "")
    shown = (built.name if built and built.name else "") or titles.label(packed.name[: -len(macapps.PACKED_SUFFIX)])
    return _install_packed(ctx, place, title_id, packed, copy, shown, built=built, records=True)


def _install_packed(ctx: batch.Context, place: macapps.Place, title_id: str, packed: Path, copy: Path | None, shown: str,
                    built=None, records: bool = False) -> dict:
    """The game's app kept in PACKED installed in the Mac apps folder, in
    place of COPY, the game's app there, if any; RECORDS it as this Mac's
    copy of the games folder's file, made of BUILT."""
    if copy is not None and macapps.running(copy):
        raise batch.Blocked(t("mac.install_running", name=shown))
    name = copy.name if copy is not None else macapps.target_name(place.installs, title_id, shown)
    total = macapps.unpacked_size(packed)
    # The copy it replaces gives its room back.
    free = free_gb(place.installs) + (macapps.size(copy) / 2**30 if copy is not None else 0)
    needed = total / 2**30 + ctx.config.min_free_gb
    if free < needed:
        raise batch.Blocked(t("mac.install_no_room", name=shown, needed=f"{needed:.0f}", free=f"{free:.0f}"))
    began = time.monotonic()
    last = [0.0]

    def told(done: int, all_: int) -> None:
        # Every second at most, and at the end.
        if done < all_ and time.monotonic() - last[0] < 1:
            return
        last[0] = time.monotonic()
        _say(t("mac.installing", name=shown, done=disks.decimal(done / 1e9), total=disks.decimal(all_ / 1e9)))

    with _stoppable() as stop:
        path = macapps.install(packed, place.installs, title_id, name, stop=stop, progress=told)
        # In its place: a Stop that comes now changes nothing.
        size = macapps.size(path)
        if records:
            ctx.store.mac_copied(title_id, MacCopy(app=path.name, folder=str(place.installs), built_at=built.built_at if built else "",
                                                   installed_at=now_iso(), size=size, commit=built.commit if built else ""))
    # For the app's measurements: the bytes and the time, never a name or a path.
    return {"app": {"name": path.name, "path": str(path), "size": size, "present": True},
            "title_id": title_id, "bytes": size, "seconds": round(time.monotonic() - began, 1)}


def mac_pack(ctx: batch.Context, title_id: str, folder: Path) -> dict:
    """Packs in one file in FOLDER, as a NAS keeps it, the game's app the
    games folder keeps as it is (on a disk of this Mac's own kind): for the
    app to send it to the iPhone's games folder, on one of the player's
    connections, beside the game's IPA. A games folder that keeps the apps in
    one file has that file already. An app a batch puts in the place of this
    one meanwhile leaves no file: the app asks again after the batch."""
    title_id = title_id.upper()
    if not titles.is_title_id(title_id):
        raise BadRequest(f"not a title ID: {title_id}")
    place = macapps.place(ctx.config)
    if place.packed:
        raise batch.Blocked(t("mac.kept_packed"))
    record = ctx.store.get(title_id)
    built = record.mac
    app = place.find(title_id, built.app if built else "")
    if app is None:
        raise batch.Blocked(t("mac.pack_missing"))
    info = macapps.read_info(app)
    shown = (built.name if built and built.name else "") or (info.name if info and info.name else "") or titles.label(app.stem)
    target = folder / macapps.packed_name(shown, title_id)
    needed = macapps.size(app) / 2**30 + ctx.config.min_free_gb
    free = free_gb(folder)
    if free < needed:
        raise batch.Blocked(t("mac.pack_no_room", name=shown, needed=f"{needed:.0f}", free=f"{free:.0f}"))
    began = time.monotonic()
    _say(t("mac.pack_for_iphone", name=shown))
    before = _app_state(app)
    with _stoppable() as stop:
        size = macapps.pack(app, target, stop=stop)
    if _app_state(app) != before:
        # Packed while a batch put a new build in its place: half of each.
        target.unlink(missing_ok=True)
        raise batch.Busy(t("mac.pack_changed", name=shown))
    # For the app's measurements: the bytes and the time, never a name or a path.
    return {"file": {"name": target.name, "path": str(target), "size": size, "present": True},
            "title_id": title_id, "bytes": size, "seconds": round(time.monotonic() - began, 1)}


def _app_state(app: Path) -> tuple:
    """What changes when another build of the game takes APP's place: the
    folder itself, and the commit its Info.plist names."""
    try:
        stat = app.stat()
    except OSError:
        return ()
    info = macapps.read_info(app)
    return stat.st_ino, stat.st_mtime_ns, info.commit if info else None, info.dirty if info else None


# ---- The games ------------------------------------------------------------------


def library(ctx: batch.Context, update: bool = False) -> dict:
    """Every game of the sources and of the games folder, as the app shows them."""
    status = statuses.read(ctx.paths)
    running = bool(status and status.get("running"))
    workspace = ctx.workspace
    data: dict = {
        # When nxnative was last reached (engine.py), and why it was not this
        # time: its error, the games planned from the commit this Mac has.
        # "checked", until January 2027, said when this was read: an older
        # library.json does not say it was reached.
        "reached": None,
        "unreached": None,
        "updated": False,
        "language": language(),
        "folders": folders(ctx),
        # The room the next build has, which says before a game is skipped
        # for it what is missing (batch.py, _make_room).
        "room": disks.room(workspace.root, ctx.config.min_free_gb, len(workspace.noted())),
        "engine": None,
        "problems": [],
        "issues": [],
        "notes": [],
        "games": [],
        # The NUPs waiting for their check, or being read (checks.py).
        "nup_checks": 0,
        # The games whose builds beside their files go to the games folder (handmade.py).
        "taking_in": 0,
    }
    away: list[EngineError] = []
    try:
        if update and not running:
            try:
                with batch.batch_lock(ctx.paths):
                    plan = batch.survey(ctx, update=True, log=_say, stay=away.append)
                data["updated"] = not away
            except batch.Busy:
                plan = batch.survey(ctx, update=False, log=_say)
        else:
            # While a batch runs, its builds use the disk: a dump whose folders
            # did not change is shown as its last walk found it, without a look
            # at each of its files, which took more than a quarter of an hour
            # (library.DumpWalks). The look after the batch walks it again.
            plan = batch.survey(ctx, update=False, log=_say, trust=running)
    except batch.Blocked as blocked:
        data["problems"] = str(blocked).splitlines()
        data["engine"], data["reached"] = engine_info(ctx, ctx.engine.head()), ctx.engine.reached
        games = ctx.config.path("games")
        data["games"] = ipa_only(ctx, set()) if games and os.path.isdir(games) else []
        _keep(ctx, data)
        return data
    data["engine"], data["reached"] = engine_info(ctx, plan.head), ctx.engine.reached
    if away:
        data["unreached"] = {"kind": "engine", "message": t("engine.meanwhile", why=away[0].words), **failure.describe(away[0])}
    # The build folders' drive, unplugged: the games are here to be looked at,
    # and no build can start.
    data["problems"] = ctx.config.gone()
    data["issues"] = plan.issues
    data["notes"] = [{"commit": c, "kind": k, "text": x} for c, k, x in plan.notes]
    building = {g["title_id"]: g for g in (status or {}).get("games", [])} if running else {}
    waiting: set[str] = set()
    if running:
        # The queue: games asked for wait their turn, and those taken out no longer do.
        asked = queues.read(ctx.paths)
        for title_id in asked["stop"]:
            if building.get(title_id, {}).get("state") == "queued":
                del building[title_id]
        waiting = {g["title_id"] for g in asked["games"] if g["batch"] == status.get("pid")} - set(building)
    place = macapps.place(ctx.config)
    copies = place.copies()
    checked = checks.states(ctx.paths, ctx.engine.root, [e.game for e in plan.entries], plan.head)
    taking = handmade.State.load(ctx.paths)
    for entry in plan.entries:
        news.at("api.game_json", entry.game.display_name)
        progress = building.get(entry.title_id)
        if progress is None and entry.title_id in waiting:
            progress = {"title_id": entry.title_id, "name": entry.game.display_name, "state": "queued"}
        data["games"].append(game_json(ctx, entry, progress, plan.profiles, place, copies, checked.get(entry.title_id), taking))
    # What nxnative's own commands built beside the games' files goes to the
    # games folder, in the background, while no batch runs (handmade.py).
    data["taking_in"] = sum(1 for e in plan.entries if e.handmade.due)
    if data["taking_in"] and not running:
        handmade.start(ctx.paths)
    # Each NUP new or changed is read whole in the background, while no
    # batch runs: one found damaged is built no longer (checks.py).
    data["nup_checks"] = sum(c["left"] for c in checked.values())
    if data["nup_checks"] and not running:
        checks.start(ctx.paths)
    data["games"] += ipa_only(ctx, {e.title_id for e in plan.entries}, plan, place, copies)
    data["games"].sort(key=lambda g: g["name"].casefold())
    _keep(ctx, data)
    return data


def _keep(ctx: batch.Context, data: dict) -> None:
    """library.json: what the app shows at once when it opens."""
    try:
        configs.write_json(ctx.paths.library, {"api": API_VERSION, **data}, mode=0o644)
    except OSError:
        pass


def engine_info(ctx: batch.Context, head: str | None) -> dict | None:
    if not head:
        return None
    when, subject = 0, ""
    try:
        out = ctx.engine.git("log", "-1", "--format=%ct%x1f%s", head, check=False).strip()
        stamp, _, subject = out.partition("\x1f")
        when = int(stamp) if stamp.isdigit() else 0
    except EngineError:
        pass
    # The nxnative the games are built from now (build_for.py): nxnative's,
    # the no-bc fork for an iPhone whose GPU reads no BC, or the player's.
    source = ctx.source or build_for.Source(ctx.config.engine_url, ctx.config.engine_branch, "custom" if build_for.custom(ctx.config) else "nxnative")
    info = {"head": head, "short": head[:12], "time": when, "subject": subject, "url": source.url, "branch": source.branch, "commit_url": commit_url(source.url),
            "kind": source.kind}
    if source.model:
        info["model"] = source.model
    if source.device:
        info["device"] = source.device
    # The branch's newest commit, when the checkout stays on an older one
    # because the newest does not build (fallback.py).
    latest = ctx.engine.latest()
    if latest and latest != head and latest in fallback.broken(ctx.paths):
        info.update({"latest": latest, "latest_short": latest[:12], "held": True})
    return info


def commit_url(url: str) -> str:
    """The web page of a commit, "{sha}" in place of its SHA, for a GitHub remote."""
    address = url.strip()
    if address.startswith("git@github.com:"):
        address = "https://github.com/" + address[len("git@github.com:") :]
    if not address.startswith("https://github.com/"):
        return ""
    return address.removesuffix(".git").rstrip("/") + "/commit/{sha}"


def folders(ctx: batch.Context) -> dict:
    config = ctx.config
    mounted = shares.mounts()
    found = {}
    for name in ("sources", "games", "keys", "workspace"):
        path = config.workspace_path(ctx.paths) if name == "workspace" else config.path(name)
        if path:
            news.at("api.folders", path.name, path)
        share = shares.share_of(path, mounted) if path else None
        known = next((address for point, address in config.shares.items() if path and (str(path) == point or str(path).startswith(point.rstrip("/") + "/"))), "")
        found[name] = {
            "path": str(path) if path else "",
            "present": bool(path and os.path.exists(path)),
            "share": share[1] if share else known,
            "mounted": bool(share),
        }
    found["remote"] = any(found[n]["share"] for n in ("sources", "games"))
    return found


def _commit(commit: Commit, kind: str) -> dict:
    return {"sha": commit.sha, "short": commit.short, "subject": commit.subject, "time": commit.time, "kind": kind}


def changes(impact) -> tuple[list[dict], dict]:
    if impact is None:
        return [], {"profile": 0, "named": 0, "shared": 0}
    shown: list[dict] = []
    seen: set[str] = set()
    for kind, commits in (("profile", impact.profile), ("named", impact.named), ("shared", impact.shared)):
        for commit in reversed(commits[-CHANGES_SHOWN:]):
            if commit.sha not in seen:
                seen.add(commit.sha)
                shown.append(_commit(commit, kind))
    shown.sort(key=lambda c: c["time"], reverse=True)
    return shown, {"profile": len(impact.profile), "named": len(impact.named), "shared": len(impact.shared)}


def icon(ctx: batch.Context, title_id: str) -> str:
    found = sorted(ctx.paths.icons.glob(f"{title_id}.*")) if ctx.paths.icons.is_dir() else []
    return str(found[0]) if found else ""


def state_of(entry, running: dict | None) -> str:
    if running and running.get("state") in ("building", "queued"):
        return running["state"]
    reason = entry.reasons[0] if entry.reasons else ""
    if entry.build:
        return "due"
    return {"failed_here": "failed", "not_selected": "not_followed", "no_platform": "not_followed", "no_profile": "no_profile",
            "damaged": "damaged"}.get(reason, "up_to_date")


def game_json(ctx: batch.Context, entry, running: dict | None, profiles: dict, place: macapps.Place | None = None, copies: dict | None = None,
              check: dict | None = None, taking: handmade.State | None = None) -> dict:
    """The game as the app shows it; CHECK, its NUP's check (checks.states);
    TAKING, what the take-in of the builds beside the games' files did."""
    game, record, made = entry.game, entry.record, entry.handmade
    # A build nxnative's own commands made, on its way to the games folder.
    build = made.build() if "ipa" in made.due else (record.build if record else None)
    attempt = record.attempt if record else None
    shown, counts = changes(entry.impact)
    ipa = made.ipa.path if "ipa" in made.due else entry.ipa
    return {
        "title_id": entry.title_id,
        "name": game.display_name,
        "kind": game.kind,
        "source": str(game.source),
        "source_size": game.size,
        # How many .nup files it is built from (nups.py), 0 for another kind.
        "nups": len(game.inputs) if game.kind == "nup" else 0,
        "followed": entry.selected,
        "profile": entry.title_id in profiles,
        "state": state_of(entry, running),
        "due": entry.build,
        "reasons": entry.reasons,
        "detail": entry.detail,
        "ipa": _ipa(ipa, entry.ipa_name, build),
        "build": _build(build),
        "attempt": asdict(attempt) if attempt else None,
        "changes": shown,
        "change_counts": counts,
        "aliases": ctx.config.aliases.get(entry.title_id, []),
        "icon": icon(ctx, entry.title_id),
        "progress": running,
        "platforms": platforms(ctx.config, entry.title_id),
        "mac": mac_json(ctx, entry.title_id, record, entry.mac_app, entry, place, copies),
        "check": check,
        "handmade": handmade.describe(made, taking or handmade.State.load(ctx.paths), entry.title_id),
        "crashing": entry.crashing,
    }


def platforms(config: configs.Config, title_id: str) -> dict:
    """Whether the game is built for the iPhone and for this Mac."""
    return {"ios": config.on_ios(title_id), "mac": config.on_mac(title_id)}


def mac_json(ctx: batch.Context, title_id: str, record, kept: Path | None, entry=None,
             place: macapps.Place | None = None, copies: dict | None = None) -> dict:
    """The game's Mac app (macapps.py): the games folder, which keeps it
    (KEPT: as it is, or in one file when PACKED), the app this Mac plays it
    from (the games folder's, or this Mac's copy of it, BEHIND when made of
    an older build), its last build, its last attempt that did not build,
    and whether the next batch builds it (after its IPA, or alone), with why."""
    place = place or macapps.place(ctx.config)
    built = record.mac if record else None
    if entry is not None and "app" in entry.handmade.due:
        built = entry.handmade.mac_build()
    attempt = record.mac_attempt if record else None
    copied = record.mac_copy if record else None
    pending = entry is not None and "app" in entry.handmade.due
    library = _mac_file(kept, built.app if built and not pending else "", built.size if built and kept is not None and built.app == kept.name else 0)
    if place.packed:
        copy = place.copy(title_id, copied.app if copied else "", copies)
        app = _mac_file(copy, "", copied.size if copied and copy is not None and copied.app == copy.name else 0)
        behind = _copy_behind(copy, built, copied)
    else:
        app, behind = library, False
    return {
        "folder": str(place.library),
        "packed": place.packed,
        "installs": str(place.installs),
        "library": library,
        "app": app,
        "behind": behind,
        "build": _mac_build(built),
        "attempt": asdict(attempt) if attempt else None,
        "due": bool(entry is not None and entry.mac),
        "alone": bool(entry is not None and entry.mac_only),
        "reason": entry.mac_reason if entry is not None else "",
        "detail": entry.mac_detail if entry is not None else "",
    }


def _mac_file(path: Path | None, name: str, size: int) -> dict | None:
    """The app or file PATH, of SIZE bytes when known; NAME, gone, when it
    is not there."""
    if path is None:
        return {"name": name, "path": "", "size": 0, "present": False} if name else None
    if not size:
        try:
            size = path.stat().st_size if path.is_file() else macapps.size(path)
        except OSError:
            size = 0
    return {"name": path.name, "path": str(path), "size": size, "present": True}


def _copy_behind(copy: Path | None, built, copied) -> bool:
    """Whether this Mac's COPY of the game's app was made of an older build
    than BUILT, the one the games folder keeps: by the build the builder
    made it of (COPIED), else by what its Info.plist says."""
    if copy is None or built is None:
        return False
    if copied is not None and copied.app == copy.name:
        return not copied.made_of(built)
    info = macapps.read_info(copy)
    if info is None:
        return True
    return ((info.commit or "")[:12] != built.commit[:12] or info.dirty != built.dirty
            or (info.chain or "") != built.chain or (info.version or "") != built.version)


def _mac_build(built) -> dict | None:
    if built is None:
        return None
    return {
        "commit": built.commit,
        "built_at": built.built_at,
        "version": built.version,
        "duration": built.duration,
        "chain": built.chain,
        "size": built.size,
        "dirty": built.dirty,
        "origin": built.origin,
        "source": built.source,
    }


def _ipa(path: Path | None, name: str, build) -> dict | None:
    if path is None:
        return {"name": name, "path": "", "size": 0, "present": False} if name else None
    try:
        size = path.stat().st_size
    except OSError:
        size = build.size if build else 0
    return {"name": path.name, "path": str(path), "size": size, "present": True}


def _build(build) -> dict | None:
    if build is None:
        return None
    return {
        "commit": build.commit,
        "built_at": build.built_at,
        "version": build.version,
        "duration": build.duration,
        "origin": build.origin,
        "toolchain": build.toolchain,
        "chain": build.chain,
        "size": build.size,
        "dirty": build.dirty,
        "source": build.source,
    }


def ipa_only(ctx: batch.Context, known: set[str], plan: Plan | None = None,
             place: macapps.Place | None = None, copies: dict | None = None) -> list[dict]:
    """The games of the games folder whose sources are not in the sources
    folder (moved, or never there): shown, never built, with what nxnative
    changed since their IPA. KNOWN: the games of PLAN, which there is none of
    while the builder cannot look at the sources."""
    games = ctx.config.path("games")
    if games is None:
        return []
    news.at("api.ipa_only", games.name, games)
    if not os.path.isdir(games):
        return []
    try:
        candidates = sorted(p for p in games.iterdir() if p.suffix.lower() == ".ipa" and p.is_file() and not p.name.startswith("."))
    except OSError:
        return []
    found: dict[str, dict] = {}
    head, profiles, crashing = (plan.head, plan.profiles, plan.crashing) if plan else (None, {}, ctx.crashing)
    place = place or macapps.place(ctx.config)
    copies = place.copies() if copies is None else copies
    kept = place.index()
    for path in candidates:
        ids = [i for i in titles.ids_in_name(path.name) if titles.is_title_id(i)]
        if ids and (ids[0] in known or ids[0] in found):
            continue
        info = ipas.read_info(path)
        title_id = (info.title_id if info and info.title_id else (ids[0] if ids else None))
        if not title_id or title_id in known or title_id in found:
            continue
        record = ctx.store.get(title_id)
        build = record.build
        commit = (info.commit if info else None) or (build.commit if build else "")
        shown, counts = [], {"profile": 0, "named": 0, "shared": 0}
        if plan and commit:
            base = plan.history.resolve(commit)
            if base in plan.history:
                impact = analyze(plan.history.since(base), [title_id], plan.matcher)[title_id]
                shown, counts = changes(impact)
        name = (profiles[title_id].name if title_id in profiles and profiles[title_id].name else "") or (info.name if info and info.name else titles.label(path.name))
        built_at = build.built_at if build else (info.built.astimezone().isoformat() if info and info.built else "")
        found[title_id] = {
            "title_id": title_id,
            "name": name,
            "kind": "ipa",
            "source": "",
            "source_size": 0,
            "nups": 0,
            "followed": ctx.config.selected(title_id),
            "profile": title_id in profiles,
            "state": "no_source",
            "due": False,
            "reasons": ["no_source"],
            "detail": t("api.no_source"),
            "ipa": {"name": path.name, "path": str(path), "size": path.stat().st_size, "present": True},
            "build": _build(build) or {"commit": commit or "", "built_at": built_at, "version": (info.version if info else "") or "", "duration": 0, "origin": "ipa", "toolchain": "", "chain": (info.chain if info else "") or "", "size": path.stat().st_size, "dirty": bool(info and info.dirty), "source": ""},
            "attempt": None,
            "changes": shown,
            "change_counts": counts,
            "aliases": ctx.config.aliases.get(title_id, []),
            "icon": icon(ctx, title_id),
            "progress": None,
            "platforms": platforms(ctx.config, title_id),
            "mac": mac_json(ctx, title_id, record, place.find(title_id, record.mac.app if record.mac else "", kept), place=place, copies=copies),
            "check": None,
            "handmade": None,
            "crashing": crashing.told(title_id, commit, None, head, crashing.older(title_id, head)),
        }
    return list(found.values())


# ---- The rest -------------------------------------------------------------------


def survey_storage(ctx: batch.Context) -> dict:
    names = {tid: r.build.name for tid, r in ctx.store.all().items() if r.build and r.build.name}
    try:
        cached = json.loads(ctx.paths.library.read_text(encoding="utf-8"))
        names.update({g["title_id"]: g["name"] for g in cached.get("games", []) if isinstance(g, dict) and g.get("name")})
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return {"storage": storage.survey(ctx.config, ctx.paths, names, ctx.store.all())}


def clean(ctx: batch.Context, what: str, paths: list[str]) -> dict:
    # Never while a batch runs: it may be using the folders.
    with batch.batch_lock(ctx.paths):
        result = storage.clean(ctx.config, ctx.paths, what, paths)
    return {"cleaned": result}


def doctor(ctx: batch.Context) -> dict:
    root = ctx.engine.root if ctx.engine.present else None
    checks = toolchain.doctor(ctx.paths, root)
    return {
        "checks": [
            {"key": c.key, "label": t(f"check.{c.key}"), "ok": c.ok, "found": c.found, "fix": c.fix, "command": c.command, "blocking": c.blocking}
            for c in checks
        ],
        "ready": not toolchain.blocking(checks),
        "engine": ctx.engine.present,
        # The Xcode nxnative builds the shaders with: the app's setup asks
        # to update an older one before any build (MacSetup.swift).
        "xcode": toolchain.wanted_xcode(root),
    }


def setup(ctx: batch.Context) -> dict:
    with batch.batch_lock(ctx.paths):
        _say(t("batch.cloning_engine") if not ctx.engine.present else t("batch.updating_engine"))
        batch.update_engine(ctx)
        toolchain.ensure_python(ctx.paths, ctx.engine.requirements, log=_say)
        toolchain.write_dotnet_lock(ctx.paths)
    return doctor(ctx)


def config(ctx: batch.Context, changes_json: str | None) -> dict:
    config = ctx.config
    if changes_json:
        try:
            changes = json.loads(changes_json)
        except ValueError as error:
            raise BadRequest(f"--set: {error}") from error
        if not isinstance(changes, dict):
            raise BadRequest("--set: a JSON object of settings")
        known = {f.name: f for f in fields(configs.Config)}
        before = (config.schedule, config.schedule_hour, config.schedule_minute)
        for key, value in changes.items():
            if key not in known or key == "version":
                raise BadRequest(t("cli.unknown_key", key=key, keys=", ".join(sorted(known))))
            current = getattr(config, key)
            if isinstance(current, bool) != isinstance(value, bool) or (isinstance(current, (str, int, list, dict)) and not isinstance(value, type(current))):
                raise BadRequest(t("cli.bad_value", key=key))
            setattr(config, key, value)
        if not config.ios and not config.mac:
            # Every game built for neither: what stops following them all is
            # the Library, not a setting.
            raise BadRequest(t("api.no_platform"))
        if (config.schedule, config.schedule_hour, config.schedule_minute) != before:
            schedule.save(ctx.paths, config)
        else:
            configs.save(ctx.paths, config)
    elif config.schedule:
        # The app reads its settings as it opens: the nightly run then follows
        # the app and its Python wherever they are now. The agent is written
        # only when it changed.
        schedule.follow_app(ctx.paths, config)
    # Nothing here looks at the player's folders: on a NAS that does not
    # answer, the app would open without its settings.
    return {
        "config": asdict(config),
        "builder": {
            "version": __version__,
            "home": str(ctx.paths.root),
            "workspace": str(config.workspace_path(ctx.paths)),
            "default_workspace": str(ctx.paths.workspace),
            "mac_apps": str(config.mac_apps_path()),
            "default_mac_apps": str(configs.default_mac_apps()),
            "python": sys.executable,
            "scheduled": bool(schedule.installed()),
        },
    }


def follow(ctx: batch.Context, title_id: str, followed: bool) -> dict:
    if not titles.is_title_id(title_id):
        raise BadRequest(t("cli.bad_ids", ids=title_id))
    ctx.config.follow(title_id, followed)
    configs.save(ctx.paths, ctx.config)
    return {"followed": followed, "title_id": title_id.upper()}


def platform(ctx: batch.Context, title_id: str, which: str, on: bool) -> dict:
    """Builds the game for WHICH ("ios" or "mac") again, or no longer; a
    game built for neither is one no longer followed (follow)."""
    if not titles.is_title_id(title_id):
        raise BadRequest(t("cli.bad_ids", ids=title_id))
    title_id = title_id.upper()
    other = platforms(ctx.config, title_id)["mac" if which == "ios" else "ios"]
    if not on and not other:
        raise BadRequest(t("api.last_platform"))
    ctx.config.set_platform(title_id, which, on)
    configs.save(ctx.paths, ctx.config)
    return {"title_id": title_id, "platforms": platforms(ctx.config, title_id), "followed": ctx.config.selected(title_id)}


def queue(ctx: batch.Context, action: str | None, title_ids: list[str], force: bool) -> dict:
    ids = [i.upper() for i in title_ids]
    bad = [i for i in ids if not titles.is_title_id(i)]
    if bad:
        raise BadRequest(t("cli.bad_ids", ids=", ".join(bad)))
    answer: dict = {}
    if action == "add":
        answer["queued"] = queues.add(ctx.paths, ids, force=force)
    elif action == "remove":
        queues.remove(ctx.paths, ids)
    answer["queue"] = queues.read(ctx.paths)
    answer["running"] = bool(queues.running(ctx.paths))
    return answer


def mount(ctx: batch.Context, folder: str | None = None) -> dict:
    """Has macOS connect again the shares the player's folders are on, or
    that of FOLDER alone: another NAS that does not answer takes minutes."""
    names = (folder,) if folder else ("sources", "games")
    found = [p for p in map(ctx.config.path, names) if p]
    shares.reconnect(found, ctx.config.shares, log=lambda address: _say(t("batch.mounting", share=address)))
    return {"folders": folders(ctx)}
