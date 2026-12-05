//
//  CartoucheP12Shape.swift
//  CartoucheCore
//
//  What a .p12 is made of, read without its password (RFC 7292): how its
//  private key and its certificates are encrypted, how its integrity is
//  checked and with how many rounds, how it is encoded and how big it is.
//  From 26 November to 4 December 2026, iOS refused 52 imports on 12 new
//  copies as unreadable, and none of the 12 went in: errSecDecode (-26275)
//  for the 44 of 9 copies that said what iOS answered, which it answers
//  once the file's MAC has taken the password, a wrong one getting
//  errSecAuthFailed. Only that status left the iPhone, which cannot tell
//  which of the algorithms a PKCS#12 may use iOS did not read.
//  signing.imported now tells the shape of the file, never what it holds:
//  names of public algorithms, numbers of rounds, a size
//  (telemetry/README.md). Foundation only, so that swift test checks it
//  (launcher/Package.swift).
//

import Foundation

struct CartoucheP12Shape: Equatable, Sendable {
    /// How the private key is encrypted: its bag's algorithm, such as
    /// `pbes2-sha256-aes256cbc`, OpenSSL 3's, or `sha1-3des`, the one iOS
    /// and macOS have always read; `plain` for a key in the clear; `inside`
    /// for one within encrypted contents, which only the password opens;
    /// `none` when the file shows no key at all.
    var key = "none"
    /// How the certificates are kept: `plain` in the clear, or the
    /// algorithm of the encrypted contents that hold them; `none`.
    var certificates = "none"
    /// The MAC's digest, such as `sha1` or `sha256`, `pbmac1` (RFC 9579),
    /// `signed` for a .p12 signed with a key rather than a password, `none`
    /// without one.
    var mac = "none"
    /// The MAC's rounds.
    var macIterations: Int?
    /// The key's rounds, for an algorithm that has some.
    var keyIterations: Int?
    /// Whether a length is BER's indefinite one, as Windows writes some.
    var indefinite = false
    /// Whether the whole file reads as a PKCS#12: false for one cut short,
    /// or whose parts are not where RFC 7292 puts them.
    var complete = false
    /// Its size, in KiB, rounded up.
    var kib = 0

    init(_ data: Data) {
        kib = (data.count + 1023) / 1024
        let reader = BER([UInt8](data))
        complete = read(reader)
        indefinite = indefinite || reader.indefinite
    }

    /// What signing.imported sends of it, each a word or a number.
    var fields: [String: CartoucheTelemetryValue] {
        var fields: [String: CartoucheTelemetryValue] = [
            "p12Key": .text(key), "p12Certificates": .text(certificates), "p12Mac": .text(mac),
            "p12KiB": .number(Double(kib)),
        ]
        if let macIterations { fields["p12MacIterations"] = .number(Double(macIterations)) }
        if let keyIterations { fields["p12KeyIterations"] = .number(Double(keyIterations)) }
        if indefinite { fields["p12Indefinite"] = .flag(true) }
        if !complete { fields["p12Complete"] = .flag(false) }
        return fields
    }

    // MARK: Reading

    /// PFX: its version, 3, the contents, a ContentInfo, then the MAC.
    private mutating func read(_ reader: BER) -> Bool {
        guard let pfx = reader.element(at: 0), pfx.tag == BER.sequence, let parts = reader.children(of: pfx),
              parts.count >= 2, reader.integer(parts[0]) == 3 else { return false }
        var whole = parts.count <= 3
        if parts.count >= 3 { whole = readMAC(parts[2], reader) && whole }
        guard let info = reader.children(of: parts[1]), let type = info.first.flatMap(reader.oid) else { return false }
        switch type {
        case OID.data:
            guard let contents = explicitOctets(info, reader) else { return false }
            return readContents(contents) && whole
        case OID.signedData:
            mac = "signed"
            return whole
        default:
            return false
        }
    }

    /// MacData: a DigestInfo, its salt, then its rounds, 1 when left out.
    private mutating func readMAC(_ element: BER.Element, _ reader: BER) -> Bool {
        guard let parts = reader.children(of: element), parts.count >= 2,
              let digestInfo = reader.children(of: parts[0]), let algorithm = digestInfo.first,
              let identifier = reader.children(of: algorithm)?.first.flatMap(reader.oid) else { return false }
        mac = identifier == OID.pbmac1 ? "pbmac1" : Self.digests[identifier] ?? "other"
        macIterations = parts.count >= 3 ? reader.integer(parts[2]) : 1
        return true
    }

