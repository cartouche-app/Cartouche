//
//  CartoucheRelease.swift
//  Cartouche
//
//  Cartouche's own versions, as its source lists them
//  (app/sidestore-source.json): the source the built-in SideStore installs
//  Cartouche's updates from, which Cartouche reads too, to offer them
//  (CartoucheUpdates). Foundation only, so that swift test checks it on a
//  Mac (launcher/Package.swift).
//

import Foundation

/// A version of Cartouche that its source lists.
struct CartoucheRelease: Equatable {
    let version: String
    /// What the version brings, as the source words it.
    let notes: String
    /// The IPA's size, in bytes.
    let size: Int64?
    /// The IPA for the player's own certificate, which a signing app on the
    /// iPhone signs (app/scripts/own_certificate_ipa.py): the release
    /// workflow lists it beside the IPA since the version of November 15.
    /// Only Cartouche reads it, and only from GitHub, over HTTPS.
    var ownCertificateURL: URL? = nil
    /// The IPA's SHA-256 and its signature by the project's key, and those
    /// of the IPA for the player's own certificate, which the Release
    /// workflow gives each version from the first one it signed
    /// (docs/update-signing.md).
    var sha256: String? = nil
    var signature: String? = nil
    var ownCertificateSHA256: String? = nil
    var ownCertificateSignature: String? = nil

    /// Which of a version's IPAs an install of Cartouche takes: each is
    /// published, and signed, under its own name.
    enum Install: String, Equatable {
        /// The one the built-in SideStore installs, Cartouche-<version>.ipa.
        case builtIn
        /// The one for the player's own SideStore, which the source for it
        /// lists, Cartouche-<version>-SideStore.ipa (docs/decisions/147.md).
        case playerSideStore
        /// The one for the player's own certificate, which the player
        /// downloads and signs on the iPhone,
        /// Cartouche-<version>-Own-Certificate.ipa.
        case ownCertificate
    }

    /// The name the IPA of VERSION for INSTALL is published under, which its
    /// signature signs.
    static func ipaName(version: String, for install: Install) -> String {
        switch install {
        case .builtIn: return "Cartouche-\(version).ipa"
        case .playerSideStore: return "Cartouche-\(version)-SideStore.ipa"
        case .ownCertificate: return "Cartouche-\(version)-Own-Certificate.ipa"
        }
    }

    /// The IPA's SHA-256 for INSTALL, as the source gives it.
    func sha256(for install: Install) -> String? {
        install == .ownCertificate ? ownCertificateSHA256 : sha256
    }

    /// Whether this version's IPA for INSTALL may be offered and installed,
    /// its signature checked with KEYS, the public halves of the project's
    /// key and backup key, under RULE.
    func signatureCheck(for install: Install, keys: [String], rule: CartoucheReleaseSignature.Rule) -> CartoucheReleaseSignature.Outcome {
        let name = Self.ipaName(version: version, for: install)
        let outcome = CartoucheReleaseSignature.check(name: name, sha256: sha256(for: install),
                                                      signature: install == .ownCertificate ? ownCertificateSignature : signature,
                                                      keys: keys, rule: rule)
        // The player's browser downloads the IPA for their own certificate,
        // which checks no SHA-256: a signed entry gives it under the name
        // its signature signs, never another release's file.
        if outcome == .signed, install == .ownCertificate, let ownCertificateURL, ownCertificateURL.lastPathComponent != name {
            return .refused(.wrong)
        }
        return outcome
    }

    /// The failure of a check that refused this version's IPA for INSTALL
    /// for REFUSAL, at STAGE: what the report and the measurements say.
    static func signatureFailure(_ refusal: CartoucheReleaseSignature.Refusal, install: Install, stage: String) -> CartoucheFailure {
        CartoucheFailure(.signature, stage: stage, details: ["refusal": .text(refusal.rawValue), "install": .text(install.rawValue)])
    }

