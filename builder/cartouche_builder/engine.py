"""The builder's own checkout of nxnative, and what its history says.

nxnative has no releases: the builder follows a branch (main), moves its
checkout forward before a batch and builds every game of the batch from that
one commit. The checkout is the builder's alone (paths.py): it is never one
the player works in, so moving it forward may discard what a build left
changed in it. It is a partial clone (no file contents of old commits), which
keeps it small while the whole history of commits and changed paths stays
readable. The files of a commit come a part at a time, each kept once it is
here: a download cut on the way goes on from there (Engine.bring).
"""

from __future__ import annotations

import contextlib
import os
import re
import subprocess
import time
from dataclasses import dataclass, field
from pathlib import Path

from . import news, titles
from .i18n import t
from .state import now_iso

CHAIN_HEADER = "dm/gfx/nvn/dmsh_chain.h"
# "chain d403eb0683df" in a message: the shader translation chain it moved to.
CHAIN_IN_MESSAGE = re.compile(r"\bchain [0-9a-f]{12}\b")
FRONT_ENDS = re.compile(r"^Front-ends:\s*(break|interface|new)\s*:\s*(.+)$", re.IGNORECASE | re.MULTILINE)
COMMIT_IN_PLIST = re.compile(r"^([0-9a-fA-F]{7,40})(\+dirty)?$")


# The git commands the builder runs: the only words of a command the
# measurements send (failure.py), any other being "other".
GIT_COMMANDS = frozenset({"clone", "fetch", "checkout", "log", "rev-parse", "rev-list", "remote", "show", "merge-base", "archive"})
# Why git failed, as one word, from what it said (in English: LC_ALL=C),
# never its words, which name the checkout's path, the remote and commits
# (docs/privacy.md): the first that matches, in this order. A lazy fetch of
# the partial clone that fails ends on "could not fetch ... from promisor
# remote", after the network's own words, which come first.
GIT_REASONS = (
    ("lock", re.compile(r"\.lock'?: File exists|Unable to create '[^'\n]*\.lock'|cannot lock ref|another git process seems to be running", re.IGNORECASE)),
    ("disk", re.compile(r"No space left on device|Disk quota exceeded", re.IGNORECASE)),
    ("io", re.compile(r"Input/output error", re.IGNORECASE)),
    ("memory", re.compile(r"Out of memory|Cannot allocate memory|mmap failed", re.IGNORECASE)),
    ("limited", re.compile(r"returned error: 429|HTTP 429|rate limit", re.IGNORECASE)),
    ("server", re.compile(r"returned error: 5\d\d|HTTP 5\d\d|Internal Server Error|Service Unavailable|Bad Gateway|Gateway Time-?out", re.IGNORECASE)),
    ("refused", re.compile(r"returned error: 4(?:0[0-9]|1[0-9])|Authentication failed|could not read Username|terminal prompts disabled|Repository not found", re.IGNORECASE)),
    ("dns", re.compile(r"Could not resolve host|nodename nor servname|Name or service not known|Temporary failure in name resolution", re.IGNORECASE)),
    ("connect", re.compile(r"Failed to connect|Couldn't connect to server|Connection refused|Network is unreachable|No route to host", re.IGNORECASE)),
    ("transfer", re.compile(
        r"RPC failed|early EOF|remote end hung up|unexpected disconnect|transfer closed|SSL_read|SSL_ERROR|SSL routines|Connection reset"
        r"|HTTP/2 stream|stream was not closed|timed out|Timeout was reached|index-pack failed|fetch-pack: invalid|unable to access",
        re.IGNORECASE)),
    ("promisor", re.compile(r"promisor remote", re.IGNORECASE)),
    ("worktree", re.compile(r"would be overwritten|untracked working tree files|would lose untracked files|Updating the following directories", re.IGNORECASE)),
    ("revision", re.compile(r"bad revision|unknown revision|ambiguous argument|not a valid object name|invalid reference|is not a commit|fatal: bad object", re.IGNORECASE)),
    ("corrupt", re.compile(
        r"corrupt|bad tree object|unable to read|missing (?:blob|tree|commit)|packfile .* cannot be accessed|index file smaller than expected"
        r"|bad signature|not a git repository|unknown index entry format",
        re.IGNORECASE)),
    ("permission", re.compile(r"Permission denied|Operation not permitted|Read-only file system", re.IGNORECASE)),
)


