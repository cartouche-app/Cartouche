//
//  CartoucheInstallCheck.swift
//  CartoucheCore
//
//  Check my installation, on the System page (decision 243): the whole
//  chain a copy of Cartouche needs, from its signature to its games and its
//  updates, each link read where Cartouche keeps it, with what is wrong and
//  the button that sets it right. The setup reads the certificate, the
//  pairing file and the Apple ID; this goes on to the app group, LiveProcess,
//  the tunnel, Increased Memory Limit, the games folders, the room on the
//  iPhone, the updates and the automation of every night. Copy the report
//  gives the same, in English, for the players' support on Discord, and the
//  game measurements hear where each link stood (check.done).
//
//  The links and their rules, from plain values: Foundation only, so that
//  swift test checks them (launcher/Package.swift). The page that reads
//  them, and the buttons, are CartoucheInstallCheckView.swift.
//

import Foundation

enum CartoucheInstallCheck {
    /// A link of the chain, in its order, which the report keeps; the page
    /// shows what is wrong first (sections).
    enum Link: String, CaseIterable, Sendable {
        /// The certificate Cartouche is signed with: there, accepted by
        /// iOS, not revoked, and how long it lasts.
        case signature
        /// With an Apple ID: the app group the built-in SideStore keeps its
        /// database in, which a signing app leaves out.
        case appGroup
        /// With an Apple ID: LiveContainer's LiveProcess, which the built-in
        /// SideStore runs in.
        case liveProcess
        /// With an Apple ID: this iPhone's pairing file.
        case pairing
        /// With an Apple ID: the built-in SideStore's sign-in.
        case appleID
        /// With an Apple ID: LocalDevVPN, or WireGuard's tunnel, which the
        /// built-in SideStore reaches this iPhone through.
        case tunnel
        /// Increased Memory Limit, which most games need.
        case memory
        /// The games folders: whether each answers from here, and was read
        /// the last time.
        case gamesFolders
        /// The room left on the iPhone.
        case freeSpace
        /// Cartouche's source of updates: read, and whether a newer
        /// version is out.
        case updates
        /// With an Apple ID: Renew every night, the automation of Shortcuts.
        case nightly
    }

    /// Where a link stands, the worst last.
    enum State: String, Comparable, Sendable {
        /// Nothing to do, and nothing wrong: no games folder chosen, the
        /// automation of every night not made.
        case info
        case good
        /// Read now: the certificate's check, the games folders, the
        /// source of updates.
        case checking
        /// Works, and may not for long, or less well than it could.
        case warning
        /// Breaks the chain: what follows it cannot work.
        case problem

        private var rank: Int {
            switch self {
            case .info: return 0
            case .good: return 1
            case .checking: return 2
            case .warning: return 3
            case .problem: return 4
            }
        }

        static func < (lhs: State, rhs: State) -> Bool { lhs.rank < rhs.rank }
    }

    /// Why a link stands where it does: the page's words, and the
    /// report's, as names a programmer gave.
    enum Reason: String, CaseIterable, Sendable {
        case certificateWorks, certificateChecking, noCertificate, certificateRefused, revoked, expired, expiresSoon
        case appGroupWorks, appGroupLeftOut, appGroupAnother, appGroupMissing
        case liveProcessThere, liveProcessMissing
        case pairingThere, pairingMissing
        case signedIn, notSignedIn, signInUnfinished, deviceLeft, sessionExpired
        case tunnelUp, tunnelWorked, tunnelNeverWorked, localDevVPN
        case memoryGranted, memoryReinstall, memoryAfterSetup, memoryMissing, memoryLeftOut, memoryNotInProfile
        case foldersReached, foldersChecking, foldersOffline, foldersUnread, noFolder
        case roomEnough, roomShort, roomUnknown
        case upToDate, updatesChecking, updateAvailable, sourceUnread
        case nightlyWorks, nightlyToMake, nightlyTrouble
    }

