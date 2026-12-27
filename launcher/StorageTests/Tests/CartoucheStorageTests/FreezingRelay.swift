//
//  FreezingRelay.swift
//  CartoucheStorageTests
//
//  A way to a server of this Mac that stops carrying anything when told, and
//  closes nothing: what is left of a connection to a NAS once the NAS went
//  down, or once the iPhone changed networks. It stays open, and nothing
//  comes back on it.
//

import Foundation
import Network
@testable import CartoucheStorage

/// Carries each connection made to its port of 127.0.0.1 to the server's,
/// until it freezes. Frozen, it still takes connections, and says nothing on
/// them.
final class FreezingRelay: @unchecked Sendable {
    /// Where to connect, instead of the server's port.
    private(set) var port = 0
    private let server: NWEndpoint
    private let listener: NWListener
    /// The connections and whether it is frozen are used on this queue alone.
    private let queue = DispatchQueue(label: "Freezing relay")
    private var connections: [NWConnection] = []
    private var isFrozen = false

    /// A relay to the server that listens on PORT of this Mac.
    static func start(to port: Int) async throws -> FreezingRelay {
        let relay = try FreezingRelay(to: port)
        relay.port = try await relay.listener.listen(on: relay.queue)
        return relay
    }

    private init(to port: Int) throws {
        server = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: UInt16(port))!)
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return connection.cancel() }
            self.take(connection)
        }
    }

    /// Carries nothing more, on the connections there are and on new ones.
    func freeze() {
        queue.sync { isFrozen = true }
    }

    func stop() {
        listener.cancel()
        queue.sync {
            isFrozen = true
            for connection in connections { connection.cancel() }
            connections = []
        }
    }

    private func take(_ client: NWConnection) {
        connections.append(client)
        client.start(queue: queue)
        if isFrozen { return }
        let onward = NWConnection(to: server, using: .tcp)
        connections.append(onward)
        onward.start(queue: queue)
        carry(client, to: onward)
        carry(onward, to: client)
    }

    /// What SOURCE receives, sent to DESTINATION as it comes, until SOURCE
    /// closes.
    private func carry(_ source: NWConnection, to destination: NWConnection) {
        source.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, isComplete, error in
            guard let self, !self.isFrozen else { return }
            if error != nil { return destination.cancel() }
            destination.send(content: data, contentContext: isComplete ? .finalMessage : .defaultMessage,
                             isComplete: isComplete, completion: .contentProcessed { [weak self] _ in
                guard let self, !isComplete else { return }
                self.carry(source, to: destination)
            })
        }
    }
}

extension NWListener {
    /// Starts on QUEUE, and gives the port it listens on once it does.
    func listen(on queue: DispatchQueue) async throws -> Int {
        let once = CartoucheOnce()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.claim() { continuation.resume() }
                case let .failed(error), let .waiting(error):
                    if once.claim() { continuation.resume(throwing: error) }
                default:
                    break
                }
            }
            start(queue: queue)
        }
        guard let port = port?.rawValue else {
            cancel()
            throw POSIXError(.EADDRNOTAVAIL)
        }
        return Int(port)
    }
}