# Those that say nxnative is out of reach, and nothing of the checkout this Mac
# has: its network, or nxnative's repository, which does not answer, limits
# this Mac, or is closed or gone.
OUT_OF_REACH = frozenset({"limited", "server", "refused", "dns", "connect", "transfer", "promisor"})
# Those that say the network went while git was at it: the next try may get
# past them. The others would only be met again.
CUT = frozenset({"transfer", "server", "dns", "connect"})
# The seconds before each next try. A Mac that just woke has its network back
# within them.
PAUSES = (2, 5, 10)
# What the next tries change: some networks cut the streams of HTTP/2, git's
# own choice.
ANOTHER_WAY = {"http.version": "HTTP/1.1"}
# How many files of a commit git asks for in one transfer, at first and at the
# least; twice as many after one that took less than FAST seconds.
PART, SMALLEST_PART, FAST = 512, 32, 10
# In the checkout's own git settings, the repository and the branch its commit
# came from, and when, once a move there went through (Engine.update).
FOLLOWED, REACHED = "cartouche.followed", "cartouche.reached"


def git_reason(said: str) -> str:
    """Why git failed, by what it said: a word of GIT_REASONS, else "other"."""
    for reason, pattern in GIT_REASONS:
        if pattern.search(said or ""):
            return reason
    return "other"


class EngineError(Exception):
    """An error of nxnative's checkout. For a git command that did not end
    well, what the measurements may say of it (failure.py): the command
    (GIT_COMMANDS), how it ended ("timeout", its time up; "failed", its
    exit status not 0; "missing", no git), its exit status, why, as a word
    of GIT_REASONS, and how many seconds it ran. Never what git said."""

    def __init__(self, message: str = "", *, git: str | None = None, ended: str | None = None, exit: int | None = None,
                 reason: str | None = None, seconds: float | None = None):
        super().__init__(message)
        self.git = git
        self.ended = ended
        self.exit = exit
        self.reason = reason
        self.seconds = seconds

    @property
    def out_of_reach(self) -> bool:
        """Whether nxnative did not come through no fault of the checkout
        this Mac has: its files are as good as they were."""
        return self.reason in OUT_OF_REACH or (self.ended == "timeout" and self.git in ("clone", "fetch", "checkout"))

    @property
    def words(self) -> str:
        """Why, for the player: what to do about an nxnative out of reach, of
        which git says what a programmer reads; else its own words."""
        if self.reason == "refused":
            return t("engine.refused")
        if self.reason in ("limited", "server"):
            return t("engine.unanswered")
        return t("engine.unreached") if self.out_of_reach else str(self)


@dataclass
class Commit:
    sha: str
    time: int
    message: str
    files: list[str] = field(default_factory=list)

    @property
    def subject(self) -> str:
        return self.message.strip().splitlines()[0] if self.message.strip() else ""

    @property
    def short(self) -> str:
        return self.sha[:12]

    @property
    def changes_chain(self) -> bool:
        return CHAIN_HEADER in self.files or bool(CHAIN_IN_MESSAGE.search(self.message))

    def front_end_notes(self) -> list[tuple[str, str]]:
        """("break" | "interface" | "new", what it says) for each Front-ends: line."""
        return [(kind.lower(), text.strip()) for kind, text in FRONT_ENDS.findall(self.message)]


@dataclass
class Profile:
    title_id: str
    name: str
    ipa: str = ""  # the profile's default IPA file name


