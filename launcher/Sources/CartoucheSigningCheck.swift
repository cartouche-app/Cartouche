//
//  CartoucheSigningCheck.swift
//  CartoucheCore
//
//  Why a certificate the player chose does not go into a Cartouche signed
//  with their own certificate (docs/imported-signing.md), told apart so
//  that the setup says what to do about it: the file chosen is not the
//  .p12, the password is not its own, the .p12 holds no private key, or,
//  signed on the iPhone, Cartouche has no profile it reads. Up to 0.13.1,
//  one message said all of the key's ("Check its password, and that the
//  .p12 holds its private key"), another all of the profile's ("invalid,
//  expired or does not match this certificate"): the first tour of the IPA
//  for the player's own certificate (17 November) saw a copy try its
//  certificate 23 times under the first, and two copies 19 times in all
//  under the second, which a player signed on the iPhone, who chooses no
//  profile, cannot follow. Foundation only, so that swift test checks it
//  (launcher/Package.swift); CartoucheImportedSigning asks iOS, then, when
//  iOS does not open the .p12, the signer the games are signed with, and
//  says each in the setup's words.
//
//  Under each, the setup says where the right file is, or how to get it
//  (CartoucheSigningHint, decision 236): from 11 November to 20 December
//  2026, 9 of the 28 copies refused for want of the password never got
//  through, 6 of the 10 refused for a wrong one, 5 of the 7 that chose
//  the profile in the .p12's place and 4 of the 12 whose certificate was
//  not the one Cartouche was signed with, each told what was wrong, and
//  not where the right file was.
//

import Foundation

/// Why a certificate did not go in, as signing.imported measures it, its
/// outcome: never the certificate, its password, its team or its profile.
enum CartoucheSigningTrouble: String, CaseIterable, Equatable, Sendable {
    // The file chosen as the certificate, from its first bytes.

    /// A provisioning profile (.mobileprovision), chosen in its place.
    case profileFile
    /// A .zip, as a certificate often comes, with its profile and its
    /// password.
    case zipFile
    /// Anything else that is not a .p12: a .cer without its key, a PEM, a
    /// text file.
    case notCertificate

    // Its password and its key, as iOS opens the .p12 (SecPKCS12Import),
    // then LiveContainer's signer (LCPKCS12Parser, LCUtils.getCertTeamId).

    /// No password typed, and the .p12 has one.
    case passwordNeeded
    /// The password typed does not open the .p12.
    case wrongPassword
    /// The .p12 opens, without the private key that signs.
    case noPrivateKey
    /// Neither iOS nor the signer reads the .p12: damaged, or cut short.
    case unreadableKey
    /// iOS opens the .p12, LiveContainer's signer does not.
    case signerRefused

    // The profile: signed on the iPhone, Cartouche's own, the one its
    // signing app put in it (embedded.mobileprovision); installed from a
    // computer, the one the player chose.

    /// Signed on the iPhone, Cartouche has no profile in it.
    case noOwnProfile
    /// Signed on the iPhone, the profile in Cartouche does not read.
    case ownProfileUnreadable
    /// The profile has expired.
    case expired
    /// The profile chosen does not read.
    case invalidProfile
    /// The profile chosen does not list this certificate, or is another
    /// team's.
    case mismatch

    // What iOS lets Cartouche have, once both read.

    /// The profile Cartouche was installed with does not allow this
    /// certificate: signed on the iPhone, the signing app signed it with
    /// another one.
    case reinstall
    /// iOS does not run what the certificate signs: revoked, as a rule.
    case refused
}

extension CartoucheSigningTrouble {
    /// What DATA, chosen as the certificate, is instead of a .p12, from its
    /// first bytes: nil for a PKCS#12, a SEQUENCE, in DER or BER, whose
    /// first value is the INTEGER 3, its version (RFC 7292).
    static func ofFile(_ data: Data) -> CartoucheSigningTrouble? {
        let start = [UInt8](data.prefix(16))
        if isPKCS12(start) { return nil }
        // A local file's header, or the end of an empty archive's directory.
        if start.starts(with: [0x50, 0x4B, 0x03, 0x04]) || start.starts(with: [0x50, 0x4B, 0x05, 0x06]) {
            return .zipFile
        }
        // Apple profiles wrap their XML property list in a CMS envelope.
        if data.range(of: Data("<plist".utf8)) != nil { return .profileFile }
        return .notCertificate
    }

