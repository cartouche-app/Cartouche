//
//  CartoucheUpdateWait.swift
//  CartoucheCore
//
//  What an update of Cartouche that failed waits for, to start again by
//  itself (decision 240), apart from the update itself
//  (CartoucheUpdates.swift), so that it can be tested.
//
//  The built-in SideStore reaches this iPhone through a tunnel, WireGuard's
//  or LocalDevVPN's, which Cartouche connects by itself only for
//  LocalDevVPN. From December 10 to 19, the updates of 14 copies stopped
//  17 times because that tunnel was down as SideStore looked for this
//  iPhone (noVPN, or noDevice with the tunnel down), and their card said
//  what to do, then Done: the player had to start the update again from
//  the System page, or wait for the console to offer it again. Now the
//  card leads to the tunnel's page (CartoucheTunnelView, decision 239),
//  and Cartouche starts the update again by itself as soon as the tunnel
//  is up: once, so that an update that fails again for another reason
//  never starts over and over.
//

import Foundation

/// What an update that failed waits for, to start again by itself.
enum CartoucheUpdateWait: String, Equatable, Sendable {
    /// The tunnel the built-in SideStore reaches this iPhone through, which
    /// was down as the update failed.
    case tunnel

    /// What FAILURE leaves the update waiting for: the tunnel, when the
    /// built-in SideStore did not reach this iPhone and Cartouche saw the
    /// tunnel down as it failed (`vpn`). Nil for any other failure, for one
    /// that does not say whether the tunnel was up, and for an update that
    /// Cartouche started again by itself (AUTOMATIC): it starts again once
    /// at most.
    static func of(_ failure: CartoucheFailure, automatic: Bool) -> CartoucheUpdateWait? {
        guard !automatic, failure.details["vpn"] == .flag(false) else { return nil }
        switch CartoucheSignInMessage.deviceTrouble(in: failure) {
        // SideStore found no tunnel, or this iPhone did not answer with the
        // tunnel down; noAnswer with the tunnel up waits for nothing that
        // Cartouche can see come back.
        case .vpn?, .noAnswer?: return .tunnel
        // Wi-Fi, which the tunnel needs, and the pairing file, which only
        // the computer puts back.
        case .wifi?, .pairing?, .pairingRefused?, .olderPairing?, nil: return nil
        }
    }

    /// Whether the update that waits for this starts again now: what it
    /// waited for is back, TUNNEL UP, with Cartouche IN FRONT, as iOS
    /// installs the new version once Cartouche has left the screen.
    func startsAgain(tunnelUp: Bool, inFront: Bool) -> Bool {
        guard inFront else { return false }
        switch self {
        case .tunnel: return tunnelUp
        }
    }

    /// The field an update's error sends it in, and the one that says that
    /// Cartouche started the update again by itself, with that error or
    /// with the next version's `app.updated` (telemetry/README.md).
    static let field = "waits"
    static let automaticField = "automatic"
}
