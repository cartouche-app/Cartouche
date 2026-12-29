//
//  CartoucheCableListener.swift
//  Cartouche
//
//  Cartouche's ear on the cable: it listens on the iPhone's own loopback,
//  where Cartouche Builder reaches it through usbmuxd once the iPhone is
//  plugged into the Mac, and nothing from a network arrives
//  (CartoucheBridgeCable.swift). Each connection the Mac opens goes to the
//  cable's links (CartoucheCableLinks). Listening needs no permission of
//  iOS: the loopback is not the local network.
//
//  It starts with Cartouche's screens, and is checked each time Cartouche
//  comes to the front: iOS cuts the sockets of an app it suspends, the one
//  Cartouche listens on among them, and Network.framework goes on saying
//  that its listener is ready, while every connection is refused (decision
//  258). So Cartouche opens a connection to its own port, and listens again
//  when nothing reaches it. When a Mac is linked, the servers in use that
//  were found offline are tried again: plugging the cable in changes
//  nothing of the network the iPhone watches.
//

import Foundation
import Network
#if os(iOS)
import UIKit
#endif

final class CartoucheCableListener: @unchecked Sendable {
    static let shared = CartoucheCableListener()

    private let port: UInt16
    private let links: CartoucheCableLinks
    private let queue = DispatchQueue(label: "Cartouche cable")
    private let lock = NSLock()
    private var listener: NWListener?
    /// Whether the listener said that it listens.
    private var ready = false
    /// Whether it should listen: from start until stop.
    private var wanted = false
    /// Whether it is about to listen again (listenLater).
    private var later = false
    /// What to call with each connection that reaches the listener, while
    /// Cartouche tries its own port (hears).
    private var reached: (@Sendable () -> Void)?
    /// One start at a time: the root view asks for one as it shows and one
    /// as Cartouche comes to the front, both at once at launch.
    private let gate = CartoucheBridgeGate()
    private var watching: NSObjectProtocol?

    /// How long it waits before it listens again once its listener failed,
    /// in seconds.
    static let retry: TimeInterval = 2
    /// How long a listener has to say that it listens, in seconds.
    static let patience: TimeInterval = 3
    /// How long a connection to Cartouche's own port has to reach the
    /// listener, in seconds: a thousandth of one when nothing cut it.
    static let hearing: TimeInterval = 1

    /// The tests listen on a port of their own, with links of their own.
    init(port: UInt16 = CartoucheBridgeCable.port, links: CartoucheCableLinks = .shared) {
        self.port = port
        self.links = links
    }

    /// Whether it listens now, as far as its listener says.
    var isListening: Bool { locked { listener != nil && ready } }

    /// Listens from now on; when it does already, makes sure that what the
    /// cable brings still reaches it, and listens again otherwise. Waits
    /// until it listens, or could not.
    @discardableResult
    func start() async -> Bool {
        locked { wanted = true }
        // A Mac plugged in may link only now.
        links.expect()
        return await listenUnlessItDoes()
    }

    private func listenUnlessItDoes() async -> Bool {
        await gate.enter()
        var listens = false
        if let current = locked({ listener }) {
            listens = await hears()
            if !listens { await end(current) }
        }
        if !listens, isWanted {
            listens = await listen()
        }
        await gate.leave()
        return listens
    }

    /// The loopback alone: the Mac's connections come out of usbmuxd there,
    /// and nothing of the Wi-Fi reaches it.
    private static func parameters() -> NWParameters {
        let parameters = CartoucheBridgeConnection.parameters()
        parameters.requiredInterfaceType = .loopback
        return parameters
    }

