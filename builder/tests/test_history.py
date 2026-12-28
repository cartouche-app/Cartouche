"""nxnative's history, read from git once for all the games (history.py), and
the reading of a library that asks for it: git itself says what is right."""

import contextlib
import io
import json
import subprocess
import unittest
from unittest import mock

from cartouche_builder import api, config as configs
from cartouche_builder.engine import Engine
from cartouche_builder.history import History
from cartouche_builder.impact import Matcher
from cartouche_builder.paths import Paths
from cartouche_builder.state import Build, Store

from support import Home, commit, git, make_dump, make_engine_remote, make_ipa

GAMES = {f"01000000000{number:02}000": f"Tale {number:02}" for number in range(1, 9)}


class Histories(Home):
    """A history with a branch merged late, whose commits are older than some
    of main's, and a commit newer than the checkout's, which a batch may hold
    back (fallback.py)."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", GAMES)
        commit(self.remote, "Pools are walked once", {"dm/gfx/pool.c": "1"})
        git(self.remote, "checkout", "-q", "-b", "side")
        commit(self.remote, "Tale 02's shadows", {"dm/gfx/shadow.c": "1", "docs/shadows.md": "1"})
        git(self.remote, "checkout", "-q", "main")
        for number in (3, 4):
            commit(self.remote, f"Tale {number:02} registers its update\n\nFront-ends: new: updates", {f"dm/games/01000000000{number:02}000/patches.py": "1"})
        git(self.remote, "merge", "-q", "--no-ff", "-m", "Merge side", "side")
        self.head = commit(self.remote, "Smoother sound", {"dm/host/sound.c": "1"})
        self.newer = commit(self.remote, "Faster fonts", {"dm/host/font.c": "1"})
        self.engine = Engine(self.tmp / "engine", str(self.remote), "main")
        self.engine.update()
        self.engine.move(self.head)
        self.all = self.engine.git("rev-list", self.newer).split()
        self.history = History(self.engine, self.head)

    def test_the_commits_since_each_are_gits_in_its_order(self):
        self.assertEqual(len(self.all), 8)
        for base in self.all[1:]:
            since = self.history.since(base)
            self.assertEqual([c.sha for c in since], self.engine.git("log", "--reverse", "--format=%H", f"{base}..{self.head}").split())
            for found in since:
                self.assertEqual(found.message.strip(), self.engine.git("show", "-s", "--format=%B", found.sha).strip())
                self.assertEqual(found.files, [] if "Merge" in found.message else self.engine.git("show", "--name-only", "--format=", found.sha).split())
        self.assertEqual(self.history.since(self.head), [])

    def test_what_comes_before_what_is_gits(self):
        for older in self.all:
            self.assertEqual(older in self.history, older != self.newer)
            for newer in self.all:
                self.assertEqual(self.history.is_ancestor(older, newer), self.engine.is_ancestor(older, newer), (older, newer))

    def test_a_commit_goes_by_the_name_git_gives_it(self):
        last = self.head[12]
        for named in (self.head[:12], f"{self.head[:12]}+dirty", f" {self.head} ", self.head[:9], self.newer[:12], self.head[:12].upper(),
                      self.head[:12] + ("0" if last != "0" else "1"), "0123456789ab", "main", ""):
            self.assertEqual(self.history.resolve(named), self.engine.resolve(named), named)
        self.assertEqual((self.history.resolve(self.head[:12]), self.history.resolve(self.newer[:12])), (self.head, self.newer))


class Readings(Home):
    """The app's reading of a library (api.py)."""

    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", GAMES)
        self.sources, self.games = self.tmp / "sources", self.tmp / "games"
        self.games.mkdir()
        self.commits = [commit(self.remote, f"Tale {number:02}'s sound", {"dm/host/sound.c": str(number)}) for number in range(1, 9)]
        commit(self.remote, "Tale 01 in the manual", {"docs/manual.md": "1"})
        configs.save(Paths.default(), configs.Config(sources=str(self.sources), games=str(self.games), engine_url=str(self.remote), mac=False))

    def built(self, number: int) -> None:
        """The game's IPA, built from a commit of its own."""
        title_id, sha = f"01000000000{number:02}000", self.commits[number - 1][:12]
        name = f"Tale {number:02} [{title_id}].ipa"
        make_ipa(self.games / name, {"DMTitleID": title_id, "DMCommit": sha})
        Store(Paths.default()).built(title_id, Build(commit=sha, built_at="2026-12-20T10:00:00+00:00", ipa=name))

    def read(self) -> tuple[dict, list[str], list[str]]:
        """The games as the app reads them, the git commands it took, and the
        messages looked through for the games they name."""
        asked, looked = [], []
        run, named = subprocess.run, Matcher.named

        def asking(args, *rest, **options):
            asked.extend(args[1:2] if args[0] == "git" else [])
            return run(args, *rest, **options)

        def looking(matcher, message):
            looked.append(message.strip())
            return named(matcher, message)

        out = io.StringIO()
        with (mock.patch.object(subprocess, "run", asking), mock.patch.object(Matcher, "named", looking), contextlib.redirect_stdout(out),
              contextlib.redirect_stderr(io.StringIO())):
            self.assertEqual(api.main(["library"]), 0, out.getvalue())
        return {game["title_id"]: game for game in json.loads(out.getvalue())["games"]}, sorted(asked), looked

    def test_git_and_each_message_are_asked_once_however_many_games(self):
        """Each game's build is of another commit, as a batch of a day or
        more leaves them, and some have no files here any more. Until December
        2026 git was asked four times for each, and each message looked
        through again: 38 of the 40 seconds that 60 games took."""
        make_dump(self.sources / "Tale 01", "0100000000001000")
        self.built(1)
        self.read()  # clones nxnative
        one, asked, looked = self.read()
        self.assertEqual({title_id: game["change_counts"] for title_id, game in one.items()}, {"0100000000001000": {"profile": 0, "named": 0, "shared": 7}})
        self.assertEqual((asked.count("log"), looked), (2, [f"Tale {number:02}'s sound" for number in range(2, 9)]))  # one for the head's subject
        for number in range(2, 9):
            if number < 6:
                make_dump(self.sources / f"Tale {number:02}", f"01000000000{number:02}000")
            self.built(number)
        all_, *rest = self.read()
        self.assertEqual({title_id: sum(game["change_counts"].values()) for title_id, game in all_.items()},
                         {title_id: 8 - number for number, title_id in enumerate(GAMES, 1)})
        self.assertEqual({game["kind"] for title_id, game in all_.items() if title_id > "0100000000005000"}, {"ipa"})
        self.assertEqual(rest, [asked, looked])


if __name__ == "__main__":
    unittest.main()
