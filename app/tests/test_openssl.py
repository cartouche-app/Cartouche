"""LiveContainer's OpenSSL, which app/scripts/build.sh downloads as
LiveContainer's own build does since f7965ef8 (November 2026): the address
build.sh pins is the one the pinned LiveContainer names, and the file is
checked against a SHA-256 before the build takes it.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "app" / "scripts" / "build.sh"
NAMED_BY = ROOT / "app" / "LiveContainer" / ".github" / "prepare_dependencies.sh"


def pinned(name: str) -> str:
    match = re.search(rf'^{name}="([^"]+)"$', BUILD.read_text(), re.M)
    assert match, f"build.sh pins no {name}"
    return match.group(1)


class OpenSSLTest(unittest.TestCase):
    def test_build_takes_the_openssl_the_pinned_livecontainer_names(self):
        if not NAMED_BY.is_file():
            self.skipTest("app/LiveContainer is not checked out: git submodule update --init app/LiveContainer")
        named = re.findall(r"https://\S+/OpenSSL\.xcframework\.zip", NAMED_BY.read_text())
        self.assertEqual(named, [pinned("OPENSSL_URL")],
                         "LiveContainer downloads another OpenSSL: pin its address and SHA-256 in build.sh")

    def test_the_file_is_checked_before_the_build_takes_it(self):
        self.assertRegex(pinned("OPENSSL_SHA256"), r"^[0-9a-f]{64}$")
        script = BUILD.read_text()
        check = script.index('shasum -a 256 -c -')
        self.assertLess(script.index('curl -fsSL --retry 3 -o "$WORK/openssl/OpenSSL.xcframework.zip"'), check)
        self.assertLess(check, script.index('unzip -q "$WORK/openssl/OpenSSL.xcframework.zip"'))
        self.assertLess(script.index("== LiveContainer's OpenSSL"), script.index("== building LiveContainer"))


if __name__ == "__main__":
    unittest.main()