    /// What sets a link right: the button under it.
    enum Fix: String, CaseIterable, Sendable {
        /// The setup: the pairing file, the sign-in, the certificate.
        case setup
        /// Renew now.
        case renew
        /// The Install section of Cartouche's site, with the Cartouche
        /// Installer, which signs Cartouche with all it needs.
        case getInstaller
        /// The player's own SideStore installs Cartouche again, with
        /// LiveProcess.
        case sideStoreReinstall
        /// The tunnel's page: WireGuard and Cartouche's tunnel.
        case tunnel
        /// Cartouche installs itself again, with Increased Memory Limit.
        case memoryReinstall
        /// The Storage page.
        case storage
        /// Update Cartouche.
        case update
        /// Read the source of updates again.
        case checkAgain
        /// The page of Renew every night.
        case nightly
    }

    /// Where Cartouche's source of updates stands.
    enum Update: Equatable, Sendable {
        case checking
        case upToDate
        /// A newer version, VERSION.
        case available(String)
        /// The source did not answer, or not with what Cartouche reads.
        case unread
    }

    /// The parts of this copy of Cartouche the check reads, as plain values.
    struct Facts: Equatable, Sendable {
        var mode: CartoucheSigningMode
        /// Where LiveContainer's certificate stands: none, checking, works
        /// or refused (CartoucheSetupFacts.certificate).
        var certificate: String
        /// The days left to the signature, below 0 once expired; nil when
        /// Cartouche cannot read them.
        var daysLeft: Int?
        /// Apple revoked the certificate, as a renewal or an update found.
        var revoked = false
        var appGroup: CartoucheAppGroupFacts.State = .works
        var installer: CartoucheAppGroupFacts.Installer = .sideStore
        var liveProcessMissing = false
        var hasPairingFile = false
        var signIn: CartoucheSignInStep = .notSignedIn
        /// This iPhone is left to register with the Apple ID.
        var deviceLeft = false
        /// Apple said the Apple ID's session has expired.
        var sessionExpired = false
        /// Cartouche for Mac renews this copy, and asks nothing of the
        /// tunnel (decision 165).
        var renewedByMac = false
        var tunnelApp: CartoucheTunnelApp = .wireGuard
        var vpnConnected = false
        /// WireGuard's tunnel has worked once on this copy (decision 239).
        var tunnelWorked = false
        /// Increased Memory Limit: given, or not and why; nil when the
        /// profile of the player's own certificate does not read.
        var memory: CartoucheOwnSignature.Grant? = .granted
        /// With an Apple ID: Cartouche can install itself again for it now.
        var canReinstallForMemory = false
        /// The setup is done: the certificate, and with an Apple ID, the
        /// pairing file and the sign-in.
        var setupComplete = true
        /// Whether the page has asked again for the games folders and the
        /// source of updates: until then they are being read, rather than
        /// as Cartouche last found them.
        var hasAsked = true
        /// The games folders in use, and how many of them did not answer
        /// from here: nil while Cartouche tries them.
        var folders = 0
        var foldersOffline: Int? = 0
        /// How many of those that answer Cartouche could not read the last
        /// time: a folder of Files gone, a password refused.
        var foldersUnread = 0
        /// What is free on the iPhone's disk, without what iOS could purge;
        /// nil when iOS does not say.
        var freeBytes: Int64?
        var update: Update = .checking
        /// Cartouche can install the newer version itself.
        var canUpdate = false
        /// Renew every night: its state's name
        /// (CartoucheNightlyRenewal.State.name); nil without an Apple ID.
        var nightly: String?

        /// Whether the Apple ID's links apply: the IPAs that sign in with
        /// one, with the app group their sign-in needs.
        var signsInWithAppleID: Bool { mode.needsAppGroup && appGroup == .works }
    }

    /// A link as the page shows it.
    struct Row: Equatable, Sendable {
        let link: Link
        let state: State
        let reason: Reason
        var fix: Fix? = nil
        /// What the words of REASON take: the days left, the room free, the
        /// version, the games folders.
        var value: Value? = nil
    }

