//
//  CartoucheInstallCheckView.swift
//  Cartouche
//
//  Check my installation, from the System page (decision 243): each link of
//  the chain this copy of Cartouche needs, where it stands, what is wrong
//  first, with the button that sets it right; at the top, whether all is in
//  place; at the bottom, Copy the report, for whoever helps the player.
//  The links and their rules are CartoucheInstallCheck.swift; here, where
//  Cartouche keeps each fact, read again as the page opens and as it is
//  pulled down: the tunnel, the automation of every night, the games
//  folders, which Cartouche tries, with those it could not read the last
//  time, and the source of updates, which it reads. Once nothing is left
//  to read, the game measurements hear where each link stood (check.done),
//  and each button tapped (check.fix).
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheInstallCheckView: View {
    @ObservedObject private var setup = CartoucheSetup.shared
    @ObservedObject private var renewals = CartoucheRenewals.shared
    @ObservedObject private var updates = CartoucheUpdates.shared
    @ObservedObject private var guide = CartoucheGuide.shared
    @ObservedObject private var nightly = CartoucheNightly.shared
    @ObservedObject private var settings = CartoucheStorageSettings.shared
    @ObservedObject private var reach = CartoucheStorageReach.shared
    @ObservedObject private var games = CartoucheStoredGames.shared
    /// Whether the page has asked for what it reads again; until then,
    /// neither the page nor the measurements take what Cartouche last found.
    @State private var hasAsked = false
    /// Whether Cartouche is trying the games folders.
    @State private var tryingFolders = false
    @State private var tunnelShown = false
    @State private var route: Route?
    /// Whether the measurements heard this opening of the page.
    @State private var told = false
    @State private var copied = false

    /// The pages a button opens.
    enum Route: Hashable {
        case setup, storage, nightly
    }

    var body: some View {
        let rows = CartoucheInstallCheck.rows(facts)
        let (wrong, others) = CartoucheInstallCheck.sections(rows)
        List {
            Section {
                verdict(rows)
            }
            if !wrong.isEmpty {
                Section {
                    ForEach(wrong, id: \.link) { row in
                        rowView(row)
                    }
                }
            }
            if !others.isEmpty {
                Section {
                    ForEach(others, id: \.link) { row in
                        rowView(row)
                    }
                }
            }
            Section {
                Button {
                    CartoucheReports.copy(report(rows))
                    copied = true
                } label: {
                    Label(copied ? CartoucheText.reportCopied : CartoucheText.reportCopy,
                          systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityHint(CartoucheText.reportHint)
                .accessibilityIdentifier("check.copy")
                // As under an error (CartoucheReportButton), but Report
                // copied stays until the page closes.
                .sensoryFeedback(.success, trigger: copied) { _, now in now }
            } footer: {
                Text(CartoucheText.checkFooter)
            }
        }
        .navigationTitle(CartoucheText.checkTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await read() }
        .refreshable { await read() }
        .onChange(of: CartoucheInstallCheck.isChecking(rows), initial: true) { _, checking in
            guard !checking, !told else { return }
            told = true
            CartoucheReports.note("Installation checked: " + CartoucheInstallCheck.facts(rows)
                .map { $0.name + " " + $0.value }.joined(separator: "; "), own: true)
            CartoucheTelemetry.shared.event(CartoucheInstallCheck.doneEvent, fields: CartoucheInstallCheck.fields(rows))
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .setup: CartoucheSetupView()
            case .storage: CartoucheStorageView()
            case .nightly: CartoucheNightlyRenewalView()
            }
        }
        .sheet(isPresented: $tunnelShown) {
            NavigationStack {
                CartoucheTunnelView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(CartoucheText.done) { tunnelShown = false }
                        }
                    }
            }
        }
    }

    // MARK: What the page reads

    /// Reads again what Cartouche asks of others: the tunnel, the
    /// automation, the games folders and the source of updates.
    private func read() async {
        guide.refreshVPN()
        nightly.read()
        if updates.canCheck { updates.checkNow() }
        #if CARTOUCHE_GALLERY
        hasAsked = true
        #else
        guard !tryingFolders else { return }
        tryingFolders = true
        hasAsked = true
        // In a task of its own: given up as the page closes, a try would
        // have the folder offline for all of Cartouche
        // (CartoucheStorageReach.knock).
        await Task { await reach.tryInUse() }.value
        tryingFolders = false
        #endif
    }

    /// This copy, as the check reads it.
    private var facts: CartoucheInstallCheck.Facts {
        let mode = CartoucheImportedSigning.mode
        var facts = CartoucheInstallCheck.Facts(mode: mode, certificate: setup.facts.certificate)
        facts.daysLeft = CartoucheSignature.current().daysLeft
        facts.revoked = renewals.certificateRevoked
        if mode.needsAppGroup {
            facts.appGroup = CartoucheTelemetry.appGroupFacts().state
            facts.installer = CartoucheSideStoreInstall.installer
        }
        facts.liveProcessMissing = renewals.liveProcessMissing
        facts.hasPairingFile = setup.hasPairingFile
        facts.signIn = setup.signInStep
        facts.deviceLeft = setup.needsDevice
        facts.sessionExpired = renewals.sessionExpired
        facts.renewedByMac = setup.renewedByMac
        facts.tunnelApp = guide.tunnelApp
        facts.vpnConnected = guide.vpnConnected
        facts.tunnelWorked = guide.tunnelWorked
        facts.setupComplete = setup.isComplete
        if mode.needsAppGroup {
            facts.memory = memoryGranted ? .granted : .leftOut
            facts.canReinstallForMemory = updates.canReinstallForMemory
        } else {
            facts.memory = CartoucheOwnSignature.current?.increasedMemoryLimit
        }
        facts.hasAsked = hasAsked
        let folders = settings.gamesFolders.all
        facts.folders = folders.count
        facts.foldersOffline = tryingFolders ? nil : folders.filter { reach.isOffline($0.server) }.count
        facts.foldersUnread = folders.filter { games.problems[$0] != nil && !reach.isOffline($0.server) }.count
        #if CARTOUCHE_GALLERY
        // The same on every run of the gallery, whatever the Mac's disk has.
        facts.freeBytes = 58_000_000_000
        #else
        facts.freeBytes = CartoucheFreeSpace.available(at: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true))
        #endif
        facts.update = update
        facts.canUpdate = updates.canStart || (updates.available != nil && updates.download != nil)
        facts.nightly = CartoucheImportedSigning.accountSigningDisabled ? nil : nightly.state.name
        return facts
    }

    /// Whether iOS gives Cartouche Increased Memory Limit. The gallery's
    /// app carries no entitlement: there, as the scenario's SideStore says,
    /// and given otherwise, as the Cartouche Installer signs it.
    private var memoryGranted: Bool {
        #if CARTOUCHE_GALLERY
        return GalleryState.sideStoreMemory.map { $0 == .granted } ?? true
        #else
        return CartoucheDevice.hasIncreasedMemoryLimit
        #endif
    }

    private var update: CartoucheInstallCheck.Update {
        if updates.isChecking { return .checking }
        if let available = updates.available { return .available(available.version) }
        if updates.checkReport != nil { return .unread }
        // Read once since Cartouche started, or a source the gallery
        // does not read.
        return updates.checked != nil || !updates.canCheck ? .upToDate : .checking
    }

    // MARK: The page

    /// The verdict's words, symbol and colour: what breaks the chain
    /// first, then what may, then what is still read.
    private func verdictLook(_ rows: [CartoucheInstallCheck.Row]) -> (title: String, detail: String?, symbol: String, color: Color) {
        let (problems, warnings) = CartoucheInstallCheck.count(rows)
        if problems > 0 {
            return (CartoucheText.checkProblems, CartoucheText.checkProblemsDetail, "xmark.octagon.fill", Color.red)
        }
        if warnings > 0 {
            return (CartoucheText.checkWarnings, CartoucheText.checkWarningsDetail, "exclamationmark.triangle.fill", Color.orange)
        }
        if CartoucheInstallCheck.isChecking(rows) {
            return (CartoucheText.checkChecking, nil, "clock.fill", Color.secondary)
        }
        return (CartoucheText.checkAllGood, CartoucheText.checkAllGoodDetail, "checkmark.seal.fill", Color.green)
    }

    @ViewBuilder
    private func verdict(_ rows: [CartoucheInstallCheck.Row]) -> some View {
        let (title, detail, symbol, color) = verdictLook(rows)
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("check.verdict")
    }

    private func rowView(_ row: CartoucheInstallCheck.Row) -> some View {
        HStack(alignment: .top, spacing: 12) {
            stateSymbol(row.state)
                .frame(width: 24)
                // The words say it.
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title(row))
                    .font(.body.weight(.semibold))
                Text(detail(row))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let fix = row.fix {
                    fixButton(fix, under: row.link)
                        .padding(.top, 2)
                }
            }
            // Under the words, with a button as without: a button's Label
            // would move the line to its own.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("check." + row.link.rawValue)
    }

    @ViewBuilder
    private func stateSymbol(_ state: CartoucheInstallCheck.State) -> some View {
        switch state {
        case .checking:
            ProgressView()
        case .good:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .info:
            Image(systemName: "circle.dashed").foregroundStyle(.secondary)
        case .warning:
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case .problem:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        }
    }

    // MARK: The buttons

    @ViewBuilder
    private func fixButton(_ fix: CartoucheInstallCheck.Fix, under link: CartoucheInstallCheck.Link) -> some View {
        switch fix {
        case .sideStoreReinstall:
            // Its own button, which says what the player's SideStore asks.
            CartoucheSideStoreReinstallButton(look: .row, place: .system)
        default:
            Button {
                CartoucheTelemetry.shared.event(CartoucheInstallCheck.fixEvent,
                                                fields: CartoucheInstallCheck.fields(fix: fix, under: link))
                CartoucheReports.note("Check my installation: " + fix.rawValue + ", under " + link.rawValue, own: true)
                take(fix)
            } label: {
                Label(label(of: fix), systemImage: symbol(of: fix))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!canTake(fix))
            .accessibilityIdentifier("check.fix." + link.rawValue)
        }
    }

    private func take(_ fix: CartoucheInstallCheck.Fix) {
        switch fix {
        case .setup: route = .setup
        case .storage: route = .storage
        case .nightly: route = .nightly
        case .renew: renewals.renewNow()
        // By UIKit, as the setup opens WireGuard's page: the views that read
        // the environment's openURL and declare the pages they open, the
        // guide and the setup, at times hold the main thread as one opens.
        case .getInstaller: UIApplication.shared.open(CartoucheWithoutInstaller.installerPage)
        case .tunnel: tunnelShown = true
        case .memoryReinstall: updates.reinstallForMemory()
        case .update:
            if updates.download != nil { updates.openDownload() } else { updates.start() }
        case .checkAgain: updates.checkNow()
        case .sideStoreReinstall: break
        }
    }

    private func canTake(_ fix: CartoucheInstallCheck.Fix) -> Bool {
        switch fix {
        case .renew: return renewals.canRenewNow
        case .memoryReinstall: return updates.canReinstallForMemory
        case .update: return updates.canStart || updates.download != nil
        case .checkAgain: return !updates.isChecking
        default: return true
        }
    }

    private func label(of fix: CartoucheInstallCheck.Fix) -> String {
        switch fix {
        case .setup: return CartoucheText.checkOpenSetup
        case .renew: return CartoucheText.renewNow
        case .getInstaller: return CartoucheText.withoutInstallerGetInstaller
        case .sideStoreReinstall: return ""
        case .tunnel: return CartoucheText.guideWireGuardTitle
        case .memoryReinstall: return CartoucheText.sideStoreMemoryButton
        case .storage: return CartoucheText.checkOpenStorage
        case .update:
            guard let version = updates.available?.version else { return CartoucheText.updateNow }
            return updates.download != nil ? CartoucheText.updateDownloadVersion(version) : CartoucheText.updateTo(version)
        case .checkAgain: return CartoucheText.checkAgain
        case .nightly: return CartoucheText.checkOpenNightly
        }
    }

    private func symbol(of fix: CartoucheInstallCheck.Fix) -> String {
        switch fix {
        case .setup: return "checklist"
        case .renew: return "arrow.triangle.2.circlepath"
        case .getInstaller: return "laptopcomputer.and.arrow.down"
        case .sideStoreReinstall: return "arrow.up.forward.app"
        case .tunnel: return "network.badge.shield.half.filled"
        case .memoryReinstall: return "memorychip"
        case .storage: return "externaldrive"
        case .update: return "arrow.down.circle"
        case .checkAgain: return "arrow.clockwise"
        case .nightly: return "moon.stars"
        }
    }

    // MARK: The words

    private func title(_ row: CartoucheInstallCheck.Row) -> String {
        switch row.link {
        case .signature: return CartoucheText.checkSignature
        case .appGroup: return CartoucheText.checkAppGroup
        case .liveProcess: return CartoucheText.checkLiveProcess
        case .pairing: return CartoucheText.setupPairingTitle
        case .appleID: return CartoucheText.checkAppleID
        case .tunnel:
            if case .app(let app)? = row.value { return app.name }
            return guide.tunnelApp.name
        case .memory: return CartoucheText.sideStoreMemoryTitle
        case .gamesFolders: return CartoucheText.checkGamesFolders
        case .freeSpace: return CartoucheText.checkFreeSpace
        case .updates: return CartoucheText.checkUpdates
        case .nightly: return CartoucheText.checkNightly
        }
    }

    private func detail(_ row: CartoucheInstallCheck.Row) -> String {
        switch row.reason {
        case .certificateWorks:
            if case .days(let days)? = row.value { return CartoucheText.checkCertificateDays(days) }
            return CartoucheText.checkCertificateWorks
        case .certificateChecking: return CartoucheText.checkCertificateChecking
        case .noCertificate: return CartoucheText.checkNoCertificate
        case .certificateRefused: return CartoucheText.checkCertificateRefused
        case .revoked: return CartoucheText.renewRevoked
        case .expired: return CartoucheText.checkExpired
        case .expiresSoon:
            if case .days(let days)? = row.value { return CartoucheText.checkExpiresSoon(days) }
            return CartoucheText.checkExpired
        case .appGroupWorks: return CartoucheText.checkAppGroupWorks
        case .appGroupLeftOut, .appGroupAnother, .appGroupMissing: return CartoucheText.checkAppGroupMissing
        case .liveProcessThere: return CartoucheText.checkLiveProcessThere
        case .liveProcessMissing: return CartoucheText.noLiveProcess
        case .pairingThere: return CartoucheText.checkPairingThere
        case .pairingMissing: return CartoucheText.checkPairingMissing
        case .signedIn: return CartoucheText.checkSignedIn
        case .notSignedIn: return CartoucheText.checkNotSignedIn
        case .signInUnfinished: return CartoucheText.checkSignInUnfinished
        case .deviceLeft: return CartoucheText.checkDeviceLeft
        case .sessionExpired: return CartoucheText.checkSessionExpired
        case .tunnelUp:
            if case .app(let app)? = row.value { return CartoucheText.checkTunnelUp(app.name) }
            return CartoucheText.checkTunnelUp(guide.tunnelApp.name)
        case .tunnelWorked: return CartoucheText.checkTunnelWorked
        case .tunnelNeverWorked: return CartoucheText.tunnelNeverWorked
        case .localDevVPN: return CartoucheText.checkLocalDevVPN
        case .memoryGranted: return CartoucheText.checkMemoryGranted
        case .memoryReinstall: return CartoucheText.sideStoreMemoryLeft
        case .memoryAfterSetup: return CartoucheText.checkMemoryAfterSetup
        case .memoryMissing: return CartoucheText.checkMemoryMissing
        case .memoryLeftOut: return CartoucheText.signatureMemoryLeftOut
        case .memoryNotInProfile: return CartoucheText.signatureMemoryNotInProfile
        case .foldersReached: return CartoucheText.checkFoldersReached
        case .foldersChecking: return CartoucheText.checkFoldersChecking
        case .foldersOffline:
            if case .folders(let offline, let count)? = row.value { return CartoucheText.checkFoldersOffline(offline, of: count) }
            return CartoucheText.checkFoldersChecking
        case .foldersUnread:
            if case .foldersUnread(let unread, let count)? = row.value { return CartoucheText.checkFoldersUnread(unread, of: count) }
            return CartoucheText.checkFoldersChecking
        case .noFolder: return CartoucheText.checkNoFolder
        case .roomEnough, .roomShort:
            let free: String
            if case .bytes(let bytes)? = row.value {
                free = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
            } else {
                free = "?"
            }
            return row.reason == .roomShort ? CartoucheText.checkRoomShort(free) : CartoucheText.checkRoomEnough(free)
        case .roomUnknown: return CartoucheText.checkRoomUnknown
        case .upToDate: return CartoucheText.checkUpToDate(CartoucheUpdates.runningVersion)
        case .updatesChecking: return CartoucheText.checkUpdatesChecking
        case .updateAvailable:
            if case .version(let version)? = row.value { return CartoucheText.checkUpdateAvailable(version) }
            return CartoucheText.checkUpdatesChecking
        case .sourceUnread: return CartoucheText.checkSourceUnread
        case .nightlyWorks: return CartoucheText.checkNightlyWorks
        case .nightlyToMake: return CartoucheText.checkNightlyToMake
        case .nightlyTrouble: return CartoucheText.checkNightlyTrouble
        }
    }

    // MARK: Copy the report

    /// The report the player copies: the verdict in their language, each
    /// link in English, with Cartouche's last steps.
    private func report(_ rows: [CartoucheInstallCheck.Row]) -> CartoucheReport {
        let (problems, warnings) = CartoucheInstallCheck.count(rows)
        let message = problems > 0 ? CartoucheText.checkProblems
            : warnings > 0 ? CartoucheText.checkWarnings : CartoucheText.checkAllGood
        return CartoucheReport(title: CartoucheText.checkTitle, message: message,
                               facts: CartoucheInstallCheck.facts(rows)
                                   + [CartoucheReport.Fact("signing", CartoucheImportedSigning.mode.rawValue, own: true)],
                               environment: CartoucheReports.environment(),
                               journal: CartoucheReports.journal(last: CartoucheReports.journalShown))
    }
}
