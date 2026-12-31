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
- each install unpacks its IPA in the task that a stop cancels, from
  outside Cartouche or from its card: the unpacking ends with it
  (CartoucheZip.extract, launcher/Harness/Tests/UnpackTests.swift);
- each stage of an install or a copy is one a stop ends, or one where the
  game is in place already;
- one that Cartouche's own end cut short is written down as it goes, and told
  as Cartouche opens again (CartoucheGameUnfinished.swift).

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
STOP = SOURCES / "CartoucheGameStop.swift"
EXPORT = SOURCES / "CartoucheGameExport.swift"
CARD = SOURCES / "CartoucheGameWorkView.swift"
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
        # From the Live Activity or by iOS, and from the card.
        self.assertEqual(re.findall(r"transfer\??\.cancel\(\)", STOP.read_text(encoding="utf-8")),
                         ["transfer.cancel()", "transfer?.cancel()"])
        for source in INSTALLS:
            with self.subTest(source.name):
                tasks = source.read_text(encoding="utf-8").split("\n        transfer = Task {\n")
                self.assertEqual(len(tasks), 2, "one install to a file")
                # To the task's own end, eight spaces in.
                self.assertIn("try await CartoucheZip.extract(", tasks[1].split("\n        }\n")[0])

    def test_each_stage_says_whether_a_stop_ends_it(self):
        # The card has Stop until the game is in place, and a stop outside
        # Cartouche is not heard from then on: a stage in neither list would
        # have no Stop, or lose the end of an install.
        def listed(name: str, source: Path) -> set[str]:
            found = re.search(rf"static let {name}: Set<String> = \[([^\]]+)\]", source.read_text(encoding="utf-8"))
            return set(re.findall(r'"(\w+)"', found.group(1)))

        ends, finishing = listed("stoppable", CARD), listed("finishing", STOP)
        self.assertEqual(ends & finishing, set())
        stages = set()
        for source in (*INSTALLS, EXPORT, CARD):
            text = source.read_text(encoding="utf-8")
            stages |= set(re.findall(r'\bstage = "(\w+)"', text))
            stages |= set(re.findall(r'CartoucheGameWork\([^\n]*(?:\n[^\n]*){0,3}?stage: "(\w+)"', text))
        # The stages of a start, which takes seconds and has no Stop.
        self.assertEqual(stages - {"preparing", "savesFinishing", "starting"}, ends | finishing)

    def test_one_cut_short_is_told_as_cartouche_opens(self):
        # What is told, the harness plays (InstallTests.swift); it has no
        # Cartouche that opens.
        self.assertIn("CartoucheInstallWatch.shared.follow(work, from: installing?.from)", ACTIONS.read_text(encoding="utf-8"))
        opening = (SOURCES / "CartoucheRootView.swift").read_text(encoding="utf-8")
        self.assertLess(opening.index("CartoucheGameActions.leftoverGone"), opening.index("CartoucheGameActions.tellUnfinished()"),
                        "what it left goes first")


if __name__ == "__main__":
    unittest.main()
