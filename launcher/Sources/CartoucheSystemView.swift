//
//  CartoucheSystemView.swift
//  Cartouche
//
//  What Cartouche has on this iPhone: its setup, and the guide to the
//  player's first game (CartoucheGuideView), which opens over the console;
//  the player's storage, where their games and saves are kept; the builds
//  of the player's Mac paired there (CartoucheMacBuildsPage); Cartouche
//  Cloud, which builds the player's game without a Mac, and the link of
//  this iPhone to their account there (CartoucheCloudPage), which a link
//  of the account's page opens too; the memory
//  limit iOS sets for it, which the games that start in its place share;
//  whether games run behind the console, and the memory they have there,
//  and whether they let the player's music or podcast play on
//  (CartoucheOtherAudio.swift); the files of the player's console that
//  every game reads, the Miis' heads and the player's Miis
//  (CartoucheConsoleFilesView);
//  when its signature expires, and how it is renewed; the device that the
//  game sheets are compared with; Cartouche's updates; the game
//  measurements it sends (CartoucheTelemetryView); the other apps installed
//  in Cartouche, which are not nxnative games, to open or uninstall;
//  Cartouche's version and what the last versions brought
//  (CartoucheReleaseNotesView); Report a problem (CartoucheReportView); and
//  Reset Cartouche (CartoucheResetView), last.
//  It opens over the console (CartoucheRootView), and OK or the
//  controller's Menu button closes it.
//
//  Cartouche's console on the Mac shows the same page, a page of the
//  console's own stack there (builder/mac, ConsoleView.swift): the guide
//  to a first game on that Mac in place of the setup (ConsoleGuide.swift),
//  the storage, Cartouche Builder where the iPhone has its Mac's builds,
//  the pause of a game that loses its controller, the console's files,
//  This Mac, the Builder's updates (ConsoleSystem.swift), the game
//  measurements, the version and Report a problem; a Mac has no memory
//  limit, no game behind the console, no signature to renew, nothing to
//  reset, and no other app: its console lists the games the Builder made
//  for it, and installs no IPA.
//

import SwiftUI
#if os(iOS)
import UserNotifications
#endif

@available(iOS 17.0, *)
struct CartoucheSystemView: View {
    #if os(iOS)
    @State private var memory = CartoucheMemoryReading.now()
    @State private var signature = CartoucheSignature.current()
    @State private var alertStatus: UNAuthorizationStatus?
    @ObservedObject private var setup = CartoucheSetup.shared
    /// The renewal under way, from this page or by Cartouche itself, and
    /// why the last one failed.
    @ObservedObject private var renewals = CartoucheRenewals.shared
    /// The sign-in, during which SideStore renews nothing: Renew now waits.
    @ObservedObject private var account = CartoucheAccount.shared
    @ObservedObject private var updates = CartoucheUpdates.shared
    @ObservedObject private var keeping = CartoucheGameKeeping.shared
    /// Whether games let other apps' sound play on.
    @ObservedObject private var otherAudio = CartoucheOtherAudioSetting.shared
    @ObservedObject private var actions = CartoucheGameActions.shared
    @ObservedObject private var storedGames = CartoucheStoredGames.shared
    @EnvironmentObject private var sharedModel: SharedModel
    /// The player's Mac, asked its builds while their page shows.
    @StateObject private var macBuilds = CartoucheMacBuildsWatch()
    /// This iPhone's link to a Cartouche Cloud account.
    @ObservedObject private var cloud = CartoucheCloudLink.shared
    /// The sign-in, over this page, once Apple has said that the session
    /// SideStore renews with has expired.
    @State private var signingIn = false
    /// The automation of Shortcuts that renews Cartouche every night, as
    /// its last run says.
    @ObservedObject private var nightly = CartoucheNightly.shared
    #else
    /// The games built for this Mac and the Builder's setup, which the
    /// guide's steps read.
    @ObservedObject private var console = CartoucheMacConsole.shared
    @ObservedObject private var stats = CartoucheGameStats.shared
    #endif
    @ObservedObject private var storage = CartoucheStorageSettings.shared
    @ObservedObject private var reach = CartoucheStorageReach.shared
    @ObservedObject private var telemetry = CartoucheTelemetry.shared
    @ObservedObject private var guide = CartoucheGuide.shared
    /// The player's switch: a game that loses its last controller pauses
    /// (CartoucheControllerLoss).
    @AppStorage(CartoucheControllerLoss.settingKey) private var pausesForController = true

    private let catalog = CartoucheCatalog.shared

    /// The section the page opens on, by the first row's id, when not the
    /// first: in the gallery's screenshots of a section further down
    /// (launcher/Gallery, the scenario's category). Cartouche opens the page
    /// at the top.
    #if CARTOUCHE_GALLERY
    static var openingSection: String?
    #else
    static let openingSection: String? = nil
    #endif

    /// The first row of the signature's section.
    static let signatureRow = "signature"

    /// The row of a version on offer, in the updates' section.
    static let updateRow = "update"

    /// The first row of this iPhone's section.
    static let deviceRow = "device"

    /// The first row of the section of a game that runs.
    static let playingRow = "playing"
    /// The switch of the pause for a lost controller, in the section of
    /// a game that runs.
    static let controllerRow = "controller"

    #if CARTOUCHE_GALLERY
    /// Whether the gallery's page opens on the Mac's builds, as the row
    /// under Storage opens them (screen: mac-builds).
    static var opensMacBuilds = false
    @State private var galleryPage: GalleryPage? = CartoucheSystemView.opensMacBuilds ? .macBuilds : nil

