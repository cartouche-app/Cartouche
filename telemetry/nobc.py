#!/usr/bin/env python3
"""Sums up, for the developers of nxnative-nobc, a separate fork of nxnative
by mianmuhammadse, what Cartouche's players measured of the games built from
it in the last 28 days: the page the nxnative-nobc page workflow puts on the
branch nxnative-nobc-measurements each Thursday (.github/workflows/nobc.yml,
telemetry/README.md#nxnative-nobcs-page, docs/decisions/205.md).

nxnative refuses a GPU that reads no BC texture, an A16's or older;
nxnative-nobc converts those textures for it (docs/decisions/150.md). On such
a GPU, Cartouche reads in each game's executable whether its build converts
them, and says so in the session (bcTextures, launcher/Sources/
CartoucheBCConversion.swift): the sessions of the builds that convert are
this page's. On a Mac, the Macs whose Cartouche Builder builds the games
from nxnative-nobc, as Build for chooses it for an iPhone without BC, say so
as they start (builder.opened's noBC): the games played there, what
Cartouche's console measured of them, and the builds there, of IPAs and of
Mac apps, are this page's too.

The page is nxnative's page (nxnative.py) for those sessions and Macs alone:
the same lines and the same figures, by game, by game and model, by game and
commit, the crashes several installs shared, the devices and the Macs. Every
line, and every figure, sums up at least three installs, or three Macs, as
everything the project publishes does (docs/privacy.md): a smaller group is
left out, and no install's or session's number is ever written. Set apart,
as on nxnative's page: the sessions whose game process ran without
Increased Memory Limit, which is Cartouche's doing, and those of builds with
changes of their own.

It reads the D1 database through Cloudflare's API, with the secrets
CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID, and does nothing without
them. It writes the page as README.md into --out, says what it found in the
job's summary, and sets the job's output written to true or false.

    python3 telemetry/nobc.py --catalog catalog --out build/nobc

Python's standard library only.
"""

from __future__ import annotations

import argparse
import datetime as dt
import os
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from nxnative import (  # noqa: E402
    EVENTS, MAC, MIN_INSTALLS, ON_A_MAC, SESSIONS, WITHOUT_IML_MIB, Builds, Catalog, Group, commits_text,
    chains_text, crashes, builds, installs_text, listed, macs_text, once, played, read, table,
)
from sheets import API, DATABASE, WINDOW_DAYS, Cloudflare, Refused, number, reads_bc  # noqa: E402

BRANCH = "nxnative-nobc-measurements"
ENGINE = "nxnative-nobc"
FORK = "https://github.com/mianmuhammadse/nxnative-nobc"
# nxnative's page, whose columns this page's mean.
NXNATIVES_PAGE = "https://github.com/cartouche-app/Cartouche/blob/nxnative-measurements/README.md"

IPAS = Builds("builder.built", "builder.failed", "IPA", f"IPAs built on players' Macs, by {ENGINE} commit",
              f"Cartouche Builder builds players' games with {ENGINE}'s build script, on the Macs that build from it.",
              f"No {ENGINE} commit was built on {MIN_INSTALLS} Macs or more.", ENGINE)
MAC_APPS = Builds("builder.macBuilt", "builder.macFailed", "Mac app", f"Mac apps built on players' Macs, by {ENGINE} commit",
                  "Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and "
                  "files, after its IPA or alone.",
                  f"No {ENGINE} commit was built for the Mac on {MIN_INSTALLS} Macs or more.", ENGINE)


def converts(session: dict) -> bool:
    """Whether the session's build converts the BC textures for a GPU that
    reads none, as Cartouche read it on such a GPU."""
    return session.get("bc") == "converted"


def set_apart(session: dict) -> str | None:
    """Why a session does not count for nxnative-nobc, if it does not: as on
    nxnative's page, but the GPU, which is the fork's reason to be."""
    process, limit = number(session.get("processLimit")), number(session.get("limitMiB"))
    if process is not None and process <= WITHOUT_IML_MIB and (limit or 0) > process:
        return "memory"
    if session.get("changed") in (1, True):
        return "changed"
    return None


