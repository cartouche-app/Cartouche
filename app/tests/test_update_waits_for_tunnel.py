"""Checks that an update of Cartouche that failed with the tunnel down leads
to the tunnel's page, and starts again by itself, once, as soon as the
tunnel is up (decision 240).

From 10 to 19 December, the updates of 14 copies stopped 17 times because
the tunnel the built-in SideStore reaches the iPhone through, WireGuard's or
LocalDevVPN's, was down as SideStore looked for the iPhone. Their card said
to connect it, then Done: the player had to start the update again from the
System page, or wait for the console to offer it again. Now the card says
that Cartouche starts the update again by itself as soon as the tunnel is
up, leads to the tunnel's page (CartoucheTunnelView, decision 239), and
looks for the tunnel while it shows; an update Cartouche started again so
waits no more if it fails.

The update's code needs UIKit and the built-in SideStore, which only the Mac
CI builds: this test reads it, as test_install_reads_build.py does. The rule
itself is tested in the package (CartoucheUpdateWaitTests), and the UI test
SystemUITests.testAnUpdateThatFailedWithTheTunnelDownStartsAgainOnceItIsUp
drives the card, the tunnel's page and the update started again in the
gallery.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAUNCHER = ROOT / "launcher"
SOURCES = LAUNCHER / "Sources"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    """The function that SIGNATURE starts, up to its closing brace."""
    start = source.find(signature)
    if start == -1:
        raise AssertionError("not found: " + signature)
    return source[start:source.find("\n    }\n", start)]


class UpdateWaitsForTunnelTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.updates = read(SOURCES / "CartoucheUpdates.swift")
        cls.view = read(SOURCES / "CartoucheUpdateView.swift")
        cls.telemetry = read(SOURCES / "CartoucheTelemetry.swift")

    def test_the_rule_is_built_and_tested_on_its_own(self):
        self.assertTrue((SOURCES / "CartoucheUpdateWait.swift").exists())
        self.assertIn('"CartoucheUpdateWait.swift",', read(LAUNCHER / "Package.swift"))
        self.assertTrue((LAUNCHER / "Tests" / "CartoucheCoreTests" / "CartoucheUpdateWaitTests.swift").exists())

    def test_a_failure_with_the_tunnel_down_waits_for_it_once(self):
        failed = body(self.updates, "    private func failed(")
        self.assertIn("CartoucheUpdateWait.of(failure, automatic: automatic)", failed)
        self.assertIn("waiting = wait.map", failed)
        # Sent with the error: what it waits for, and that Cartouche had
        # started it again by itself.
        self.assertIn("failure.details[CartoucheUpdateWait.field]", failed)
        self.assertIn("failure.details[CartoucheUpdateWait.automaticField]", failed)
        # Once: the next update is not one Cartouche started again.
        self.assertIn("automatic = false", failed)

    def test_it_starts_again_by_itself_with_the_tunnel_up_in_front(self):
        again = body(self.updates, "    func startAgainIfBack(")
        self.assertIn("CartoucheVPN.isConnected", again)
        self.assertIn("applicationState == .active", again)
        self.assertEqual(len(re.findall(r"run\(.*automatic: true\)", again)), 2, "the update and the reinstall")
        run = body(self.updates, "    private func run(")
        self.assertIn("self.automatic = automatic", run)
        self.assertIn("waiting = nil", run)

    def test_putting_it_off_or_done_ends_the_wait(self):
        self.assertIn("waiting = nil", body(self.updates, "    func dismissNotice("))
        stop = body(self.updates, "    func stopWaiting(")
        self.assertIn("waiting = nil", stop)
        self.assertIn("later()", stop)

    def test_the_card_leads_to_the_tunnels_page_and_looks_for_the_tunnel(self):
        self.assertIn("CartoucheTunnelView(onUp: { startAgain() })", self.view)
        self.assertIn("updates.stopWaiting()", self.view)
        self.assertIn(".task(id: updates.waiting)", self.view)
        self.assertIn("UIApplication.didBecomeActiveNotification", self.view)
        self.assertIn("CartoucheText.updateConnectTunnel", self.view)

    def test_the_next_versions_first_start_says_it_was_started_again(self):
        self.assertIn("CartoucheUpdates.takeAutomatic(updatedTo: version)", self.telemetry)
        self.assertIn("fields[CartoucheUpdateWait.automaticField]", self.telemetry)
        # A failure forgets it, as the bridge's retries.
        finished = body(self.updates, "    private func finished(")
        self.assertIn("defaults.removeObject(forKey: Self.automaticKey)", finished)

    def test_its_words_are_in_every_language(self):
        catalog = json.loads(read(SOURCES / "Cartouche.xcstrings"))["strings"]
        for key in ("updates.waits.tunnel", "updates.tunnel.connect", "memoryReinstall.waits.tunnel"):
            with self.subTest(key=key):
                localizations = catalog[key]["localizations"]
                self.assertEqual(sorted(localizations), ["de", "en", "es", "fr"])
                for language, unit in localizations.items():
                    self.assertEqual(unit["stringUnit"]["value"].count("%@"), 1, language)

    def test_the_measures_are_documented(self):
        readme = read(ROOT / "telemetry" / "README.md")
        self.assertIn("decision 240", readme)
        self.assertRegex(readme, r"`waits`")
        privacy = read(ROOT / "docs" / "privacy.md")
        self.assertIn("decision 240", privacy)

    def test_the_gallery_shows_it(self):
        scenarios = json.loads(read(LAUNCHER / "Gallery" / "scenarios.json"))
        works = {scenario["name"]: scenario.get("work") for scenario in scenarios["scenarios"]}
        self.assertEqual(works.get("iphone-update-tunnel"), "update-tunnel")
        self.assertIn('case "update-tunnel":', read(LAUNCHER / "Gallery" / "Sources" / "GalleryUpdates.swift"))


if __name__ == "__main__":
    unittest.main()