class Engine:
    def __init__(self, root: Path, url: str, branch: str):
        self.root = root
        self.url = url
        self.branch = branch

    # ---- git -------------------------------------------------------------

    def git(self, *args: str, timeout: float = 600, check: bool = True, cwd: Path | None = None, given: str | None = None,
            settings: dict[str, str] | None = None) -> str:
        """What git says of ARGS; GIVEN is what it reads (--stdin), SETTINGS
        its settings for this command alone (-c). A transfer that brings next
        to nothing for a minute is given up: its connection went, as this Mac
        slept or changed Wi-Fi, and git would take nine minutes to see it."""
        env = dict(os.environ, GIT_TERMINAL_PROMPT="0", LC_ALL="C", GIT_HTTP_LOW_SPEED_LIMIT="1000", GIT_HTTP_LOW_SPEED_TIME="60")
        command = args[0] if args and args[0] in GIT_COMMANDS else "other"
        setting = [word for name, value in (settings or {}).items() for word in ("-c", f"{name}={value}")]
        started = time.monotonic()

        def ran() -> float:
            return round(time.monotonic() - started, 1)

        try:
            with news.lasting("engine.git") if command in ("clone", "fetch", "checkout") else contextlib.nullcontext():
                done = subprocess.run(
                    ["git", *setting, *args],
                    cwd=cwd or self.root,
                    input=given,
                    capture_output=True,
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    timeout=timeout,
                    env=env,
                )
        except FileNotFoundError as error:
            raise EngineError(t("engine.no_git"), git=command, ended="missing") from error
        except subprocess.TimeoutExpired as error:
            raise EngineError(t("engine.git_timeout", command=" ".join(args[:2])), git=command, ended="timeout", seconds=ran()) from error
        if check and done.returncode != 0:
            message = (done.stderr.strip() or done.stdout.strip()).splitlines()
            raise EngineError(t("engine.git_failed", command=" ".join(args[:2]), error=message[-1] if message else done.returncode),
                              git=command, ended="failed", exit=done.returncode, reason=git_reason(done.stderr or done.stdout), seconds=ran())
        return done.stdout

    def _ask(self, *args: str, **options) -> str:
        """git ARGS, which asks nxnative's repository for something: again
        after a pause, a few times, when the answer is cut on the way."""
        for pause in PAUSES:
            try:
                return self.git(*args, **options)
            except EngineError as error:
                if error.reason != "transfer":
                    raise
            time.sleep(pause)
            options["settings"] = ANOTHER_WAY
        return self.git(*args, **options)

    @property
    def present(self) -> bool:
        """Whether nxnative's files are here, and not its history alone, all
        a first download cut on the way may have brought (ensure)."""
        return (self.root / ".git" / "index").exists()

    def ensure(self) -> None:
        """Clones nxnative the first time: its history, whose newest commit's
        files come as the checkout first moves there (bring)."""
        if (self.root / ".git").exists():
            return
        if self.root.exists() and any(self.root.iterdir()):
            raise EngineError(t("engine.not_a_checkout", path=self.root))
        self.root.parent.mkdir(parents=True, exist_ok=True)
        self._ask("clone", "--no-checkout", "--filter=blob:none", "--branch", self.branch, self.url, str(self.root), cwd=self.root.parent, timeout=3600)

    def update(self, hold=None) -> tuple[str | None, str]:
        """Moves the checkout to the newest commit of the branch: (before,
        after). HOLD(newest) may name an older commit to move to instead,
        one that builds when the newest does not (fallback.py)."""
        before = self.head()
        self.ensure()
        if self.git("remote", "get-url", "origin").strip() != self.url:
            self.git("remote", "set-url", "origin", self.url)
        self._sweep()
        self._ask("fetch", "--prune", "origin", f"+refs/heads/{self.branch}:refs/remotes/origin/{self.branch}", timeout=3600)
        newest = self.latest()
        target = (hold(newest) if hold and newest else None) or f"origin/{self.branch}"
        self.move(target)
        self.git("config", FOLLOWED, self._follows, check=False)
        self.git("config", REACHED, now_iso(), check=False)
        return before, self.head()

    @property
    def _follows(self) -> str:
        return f"{self.url}#{self.branch}"

    @property
    def on_its_branch(self) -> bool:
        """Whether the checkout holds a commit of the branch it follows now,
        whole: not one of the repository it followed before the player, or an
        iPhone they paired, chose another (build_for.py)."""
        return self.present and self.git("config", "--get", FOLLOWED, check=False).strip() == self._follows

    @property
    def reached(self) -> str | None:
        """When nxnative was last reached, and the checkout moved to the newest
        commit of the branch it follows now; None when it never was."""
        return self.git("config", "--get", REACHED, check=False).strip() or None if self.on_its_branch else None

    def bring(self, commit: str) -> None:
        """Brings the files of COMMIT this partial clone lacks, a part of them
        at a time, each kept once it is here. Left to itself, git asks for
        them all in one transfer as it moves there, 100 MB the first time and
        after two weeks, and keeps nothing of one cut on the way: on a network
        that never holds that long, each try starts from the first byte again.
        The parts grow while they come fast; after one cut on the way, the
        next ones stay smaller than it."""
        lacking = self.lacking(commit)
        part, most, cuts = PART, len(lacking), 0
        while lacking:
            settings = {"fetch.negotiationAlgorithm": "noop"} | (ANOTHER_WAY if cuts else {})
            started = time.monotonic()
            try:
                # What git runs itself for the files it lacks (promisor-remote.c).
                self.git("fetch", "origin", "--no-tags", "--no-write-fetch-head", "--no-auto-maintenance", "--recurse-submodules=no", "--filter=blob:none", "--stdin",
                         given="\n".join(lacking[:part]) + "\n", settings=settings, timeout=3600)
            except EngineError as error:
                if error.reason not in CUT or cuts == len(PAUSES):
                    # Told as the checkout's, which asks for them: the
                    # measurements tell it from the branch's own fetch.
                    error.git = "checkout"
                    if error.reason == "other":
                        error.reason = "promisor"
                    raise
                time.sleep(PAUSES[cuts])
                cuts += 1
                part, most = max(part // 4, SMALLEST_PART), max(part // 2, SMALLEST_PART)
                continue
            del lacking[:part]
            cuts = 0
            if time.monotonic() - started < FAST:
                part = min(part * 2, most)

    def lacking(self, commit: str) -> list[str]:
        """The files of COMMIT this partial clone does not have yet, by their
        blobs. git asks the network for none of them."""
        listed = self.git("rev-list", "--objects", "--no-walk", "--missing=print", commit).splitlines()
        return [line[1:] for line in listed if line.startswith("?")]

    def _sweep(self) -> None:
        """Takes out what the transfers cut on the way left in the checkout:
        git keeps the part of each that came, which nothing reads, for weeks.
        One still being written was not left an hour ago."""
        for left in (self.root / ".git" / "objects" / "pack").glob("tmp_*"):
            with contextlib.suppress(OSError):
                if time.time() - left.stat().st_mtime > 3600:
                    left.unlink()

    def move(self, commit: str) -> str | None:
        """Moves the checkout to COMMIT, the branch with it, once its files
        are here (bring). --force: what an earlier build left changed in
        tracked files (the chain header it may write) does not hold the
        checkout back. git takes out the files COMMIT no longer has before it
        writes its own: a move that does not go through, on a full disk, puts
        them back, which needs no network."""
        self.bring(commit)
        try:
            self.git("checkout", "--force", "-B", self.branch, commit, timeout=3600)
        except EngineError:
            try:
                self.git("checkout", "--force", "-B", self.branch, "HEAD")
            except EngineError:
                # Neither commit's files: nothing builds from it until it moves.
                with contextlib.suppress(EngineError):
                    self.git("config", "--unset", FOLLOWED, check=False)
            raise
        return self.head()

    def head(self) -> str | None:
        if not self.present:
            return None
        out = self.git("rev-parse", "--verify", "--quiet", "HEAD^{commit}", check=False).strip()
        return out or None

    def latest(self) -> str | None:
        """The newest commit of the branch, as the last fetch saw it: the
        checkout's own, unless the builder held it back (fallback.py)."""
        if not self.present:
            return None
        out = self.git("rev-parse", "--verify", "--quiet", f"refs/remotes/origin/{self.branch}^{{commit}}", check=False).strip()
        return out or None

    def resolve(self, commit: str) -> str | None:
        """The full SHA of COMMIT ("abc123def456", "abc123def456+dirty"), or
        None when this checkout does not have it (a fork's commit)."""
        match = COMMIT_IN_PLIST.match(commit.strip()) if commit else None
        if not match or not self.present:
            return None
        out = self.git("rev-parse", "--verify", "--quiet", f"{match.group(1)}^{{commit}}", check=False).strip()
        return out or None

    def is_ancestor(self, older: str, newer: str) -> bool:
        env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
        try:
            done = subprocess.run(["git", "merge-base", "--is-ancestor", older, newer], cwd=self.root, capture_output=True, env=env, timeout=120)
        except (OSError, subprocess.SubprocessError):
            return False
        return done.returncode == 0

    def history(self, commit: str) -> frozenset[str]:
        """The full SHAs of COMMIT, one this checkout has, and of every commit
        before it. Whether another is among them is known here without the
        network: is_ancestor, asked of a commit this partial clone does not
        have, makes git fetch it with all that comes before it."""
        return frozenset(self.git("rev-list", commit, check=False).split())

    def parents(self, commit: str) -> dict[str, list[str]]:
        """COMMIT and every commit before it, newest first as git lists them,
        each with its parents: their full SHAs."""
        listed = (line.split() for line in self.git("rev-list", "--parents", commit, timeout=600).splitlines())
        return {sha: parents for sha, *parents in listed}

    def commits(self, shas: list[str]) -> list[Commit]:
        """The commits SHAS, in that order, with the paths each changes."""
        if not shas:
            return []
        out = self.git("log", "--no-walk=unsorted", "--stdin", "--format=%x1e%H%x1f%ct%x1f%B%x1f", "--name-only", "--no-renames", given="\n".join(shas) + "\n",
                       timeout=600)
        found = []
        for record in out.split("\x1e")[1:]:
            parts = record.split("\x1f")
            if len(parts) < 4:
                continue
            sha, when, message, files = parts[0], parts[1], parts[2], parts[3]
            found.append(Commit(sha.strip(), int(when or 0), message, [f for f in files.splitlines() if f.strip()]))
        return found

    def commit_time(self, commit: str) -> int | None:
        out = self.git("show", "-s", "--format=%ct", commit, check=False).strip()
        return int(out) if out.isdigit() else None

    def last_change(self, at: str, *paths: str) -> str | None:
        """The newest commit up to AT (AT itself included) that changed one
        of PATHS: its full SHA, or None when none did. The partial clone
        knows every commit's paths: no file is fetched."""
        out = self.git("log", "-1", "--format=%H", at, "--", *paths, timeout=600).strip()
        return out or None

    def holds(self, at: str, path: str) -> bool:
        """Whether AT's tree has PATH. The partial clone has every tree: no
        file is fetched."""
        return bool(self.git("ls-tree", "--name-only", at, "--", path, check=False).strip())

    def revisions(self, since: str, at: str, path: str) -> list[tuple[str, str | None, str | None, str | None]]:
        """The commits after SINCE up to AT that changed PATH, newest first:
        (its full SHA, its first parent's, PATH's blob before it and after
        it), the blobs None where git gives none (a merge, a path added or
        removed). The partial clone knows every tree: no file is fetched."""
        out = self.git("log", "--raw", "--no-abbrev", "--no-renames", "--format=%x1e%H %P", f"{since}..{at}", "--", path, timeout=600)
        found = []
        for record in out.split("\x1e")[1:]:
            lines = [line for line in record.splitlines() if line.strip()]
            if not lines:
                continue
            shas = lines[0].split()
            before = after = None
            for line in lines[1:]:
                fields = line.split("\t", 1)[0].split()
                if line.startswith(":") and len(fields) >= 5:
                    before = None if set(fields[2]) == {"0"} else fields[2]
                    after = None if set(fields[3]) == {"0"} else fields[3]
                    break
            found.append((shas[0], shas[1] if len(shas) > 1 else None, before, after))
        return found

    def descendants(self, commit: str, at: str) -> set[str]:
        """The commits after COMMIT up to AT that have it in their history:
        their full SHAs, COMMIT left out."""
        out = self.git("rev-list", "--ancestry-path", f"{commit}..{at}", timeout=600)
        return {line.strip() for line in out.splitlines() if line.strip()}

    def ancestors(self, commit: str, since: str) -> set[str]:
        """COMMIT and the commits of its history from SINCE on (SINCE
        itself included): their full SHAs."""
        out = self.git("rev-list", commit, "--not", f"{since}^@", timeout=600)
        return {line.strip() for line in out.splitlines() if line.strip()}

    def parent(self, commit: str) -> str | None:
        """COMMIT's first parent: its full SHA, or None for the first commit."""
        out = self.git("rev-parse", "--verify", "--quiet", f"{commit}^1^{{commit}}", check=False).strip()
        return out or None

    # ---- Profiles --------------------------------------------------------

    def profiles(self) -> dict[str, Profile]:
        """The games nxnative has a profile for, by title ID (dm/games/<ID>/game.tsv)."""
        games = self.root / "dm" / "games"
        found: dict[str, Profile] = {}
        if not games.is_dir():
            return found
        for folder in games.iterdir():
            if not titles.is_title_id(folder.name):
                continue
            values = read_tsv(folder / "game.tsv")
            title_id = folder.name.upper()
            found[title_id] = Profile(title_id, values.get("name", ""), values.get("ipa", ""))
        return found

    @property
    def build_script(self) -> Path:
        return self.root / "scripts" / "build_ipa_from_nsp.py"

    def supports(self, option: str) -> bool:
        """Whether this checkout's build script takes OPTION ("--keep-extracted")."""
        text = self._build_script_text()
        return f"'{option}'" in text or f'"{option}"' in text

    @property
    def joins_nups(self) -> bool:
        """Whether this checkout builds one game from the .nup files of a
        folder, its base game, its updates and its DLC each in a file of
        their own: nxnative since its commit a4a3c237 (28 December 2026),
        whose build script lists them with nup_files. Before it, a folder
        with two .nup files stopped the build."""
        return "def nup_files(" in self._build_script_text()

    def _build_script_text(self) -> str:
        try:
            return self.build_script.read_text(encoding="utf-8", errors="replace")
        except OSError:
            return ""

    @property
    def requirements(self) -> Path:
        return self.root / ".github" / "requirements" / "tools.txt"



def read_tsv(path: Path) -> dict[str, str]:
    """A profile's key<TAB>value rows (the first value of each key)."""
    values: dict[str, str] = {}
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return values
    for line in lines:
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        key, _, rest = line.partition("\t")
        if key and key not in values:
            values[key.strip()] = rest.split("\t")[0].strip()
    return values
