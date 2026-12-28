"""What nxnative's history says of the games' builds, read from git once for
all of them.

The app reads the library as it opens, as the player comes back to it and
each time a game of a batch ends (api.py), and a batch plans its games as it
starts (planner.py). Each reading asks the same of every game: which commit
its build was made from, whether the checkout's comes after it, and what the
commits between the two changed. Asked of git game by game, and each message
looked through again for each game's name, that was nearly all a reading did:
38 of the 40 seconds that 60 games took, their files on the computer's own
disk. The app stopped a reading after 15 minutes, which some players' Macs
reached.

So git is asked once for the commits of the checkout's history and what comes
before each, and once for the message and the paths of those some game's build
lacks. impact.Matcher keeps what each commit touches.
"""

from __future__ import annotations

from functools import cached_property

from .engine import Commit, Engine

# The digits of a commit a build's record holds (state.py), as the app a build
# made does.
RECORDED = 12


class History:
    """The history of HEAD, a commit of ENGINE's checkout: each question is
    answered as Engine's own answers it."""

    def __init__(self, engine: Engine, head: str):
        self.engine = engine
        self.head = head
        self._commits: dict[str, Commit] = {}
        self._since: dict[str, list[Commit]] = {}

    @cached_property
    def _parents(self) -> dict[str, list[str]]:
        """HEAD and the commits before it, newest first, each with its parents."""
        return self.engine.parents(self.head)

    @cached_property
    def _recorded(self) -> dict[str, str]:
        """The full SHA of each of them, by the digits a record holds."""
        return {sha[:RECORDED]: sha for sha in self._parents}

    def __contains__(self, sha: str) -> bool:
        """Whether SHA, a full one, is HEAD or comes before it."""
        return sha in self._parents

    def resolve(self, commit: str) -> str | None:
        """The full SHA of COMMIT, as Engine.resolve gives it: git is asked
        only of one that is not of this history."""
        digits = commit.strip().removesuffix("+dirty").lower() if commit else ""
        known = self._recorded.get(digits[:RECORDED])
        return known if known and known.startswith(digits) else self.engine.resolve(commit)

    def is_ancestor(self, older: str, newer: str) -> bool:
        """Whether OLDER is NEWER or comes before it, both full SHAs."""
        return older in self._past(newer) if newer in self else self.engine.is_ancestor(older, newer)

    def since(self, base: str) -> list[Commit]:
        """The commits after BASE, one of this history, up to HEAD, oldest
        first, with the paths each changes."""
        if base not in self._since:
            past = self._past(base)
            after = [sha for sha in self._parents if sha not in past]
            self._commits.update((commit.sha, commit) for commit in self.engine.commits([sha for sha in after if sha not in self._commits]))
            self._since[base] = [self._commits[sha] for sha in reversed(after)]
        return self._since[base]

    def _past(self, sha: str) -> set[str]:
        """SHA, one of this history, and the commits before it."""
        past, waiting = {sha}, [sha]
        while waiting:
            for parent in self._parents.get(waiting.pop(), ()):
                if parent not in past:
                    past.add(parent)
                    waiting.append(parent)
        return past