    private enum GalleryPage {
        case macBuilds
    }
    #endif

    var body: some View {
        #if os(iOS)
        NavigationStack {
            ScrollViewReader { reader in
                List {
                    setupSection
                    storageSection
                    macBuildsSection
                    cloudSection
                    memorySection
                    playingSection
                    CartoucheConsoleFilesSection()
                    signatureSection
                    if !CartoucheImportedSigning.accountSigningDisabled { automaticRenewalSection }
                    deviceSection
                    updateSection
                    telemetrySection
                    otherAppsSection
                    cartoucheSection
                    reportSection
                    resetSection
                }
                .cartoucheStageBackground()
                .navigationTitle(CartoucheText.systemTab)
                .refreshable { measure() }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(CartoucheText.done, action: close)
                    }
                }
                .task {
                    guard let section = Self.openingSection else { return }
                    // Once the list has laid out its rows; the section's
                    // header shows above its first row.
                    try? await Task.sleep(for: .milliseconds(500))
                    reader.scrollTo(section, anchor: UnitPoint(x: 0.5, y: 0.15))
                }
                #if CARTOUCHE_GALLERY
                .navigationDestination(item: $galleryPage) { page in
                    switch page {
                    case .macBuilds: CartoucheMacBuildsPage(watch: macBuilds)
                    }
                }
                #endif
                // The link of the account's page: the page of Cartouche
                // Cloud, linking this iPhone, or asking first while it is
                // linked (decision 237).
                .navigationDestination(item: $cloud.opensPage) { page in
                    switch page {
                    case .cloud: CartoucheCloudPage()
                    }
                }
            }
        }
        // Dark like the console under it, whatever the iPhone's appearance.
        .preferredColorScheme(.dark)
        .sheet(isPresented: $signingIn) {
            CartoucheSignInView()
        }
        .onAppear(perform: measure)
        // A renewal ended, from this page or by Cartouche itself.
        .onChange(of: renewals.isRenewing) { _, renewing in
            if !renewing { measure() }
        }
        .onReceive(CartoucheGamepad.shared.inputs) { input in
            if input == .menu { close() }
        }
        #else
        // A page of the console's stack, which gives it its bar and its way
        // back (ConsoleView.swift); the Builder's own sections are in
        // ConsoleSystem.swift.
        List {
            setupSection
            storageSection
            CartoucheMacBuilderSection()
            macPlayingSection
            CartoucheConsoleFilesSection()
            deviceSection
            CartoucheMacUpdatesSection()
            telemetrySection
            cartoucheSection
            reportSection
        }
        .tint(.primary)
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.systemTab)
        #endif
    }

    #if os(iOS)
    /// Back to the console.
    private func close() {
        sharedModel.selectedTab = .games
    }

    private func measure() {
        setup.refresh()
        memory = CartoucheMemoryReading.now()
        keeping.measuredOwn(memory)
        signature = CartoucheSignature.current()
        nightly.read()
        CartoucheRenewal.scheduleWarnings()
        Task { alertStatus = await CartoucheRenewal.alertStatus() }
    }
    #endif

    // MARK: Setup

    #if os(iOS)
    private var setupSection: some View {
        // Apple said that the session SideStore renews with has expired: the
        // setup's sign-in is to do again.
        let complete = setup.isComplete && !renewals.sessionExpired
        return Section {
            NavigationLink {
                CartoucheSetupView()
            } label: {
                LabeledContent {
                    // In a list, a Label beside the row's own made the row
                    // several lines tall: the tight style keeps it one line.
                    Label(complete ? CartoucheText.setupStatusDone : CartoucheText.setupStatusToDo,
                          systemImage: complete ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .labelStyle(CartoucheTightLabelStyle())
                        .foregroundStyle(complete ? Color.green : Color.orange)
                } label: {
                    Label(CartoucheText.setupTitle, systemImage: "checklist")
                }
            }
            // The whole chain, each link with what sets it right, and its
            // report (decision 243).
            NavigationLink {
                CartoucheInstallCheckView()
            } label: {
                Label(CartoucheText.checkTitle, systemImage: "stethoscope")
            }
            guideRow
        }
    }

    /// The first game's guide, whose card may have left the home: it opens
    /// over the console, where its steps install and start the games, once
    /// this page has gone.
    private var guideRow: some View {
        let progress = guide.progress(catalog.entries(for: sharedModel.apps, stored: storedGames.games))
        return Button {
            guide.requestOpen()
            close()
        } label: {
            LabeledContent {
                HStack(spacing: 8) {
                    guideStatus(progress)
                    // As the rows that open a page have it: a row with a
                    // status alone reads as a fact, not as a button.
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            } label: {
                Label(CartoucheText.guideTitle, systemImage: "flag.checkered")
            }
        }
        .tint(.primary)
    }
    #else
    /// The guide to a first game on this Mac (ConsoleGuide.swift), where the
    /// iPhone has its setup: the Builder's assistant is its first step.
    private var setupSection: some View {
        Section {
            NavigationLink(value: CartoucheMacConsoleView.Route.guide) {
                LabeledContent {
                    guideStatus(guide.progress())
                } label: {
                    Label(CartoucheText.guideTitle, systemImage: "flag.checkered")
                }
            }
        }
    }
    #endif

    /// Where the guide is: the step left, or done.
    @ViewBuilder
    private func guideStatus(_ progress: CartoucheGuide.Progress) -> some View {
        if let step = progress.current {
            Text(CartoucheText.guideStatusStep(progress.number(of: step), progress.steps.count))
        } else {
            Label(CartoucheText.guideStatusDone, systemImage: "checkmark.circle.fill")
                .labelStyle(CartoucheTightLabelStyle())
                .foregroundStyle(Color.green)
        }
    }

    // MARK: Storage

    private var storageSection: some View {
        Section {
            #if os(iOS)
            NavigationLink {
                CartoucheStorageView()
            } label: {
                storageRow
            }
            #else
            NavigationLink(value: CartoucheMacConsoleView.Route.storage) {
                storageRow
            }
            #endif
        }
    }

    private var storageRow: some View {
        LabeledContent {
            if let offline = reach.offlineInUse.first {
                let away = CartoucheStorageOffline(offline)
                Label(away.short, systemImage: away.symbol)
                    .lineLimit(1)
                    .foregroundStyle(Color.orange)
            } else {
                #if os(iOS)
                Text(storage.location(.games)?.server.name ?? CartoucheText.storageNotSet)
                    .lineLimit(1)
                #else
                // The player's connections, the same as the paired
                // iPhones': this Mac's folders are the Builder's.
                Text(CartoucheText.macStorageConnections(storage.servers.filter(\.travels).count))
                    .lineLimit(1)
                #endif
            }
        } label: {
            Label(CartoucheText.storageTitle, systemImage: "externaldrive.fill")
        }
    }

    #if os(iOS)
    // MARK: The Mac's builds

    /// The builds of the Mac paired in Storage, to follow and drive from
    /// here; nothing without a Mac.
    @ViewBuilder
    private var macBuildsSection: some View {
        if let mac = CartoucheMacBuildsWatch.mac(in: storage) {
            Section {
                NavigationLink {
                    CartoucheMacBuildsPage(watch: macBuilds)
                } label: {
                    Label(CartoucheText.macBuildsTitle(mac.name), systemImage: "hammer.fill")
                }
            }
        }
    }

    // MARK: Cartouche Cloud

    /// The first row of Cartouche Cloud's section.
    static let cloudRow = "cloud"

    /// Cartouche Cloud, for everyone: what it is and how to get an account,
    /// or the account this iPhone is linked to, and its games.
    private var cloudSection: some View {
        Section {
            NavigationLink {
                CartoucheCloudPage()
            } label: {
                LabeledContent {
                    Text(cloudState)
                        .lineLimit(1)
                } label: {
                    Label(CartoucheText.cloudName, systemImage: "cloud.fill")
                }
            }
            .id(Self.cloudRow)
        }
    }

    /// Where the account is, in a word or two.
    private var cloudState: String {
        guard cloud.isLinked else { return CartoucheText.cloudNotLinked }
        // Those on this iPhone already are installed.
        let built = cloud.toInstall(installed: catalog.installedTitles(among: sharedModel.apps)).count
        if built > 0 { return CartoucheText.cloudBuiltCount(built) }
        // In the queue while no Mac takes the games: none is being built.
        if cloud.account?.isWaiting == true { return CartoucheText.cloudGameState(.queued) }
        if cloud.account?.isBusy == true { return CartoucheText.cloudUnderWay }
        return CartoucheText.cloudLinked
    }

    // MARK: Memory

    private var memorySection: some View {
        Section {
            if let memory {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent(CartoucheText.memoryLimit, value: CartoucheText.memoryAmount(mebibytes: memory.limitMiB))
                        .font(.headline)
                    // No label in view: the gallery showed it over the bar
                    // despite labelsHidden(), and the Used row below says it.
                    Gauge(value: Double(memory.footprintBytes), in: 0...Double(max(memory.limitBytes, 1))) {
                        EmptyView()
                    }
                    .gaugeStyle(.linearCapacity)
                    .accessibilityLabel(Text(CartoucheText.memoryUsed))
                }
                .padding(.vertical, 4)
                LabeledContent(CartoucheText.memoryUsed, value: CartoucheText.memoryAmount(mebibytes: memory.footprintMiB))
                LabeledContent(CartoucheText.memoryAvailable, value: CartoucheText.memoryAmount(mebibytes: memory.availableMiB))
            } else {
                Text(CartoucheText.memoryUnavailable)
                    .foregroundStyle(.secondary)
            }
            LabeledContent(CartoucheText.imlRequirement) {
                let active = CartoucheDevice.hasIncreasedMemoryLimit
                Label(active ? CartoucheText.imlOn : CartoucheText.imlOff,
                      systemImage: active ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .labelStyle(CartoucheTightLabelStyle())
                    .foregroundStyle(active ? Color.green : Color.orange)
            }
            Button(CartoucheText.measureAgain, systemImage: "arrow.clockwise", action: measure)
        } header: {
            Text(CartoucheText.memory)
        } footer: {
            Text(memoryFooter)
        }
    }

    private var memoryFooter: String {
        var text = CartoucheGameKeeping.isAvailable && keeping.keepsConsoleOpen
            ? CartoucheText.memoryFooterBehind : CartoucheText.memoryFooter
        if let known = knownLimitMiB {
            text += " " + CartoucheText.memoryKnown(CartoucheText.memoryAmount(mebibytes: known))
        }
        return text
    }

    /// The latest limit testers measured on this model with the capability.
    private var knownLimitMiB: Int? {
        catalog.device(CartoucheDevice.modelIdentifier)?.measurements
            .filter(\.increasedMemoryLimit)
            .max { $0.date < $1.date }?
            .appMemoryLimitMiB
    }

    // MARK: While a game runs

    /// Whether games run behind the console, and the memory iOS gave the
    /// last one there; whether they let other apps' sound play on; whether
    /// a game pauses as its last controller disconnects.
    private var playingSection: some View {
        Section {
            if CartoucheGameKeeping.isAvailable {
                Toggle(CartoucheText.keepConsoleOpen, isOn: $keeping.keepsConsoleOpen)
                    .id(Self.playingRow)
                if keeping.keepsConsoleOpen {
                    LabeledContent(CartoucheText.behindLimit,
                                   value: keeping.limitMiB.map { CartoucheText.memoryAmount(mebibytes: $0) }
                                       ?? CartoucheText.behindLimitUnknown)
                    // The games' process there ran without Increased Memory
                    // Limit, while Cartouche has more: games start in its
                    // place, until the player tries again.
                    if keeping.sendsGamesInPlace(ownLimitMiB: memory?.limitMiB) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(CartoucheText.behindWithoutIML, systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline)
                                .foregroundStyle(Color.orange)
                            Button(CartoucheText.tryBehindAgain) { keeping.tryBehindAgain() }
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            Toggle(CartoucheText.keepOtherAudio, isOn: $otherAudio.keeps)
            // Behind the console and in Cartouche's place alike
            // (docs/decisions/207.md).
            controllerPauseToggle
        } header: {
            Text(CartoucheText.playingTitle)
        } footer: {
            Text(playingFooter)
        }
    }

    /// What the rows above say: the console behind the game, where games
    /// run there, then other apps' sound.
    private var playingFooter: String {
        guard CartoucheGameKeeping.isAvailable else { return CartoucheText.otherAudioFooter }
        return CartoucheText.playingFooter + "\n\n" + CartoucheText.otherAudioFooter
    }

    // MARK: Signature

    private var signatureSection: some View {
        Section {
            if let expirationDate = signature.expirationDate, let daysLeft = signature.daysLeft {
                LabeledContent(CartoucheText.expires, value: expirationDate.formatted(date: .abbreviated, time: .shortened))
                    .id(Self.signatureRow)
                LabeledContent(CartoucheText.daysLeft) {
                    Text(daysLeft < 0 ? CartoucheText.expired : String(daysLeft))
                        .foregroundStyle(daysLeft < 0 ? Color.red : daysLeft <= 2 ? Color.orange : Color.secondary)
                        .fontWeight(daysLeft <= 2 ? .semibold : .regular)
                }
            } else {
                Text(CartoucheText.profileUnknown)
                    .foregroundStyle(.secondary)
                    .id(Self.signatureRow)
            }
            if let renewalDate = signature.renewalDate {
                LabeledContent(CartoucheText.renewed, value: renewalDate.formatted(date: .abbreviated, time: .shortened))
            }
            if let teamName = signature.teamName {
                LabeledContent(CartoucheText.team, value: teamName)
            }
            if CartoucheRenewal.canRenew {
                renewRow
            }
        } header: {
            Text(CartoucheText.signature)
        } footer: {
            Text(CartoucheImportedSigning.isSignedOnIPhone ? CartoucheText.signingUpdateOnIPhone
                 : CartoucheImportedSigning.accountSigningDisabled ? CartoucheText.signingUpdateOnComputer : CartoucheText.signatureFooter)
        }
    }

    @ViewBuilder
    private var renewRow: some View {
        if let renewal = renewals.progress {
            VStack(alignment: .leading, spacing: 8) {
                Label(renewals.isAutomatic ? CartoucheText.renewingByItself : CartoucheText.renewing,
                      systemImage: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.secondary)
                // SideStore reports its progress from another thread: read it
                // twice a second instead of observing it.
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    ProgressView(value: renewal.fractionCompleted)
                }
            }
            .padding(.vertical, 4)
        } else {
            Button(CartoucheText.renewNow, systemImage: "arrow.triangle.2.circlepath") {
                renewals.renewNow()
            }
            // As for an update: SideStore needs the setup done, and takes
            // one action at a time. Up to 0.12.0, Renew now failed on
            // copies not signed in.
            .disabled(!renewals.canRenewNow)
            if !setup.isComplete {
                Text(CartoucheText.updateNeedsSetup)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        if let report = renewals.report {
            Label(report.message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
            signInAgainButton
            sideStoreReinstall
            CartoucheReportButton(report: report)
                .font(.footnote)
        } else if renewals.liveProcessMissing {
            // Until an install over Cartouche puts LiveProcess back: Cartouche
            // no longer renews itself meanwhile, and Renew now, an update or
            // a sign-in says the same.
            Label(CartoucheText.noLiveProcess, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
            sideStoreReinstall
        } else if renewals.certificateRevoked {
            // After the renewal or the update that found it, until an install
            // over Cartouche gives it another signature: Cartouche no longer
            // renews itself meanwhile.
            Label(CartoucheText.renewRevoked, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
        } else if renewals.sessionExpired {
            // After the renewal or the update that found it, in an earlier
            // launch, until a sign-in goes through.
            Label(CartoucheText.renewSessionExpired, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
            signInAgainButton
        }
    }

    /// Installed by the player's own SideStore without LiveProcess: that
    /// SideStore installs Cartouche again, with it.
    @ViewBuilder
    private var sideStoreReinstall: some View {
        if renewals.liveProcessMissing && CartoucheSideStoreInstall.takesFromInstaller {
            CartoucheSideStoreReinstallButton(look: .row, place: .system)
        }
    }

    /// Apple said that the session SideStore renews with has expired: a
    /// sign-in with the same Apple ID gives it a new one, and Cartouche
    /// renews itself as soon as it has gone through. Right under what the
    /// page says of it, above Copy the report: a row of the list, as Renew
    /// now is, not a filled button, which Ad found out of place there.
    @ViewBuilder
    private var signInAgainButton: some View {
        if renewals.sessionExpired && !renewals.isRenewing {
            Button(CartoucheText.signInAgain, systemImage: "person.crop.circle.badge.checkmark") {
                signingIn = true
            }
            .disabled(!setup.hasPairingFile || account.phase == .registeringDevice)
        }
    }

    // MARK: Automatic renewal

    /// Renew every night's row, which the gallery opens the page on.
    private static let nightlyRow = "nightly"

    private var automaticRenewalSection: some View {
        Section {
            NavigationLink {
                CartoucheNightlyRenewalView()
            } label: {
                // Whether the automation renewed Cartouche last night, as
                // the setup's row says whether the setup is done.
                LabeledContent {
                    Label(nightly.status, systemImage: CartoucheNightlyStateRow.symbol(of: nightly.state))
                        .labelStyle(CartoucheTightLabelStyle())
                        .foregroundStyle(CartoucheNightlyStateRow.color(of: nightly.state))
                } label: {
                    Label(CartoucheText.renewEveryNight, systemImage: "moon.zzz")
                }
            }
            .id(Self.nightlyRow)
            LabeledContent(CartoucheText.alerts) {
                alertControl
            }
        } header: {
            Text(CartoucheText.automaticRenewal)
        } footer: {
            Text(CartoucheText.automaticRenewalFooter)
        }
    }

    @ViewBuilder
    private var alertControl: some View {
        switch alertStatus {
        case .authorized?, .provisional?, .ephemeral?:
            Label(CartoucheText.alertsOn, systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.green)
        case .notDetermined?:
            Button(CartoucheText.alertsTurnOn) {
                Task {
                    await CartoucheRenewal.allowAlerts(from: .system)
                    alertStatus = await CartoucheRenewal.alertStatus()
                }
            }
        case .denied?:
            if let url = CartoucheRenewal.notificationSettingsURL {
                Link(CartoucheText.alertsInSettings, destination: url)
            }
        default:
            EmptyView()
        }
    }
    #endif

    // MARK: The controller, while a game runs

    /// On the Mac, a game's app pauses as it loses its last controller,
    /// and Cartouche's console comes in front of it (builder/mac).
    private var macPlayingSection: some View {
        CartoucheSection {
            controllerPauseToggle
        } header: {
            Text(CartoucheText.playingTitle)
        } footer: {
            Text(CartoucheText.pauseForControllerDetail)
        }
    }

    /// Whether a game that loses its last controller while the player
    /// plays pauses (CartoucheControllerPause, docs/decisions/166.md), on
    /// the iPhone behind the console and in Cartouche's place alike
    /// (CartoucheControllerPauseInPlace, docs/decisions/207.md). On the
    /// iPhone, what it does is said under it; on the Mac, in its section's
    /// footer.
    private var controllerPauseToggle: some View {
        Toggle(isOn: $pausesForController) {
            #if os(iOS)
            VStack(alignment: .leading, spacing: 3) {
                Text(CartoucheText.pauseForController)
                Text(CartoucheText.pauseForControllerDetail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            #else
            Text(CartoucheText.pauseForController)
            #endif
        }
        .id(Self.controllerRow)
    }

    // MARK: This iPhone

    private var deviceSection: some View {
        CartoucheSection {
            LabeledContent(CartoucheText.model, value: CartoucheDevice.modelIdentifier)
                .id(Self.deviceRow)
            #if os(iOS)
            if let device = catalog.device(CartoucheDevice.modelIdentifier) {
                LabeledContent(CartoucheText.chip, value: device.chip)
                LabeledContent(CartoucheText.ram, value: CartoucheText.gigabytes(device.memoryGB))
            } else {
                LabeledContent(CartoucheText.ram, value: CartoucheText.memoryAmount(
                    mebibytes: Int(ProcessInfo.processInfo.physicalMemory / 1_048_576)))
            }
            LabeledContent("iOS", value: CartoucheDevice.iOSVersion)
            #else
            // Read on this Mac: the testers' list is of iPhones.
            LabeledContent(CartoucheText.chip, value: CartoucheDevice.chip)
            LabeledContent(CartoucheText.ram, value: CartoucheText.gigabytes(
                Int((ProcessInfo.processInfo.physicalMemory + 536_870_912) / 1_073_741_824)))
            LabeledContent("macOS", value: CartoucheDevice.iOSVersion)
            #endif
            LabeledContent(CartoucheText.bcRequirement,
                           value: CartoucheDevice.supportsBCTextureCompression ? CartoucheText.gpuSupported : CartoucheText.gpuUnsupported)
        } header: {
            Text(CartoucheText.thisIPhone)
        } footer: {
            // nxnative refuses this GPU for every game.
            if !CartoucheDevice.supportsBCTextureCompression {
                Text(CartoucheText.installGPUAdvice)
            }
        }
    }

    // MARK: Updates

    #if os(iOS)
    /// Signed with the player's own certificate, the section says that a
    /// version is out, which Cartouche does not install by itself.
    @ViewBuilder
    private var updateSection: some View {
        if updates.canCheck {
            Section {
                updateRows
            } header: {
                Text(CartoucheText.updatesTitle)
            } footer: {
                Text(updatesFooter)
            }
        }
    }

    private var updatesFooter: String {
        if CartoucheImportedSigning.isSignedOnIPhone { return CartoucheText.signingUpdateOnIPhone }
        if CartoucheImportedSigning.isImportedInstall { return CartoucheText.signingUpdateOnComputer }
        return CartoucheText.updatesFooter
    }

    @ViewBuilder
    private var updateRows: some View {
        if let phase = updates.phase {
            let version = updates.target?.version ?? ""
            VStack(alignment: .leading, spacing: 8) {
                Label(updates.stepTitle(phase, version: version),
                      systemImage: "arrow.down.circle")
                    .foregroundStyle(.secondary)
                if phase == .preparing, let progress = updates.progress {
                    // SideStore reports its progress from another thread:
                    // read it twice a second instead of observing it.
                    TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                        ProgressView(value: progress.fractionCompleted)
                    }
                } else {
                    Text(updates.stepMessage(.installing))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        } else if let available = updates.available {
            LabeledContent(CartoucheText.updateAvailable, value: available.version)
                .id(Self.updateRow)
            if CartoucheImportedSigning.accountSigningDisabled {
                // Its IPA, signed on the iPhone; the footer says what then.
                if updates.download != nil {
                    Button(CartoucheText.updateDownloadVersion(available.version), systemImage: "arrow.down.circle") {
                        updates.openDownload()
                    }
                }
            } else {
                Button(CartoucheText.updateTo(available.version), systemImage: "arrow.down.circle") {
                    updates.start()
                }
                // The update closes Cartouche, and the game behind it with it.
                .disabled(!updates.canStart || actions.running != nil)
                if let running = actions.running {
                    Text(CartoucheText.updateWhilePlaying(running.name))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if !setup.isComplete {
                    Text(CartoucheText.updateNeedsSetup)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if !available.notes.isEmpty {
                DisclosureGroup(CartoucheText.updateNotes) {
                    Text(available.notes)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            if updates.isChecking {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(updates.checked == nil ? CartoucheText.updateNotChecked : CartoucheText.updateUpToDate(CartoucheUpdates.runningVersion))
                    .foregroundStyle(.secondary)
            }
            Button(CartoucheText.updateCheck, systemImage: "arrow.clockwise") {
                updates.checkNow()
            }
            .disabled(updates.isChecking)
        }
        if updates.phase == nil, let problem = updates.problemReport ?? updates.checkReport {
            Label(problem.message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
            CartoucheReportButton(report: problem)
                .font(.footnote)
        }
    }
    #endif

    // MARK: Game measurements

    private var telemetrySection: some View {
        Section {
            #if os(iOS)
            NavigationLink {
                CartoucheTelemetryView()
            } label: {
                telemetryRow
            }
            #else
            NavigationLink(value: CartoucheMacConsoleView.Route.telemetry) {
                telemetryRow
            }
            #endif
        }
    }

    private var telemetryRow: some View {
        LabeledContent {
            Text(telemetry.isOn ? CartoucheText.telemetryOn : CartoucheText.telemetryOff)
        } label: {
            Label(CartoucheText.telemetryTitle, systemImage: "chart.bar.xaxis")
        }
    }

    // MARK: Other installed apps

    #if os(iOS)
    /// The apps installed in Cartouche that are not nxnative games, an IPA
    /// the player installed to try it, near the page's end: the console
    /// shows games only, and LiveContainer's Apps tab, where they were,
    /// never shows (docs/decisions/154.md). Each opens, in Cartouche's
    /// place, or goes with its data. Both close the page first, so that the
    /// console shows the step and what went wrong, as for a game. Shown
    /// only when there is one.
    @ViewBuilder
    private var otherAppsSection: some View {
        let apps = catalog.otherApps(among: sharedModel.apps)
        if !apps.isEmpty {
            CartoucheSection {
                ForEach(apps, id: \.appInfo.relativeBundlePath) { app in
                    CartoucheOtherAppRow(app: app, canOpen: setup.canPlay && actions.work == nil,
                                         onOpen: { openApp(app) }, onUninstall: { uninstallApp(app) })
                        .id(app === apps.first ? Self.otherAppsRow : app.appInfo.relativeBundlePath ?? app.displayName)
                }
            } header: {
                Text(CartoucheText.otherAppsTitle)
            } footer: {
                Text(CartoucheText.otherAppsFooter)
            }
        }
    }

    /// The section's first row: the gallery opens the page on it.
    static let otherAppsRow = "otherApps"

    /// Opens APP once the page has gone, as Play starts a game.
    private func openApp(_ app: LCAppModel) {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { actions.play(app) }
    }

    /// Uninstalls APP, with its data, once the page has gone.
    private func uninstallApp(_ app: LCAppModel) {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { actions.uninstall(app, erasingData: true) }
    }
    #endif

    // MARK: Cartouche

    private var cartoucheSection: some View {
        CartoucheSection {
            LabeledContent(CartoucheText.version, value: version)
            #if os(iOS)
            // What the last versions brought, which What's new showed after
            // their update (CartoucheWhatsNewView).
            if !CartoucheWhatsNew.carried.isEmpty {
                NavigationLink {
                    CartoucheReleaseNotesView(notes: Array(CartoucheWhatsNew.carried.prefix(CartoucheWhatsNew.listed)))
                } label: {
                    Text(CartoucheText.releaseNotesTitle)
                }
            }
            if let basedOn {
                LabeledContent(CartoucheText.basedOn, value: basedOn)
            }
            #endif
            licencesLink
            LabeledContent(CartoucheText.sheets, value: String(catalog.sheets.count))
        } header: {
            #if os(iOS)
            Text(verbatim: "Cartouche")
            #else
            // The app the console is in (ConsoleSystem.swift).
            Text(CartoucheText.macSystemApp)
            #endif
        } footer: {
            Text(CartoucheText.coversCredit)
        }
    }

    /// The licences of what this copy is built with, once its build has put
    /// them in it (CartoucheLicencesView).
    @ViewBuilder
    private var licencesLink: some View {
        if CartoucheLicences.file != nil {
            #if os(iOS)
            NavigationLink {
                CartoucheLicencesView()
            } label: {
                Text(CartoucheText.licencesTitle)
            }
            #else
            NavigationLink(value: CartoucheMacConsoleView.Route.licences) {
                Text(CartoucheText.licencesTitle)
            }
            #endif
        }
    }

    /// Cartouche's version and the commit it was built from (app/scripts/package.sh).
    private var version: String {
        let info = Bundle.main.infoDictionary
        var text = info?["CFBundleShortVersionString"] as? String ?? "?"
        if let build = info?["LCVersionInfo"] as? String, !build.isEmpty {
            text += " (" + build + ")"
        }
        return text
    }

    #if os(iOS)
    /// The versions of LiveContainer and SideStore that this build carries.
    private var basedOn: String? {
        let info = Bundle.main.infoDictionary ?? [:]
        let bases: [(name: String, key: String)] = [
            ("LiveContainer", "CartoucheLiveContainerVersion"),
            ("SideStore", "CartoucheSideStoreVersion"),
        ]
        let parts = bases.compactMap { base -> String? in
            guard let version = info[base.key] as? String else { return nil }
            return "\(base.name)\u{00A0}\(version)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
    #endif

    // MARK: Report a problem

    private var reportSection: some View {
        CartoucheSection {
            #if os(iOS)
            NavigationLink {
                CartoucheReportView()
            } label: {
                Label(CartoucheText.reportTitle, systemImage: "exclamationmark.bubble")
            }
            #else
            NavigationLink(value: CartoucheMacConsoleView.Route.report) {
                Label(CartoucheText.reportTitle, systemImage: "exclamationmark.bubble")
            }
            #endif
        } footer: {
            #if os(iOS)
            // The model's measurement goes with the report, for testers'
            // iPhones to join catalog/devices.json.
            Text(catalog.device(CartoucheDevice.modelIdentifier) == nil
                 ? CartoucheText.reportFooter + " " + CartoucheText.reportNewDevice
                 : CartoucheText.reportFooter)
            #else
            // A Mac's report adds no device to Cartouche's list.
            Text(CartoucheText.reportFooter)
            #endif
        }
    }

    // MARK: Reset Cartouche

    #if os(iOS)
    /// The reset's row: the gallery opens the page on it, at the page's
    /// end (openingSection).
    private static let resetRow = "reset"

    /// Last, apart: what it erases, and the button, are on its own page.
    private var resetSection: some View {
        Section {
            NavigationLink {
                CartoucheResetView()
            } label: {
                Label(CartoucheText.resetTitle, systemImage: "arrow.counterclockwise")
            }
            .id(Self.resetRow)
        } footer: {
            Text(CartoucheText.resetFooter)
        }
    }
    #endif
}

#if os(iOS)
/// An app installed in Cartouche that is not an nxnative game, on the
/// System page (docs/decisions/154.md): its icon and its name, Open, and
/// Uninstall, which asks first, as it takes the app's data with it.
@available(iOS 17.0, *)
struct CartoucheOtherAppRow: View {
    let app: LCAppModel
    /// Cartouche has its certificate, and installs or starts nothing.
    let canOpen: Bool
    let onOpen: () -> Void
    let onUninstall: () -> Void
    @State private var asksToUninstall = false

    var body: some View {
        HStack(spacing: 12) {
            CartoucheAppIcon(app: app, size: 40)
                .accessibilityHidden(true)
            Text(app.displayName)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(CartoucheText.openApp, action: onOpen)
                .buttonStyle(.borderedProminent)
                .disabled(!canOpen)
            Button(role: .destructive) {
                asksToUninstall = true
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(CartoucheText.uninstall)
            .confirmationDialog(CartoucheText.uninstallQuestion(app.displayName), isPresented: $asksToUninstall,
                                titleVisibility: .visible) {
                Button(CartoucheText.uninstall, role: .destructive, action: onUninstall)
                Button(CartoucheText.cancel, role: .cancel) {}
            } message: {
                Text(CartoucheText.otherAppUninstallMessage)
            }
        }
        .padding(.vertical, 2)
    }
}

/// How to have Shortcuts renew Cartouche every night, and whether it does:
/// iOS lets no app make an automation, nor see the player's, and Cartouche
/// tells from each run of its Refresh All Apps action, and from the
/// player's word once they made it (CartoucheNightly). The System page and
/// the setup's last step open it.
@available(iOS 17.0, *)
struct CartoucheNightlyRenewalView: View {
    @ObservedObject private var nightly = CartoucheNightly.shared

    /// LocalDevVPN's action connects it before Refresh All Apps, which
    /// waits for its tunnel (app/patches/livecontainer/0015): up to 0.12.1,
    /// the player had to leave LocalDevVPN connected all day. WireGuard's
    /// On-Demand Activation keeps its tunnel on, with no action
    /// (CartoucheText.dailyStepVPN says which).
    private var steps: [String] {
        [
            CartoucheText.dailyStepAutomation,
            CartoucheText.dailyStepTime,
            CartoucheText.dailyStepVPN,
            CartoucheText.dailyStepAction,
        ]
    }

    /// Whether the page opens scrolled down to Tailscale: the launcher's
    /// gallery (launcher/Gallery); never in Cartouche.
    #if CARTOUCHE_GALLERY
    static var opensOnTailscale = false
    #else
    static let opensOnTailscale = false
    #endif

    /// Tailscale's section, which the gallery opens the page on.
    private static let tailscaleRow = "tailscale"

    /// Where the automation stands, at the top of the page.
    private static let stateRow = "state"

    /// The time the steps suggest, in the reader's language: 4:00 AM, 04:00.
    private var fourInTheMorning: String {
        let four = Calendar.current.date(bySettingHour: 4, minute: 0, second: 0, of: Date()) ?? Date()
        return four.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(CartoucheText.locale))
    }

    /// Whether the player has something to make, or to make again.
    private var asksToMake: Bool {
        switch nightly.state {
        case .toMake, .notRunning, .failed, .stopped: return true
        case .waiting, .running, .renewed: return false
        }
    }

    var body: some View {
        ScrollViewReader { reader in
            List {
                Section {
                    CartoucheNightlyStateRow(state: nightly.state, detail: nightly.detail)
                        .id(Self.stateRow)
                }
                // The automation as Shortcuts shows it once made: when, then
                // its two actions.
                Section {
                    Label {
                        Text(CartoucheText.dailyEveryDay(fourInTheMorning))
                            .font(.headline)
                    } icon: {
                        CartoucheNightlyTile(symbol: "clock.fill", color: .orange)
                    }
                    // WireGuard has no action that connects it: its
                    // On-Demand Activation keeps Cartouche's tunnel on.
                    if !CartoucheText.vpnIsWireGuard {
                        Label {
                            Text(verbatim: "Enable LocalDevVPN")
                        } icon: {
                            CartoucheNightlyTile(symbol: "network.badge.shield.half.filled", color: .blue)
                        }
                    }
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "Refresh All Apps")
                            Text(verbatim: "Cartouche")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        CartoucheNightlyTile(symbol: "arrow.triangle.2.circlepath", color: CartoucheTheme.indigo)
                    }
                } header: {
                    Text(CartoucheText.dailyWhatYouMake)
                }
                Section {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(String(index + 1))
                                .font(.subheadline.monospacedDigit().weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(Color.accentColor, in: Circle())
                                .accessibilityHidden(true)
                            Text(step)
                        }
                        .padding(.vertical, 2)
                    }
                }
                CartoucheSection {
                    Link(destination: CartoucheRenewal.shortcutsURL) {
                        Label(CartoucheText.openShortcuts, systemImage: "square.2.layers.3d")
                    }
                    if asksToMake {
                        Button {
                            nightly.made()
                            // Back up to where the automation stands, which
                            // now waits for its first night: the button, at
                            // the bottom, only goes away.
                            DispatchQueue.main.async {
                                withAnimation { reader.scrollTo(Self.stateRow, anchor: .top) }
                            }
                        } label: {
                            Label(CartoucheText.dailyMade, systemImage: "checkmark.circle")
                        }
                    }
                } header: {
                    EmptyView()
                } footer: {
                    if asksToMake {
                        Text(CartoucheText.dailyMadeFooter)
                    }
                }
                // iOS keeps one VPN at a time: LocalDevVPN turns Tailscale
                // off, and Tailscale's own action turns it on again
                // (CartoucheTailscale.swift).
                Section {
                    Text(CartoucheText.dailyTailscale)
                        .font(.subheadline)
                        .id(Self.tailscaleRow)
                } header: {
                    Text(verbatim: "Tailscale")
                }
            }
            .cartoucheStageBackground()
            .task {
                guard Self.opensOnTailscale else { return }
                // Once the list has laid out its rows; the section's header
                // shows above its first row.
                try? await Task.sleep(for: .milliseconds(500))
                reader.scrollTo(Self.tailscaleRow, anchor: UnitPoint(x: 0.5, y: 0.6))
            }
        }
        .navigationTitle(CartoucheText.renewEveryNight)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { nightly.read() }
        // Back from Shortcuts, as the automation may have run.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            nightly.read()
        }
    }
}

/// Where the automation that renews Cartouche every night stands, in a
/// colour and a symbol of its own, and in words.
@available(iOS 17.0, *)
struct CartoucheNightlyStateRow: View {
    let state: CartoucheNightlyRenewal.State
    let detail: String

    var body: some View {
        Label {
            Text(detail)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: Self.symbol(of: state))
                .foregroundStyle(Self.color(of: state))
        }
    }

    static func symbol(of state: CartoucheNightlyRenewal.State) -> String {
        switch state {
        case .toMake: return "plus.circle"
        case .waiting, .running: return "clock.fill"
        case .renewed: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .notRunning, .stopped: return "exclamationmark.circle.fill"
        }
    }

    static func color(of state: CartoucheNightlyRenewal.State) -> Color {
        switch state {
        case .toMake: return .secondary
        case .waiting, .running: return .blue
        case .renewed: return .green
        case .failed: return .red
        case .notRunning, .stopped: return .orange
        }
    }
}

/// A trigger or an action of the automation, as Shortcuts draws them: a
/// symbol on a tile of its colour; a game's Siri and Home Screen page draws
/// its own automation's with it (CartoucheGameShortcutsView).
@available(iOS 17.0, *)
struct CartoucheNightlyTile: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }
}
#endif