    /// A number or a name the words of a reason take.
    enum Value: Equatable, Sendable {
        case days(Int)
        case bytes(Int64)
        case version(String)
        /// OFFLINE of the COUNT games folders.
        case folders(offline: Int, count: Int)
        /// UNREAD of the COUNT games folders.
        case foldersUnread(Int, count: Int)
        case app(CartoucheTunnelApp)
    }

    /// The room under which nxnative stops a game whose memory is in files,
    /// and an install may not fit (CartoucheGameRoom).
    static let roomNeeded = CartoucheGameRoom.defaultMinimumBytes

    /// The signature's last days, as the System page warns of them.
    static let lastDays = 2

    // MARK: The links

    /// The links that apply to FACTS, in their order.
    static func rows(_ facts: Facts) -> [Row] {
        var rows = [signature(facts)]
        if facts.mode.needsAppGroup {
            rows.append(appGroup(facts))
        }
        if facts.signsInWithAppleID {
            rows.append(Row(link: .liveProcess, state: facts.liveProcessMissing ? .problem : .good,
                            reason: facts.liveProcessMissing ? .liveProcessMissing : .liveProcessThere,
                            fix: facts.liveProcessMissing
                                ? (facts.mode == .sideStore && facts.installer.handsOverPairingAndCertificate
                                   ? .sideStoreReinstall : .getInstaller)
                                : nil))
            rows.append(Row(link: .pairing, state: facts.hasPairingFile ? .good : .problem,
                            reason: facts.hasPairingFile ? .pairingThere : .pairingMissing,
                            fix: facts.hasPairingFile ? nil : .setup))
            rows.append(appleID(facts))
            if !facts.renewedByMac {
                rows.append(tunnel(facts))
            }
        }
        if let memory = memory(facts) {
            rows.append(memory)
        }
        rows.append(gamesFolders(facts))
        rows.append(freeSpace(facts))
        rows.append(updates(facts))
        if facts.signsInWithAppleID, let nightly = nightly(facts) {
            rows.append(nightly)
        }
        return rows
    }

    private static func signature(_ facts: Facts) -> Row {
        let renews = facts.signsInWithAppleID
        if facts.certificate == "none" {
            return Row(link: .signature, state: .problem, reason: .noCertificate, fix: .setup)
        }
        if facts.revoked {
            return Row(link: .signature, state: .problem, reason: .revoked, fix: renews ? .getInstaller : nil)
        }
        if facts.certificate == "refused" {
            return Row(link: .signature, state: .problem, reason: .certificateRefused, fix: .setup)
        }
        if let days = facts.daysLeft, days < 0 {
            return Row(link: .signature, state: .problem, reason: .expired, fix: renews ? .renew : nil)
        }
        if facts.certificate == "checking" {
            return Row(link: .signature, state: .checking, reason: .certificateChecking)
        }
        if let days = facts.daysLeft, days <= lastDays {
            return Row(link: .signature, state: .warning, reason: .expiresSoon, fix: renews ? .renew : nil, value: .days(days))
        }
        return Row(link: .signature, state: .good, reason: .certificateWorks, value: facts.daysLeft.map { .days($0) })
    }

    /// Signed by a signing app without the app group: the Apple ID's
    /// sign-in cannot work, and the Cartouche Installer, on a computer,
    /// signs Cartouche with all it needs. A copy the player's own SideStore
    /// installed goes to the setup, as its first step does not lead with
    /// the Installer (decision 241).
    private static func appGroup(_ facts: Facts) -> Row {
        let fix: Fix = CartoucheWithoutInstaller.otherIPA.leadsWithInstaller(installedBy: facts.installer)
            ? .getInstaller : .setup
        switch facts.appGroup {
        case .works: return Row(link: .appGroup, state: .good, reason: .appGroupWorks)
        case .leftOut: return Row(link: .appGroup, state: .problem, reason: .appGroupLeftOut, fix: fix)
        case .another: return Row(link: .appGroup, state: .problem, reason: .appGroupAnother, fix: fix)
        case .missing: return Row(link: .appGroup, state: .problem, reason: .appGroupMissing, fix: fix)
        }
    }

