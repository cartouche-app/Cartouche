//
//  CartoucheGuideView.swift
//  Cartouche
//
//  The first game's guide (CartoucheGuide), over the console: five steps
//  from a new install to a game on the iPhone, four with the player's own
//  certificate, or with the IPA for an Apple ID that a signing app signed,
//  whose first step is the IPA for the player's own certificate, each
//  ticked from what Cartouche sees. Signed by a signing app, the first
//  step also says what to do without a .p12 (decision 183,
//  CartoucheWithoutInstallerView.swift); installed without its profile, it
//  says to sign Cartouche again with it, in the place of an import that
//  cannot work (decision 236). The step left first
//  is open, with its action; a later one opens with a tap, for a player
//  who takes them in another order.
//  Each action is one Cartouche already has: LocalDevVPN connects and
//  brings Cartouche back by itself, or, without LocalDevVPN, which left the
//  App Store, WireGuard's page of the App Store and Cartouche's tunnel
//  handed to WireGuard (CartoucheWireGuard), the sign-in is the setup's own screen,
//  the games folder the storage page; the Mac's steps go to the Mac as a
//  link to Cartouche Builder's page of Cartouche's site, by AirDrop or
//  Messages, and a player with no Mac goes to the page of Cartouche Cloud,
//  which builds their game for them. No thanks skips the Mac's step, which
//  stays closed: a tap opens it again. Linked to Cartouche Cloud, the
//  guide passes over the games folder, and its last step installs the game
//  Cartouche Cloud built. Installing or importing a game closes the guide,
//  for the console to show the install, then the game's sheet.
//
//  The card at the top of the home (CartoucheGuideCard.swift) opens the
//  guide, and its × takes it off the home; the System page opens it then.
//
//  Each way to a first game is measured to its end (decision 242): the
//  Mac's page goes through UIKit's share sheet (CartoucheShareSheet.swift),
//  which says where it went, and the games folder's step, its button and
//  the first games folder chosen after it, with the kind of its storage.
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheGuideView: View {
    typealias Step = CartoucheGuide.Step

    let entries: CartoucheCatalog.Entries
    /// Installs a game of the games folder, once the guide has closed.
    let onInstall: (CartoucheStoredGame) -> Void
    /// Installs the game Cartouche Cloud built, once the guide has closed.
    let onInstallCloud: (CartoucheCloudBuilt) -> Void
    /// Installs an IPA the player picked, once the guide has closed.
    let onImport: (URL) -> Void
    /// Starts the player's game, once the guide has closed.
    let onPlay: (LCAppModel) -> Void

    // Written out: before Swift 6.4 (SE-0502), the private state below made
    // the synthesized initializer private.
    init(entries: CartoucheCatalog.Entries, onInstall: @escaping (CartoucheStoredGame) -> Void,
         onInstallCloud: @escaping (CartoucheCloudBuilt) -> Void,
         onImport: @escaping (URL) -> Void, onPlay: @escaping (LCAppModel) -> Void) {
        self.entries = entries
        self.onInstall = onInstall
        self.onInstallCloud = onInstallCloud
        self.onImport = onImport
        self.onPlay = onPlay
    }

    @ObservedObject private var guide = CartoucheGuide.shared
    @ObservedObject private var setup = CartoucheSetup.shared
    @ObservedObject private var account = CartoucheAccount.shared
    @ObservedObject private var storedGames = CartoucheStoredGames.shared
    @ObservedObject private var storage = CartoucheStorageSettings.shared
    @ObservedObject private var cloud = CartoucheCloudLink.shared
    @Environment(\.openURL) private var openURL
    /// A later step the player opened; nil: the step left first.
    @State private var opened: Step?
    @State private var signingIn = false
    /// The page the guide opened over itself, nil on the guide.
    @State private var page: Page?

    /// The pages the guide opens. One item for the four, not a flag each:
    /// with flags, iOS could loop as the page opened, the main thread held
    /// for up to minutes (app/tests/test_pages_opened.py).
    private enum Page {
        case setup, storage, signing, cloud
    }

    var body: some View {
        let progress = guide.progress(entries)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header(progress)
                    ForEach(progress.steps) { step in
                        card(step, progress: progress)
                            .id(step)
                    }
                    Label(CartoucheText.guideNoDownloads, systemImage: "lock.shield")
                        .font(.footnote)
                        .foregroundStyle(CartoucheTheme.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .onAppear { showStepLeft(progress, with: proxy) }
        }
        .background(CartoucheStage(key: nil))
        .navigationTitle(CartoucheText.guideTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $page) { page in
            switch page {
            case .setup: CartoucheSetupView()
            case .storage: CartoucheStorageView()
            case .signing: CartoucheSigningView()
            case .cloud: CartoucheCloudPage()
            }
        }
        .sheet(isPresented: $signingIn) {
            CartoucheSignInView()
        }
        .modifier(CartoucheSetupRefresh())
        .onAppear {
            guide.noteOpened()
            guide.refreshVPN()
            storedGames.refresh()
            // Apple asks for a code while Cartouche signs in again by itself.
            if account.needsCode { signingIn = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // LocalDevVPN opens Cartouche again as it connects: its tunnel
            // can come up a moment later.
            guide.refreshVPN()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { guide.refreshVPN() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { guide.refreshVPN() }
            storedGames.refresh()
        }
        // While LocalDevVPN is the step left, look for its tunnel every two
        // seconds: the step ticks itself.
        .task(id: progress.current) {
            guard progress.current == .vpn else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guide.refreshVPN()
            }
        }
        // Linked to Cartouche Cloud, read the account's games while the
        // guide shows, as its page does: the game it builds comes in the
        // last step as soon as it is built.
        .task(id: cloud.isLinked) {
            guard cloud.isLinked else { return }
            cloud.start()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3_600))
            }
            cloud.stop()
        }
        .onChange(of: account.needsCode) { _, needsCode in
            if needsCode { signingIn = true }
        }
        .onChange(of: progress) { _, progress in
            guide.note(progress)
            // The step the player opened is done: the next one left opens.
            if let opened, progress.isDone(opened) { self.opened = nil }
        }
    }

    /// Shows the step open with the one before it above, the steps done
    /// and the header further up: the Mac's step's four buttons show
    /// without the player scrolling for them, on an iPhone too. The first
    /// step shows under the header, as it is.
    private func showStepLeft(_ progress: CartoucheGuide.Progress, with proxy: ScrollViewProxy) {
        guard let step = opened ?? progress.current,
              let index = progress.steps.firstIndex(of: step), index > 0 else { return }
        let above = progress.steps[index - 1]
        // Once the steps are laid out.
        DispatchQueue.main.async { proxy.scrollTo(above, anchor: .top) }
    }

    // MARK: Header

    private func header(_ progress: CartoucheGuide.Progress) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(progress.isFinished ? CartoucheText.guideFinishedTitle : CartoucheText.guideTitle)
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(Color.white)
                .accessibilityAddTraits(.isHeader)
            Text(intro(progress))
                .font(.subheadline)
                .foregroundStyle(CartoucheTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(progress.steps) { step in
                    Capsule()
                        .fill(capsuleStyle(step, progress))
                        .frame(height: 6)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.bottom, 4)
    }

    private func intro(_ progress: CartoucheGuide.Progress) -> String {
        guard progress.isFinished else { return progress.requiresAccount ? CartoucheText.guideIntro : CartoucheText.guideImportedIntro }
        return progress.buildSkipped ? CartoucheText.guideFinishedIntroNoMac : CartoucheText.guideFinishedIntro
    }

    /// A step's mark over the steps: in Cartouche's colours once done, dim
    /// once skipped, lit while it is the step left.
    private func capsuleStyle(_ step: Step, _ progress: CartoucheGuide.Progress) -> AnyShapeStyle {
        if progress.isDone(step) { return AnyShapeStyle(CartoucheTheme.brand) }
        if progress.isSkipped(step) {
            return AnyShapeStyle(LinearGradient(colors: [CartoucheTheme.indigo.opacity(0.35), CartoucheTheme.pink.opacity(0.35)],
                                                startPoint: .leading, endPoint: .trailing))
        }
        return AnyShapeStyle(Color.white.opacity(progress.current == step ? 0.45 : 0.14))
    }

    // MARK: Steps

    @MainActor
    static func title(_ step: Step) -> String {
        switch step {
        case .vpn:
            return CartoucheGuide.shared.tunnelApp == .wireGuard
                ? CartoucheText.guideWireGuardTitle : CartoucheText.guideVPNTitle
        case .account: return CartoucheText.guideAccountTitle
        case .certificate:
            if CartoucheImportedSigning.isSignedElsewhere { return CartoucheWithoutInstaller.signedElsewhereTitle }
            return CartoucheWithoutInstaller.current == .noOwnProfile ? CartoucheText.noOwnProfileTitle : CartoucheText.guideCertificateTitle
        case .build: return CartoucheText.guideBuildTitle
        case .folder: return CartoucheText.guideFolderTitle
        case .play: return CartoucheText.guidePlayTitle
        }
    }

    /// The step shown open: the one the player opened, else the step left
    /// first.
    private func isOpen(_ step: Step, _ progress: CartoucheGuide.Progress) -> Bool {
        !progress.isDone(step) && (opened ?? progress.current) == step
    }

    private func card(_ step: Step, progress: CartoucheGuide.Progress) -> some View {
        let done = progress.isDone(step)
        let open = isOpen(step, progress)
        let skipped = progress.isSkipped(step)
        return HStack(alignment: .top, spacing: 14) {
            badge(step, number: progress.number(of: step), done: done, open: open, skipped: skipped)
            VStack(alignment: .leading, spacing: 10) {
                Text(Self.title(step))
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(done || open ? Color.white : CartoucheTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if done {
                    doneLine(step, progress)
                } else if open {
                    content(step, progress)
                } else if skipped {
                    detail(step == .folder ? CartoucheText.guideFolderSkippedCloud : CartoucheText.guideBuildSkipped)
                }
            }
            Spacer(minLength: 0)
            if !done && !open {
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CartoucheTheme.tertiaryText)
                    .padding(.top, 8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(open ? 0.1 : 0.05), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(open ? CartoucheTheme.indigo : Color.clear, lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            guard !done, !open else { return }
            withAnimation(.easeInOut(duration: 0.2)) { opened = step }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(done ? CartoucheText.guideStepDone(Self.title(step))
                            : skipped && !open ? CartoucheText.guideStepSkipped(Self.title(step)) : Self.title(step))
    }

    private func badge(_ step: Step, number: Int, done: Bool, open: Bool, skipped: Bool) -> some View {
        ZStack {
            Circle()
                .fill(done ? Color.green : open ? CartoucheTheme.indigo : Color.white.opacity(0.14))
            if done {
                Image(systemName: "checkmark")
                    .font(.headline.weight(.heavy))
            } else if skipped && !open {
                Image(systemName: "forward.fill")
                    .font(.subheadline.weight(.heavy))
            } else {
                Text(String(number))
                    .font(.headline.monospacedDigit().weight(.heavy))
            }
        }
        .foregroundStyle(Color.white)
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }

    /// What a done step says.
    @ViewBuilder
    private func doneLine(_ step: Step, _ progress: CartoucheGuide.Progress) -> some View {
        switch step {
        case .vpn:
            detail(!progress.vpnConnected ? CartoucheText.guideDone
                   : guide.tunnelApp == .wireGuard ? CartoucheText.guideWireGuardDone : CartoucheText.guideVPNDone)
        case .account:
            detail(setup.appleID.map(CartoucheText.guideAccountDone) ?? CartoucheText.guideDone)
        case .certificate:
            detail(CartoucheText.setupCertificateDone)
        case .build:
            detail(CartoucheText.guideBuildDone)
        case .folder:
            detail((storage.location(.games)?.server.name ?? storedGames.serverName)
                .map(CartoucheText.guideFolderDone) ?? CartoucheText.guideDone)
        case .play:
            if let installed = entries.owned.first(where: { $0.app != nil }), let app = installed.app {
                detail(CartoucheText.guidePlayDone(installed.name))
                action(CartoucheText.play, systemImage: "play.fill", primary: true) { onPlay(app) }
            } else {
                detail(CartoucheText.guideDone)
            }
        }
    }

    /// An open step: what to do, and the buttons that do it.
    @ViewBuilder
    private func content(_ step: Step, _ progress: CartoucheGuide.Progress) -> some View {
        switch step {
        case .vpn where guide.tunnelApp == .wireGuard:
            // LocalDevVPN left the App Store: WireGuard, with Cartouche's
            // tunnel, which the player turns on in WireGuard.
            // Signed in already, through an iPhone the Cartouche Installer
            // registered, without the tunnel: it has never worked, and
            // Cartouche could not renew itself (decision 239).
            detail(progress.signedIn && !progress.tunnelWorked
                   ? CartoucheText.tunnelNeverWorked : CartoucheText.guideWireGuardHow)
                .onAppear { guide.noteWireGuardShown(at: .guide) }
            action(CartoucheText.guideWireGuardGet, systemImage: "arrow.down.app", primary: true) {
                CartoucheOffer.wireGuardGet.tapped(at: .guide)
                openURL(CartoucheWireGuard.appStore)
            }
            if CartoucheWireGuard.tunnelFile != nil {
                CartoucheTunnelShareButton(place: .guide) {
                    Label(CartoucheText.guideWireGuardAdd, systemImage: "plus.app")
                        .font(.headline)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 30)
                }
                .controlSize(.large)
                .cartoucheSecondaryButton()
            }
            note(CartoucheText.guideWireGuardSteps)
        case .vpn:
            detail(CartoucheText.guideVPNHow)
            action(CartoucheText.guideVPNConnect, systemImage: "network.badge.shield.half.filled", primary: true) {
                guide.connectVPN()
            }
        case .account:
            accountContent(progress)
        case .certificate:
            certificateContent
        case .build where progress.usesCloud:
            // Linked to Cartouche Cloud: the player sends their copy on its
            // site, and the game shows once built.
            detail(CartoucheText.guideBuildCloudLinked)
            action(CartoucheText.guideBuildCloudOpen, systemImage: "cloud", primary: true) {
                page = .cloud
            }
        case .build:
            detail(CartoucheText.guideBuildHow)
            // Side by side where they fit, the one over the other otherwise,
            // and before what the Mac needs: with the guide shown from the
            // step before this one, Cartouche Cloud, the IPAs the player has
            // already and No thanks show without the player scrolling for
            // them, on an iPhone too.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buildActions }
                VStack(alignment: .leading, spacing: 10) { buildActions }
            }
            // Cartouche Cloud, the IPAs the player has and No thanks came
            // on screen: the measurements hear it once (decision 231).
            .onAppear { CartoucheOffer.buildCloud.noteShown(at: .guide) }
            note(CartoucheText.guideBuildSendNote)
            VStack(alignment: .leading, spacing: 8) {
                // Before the first build: the Mac knows which nxnative to
                // build from once this iPhone is paired with it.
                if !CartoucheDevice.supportsBCTextureCompression {
                    requirement(CartoucheText.gpuBuild, systemImage: "iphone")
                }
                requirement(CartoucheText.guideBuildMac, systemImage: "laptopcomputer")
                requirement(CartoucheText.guideBuildXcode, systemImage: "hammer.fill")
                requirement(CartoucheText.guideBuildGame, systemImage: "gamecontroller.fill")
            }
        case .folder:
            // The step came on screen: the measurements hear it once, and the
            // first games folder chosen after it (decision 242).
            detail(progress.buildSkipped ? CartoucheText.guideFolderHowNoMac : CartoucheText.guideFolderHow)
                .onAppear { guide.noteFolderShown() }
            action(CartoucheText.guideFolderChoose, systemImage: "folder.badge.plus", primary: true) {
                CartoucheOffer.folderChoose.tapped(at: .guide)
                page = .storage
            }
            action(CartoucheText.guideFolderImport, systemImage: "square.and.arrow.down", primary: false) {
                chooseIPA()
            }
        case .play:
            // The games to install: of the games folder, or that Cartouche
            // Cloud built.
            let ready = entries.owned.filter { $0.app == nil && ($0.stored != nil || $0.cloud != nil) }
            if ready.isEmpty {
                detail(progress.usesCloud ? CartoucheText.guidePlayWaitingCloud
                       : progress.buildSkipped ? CartoucheText.guidePlayWaitingNoMac : CartoucheText.guidePlayWaiting)
                action(CartoucheText.importCopy, systemImage: "square.and.arrow.down", primary: true) {
                    chooseIPA()
                }
            } else {
                detail(ready.contains { $0.stored != nil } ? CartoucheText.guidePlayReady : CartoucheText.guidePlayReadyCloud)
                ForEach(Array(ready.prefix(3).enumerated()), id: \.element.id) { index, entry in
                    if let game = entry.stored {
                        action(CartoucheText.guidePlayInstall(entry.name), systemImage: "arrow.down.circle.fill",
                               primary: index == 0) { onInstall(game) }
                    } else if let built = entry.cloud {
                        action(CartoucheText.guidePlayInstall(entry.name), systemImage: "icloud.and.arrow.down.fill",
                               primary: index == 0) { onInstallCloud(built) }
                    }
                }
            }
        }
    }

    /// The Mac's step's buttons: its page sent to the Mac; Cartouche Cloud,
    /// which builds the game of a player with no Mac; the Files picker, for
    /// a player whose games are IPAs already, whose IPA picked closes the
    /// guide for the install; and No thanks, which skips the step, or closes
    /// it again once skipped.
    @ViewBuilder
    private var buildActions: some View {
        // UIKit's share sheet, which says where it sent the page: AirDrop,
        // a message, copied or anything else (decision 242).
        CartoucheShareButton(offer: .buildSend, place: .guide,
                             items: {
                                 CartoucheLinkShareItems.items(CartoucheGuide.builderPage,
                                                               subject: CartoucheText.guideBuildShareSubject,
                                                               message: CartoucheText.guideBuildShareMessage)
                             },
                             kind: CartoucheLinkShare.kind) {
            Label(CartoucheText.guideBuildSend, systemImage: "laptopcomputer.and.arrow.down")
                .font(.headline)
                .padding(.horizontal, 6)
                .frame(minHeight: 30)
        }
        .controlSize(.large)
        .cartouchePrimaryButton()
        action(CartoucheText.guideBuildCloud, systemImage: "cloud", primary: false) {
            CartoucheOffer.buildCloud.tapped(at: .guide)
            page = .cloud
        }
        action(CartoucheText.guideBuildHaveIPA, systemImage: "folder", primary: false) {
            CartoucheOffer.buildHaveIPA.tapped(at: .guide)
            chooseIPA()
        }
        action(CartoucheText.guideBuildSkip, systemImage: "forward.fill", primary: false) {
            CartoucheOffer.buildSkip.tapped(at: .guide)
            withAnimation(.easeInOut(duration: 0.2)) {
                guide.skipBuild()
                opened = nil
            }
        }
    }

    /// Why the last sign-in stopped, once its screen has gone.
    @ViewBuilder
    private var accountProblem: some View {
        if let report = account.lastProblem {
            Label(report.message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(CartoucheTheme.danger)
                .fixedSize(horizontal: false, vertical: true)
            CartoucheReportButton(report: report)
                .font(.footnote)
                .cartoucheSecondaryButton()
        }
    }

    @ViewBuilder
    private func accountContent(_ progress: CartoucheGuide.Progress) -> some View {
        if !progress.signedIn && !progress.hasPairingFile && CartoucheSideStoreInstall.takesFromInstaller {
            // Installed by the player's own SideStore, which has this
            // iPhone's pairing file and hands it over.
            detail(CartoucheText.sideStorePairingHow)
            action(CartoucheText.sideStorePairingAsk, systemImage: "arrow.up.forward.app", primary: true) {
                CartoucheOffer.sideStorePairing.tapped(at: .guide)
                CartoucheSideStoreInstall.askForPairingFile()
            }
            action(CartoucheText.guideOpenSetup, systemImage: "checklist", primary: false) {
                page = .setup
            }
        } else if !progress.signedIn && !progress.hasPairingFile && CartoucheSideStoreInstall.isAltStoreInstall {
            // The same IPA, installed by AltStore, which has no pairing file
            // to hand over: the Cartouche Installer puts it in Cartouche,
            // with a certificate.
            detail(CartoucheText.altStoreHow)
            action(CartoucheText.withoutInstallerGetInstaller, systemImage: "laptopcomputer.and.arrow.down", primary: true) {
                CartoucheOffer.getInstaller.tapped(at: .guide)
                openURL(CartoucheWithoutInstaller.installerPage)
            }
            action(CartoucheText.guideOpenSetup, systemImage: "checklist", primary: false) {
                page = .setup
            }
        } else if !progress.signedIn && !progress.hasPairingFile {
            // Only a computer makes the pairing file, and the installer puts it
            // in place: without it, SideStore cannot register this iPhone.
            detail(CartoucheText.guideAccountNoPairing)
            action(CartoucheText.guideOpenSetup, systemImage: "checklist", primary: true) {
                page = .setup
            }
        } else if !progress.signedIn && !account.isAutomatic {
            detail(CartoucheText.guideAccountHow)
            if setup.signInStep == .notHere {
                // Cartouche signed in by itself, with the Apple ID SideStore
                // keeps, and stopped.
                accountProblem
            }
            action(CartoucheText.setupSignIn, systemImage: "person.crop.circle.badge.checkmark", primary: true) {
                signingIn = true
            }
        } else if progress.signInUnfinished && account.phase == nil {
            // Apple accepted the account, and the sign-in stopped before the
            // certificate: signing in again brings it.
            detail(setup.appleID.map(CartoucheText.setupAppleIDUnfinished) ?? CartoucheText.guideAccountHow)
            accountProblem
            action(CartoucheText.signInAgain, systemImage: "person.crop.circle.badge.checkmark", primary: true) {
                signingIn = true
            }
        } else if progress.deviceLeft {
            // Apple accepted the account: only this iPhone is left to
            // register, which Cartouche does by itself once LocalDevVPN is
            // connected.
            detail(account.phase == .registeringDevice ? CartoucheText.setupBannerDeviceWorking : CartoucheText.signInDeviceHow)
            action(CartoucheText.signInDeviceButton, systemImage: "iphone.gen3", primary: true) {
                signingIn = true
            }
        } else if setup.certificateRefused && !account.isAutomatic {
            // iOS refused the certificate and signing in again by itself
            // did not bring a new one.
            detail(CartoucheText.setupBannerCertificateDetail)
            action(CartoucheText.signInAgain, systemImage: "person.crop.circle.badge.checkmark", primary: true) {
                signingIn = true
            }
        } else {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(Color.white)
                detail(account.phase != nil ? CartoucheText.signInWorking : CartoucheText.guideAccountCertificate)
            }
            action(CartoucheText.guideOpenSetup, systemImage: "checklist", primary: false) {
                page = .setup
            }
        }
    }

    /// The player's own certificate: the import screen, which, signed on
    /// the iPhone, asks for the certificate and its password alone. The IPA
    /// for an Apple ID that a signing app signed has no certificate to
    /// import: the Cartouche Installer, on a computer, comes first, then
    /// the IPA for the player's own certificate, to download and sign with
    /// the same certificate, step by step (decision 241). Both, signed by a
    /// signing app, say what to do without a .p12, and the game
    /// measurements hear where the player stops (decision 183). The IPA for
    /// the player's own certificate, installed without its profile, takes
    /// no certificate either: the same IPA, to sign again with its profile,
    /// takes the import's place (decision 236). A certificate refused says
    /// why, and where the right file is.
    @ViewBuilder
    private var certificateContent: some View {
        let onIPhone = CartoucheImportedSigning.isSignedOnIPhone
        let withoutInstaller = CartoucheWithoutInstaller.current
        if CartoucheImportedSigning.isSignedElsewhere || withoutInstaller == .noOwnProfile {
            let version = CartoucheImportedSigning.cartoucheVersion
            let withProfile = withoutInstaller == .noOwnProfile
            let installerFirst = CartoucheWithoutInstaller.currentLeadsWithInstaller
            if installerFirst {
                // The Cartouche Installer, on a computer, first; the IPA for
                // the player's own certificate without one (decision 241).
                detail(CartoucheText.withoutInstallerInstallerFirst)
                action(CartoucheText.withoutInstallerGetInstaller, systemImage: "laptopcomputer.and.arrow.down", primary: true) {
                    CartoucheOffer.installerFirst.tapped(at: .guide)
                    openURL(CartoucheWithoutInstaller.installerPage)
                }
                detail(CartoucheText.withoutInstallerNoComputer)
            } else {
                detail(withProfile ? CartoucheText.withoutInstallerNoOwnProfile : CartoucheText.withoutInstallerOtherIPA)
            }
            CartoucheOwnCertificateSteps(version: version, onStage: true, withProfile: withProfile)
            if let ipa = CartoucheImportedSigning.ownCertificateIPA {
                action(CartoucheText.updateDownloadVersion(version), systemImage: "arrow.down.circle", primary: !installerFirst) {
                    withoutInstaller?.offer.tapped(at: .guide)
                    openURL(ipa)
                }
            }
            CartoucheNoP12(place: .guide, onStage: true, offersInstaller: !installerFirst)
                .onAppear { withoutInstaller?.noteShown(at: .guide) }
        } else if setup.isImportingSigning || (setup.hasCertificate && setup.certificateWorks == nil) {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(Color.white)
                detail(CartoucheText.setupCertificateChecking)
            }
        } else {
            detail(setup.certificateRefused ? (onIPhone ? CartoucheText.signingRefusedOnIPhone : CartoucheText.signingRefused)
                   : onIPhone ? CartoucheText.signingHowOnIPhone : CartoucheText.signingHow)
            if let problem = setup.signingProblem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(CartoucheTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
                // Where the right file is (decision 236).
                if let hint = setup.signingHint {
                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(CartoucheTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            action(CartoucheText.signingTitle, systemImage: "signature", primary: true) {
                if withoutInstaller == .ownCertificate { CartoucheOffer.importCertificate.tapped(at: .guide) }
                page = .signing
            }
            if withoutInstaller == .ownCertificate {
                CartoucheNoP12(place: .guide, onStage: true)
                    .onAppear { withoutInstaller?.noteShown(at: .guide) }
            }
        }
    }

    /// The Files picker, over the guide: the IPA picked installs once the
    /// guide has closed.
    private func chooseIPA() {
        CartoucheImportPicker.shared.pick(from: .guide, onImport)
    }

    // MARK: Pieces

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(CartoucheTheme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(CartoucheTheme.tertiaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func requirement(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text)
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            // One width for every icon, so that the lines start together.
            Image(systemName: systemImage)
                .foregroundStyle(CartoucheTheme.pink)
                .frame(width: 24)
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func action(_ title: String, systemImage: String, primary: Bool,
                        perform: @escaping () -> Void) -> some View {
        let button = Button(action: perform) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .padding(.horizontal, 6)
                .frame(minHeight: 30)
        }
        .controlSize(.large)
        if primary {
            button.cartouchePrimaryButton()
        } else {
            button.cartoucheSecondaryButton()
        }
    }
}