    private static func isPKCS12(_ start: [UInt8]) -> Bool {
        guard start.count >= 5, start[0] == 0x30 else { return false }
        let header: Int
        switch start[1] {
        // A length of one byte, or BER's indefinite one.
        case 0x00...0x80: header = 2
        // A length of up to four more.
        case 0x81...0x84: header = 2 + Int(start[1] & 0x7F)
        default: return false
        }
        return start.count >= header + 3 && start[header ..< header + 3].elementsEqual([0x02, 0x01, 0x03])
    }

    /// What iOS answers a password that does not open the .p12
    /// (errSecAuthFailed), or says it so (errSecPkcs12VerifyFailure, "MAC
    /// verification failed during PKCS12 import (wrong password?)";
    /// errSecPassphraseRequired).
    static let passwordStatuses: Set<Int32> = [-25293, -25264, -25260]

    /// Why the .p12 does not open, from what iOS answered: STATUS, the
    /// OSStatus of SecPKCS12Import, and IDENTITIES, how many certificates
    /// with their private key it found in it; PASSWORD, the one typed; and
    /// SIGNER, what the signer the games are signed with answered, asked
    /// when iOS did not open it. Nil when one of them opens it, with a key.
    /// iOS reads the PKCS#12 of OpenSSL 3, AES and PBKDF2, from iOS 18, and
    /// those before it, RC2 and 3DES, always; yet from 26 November to 4
    /// December 2026 it refused 52 imports of 12 new copies as unreadable,
    /// none of them through afterwards: errSecDecode for the 44 of 9 copies
    /// that said what it answered, which it answers once the file's MAC
    /// has taken the password (a wrong one gets errSecAuthFailed), to files
    /// the player's signing app had read, as the Cartouche Installer reads
    /// them. The signer, which reads them as signing apps do, then says
    /// whether the .p12 opens, or the password is not its own; it alone
    /// signs with the certificate afterwards.
    static func ofKey(status: Int32, identities: Int, password: String,
                      signer: CartoucheSignerAnswer? = nil) -> CartoucheSigningTrouble? {
        if status == 0, identities > 0 { return nil }
        switch signer {
        case .opened?: return nil
        case .password?: return password.isEmpty ? .passwordNeeded : .wrongPassword
        case .noKey?: return .noPrivateKey
        case .unreadable?, .unavailable?, nil: break
        }
        if status == 0 { return .noPrivateKey }
        if passwordStatuses.contains(status) { return password.isEmpty ? .passwordNeeded : .wrongPassword }
        return .unreadableKey
    }
}

/// Where the right file is, or how to get it, which the setup says under a
/// refusal (decision 236): the refusal says what is wrong, and this where
/// to look, as the player who stopped on it did not know.
enum CartoucheSigningHint: String, CaseIterable, Equatable, Sendable {
    /// The .p12 came with the profile chosen in its place.
    case besideTheProfile
    /// The .zip, once open, often holds the password too.
    case passwordInTheZip
    /// What a certificate looks like, and where it usually is.
    case whereTheP12Is
    /// Where the password of a .p12 is.
    case whereThePassword
    /// Whoever made the certificate exports it again, with its key.
    case exportAgain
    /// The .p12 taken again from where it came, downloaded whole.
    case downloadAgain
    /// Signed on the iPhone: Cartouche signed again, its profile kept in.
    case signAgainWithProfile
    /// A valid profile, from whoever gave the certificate.
    case validProfile
    /// The profile came with the .p12.
    case profileBesideTheP12
    /// Installed by the Cartouche Installer: the certificate chosen there.
    case certificateInstalledWith
    /// Signed on the iPhone: the certificate the signing app signed with.
    case certificateSignedWith
    /// A revoked certificate does not come back: a new one.
    case newCertificate
}

