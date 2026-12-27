//
//  CartoucheSourceAddressesTests.swift
//  CartoucheCoreTests
//
//  The two addresses of the source Cartouche's updates come from, and when
//  the second is asked (Sources/CartoucheSourceAddresses.swift, decision
//  253).
//

import XCTest
@testable import CartoucheCore

final class CartoucheSourceAddressesTests: XCTestCase {
    private let first = URL(string: "https://github.example/sidestore-source.json")!
    private let second = URL(string: "https://source.example/updates.json")!
    private var both: CartoucheSourceAddresses { CartoucheSourceAddresses(first: first, second: second) }

    /// The two servers: what each of them does, and what they were asked.
    private actor Servers {
        private(set) var asked: [URL] = []
        private(set) var patience: [TimeInterval] = []
        private let answers: [URL: Result<String, Error>]

        init(_ answers: [URL: Result<String, Error>]) {
            self.answers = answers
        }

        func ask(_ url: URL, _ patience: TimeInterval) throws -> String {
            asked.append(url)
            self.patience.append(patience)
            return try XCTUnwrap(answers[url], "an address nobody gave").get()
        }
    }

    /// An error of Cartouche's own, as CartoucheUpdateError is for an HTTP
    /// status.
    private struct StatusError: LocalizedError, CartoucheExplainedError {
        let status: Int
        var errorDescription: String? { "its source answered with error \(status)." }
        var failure: CartoucheFailure? {
            CartoucheFailure(.serverStatus, stage: "source", details: ["http": .number(Double(status))])
        }
    }

    private func network(_ code: Int) -> Error { NSError(domain: NSURLErrorDomain, code: code) }

    // MARK: The addresses

    func testTheAppsInfoPlistGivesThem() throws {
        let given: [String: Any] = ["CartoucheSourceURL": first.absoluteString, "CartoucheSecondSourceURL": second.absoluteString]
        XCTAssertEqual(CartoucheSourceAddresses(info: given), both)
        // A build without a second one, or with one that is not https.
        XCTAssertEqual(CartoucheSourceAddresses(info: ["CartoucheSourceURL": first.absoluteString]), CartoucheSourceAddresses(first: first))
        XCTAssertEqual(CartoucheSourceAddresses(info: given.merging(["CartoucheSecondSourceURL": "http://source.example/updates.json"]) { $1 }),
                       CartoucheSourceAddresses(first: first))
        // Without the first, no source to read.
        XCTAssertNil(CartoucheSourceAddresses(info: ["CartoucheSecondSourceURL": second.absoluteString]))
        XCTAssertNil(CartoucheSourceAddresses(info: given.merging(["CartoucheSourceURL": "http://github.example/x.json"]) { $1 }))
        XCTAssertNil(CartoucheSourceAddresses(info: nil))
    }

    // MARK: Reading

    /// The first gives the source: the second is not asked.
    func testTheFirstIsEnoughWhenItAnswers() async throws {
        let servers = Servers([first: .success("list"), second: .success("other")])
        let reading = try await both.read { try await servers.ask($0, $1) }
        XCTAssertEqual(reading.value, "list")
        XCTAssertEqual(reading.place, .first)
        XCTAssertNil(reading.refusal)
        let asked = await servers.asked
        XCTAssertEqual(asked, [first])
    }

