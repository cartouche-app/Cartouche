import XCTest
@testable import CartoucheCore

/// What a .p12 is made of, read without its password (CartoucheP12Shape):
/// from 26 November to 4 December 2026, iOS refused 52 imports of 12 new
/// copies as unreadable, and signing.imported could not tell which of a
/// PKCS#12's algorithms it did not read.
final class CartoucheP12ShapeTests: XCTestCase {
    func testOpenSSL3sDefaultIsAESWithPBKDF2AndSHA256() {
        // openssl pkcs12 -export, OpenSSL 3: what most certificate sellers'
        // tools write now.
        let shape = CartoucheP12Shape(Fixtures.modern)
        XCTAssertEqual(shape.key, "pbes2-sha256-aes256cbc")
        XCTAssertEqual(shape.certificates, "pbes2-sha256-aes256cbc")
        XCTAssertEqual(shape.mac, "sha256")
        XCTAssertEqual(shape.macIterations, 2048)
        XCTAssertEqual(shape.keyIterations, 2048)
        XCTAssertFalse(shape.indefinite)
        XCTAssertTrue(shape.complete)
        XCTAssertEqual(shape.kib, 2)
    }

    func testTheLegacyOneIs3DESAndRC2WithSHA1() {
        // openssl pkcs12 -export -legacy, as Keychain Access writes one.
        let shape = CartoucheP12Shape(Fixtures.legacy)
        XCTAssertEqual(shape.key, "sha1-3des")
        XCTAssertEqual(shape.certificates, "sha1-rc2-40")
        XCTAssertEqual(shape.mac, "sha1")
        XCTAssertEqual(shape.macIterations, 2048)
        XCTAssertEqual(shape.keyIterations, 2048)
        XCTAssertTrue(shape.complete)
    }

    func testCertificatesInTheClearAndAnotherMACAndRounds() {
        // -certpbe NONE -keypbe AES-128-CBC -macalg sha512 -iter 100000.
        let shape = CartoucheP12Shape(Fixtures.custom)
        XCTAssertEqual(shape.key, "pbes2-sha256-aes128cbc")
        XCTAssertEqual(shape.certificates, "plain")
        XCTAssertEqual(shape.mac, "sha512")
        XCTAssertEqual(shape.macIterations, 100_000)
        XCTAssertEqual(shape.keyIterations, 100_000)
        XCTAssertTrue(shape.complete)
    }

    func testAP12WithoutAMAC() {
        let shape = CartoucheP12Shape(Fixtures.nomac)
        XCTAssertEqual(shape.mac, "none")
        XCTAssertNil(shape.macIterations)
        XCTAssertEqual(shape.key, "pbes2-sha256-aes256cbc")
        XCTAssertTrue(shape.complete)
    }

    func testBERsIndefiniteLengthsAndOctetsInPieces() {
        // The first, re-encoded as Windows writes some: indefinite lengths,
        // and the contents' OCTET STRING in two pieces. OpenSSL reads it.
        let shape = CartoucheP12Shape(Fixtures.ber)
        XCTAssertTrue(shape.indefinite)
        XCTAssertTrue(shape.complete)
        XCTAssertEqual(shape.key, "pbes2-sha256-aes256cbc")
        XCTAssertEqual(shape.certificates, "pbes2-sha256-aes256cbc")
        XCTAssertEqual(shape.mac, "sha256")
        XCTAssertEqual(shape.macIterations, 2048)
    }

    func testAFileCutShortIsNotComplete() {
        for length in [0, 1, 2, 16, 700, Fixtures.modern.count - 1] {
            let shape = CartoucheP12Shape(Fixtures.modern.prefix(length))
            XCTAssertFalse(shape.complete, "\(length) bytes")
            XCTAssertEqual(shape.kib, (length + 1023) / 1024)
        }
        // Nor is anything else: a profile, a PEM, bytes.
        for data in [Data("-----BEGIN CERTIFICATE-----".utf8), Data(repeating: 0x30, count: 64), Data([0x30, 0x80])] {
            XCTAssertFalse(CartoucheP12Shape(data).complete)
        }
    }

