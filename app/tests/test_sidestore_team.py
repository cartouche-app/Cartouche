"""Checks that a sign-in of the built-in SideStore takes the team that signed
Cartouche, when the Apple ID has several (app/patches/sidestore/0038):

- an Apple ID with a paid team often has its free one too. The Cartouche
  Installer signs with the first team Apple lists, a player's own SideStore
  with the one they picked in it, and the certificate left in Cartouche is
  that team's. The sign-in took the free team, whose certificates are others:
  it ended on "This Apple account already has a certificate", each time;
- when none of the account's certificates can be used, Cartouche's
  measurements say whether they are those of the team that signed Cartouche
  or another account's.

The choice is built and run with Swift where there is one, as the patches
leave it, with a stand-in for Cartouche's own signature. SideStore's sources
are read as app/scripts/prepare.sh leaves them, every patch applied. Needs
the SideStore submodule, with SideSign.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import block, patched
from test_sidestore_start_wait import declaration

FLOW = "SideStore/Core/Auth/Flows/CertificateProvisioningFlow.swift"
IMPORT = "SideStore/DeepLinks/ImportFromSideStore.swift"
SIGN_IN = "SideStore/Intents/CartoucheSignInIntent.swift"

# SideSign's teams, what the outcome keeps, and this app as it is signed.
STAND_INS = r'''
import Foundation

enum ALTTeamType { case free, individual, organization, unknown }

struct ALTTeam {
    let identifier: String
    let type: ALTTeamType
}

enum DeveloperPortalError: Error { case noTeams }

final class CartoucheOutcome: @unchecked Sendable {
    var facts: [String: String] = [:]
    func note(_ key: String, _ value: Any) { facts[key] = "\(value)" }
}

extension Bundle {
    enum Info { static var activeBundle: Bundle { .main } }
}

/// The entitlements in this app's signature, or none that can be read.
final class Signature: @unchecked Sendable {
    static let shared = Signature()
    var entitlements: String?

    func sign(_ team: String?) {
        entitlements = team.map { """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0"><dict>
            <key>application-identifier</key><string>\($0).cartouche</string>
            <key>com.apple.developer.team-identifier</key><string>\($0)</string>
            </dict></plist>
            """ }
    }
}

enum MachOParser {
    struct Unreadable: Error {}
    static func entitlements(at url: URL) throws -> String {
        guard let entitlements = Signature.shared.entitlements else { throw Unreadable() }
        return entitlements
    }
}
'''

CHECKS = r'''
@main
struct Checks {
    static func expect(_ condition: Bool, _ what: String) {
        guard !condition else { return }
        print("FAILED: \(what)")
        exit(1)
    }

    /// The team a sign-in takes of TEAMS, with Cartouche signed by SIGNER,
    /// and the type the outcome names.
    static func team(of teams: [ALTTeam], signedBy signer: String?) async -> String {
        Signature.shared.sign(signer)
        let handler = CartoucheSignInHandler()
        guard let team = try? await handler.resolveTeam(teams) else { return "none" }
        expect(handler.outcome.facts["teams"] == String(teams.count), "the outcome counts \(handler.outcome.facts)")
        return "\(team.identifier) \(handler.outcome.facts["teamType"] ?? "?")"
    }

    static func main() async {
        let free = ALTTeam(identifier: "FREE000001", type: .free)
        let paid = ALTTeam(identifier: "PAID000001", type: .individual)
        let company = ALTTeam(identifier: "COMPANY001", type: .organization)

        // The team that signed Cartouche, whatever it is and wherever Apple
        // lists it.
        for teams in [[free, paid, company], [company, paid, free]] {
            for (signer, expected) in [("PAID000001", "PAID000001 individual"), ("COMPANY001", "COMPANY001 organization"),
                                       ("FREE000001", "FREE000001 free")] {
                let taken = await team(of: teams, signedBy: signer)
                expect(taken == expected, "Cartouche signed by \(signer), of \(teams.map(\.identifier)): took \(taken)")
            }
        }
        // Another account's, or a signature that cannot be read: the free
        // team, or else the player's own, as SideStore's list shows them.
        for signer in ["ANOTHER001", nil] {
            var taken = await team(of: [company, paid, free], signedBy: signer)
            expect(taken == "FREE000001 free", "signed by \(signer ?? "nobody"): took \(taken)")
            taken = await team(of: [company, paid], signedBy: signer)
            expect(taken == "PAID000001 individual", "signed by \(signer ?? "nobody"), without a free team: took \(taken)")
            taken = await team(of: [company], signedBy: signer)
            expect(taken == "COMPANY001 organization", "signed by \(signer ?? "nobody"), a company's alone: took \(taken)")
            taken = await team(of: [], signedBy: signer)
            expect(taken == "none", "no team at all: took \(taken)")
        }
        print("team checks passed")
    }
}
'''

# Whose certificates none could be used of.
REFUSED = r'''
@main
struct Checks {
    static func main() async {
        for (team, signer, expected) in [("PAID000001", "PAID000001", "otherCertificate"), ("FREE000001", "PAID000001", "otherTeam"),
                                         ("FREE000001", nil, nil), (nil, "PAID000001", nil)] as [(String?, String?, String?)] {
            Signature.shared.sign(signer)
            let handler = CartoucheSignInHandler()
            await handler.noteRefusedTeam(team)
            guard handler.outcome.facts == (expected.map { ["reason": $0] } ?? [:]) else {
                print("FAILED: the certificates of \(team ?? "no team"), Cartouche signed by \(signer ?? "nobody"): \(handler.outcome.facts)")
                exit(1)
            }
        }
        print("refused team checks passed")
    }
}
'''


class SideStoreTeamTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sign_in = patched(SIGN_IN)
        importing = patched(IMPORT)
        isolation = re.search(r"(@MainActor\s+)?enum ImportFromSideStore", importing)
        if not isolation:
            raise AssertionError(f"ImportFromSideStore not found in {IMPORT}")
        cls.own_team = (f"{isolation.group(0)} {{\n    "
                        + declaration(importing, "static var ownTeamIdentifier: String?", "ImportFromSideStore.ownTeamIdentifier")
                        + "\n}\n")

    def handler(self, *functions: str) -> str:
        """The sign-in's handler, with the FUNCTIONS that start so alone."""
        return ("final class CartoucheSignInHandler: @unchecked Sendable {\n    let outcome = CartoucheOutcome()\n\n"
                + "\n\n".join(declaration(self.sign_in, function, f"CartoucheSignInHandler's {function}") for function in functions)
                + "\n}\n")

    def run_checks(self, handler: str, checks: str, passed: str) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            for name, text in (("StandIns.swift", STAND_INS + self.own_team), ("Handler.swift", handler),
                               ("Checks.swift", "import Foundation\n" + checks)):
                (folder / name).write_text(text, encoding="utf-8")
            built = subprocess.run([
                "swiftc", "-parse-as-library", "-module-name", "TeamChecks", "-module-cache-path", str(folder / "cache"),
                str(folder / "StandIns.swift"), str(folder / "Handler.swift"), str(folder / "Checks.swift"),
                "-o", str(folder / "checks"),
            ], capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            run = subprocess.run([str(folder / "checks")], capture_output=True, text=True, timeout=30)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn(passed, run.stdout)

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_team_that_signed_cartouche_comes_first(self):
        self.run_checks(self.handler("func resolveTeam(", "static func name(of type: ALTTeamType)"), CHECKS, "team checks passed")

    @unittest.skipUnless(shutil.which("swiftc"), "Needs Swift")
    def test_the_outcome_says_whose_the_refused_certificates_are(self):
        self.run_checks(self.handler("func noteRefusedTeam("), REFUSED, "refused team checks passed")

    def test_the_flow_keeps_the_team_it_refuses_for_the_outcome(self):
        refusal = block(patched(FLOW), "private func replaceCertificate(", "CertificateProvisioningFlow.replaceCertificate")
        self.assertIn("self.refusedTeamIdentifier = team.identifier", refusal)
        self.assertLess(refusal.index("self.refusedTeamIdentifier = "), refusal.index("throw OperationError.forbidden("))
        failed = self.sign_in[self.sign_in.index("_ = try await operation.execute()"):]
        self.assertIn("await handler.noteRefusedTeam(operation.certificateFlow.refusedTeamIdentifier)",
                      block(failed, "catch", "what the sign-in does once its operation failed"))


if __name__ == "__main__":
    unittest.main()