    /// What the copies on iPhones in Chinese got from the first, a time out,
    /// a broken TLS, no such host, a broken connection, and what else is not
    /// the source: the second gives it, and the reading says why the first
    /// did not.
    func testTheSecondGivesWhatTheFirstDoesNot() async throws {
        let refusals: [Error] = [network(NSURLErrorTimedOut), network(NSURLErrorSecureConnectionFailed), network(NSURLErrorBadURL),
                                 network(NSURLErrorCannotFindHost), network(NSURLErrorCannotConnectToHost),
                                 network(NSURLErrorNetworkConnectionLost), StatusError(status: 503), StatusError(status: 404),
                                 DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "a page"))]
        for refusal in refusals {
            let servers = Servers([first: .failure(refusal), second: .success("list")])
            let reading = try await both.read { try await servers.ask($0, $1) }
            XCTAssertEqual(reading.value, "list", "\(refusal)")
            XCTAssertEqual(reading.place, .second, "\(refusal)")
            XCTAssertEqual(try XCTUnwrap(reading.refusal) as NSError, refusal as NSError)
            let asked = await servers.asked
            XCTAssertEqual(asked, [first, second], "\(refusal)")
            // The player waits less for the first, as another follows.
            let patience = await servers.patience
            XCTAssertEqual(patience, [CartoucheSourceAddresses.patience, CartoucheSourceAddresses.lastPatience])
            XCTAssertLessThan(patience[0], patience[1])
        }
    }

    /// An iPhone without any connection, or a reading cancelled: another
    /// address would change nothing, and none is asked.
    func testNothingElseIsAskedWithoutAConnection() async {
        for own in [network(NSURLErrorNotConnectedToInternet), network(NSURLErrorInternationalRoamingOff), network(NSURLErrorDataNotAllowed),
                    network(NSURLErrorCallIsActive), network(NSURLErrorCancelled), CancellationError()] {
            let servers = Servers([first: .failure(own), second: .success("list")])
            do {
                _ = try await both.read { try await servers.ask($0, $1) }
                XCTFail("read without a connection: \(own)")
            } catch {
                XCTAssertEqual(error as NSError, own as NSError)
            }
            let asked = await servers.asked
            XCTAssertEqual(asked, [first], "\(own)")
        }
    }

    /// The second gave it the last time: it is asked first, without waiting
    /// for the first again, and the first when it no longer does.
    func testTheOneThatAnsweredIsAskedFirst() async throws {
        let open = Servers([first: .failure(network(NSURLErrorTimedOut)), second: .success("list")])
        let again = try await both.read(startingAt: .second) { try await open.ask($0, $1) }
        XCTAssertEqual(again.place, .second)
        XCTAssertNil(again.refusal, "the first was not asked")
        var asked = await open.asked
        XCTAssertEqual(asked, [second])

        let closed = Servers([first: .success("list"), second: .failure(StatusError(status: 502))])
        let back = try await both.read(startingAt: .second) { try await closed.ask($0, $1) }
        XCTAssertEqual(back.value, "list")
        XCTAssertEqual(back.place, .first)
        asked = await closed.asked
        XCTAssertEqual(asked, [second, first])
    }

    /// A build without a second address waits for its only one as long as
    /// Cartouche did before it had two, and gives its error as it is.
    func testABuildWithoutASecondReadsTheFirstAlone() async {
        let alone = CartoucheSourceAddresses(first: first)
        let servers = Servers([first: .failure(network(NSURLErrorTimedOut))])
        do {
            _ = try await alone.read(startingAt: .second) { try await servers.ask($0, $1) }
            XCTFail("read from an address that does not answer")
        } catch {
            XCTAssertEqual((error as NSError).code, NSURLErrorTimedOut)
        }
        let asked = await servers.asked
        XCTAssertEqual(asked, [first])
        let patience = await servers.patience
        XCTAssertEqual(patience, [30])
    }

    // MARK: When neither answers

    /// The player and the report are told what the first gave, whichever was
    /// asked first, and the measurements why the second failed too.
    func testNeitherAnswering() async throws {
        for place in [CartoucheSourceAddresses.Place.first, .second] {
            let servers = Servers([first: .failure(network(NSURLErrorTimedOut)), second: .failure(StatusError(status: 502))])
            do {
                _ = try await both.read(startingAt: place) { try await servers.ask($0, $1) }
                XCTFail("read from addresses that do not answer")
            } catch {
                XCTAssertEqual(CartoucheSourceAddresses.told(error) as NSError, network(NSURLErrorTimedOut) as NSError)
                let failure = CartoucheSourceAddresses.failure(error, fraction: 0, seconds: 40)
                XCTAssertEqual(failure, CartoucheFailure(.network, stage: "source", fraction: 0, seconds: 40,
                                                         codes: "NSURLErrorDomain -1001",
                                                         details: ["second": .text("serverStatus"), "secondCode": .number(502)]))
            }
            let asked = await servers.asked
            XCTAssertEqual(asked.count, 2)
        }
        // An error of iOS's at the second, by its code.
        let failure = CartoucheSourceAddresses.failure(CartoucheSourceAddresses.Failure(first: StatusError(status: 429),
                                                                                        second: network(NSURLErrorNetworkConnectionLost)))
        XCTAssertEqual(failure.cause, .serverStatus)
        XCTAssertEqual(failure.details, ["http": .number(429), "second": .text("network"), "secondCode": .number(-1005)])
    }

    /// The connection lost while the second is asked: that is what stopped
    /// the reading.
    func testAConnectionLostOnTheWay() async {
        let servers = Servers([first: .failure(network(NSURLErrorTimedOut)), second: .failure(network(NSURLErrorNotConnectedToInternet))])
        do {
            _ = try await both.read { try await servers.ask($0, $1) }
            XCTFail("read without a connection")
        } catch {
            XCTAssertEqual((error as NSError).code, NSURLErrorNotConnectedToInternet)
            XCTAssertEqual(CartoucheSourceAddresses.failure(error).cause, .offline)
        }
    }

    // MARK: The IPAs

    /// The IPA for the player's own certificate, which their browser
    /// downloads, at the second address: as source/worker.js serves the
    /// releases, under either repository's address.
    func testAnIPAAtTheSecondAddress() throws {
        let owned = try XCTUnwrap(CartoucheRelease.ownCertificateIPA(version: "0.26.0"))
        XCTAssertEqual(both.atSecond(owned)?.absoluteString, "https://source.example/releases/v0.26.0/Cartouche-0.26.0-Own-Certificate.ipa")
        // The name its signature signs stays the last part of the address
        // (CartoucheRelease.signatureCheck).
        XCTAssertEqual(both.atSecond(owned)?.lastPathComponent, CartoucheRelease.ipaName(version: "0.26.0", for: .ownCertificate))
        XCTAssertNil(CartoucheSourceAddresses(first: first).atSecond(owned))
        for other in ["https://github.example/a/b/archive/v0.26.0.zip", "https://github.example/a/b/releases/download/v0.26.0",
                      "https://github.example/a/b/releases/download/v0.26.0/x/y.ipa", "http://github.example/a/b/releases/download/v0.26.0/y.ipa"] {
            XCTAssertNil(both.atSecond(try XCTUnwrap(URL(string: other))), other)
        }
    }
}