    func testWhatSigningImportedSendsOfIt() {
        let shape = CartoucheP12Shape(Fixtures.custom)
        XCTAssertEqual(shape.fields, [
            "p12Key": .text("pbes2-sha256-aes128cbc"), "p12Certificates": .text("plain"), "p12Mac": .text("sha512"),
            "p12MacIterations": .number(100_000), "p12KeyIterations": .number(100_000), "p12KiB": .number(1),
        ])
        let ber = CartoucheP12Shape(Fixtures.ber).fields
        XCTAssertEqual(ber["p12Indefinite"], .flag(true))
        XCTAssertNil(ber["p12Complete"])
        XCTAssertEqual(CartoucheP12Shape(Fixtures.modern.prefix(700)).fields["p12Complete"], .flag(false))
        // Words the server takes as a field's name, and short texts.
        for (name, value) in shape.fields.merging(ber) { kept, _ in kept } {
            XCTAssertNotNil(name.range(of: "^[a-zA-Z][a-zA-Z0-9]{0,31}$", options: .regularExpression), name)
            if case .text(let text) = value { XCTAssertLessThanOrEqual(text.count, 32, name) }
        }
    }
}

/// Test certificates made for these tests alone with OpenSSL 3.0.13: a
/// P-256 key and its own certificate, "Cartouche test", password
/// `cartouche`.
private enum Fixtures {
    static func p12(_ base64: String) -> Data {
        Data(base64Encoded: base64.replacingOccurrences(of: "\n", with: ""))!
    }

    static let modern = p12("""
        MIIEHAIBAzCCA9IGCSqGSIb3DQEHAaCCA8MEggO/MIIDuzCCAnIGCSqGSIb3DQEHBqCCAmMwggJfAgEAMIICWAYJKoZIhvcNAQcB
        MFcGCSqGSIb3DQEFDTBKMCkGCSqGSIb3DQEFDDAcBAhKl18Bpk8SnAICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEFtr
        YGqwHP5nxz8ZC+m0mzOAggHwvha/qq13IGbd5DxzyPH0BMJvYE8J/v28jtdFEHE9IzV1UoKdbm+KUaJjtRdCWTw8+AYQSUwaurvW
        0EkunW5wO1d/ZWqki+Vp64UzZUZEBPEVUeUCm4aJ6nVmCjmhXczJSIHEDKSak4WpOZcC+9NJDAGGL8lbs3HMh88EkvVeL4Y7n/mF
        wimczn1yEQkMAikJlbR9LjD/zhmQaFF+O73C/tlCCCTE0rTmA8ASEbl3rK65y/rPJRwVvAykZ5BU7zDVracFXgbxIKAxXDwM8W3M
        bYMoMa0hbJ00YlvsPyI0m1FSZ07k0n9D7OmpK1F284nmRQQqTcWGJlT3YyMG6UIUYuqorlFpAKsWACY6MlOKH9RMZern6iMwo4GP
        CHgQx3s1Wpv1GRETgv8+aYhyK1NgWYdX5yVa5d0+fUkBDXeejvIAZXR9L8C4TgIdELb3Q//q3g4hf1C4WyqUXdqYh4IcdLNxIKw4
        Gyz3TguE075+3zOPUub5pwDU3HugZzzKX5xjNBRo76t4w2KO5UBQ2Kx96hkF8XbBRpJJZDe8+6mMqipkT+0y/uNbHNiRJShYNNEl
        cNwolaVL8BWPcCm3HLCh1brc2uSLBgzG3n4MjjG8BpHkfMAjUrZX3S2Uw/8bQYnk0xq1B7SsF96ggSaz/U19lzCCAUEGCSqGSIb3
        DQEHAaCCATIEggEuMIIBKjCCASYGCyqGSIb3DQEMCgECoIHvMIHsMFcGCSqGSIb3DQEFDTBKMCkGCSqGSIb3DQEFDDAcBAixFkw1
        sqdxjQICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEPShJupfp3DbjC0WjPPKHmMEgZBYockuuZg7yOwD50/3jFKu7Ro+
        BDoNBD4MX2atMngHIiBhvIRqyVaJe3P/BRq8Jr09WNaIAqA8i7qK+t7Zx9c5m6wX8NnJolV5yDYrotX5RBPkTlWtkQ8AmoLALjcG
        xr8GtM8Ybk4HfahoRnCHggT73p9T9W3o4GgW0dAuaVNsZb5Xham+liHwjzuVe8wrHF8xJTAjBgkqhkiG9w0BCRUxFgQUNAKnZpF0
        hU3X9GAnEGe4XCQjyb0wQTAxMA0GCWCGSAFlAwQCAQUABCCtyP4xvYsaH5IktYlIWe6T07iBrKyaUZQGjwlXbILfhwQIWae9ka9g
        OqwCAggA
        """)