    /// The keychain item Cartouche leaves the built-in SideStore before it
    /// has it install a version (expectation(for:at:)).
    static let expectationAccount = "cartouche.expectedUpdate"

    /// What Cartouche leaves the built-in SideStore, in the item
    /// cartouche.expectedUpdate of the keychain they share, before it has it
    /// install this version: the version and the SHA-256 of the IPA for
    /// INSTALL whose signature it checked, as JSON. Update Cartouche and
    /// Reinstall Cartouche install that IPA and no other, whatever the source
    /// says by the time they read it (app/patches/sidestore/0027). Nil
    /// without a SHA-256 in lowercase hexadecimal.
    func expectation(for install: Install, at date: Date = Date()) -> Data? {
        guard let sha256 = sha256(for: install), CartoucheReleaseSignature.isSHA256(sha256) else { return nil }
        let object: [String: Any] = ["version": version, "sha256": sha256, "date": Int(date.timeIntervalSince1970)]
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    /// The newest version of the app BUNDLE_IDENTIFIER that the source in
    /// DATA lists for an iOS of SYSTEM_VERSION, as SideStore picks it:
    /// none older than its minOSVersion or newer than its maxOSVersion.
    /// With DRAW, this iPhone's own number (rolloutDraw), none given to a
    /// share of the iPhones ("rollout", in percent) that the number is not
    /// below (app/scripts/rollout.py, docs/decisions/204.md); without it,
    /// every version, as SideStore takes them. Nil when the source lists
    /// none.
    static func newest(in data: Data, bundleIdentifier: String, systemVersion: String, draw: Int? = nil) throws -> CartoucheRelease? {
        let source = try JSONDecoder().decode(Source.self, from: data)
        let versions = source.apps.first { $0.bundleIdentifier == bundleIdentifier }?.versions ?? []
        let runnable = versions.filter { version in
            guard CartoucheVersion.numbers(version.version) != nil else { return false }
            if let minimum = version.minOSVersion, CartoucheVersion.isHigher(minimum, than: systemVersion) { return false }
            if let maximum = version.maxOSVersion, CartoucheVersion.isHigher(systemVersion, than: maximum) { return false }
            if let draw, let rollout = version.rollout, draw >= rollout { return false }
            return true
        }
        guard let newest = runnable.max(by: { CartoucheVersion.isHigher($1.version, than: $0.version) }) else { return nil }
        return CartoucheRelease(version: newest.version, notes: newest.localizedDescription ?? "", size: newest.size,
                                ownCertificateURL: newest.ownCertificateDownloadURL.flatMap(Self.ownCertificateURL),
                                sha256: newest.sha256, signature: newest.signature,
                                ownCertificateSHA256: newest.ownCertificateSHA256,
                                ownCertificateSignature: newest.ownCertificateSignature)
    }

    /// The UserDefaults key of this iPhone's own number.
    static let rolloutDrawKey = "Cartouche.update.rolloutDraw"

    /// This iPhone's own number, from 0 to 99, drawn the first time and
    /// kept in DEFAULTS: a version given to a share of the iPhones reaches
    /// it when the number is below the share, the same version each time
    /// it reads the source (docs/decisions/204.md). It stays on the
    /// iPhone: never sent, never in a report.
    static func rolloutDraw(_ defaults: UserDefaults = .standard) -> Int {
        if let kept = defaults.object(forKey: rolloutDrawKey) as? Int, (0 ..< 100).contains(kept) { return kept }
        let drawn = Int.random(in: 0 ..< 100)
        defaults.set(drawn, forKey: rolloutDrawKey)
        return drawn
    }

    /// The address of the project's releases' files on GitHub, before
    /// <tag>/<name>, under REPOSITORY.
    static func releasesPath(_ repository: String) -> String { "/\(repository)/releases/download/" }

    /// The address of an IPA for the player's own certificate, when it is
    /// one of Cartouche's releases on GitHub: under the project's
    /// repository, or under the one it moved from, which the source gives
    /// as long as copies that take no other are out there, at the
    /// project's own address (app/repository.env, docs/decisions/203.md).
    static func ownCertificateURL(_ text: String) -> URL? {
        guard let url = URL(string: text), url.scheme == "https", url.host == "github.com", url.path.hasSuffix(".ipa"),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let path = components.percentEncodedPath
        for repository in [CartoucheProblemReport.repository, CartoucheProblemReport.formerRepository] {
            let prefix = releasesPath(repository)
            if path.hasPrefix(prefix), path.count > prefix.count {
                components.percentEncodedPath = releasesPath(CartoucheProblemReport.repository) + path.dropFirst(prefix.count)
                return components.url
            }
        }
        return nil
    }

    /// The IPA for the player's own certificate of VERSION, among
    /// Cartouche's releases on GitHub, as the Release workflow names it;
    /// nil unless VERSION is numbers between dots.
    static func ownCertificateIPA(version: String) -> URL? {
        guard CartoucheVersion.numbers(version) != nil else { return nil }
        return ownCertificateURL("https://github.com\(releasesPath(CartoucheProblemReport.repository))v\(version)/Cartouche-\(version)-Own-Certificate.ipa")
    }

    /// The IPA for the player's own SideStore of VERSION, among Cartouche's
    /// releases on GitHub, as the Release workflow names it, which that
    /// SideStore installs again over the copy it installed
    /// (CartoucheSideStoreInstall.reinstallLink); nil unless VERSION is
    /// numbers between dots.
    static func playerSideStoreIPA(version: String) -> URL? {
        guard CartoucheVersion.numbers(version) != nil else { return nil }
        return URL(string: "https://github.com\(releasesPath(CartoucheProblemReport.repository))v\(version)/"
                   + ipaName(version: version, for: .playerSideStore))
    }

    private struct Source: Decodable {
        let apps: [App]
    }

    private struct App: Decodable {
        let bundleIdentifier: String
        let versions: [Version]?
    }

    private struct Version: Decodable {
        let version: String
        let localizedDescription: String?
        let size: Int64?
        let minOSVersion: String?
        let maxOSVersion: String?
        let ownCertificateDownloadURL: String?
        let sha256: String?
        let signature: String?
        let ownCertificateSHA256: String?
        let ownCertificateSignature: String?
        /// The share of the iPhones the version reaches, in percent; every
        /// iPhone without it.
        let rollout: Int?
    }
}

extension CartoucheRelease.Install {
    /// The IPA a copy of Cartouche signed in MODE takes its updates from:
    /// the built-in SideStore installs the IPA for an Apple ID, or, for a
    /// copy the player's own SideStore installed, the one for it; the player
    /// signs the one for their own certificate.
    init(_ mode: CartoucheSigningMode) {
        switch mode {
        case .account: self = .builtIn
        case .sideStore: self = .playerSideStore
        case .installer, .iPhone: self = .ownCertificate
        }
    }
}

/// Versions as numbers between dots, such as 0.3.0, compared number by
/// number, as SideStore compares Cartouche's.
enum CartoucheVersion {
    /// The numbers of VERSION, such as [0, 3, 0] for "0.3.0"; nil unless it
    /// is numbers between dots.
    static func numbers(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 4 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.count <= 9, part.utf8.allSatisfy({ $0 >= 0x30 && $0 <= 0x39 }),
                  let number = Int(part) else { return nil }
            numbers.append(number)
        }
        return numbers
    }

    /// Whether A is a higher version than B, "1.2" being "1.2.0". A version
    /// that is not numbers between dots is never higher, nor lower.
    static func isHigher(_ a: String, than b: String) -> Bool {
        guard var first = numbers(a), var second = numbers(b) else { return false }
        let count = max(first.count, second.count)
        first += Array(repeating: 0, count: count - first.count)
        second += Array(repeating: 0, count: count - second.count)
        return second.lexicographicallyPrecedes(first)
    }
}
