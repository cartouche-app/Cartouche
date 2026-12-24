//
//  CartoucheWithoutInstallerView.swift
//  Cartouche
//
//  The pieces of the first step of a copy that a signing app signed,
//  without the Cartouche Installer (CartoucheWithoutInstaller.swift,
//  decision 183), which the guide and the setup each show in their own
//  look: the IPA for the player's own certificate, step by step, for the
//  IPA for an Apple ID, after the Cartouche Installer, which leads
//  (decision 241), and for the same IPA installed without its profile, to
//  sign again with it (decision 236); and what to do without a .p12, which
//  a tap on I have no .p12 file opens in place, with the Cartouche
//  Installer's page. Each button tells the game measurements it was
//  tapped, and the step, once for each copy, that it came on screen.
//

import SwiftUI

extension CartoucheWithoutInstaller {
    /// This copy's, as it reads itself now: nil once set up, or for a copy
    /// the Cartouche Installer, the built-in SideStore or the player's own
    /// SideStore installed. Its profile reads as its signature does, which
    /// app.opened measures (ownProfile).
    @MainActor
    static var current: CartoucheWithoutInstaller? {
        CartoucheWithoutInstaller(mode: CartoucheImportedSigning.mode,
                                  hasAppGroup: LCSharedUtils.appGroupPath() != nil,
                                  hasCertificate: CartoucheSetup.shared.hasCertificate,
                                  readsOwnProfile: CartoucheOwnSignature.current != nil)
    }

    /// Whether this copy's step leads with the Cartouche Installer, by the
    /// store that installed it (decision 241).
    @MainActor
    static var currentLeadsWithInstaller: Bool {
        current?.leadsWithInstaller(installedBy: CartoucheSideStoreInstall.installer) == true
    }

    /// What the step of a copy signed elsewhere is called, in the guide, on
    /// its card, in the setup and on the home's banner: the Cartouche
    /// Installer where it leads, else the IPA for the player's own
    /// certificate.
    @MainActor
    static var signedElsewhereTitle: String {
        currentLeadsWithInstaller ? CartoucheText.installerFirstTitle : CartoucheText.signedElsewhereTitle
    }

    /// The step came on screen at PLACE: the game measurements hear it the
    /// first time on this copy of Cartouche, wherever it was.
    @MainActor
    func noteShown(at place: CartoucheOffer.Place, defaults: UserDefaults = .standard) {
        let key = Self.shownKey(offer)
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        CartoucheReports.note("First step without the Cartouche Installer shown: \(rawValue)")
        if #available(iOS 17.0, *) {
            CartoucheTelemetry.shared.event(CartoucheOffer.shownEvent, fields: offer.fields(at: place))
        }
    }
}

/// The IPA for the player's own certificate, step by step, for the IPA for
/// an Apple ID that a signing app signed: download it, sign it with the
/// same certificate and install it over this one, then import that
/// certificate here. For the same IPA installed without its profile, it is
/// signed again with that profile.
@available(iOS 17.0, *)
struct CartoucheOwnCertificateSteps: View {
    let version: String
    /// The guide's look, on its stage; the setup's otherwise.
    let onStage: Bool
    /// Signed again with its profile, which the signing app left out
    /// (decision 236).
    var withProfile = false

    var body: some View {
        let lines = [CartoucheText.withoutInstallerDownload(version),
                     withProfile ? CartoucheText.withoutInstallerSignWithProfile : CartoucheText.withoutInstallerSign,
                     CartoucheText.withoutInstallerImport]
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "\(index + 1).")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(onStage ? Color.white : Color.primary)
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(onStage ? CartoucheTheme.secondaryText : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// I have no .p12 file, under the step's first button: a tap opens, in
/// its place, what a .p12 is and, for a player whose signing app signed
/// with a certificate of its own, the Cartouche Installer's page.
@available(iOS 17.0, *)
struct CartoucheNoP12: View {
    let place: CartoucheOffer.Place
    /// The guide's look, on its stage; the setup's otherwise.
    let onStage: Bool
    /// Whether it has a button to the Installer's page: not under a step
    /// that leads with one already (decision 241).
    var offersInstaller = true

    /// Whether it opens already open: the launcher's gallery
    /// (launcher/Gallery, work no-p12).
    #if CARTOUCHE_GALLERY
    static var opensOpen = false
    #else
    static let opensOpen = false
    #endif

    @State private var isOpen = CartoucheNoP12.opensOpen
    @Environment(\.openURL) private var openURL

    var body: some View {
        if isOpen {
            VStack(alignment: .leading, spacing: 10) {
                Label(CartoucheText.withoutInstallerNoP12, systemImage: "questionmark.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(onStage ? Color.white : Color.primary)
                Text(CartoucheText.withoutInstallerNoP12How)
                    .font(.subheadline)
                    .foregroundStyle(onStage ? CartoucheTheme.secondaryText : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if offersInstaller {
                    button(CartoucheText.withoutInstallerGetInstaller, systemImage: "laptopcomputer.and.arrow.down") {
                        CartoucheOffer.getInstaller.tapped(at: place)
                        openURL(CartoucheWithoutInstaller.installerPage)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(onStage ? Color.white.opacity(0.06) : Color(uiColor: .tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .contain)
        } else {
            button(CartoucheText.withoutInstallerNoP12, systemImage: "questionmark.circle") {
                CartoucheOffer.noP12.tapped(at: place)
                withAnimation(.easeInOut(duration: 0.2)) { isOpen = true }
            }
        }
    }

    /// A secondary button, as the guide's or the setup's others are.
    @ViewBuilder
    private func button(_ title: String, systemImage: String, perform: @escaping () -> Void) -> some View {
        if onStage {
            Button(action: perform) {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                    .padding(.horizontal, 6)
                    .frame(minHeight: 30)
            }
            .controlSize(.large)
            .cartoucheSecondaryButton()
        } else {
            Button(action: perform) {
                Label(title, systemImage: systemImage)
            }
            .buttonStyle(.bordered)
        }
    }
}