    private static func appleID(_ facts: Facts) -> Row {
        if facts.sessionExpired {
            return Row(link: .appleID, state: .problem, reason: .sessionExpired, fix: .setup)
        }
        switch facts.signIn {
        case .notSignedIn, .notHere: return Row(link: .appleID, state: .problem, reason: .notSignedIn, fix: .setup)
        case .unfinished: return Row(link: .appleID, state: .problem, reason: .signInUnfinished, fix: .setup)
        case .done:
            if facts.deviceLeft { return Row(link: .appleID, state: .problem, reason: .deviceLeft, fix: .setup) }
            return Row(link: .appleID, state: .good, reason: .signedIn)
        }
    }

    /// LocalDevVPN, which Cartouche connects when it needs it, asks
    /// nothing; WireGuard, which the player turns on, once its tunnel has
    /// worked on this copy (decision 239).
    private static func tunnel(_ facts: Facts) -> Row {
        if facts.vpnConnected {
            return Row(link: .tunnel, state: .good, reason: .tunnelUp, value: .app(facts.tunnelApp))
        }
        switch facts.tunnelApp {
        case .localDevVPN:
            return Row(link: .tunnel, state: .good, reason: .localDevVPN, value: .app(.localDevVPN))
        case .wireGuard:
            return facts.tunnelWorked
                ? Row(link: .tunnel, state: .good, reason: .tunnelWorked, value: .app(.wireGuard))
                : Row(link: .tunnel, state: .problem, reason: .tunnelNeverWorked, fix: .tunnel, value: .app(.wireGuard))
        }
    }

    /// With an Apple ID, the built-in SideStore signs Cartouche with it
    /// once set up; with the player's own certificate, the profile decides.
    private static func memory(_ facts: Facts) -> Row? {
        if facts.mode.needsAppGroup {
            guard facts.signsInWithAppleID else { return nil }
            if facts.memory == .granted { return Row(link: .memory, state: .good, reason: .memoryGranted) }
            if facts.canReinstallForMemory {
                return Row(link: .memory, state: .warning, reason: .memoryReinstall, fix: .memoryReinstall)
            }
            return facts.setupComplete
                ? Row(link: .memory, state: .warning, reason: .memoryMissing)
                : Row(link: .memory, state: .info, reason: .memoryAfterSetup)
        }
        switch facts.memory {
        case .granted?: return Row(link: .memory, state: .good, reason: .memoryGranted)
        case .leftOut?: return Row(link: .memory, state: .warning, reason: .memoryLeftOut)
        case .notInProfile?: return Row(link: .memory, state: .warning, reason: .memoryNotInProfile)
        case nil: return nil
        }
    }

    private static func gamesFolders(_ facts: Facts) -> Row {
        guard facts.folders > 0 else {
            return Row(link: .gamesFolders, state: .info, reason: .noFolder, fix: .storage)
        }
        // First: such a folder waits for the player, where one that does
        // not answer from here may answer from home.
        guard facts.foldersUnread == 0 else {
            return Row(link: .gamesFolders, state: .warning, reason: .foldersUnread, fix: .storage,
                       value: .foldersUnread(min(facts.foldersUnread, facts.folders), count: facts.folders))
        }
        guard facts.hasAsked, let offline = facts.foldersOffline else {
            return Row(link: .gamesFolders, state: .checking, reason: .foldersChecking)
        }
        guard offline == 0 else {
            return Row(link: .gamesFolders, state: .warning, reason: .foldersOffline, fix: .storage,
                       value: .folders(offline: min(offline, facts.folders), count: facts.folders))
        }
        return Row(link: .gamesFolders, state: .good, reason: .foldersReached, value: .folders(offline: 0, count: facts.folders))
    }

    private static func freeSpace(_ facts: Facts) -> Row {
        guard let free = facts.freeBytes else { return Row(link: .freeSpace, state: .info, reason: .roomUnknown) }
        return free < roomNeeded
            ? Row(link: .freeSpace, state: .problem, reason: .roomShort, value: .bytes(free))
            : Row(link: .freeSpace, state: .good, reason: .roomEnough, value: .bytes(free))
    }

