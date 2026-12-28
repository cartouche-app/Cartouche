//
//  CartoucheSetupView.swift
//  Cartouche
//
//  The setup, once per iPhone: the pairing file the installer places, the Apple ID
//  the built-in SideStore signs in with, given here (CartoucheSignInView), then
//  the certificate, which Cartouche hands to LiveContainer on its own
//  (CartoucheSetup.swift). Each step shows
//  where it stands, read again whenever Cartouche comes back to the front.
//  The Apple ID's step stays open while this iPhone is left to register,
//  and while the sign-in stopped before the certificate, with why it
//  stopped. Installed by the player's own SideStore
//  (CartoucheSideStoreInstall), the pairing file is asked of that SideStore,
//  the sign-in takes the certificate it signed Cartouche with, and a fourth
//  step has Cartouche install itself again, once, for Increased Memory
//  Limit (CartoucheUpdates.reinstallForMemory). Signed by a signing app,
//  without the Cartouche Installer, the first step also says what to do
//  without a .p12 (decision 183, CartoucheWithoutInstallerView.swift);
//  installed without its profile, it says to sign Cartouche again with it,
//  in the place of an import that cannot work (decision 236). A
//  certificate refused says why, and where the right file is.
//

import SwiftUI
import UniformTypeIdentifiers

@available(iOS 17.0, *)
struct CartoucheSetupView: View {
    @ObservedObject private var setup = CartoucheSetup.shared
    @ObservedObject private var account = CartoucheAccount.shared
    @ObservedObject private var renewals = CartoucheRenewals.shared
    @ObservedObject private var updates = CartoucheUpdates.shared
    /// The automation of Shortcuts that renews Cartouche every night: the
    /// last step, which Cartouche plays without (needsSetup).
    @ObservedObject private var nightly = CartoucheNightly.shared
    /// LocalDevVPN or WireGuard, which the renewals' card offers.
    @ObservedObject private var guide = CartoucheGuide.shared
    @State private var choosingPairingFile = false
    @State private var signingIn = false
    /// The page the setup opened by itself, nil on the setup: an item, as
    /// the guide's (CartoucheGuideView.Page).
    @State private var page: Page?
    /// Opened from the home's banner on the automation of every night, the
    /// only step left: the setup shows its end, where that step is.
    @State private var opensOnNightly = CartoucheSetup.shared.nightlyLeft
    @Environment(\.openURL) private var openURL

    private enum Page {
        case signing
    }

    static let localDevVPN = URL(string: "localdevvpn://")!

