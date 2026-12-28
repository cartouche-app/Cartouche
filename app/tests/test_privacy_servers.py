"""docs/privacy.md tells of every server Cartouche, Cartouche for Mac and the
Cartouche Installer ask by themselves.

The servers are those of the addresses their code holds, comments left out,
app/config.env's among them. The text tells of each in the words TOLD gives,
or NOT_ASKED says why no app asks it by itself: an address with a new host
fails here until one of the two has it.

What SideStore and pip reach by themselves, no code here names:
docs-site/test/privacy.test.js keeps those in the text.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PRIVACY = ROOT / "docs" / "privacy.md"

# What runs on the player's iPhone, Mac or computer.
CODE = (
    "app/config.env",
    "app/patches",
    "builder/cartouche_builder",
    "builder/mac/Sources",
    "builder/mac/signer/src",
    "installer/src",
    "installer/src-tauri/src",
    "launcher/Guest",
    "launcher/LiveProcessSupport",
    "launcher/SideStoreSupport",
    "launcher/Sources",
)

# A comment, to its line's end, by the kind of file.
SLASHES = re.compile(r"(?<!\S)//.*")
HASH = re.compile(r"(?<!\S)#.*")
COMMENTS = {
    ".env": HASH,
    ".h": SLASHES,
    ".m": SLASHES,
    ".patch": SLASHES,
    ".py": HASH,
    ".rs": SLASHES,
    ".swift": SLASHES,
    ".ts": SLASHES,
    ".tsx": SLASHES,
}

ADDRESS = re.compile(r"\b(?:https?|wss?)://((?:[A-Za-z0-9-]+\.)+[A-Za-z]+)")
# The names of examples, and of a home's own network.
NO_SERVER = re.compile(r"(?:^|\.)(?:example\.com|invalid|local)$")

# What docs/privacy.md says of each server. A name in backquotes is that
# server's alone: `cartouche.cloud` is not in `source.cartouche.cloud`.
TOLD = {
    "accounts.google.com": "Google's sign-in page",
    "ani.iloader.app": "`ani.iloader.app`",
    "ani3.stikstore.app": "`ani3.stikstore.app`",
    "api.github.com": "on GitHub",
    "build.cartouche.cloud": "`build.cartouche.cloud`",
    "cartouche.cloud": "`cartouche.cloud`",
    "github.com": "on GitHub",
    "images.igdb.com": "IGDB's image server",
    "mac-ani.jkcoxson.com": "`mac-ani.jkcoxson.com`",
    "new.ani.sidestore.io": "`new.ani.sidestore.io`",
    "oauth2.googleapis.com": "its token server",
    "raw.githubusercontent.com": "on GitHub",
    "source.cartouche.cloud": "`source.cartouche.cloud`",
    "telemetry.cartouche.cloud": "the project's own server",
    "www.googleapis.com": "the Drive API",
}

NOT_ASKED = {
    "apps.apple.com": "a page the player opens: Tailscale's and WireGuard's in the App Store",
    "console.cloud.google.com": "a page the player opens, to make their Google Drive's own client",
    "console.developers.google.com": "a page the player opens, to make their Google Drive's own client",
    "s3.amazonaws.com": "the name of S3's XML, not an address",
    "switchbrew.org": "the page a function of titles.py takes its rule from",
    "tailscale.com": "a page the player opens, to install Tailscale on their Mac",
    "www.apple.com": "the name of a property list's format, not an address",
}


def files() -> list[Path]:
    """The files of CODE; Cartouche's console on the Mac shares the launcher's
    by links, read where they are."""
    found = []
    for name in CODE:
        path = ROOT / name
        found += [path] if path.is_file() else sorted(p for p in path.rglob("*") if p.is_file() and not p.is_symlink())
    return [path for path in found if path.suffix in COMMENTS]


def lines(path: Path) -> list[str]:
    """PATH's lines without their comments; of a patch, those it adds."""
    text = path.read_text(encoding="utf-8").splitlines()
    if path.suffix == ".patch":
        text = [line[1:] for line in text if line.startswith("+") and not line.startswith("+++ ")]
    return [COMMENTS[path.suffix].sub("", line) for line in text]


class PrivacyServersTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = PRIVACY.read_text(encoding="utf-8")
        cls.asked = {}
        for path in files():
            for host in ADDRESS.findall("\n".join(lines(path))):
                if not NO_SERVER.search(host.lower()):
                    cls.asked.setdefault(host.lower(), path.relative_to(ROOT).as_posix())

    def test_each_part_of_the_code_is_read(self):
        read = [path.relative_to(ROOT).as_posix() for path in files()]
        for name in CODE:
            with self.subTest(name=name):
                self.assertTrue([path for path in read if path == name or path.startswith(name + "/")])

    def test_the_text_tells_of_every_server_the_apps_ask(self):
        for host in sorted(self.asked.keys() - NOT_ASKED.keys()):
            with self.subTest(host=host, asked_by=self.asked[host]):
                self.assertIn(host, sorted(TOLD), "docs/privacy.md is to say what is asked of it, and TOLD in which words")
                self.assertTrue(TOLD[host] in self.text, f"docs/privacy.md does not say {TOLD[host]!r}")

    def test_no_server_is_listed_once_the_code_has_none_of_its_addresses(self):
        self.assertEqual(sorted((TOLD.keys() | NOT_ASKED.keys()) - self.asked.keys()), [])


if __name__ == "__main__":
    unittest.main()
