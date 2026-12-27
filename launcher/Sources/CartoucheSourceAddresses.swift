//
//  CartoucheSourceAddresses.swift
//  Cartouche
//
//  The two addresses of the source Cartouche's updates come from
//  (CartoucheUpdates.swift, decision 253). The first is the one the
//  built-in SideStore knows the source by: GitHub's, or the site's for a
//  copy the player's own SideStore installed. The second, at
//  source.cartouche.cloud (source/README.md), gives the same source, and
//  each version's IPA beside it. Cartouche asks it when the first does not
//  give the source: from December 1 to 27, 11 of the 21 copies on iPhones in
//  Chinese could not read the first, against 1 in 15 elsewhere. The
//  built-in SideStore does the same for what it reads and downloads
//  (app/patches/sidestore/0037).
//
//  Wherever it comes from, Cartouche takes a version only with the
//  signature of the project's key, and SideStore installs only the IPA that
//  signature is for (docs/update-signing.md).
//
//  Foundation only: tested on its own by launcher/Package.swift.
//

import Foundation

struct CartoucheSourceAddresses: Equatable, Sendable {
    /// Which of the two.
    enum Place: String, Equatable, Sendable {
        case first
        case second
    }

    let first: URL
    /// Nil in a build that has none.
    let second: URL?

    /// The keys of Cartouche's Info.plist that give them
    /// (app/scripts/package.sh, app/scripts/sidestore_ipa.py).
    static let firstKey = "CartoucheSourceURL"
    static let secondKey = "CartoucheSecondSourceURL"

    /// How long an address may say nothing before the other is asked, and
    /// the last one asked before the reading fails, in seconds.
    static let patience: TimeInterval = 10
    static let lastPatience: TimeInterval = 30

    init(first: URL, second: URL? = nil) {
        self.first = first
        self.second = second
    }

    /// Those of the app whose Info.plist is INFO, https only; nil without a
    /// first one.
    init?(info: [String: Any]?) {
        func address(_ key: String) -> URL? {
            guard let text = info?[key] as? String, let url = URL(string: text), url.scheme == "https", url.host != nil else { return nil }
            return url
        }
        guard let first = address(Self.firstKey) else { return nil }
        self.init(first: first, second: address(Self.secondKey))
    }

    // MARK: Reading the source

    /// What a reading gave: VALUE, from PLACE, and why the address asked
    /// before that one did not give it, when one was.
    struct Reading<Value: Sendable>: Sendable {
        let value: Value
        let place: Place
        let refusal: Error?
    }

    /// Neither address gave the source: why, for each.
    struct Failure: Error {
        let first: Error
        let second: Error
    }

    /// Reads the source with ASK, which is given an address and how long it
    /// may say nothing: at PLACE, the one that gave it the last time, then
    /// at the other when that one does not give it. ASK throws for anything
    /// but the source: an address that does not answer, an HTTP error, a
    /// page in the source's place.
    func read<Value: Sendable>(startingAt place: Place = .first,
                               _ ask: @Sendable (URL, TimeInterval) async throws -> Value) async throws -> Reading<Value> {
        guard let second else {
            return Reading(value: try await ask(first, Self.lastPatience), place: .first, refusal: nil)
        }
        let (one, other): (URL, URL) = place == .first ? (first, second) : (second, first)
        let refusal: Error
        do {
            return Reading(value: try await ask(one, Self.patience), place: place, refusal: nil)
        } catch {
            guard Self.otherMayAnswer(after: error) else { throw error }
            refusal = error
        }
        do {
            return Reading(value: try await ask(other, Self.lastPatience), place: place == .first ? .second : .first, refusal: refusal)
        } catch {
            guard Self.otherMayAnswer(after: error) else { throw error }
            throw place == .first ? Failure(first: refusal, second: error) : Failure(first: error, second: refusal)
        }
    }

    /// The codes of iOS's errors that no other address would change: the
    /// reading cancelled, or an iPhone without any connection, with roaming
    /// or cellular data off, or in a call that takes the connection.
    static let ownCodes: Set<Int> = [NSURLErrorCancelled, NSURLErrorNotConnectedToInternet, NSURLErrorInternationalRoamingOff,
                                     NSURLErrorCallIsActive, NSURLErrorDataNotAllowed]

    /// Whether the other address may give what ERROR kept this one from
    /// giving.
    static func otherMayAnswer(after error: Error) -> Bool {
        if error is CancellationError { return false }
        let error = error as NSError
        return error.domain != NSURLErrorDomain || !ownCodes.contains(error.code)
    }

    // MARK: What the player and the measurements are told

    /// ERROR, which a reading threw, as the player and the report are told
    /// it: the first address's, when both failed.
    static func told(_ error: Error) -> Error {
        (error as? Failure)?.first ?? error
    }

    /// The failure of that reading, at the step "source": the one told, with
    /// its codes, and, when both addresses failed, why the second did, as
    /// `second`, its cause, and `secondCode`, its HTTP status or its error's
    /// code (telemetry/README.md).
    static func failure(_ error: Error, fraction: Double? = nil, seconds: Double? = nil) -> CartoucheFailure {
        let shown = told(error)
        var failure = CartoucheFailure.of(shown, stage: "source", fraction: fraction, seconds: seconds)
        if failure.codes == nil { failure.codes = CartoucheFailure.checkedCodes(CartoucheErrorEvent.codes(of: shown)) }
        if let both = error as? Failure {
            let second = CartoucheFailure.of(both.second, stage: "source")
            failure.details["second"] = .text(second.cause.rawValue)
            failure.details["secondCode"] = second.details["http"] ?? .number(Double((both.second as NSError).code))
        }
        return failure
    }

    // MARK: The IPAs

    /// Where the second address has DOWNLOAD, an IPA of one of the project's
    /// releases on GitHub: beside the source, as releases/<tag>/<name>
    /// (source/worker.js). Nil for any other file, and without a second
    /// address.
    func atSecond(_ download: URL) -> URL? {
        let parts = download.path.components(separatedBy: "/releases/download/")
        guard let second, download.scheme == "https", parts.count == 2, parts[1].split(separator: "/").count == 2 else { return nil }
        return URL(string: "/releases/" + parts[1], relativeTo: second)?.absoluteURL
    }
}
