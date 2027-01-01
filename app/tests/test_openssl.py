"""LiveContainer builds without OpenSSL since January 2027: it signs with
iOS's own signer and reads a .p12 itself (LiveContainerSwiftUI/codesign),
where zsign and the OpenSSL its build downloaded did before. This build
downloads none, as app/scripts/build.sh did from f7965ef8 (November 2026)
to 9e6197dd: should the pinned LiveContainer ask for OpenSSL again, its
project names it, and this fails before a build on a Mac does.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "app" / "scripts" / "build.sh"
LIVECONTAINER = ROOT / "app" / "LiveContainer"


class OpenSSLTest(unittest.TestCase):
    def test_livecontainer_asks_for_no_openssl(self):
        if not (LIVECONTAINER / "LiveContainer.xcodeproj").is_dir():
            self.skipTest("app/LiveContainer is not checked out: git submodule update --init app/LiveContainer")
        project = (LIVECONTAINER / "LiveContainer.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")
        self.assertNotIn("OpenSSL", project, "LiveContainer links OpenSSL again: build.sh must provide it")
        self.assertFalse((LIVECONTAINER / ".github" / "prepare_dependencies.sh").exists(),
                         "LiveContainer downloads its dependencies again: build.sh must take them, pinned")
        self.assertFalse((LIVECONTAINER / "ZSign").exists(), "zsign is back in LiveContainer")

    def test_the_build_downloads_no_openssl(self):
        self.assertIsNone(re.search(r"openssl", BUILD.read_text(), re.I))


if __name__ == "__main__":
    unittest.main()
