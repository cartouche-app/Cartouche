"""Cartouche's repository on GitHub in one file, app/repository.env
(docs/decisions/203.md).

The project's repository, where every release is published, and the one it
moved from (decision 111), which GitHub redirects to it. The copies given
out before take Cartouche's IPA from the former's address alone, so the
sources give it until they are gone; the copies built since take it from
either and download it from the project's. The Cartouche Installer and
Cartouche for Mac's signer read the file as they are built
(installer/src-tauri/src/repository.rs), the Release workflow as it writes
the sources (app/scripts/repository.py). Swift cannot read it as it builds:
this test checks Cartouche's own two names against it, and that no address
of the former repository is written anywhere else in the code.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import hashlib
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "app" / "scripts"))

import repository  # noqa: E402

RUST = ROOT / "installer" / "src-tauri" / "src" / "repository.rs"
SWIFT = ROOT / "launcher" / "Sources" / "CartoucheProblemReport.swift"
UPDATER = ROOT / "builder" / "mac" / "Sources" / "BuilderKit" / "Updater.swift"

# The functions of repository.rs that read the file and choose the address,
# which repository.py does as they do: READING is their digest, which a
# change to any of them changes.
FUNCTIONS = ("repositories_in", "releases", "source_url", "release_download")
READING = "0e3fb8e0b9694a43"

# The code the scan reads, by extension: tests and their fakes may give the
# former address, as the sources do, to check that it is still taken.
CODE = ("*.rs", "*.swift", "*.py", "*.sh", "*.yml", "*.yaml", "*.js", "*.ts", "*.tsx", "*.html", "*.toml", "*.plist")
NOT_CODE = re.compile(r"(^|/)(tests?|Tests|UITests|fakes)/")
FORMER_ADDRESS = re.compile(r"(?:github\.com|githubusercontent\.com)/clabeuhtegrite/", re.I)
COMMENT = re.compile(r"\s*(?://|#|\*|/\*)")


def function(rust, name):
    """The text of fn NAME, from its line to the brace that closes it."""
    found = re.search(rf"^( *)(?:pub )?fn {name}\b.*?^\1\}}", rust, re.M | re.S)
    if not found:
        raise AssertionError(f"no fn {name} in {RUST.name}")
    return found.group(0)


def digest(rust):
    text = "\n".join(" ".join(function(rust, name).split()) for name in FUNCTIONS)
    return hashlib.sha256(text.encode()).hexdigest()[:16]


def swift_constant(text, name):
    found = re.search(rf'^\s*(?:public )?static let {name} = "([^"]*)"$', text, re.M)
    if not found:
        raise AssertionError(f"no static let {name}")
    return found.group(1)


def code_lines(path, text):
    """The lines of TEXT that are code: not comments, nor, in Rust, the
    tests after #[cfg(test)]."""
    if path.endswith(".rs"):
        text = text.split("#[cfg(test)]", 1)[0]
    for number, line in enumerate(text.splitlines(), 1):
        if not COMMENT.match(line):
            yield number, line


def former_addresses(root):
    files = subprocess.run(["git", "ls-files", "-z", "--", *CODE], cwd=root, check=True,
                           capture_output=True).stdout.decode().split("\0")
    found = []
    for name in filter(None, files):
        if NOT_CODE.search(name) or not (root / name).is_file():
            continue
        text = (root / name).read_text(encoding="utf-8", errors="replace")
        found += [f"{name}:{number}" for number, line in code_lines(name, text) if FORMER_ADDRESS.search(line)]
    return found


