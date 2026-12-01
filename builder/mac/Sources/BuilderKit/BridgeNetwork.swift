//
//  BridgeNetwork.swift
//  Cartouche Builder
//
//  How a paired iPhone's connection reaches this Mac, which the bridge's
//  info tells the iPhone (CartoucheMacNetwork, CartoucheTransferSpeed.swift):
//  the cable; the Mac's Wi-Fi, with the band its channel is in, which
//  CoreWLAN reads without asking the player anything (only the network's
//  name needs Location Services); its Ethernet; or another way, Tailscale's
//  tunnel or a VPN's. A Mac on its 2.4 GHz Wi-Fi sends a game three to ten
//  times slower than on 5 GHz: the install's screen on the iPhone and the
//  iPhone page here say so (decision 151).
//
//  The way this Mac reaches a server of the player's, a NAS, tells too
//  whether it reads a game there for an iPhone plugged into it (route,
//  BridgeRelay.swift): on its Ethernet only.
//
//  Never the network's name nor an address.
//

import CartoucheCore
import Foundation
import Network
#if canImport(CoreWLAN)
import CoreWLAN
#endif

enum BridgeNetwork {
    /// How the network connection CONNECTION reaches this Mac now; nil
    /// before it is ready. BAND: the band of the Wi-Fi interface it names,
    /// CoreWLAN's on the Mac.
    static func of(_ connection: NWConnection,
                   band: (String) -> String? = BridgeNetwork.wifiBand) -> CartoucheMacNetwork? {
        guard let path = connection.currentPath else { return nil }
        let interface = path.availableInterfaces.first
        return network(type: interface?.type, name: interface?.name, band: band)
    }

    /// How this Mac reaches HOST at PORT now, as a connection to it goes:
    /// its Ethernet, its Wi-Fi with the band, or another way; nil when
    /// nothing answers there within PATIENCE, in seconds. The connection
    /// closes as soon as it is open, before a word is said on it.
    static func route(to host: String, port: Int, patience: TimeInterval) async -> CartoucheMacNetwork? {
        let host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty, (1 ... 65535).contains(port), let port = NWEndpoint.Port(rawValue: UInt16(port)) else { return nil }
        let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
        let queue = DispatchQueue(label: "io.github.clabeuhtegrite.cartouche-builder.route")
        let once = Flag()
        return await withCheckedContinuation { (continuation: CheckedContinuation<CartoucheMacNetwork?, Never>) in
            // Answers once, whichever comes first, then closes the
            // connection: on QUEUE alone, the connection's and the timer's.
            let end: @Sendable (CartoucheMacNetwork?) -> Void = { network in
                guard !once.isSet else { return }
                once.set()
                connection.cancel()
                continuation.resume(returning: network)
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready: end(BridgeNetwork.of(connection))
                case .failed, .waiting, .cancelled: end(nil)
                default: break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + patience) { end(nil) }
        }
    }

    /// The network of a connection through an interface of TYPE named
    /// NAME: Tailscale's tunnel, a utun, is "other", whatever it rides on.
    static func network(type: NWInterface.InterfaceType?, name: String?,
                        band: (String) -> String?) -> CartoucheMacNetwork {
        switch type {
        case .wifi:
            return CartoucheMacNetwork(medium: CartoucheMacNetwork.wifi, band: name.flatMap(band))
        case .wiredEthernet:
            return CartoucheMacNetwork(medium: CartoucheMacNetwork.ethernet)
        default:
            return CartoucheMacNetwork(medium: CartoucheMacNetwork.other)
        }
    }

    /// The band of the Wi-Fi interface NAME's channel now, "2.4", "5" or
    /// "6"; nil when CoreWLAN does not say.
    static func wifiBand(of name: String) -> String? {
        #if canImport(CoreWLAN)
        guard let channel = CWWiFiClient.shared().interface(withName: name)?.wlanChannel() else { return nil }
        return CartoucheMacNetwork.band(ofChannelBand: channel.channelBand.rawValue)
        #else
        return nil
        #endif
    }
}

/// What the iPhone page says of a game an iPhone reads now: how fast and
/// how, and, when it is slow or the Mac on its 2.4 GHz Wi-Fi, what would
/// go faster, as the install's screen says it on the iPhone
/// (CartoucheTransferAdvice).
public struct BridgeSendingWords: Equatable {
    /// "Sending a game: 3.1 MB/s, on this Mac's 2.4 GHz Wi-Fi".
    public let line: String
    public let advice: String?

    public init(_ sending: BridgeSending, slow: Bool) {
        let network = sending.network
        var way: String?
        switch network?.medium ?? "" {
        case CartoucheMacNetwork.cable:
            way = tr("common.byCable", "by cable")
        case CartoucheMacNetwork.wifi:
            if let band = network?.band {
                let shown = L10n.decimalComma ? band.replacingOccurrences(of: ".", with: ",") : band
                way = trf("bridgeNetwork.onThisMacsGhzWi", "on this Mac’s %@\u{00A0}GHz Wi-Fi", "\(shown)")
            } else {
                way = tr("bridgeNetwork.onThisMacsWiFi", "on this Mac’s Wi-Fi")
            }
        case CartoucheMacNetwork.ethernet:
            way = tr("bridgeNetwork.onThisMacsEthernet", "on this Mac’s Ethernet")
        case CartoucheMacNetwork.other:
            way = tr("bridgeNetwork.throughTailscaleOrAVpn", "through Tailscale or a VPN")
        default:
            way = nil
        }
        var line = tr("bridgeNetwork.sendingAGame", "Sending a game")
        if let speed = sending.speed { line += tr("bridgeNetwork.text", ": ") + Format.speed(speed) }
        if let way { line += ", " + way }
        self.line = line

        let travel: CartoucheTransferWay
        switch network?.medium ?? "" {
        case CartoucheMacNetwork.cable: travel = .cable
        case CartoucheMacNetwork.other: travel = .tailnet
        default: travel = .network(mac: network)
        }
        switch CartoucheTransferAdvice.of(way: travel, local: true, slow: slow) {
        case .macOnSlowBand?:
            advice = tr("bridgeNetwork.thisMacIsOnIts", "This Mac is on its 2.4\u{00A0}GHz Wi-Fi, the slowest: a cable between the iPhone and this Mac, or the 5\u{00A0}GHz Wi-Fi, would be much faster.")
        case .slowToMac?, .slowNetwork?:
            advice = tr("bridgeNetwork.itIsSlowACable", "It is slow: a cable between the iPhone and this Mac, or a 5\u{00A0}GHz Wi-Fi for both, would be much faster.")
        case .slowTailnet?:
            advice = tr("bridgeNetwork.itIsSlowThroughTailscale", "It is slow: through Tailscale, the game goes over the internet. At home, on the same Wi-Fi or by cable, it would be much faster.")
        case nil:
            advice = nil
        }
    }
}
