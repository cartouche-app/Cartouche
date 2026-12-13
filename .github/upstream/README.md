# Upstream

Cartouche is built on projects that others maintain: LiveContainer and SideStore, with our patches, dylibify and SMBClient, pinned as submodules ([app/README.md](../../app/README.md#pinned-sources)), and nxnative's game profiles, pinned by a commit ([`catalog/nxnative.commit`](../../catalog/nxnative.commit)). Each month, each of them moves to its upstream's newest commit ([decision 194](../../docs/decisions/194.md)), so that Cartouche never falls far behind, and a branch rewritten upstream is seen within a month. nxnative's catalog may also move between two firsts, when the owner chooses it, as on 13 December 2026, in a pull request that goes as a monthly one; the next move stays on the first ([decision 228](../../docs/decisions/228.md)).

## The monthly report

On the first of each month, the [Upstream workflow](../workflows/upstream.yml) runs [`upstream.py`](upstream.py) `status`. Its summary, and its artifact `upstream-report` (Markdown and JSON, kept 90 days), say for each project:

- the pinned commit, the tip of the branch Cartouche follows (the submodule's `branch` in `.gitmodules`, else the upstream's default branch; nxnative's `main`) and how many commits apart, with LiveContainer's, SideStore's, dylibify's and SMBClient's commits listed;
- whether the branch still holds the pinned commit: a branch rewritten upstream leaves it orphaned, as SideStore's was on 7 November 2026, and a commit no branch holds may stop being served, which would fail every checkout of the submodules;
- for LiveContainer and SideStore, which of our patches still apply to the tip as [`prepare.sh`](../../app/scripts/prepare.sh) applies them, with GNU patch: each one, after those before it, that applies cleanly, only with fuzz, or not at all, with the files it can no longer find or no longer applies to;
- for nxnative, whether [`nxnative_games.py`](../../catalog/tools/nxnative_games.py) still reads its profiles at the tip, and the games the tip adds and removes. nxnative's commits are only counted: their subjects name other apps that run its games, which this repository never names.

It only reads: it moves nothing, needs no secret and fails only when it cannot run. Run it from **Actions › Upstream › Run workflow** at any time, or locally: `python3 .github/upstream/upstream.py status` (`--only LiveContainer` for one project).

## Moving a pin

Each project behind its upstream moves in a pull request of its own, from a branch of main:

1. `python3 .github/upstream/upstream.py move LiveContainer` (or `SideStore`, `dylibify`, `SMBClient`, `nxnative`). For a submodule, it checks out the tip of its branch, stages it, and writes the commit and its date in the table of [app/README.md](../../app/README.md#pinned-sources), which a test checks against the submodules. For nxnative, it writes `catalog/nxnative.commit` and `catalog/nxnative.json`, from `nxnative_games.py` at that commit. `--to COMMIT` moves to another commit than the tip.
2. The patches, for LiveContainer and SideStore: `app/scripts/prepare.sh` stops at the first one that no longer applies (the report lists them all). Port each, in order:
   - `upstream.py tree LiveContainer /tmp/lc --before 0012` copies the newly pinned sources into `/tmp/lc` (SideStore's with SideSign and minimuxer), as a git repository with every patch before `0012` applied, a commit each;
   - apply what still applies of the patch (`patch -p1 --merge -d /tmp/lc -i "$PWD/app/patches/livecontainer/0012-….patch"`: patch opens the file once in `/tmp/lc`), and make it do on the new sources what it did, and nothing more;
   - `upstream.py rewrite app/patches/livecontainer/0012-….patch /tmp/lc` writes the patch again from the changes since the last commit, keeping its header (its author, date and explanation) and its signature. When the port changes what the patch does, its explanation, and its row of [app/patches/README.md](../../app/patches/README.md), say so.

   A patch that applies only with fuzz is written again the same way, so that next month starts from patches that apply cleanly. A patch whose change upstream now makes is removed, with its row of app/patches/README.md.
3. For nxnative: when `nxnative_games.py` no longer reads the new profiles, it follows them in the same pull request, with its test. The [Covers](../workflows/covers.yml) workflow, run from main with the branch's name, finds the covers of the games it adds and keeps them on `catalog-covers/<branch>`: its `catalog/covers.json` joins the pull request.
4. The pull request, *Upstream: LiveContainer at f7965ef8*, lists the upstream's commits since the pin (the report's list) and what each port changed. Its CI applies the patches and builds the app. Run the [Full test pass](../full-pass/README.md) on its branch (**Actions › Full test pass › Run workflow**). It merges like any change, once its CI is green and its pass has passed, and reaches players with the next version, whose trials on real devices it goes through. A pull request that changes what players see, as the games of the catalog do, also waits for the owner's approval of its screenshots ([AGENTS.md](../../AGENTS.md)).

A pin that its branch no longer holds moves first, to the commit of the branch that carries the same changes, as SideStore's did in [#415](https://github.com/cartouche-app/Cartouche/pull/415).

## Tests

In the CI's Workflow audit: `python3 -m unittest discover -s .github/upstream -v`, against upstream repositories the tests make, with no network (the workflow's test needs PyYAML).
