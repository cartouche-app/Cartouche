"""Checks that every install of a game leaves in its IPA the pipeline archives
made for the GPUs of other iPhones (docs/decisions/278.md). Three files of the
launcher install an IPA: a file of the iPhone's, a game of the games folders,
and one Cartouche Cloud built. Each lists what the IPA holds once, through
CartouchePipelineArchive.swift with this iPhone's GPU as Metal names it, and
so counts the room, reads and unpacks the same files.

Which files those are is tested in Swift
(launcher/Tests/CartoucheCoreTests/CartouchePipelineArchiveTests.swift), and
the first two installs in the harness (launcher/Harness/Tests, InstallTests
and StorageTests), which has nothing that stands in for Cartouche Cloud.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "launcher" / "Sources"


class PipelineArchiveTest(unittest.TestCase):
    def test_every_install_takes_this_iphones_archive_alone(self):
        installs = {}
        for path in sorted(SOURCES.glob("*.swift")):
            source = path.read_text(encoding="utf-8")
            if "try await installUnpacked(into:" in source:
                installs[path.name] = source
        self.assertEqual(sorted(installs), ["CartoucheGameActions.swift", "CartoucheGameInstallCloud.swift",
                                            "CartoucheGameInstallFile.swift"])
        for name, source in installs.items():
            with self.subTest(name=name):
                self.assertEqual(source.count("CartoucheZip.entries(of:"), 1, "what the IPA holds, listed once")
                self.assertEqual(source.count("CartoucheZip.extract(source, entries: entries,"), 1)
                taken = re.findall(r"CartouchePipelineArchive\.entries\(([^,]+),\s+for: ([^)]+)\)", source)
                self.assertEqual(len(taken), 1, "without the archives of other GPUs")
                listed, gpu = taken[0]
                self.assertIn(listed, ("entries", "try await CartoucheZip.entries(of: source)"))
                self.assertEqual(gpu, "CartoucheDevice.gpuArchitecture")


if __name__ == "__main__":
    unittest.main()
