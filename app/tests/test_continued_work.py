"""Checks that the installs and copies iOS goes on with once the player
leaves Cartouche (launcher/Sources/CartoucheContinuedWork.swift) can run:
iOS runs such a step only when the app's Info.plist lists its identifier
under the bundle identifier the app runs as, which signing changes.

- app/scripts/package.sh lists "<bundle identifier>.<context>.*" under
  BGTaskSchedulerPermittedIdentifiers, with the context the launcher names
  its steps with, and the launcher looks for that very entry;
- the built-in SideStore moves the entries of that list under the bundle
  identifier it signs Cartouche with (ResignAppOperation), and the
  Cartouche Installer builds with the isideload whose own move was read;
- each install unpacks its IPA in the task that a stop from outside
  Cartouche cancels: the unpacking ends with it (CartoucheZip.extract,
  launcher/Harness/Tests/UnpackTests.swift).

Needs the SideStore submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
CONTINUED = SOURCES / "CartoucheContinuedWork.swift"
# The installs: from the games folder, from Files or another app, and from
# Cartouche Cloud.
ACTIONS = SOURCES / "CartoucheGameActions.swift"
INSTALLS = (ACTIONS, SOURCES / "CartoucheGameInstallFile.swift", SOURCES / "CartoucheGameInstallCloud.swift")
PACKAGE = ROOT / "app" / "scripts" / "package.sh"
RESIGN = ROOT / "app" / "SideStore" / "SideStore" / "Core" / "Operations" / "PipelineOperations" / "ResignAppOperation.swift"
CARGO = ROOT / "installer" / "src-tauri" / "Cargo.toml"
KEY = "BGTaskSchedulerPermittedIdentifiers"
# The isideload whose set_bundle_identifier (src/sideload/bundle.rs) was read:
# it moves the entries of BGTaskSchedulerPermittedIdentifiers under the
# bundle identifier it signs the app with, as it moves the app's own.
CHECKED_ISIDELOAD = "0.6.0"


class ContinuedWorkTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.swift = CONTINUED.read_text(encoding="utf-8")
        context = re.search(r'static let context = "([^"]+)"', cls.swift)
        if not context:
            raise AssertionError(f"{CONTINUED.name} names no context for its identifiers")
        cls.context = context.group(1)

    def test_the_info_plist_lists_the_launchers_identifiers(self):
        script = PACKAGE.read_text(encoding="utf-8")
        self.assertIn(f'$PB -c "Add :{KEY} array" "$APP/Info.plist"', script)
        added = re.findall(r'\$PB -c "Add :' + KEY + r': string ([^"]+)" "\$APP/Info.plist"', script)
        self.assertEqual(added, [f"$BUNDLE_ID.{self.context}.*"])
        # The launcher asks for a step only under that entry, moved under the
        # bundle identifier it runs as: iOS would take the request, and never
        # run it, for an identifier the list does not cover.
        self.assertIn(r'permitted.contains("\(bundleID).\(context).*") ? "\(bundleID).\(context)." : nil', self.swift)

    def test_the_built_in_sidestore_moves_them_under_the_signed_identifier(self):
        source = RESIGN.read_text(encoding="utf-8")
        self.assertIn(f'infoDictionary["{KEY}"] = taskIDs', source)
        rewrite = re.search(r"func rewrittenTaskSchedulerIdentifiers\(.*?\n    \}\n", source, re.S)
        self.assertIsNotNone(rewrite, "ResignAppOperation no longer moves the identifiers")
        self.assertIn('taskID.hasPrefix(originalBundleID + ".")', rewrite.group(0))
        self.assertIn("newBundleID + taskID.dropFirst(originalBundleID.count)", rewrite.group(0))

    def test_the_installer_builds_with_the_isideload_that_was_read(self):
        cargo = re.search(r'^isideload\s*=\s*\{[^}]*version\s*=\s*"([^"]+)"', CARGO.read_text(encoding="utf-8"), re.M)
        self.assertIsNotNone(cargo, f"{CARGO.relative_to(ROOT)} no longer names isideload")
        self.assertEqual(cargo.group(1), CHECKED_ISIDELOAD,
                         "the Installer builds with another isideload: check that it still moves "
                         f"{KEY} under the bundle identifier it signs with, then name it here")

    def test_each_install_unpacks_in_the_task_a_stop_cancels(self):
        self.assertIn("transfer?.cancel()", ACTIONS.read_text(encoding="utf-8"))
        for source in INSTALLS:
            with self.subTest(source.name):
                tasks = source.read_text(encoding="utf-8").split("\n        transfer = Task {\n")
                self.assertEqual(len(tasks), 2, "one install to a file")
                # To the task's own end, eight spaces in.
                self.assertIn("try await CartoucheZip.extract(", tasks[1].split("\n        }\n")[0])


if __name__ == "__main__":
    unittest.main()