    static let legacy = p12("""
        MIIDigIBAzCCA1AGCSqGSIb3DQEHAaCCA0EEggM9MIIDOTCCAi8GCSqGSIb3DQEHBqCCAiAwggIcAgEAMIICFQYJKoZIhvcNAQcB
        MBwGCiqGSIb3DQEMAQYwDgQIhttm1J0JNWYCAggAgIIB6F/JIi3CCFfIFvHMtgGE91DjW8PZYK0Lv/0QsiKd905fumEkmiWRTRUR
        S0NBRIy9ywsIZjuCh8RaPza+Hs+z5No6yl1wvHC3QckvucTRJFJLoVWd2pyBV2FyF9EJ+6+TOy5JlPPJq4LpCM1N0/yxJHFul6tj
        QIf5Nf/Sz9dBoYkYFdeglD9gRaC2JXEHZYIeg/xkAKr4htB4E7YuwCRZHnmO+oJqbiP4CHKR2S6BYx2sB5yriRktPE7paQcS2Xhm
        RIC7OlOlAMSwOJPiVRxbFodka26CiNu6GYQPIyt7HejAmiUmk4edvW/66W/1E2vdxj6VcqSFQqNNlvdiPcvcf37s2RfKZY4hPZmq
        j1Dj8/oBTK+vdBwcIQJjZb+vUG8khYo5/h017ZmhpNRqBvr92VxsQ+BHaR1R12XuWkArsw8Yz9XSa3dprpw8aCP/q71fUjNTHoOP
        vCVVU6SFykv2iCG4FL0khIx5+9VIKypj4OnlqrvGeXRMz/NgEZOlwblLggYYIv200RHsYLqltSNwwEd14qa3KFbHSMAdFNEdCm8V
        EzFiCOB3x67yYaHSuag/1vbR0/O/jn+NwPQuFZKziVRvgaHYYY+c7Vy6hxq2ngwI6C0Q5wrAlaacgLCPmVyQHHR8mg0pmZR6MIIB
        AgYJKoZIhvcNAQcBoIH0BIHxMIHuMIHrBgsqhkiG9w0BDAoBAqCBtDCBsTAcBgoqhkiG9w0BDAEDMA4ECFf+CTvNm8PmAgIIAASB
        kJ11CgxJeMmCe1iSfBIbUmHOXA01Zfmrf/21D8rnBouRwOfvQj3JUi3WnkXBFzN8Uz4dYjKmf0rmAphUTyF7j9wy/0cYqngIsRBx
        yHQBG6N43bS7S6RLQeyuC47aboAbkBH/Z6mc2mgXJNFycB2lvm7zXJYzIpUt+AqUEGgxhFvP2s/DH+zK6MimSPrHfUnWzTElMCMG
        CSqGSIb3DQEJFTEWBBQ0AqdmkXSFTdf0YCcQZ7hcJCPJvTAxMCEwCQYFKw4DAhoFAAQUSRJ5DMPusDwGqE1XBxOCTqKN9OYECFtl
        kZPRkC7dAgIIAA==
        """)

