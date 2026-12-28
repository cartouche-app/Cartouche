//
//  A probe, not part of Cartouche: what a listener on the loopback does
//  once its socket is cut as iOS cuts a suspended app's, and what listening
//  again on the same port takes. Its lines say what happened, in seconds.
//

import Darwin
import Foundation
import Network

setvbuf(stdout, nil, _IONBF, 0)
let began = Date()
let sayLock = NSLock()
func say(_ text: String) {
    sayLock.lock()
    defer { sayLock.unlock() }
    print(String(format: "%7.3f  ", Date().timeIntervalSince(began)) + text)
}

func rest(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

typealias ShutdownSockets = @convention(c) (Int32, Int32) -> Int32
let found = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "pid_shutdown_sockets")
let shutdownSockets = found.map { unsafeBitCast($0, to: ShutdownSockets.self) }

/// What iOS asks the kernel as it suspends an app: LEVEL 2, every socket.
func cutSockets(_ level: Int32 = 2) -> String {
    guard let shutdownSockets else { return "pid_shutdown_sockets not found" }
    errno = 0
    let result = shutdownSockets(getpid(), level)
    return "pid_shutdown_sockets(level \(level)) = \(result), errno \(errno)"
}

func parameters(reuse: Bool = true) -> NWParameters {
    let tcp = NWProtocolTCP.Options()
    tcp.enableKeepalive = true
    tcp.noDelay = true
    let parameters = NWParameters(tls: nil, tcp: tcp)
    parameters.includePeerToPeer = false
    parameters.requiredInterfaceType = .loopback
    parameters.allowLocalEndpointReuse = reuse
    return parameters
}

final class Ear: @unchecked Sendable {
    let name: String
    let listener: NWListener
    let queue = DispatchQueue(label: "ear")
    private let lock = NSLock()
    private var got = 0
    private var last = "setup"
    private var kept: [NWConnection] = []

    init?(_ name: String, port: UInt16, quiet: Bool = false) {
        self.name = name
        do {
            listener = try NWListener(using: parameters(), on: NWEndpoint.Port(rawValue: port)!)
        } catch {
            say("\(name): no listener: \(error)")
            return nil
        }
        listener.stateUpdateHandler = { [weak self] state in
            self?.set("\(state)")
            if !quiet { say("\(name): state \(state)") }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { return }
            self.add(connection)
            if !quiet { say("\(name): its handler got a connection") }
            connection.stateUpdateHandler = { if !quiet { say("\(name): the connection it got: \($0)") } }
            connection.start(queue: self.queue)
            connection.receive(minimumIncompleteLength: 1, maximumLength: 100) { data, _, done, error in
                if !quiet { say("\(name): the connection it got received \(data?.count ?? 0) bytes, done \(done), error \(error.map { "\($0)" } ?? "none")") }
            }
        }
        listener.start(queue: queue)
    }

    private func set(_ state: String) { lock.lock(); last = state; lock.unlock() }
    private func add(_ connection: NWConnection) { lock.lock(); got += 1; kept.append(connection); lock.unlock() }
    var state: String { lock.lock(); defer { lock.unlock() }; return last }
    var count: Int { lock.lock(); defer { lock.unlock() }; return got }

    func wait(_ wanted: String, _ seconds: TimeInterval = 3) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !state.hasPrefix(wanted) {
            if Date() > end { return false }
            rest(0.002)
        }
        return true
    }
}

/// connect(2) to PORT, 2 seconds at most.
func dial(_ port: UInt16) -> (fd: Int32, said: String) {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    var address = sockaddr_in()
    address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    address.sin_family = sa_family_t(AF_INET)
    address.sin_port = port.bigEndian
    address.sin_addr.s_addr = inet_addr("127.0.0.1")
    _ = fcntl(fd, F_SETFL, O_NONBLOCK)
    let started = Date()
    let made = withUnsafePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
    }
    var code = made == 0 ? 0 : errno
    if code == EINPROGRESS {
        var watched = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let ready = poll(&watched, 1, 2_000)
        if ready == 0 {
            return (fd, "no answer in 2 s")
        }
        var size = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &code, &size)
    }
    let took = String(format: "%.1f ms", Date().timeIntervalSince(started) * 1_000)
    return (fd, code == 0 ? "connected in \(took)" : "refused, errno \(code) (\(String(cString: strerror(code)))) in \(took)")
}

/// What a client connected on FD reads now, without waiting.
func reads(_ fd: Int32) -> String {
    var byte: UInt8 = 0
    errno = 0
    let count = recv(fd, &byte, 1, MSG_DONTWAIT)
    return count < 0 ? "errno \(errno) (\(String(cString: strerror(errno))))" : count == 0 ? "end" : "\(count) byte"
}

/// This process's sockets listening on PORT.
func listening(_ port: UInt16) -> [Int32] {
    (0 ..< 1_024).filter { fd in
        var yes: Int32 = 0
        var size = socklen_t(MemoryLayout<Int32>.size)
        guard getsockopt(fd, SOL_SOCKET, SO_ACCEPTCONN, &yes, &size) == 0, yes != 0 else { return false }
        var storage = sockaddr_storage()
        var length = socklen_t(MemoryLayout<sockaddr_storage>.size)
        let named = withUnsafeMutablePointer(to: &storage) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        guard named == 0 else { return false }
        return withUnsafePointer(to: &storage) {
            $0.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt16(bigEndian: $0.pointee.sin_port) }
        } == port
    }
}