class RepositoryTest(unittest.TestCase):
    def setUp(self):
        self.settings = repository.read_settings()

    def test_the_file_names_both_repositories(self):
        self.assertEqual(self.settings["CARTOUCHE_REPOSITORY"], "cartouche-app/Cartouche")
        self.assertEqual(self.settings["CARTOUCHE_FORMER_REPOSITORY"], "clabeuhtegrite/Cartouche")
        # The copies given out before take the former's address alone.
        self.assertEqual(self.settings["CARTOUCHE_DOWNLOADS"], "former")
        self.assertEqual(repository.downloads(self.settings),
                         "https://github.com/clabeuhtegrite/Cartouche/releases/download/")

    def test_a_file_that_says_otherwise_is_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "repository.env"
            for text in ("CARTOUCHE_REPOSITORY=cartouche-app/Cartouche\nCARTOUCHE_DOWNLOADS=former\n",
                         "CARTOUCHE_REPOSITORY=https://github.com/x\nCARTOUCHE_FORMER_REPOSITORY=a/b\nCARTOUCHE_DOWNLOADS=former\n",
                         "CARTOUCHE_REPOSITORY=a/b\nCARTOUCHE_FORMER_REPOSITORY=c/d\nCARTOUCHE_DOWNLOADS=both\n"):
                path.write_text(text, encoding="utf-8")
                with self.subTest(text), self.assertRaises(repository.RepositoryError):
                    repository.read_settings(path)

    def test_a_release_under_either_repository_from_the_projects(self):
        # As repository.rs's tests.
        project = "https://github.com/cartouche-app/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa"
        former = "https://github.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa"
        self.assertEqual(repository.release_download(project, self.settings), project)
        self.assertEqual(repository.release_download(former, self.settings), project)
        for url in ("https://example.com/clabeuhtegrite/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
                    "http://github.com/cartouche-app/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
                    "https://github.com/someone/Cartouche/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
                    "https://github.com/cartouche-app/Cartouche-Fork/releases/download/v0.19.0/Cartouche-0.19.0.ipa",
                    "https://github.com/cartouche-app/Cartouche/archive/v0.19.0.zip",
                    "https://github.com/cartouche-app/Cartouche/releases/download/"):
            self.assertIsNone(repository.release_download(url, self.settings), url)
        self.assertEqual(repository.source_url(self.settings),
                         "https://raw.githubusercontent.com/cartouche-app/Cartouche/main/app/sidestore-source.json")

    def test_it_reads_as_the_rust_reads(self):
        rust = RUST.read_text(encoding="utf-8")
        self.assertIn('include_str!("../../../app/repository.env")', rust)
        found = digest(rust)
        self.assertEqual(found, READING, (
            f"repository.rs reads app/repository.env otherwise now: {', '.join(FUNCTIONS)} changed. Make "
            f"app/scripts/repository.py and these tests read it as they do, then set READING to {found!r}."))

    def test_cartouches_own_names_are_the_files(self):
        # Swift cannot read the file as it builds: its names are checked here.
        swift = SWIFT.read_text(encoding="utf-8")
        self.assertEqual(swift_constant(swift, "repository"), self.settings["CARTOUCHE_REPOSITORY"])
        self.assertEqual(swift_constant(swift, "formerRepository"), self.settings["CARTOUCHE_FORMER_REPOSITORY"])
        # Cartouche for Mac updates itself from the project's releases.
        updater = UPDATER.read_text(encoding="utf-8")
        self.assertEqual(swift_constant(updater, "repository"), self.settings["CARTOUCHE_REPOSITORY"])

    def test_the_built_in_sidestores_source_is_the_repositorys(self):
        # The built-in SideStore knows its source by its address: it stays
        # the one copies already installed have, under either repository, of
        # the same file (docs/decisions/203.md).
        config = (ROOT / "app" / "config.env").read_text(encoding="utf-8")
        found = re.search(r"^CARTOUCHE_SIDESTORE_SOURCE_URL=(.*)$", config, re.M)
        self.assertIsNotNone(found)
        addresses = {f"https://raw.githubusercontent.com/{self.settings[key]}/main/app/sidestore-source.json"
                     for key in ("CARTOUCHE_REPOSITORY", "CARTOUCHE_FORMER_REPOSITORY")}
        self.assertIn(found.group(1).strip(), addresses)

    def test_no_address_of_the_former_repository_is_written_in_the_code(self):
        self.assertEqual(former_addresses(ROOT), [], (
            "The former repository's address is app/repository.env's alone: read it there "
            "(installer/src-tauri/src/repository.rs, app/scripts/repository.py)"))

    def test_the_builds_that_read_it_run_when_it_changes(self):
        workflows = ROOT / ".github" / "workflows"
        installer = (workflows / "installer.yml").read_text(encoding="utf-8")
        paths = re.search(r"^  pull_request:\n    paths: \[(.*)\]$", installer, re.M)
        self.assertIsNotNone(paths)
        self.assertIn('"app/repository.env"', paths.group(1))
        builder = (workflows / "builder.yml").read_text(encoding="utf-8")
        files = re.search(r"^ *FILES=\((.*?)\)$", builder, re.M | re.S)
        self.assertIsNotNone(files)
        for name in ("app/repository.env", "installer/src-tauri/src/repository.rs"):
            self.assertIn(name, files.group(1).split())


if __name__ == "__main__":
    unittest.main()