    /// The AuthenticatedSafe: ContentInfos in the clear, or encrypted.
    private mutating func readContents(_ bytes: [UInt8]) -> Bool {
        let reader = BER(bytes)
        defer { indefinite = indefinite || reader.indefinite }
        guard let safe = reader.element(at: 0), safe.tag == BER.sequence,
              let infos = reader.children(of: safe) else { return false }
        var bags = Bags()
        var encrypted: [String] = []
        var whole = true
        for info in infos {
            guard let parts = reader.children(of: info), let type = parts.first.flatMap(reader.oid) else { return false }
            switch type {
            case OID.data:
                guard let contents = explicitOctets(parts, reader) else { return false }
                whole = readBags(contents, into: &bags, depth: 0) && whole
            case OID.encryptedData:
                // EncryptedData: its version, then EncryptedContentInfo, whose
                // algorithm is the contents' second part.
                guard parts.count == 2, let data = reader.children(of: parts[1])?.first,
                      let fields = reader.children(of: data), fields.count == 2,
                      let content = reader.children(of: fields[1]), content.count >= 2 else { return false }
                let algorithm = name(of: content[1], reader)
                encrypted.append(algorithm.name)
            case OID.envelopedData:
                encrypted.append("enveloped")
            default:
                encrypted.append("other")
            }
        }
        if let shrouded = bags.shroudedKeys.first {
            key = shrouded.name
            keyIterations = shrouded.iterations
        } else if bags.plainKey {
            key = "plain"
        } else if !encrypted.isEmpty {
            key = "inside"
        }
        if bags.plainCertificates {
            certificates = "plain"
        } else if let first = encrypted.first {
            certificates = first
        }
        return whole
    }

    /// The bags a SafeContents holds, in the clear.
    private struct Bags {
        var plainKey = false
        var shroudedKeys: [(name: String, iterations: Int?)] = []
        var plainCertificates = false
    }

    private func readBags(_ bytes: [UInt8], into bags: inout Bags, depth: Int) -> Bool {
        let reader = BER(bytes)
        guard depth < 4, let contents = reader.element(at: 0), contents.tag == BER.sequence,
              let all = reader.children(of: contents) else { return false }
        for bag in all {
            // SafeBag: its type, its value within [0], its attributes.
            guard let parts = reader.children(of: bag), parts.count >= 2, let type = reader.oid(parts[0]),
                  parts[1].tag == BER.explicit0, let value = reader.children(of: parts[1])?.first else { return false }
            switch type {
            case OID.keyBag:
                bags.plainKey = true
            case OID.shroudedKeyBag:
                // EncryptedPrivateKeyInfo: its algorithm, then the key.
                guard let algorithm = reader.children(of: value)?.first else { return false }
                bags.shroudedKeys.append(name(of: algorithm, reader))
            case OID.certBag:
                bags.plainCertificates = true
            case OID.safeContentsBag:
                guard readBags(reader.whole(value), into: &bags, depth: depth + 1) else { return false }
            default:
                break
            }
        }
        return true
    }

    /// The bytes of a ContentInfo's OCTET STRING, within its [0].
    private func explicitOctets(_ parts: [BER.Element], _ reader: BER) -> [UInt8]? {
        guard parts.count == 2, parts[1].tag == BER.explicit0, let octets = reader.children(of: parts[1])?.first else {
            return nil
        }
        return reader.octets(octets)
    }

    // MARK: Algorithms

    /// An AlgorithmIdentifier's short name, and its rounds when it has some.
    private func name(of algorithm: BER.Element, _ reader: BER) -> (name: String, iterations: Int?) {
        guard let parts = reader.children(of: algorithm), let identifier = parts.first.flatMap(reader.oid) else {
            return ("other", nil)
        }
        let parameters = parts.count >= 2 ? reader.children(of: parts[1]) : nil
        if let pbe = Self.pkcs12PBE[identifier] ?? Self.pbes1[identifier] {
            // Their parameters: the salt, then the rounds.
            return (pbe, parameters.flatMap { $0.count >= 2 ? reader.integer($0[1]) : nil })
        }
        guard identifier == OID.pbes2, let parameters, parameters.count == 2,
              let kdf = reader.children(of: parameters[0]), let kdfIdentifier = kdf.first.flatMap(reader.oid),
              let scheme = reader.children(of: parameters[1])?.first.flatMap(reader.oid) else {
            return (identifier == OID.pbes2 ? "pbes2-other" : "other", nil)
        }
        let cipher = Self.ciphers[scheme] ?? "other"
        switch kdfIdentifier {
        case OID.pbkdf2:
            // PBKDF2-params: the salt, the rounds, the key's length, then the
            // PRF, HMAC with SHA-1 when left out.
            let values = kdf.count >= 2 ? reader.children(of: kdf[1]) ?? [] : []
            let iterations = values.count >= 2 ? reader.integer(values[1]) : nil
            var prf = "sha1"
            if let given = values.dropFirst(2).first(where: { $0.tag == BER.sequence }) {
                prf = reader.children(of: given)?.first.flatMap(reader.oid).flatMap { Self.prfs[$0] } ?? "other"
            }
            return ("pbes2-\(prf)-\(cipher)", iterations)
        case OID.scrypt:
            return ("pbes2-scrypt-\(cipher)", nil)
        default:
            return ("pbes2-other-\(cipher)", nil)
        }
    }