    /// Whether the setup opens scrolled down to its end, on Renew every
    /// night, whatever is left: the launcher's gallery (launcher/Gallery);
    /// in Cartouche, only from the home's banner on it (opensOnNightly).
    #if CARTOUCHE_GALLERY
    static var opensAtEnd = false
    #else
    static let opensAtEnd = false
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if CartoucheImportedSigning.isSignedElsewhere || noOwnProfile {
                    signAgainStep
                } else if !setup.usesImportedSigning {
                    step(
                        number: 1,
                        done: setup.hasPairingFile,
                        title: CartoucheText.setupPairingTitle,
                        detail: pairingDetail
                    ) {
                        // The player's own SideStore has this iPhone's.
                        if takesFromInstaller && !setup.hasPairingFile {
                            Button {
                                CartoucheOffer.sideStorePairing.tapped(at: .setup)
                                CartoucheSideStoreInstall.askForPairingFile()
                            } label: {
                                Label(CartoucheText.sideStorePairingAsk, systemImage: "arrow.up.forward.app")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        // AltStore has none: the Cartouche Installer puts
                        // it in Cartouche, with a certificate.
                        if altStoreInstall && !setup.hasPairingFile {
                            Button {
                                CartoucheOffer.getInstaller.tapped(at: .setup)
                                openURL(CartoucheWithoutInstaller.installerPage)
                            } label: {
                                Label(CartoucheText.withoutInstallerGetInstaller, systemImage: "laptopcomputer.and.arrow.down")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        Button {
                            choosingPairingFile = true
                        } label: {
                            Label(setup.hasPairingFile ? CartoucheText.setupPairingReplace : CartoucheText.setupPairingChoose,
                                  systemImage: "doc.badge.plus")
                        }
                        .buttonStyle(.bordered)
                        if let pairingReport = setup.pairingReport {
                            Label(pairingReport.message, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                            CartoucheReportButton(report: pairingReport)
                                .font(.footnote)
                                .buttonStyle(.bordered)
                        }
                    }
                    step(
                        number: 2,
                        done: setup.signInStep == .done && !setup.needsDevice && !renewals.sessionExpired && !liveProcessLeftOut,
                        title: CartoucheText.setupAppleIDTitle,
                        detail: appleIDDetail
                    ) {
                        if liveProcessLeftOut {
                            // Without LiveProcess, which the sign-in runs in,
                            // the player's SideStore installs Cartouche again
                            // first: a sign-in would stop before Apple.
                            CartoucheSideStoreReinstallButton(place: .setup)
                        } else if setup.appleID == nil || !setup.hasCertificate || setup.certificateRefused || setup.needsDevice
                            || renewals.sessionExpired {
                            // Once set up, only while Apple says that the
                            // session SideStore renews with has expired, which
                            // a sign-in mends: any other sign-in counts against
                            // Apple's limit on them, and may cost the player a
                            // code.
                            // SideStore registers this iPhone at sign-in, through
                            // the pairing file.
                            Button {
                                signingIn = true
                            } label: {
                                Label(appleIDButton, systemImage: setup.needsDevice ? "iphone.gen3" : "person.crop.circle.badge.checkmark")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!setup.hasPairingFile || account.phase == .registeringDevice)
                        }
                        // Why the sign-in stopped, once its screen has gone,
                        // or had none, when Cartouche signed in by itself.
                        if setup.signInStep == .unfinished || setup.signInStep == .notHere, account.phase == nil,
                           let report = account.lastProblem {
                            Label(report.message, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                            CartoucheReportButton(report: report)
                                .font(.footnote)
                                .buttonStyle(.bordered)
                        }
                    }
                }
                if !CartoucheImportedSigning.isSignedElsewhere && !noOwnProfile {
                    step(
                        number: setup.usesImportedSigning ? 1 : 3,
                        done: setup.hasCertificate && setup.certificateWorks == true,
                        title: CartoucheText.setupCertificateTitle,
                        detail: certificateDetail
                    ) {
                        let withoutInstaller = CartoucheWithoutInstaller.current
                        if CartoucheImportedSigning.isImportedInstall {
                            // Signed by a signing app, the step's first
                            // button: what the game measurements hear.
                            if withoutInstaller == .ownCertificate {
                                Button {
                                    CartoucheOffer.importCertificate.tapped(at: .setup)
                                    page = .signing
                                } label: {
                                    Label(CartoucheText.signingTitle, systemImage: "signature")
                                }
                                .buttonStyle(.borderedProminent)
                            } else {
                                NavigationLink {
                                    CartoucheSigningView()
                                } label: {
                                    Label(CartoucheText.signingTitle, systemImage: "signature")
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        if let problem = setup.signingProblem {
                            Text(problem).font(.footnote).foregroundStyle(.red)
                            // Where the right file is (decision 236).
                            if let hint = setup.signingHint {
                                Text(hint).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        if setup.isImportingSigning { ProgressView(CartoucheText.setupCertificateChecking) }
                        if withoutInstaller == .ownCertificate && !setup.isImportingSigning {
                            CartoucheNoP12(place: .setup, onStage: false)
                                .onAppear { withoutInstaller?.noteShown(at: .setup) }
                        }
                        if setup.usesImportedSigning {
                            Text(CartoucheImportedSigning.isSignedOnIPhone ? CartoucheText.signingUpdateOnIPhone
                                 : CartoucheText.signingUpdateOnComputer)
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        // A sign-in that stopped: signing in again brings it.
                        // The IPA for the player's own certificate has
                        // none: its certificate goes in by the import.
                        if !setup.hasCertificate && setup.signInStep != .unfinished && withoutInstaller != .ownCertificate {
                            Button(CartoucheText.setupCheckAgain, systemImage: "arrow.clockwise") {
                                setup.refresh()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                // Not for the IPA for SideStore installed without its app
                // group: never set up, the player installs another IPA.
                if sideStoreInstall && !CartoucheImportedSigning.isSignedElsewhere { memoryStep }
                if setup.usesImportedSigning, let signature = CartoucheOwnSignature.current {
                    CartoucheOwnSignatureBox(signature: signature)
                }
                if renewsItself {
                    renewalNote
                    // After LocalDevVPN, whose action the automation runs
                    // before Refresh All Apps; after Increased Memory Limit
                    // for the IPA of the player's own SideStore.
                    step(
                        number: sideStoreInstall ? 5 : 4,
                        done: nightly.state.isDone,
                        title: CartoucheText.renewEveryNight,
                        detail: nightly.detail
                    ) {
                        NavigationLink {
                            CartoucheNightlyRenewalView()
                        } label: {
                            Label(nightly.action, systemImage: "moon.zzz")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(Self.opensAtEnd || opensOnNightly ? .bottom : nil)
        .background(CartoucheStage(key: nil))
        .navigationTitle(CartoucheText.setupTitle)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(CartoucheSetupRefresh())
        .sheet(isPresented: $signingIn) {
            CartoucheSignInView()
        }
        .navigationDestination(item: $page) { page in
            switch page {
            case .signing: CartoucheSigningView()
            }
        }
        // Apple asks for a code while Cartouche signs in again by itself.
        .onAppear { if account.needsCode { signingIn = true } }
        .onChange(of: account.needsCode) { _, needsCode in
            if needsCode { signingIn = true }
        }
        .fileImporter(isPresented: $choosingPairingFile, allowedContentTypes: CartouchePairing.contentTypes) { result in
            switch result {
            case .success(let url):
                setup.importPairingFile(url)
            case .failure(let error):
                setup.pairingFailed(error)
            }
        }
    }

    /// Cartouche's IPA for an Apple ID, signed by a signing app without its
    /// app group: its sign-in cannot work. The Cartouche Installer, on a
    /// computer, comes first (decision 241), then the IPA for the player's
    /// own certificate, the one to sign (CartoucheImportedSigning), step by
    /// step, and what to do without a .p12 (decision 183). The IPA for the
    /// player's own certificate, installed without its profile, takes no
    /// certificate: the same IPA is the one to sign again, with its profile
    /// (decision 236).
    private var signAgainStep: some View {
        let version = CartoucheImportedSigning.cartoucheVersion
        let withoutInstaller = CartoucheWithoutInstaller.current
        let withProfile = withoutInstaller == .noOwnProfile
        let installerFirst = CartoucheWithoutInstaller.currentLeadsWithInstaller
        return step(number: 1, done: false,
                    title: withProfile ? CartoucheText.noOwnProfileTitle : CartoucheWithoutInstaller.signedElsewhereTitle,
                    detail: withProfile ? CartoucheText.withoutInstallerNoOwnProfile
                        : installerFirst ? CartoucheText.withoutInstallerInstallerFirst : CartoucheText.withoutInstallerOtherIPA) {
            if installerFirst {
                Button {
                    CartoucheOffer.installerFirst.tapped(at: .setup)
                    openURL(CartoucheWithoutInstaller.installerPage)
                } label: {
                    Label(CartoucheText.withoutInstallerGetInstaller, systemImage: "laptopcomputer.and.arrow.down")
                }
                .buttonStyle(.borderedProminent)
                Text(CartoucheText.withoutInstallerNoComputer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CartoucheOwnCertificateSteps(version: version, onStage: false, withProfile: withProfile)
            if let ipa = CartoucheImportedSigning.ownCertificateIPA {
                let download = Button {
                    withoutInstaller?.offer.tapped(at: .setup)
                    openURL(ipa)
                } label: {
                    Label(CartoucheText.updateDownloadVersion(version), systemImage: "arrow.down.circle")
                }
                if installerFirst {
                    download.buttonStyle(.bordered)
                } else {
                    download.buttonStyle(.borderedProminent)
                }
            }
            CartoucheNoP12(place: .setup, onStage: false, offersInstaller: !installerFirst)
                .onAppear { withoutInstaller?.noteShown(at: .setup) }
        }
    }

    /// The IPA for the player's own certificate, installed without its
    /// profile, or with one Cartouche does not read (decision 236).
    private var noOwnProfile: Bool { CartoucheWithoutInstaller.current == .noOwnProfile }

    /// Installed by the player's own SideStore, from its source for
    /// SideStore.
    private var sideStoreInstall: Bool { CartoucheSideStoreInstall.isSideStoreInstall }

    /// The same, by a SideStore that hands over the pairing file and the
    /// certificate it signed Cartouche with.
    private var takesFromInstaller: Bool { CartoucheSideStoreInstall.takesFromInstaller }

    /// The same IPA, by AltStore, which hands over neither.
    private var altStoreInstall: Bool { CartoucheSideStoreInstall.isAltStoreInstall }

    /// Installed by the player's own SideStore without LiveProcess, which
    /// the built-in SideStore runs in, for the sign-in as for the rest.
    private var liveProcessLeftOut: Bool { takesFromInstaller && !CartoucheLiveProcess.isInApp }

    private var pairingDetail: String {
        if setup.hasPairingFile { return CartoucheText.setupPairingDone }
        if altStoreInstall { return CartoucheText.altStoreHow }
        return takesFromInstaller ? CartoucheText.sideStorePairingHow : CartoucheText.setupPairingHow
    }

    /// Increased Memory Limit, which the player's own SideStore leaves out
    /// on a free team: Cartouche installs itself again, once, through the
    /// built-in SideStore, which asks Apple for it.
    private var memoryStep: some View {
        let memory = CartoucheSideStoreInstall.memory
        let reinstalling = updates.kind == .memory ? updates.phase : nil
        return step(number: 4, done: memory == .granted, title: CartoucheText.sideStoreMemoryTitle,
                    detail: memoryDetail(memory)) {
            if let phase = reinstalling {
                VStack(alignment: .leading, spacing: 6) {
                    Label(updates.stepTitle(phase, version: CartoucheUpdates.runningVersion), systemImage: "arrow.down.circle")
                        .font(.subheadline.weight(.semibold))
                    if phase == .preparing, let progress = updates.progress {
                        // SideStore reports its progress from another
                        // thread: read it twice a second.
                        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                            ProgressView(value: progress.fractionCompleted)
                        }
                    } else {
                        ProgressView()
                    }
                    Text(updates.stepMessage(phase))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if memory == .reinstall {
                Button {
                    updates.reinstallForMemory()
                } label: {
                    Label(CartoucheText.sideStoreMemoryButton, systemImage: "memorychip")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!updates.canReinstallForMemory || account.phase != nil)
                // Why the last reinstall did not go through.
                if updates.kind == .memory, let report = updates.problemReport {
                    Label(report.message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                    CartoucheReportButton(report: report)
                        .font(.footnote)
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private func memoryDetail(_ memory: CartoucheSideStoreMemory) -> String {
        switch memory {
        case .granted: return CartoucheText.sideStoreMemoryGranted
        case .afterSetup: return CartoucheText.sideStoreMemoryAfterSetup
        case .reinstall: return CartoucheText.sideStoreMemoryReinstall
        }
    }

    private var appleIDDetail: String {
        if liveProcessLeftOut { return CartoucheText.sideStoreNoLiveProcess }
        guard let appleID = setup.appleID else {
            // By itself, with the one SideStore keeps.
            if account.isAutomatic { return CartoucheText.signInWorking }
            return takesFromInstaller ? CartoucheText.sideStoreAppleIDHow : CartoucheText.setupAppleIDHow
        }
        // The sign-in stopped before the certificate: signing in again
        // brings it.
        if setup.signInStep == .unfinished {
            let working = account.phase == .signingIn || account.needsCode
            return working ? CartoucheText.signInWorking : CartoucheText.setupAppleIDUnfinished(appleID)
        }
        if renewals.sessionExpired, !setup.needsDevice {
            let working = account.phase == .signingIn || account.needsCode
            return working ? CartoucheText.signInWorking : CartoucheText.setupAppleIDSessionExpired(appleID)
        }
        guard setup.needsDevice else { return CartoucheText.setupAppleIDDone(appleID) }
        return account.phase == .registeringDevice ? CartoucheText.setupBannerDeviceWorking : CartoucheText.setupAppleIDDevice(appleID)
    }

    private var appleIDButton: String {
        if setup.needsDevice { return CartoucheText.signInDeviceButton }
        return setup.appleID == nil ? CartoucheText.setupSignIn : CartoucheText.signInAgain
    }

    private var certificateDetail: String {
        if setup.usesImportedSigning {
            let onIPhone = CartoucheImportedSigning.isSignedOnIPhone
            if setup.certificateRefused { return onIPhone ? CartoucheText.signingRefusedOnIPhone : CartoucheText.signingRefused }
            if !setup.hasCertificate { return onIPhone ? CartoucheText.signingHowOnIPhone : CartoucheText.signingHow }
        }
        guard setup.hasCertificate else { return CartoucheText.setupCertificateHow }
        switch setup.certificateWorks {
        case true?: return CartoucheText.setupCertificateDone
        case nil: return CartoucheText.setupCertificateChecking
        case false?: return account.isAutomatic ? CartoucheText.setupCertificateRenewing : CartoucheText.setupCertificateRefused
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(headerTitle)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
            Text(headerDetail)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 4)
    }

    private var headerTitle: String {
        if setup.needsSetup { return CartoucheText.setupIntroTitle }
        if setup.memoryLeft { return CartoucheText.sideStoreMemoryLeftTitle }
        return sessionExpired ? CartoucheText.setupSessionExpiredTitle : CartoucheText.setupAllDone
    }

    /// With the player's own certificate, Cartouche renews nothing: the
    /// certificate is the only step. Installed by the player's own
    /// SideStore, Increased Memory Limit is a fourth.
    private var headerDetail: String {
        if CartoucheImportedSigning.isSignedElsewhere {
            return CartoucheWithoutInstaller.currentLeadsWithInstaller
                ? CartoucheText.setupIntroInstallerFirst : CartoucheText.setupIntroSignedElsewhere
        }
        if sideStoreInstall {
            if setup.needsSetup { return CartoucheText.sideStoreIntro }
            if setup.memoryLeft { return CartoucheText.sideStoreMemoryLeft }
        }
        if setup.usesImportedSigning {
            return setup.needsSetup ? CartoucheText.setupIntroOwnCertificate : CartoucheText.setupAllDoneOwnCertificate
        }
        if setup.needsSetup { return CartoucheText.setupIntro }
        if sessionExpired { return CartoucheText.setupSessionExpiredDetail }
        return nightly.state.isDone ? CartoucheText.setupAllDoneDetail : CartoucheText.setupAllDoneButNightly
    }

    /// Whether the built-in SideStore renews Cartouche with the player's
    /// Apple ID: LocalDevVPN and the automation of every night serve it
    /// alone. A certificate of the player's own is never renewed here.
    private var renewsItself: Bool {
        !setup.usesImportedSigning && !CartoucheImportedSigning.isSignedElsewhere
    }

    /// Set up, once Apple has said that the session SideStore renews with
    /// has expired: the Apple ID's step is to do again, and nothing is all
    /// set until it is.
    private var sessionExpired: Bool {
        renewals.sessionExpired && renewsItself
    }

    private func step<Actions: View>(
        number: Int, done: Bool, title: String, detail: String,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(done ? Color.green : CartoucheTheme.indigo)
                if done {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.heavy))
                } else {
                    Text(String(number))
                        .font(.headline.monospacedDigit().weight(.heavy))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                actions()
            }
            // Each line of the title and of the buttons, in every language:
            // sharing the step's height out between them, SwiftUI cut a
            // button of two lines short on one, under a title of two.
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(done ? CartoucheText.setupStepDone(title) : title)
    }

    /// WireGuard's page of the App Store, and Cartouche's tunnel handed to
    /// WireGuard.
    @ViewBuilder
    private var wireGuardButtons: some View {
        Button {
            CartoucheOffer.wireGuardGet.tapped(at: .setup)
            UIApplication.shared.open(CartoucheWireGuard.appStore)
        } label: {
            Label(CartoucheText.guideWireGuardGet, systemImage: "arrow.down.app")
        }
        if CartoucheWireGuard.tunnelFile != nil {
            CartoucheTunnelShareButton(place: .setup) {
                Label(CartoucheText.guideWireGuardAdd, systemImage: "plus.app")
            }
        }
    }

    private var renewalNote: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(CartoucheText.setupVPNTitle, systemImage: "network.badge.shield.half.filled")
                .font(.headline)
            Text(CartoucheText.setupVPNHow)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if guide.tunnelApp == .wireGuard {
                // LocalDevVPN left the App Store: WireGuard, with
                // Cartouche's tunnel (CartoucheWireGuard).
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { wireGuardButtons }
                    VStack(alignment: .leading, spacing: 10) { wireGuardButtons }
                }
                .buttonStyle(.bordered)
                .onAppear { guide.noteWireGuardShown(at: .setup) }
                Text(CartoucheText.guideWireGuardSteps)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Button {
                    UIApplication.shared.open(Self.localDevVPN)
                } label: {
                    Label(CartoucheText.setupVPNOpen, systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.bordered)
                // LocalDevVPN can no longer be installed again: WireGuard,
                // should it stop working, whose tunnel, once on, Cartouche
                // goes through (CartoucheTunnelApp).
                Text(CartoucheText.setupVPNWireGuardInstead)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { wireGuardButtons }
                    VStack(alignment: .leading, spacing: 10) { wireGuardButtons }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// The banner over the games while Cartouche is not set up.
@available(iOS 17.0, *)
struct CartoucheSetupBanner: View {
    @ObservedObject private var setup = CartoucheSetup.shared
    @ObservedObject private var account = CartoucheAccount.shared

    var body: some View {
        if setup.showsBanner {
            NavigationLink {
                CartoucheSetupView()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: setup.bannerIcon)
                        .font(.title2.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(setup.bannerTitle)
                            .font(.headline)
                        Text(setup.bannerDetail(signingInAgain: account.isAutomatic,
                                                registeringDevice: account.phase == .registeringDevice))
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.headline)
                        .opacity(0.7)
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(
                    LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}

/// What the setup banners say, over the home and the games.
@available(iOS 17.0, *)
extension CartoucheSetup {
    /// Installed by the player's own SideStore and set up, without
    /// Increased Memory Limit: Cartouche installs itself again for it.
    var memoryLeft: Bool {
        CartoucheSideStoreInstall.isSideStoreInstall && CartoucheSideStoreInstall.memory == .reinstall
    }

    /// Whether the built-in SideStore renews Cartouche with the player's
    /// Apple ID: a certificate of the player's own is never renewed here.
    var renewsWithAppleID: Bool {
        !usesImportedSigning && !CartoucheImportedSigning.isSignedElsewhere
    }

    /// Set up with an Apple ID through WireGuard, whose tunnel has never
    /// worked on this copy, unless Cartouche for Mac renews it: the home
    /// brings the player back to the tunnel, which Cartouche renews and
    /// updates itself through, and its banner opens the tunnel's page
    /// (CartoucheTunnelView, decision 239). Until the first game is
    /// installed, the guide's card does, as its first step stays open.
    var tunnelLeft: Bool {
        let guide = CartoucheGuide.shared
        return !needsSetup && !memoryLeft
            && CartoucheTunnelRule.isLeft(app: guide.tunnelApp, worked: guide.tunnelWorked, appleID: renewsWithAppleID,
                                          byMac: renewedByMac)
    }

    /// Set up with an Apple ID, once the player's first game is installed,
    /// while the automation that renews Cartouche every night is still to
    /// make, and the player has not taken its banner off: the home says this
    /// last step is left, which Cartouche plays without (decision 159).
    /// After the tunnel, which the automation renews Cartouche through.
    var nightlyLeft: Bool {
        let nightly = CartoucheNightly.shared
        return !needsSetup && !memoryLeft && !tunnelLeft && renewsWithAppleID && CartoucheGuide.shared.isFinishedOnce
            && nightly.state == .toMake && !nightly.isBannerHidden
    }

    /// Whether the banners show: the setup is left, Increased Memory
    /// Limit, the tunnel, or the automation of every night.
    var showsBanner: Bool { needsSetup || memoryLeft || tunnelLeft || nightlyLeft }

    /// Whether the setup's banner goes before the offer of a saves folder
    /// (CartoucheSavesOffer): what Cartouche needs to play, to play its
    /// games whole, or to go on renewing itself, not the automation of
    /// every night, which waits for it.
    var bannerGoesFirst: Bool { needsSetup || memoryLeft || tunnelLeft }

    /// Whether the banner has a × that takes it off the home: the
    /// automation's alone, since Cartouche plays without it.
    var bannerHides: Bool { nightlyLeft }

    func hideBanner() {
        CartoucheNightly.shared.hideBanner()
    }

    var bannerIcon: String {
        if !needsSetup && memoryLeft { return "memorychip" }
        if tunnelLeft { return "network.badge.shield.half.filled" }
        if nightlyLeft { return "moon.zzz" }
        return certificateRefused ? "exclamationmark.shield.fill" : canPlay ? "arrow.triangle.2.circlepath" : "checklist"
    }

    var bannerTitle: String {
        if !needsSetup && memoryLeft { return CartoucheText.sideStoreMemoryBannerTitle }
        if tunnelLeft { return CartoucheText.guideWireGuardTitle }
        if nightlyLeft { return CartoucheText.renewEveryNight }
        if CartoucheImportedSigning.isSignedElsewhere { return CartoucheWithoutInstaller.signedElsewhereTitle }
        if CartoucheWithoutInstaller.current == .noOwnProfile { return CartoucheText.noOwnProfileTitle }
        if certificateRefused { return CartoucheText.setupBannerCertificate }
        return canPlay ? CartoucheText.setupBannerRenewal : CartoucheText.setupBannerTitle
    }

    func bannerDetail(signingInAgain: Bool, registeringDevice: Bool = false) -> String {
        if !needsSetup && memoryLeft { return CartoucheText.sideStoreMemoryBannerDetail }
        if tunnelLeft { return CartoucheText.tunnelNeverWorked }
        if nightlyLeft { return CartoucheText.setupBannerNightlyDetail }
        if CartoucheImportedSigning.isSignedElsewhere { return CartoucheText.setupBannerSignedElsewhere }
        if CartoucheWithoutInstaller.current == .noOwnProfile { return CartoucheText.setupBannerNoOwnProfile }
        if usesImportedSigning {
            if CartoucheImportedSigning.isSignedOnIPhone {
                return certificateRefused ? CartoucheText.signingRefusedOnIPhone : CartoucheText.signingHowOnIPhone
            }
            return certificateRefused ? CartoucheText.signingRefused : CartoucheText.signingHow
        }
        if certificateRefused {
            return signingInAgain ? CartoucheText.setupBannerCertificateRenewing : CartoucheText.setupBannerCertificateDetail
        }
        if signInStep == .unfinished {
            return signingInAgain ? CartoucheText.setupBannerCertificateRenewing : CartoucheText.setupBannerUnfinishedDetail
        }
        guard canPlay else { return CartoucheText.setupBannerDetail }
        guard hasPairingFile else { return CartoucheText.setupBannerRenewalDetail }
        guard needsDevice else {
            return signingInAgain ? CartoucheText.setupBannerCertificateRenewing : CartoucheText.setupBannerSignInDetail
        }
        // Signed in, with this iPhone left to register.
        return registeringDevice ? CartoucheText.setupBannerDeviceWorking : CartoucheText.setupBannerDeviceDetail
    }
}

/// What Cartouche's signature gives it, signed with the player's own
/// certificate (CartoucheOwnSignature): Increased Memory Limit, without
/// which iOS gives Cartouche about 3 GB, and the games' keychains, with how
/// a missing one comes back.
@available(iOS 17.0, *)
struct CartoucheOwnSignatureBox: View {
    let signature: CartoucheOwnSignature

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(CartoucheText.signatureCheckTitle, systemImage: "signature")
                .font(.headline)
            row(CartoucheText.imlRequirement, granted: signature.increasedMemoryLimit == .granted,
                detail: memoryDetail, warning: true)
            row(CartoucheText.signatureKeychains, granted: signature.gameKeychains == .granted,
                detail: keychainDetail, warning: false)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var memoryDetail: String? {
        switch signature.increasedMemoryLimit {
        case .granted: return nil
        case .leftOut: return CartoucheText.signatureMemoryLeftOut
        case .notInProfile: return CartoucheText.signatureMemoryNotInProfile
        }
    }

    private var keychainDetail: String? {
        switch signature.gameKeychains {
        case .granted: return CartoucheText.signatureKeychainsGranted
        case .leftOut: return CartoucheText.signatureKeychainsLeftOut
        case .notInProfile: return CartoucheText.signatureKeychainsNotInProfile
        }
    }

    /// A grant: ticked, or, missing, in orange when Cartouche needs it and
    /// in grey when the games seldom do.
    private func row(_ title: String, granted: Bool, detail: String?, warning: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title) {
                Label(granted ? CartoucheText.imlOn : CartoucheText.imlOff,
                      systemImage: granted ? "checkmark.circle.fill" : warning ? "exclamationmark.triangle.fill" : "info.circle")
                    .labelStyle(CartoucheTightLabelStyle())
                    .foregroundStyle(granted ? Color.green : warning ? Color.orange : Color.secondary)
            }
            .font(.subheadline.weight(.semibold))
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