def nobc_macs(events: list[dict]) -> set[str]:
    """The Macs whose Cartouche Builder builds from nxnative-nobc, as each
    last started."""
    return {e["install"] for e in once([e for e in events if e.get("name") == "builder.opened"], lambda e: e["install"])
            if e.get("noBC") in (1, True)}


def page(catalog: Catalog, sessions: list[dict], events: list[dict], first: dt.date, last: dt.date) -> tuple[str, list[str]]:
    """The page, and the lines of the job's summary."""
    sessions = once(sessions, lambda s: (s["install"], s["session"]))
    for s in sessions:
        s["game"] = catalog.game(s.get("game"))
    macs = nobc_macs(events)
    phones = [s for s in sessions if not MAC.match(s.get("device") or "") and converts(s)]
    on_macs = [s for s in sessions if MAC.match(s.get("device") or "") and s["install"] in macs]
    on_fork = [e for e in events if e["install"] in macs]
    # The page says the days it has measurements of, within the 28.
    days = sorted(r["day"] for r in phones + on_macs + on_fork if r.get("day"))
    since = days[0] if days else first.isoformat()

    apart = Counter()
    apart_installs: dict[str, set] = defaultdict(set)
    kept = []
    for s in phones:
        reason = set_apart(s)
        if reason:
            apart[reason] += 1
            apart_installs[reason].add(s["install"])
        elif s.get("game"):
            kept.append(s)

    by_game: dict[tuple, Group] = defaultdict(lambda: Group([]))
    by_model: dict[tuple, Group] = defaultdict(lambda: Group([]))
    by_commit: dict[tuple, Group] = defaultdict(lambda: Group([]))
    for s in kept:
        by_game[(s["game"],)].sessions.append(s)
        by_model[(s["game"], s.get("device") or "")].sessions.append(s)
        if s.get("nxnative"):
            by_commit[(s["game"], s["nxnative"])].sessions.append(s)

    installs = {s["install"] for s in phones}
    lines = [
        f"# {ENGINE}'s games on players' iPhones and Macs",
        "",
        f"What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of the games built "
        f"from [{ENGINE}]({FORK}), a separate fork of nxnative by mianmuhammadse, from {since} to {last}: on their "
        "iPhones and iPads whose GPU reads no BC texture, the sessions of the builds that convert those textures for "
        f"it, and on the Macs that build from {ENGINE}, summed up for its developers each Thursday. How, and what is "
        "left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md"
        "#nxnative-nobcs-page).",
        "",
    ]
    if len(installs) >= MIN_INSTALLS:
        named = sum(1 for s in kept if s.get("nxnative"))
        hours = sum(number(s.get("minutes")) or 0 for s in phones) / 60
        lines += [f"{len(phones)} game sessions of such builds from {installs_text(len(installs))}, {hours:,.1f} hours "
                  f"of play. {named} of the {len(kept)} sessions that count name their commit."]
    else:
        lines += [f"Builds that convert were played on {installs_text(len(installs))}: too few to say more of them."]
    lines += [
        f"Every line, and every figure, sums up at least {MIN_INSTALLS} installs, or {MIN_INSTALLS} Macs: a smaller "
        "group is left out, and a figure fewer of them gave shows –. Each column means what it means on "
        f"[nxnative's page]({NXNATIVES_PAGE}#how-it-is-summed-up), and is summed up the same way.",
        "",
    ]
    if apart:
        said = {"memory": "whose game process ran without Increased Memory Limit, which is Cartouche's doing",
                "changed": "of builds with changes of their own"}
        lines += ["Set apart: " + "; ".join(
            f"{apart[reason]} sessions {said[reason]}, from {installs_text(len(apart_installs[reason]))}"
            if len(apart_installs[reason]) >= MIN_INSTALLS else f"sessions {said[reason]}, from {installs_text(1)}"
            for reason in ("memory", "changed") if apart[reason]) + ".", ""]

    lines += table("By game", ["Game", ENGINE], by_game,
                   lambda key, group: [catalog.name(key[0]), commits_text(group)],
                   f"No game was played from a build that converts on {MIN_INSTALLS} installs or more.")
    lines += table("By game and model", ["Game", "Model", ENGINE], by_model,
                   lambda key, group: [catalog.name(key[0]), f"`{key[1]}`", commits_text(group)],
                   f"No game was played from a build that converts on {MIN_INSTALLS} installs or more of one model.")
    lines += table(f"By game and {ENGINE} commit", ["Game", ENGINE, "Shader chain"], by_commit,
                   lambda key, group: [catalog.name(key[0]), f"`{key[1]}`", chains_text(group)],
                   f"No game was played from one {ENGINE} commit on {MIN_INSTALLS} installs or more.")
    lines += crashes(catalog, kept, ENGINE)
    lines += devices(events, phones)
    lines += [f"## Macs that build from {ENGINE}", "",
              f"The Macs whose Cartouche Builder builds the games from {ENGINE}, as **Build for** chooses it for an "
              f"iPhone without BC, as each last started: {macs_text(len(macs))}.", ""]
    lines += played(catalog, on_fork, set())
    measured: dict[tuple, Group] = defaultdict(lambda: Group([]))
    for s in on_macs:
        if s.get("game") and s.get("changed") not in (1, True):
            measured[(s["game"],)].sessions.append(s)
    lines += table("Measured on players' Macs", ["Game", ENGINE], measured,
                   lambda key, group: [catalog.name(key[0]), commits_text(group)],
                   f"No game was measured on {MIN_INSTALLS} Macs or more.",
                   about="What Cartouche's console on the Mac read of each game played there, in the log the game's "
                         "app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install "
                         "does.",
                   columns=ON_A_MAC)
    lines += builds(on_fork, set(), IPAS)
    lines += builds(on_fork, set(), MAC_APPS)
    lines += [
        "## How it is summed up",
        "",
        "- A session counts here when Cartouche read, in the executable of the game's build, that it converts the BC "
        "textures for a GPU that reads none, as builds of nxnative-nobc do: `DM_NO_BC_ASTC` for a game drawn with "
        "NVN, `[vk] no BC:` for one drawn with Vulkan. Cartouche reads it only on such a GPU, an A16's or older: on "
        "another, a build of nxnative-nobc takes nxnative's own path, and Cartouche does not tell it from "
        "nxnative's, so its sessions are not here.",
        f"- A Mac counts here when its Cartouche Builder builds from {ENGINE}, as **Build for** chooses it for an "
        "iPhone without BC, the model chosen or a paired iPhone, as it last started; one that names a repository "
        "under **Advanced** is another fork, and is not here. Its plays, its sessions and its builds count, as on "
        "nxnative's page, but the builds the player stopped and the errors of Cartouche Builder's own code.",
        f"- A session's commit is the first 12 digits of `DMCommit` in the game's `Info.plist`, {ENGINE}'s own "
        "commit; its shader chain, those of `DMChain` beside it.",
        "- An install is one copy of Cartouche on one iPhone or iPad, under a random number it changes every 13 "
        "months or when its player erases what it sent; a Mac is one copy of Cartouche Builder. Neither number is "
        f"ever written here, and a commit, a shader chain, a model or a step fewer than {MIN_INSTALLS} share is not "
        "named.",
        "",
    ]
    # The job's summary is public too: what fewer than MIN_INSTALLS did is not counted there either.
    sessions_text = f"{len(phones)} sessions" if len(installs) >= MIN_INSTALLS else "Sessions"
    summary = [f"## {ENGINE}'s page, {first} to {last}", "",
               f"{sessions_text} of builds that convert, from {installs_text(len(installs))}; "
               f"{sum(1 for g in by_game.values() if len(g.installs) >= MIN_INSTALLS)} games, "
               f"{sum(1 for g in by_model.values() if len(g.installs) >= MIN_INSTALLS)} lines by model and "
               f"{sum(1 for g in by_commit.values() if len(g.installs) >= MIN_INSTALLS)} by commit "
               f"on {MIN_INSTALLS} installs or more; {macs_text(len(macs))} build from {ENGINE}.", ""]
    return "\n".join(lines), summary