    private static func updates(_ facts: Facts) -> Row {
        switch facts.hasAsked ? facts.update : .checking {
        case .checking:
            return Row(link: .updates, state: .checking, reason: .updatesChecking)
        case .upToDate:
            return Row(link: .updates, state: .good, reason: .upToDate)
        case .available(let version):
            return Row(link: .updates, state: .warning, reason: .updateAvailable, fix: facts.canUpdate ? .update : nil,
                       value: .version(version))
        case .unread:
            return Row(link: .updates, state: .warning, reason: .sourceUnread, fix: .checkAgain)
        }
    }

    private static func nightly(_ facts: Facts) -> Row? {
        switch facts.nightly {
        case nil: return nil
        case "waiting"?, "running"?, "renewed"?: return Row(link: .nightly, state: .good, reason: .nightlyWorks)
        case "toMake"?: return Row(link: .nightly, state: .info, reason: .nightlyToMake, fix: .nightly)
        default: return Row(link: .nightly, state: .warning, reason: .nightlyTrouble, fix: .nightly)
        }
    }

    // MARK: What the page, the report and the measurements say of it

    /// ROWS as the page shows them: first what is wrong, to set right from
    /// the top, what breaks the chain before what may, then the others, each
    /// in the chain's order. The app group comes before the certificate all
    /// the same: the sign-in that gives the certificate needs it.
    static func sections(_ rows: [Row]) -> (wrong: [Row], others: [Row]) {
        let problems = rows.filter { $0.state == .problem }
        return (problems.filter { $0.link == .appGroup } + problems.filter { $0.link != .appGroup }
                    + rows.filter { $0.state == .warning },
                rows.filter { $0.state != .problem && $0.state != .warning })
    }

    /// How many links break the chain, and how many may.
    static func count(_ rows: [Row]) -> (problems: Int, warnings: Int) {
        (rows.filter { $0.state == .problem }.count, rows.filter { $0.state == .warning }.count)
    }

    /// Whether a link is still being read.
    static func isChecking(_ rows: [Row]) -> Bool {
        rows.contains { $0.state == .checking }
    }

    /// The report's facts, one for each link, in English, as in a log:
    /// where it stands, why, and what its words took. Never a name, an
    /// address nor an account: the games folders as numbers, the room in
    /// bytes, the version of Cartouche. All Cartouche's own words, which a
    /// name of the player's that is one of them leaves there.
    static func facts(_ rows: [Row]) -> [CartoucheReport.Fact] {
        rows.map { row in
            var value = row.state.rawValue + ", " + row.reason.rawValue
            if let shown = row.value { value += " (" + Self.text(shown) + ")" }
            if let fix = row.fix { value += ", fix: " + fix.rawValue }
            return CartoucheReport.Fact(row.link.rawValue, value, own: true)
        }
    }

    private static func text(_ value: Value) -> String {
        switch value {
        case .days(let days): return "\(days) days"
        case .bytes(let bytes): return CartoucheReport.bytes(bytes)
        case .version(let version): return version
        case .folders(let offline, let count): return "\(offline) of \(count) offline"
        case .foldersUnread(let unread, let count): return "\(unread) of \(count) not read"
        case .app(let app): return app.name
        }
    }

    /// The fields of check.done, once every link is read: for each link,
    /// why it stands where it does; and how many break the chain or may.
    static func fields(_ rows: [Row]) -> [String: CartoucheTelemetryValue] {
        var fields: [String: CartoucheTelemetryValue] = [:]
        for row in rows {
            fields[row.link.rawValue] = .text(row.reason.rawValue)
        }
        let (problems, warnings) = count(rows)
        fields["problems"] = .number(Double(problems))
        fields["warnings"] = .number(Double(warnings))
        return fields
    }

    /// The fields of check.fix: a button the player tapped under LINK.
    static func fields(fix: Fix, under link: Link) -> [String: CartoucheTelemetryValue] {
        ["link": .text(link.rawValue), "fix": .text(fix.rawValue)]
    }

    static let doneEvent = "check.done"
    static let fixEvent = "check.fix"
}