    private enum OID {
        static let data = "1.2.840.113549.1.7.1"
        static let signedData = "1.2.840.113549.1.7.2"
        static let envelopedData = "1.2.840.113549.1.7.3"
        static let encryptedData = "1.2.840.113549.1.7.6"
        static let keyBag = "1.2.840.113549.1.12.10.1.1"
        static let shroudedKeyBag = "1.2.840.113549.1.12.10.1.2"
        static let certBag = "1.2.840.113549.1.12.10.1.3"
        static let safeContentsBag = "1.2.840.113549.1.12.10.1.6"
        static let pbes2 = "1.2.840.113549.1.5.13"
        static let pbkdf2 = "1.2.840.113549.1.5.12"
        static let pbmac1 = "1.2.840.113549.1.5.14"
        static let scrypt = "1.3.6.1.4.1.11591.4.11"
    }

    /// PKCS#12's own algorithms (RFC 7292, appendix C).
    private static let pkcs12PBE = [
        "1.2.840.113549.1.12.1.1": "sha1-rc4-128", "1.2.840.113549.1.12.1.2": "sha1-rc4-40",
        "1.2.840.113549.1.12.1.3": "sha1-3des", "1.2.840.113549.1.12.1.4": "sha1-2des",
        "1.2.840.113549.1.12.1.5": "sha1-rc2-128", "1.2.840.113549.1.12.1.6": "sha1-rc2-40",
    ]
    /// PKCS#5's first (RFC 8018, appendix A.3).
    private static let pbes1 = [
        "1.2.840.113549.1.5.1": "pbes1-md2-des", "1.2.840.113549.1.5.3": "pbes1-md5-des",
        "1.2.840.113549.1.5.4": "pbes1-md2-rc2", "1.2.840.113549.1.5.6": "pbes1-md5-rc2",
        "1.2.840.113549.1.5.10": "pbes1-sha1-des", "1.2.840.113549.1.5.11": "pbes1-sha1-rc2",
    ]
    /// PBES2's ciphers (RFC 8018, appendix B.2; NIST's AES).
    private static let ciphers = [
        "2.16.840.1.101.3.4.1.2": "aes128cbc", "2.16.840.1.101.3.4.1.22": "aes192cbc",
        "2.16.840.1.101.3.4.1.42": "aes256cbc", "2.16.840.1.101.3.4.1.6": "aes128gcm",
        "2.16.840.1.101.3.4.1.26": "aes192gcm", "2.16.840.1.101.3.4.1.46": "aes256gcm",
        "1.2.840.113549.3.7": "des3cbc", "1.3.14.3.2.7": "descbc", "1.2.840.113549.3.2": "rc2cbc",
    ]
    /// PBKDF2's PRFs (RFC 8018, appendix B.1).
    private static let prfs = [
        "1.2.840.113549.2.7": "sha1", "1.2.840.113549.2.8": "sha224", "1.2.840.113549.2.9": "sha256",
        "1.2.840.113549.2.10": "sha384", "1.2.840.113549.2.11": "sha512",
        "1.2.840.113549.2.12": "sha512t224", "1.2.840.113549.2.13": "sha512t256",
    ]
    /// The MAC's digests.
    private static let digests = [
        "1.3.14.3.2.26": "sha1", "2.16.840.1.101.3.4.2.4": "sha224", "2.16.840.1.101.3.4.2.1": "sha256",
        "2.16.840.1.101.3.4.2.2": "sha384", "2.16.840.1.101.3.4.2.3": "sha512",
        "2.16.840.1.101.3.4.2.5": "sha512t224", "2.16.840.1.101.3.4.2.6": "sha512t256",
        "1.2.840.113549.2.5": "md5",
    ]
}

