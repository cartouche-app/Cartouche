"""Checks that the covers Cartouche reads every day line up:

- app/scripts/package.sh writes the address the launcher reads
  (launcher/Sources/CartoucheCoverList.swift), and app/scripts/build.sh
  passes the one in app/config.env;
- that address is the file the Showcase site workflow publishes on the
  site's domain, the covers the Live covers workflow found, which it calls
  it with: no branch holds them (docs/decisions/199.md).

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COVERS = ROOT / "launcher" / "Sources" / "CartoucheCoverList.swift"
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
BUILD = ROOT / "app" / "scripts" / "build.sh"
CONFIG = ROOT / "app" / "config.env"
WORKFLOW = ROOT / ".github" / "workflows" / "live-covers.yml"
SITE = ROOT / ".github" / "workflows" / "site.yml"
DOMAIN = ROOT / "site" / "CNAME"


def setting(key: str) -> str:
    for line in CONFIG.read_text(encoding="utf-8").splitlines():
        if line.startswith(key + "="):
            return line.split("=", 1)[1].strip()
    raise AssertionError(f"{key} is missing from app/config.env")


def found(pattern: str, text: str, what: str) -> re.Match:
    match = re.search(pattern, text)
    if not match:
        raise AssertionError(f"{what} not found")
    return match


class CoversTest(unittest.TestCase):
    def test_the_app_carries_the_covers_address(self):
        key = found(r'forInfoDictionaryKey: "(CartoucheCovers\w*)"',
                    COVERS.read_text(encoding="utf-8"), "the covers' Info.plist key").group(1)
        self.assertIn(f"Add :{key} string $COVERS_URL", PACKAGE.read_text(encoding="utf-8"))
        self.assertIn('--covers-url "$CARTOUCHE_COVERS_URL"', BUILD.read_text(encoding="utf-8"))

    def test_the_address_is_the_file_the_site_publishes(self):
        workflow = WORKFLOW.read_text(encoding="utf-8")
        site = SITE.read_text(encoding="utf-8")
        # The covers the first job checks and keeps, which the site's
        # workflow publishes, as covers.json at the site's root.
        artifact = found(r"- uses: actions/upload-artifact@\S+ # v\d+\n\s+with:\n\s+name: ([\w-]+)", workflow,
                         "the covers' artifact").group(1)
        self.assertRegex(workflow, r"uses: \./\.github/workflows/site\.yml[^\n]*\n\s+with:\n\s+covers: " + artifact + "\n")
        self.assertIn("cp build/covers/covers.json build/site/covers.json\n", site)
        domain = DOMAIN.read_text(encoding="utf-8").strip()
        self.assertEqual(setting("CARTOUCHE_COVERS_URL"), f"https://{domain}/covers.json")

    def test_no_branch_holds_them(self):
        for path in (WORKFLOW, SITE):
            text = path.read_text(encoding="utf-8")
            self.assertNotIn("git push", text, path.name)
            self.assertNotIn("contents: write", text, path.name)
        site = SITE.read_text(encoding="utf-8")
        self.assertIn("uses: actions/deploy-pages@", site)
        self.assertIn("if: ${{ !inputs.full && github.ref == 'refs/heads/main' }}", site)

    def test_the_mac_reads_them_there_too(self):
        covers = (ROOT / "builder" / "mac" / "Sources" / "BuilderKit" / "Covers.swift").read_text(encoding="utf-8")
        self.assertIn(f'URL(string: "{setting("CARTOUCHE_COVERS_URL")}")!', covers)

    def test_only_mains_workflow_publishes(self):
        workflow = WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("if: ${{ github.ref == 'refs/heads/main' }}", workflow)
        self.assertNotIn("pull_request", workflow)


if __name__ == "__main__":
    unittest.main()