    /// Whether a connection to its port still reaches the listener, one
    /// Cartouche opens to itself. That it opens is not enough: the system
    /// may go on taking connections for a socket it cut, which then wait
    /// for ever.
    private func hears() async -> Bool {
        guard let port = NWEndpoint.Port(rawValue: port) else { return false }
        let own = CartoucheBridgeConnection(NWConnection(host: "127.0.0.1", port: port, using: Self.parameters()))
        let once = CartoucheBridgeOnce()
        let heard = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let tell: @Sendable (Bool) -> Void = { if once.claim() { continuation.resume(returning: $0) } }
            locked { reached = { tell(true) } }
            Task {
                do {
                    try await own.start(timeout: Self.hearing)
                } catch {
                    tell(false)
                }
            }
            queue.asyncAfter(deadline: .now() + Self.hearing) { tell(false) }
        }
        locked { reached = nil }
        own.close()
        return heard
    }

    /// Ends LISTENER, which hears nothing, and waits until it let its port
    /// go, for the next one. What it left waiting goes with it: a Mac that
    /// took itself for linked links again.
    private func end(_ listener: NWListener) async {
        forget(listener, cut: true)
        let once = CartoucheBridgeOnce()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            listener.stateUpdateHandler = { state in
                if case .cancelled = state, once.claim() { continuation.resume() }
            }
            listener.cancel()
            queue.asyncAfter(deadline: .now() + Self.hearing) {
                if once.claim() { continuation.resume() }
            }
        }
    }

    /// Makes a listener, and waits until it listens, or could not.
    private func listen() async -> Bool {
        let parameters = Self.parameters()
        parameters.allowLocalEndpointReuse = true
        guard let port = NWEndpoint.Port(rawValue: port), let made = try? NWListener(using: parameters, on: port) else {
            links.listening(false)
            return false
        }
        made.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            self.locked { self.reached }?()
            let transport = CartoucheBridgeConnection(connection, queue: self.queue)
            Task {
                do {
                    try await transport.start(timeout: CartoucheBridgeCable.helloPatience)
                } catch {
                    transport.close()
                    return
                }
                await self.links.take(transport)
            }
        }
        locked {
            listener = made
            ready = false
        }
        let once = CartoucheBridgeOnce()
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let tell: @Sendable (Bool) -> Void = { if once.claim() { continuation.resume(returning: $0) } }
            made.stateUpdateHandler = { [weak self, weak made] state in
                switch state {
                case .ready:
                    self?.hold(made)
                    tell(true)
                case .waiting:
                    // No port yet, and perhaps none later: looked at again
                    // in a moment, as a listener iOS cut.
                    self?.listenLater()
                    tell(false)
                case .failed:
                    // Taken by another app, or closed by iOS while Cartouche
                    // was away, even once it is back: listens again a moment
                    // later, until stopped.
                    made?.cancel()
                    self?.forget(made, cut: true)
                    self?.listenLater()
                    tell(false)
                case .cancelled:
                    self?.forget(made)
                    tell(false)
                default:
                    break
                }
            }
            made.start(queue: queue)
            queue.asyncAfter(deadline: .now() + Self.patience) { [weak self] in
                guard once.claim() else { return }
                self?.listenLater()
                continuation.resume(returning: false)
            }
        }
    }

    /// LISTENER listens.
    private func hold(_ listener: NWListener?) {
        let current = locked { () -> Bool in
            guard let listener, self.listener === listener else { return false }
            ready = true
            return true
        }
        if current { links.listening(true) }
    }

    /// LISTENER listens no more: iOS CUT it, or Cartouche ends it.
    private func forget(_ listener: NWListener?, cut: Bool = false) {
        let was = locked { () -> (current: Bool, ready: Bool) in
            guard let listener, self.listener === listener else { return (false, false) }
            defer { ready = false }
            self.listener = nil
            return (true, ready)
        }
        if was.current { links.listening(false) }
        // One that never listened was not cut.
        if cut, was.ready { links.wasCut() }
    }

    /// Listens again a moment later, unless it does by then or is stopped.
    private func listenLater() {
        let first = locked { () -> Bool in
            defer { later = true }
            return !later
        }
        guard first else { return }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.retry * 1_000_000_000))
            guard let self else { return }
            self.locked { self.later = false }
            guard self.isWanted else { return }
            _ = await self.listenUnlessItDoes()
        }
    }

    /// BODY under the lock, from synchronous code: an NSLock is not to be
    /// held across a suspension.
    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    func stop() {
        let current = locked { () -> NWListener? in
            wanted = false
            return listener
        }
        forget(current)
        current?.cancel()
    }

    private var isWanted: Bool { locked { wanted } }
}

#if os(iOS)
extension CartoucheCableListener {
    /// Whether this iPhone is on power, charging or full, as one plugged
    /// into a Mac is; nil when iOS does not say. A game of the player's Mac
    /// that came on the Wi-Fi on power is the one to look into.
    @MainActor
    static var isOnPower: Bool? {
        let device = UIDevice.current
        if !device.isBatteryMonitoringEnabled { device.isBatteryMonitoringEnabled = true }
        switch device.batteryState {
        case .charging, .full: return true
        case .unplugged: return false
        default: return nil
        }
    }

    /// Where the cable stands, for a report: "a Mac linked, on power".
    @MainActor
    static var summary: String {
        [CartoucheCableLinks.shared.summary(), isOnPower.map { $0 ? "on power" : "not on power" }].compactMap { $0 }.joined(separator: ", ")
    }

    /// An install's connection to the player's Mac is made, through the
    /// cable, or not and why, MISSED: a line of the journal, and what
    /// game.installed says of it, `cable`, the reason, with whether the
    /// iPhone was on power then (`onPower`), `cableCut`, how many times iOS
    /// had cut the cable since Cartouche opened, and `cableLate`, LATE, how
    /// many times the install MOVED to the cable from the network, as now.
    @MainActor
    static func noteInstall(missed: CartoucheCableMiss?, moved: Bool, late: Int) -> [String: CartoucheTelemetryValue] {
        let cuts = CartoucheCableLinks.shared.cuts
        var fields: [String: CartoucheTelemetryValue] = [:]
        if cuts > 0 { fields["cableCut"] = .number(Double(cuts)) }
        if late > 0 { fields["cableLate"] = .number(Double(late)) }
        guard let missed else {
            CartoucheReports.note(moved ? "Install: a Mac linked, the game goes on through the cable"
                                      : "Install: from the Mac, through the cable", own: true)
            return fields
        }
        fields["cable"] = .text(missed.rawValue)
        if let isOnPower { fields["onPower"] = .flag(isOnPower) }
        CartoucheReports.note("Install: from the Mac, not through the cable (\(missed.rawValue)): \(summary)", own: true)
        return fields
    }

    /// Listens, and from the first call on, tries the servers in use found
    /// offline again each time a Mac is linked.
    @MainActor
    func startWithApp() {
        if watching == nil {
            // iOS says it once asked to watch it.
            _ = Self.isOnPower
            let links = self.links
            watching = NotificationCenter.default.addObserver(forName: CartoucheCableLinks.changed, object: links, queue: .main) { _ in
                Task { @MainActor in
                    let linked = Set(links.macs.map(\.id))
                    let reach = CartoucheStorageReach.shared
                    for server in reach.offlineInUse where server.kind == .mac && linked.contains(server.macID ?? "") {
                        _ = await reach.tryAgain(server)
                    }
                }
            }
        }
        let cuts = links.cuts
        Task { @MainActor in
            await start()
            if links.cuts > cuts {
                CartoucheReports.note("Cable: iOS had cut it while Cartouche was away, Cartouche listens again", own: true)
            }
        }
    }
}
#endif