/// DER, and the BER a PKCS#12 may be written in: definite lengths of up to
/// four bytes, indefinite ones, and OCTET STRINGs in pieces.
private final class BER {
    static let sequence: UInt8 = 0x30
    static let explicit0: UInt8 = 0xA0

    struct Element {
        let tag: UInt8
        /// From its tag to its end.
        let range: Range<Int>
        let content: Range<Int>
    }

    let bytes: [UInt8]
    /// Whether a length read was the indefinite one.
    private(set) var indefinite = false

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    /// The element at INDEX, which ends by LIMIT, the end of the bytes when
    /// left out.
    func element(at index: Int, limit: Int? = nil, depth: Int = 0) -> Element? {
        let limit = limit ?? bytes.count
        guard depth < 32, index >= 0, index + 2 <= limit else { return nil }
        let tag = bytes[index]
        // A tag of more than one byte: none in a PKCS#12.
        guard tag & 0x1F != 0x1F else { return nil }
        let first = bytes[index + 1]
        let start = index + 2
        switch first {
        case 0x00..<0x80:
            let end = start + Int(first)
            return end <= limit ? Element(tag: tag, range: index..<end, content: start..<end) : nil
        case 0x80:
            // The content's elements, then two bytes of zero.
            guard tag & 0x20 != 0 else { return nil }
            indefinite = true
            var at = start
            while at + 2 <= limit {
                if bytes[at] == 0, bytes[at + 1] == 0 {
                    return Element(tag: tag, range: index..<(at + 2), content: start..<at)
                }
                guard let child = element(at: at, limit: limit, depth: depth + 1) else { return nil }
                at = child.range.upperBound
            }
            return nil
        case 0x81...0x84:
            let count = Int(first & 0x7F)
            guard start + count <= limit else { return nil }
            let length = bytes[start..<(start + count)].reduce(0) { $0 << 8 | Int($1) }
            let end = start + count + length
            return end <= limit ? Element(tag: tag, range: index..<end, content: (start + count)..<end) : nil
        default:
            return nil
        }
    }

    /// The elements ELEMENT holds, in their order; nil if one does not read.
    func children(of element: Element) -> [Element]? {
        guard element.tag & 0x20 != 0 else { return nil }
        var found: [Element] = []
        var at = element.content.lowerBound
        while at < element.content.upperBound {
            guard let child = self.element(at: at, limit: element.content.upperBound) else { return nil }
            found.append(child)
            at = child.range.upperBound
        }
        return found
    }

    /// The bytes of ELEMENT, its tag and length included.
    func whole(_ element: Element) -> [UInt8] { Array(bytes[element.range]) }

    /// An OBJECT IDENTIFIER, dotted.
    func oid(_ element: Element) -> String? {
        guard element.tag == 0x06, !element.content.isEmpty, bytes[element.content.upperBound - 1] & 0x80 == 0 else {
            return nil
        }
        var arcs: [UInt64] = []
        var value: UInt64 = 0
        for byte in bytes[element.content] {
            guard value < 1 << 56 else { return nil }
            value = value << 7 | UInt64(byte & 0x7F)
            if byte & 0x80 == 0 {
                arcs.append(value)
                value = 0
            }
        }
        let first = arcs[0]
        let head: [UInt64] = first < 40 ? [0, first] : first < 80 ? [1, first - 40] : [2, first - 80]
        return (head + arcs.dropFirst()).map(String.init).joined(separator: ".")
    }

    /// An INTEGER, when it is positive and fits in 31 bits.
    func integer(_ element: Element) -> Int? {
        guard element.tag == 0x02, (1...5).contains(element.content.count), bytes[element.content.lowerBound] & 0x80 == 0 else {
            return nil
        }
        let value = bytes[element.content].reduce(0) { $0 << 8 | Int($1) }
        return value <= Int(Int32.max) ? value : nil
    }

    /// An OCTET STRING's bytes, BER's in pieces put back together.
    func octets(_ element: Element, depth: Int = 0) -> [UInt8]? {
        switch element.tag {
        case 0x04:
            return Array(bytes[element.content])
        case 0x24:
            guard depth < 8, let pieces = children(of: element) else { return nil }
            var all: [UInt8] = []
            for piece in pieces {
                guard let more = octets(piece, depth: depth + 1) else { return nil }
                all += more
            }
            return all
        default:
            return nil
        }
    }
}
