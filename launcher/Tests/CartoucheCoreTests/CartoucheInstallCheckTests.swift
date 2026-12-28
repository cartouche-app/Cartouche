import XCTest
@testable import CartoucheCore

/// Check my installation (CartoucheInstallCheck.swift, decision 243): the
/// links each copy has, by the way it was signed; where each stands, and the
/// button that sets it right; the copy the Installer signed with an Apple
/// ID, set up, and the copies the audit of 19 December 2026 found stopped:
/// signed by a signing app without the app group, installed by the player's
/// SideStore without LiveProcess, WireGuard's tunnel never up; and what
/// the report and the measurements say of it.
final class CartoucheInstallCheckTests: XCTestCase {
    typealias Check = CartoucheInstallCheck

    /// A copy the Cartouche Installer signed with an Apple ID, set up, its
    /// tunnel up, a games folder that answers, room, up to date, renewed
    /// every night.
    private var setUp: Check.Facts {
        var facts = Check.Facts(mode: .account, certificate: "works")
        facts.daysLeft = 5
        facts.hasPairingFile = true
        facts.signIn = .done
        facts.tunnelApp = .wireGuard
        facts.vpnConnected = true
        facts.tunnelWorked = true
        facts.folders = 1
        facts.foldersOffline = 0
        facts.freeBytes = 40 << 30
        facts.update = .upToDate
        facts.canUpdate = true
        facts.nightly = "renewed"
        return facts
    }

    private func row(_ link: Check.Link, _ facts: Check.Facts) -> Check.Row? {
        Check.rows(facts).first { $0.link == link }
    }

    func testACopySetUpWithAnAppleIDHasEveryLinkInPlace() {
        let rows = Check.rows(setUp)
        XCTAssertEqual(rows.map(\.link), Check.Link.allCases)
        XCTAssertEqual(rows.map(\.state), Array(repeating: .good, count: rows.count))
        XCTAssertEqual(rows.compactMap(\.fix), [])
        XCTAssertEqual(rows.first?.value, .days(5))
        XCTAssertEqual(row(.tunnel, setUp)?.value, .app(.wireGuard))
        XCTAssertEqual(row(.gamesFolders, setUp)?.value, .folders(offline: 0, count: 1))
        XCTAssertEqual(row(.freeSpace, setUp)?.value, .bytes(40 << 30))
        XCTAssertTrue(Check.count(rows) == (0, 0))
        XCTAssertFalse(Check.isChecking(rows))
    }