    static let custom = p12("""
        MIIDwwIBAzCCA1gGCSqGSIb3DQEHAaCCA0kEggNFMIIDQTCCAfcGCSqGSIb3DQEHAaCCAegEggHkMIIB4DCCAdwGCyqGSIb3DQEM
        CgEDoIIBpDCCAaAGCiqGSIb3DQEJFgGgggGQBIIBjDCCAYgwggEtoAMCAQICFG5IzfntRqFKRHFcCYT12IPl7mgbMAoGCCqGSM49
        BAMCMBkxFzAVBgNVBAMMDkNhcnRvdWNoZSB0ZXN0MB4XDTI2MTIwNDIzMTU1N1oXDTM2MTIwMTIzMTU1N1owGTEXMBUGA1UEAwwO
        Q2FydG91Y2hlIHRlc3QwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAASeaiqeA5J/+l27aN2LIugaXY0AN5Ky8AO5Jvwa1+Qitxyb
        G52Ku+n6tYJmTO7uq7st7k6OrHoU2dtRbTtFq3rjo1MwUTAdBgNVHQ4EFgQUswXmCp+k9pzOemBnQRCPQ380bD0wHwYDVR0jBBgw
        FoAUswXmCp+k9pzOemBnQRCPQ380bD0wDwYDVR0TAQH/BAUwAwEB/zAKBggqhkjOPQQDAgNJADBGAiEAlO35VvbCmG00LAUNBg3i
        /t0FhCa4vYNGhE4pxfP2b4MCIQC3yZseEKfRaJ+bk253L7PEufiHnJ0UIyrjwgV/V1CmkDElMCMGCSqGSIb3DQEJFTEWBBQ0Aqdm
        kXSFTdf0YCcQZ7hcJCPJvTCCAUIGCSqGSIb3DQEHAaCCATMEggEvMIIBKzCCAScGCyqGSIb3DQEMCgECoIHwMIHtMFgGCSqGSIb3
        DQEFDTBLMCoGCSqGSIb3DQEFDDAdBAhM2yNu5betnAIDAYagMAwGCCqGSIb3DQIJBQAwHQYJYIZIAWUDBAECBBAhGGJd08vE+LN7
        vTaLyDTMBIGQpZgd9gJG1mGWLzGEJMrIS/XxNmblvkWfpiTsQDe0qJsPiaiSo3nzQ/HyvkfOyW95atnCq5GLzvg6fLtBeOOz8kU/
        tLnePhBxBwZAoI4Zpd+7x7ffe9VjGdLGswCxhVPqjNOhCrxAxVxhMeZzdJ+I8/KQ6UEGhZ5BPJQ61LtokGO2OOp5OgU/Yb4Crt7g
        I0NkMSUwIwYJKoZIhvcNAQkVMRYEFDQCp2aRdIVN1/RgJxBnuFwkI8m9MGIwUTANBglghkgBZQMEAgMFAARA4SHsnaUO7XHhX88b
        t7E/AX9WXg71Cim672EscfGIXFwCW+igJusMTlEQY/7nxSTiH/sPlH18qauoR5ieiwKkOQQIESPlhGpts74CAwGGoA==
        """)

    static let nomac = p12("""
        MIIDXgIBAzCCA1cGCSqGSIb3DQEHAaCCA0gEggNEMIIDQDCCAfcGCSqGSIb3DQEHAaCCAegEggHkMIIB4DCCAdwGCyqGSIb3DQEM
        CgEDoIIBpDCCAaAGCiqGSIb3DQEJFgGgggGQBIIBjDCCAYgwggEtoAMCAQICFG5IzfntRqFKRHFcCYT12IPl7mgbMAoGCCqGSM49
        BAMCMBkxFzAVBgNVBAMMDkNhcnRvdWNoZSB0ZXN0MB4XDTI2MTIwNDIzMTU1N1oXDTM2MTIwMTIzMTU1N1owGTEXMBUGA1UEAwwO
        Q2FydG91Y2hlIHRlc3QwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAASeaiqeA5J/+l27aN2LIugaXY0AN5Ky8AO5Jvwa1+Qitxyb
        G52Ku+n6tYJmTO7uq7st7k6OrHoU2dtRbTtFq3rjo1MwUTAdBgNVHQ4EFgQUswXmCp+k9pzOemBnQRCPQ380bD0wHwYDVR0jBBgw
        FoAUswXmCp+k9pzOemBnQRCPQ380bD0wDwYDVR0TAQH/BAUwAwEB/zAKBggqhkjOPQQDAgNJADBGAiEAlO35VvbCmG00LAUNBg3i
        /t0FhCa4vYNGhE4pxfP2b4MCIQC3yZseEKfRaJ+bk253L7PEufiHnJ0UIyrjwgV/V1CmkDElMCMGCSqGSIb3DQEJFTEWBBQ0Aqdm
        kXSFTdf0YCcQZ7hcJCPJvTCCAUEGCSqGSIb3DQEHAaCCATIEggEuMIIBKjCCASYGCyqGSIb3DQEMCgECoIHvMIHsMFcGCSqGSIb3
        DQEFDTBKMCkGCSqGSIb3DQEFDDAcBAglPRNdw/5VSgICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEJlHa3Rt8yOjV3am
        htT4Y1gEgZA+ExgG7fiCAXlYh3PHycfZ/klkEqqpoOPMeZZSeCoYSqqlaHEdmKSjRdavAzNMvPgxVt6n6CZ6GQk6z4ovu6rUCCTE
        q9sl/42kKaPir3PS0zezCMrraOb1y33fBhXA8iNxqQqwar0uHv3ft5t6mLAt2tWJZWTXMxZ7np7v/xzXHB+n9Kj8kzq5X6K6y35J
        YRYxJTAjBgkqhkiG9w0BCRUxFgQUNAKnZpF0hU3X9GAnEGe4XCQjyb0=
        """)