def devices(events: list[dict], phones: list[dict]) -> list[str]:
    """The iPhones without BC of the installs that started Cartouche, as each
    last did, and the models of those that played a build that converts."""
    last = [e for e in once([e for e in events if e.get("name") == "app.opened"], lambda e: e["install"])
            if not reads_bc(e.get("device"))]
    lines = ["## Devices", "",
             "The installs on iPhones whose GPU reads no BC texture (A16 and older) that started Cartouche, as each "
             f"last did: {installs_text(len(last))}.", ""]
    if len(last) >= MIN_INSTALLS:
        models = Counter(e.get("device") or "" for e in last)
        lines.append("- Models: " + listed(f"`{m}` {n}" for m, n in sorted(models.items(), key=lambda mn: (-mn[1], mn[0]))
                                           if n >= MIN_INSTALLS) + ".")
        ios = Counter(".".join((e.get("ios") or "").split(".")[:2]) for e in last)
        lines.append("- iOS: " + listed(
            f"{v} {n}" for v, n in sorted(ios.items(), key=lambda vn: [int(x) for x in vn[0].split(".") if x.isdigit()])
            if n >= MIN_INSTALLS and v) + ".")
    played_on: dict[str, set] = defaultdict(set)
    for s in phones:
        played_on[s.get("device") or ""].add(s["install"])
    if len({s["install"] for s in phones}) >= MIN_INSTALLS:
        lines.append("- The models that played a build that converts: " + listed(
            f"`{m}` {len(i)}" for m, i in sorted(played_on.items(), key=lambda mi: (-len(mi[1]), mi[0]))
            if len(i) >= MIN_INSTALLS and m) + ".")
    return lines + [""]


