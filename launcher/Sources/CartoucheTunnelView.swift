//
//  CartoucheTunnelView.swift
//  Cartouche
//
//  The tunnel the built-in SideStore reaches this iPhone through, on a page
//  of its own (decision 239): whether it is on, and how to set it up. The
//  home's banner opens it while WireGuard's tunnel has never worked on this
//  copy of Cartouche (CartoucheSetup.tunnelLeft): a sign-in goes through
//  without it when the Cartouche Installer has registered this iPhone, and
//  Cartouche then cannot renew itself. Through WireGuard, which Cartouche
//  cannot turn on, the page has WireGuard's step, as the guide has it;
//  through LocalDevVPN, its Connect button. It looks for the tunnel every
//  two seconds while it is down, and as Cartouche comes back from
//  WireGuard, and calls onUp once the tunnel comes up, for whoever waits
//  for it, as what could not reach this iPhone without it.
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheTunnelView: View {
    /// Called each time the tunnel comes up while the page shows.
    let onUp: (() -> Void)?

    init(onUp: (() -> Void)? = nil) {
        self.onUp = onUp
    }

    @ObservedObject private var guide = CartoucheGuide.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                state
                if !guide.vpnConnected { steps }
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(CartoucheStage(key: nil))
        .navigationTitle(CartoucheText.vpnName)
        .navigationBarTitleDisplayMode(.inline)
        // As the setup it stands in for: what is due goes, Cartouche's
        // renewal through the tunnel among it, as Cartouche comes back.
        .modifier(CartoucheSetupRefresh())
        .onAppear {
            guide.refreshVPN()
            guide.noteWireGuardShown(at: .tunnel)
        }
        // WireGuard's tunnel can come up a moment after Cartouche comes
        // back from WireGuard.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            guide.refreshVPN()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { guide.refreshVPN() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { guide.refreshVPN() }
        }
        .task(id: guide.vpnConnected) {
            while !guide.vpnConnected && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guide.refreshVPN()
            }
        }
        .onChange(of: guide.vpnConnected) { _, connected in
            if connected { onUp?() }
        }
    }

    /// Whether the tunnel is on and, off, whether it has ever worked here.
    private var state: some View {
        let connected = guide.vpnConnected
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: connected ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(connected ? Color.green : Color.orange)
                .frame(width: 34)
                .accessibilityHidden(true)
            Text(stateText)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var stateText: String {
        let wireGuard = guide.tunnelApp == .wireGuard
        if guide.vpnConnected { return wireGuard ? CartoucheText.guideWireGuardDone : CartoucheText.guideVPNDone }
        return wireGuard && !guide.tunnelWorked ? CartoucheText.tunnelNeverWorked : CartoucheText.tunnelOff
    }

    /// What turns it on: WireGuard's step, or LocalDevVPN's Connect.
    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            if guide.tunnelApp == .wireGuard {
                Text(CartoucheText.guideWireGuardHow)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { wireGuardButtons }
                    VStack(alignment: .leading, spacing: 10) { wireGuardButtons }
                }
                Text(CartoucheText.guideWireGuardSteps)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(CartoucheText.guideVPNHow)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    guide.connectVPN()
                } label: {
                    Label(CartoucheText.guideVPNConnect, systemImage: "network.badge.shield.half.filled")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// WireGuard's page of the App Store, and Cartouche's tunnel handed to
    /// WireGuard, as in the guide's step.
    @ViewBuilder
    private var wireGuardButtons: some View {
        Button {
            CartoucheOffer.wireGuardGet.tapped(at: .tunnel)
            openURL(CartoucheWireGuard.appStore)
        } label: {
            Label(CartoucheText.guideWireGuardGet, systemImage: "arrow.down.app")
        }
        .buttonStyle(.borderedProminent)
        if CartoucheWireGuard.tunnelFile != nil {
            CartoucheTunnelShareButton(place: .tunnel) {
                Label(CartoucheText.guideWireGuardAdd, systemImage: "plus.app")
            }
            .buttonStyle(.bordered)
        }
    }
}