extension CartoucheSigningTrouble {
    /// Where the right file is for this refusal: signed on the iPhone (ON
    /// IPHONE), Cartouche's own profile is the signing app's to put in;
    /// installed from a computer, the player chooses it with the .p12.
    func hint(onIPhone: Bool) -> CartoucheSigningHint {
        switch self {
        case .profileFile: return .besideTheProfile
        case .zipFile: return .passwordInTheZip
        case .notCertificate: return .whereTheP12Is
        case .passwordNeeded, .wrongPassword: return .whereThePassword
        case .noPrivateKey, .signerRefused: return .exportAgain
        case .unreadableKey: return .downloadAgain
        case .noOwnProfile, .ownProfileUnreadable: return onIPhone ? .signAgainWithProfile : .profileBesideTheP12
        case .expired: return .validProfile
        case .invalidProfile, .mismatch: return .profileBesideTheP12
        case .reinstall: return onIPhone ? .certificateSignedWith : .certificateInstalledWith
        case .refused: return .newCertificate
        }
    }
}

/// What the signer LiveContainer signs the games with, its LCPKCS12Parser,
/// answers a .p12 that iOS does not open (app/patches/livecontainer/0020):
/// the raw values are those signing.imported sends, as `signer`.
enum CartoucheSignerAnswer: String, Equatable, Sendable {
    /// It opened it, a certificate with its private key.
    case opened
    /// It does not read it either.
    case unreadable
    /// Its MAC does not take the password typed.
    case password
    /// It opened it, without a certificate and its private key.
    case noKey
    /// The signer did not load: zsign, a library of its own, until
    /// LiveContainer read the .p12 itself (January 2027).
    case unavailable

    /// What LCPKCS12Parser's cartoucheCertificateWithData:password:status:
    /// answered, in STATUS.
    init(status: Int32) {
        switch status {
        case 0: self = .opened
        case 1: self = .unreadable
        case 2: self = .password
        case 3: self = .noKey
        default: self = .unavailable
        }
    }
}

/// How an import read the .p12, for signing.imported: the shape of the
/// file (CartoucheP12Shape.swift), what iOS answered, and what the signer
/// answered when iOS did not open it.
struct CartoucheP12Reading: Equatable, Sendable {
    var shape: CartoucheP12Shape?
    /// SecPKCS12Import's OSStatus, 0 when it opened it.
    var status: Int32?
    var signer: CartoucheSignerAnswer?
}

/// What signing.imported tells of an import (telemetry/README.md): VIA,
/// `installer` or `setup`; OUTCOME, `imported` or why not; STATUS, the
/// number iOS answered when it did not open the .p12 (SecPKCS12Import's
/// OSStatus, such as -26275), which tells apart the causes ofKey says in
/// one word: the tour of 27 November saw 8 imports on 3 new copies in iOS
/// 27.0 refused as unreadableKey, none of them through, without it; and
/// READING, how the .p12 was read: what the signer answered when iOS did
/// not open it, and the shape of the file, which algorithms protect it, as
/// names, its rounds and its size. Names and numbers alone: never the
/// certificate, its password, its team or its profile.
enum CartoucheSigningMeasure {
    static let event = "signing.imported"

    static func fields(via: String, outcome: String, status: Int32?,
                       reading: CartoucheP12Reading? = nil) -> [String: CartoucheTelemetryValue] {
        var fields: [String: CartoucheTelemetryValue] = ["via": .text(via), "outcome": .text(outcome)]
        if let status = status ?? reading?.status, status != 0 { fields["status"] = .number(Double(status)) }
        if let signer = reading?.signer { fields["signer"] = .text(signer.rawValue) }
        if let shape = reading?.shape { fields.merge(shape.fields) { kept, _ in kept } }
        return fields
    }
}
