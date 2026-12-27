//
//  CartoucheReleaseSignature.swift
//  Cartouche
//
//  The signatures of the project's releases (docs/update-signing.md,
//  decision 191). Each file a release of Cartouche, of Cartouche for Mac or
//  of the Cartouche Installer publishes is signed with the project's Ed25519
//  key, in the Release, Builder and Installer workflows, by a job that only
//  main reaches. A signature signs the file's published name, which holds
//  its version, and its SHA-256:
//
//      Cartouche signed file 1\n<name>\n<sha256, 64 lowercase hex digits>\n
//
//  Cartouche checks the signature its source gives beside an IPA's SHA-256
//  before it offers the version and before its built-in SideStore installs
//  it (CartoucheUpdates); Cartouche for Mac checks its disk image's before it
//  updates itself (Updater.swift). With the public half of the key the app
//  was built with (CartoucheUpdateKey in its Info.plist, from
//  app/update-signing.env), and its rule for a release without a signature
//  (CartoucheUpdateSignatures): accept, then require once every copy checks
//  them. A signature of the backup key (CartoucheUpdateBackupKey), whose
//  private half is kept away from GitHub until it replaces the key, is taken
//  too, so that a key lost or stolen is replaced by an update rather than by
//  installing every copy again (decision 230).
//
//  app/update-signing-vectors.json gives the signatures every checker of the
//  project agrees on: app/scripts/update_signing.py, this file, Cartouche for
//  Mac's signer and the Installer test themselves against them.
//
//  Foundation and CryptoKit only, so that swift test checks it on a Mac
//  (launcher/Package.swift), and Cartouche for Mac uses it through
//  CartoucheCore.
//

import CryptoKit
import Foundation

public enum CartoucheReleaseSignature {
    /// What a copy does with a release that carries no signature.
    public enum Rule: String, Sendable {
        /// Takes it, as before signatures: a signature that is there must
        /// still be the project's key's.
        case accept
        /// Refuses it.
        case require
    }

    /// What came of a check.
    public enum Outcome: Equatable, Sendable {
        /// The project's key signed this very file.
        case signed
        /// No signature, which the rule accepts.
        case unsigned
        /// Refused, for this reason.
        case refused(Refusal)

        /// Whether the file may be taken.
        public var isAccepted: Bool {
            if case .refused = self { return false }
            return true
        }
    }

    /// Why a release was refused, as a name for the reports and the
    /// measurements.
    public enum Refusal: String, CaseIterable, Sendable {
        /// No signature, and the rule requires one.
        case missing
        /// A signature that is not the project's key's for this file.
        case wrong
        /// A signature, a name or a SHA-256 that is not in the shape a
        /// release gives.
        case malformed
        /// This copy has no key to check it with.
        case noKey
    }

    public static let header = "Cartouche signed file 1"

    /// The Info.plist keys the builds write (app/scripts/package.sh,
    /// builder/mac/bundle.sh).
    public static let keyInfoKey = "CartoucheUpdateKey"
    public static let backupKeyInfoKey = "CartoucheUpdateBackupKey"
    public static let ruleInfoKey = "CartoucheUpdateSignatures"

    /// What the signature of the file published as NAME, of SHA256, signs;
    /// nil when NAME is not a published file's name or SHA256 not 64
    /// lowercase hexadecimal digits.
    public static func message(name: String, sha256: String) -> Data? {
        guard isName(name), isSHA256(sha256) else { return nil }
        return Data("\(header)\n\(name)\n\(sha256)\n".utf8)
    }

    /// Whether SIGNATURE, in base64, signs NAME and SHA256 with the key whose
    /// public half is KEY, its 32 bytes in base64.
    public static func isValid(name: String, sha256: String, signature: String, key: String) -> Bool {
        check(name: name, sha256: sha256, signature: signature, key: key, rule: .require) == .signed
    }

    /// Whether the file published as NAME, of SHA256, may be taken with
    /// SIGNATURE, in base64, under RULE, KEYS being the public halves of the
    /// project's keys in base64: a signature of any of them is the
    /// project's.
    public static func check(name: String, sha256: String?, signature: String?, keys: [String], rule: Rule) -> Outcome {
        guard let signature, !signature.isEmpty else {
            return rule == .require ? .refused(.missing) : .unsigned
        }
        let publicKeys = keys.compactMap { key -> Curve25519.Signing.PublicKey? in
            guard let keyData = Data(base64Encoded: key), keyData.count == 32 else { return nil }
            return try? Curve25519.Signing.PublicKey(rawRepresentation: keyData)
        }
        guard !publicKeys.isEmpty else { return .refused(.noKey) }
        guard let sha256, let message = message(name: name, sha256: sha256),
              let signed = Data(base64Encoded: signature), signed.count == 64 else {
            return .refused(.malformed)
        }
        return publicKeys.contains { $0.isValidSignature(signed, for: message) } ? .signed : .refused(.wrong)
    }

    /// The same with the one key KEY, or none.
    public static func check(name: String, sha256: String?, signature: String?, key: String?, rule: Rule) -> Outcome {
        check(name: name, sha256: sha256, signature: signature, keys: key.map { [$0] } ?? [], rule: rule)
    }

    /// The keys and the rule of the app whose Info.plist is INFO: the key,
    /// then the backup key, those it has; a rule other than accept requires
    /// a signature.
    public static func settings(_ info: [String: Any]?) -> (keys: [String], rule: Rule) {
        let keys = [keyInfoKey, backupKeyInfoKey].compactMap { name -> String? in
            guard let key = info?[name] as? String, !key.isEmpty else { return nil }
            return key
        }
        let rule: Rule = (info?[ruleInfoKey] as? String) == Rule.accept.rawValue ? .accept : .require
        return (keys, rule)
    }

    /// A file's name as a release publishes it: letters, digits, dots,
    /// dashes and underscores, never a path.
    static func isName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, name.unicodeScalars.count <= 200,
              CharacterSet.alphanumerics.contains(first), first.isASCII else { return false }
        return name.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || ".-_".unicodeScalars.contains(scalar))
        }
    }

    static func isSHA256(_ text: String) -> Bool {
        text.utf8.count == 64 && text.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
    }
}