    static let ber = p12("""
        MIACAQMwgAYJKoZIhvcNAQcBoIAkgASCAd8wggO7MIICcgYJKoZIhvcNAQcGoIICYzCCAl8CAQAwggJYBgkqhkiG9w0BBwEwVwYJ
        KoZIhvcNAQUNMEowKQYJKoZIhvcNAQUMMBwECEqXXwGmTxKcAgIIADAMBggqhkiG9w0CCQUAMB0GCWCGSAFlAwQBKgQQW2tgarAc
        /mfHPxkL6bSbM4CCAfC+Fr+qrXcgZt3kPHPI8fQEwm9gTwn+/byO10UQcT0jNXVSgp1ub4pRomO1F0JZPDz4BhBJTBq6u9bQSS6d
        bnA7V39laqSL5WnrhTNlRkQE8RVR5QKbhonqdWYKOaFdzMlIgcQMpJqThak5lwL700kMAYYvyVuzccyHzwSS9V4vhjuf+YXCKZzO
        fXIRCQwCKQmVtH0uMP/OGZBoUX47vcL+2UIIJMTStOYDwBIRuXesrrnL+s8lHBW8DKRnkFTvMNWtpwVeBvEgoDFcPAzxbcxtgygx
        rSFsnTRiW+w/IjSbUVJnTuTSf0Ps6akrUXbzieZFBCpNxYYmVPdjIwbpQhRi6qiuUWkAqxYAJjoyU4of1Exl6ufqIzCjgY8IeBDH
        ezVam/UZEROC/z5piHIrU2BZh1fnJVrl3T59SQENd56O8gBldH0vwLhOAh0QtvdD/+reDiF/UASCAeC4WyqUXdqYh4IcdLNxIKw4
        Gyz3TguE075+3zOPUub5pwDU3HugZzzKX5xjNBRo76t4w2KO5UBQ2Kx96hkF8XbBRpJJZDe8+6mMqipkT+0y/uNbHNiRJShYNNEl
        cNwolaVL8BWPcCm3HLCh1brc2uSLBgzG3n4MjjG8BpHkfMAjUrZX3S2Uw/8bQYnk0xq1B7SsF96ggSaz/U19lzCCAUEGCSqGSIb3
        DQEHAaCCATIEggEuMIIBKjCCASYGCyqGSIb3DQEMCgECoIHvMIHsMFcGCSqGSIb3DQEFDTBKMCkGCSqGSIb3DQEFDDAcBAixFkw1
        sqdxjQICCAAwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEPShJupfp3DbjC0WjPPKHmMEgZBYockuuZg7yOwD50/3jFKu7Ro+
        BDoNBD4MX2atMngHIiBhvIRqyVaJe3P/BRq8Jr09WNaIAqA8i7qK+t7Zx9c5m6wX8NnJolV5yDYrotX5RBPkTlWtkQ8AmoLALjcG
        xr8GtM8Ybk4HfahoRnCHggT73p9T9W3o4GgW0dAuaVNsZb5Xham+liHwjzuVe8wrHF8xJTAjBgkqhkiG9w0BCRUxFgQUNAKnZpF0
        hU3X9GAnEGe4XCQjyb0AAAAAAAAwQTAxMA0GCWCGSAFlAwQCAQUABCCtyP4xvYsaH5IktYlIWe6T07iBrKyaUZQGjwlXbILfhwQI
        Wae9ka9gOqwCAggAAAA=
        """)
}
