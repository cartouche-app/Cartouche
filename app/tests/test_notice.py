"""NOTICE.md names what Cartouche, Cartouche for Mac and the Cartouche
Installer carry of others' work, each under its app's title.

The repository says which: its submodules, the frameworks LiveContainer
carries ready-built, the Swift packages Cartouche for Mac pins, and the crates
that sign in to Apple, sign Cartouche and talk to the iPhone.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAMEWORKS = ROOT / "app" / "LiveContainer" / "Resources" / "Frameworks"
# What reaches the Apple account, signs Cartouche and reaches the iPhone,
# wherever a Cargo.lock has it.
CRATES = ("apple-codesign-quick", "idevice", "isideload")


def sections(text: str) -> dict[str, str]:
    """The text under each title of the second level of TEXT, by title."""
    parts = re.split(r"^## (.+)$", text, flags=re.MULTILINE)
    return dict(zip(parts[1::2], parts[2::2]))


class NoticeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.text = (ROOT / "NOTICE.md").read_text(encoding="utf-8")
        cls.sections = sections(cls.text)

    def test_every_submodule_is_named(self):
        modules = (ROOT / ".gitmodules").read_text(encoding="utf-8")
        paths = re.findall(r"^\s*path = (\S+)$", modules, flags=re.MULTILINE)
        self.assertIn("app/LiveContainer", paths)
        for path in paths:
            with self.subTest(path=path):
                self.assertIn(f"`{path}`", self.text)

    def test_every_framework_livecontainer_carries_is_named(self):
        frameworks = sorted(folder.name for folder in FRAMEWORKS.glob("*.framework"))
        self.assertTrue(frameworks, "LiveContainer carries no framework any more")
        for framework in frameworks:
            with self.subTest(framework=framework):
                self.assertIn(framework, self.sections["In the app"])

    def test_every_swift_package_of_the_mac_app_is_named(self):
        resolved = ROOT / "builder" / "mac" / "Package.resolved"
        pins = [pin["identity"] for pin in json.loads(resolved.read_text(encoding="utf-8"))["pins"]]
        self.assertIn("swift-nio-ssh", pins)
        for pin in pins:
            with self.subTest(package=pin):
                self.assertRegex(self.sections["Cartouche Builder"], rf"\b{re.escape(pin)}\b(?!-)")

    def test_the_crates_that_sign_are_named_in_each_app_that_has_them(self):
        for section, lock in (
            ("Cartouche Builder", ROOT / "builder" / "mac" / "signer" / "Cargo.lock"),
            ("Cartouche Installer", ROOT / "installer" / "src-tauri" / "Cargo.lock"),
        ):
            crates = set(re.findall(r'^name = "(.+)"$', lock.read_text(encoding="utf-8"), flags=re.MULTILINE))
            for crate in CRATES:
                with self.subTest(section=section, crate=crate):
                    self.assertIn(crate, crates, f"{lock} has it no more: take it out of here and of NOTICE.md")
                    self.assertIn(f"https://crates.io/crates/{crate})", self.sections[section])


if __name__ == "__main__":
    unittest.main()