def run(catalog: Path, out: Path, today: dt.date, cloudflare: Cloudflare) -> list[str]:
    """Writes the page into out; returns the lines of the job's summary."""
    first, last = today - dt.timedelta(days=WINDOW_DAYS), today - dt.timedelta(days=1)
    database = cloudflare.database(DATABASE)
    sessions = read(cloudflare, database, SESSIONS, first, last)
    events = read(cloudflare, database, EVENTS, first, last)
    text, summary = page(Catalog(catalog), sessions, events, first, last)
    out.mkdir(parents=True, exist_ok=True)
    (out / "README.md").write_text(text, encoding="utf-8")
    return summary + [f"The page goes on the branch `{BRANCH}`."]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--catalog", type=Path, default=Path("catalog"))
    parser.add_argument("--out", type=Path, required=True, help="where the page is written, as README.md")
    parser.add_argument("--today", type=dt.date.fromisoformat, default=dt.datetime.now(dt.timezone.utc).date(),
                        help="the day of the run, in UTC: the sessions of the 28 days before it count")
    args = parser.parse_args(argv)

    def output(written: bool) -> None:
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as file:
                file.write(f"written={'true' if written else 'false'}\n")

    token, account = os.environ.get("CLOUDFLARE_API_TOKEN"), os.environ.get("CLOUDFLARE_ACCOUNT_ID")
    if not token or not account:
        print("::notice::CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID are not set: no measurement was read.")
        output(False)
        return 0
    cloudflare = Cloudflare(account, token, os.environ.get("CLOUDFLARE_API") or API)
    try:
        lines = run(args.catalog, args.out, args.today, cloudflare)
    except Refused as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    print("\n".join(lines))
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as file:
            file.write("\n".join(lines) + "\n")
    output(True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