/// SO_ISDEFUNCT of FD.
func defunct(_ fd: Int32) -> String {
    var yes: Int32 = -1
    var size = socklen_t(MemoryLayout<Int32>.size)
    let result = getsockopt(fd, SOL_SOCKET, 0x1101, &yes, &size)
    return result == 0 ? "\(yes)" : "errno \(errno)"
}

/// The app's own knock: an NWConnection to its own port.
func knock(_ port: UInt16, _ seconds: TimeInterval = 1) {
    let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
    connection.stateUpdateHandler = { say("knock: \($0)") }
    connection.start(queue: DispatchQueue(label: "knock"))
    rest(seconds)
    connection.cancel()
    rest(0.05)
}

var port = UInt16.random(in: 50_000 ... 60_000)

func scenario(_ title: String, _ cut: (UInt16) -> String) {
    port += 1
    let port = port
    print("\n== \(title), port \(port)")
    guard let ear = Ear("first", port: port), ear.wait("ready") else { return say("not ready") }
    let link = dial(port)
    say("a link: \(link.said)")
    rest(0.2)
    say("its sockets listening on the port: \(listening(port)), defunct \(listening(port).map(defunct))")
    say(cut(port))
    rest(2)
    say("2 s later, its state is \(ear.state); listening on the port: \(listening(port)), defunct \(listening(port).map(defunct))")
    let before = ear.count
    let after = dial(port)
    say("then a client: \(after.said)")
    rest(1.5)
    say("its handler got \(ear.count - before) of it; the client reads \(reads(after.fd))")
    knock(port)
    say("its handler got \(ear.count - before) in all")
    ear.listener.cancel()
    say("cancelled: \(ear.wait("cancelled"))")
    rest(0.3)
    say("the client left waiting now reads \(reads(after.fd)); listening on the port: \(listening(port))")
    guard let second = Ear("second", port: port) else { return }
    say("the second is ready: \(second.wait("ready")), \(second.state)")
    let again = dial(port)
    rest(0.3)
    say("a client of the second: \(again.said), its handler got \(second.count)")
    second.listener.cancel()
    rest(0.2)
    [link.fd, after.fd, again.fd].forEach { close($0) }
}

scenario("cut as iOS cuts a suspended app's sockets") { _ in cutSockets(2) }
scenario("the service level") { _ in cutSockets(1) }
scenario("the listening socket disconnected") { port in
    listening(port).map { fd in
        errno = 0
        let result = disconnectx(fd, sae_associd_t(SAE_ASSOCID_ANY), sae_connid_t(SAE_CONNID_ANY))
        return "disconnectx(\(fd)) = \(result), errno \(errno)"
    }.joined(separator: "; ")
}
scenario("nothing cut") { _ in "nothing" }

print("\n== the second listening before the first is cancelled")
port += 1
if let first = Ear("first", port: port), first.wait("ready") {
    say(cutSockets(2))
    rest(0.5)
    if let second = Ear("second", port: port) {
        _ = second.wait("ready")
        let client = dial(port)
        rest(0.5)
        say("a client: \(client.said); the first got \(first.count), the second \(second.count)")
        first.listener.cancel()
        rest(0.3)
        let later = dial(port)
        rest(0.5)
        say("the first cancelled, a client: \(later.said); the first got \(first.count), the second \(second.count)")
        second.listener.cancel()
        close(client.fd)
        close(later.fd)
    }
}

print("\n== listening again on the same port at once, 30 times, a link still open each time")
port += 1
var failures: [String] = []
var links: [Int32] = []
var longest = 0.0
for turn in 0 ..< 30 {
    let started = Date()
    guard let ear = Ear("turn \(turn)", port: port, quiet: true) else { failures.append("no listener"); continue }
    if !ear.wait("ready") { failures.append("turn \(turn): \(ear.state)") }
    longest = max(longest, Date().timeIntervalSince(started))
    links.append(dial(port).fd)
    rest(0.02)
    if ear.count == 0 { failures.append("turn \(turn): its handler got nothing") }
    ear.listener.cancel()
    if !ear.wait("cancelled") { failures.append("turn \(turn): not cancelled, \(ear.state)") }
}
say("failures: \(failures.isEmpty ? "none" : failures.joined(separator: ", ")); the longest to be ready: \(String(format: "%.1f ms", longest * 1_000))")
links.forEach { close($0) }

print("\n== listening again without waiting for the first's end, 30 times")
port += 1
failures = []
for turn in 0 ..< 30 {
    guard let ear = Ear("turn \(turn)", port: port, quiet: true) else { failures.append("turn \(turn): no listener"); continue }
    if !ear.wait("ready") { failures.append("turn \(turn): \(ear.state)") }
    let client = dial(port)
    rest(0.02)
    if ear.count == 0 { failures.append("turn \(turn): its handler got nothing") }
    ear.listener.cancel()
    close(client.fd)
}
say("failures: \(failures.isEmpty ? "none" : failures.joined(separator: ", "))")
print("\nend")