    /// The player's own certificate: no Apple ID, so none of its links;
    /// Increased Memory Limit as its profile allows it.
    func testAnOwnCertificateHasNoneOfTheAppleIDsLinks() {
        for mode in [CartoucheSigningMode.installer, .iPhone] {
            var facts = setUp
            facts.mode = mode
            facts.nightly = nil
            facts.canUpdate = false
            facts.update = .available("0.24.0")
            XCTAssertEqual(Check.rows(facts).map(\.link), [.signature, .memory, .gamesFolders, .freeSpace, .updates], "\(mode)")
            // A newer version is signed again where this one was: no button.
            XCTAssertEqual(row(.updates, facts), Check.Row(link: .updates, state: .warning, reason: .updateAvailable,
                                                          value: .version("0.24.0")))
            facts.memory = .leftOut
            XCTAssertEqual(row(.memory, facts)?.reason, .memoryLeftOut)
            XCTAssertEqual(row(.memory, facts)?.state, .warning)
            XCTAssertNil(row(.memory, facts)?.fix)
            facts.memory = .notInProfile
            XCTAssertEqual(row(.memory, facts)?.reason, .memoryNotInProfile)
            // A profile Cartouche does not read says nothing of it.
            facts.memory = nil
            XCTAssertNil(row(.memory, facts))
            // Its signature expired: signed again where it was, no button.
            facts.daysLeft = -1
            XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .problem, reason: .expired))
        }
    }

    /// Signed by a signing app without the app group its sign-in needs:
    /// none of the Apple ID's links can work, and the Cartouche Installer
    /// comes first (decision 241). 48 new copies of 3 to 19 December 2026.
    /// Not for a copy the player's own SideStore installed, whose
    /// certificate the Installer could revoke: the setup, as its first step.
    func testWithoutItsAppGroupTheCheckSendsWhereTheFirstStepDoes() {
        for mode in [CartoucheSigningMode.account, .sideStore] {
            for group in [CartoucheAppGroupFacts.State.leftOut, .another, .missing] {
                for installer in CartoucheAppGroupFacts.Installer.allCases {
                    var facts = setUp
                    facts.mode = mode
                    facts.appGroup = group
                    facts.installer = installer
                    let rows = Check.rows(facts)
                    let copy = "\(mode) \(group) \(installer)"
                    XCTAssertEqual(rows.map(\.link), [.signature, .appGroup, .gamesFolders, .freeSpace, .updates], copy)
                    XCTAssertEqual(rows[1].state, .problem, copy)
                    XCTAssertEqual(rows[1].fix, installer == .sideStore ? .setup : .getInstaller, copy)
                    XCTAssertEqual(rows[1].reason.rawValue, "appGroup" + group.rawValue.prefix(1).uppercased() + group.rawValue.dropFirst())
                }
            }
        }
    }

    /// The player's own SideStore installs Cartouche again with LiveProcess;
    /// AltStore cannot, and the Installer does.
    func testWithoutLiveProcessTheStoreThatInstalledItInstallsItAgain() {
        var facts = setUp
        facts.mode = .sideStore
        facts.liveProcessMissing = true
        XCTAssertEqual(row(.liveProcess, facts), Check.Row(link: .liveProcess, state: .problem, reason: .liveProcessMissing,
                                                           fix: .sideStoreReinstall))
        facts.installer = .altStore
        XCTAssertEqual(row(.liveProcess, facts)?.fix, .getInstaller)
        facts.mode = .account
        facts.installer = .sideStore
        XCTAssertEqual(row(.liveProcess, facts)?.fix, .getInstaller)
    }

    func testTheSetupSetsThePairingFileAndTheSignInRight() {
        var facts = setUp
        facts.hasPairingFile = false
        XCTAssertEqual(row(.pairing, facts), Check.Row(link: .pairing, state: .problem, reason: .pairingMissing, fix: .setup))
        for (step, reason) in [(CartoucheSignInStep.notSignedIn, Check.Reason.notSignedIn), (.notHere, .notSignedIn),
                               (.unfinished, .signInUnfinished)] {
            facts = setUp
            facts.signIn = step
            XCTAssertEqual(row(.appleID, facts), Check.Row(link: .appleID, state: .problem, reason: reason, fix: .setup))
        }
        facts = setUp
        facts.deviceLeft = true
        XCTAssertEqual(row(.appleID, facts)?.reason, .deviceLeft)
        // Apple's word on the session comes first: a sign-in again.
        facts.sessionExpired = true
        XCTAssertEqual(row(.appleID, facts)?.reason, .sessionExpired)
        XCTAssertEqual(row(.appleID, facts)?.fix, .setup)
    }

    /// WireGuard's tunnel never up on this copy: 35 of the 86 new copies of
    /// 10 to 19 December 2026 that went through WireGuard (decision 239).
    /// Once it has worked, or with LocalDevVPN, which Cartouche connects
    /// itself, the tunnel down asks nothing.
    func testATunnelThatNeverWorkedBreaksTheChain() {
        var facts = setUp
        facts.vpnConnected = false
        XCTAssertEqual(row(.tunnel, facts), Check.Row(link: .tunnel, state: .good, reason: .tunnelWorked, value: .app(.wireGuard)))
        facts.tunnelWorked = false
        XCTAssertEqual(row(.tunnel, facts), Check.Row(link: .tunnel, state: .problem, reason: .tunnelNeverWorked, fix: .tunnel,
                                                      value: .app(.wireGuard)))
        facts.tunnelApp = .localDevVPN
        XCTAssertEqual(row(.tunnel, facts)?.reason, .localDevVPN)
        XCTAssertEqual(row(.tunnel, facts)?.state, .good)
        // Cartouche for Mac renews it: no tunnel asked.
        facts.tunnelApp = .wireGuard
        facts.renewedByMac = true
        XCTAssertNil(row(.tunnel, facts))
    }

    func testTheSignatureFromNoneToItsLastDays() {
        var facts = setUp
        facts.certificate = "none"
        XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .problem, reason: .noCertificate, fix: .setup))
        facts.certificate = "refused"
        XCTAssertEqual(row(.signature, facts)?.reason, .certificateRefused)
        facts.revoked = true
        XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .problem, reason: .revoked, fix: .getInstaller))
        facts = setUp
        facts.daysLeft = -2
        XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .problem, reason: .expired, fix: .renew))
        facts.daysLeft = 2
        XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .warning, reason: .expiresSoon, fix: .renew,
                                                         value: .days(2)))
        facts.daysLeft = 3
        XCTAssertEqual(row(.signature, facts)?.state, .good)
        facts.certificate = "checking"
        XCTAssertEqual(row(.signature, facts)?.state, .checking)
        XCTAssertTrue(Check.isChecking(Check.rows(facts)))
        facts.daysLeft = nil
        facts.certificate = "works"
        XCTAssertEqual(row(.signature, facts), Check.Row(link: .signature, state: .good, reason: .certificateWorks))
    }

    func testIncreasedMemoryLimitWithAnAppleID() {
        var facts = setUp
        facts.memory = .leftOut
        XCTAssertEqual(row(.memory, facts), Check.Row(link: .memory, state: .warning, reason: .memoryMissing))
        // Until the setup is done, the built-in SideStore has not signed it.
        facts.setupComplete = false
        XCTAssertEqual(row(.memory, facts), Check.Row(link: .memory, state: .info, reason: .memoryAfterSetup))
        facts.canReinstallForMemory = true
        XCTAssertEqual(row(.memory, facts), Check.Row(link: .memory, state: .warning, reason: .memoryReinstall,
                                                      fix: .memoryReinstall))
    }

    func testTheGamesFoldersTheRoomAndTheUpdates() {
        var facts = setUp
        facts.folders = 0
        XCTAssertEqual(row(.gamesFolders, facts), Check.Row(link: .gamesFolders, state: .info, reason: .noFolder, fix: .storage))
        facts.folders = 3
        facts.foldersOffline = nil
        XCTAssertEqual(row(.gamesFolders, facts)?.state, .checking)
        facts.foldersOffline = 2
        XCTAssertEqual(row(.gamesFolders, facts), Check.Row(link: .gamesFolders, state: .warning, reason: .foldersOffline,
                                                            fix: .storage, value: .folders(offline: 2, count: 3)))
        // A folder of Files gone, or a password refused, waits for the
        // player: said before the servers that may answer from home, and
        // while Cartouche still tries them.
        facts.foldersUnread = 1
        let unread = Check.Row(link: .gamesFolders, state: .warning, reason: .foldersUnread, fix: .storage,
                               value: .foldersUnread(1, count: 3))
        XCTAssertEqual(row(.gamesFolders, facts), unread)
        facts.foldersOffline = nil
        XCTAssertEqual(row(.gamesFolders, facts), unread)
        facts.foldersOffline = 0
        XCTAssertEqual(row(.gamesFolders, facts), unread)
        XCTAssertEqual(Check.facts([unread]).map(\.value), ["warning, foldersUnread (1 of 3 not read), fix: storage"])
        facts.freeBytes = Check.roomNeeded - 1
        XCTAssertEqual(row(.freeSpace, facts), Check.Row(link: .freeSpace, state: .problem, reason: .roomShort,
                                                         value: .bytes(Check.roomNeeded - 1)))
        facts.freeBytes = Check.roomNeeded
        XCTAssertEqual(row(.freeSpace, facts)?.state, .good)
        facts.freeBytes = nil
        XCTAssertEqual(row(.freeSpace, facts)?.reason, .roomUnknown)
        facts.update = .available("0.24.0")
        XCTAssertEqual(row(.updates, facts)?.fix, .update)
        facts.update = .unread
        XCTAssertEqual(row(.updates, facts), Check.Row(link: .updates, state: .warning, reason: .sourceUnread, fix: .checkAgain))
        facts.update = .checking
        XCTAssertEqual(row(.updates, facts)?.state, .checking)
    }

    /// Until the page has asked again for the games folders and the source
    /// of updates, the check goes on: what Cartouche last found of them is
    /// neither shown nor measured.
    func testTheCheckWaitsForWhatThePageAsksAgain() {
        var facts = setUp
        facts.hasAsked = false
        XCTAssertEqual(row(.gamesFolders, facts), Check.Row(link: .gamesFolders, state: .checking, reason: .foldersChecking))
        XCTAssertEqual(row(.updates, facts), Check.Row(link: .updates, state: .checking, reason: .updatesChecking))
        XCTAssertTrue(Check.isChecking(Check.rows(facts)))
        // Without a games folder too.
        facts.folders = 0
        XCTAssertEqual(row(.gamesFolders, facts)?.reason, .noFolder)
        XCTAssertTrue(Check.isChecking(Check.rows(facts)))
        facts.hasAsked = true
        XCTAssertFalse(Check.isChecking(Check.rows(facts)))
    }

    func testRenewEveryNight() {
        var facts = setUp
        for name in ["waiting", "running", "renewed"] {
            facts.nightly = name
            XCTAssertEqual(row(.nightly, facts)?.reason, .nightlyWorks, name)
        }
        facts.nightly = "toMake"
        XCTAssertEqual(row(.nightly, facts), Check.Row(link: .nightly, state: .info, reason: .nightlyToMake, fix: .nightly))
        for name in ["failed", "notRunning", "stopped"] {
            facts.nightly = name
            XCTAssertEqual(row(.nightly, facts)?.state, .warning, name)
            XCTAssertEqual(row(.nightly, facts)?.fix, .nightly)
        }
    }

    /// The page shows what is wrong first, to set right from the top: what
    /// breaks the chain, then what may, then the others, each in the
    /// chain's order; the app group before the certificate, which comes of
    /// the sign-in it lets work.
    func testThePageShowsWhatIsWrongFirst() {
        XCTAssertEqual(Check.sections(Check.rows(setUp)).wrong, [])
        XCTAssertEqual(Check.sections(Check.rows(setUp)).others, Check.rows(setUp))
        var facts = setUp
        facts.daysLeft = 1
        facts.vpnConnected = false
        facts.tunnelWorked = false
        facts.folders = 0
        facts.update = .checking
        facts.nightly = "failed"
        let (wrong, others) = Check.sections(Check.rows(facts))
        XCTAssertEqual(wrong.map(\.link), [.tunnel, .signature, .nightly])
        XCTAssertEqual(others.map(\.link), [.appGroup, .liveProcess, .pairing, .appleID, .memory, .gamesFolders, .freeSpace, .updates])
        facts = setUp
        facts.certificate = "none"
        facts.appGroup = .leftOut
        XCTAssertEqual(Check.rows(facts).prefix(2).map(\.link), [.signature, .appGroup])
        XCTAssertEqual(Check.sections(Check.rows(facts)).wrong.map(\.link), [.appGroup, .signature])
    }

    /// Copy the report: each link, in English, never a name nor an
    /// address; and the measurements, names a programmer gave and numbers.
    func testWhatTheReportAndTheMeasurementsSay() {
        var facts = setUp
        facts.tunnelWorked = false
        facts.vpnConnected = false
        facts.folders = 2
        facts.foldersOffline = 1
        let rows = Check.rows(facts)
        let lines = Check.facts(rows)
        XCTAssertEqual(lines.map(\.name), rows.map(\.link.rawValue))
        XCTAssertEqual(lines.first { $0.name == "signature" }?.value, "good, certificateWorks (5 days)")
        XCTAssertEqual(lines.first { $0.name == "tunnel" }?.value, "problem, tunnelNeverWorked (WireGuard), fix: tunnel")
        XCTAssertEqual(lines.first { $0.name == "gamesFolders" }?.value, "warning, foldersOffline (1 of 2 offline), fix: storage")
        // A place or an account of the player's named as one of its words
        // takes none of them away.
        let environment = CartoucheReport.Environment(cartouche: "0.25.0", system: "27.1", device: "iPhone18,4", language: "fr", facts: [])
        let report = CartoucheReport(title: "Check my installation", message: "", facts: lines, environment: environment)
        XCTAssertEqual(report.redacted(by: CartoucheRedaction(names: ["storage", "WireGuard"], accounts: ["warning"])).facts, lines)
        let fields = Check.fields(rows)
        XCTAssertEqual(fields["tunnel"], .text("tunnelNeverWorked"))
        XCTAssertEqual(fields["gamesFolders"], .text("foldersOffline"))
        XCTAssertEqual(fields["problems"], .number(1))
        XCTAssertEqual(fields["warnings"], .number(1))
        XCTAssertEqual(Set(fields.keys), Set(rows.map(\.link.rawValue) + ["problems", "warnings"]))
        XCTAssertEqual(Check.fields(fix: .tunnel, under: .tunnel), ["link": .text("tunnel"), "fix": .text("tunnel")])
        XCTAssertEqual([Check.State.problem, .info, .warning, .good, .checking].sorted(), [.info, .good, .checking, .warning, .problem])
    }

    /// telemetry/README.md names every link, reason and fix the
    /// measurements send.
    func testTheTelemetrysReadmeTellsEveryName() throws {
        let readme = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("telemetry/README.md"), encoding: .utf8)
        let line = try XCTUnwrap(readme.split(separator: "\n").first { $0.hasPrefix("| `check.done` ") })
        for name in Check.Link.allCases.map(\.rawValue) + Check.Reason.allCases.map(\.rawValue) {
            XCTAssertTrue(line.contains("`" + name + "`"), name)
        }
        let fix = try XCTUnwrap(readme.split(separator: "\n").first { $0.hasPrefix("| `check.fix` ") })
        for name in Check.Fix.allCases.map(\.rawValue) {
            XCTAssertTrue(fix.contains("`" + name + "`"), name)
        }
    }
}
