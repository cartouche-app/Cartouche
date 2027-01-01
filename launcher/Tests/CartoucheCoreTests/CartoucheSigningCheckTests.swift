import XCTest
@testable import CartoucheCore

/// Why a certificate the player chose does not go in, told apart
/// (CartoucheSigningCheck.swift): up to 0.13.1, all of the key's said the
/// same, "Check its password, and that the .p12 holds its private key".
final class CartoucheSigningCheckTests: XCTestCase {
    /// The first bytes of a PKCS#12, a SEQUENCE whose first value is the
    /// INTEGER 3, with a length of LENGTH, as encoded.
    private func pkcs12(length: [UInt8]) -> Data {
        Data([0x30] + length + [0x02, 0x01, 0x03, 0x30, 0x80] + [UInt8](repeating: 0, count: 32))
    }

    func testAPKCS12IsOneWhateverItsLengthsEncoding() {
        // A length of one byte, of two (as most are), of three, and BER's
        // indefinite length, which Java's keytool writes.
        for length: [UInt8] in [[0x7F], [0x82, 0x0A, 0x52], [0x83, 0x01, 0x00, 0x00], [0x80], [0x81, 0xF0]] {
            XCTAssertNil(CartoucheSigningTrouble.ofFile(pkcs12(length: length)), "length \(length)")
        }
    }

    func testAProfileChosenAsTheCertificateIsSaidSo() {
        // A CMS envelope, signedData's OID, then the property list.
        let profile = Data([0x30, 0x80, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02, 0xA0, 0x80])
            + Data(#"<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>Name</key><string>Kart</string></dict></plist>"#.utf8)
        XCTAssertEqual(CartoucheSigningTrouble.ofFile(profile), .profileFile)
    }

    func testAZipIsSaidSo() {
        // As a certificate seller sends one, with the profile and the
        // password beside the .p12.
        XCTAssertEqual(CartoucheSigningTrouble.ofFile(Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 0x00, 0x00, 0x08, 0x00])), .zipFile)
        XCTAssertEqual(CartoucheSigningTrouble.ofFile(Data([0x50, 0x4B, 0x05, 0x06] + [UInt8](repeating: 0, count: 18))), .zipFile)
    }

    func testAnythingElseIsNotACertificate() {
        // A certificate alone (.cer): a SEQUENCE of a SEQUENCE, no INTEGER 3.
        let cer = Data([0x30, 0x82, 0x05, 0xD0, 0x30, 0x82, 0x04, 0xB8, 0xA0, 0x03, 0x02, 0x01, 0x02])
        let pem = Data("-----BEGIN CERTIFICATE-----\nMIIF0DCCBLigAwIBAgIQ\n".utf8)
        let password = Data("password: cartouche\n".utf8)
        let version2 = Data([0x30, 0x82, 0x01, 0x00, 0x02, 0x01, 0x02, 0x30])
        for data in [cer, pem, password, version2, Data([0x30]), Data([0x30, 0x85, 0, 0, 0, 0, 0x02, 0x01, 0x03])] {
            XCTAssertEqual(CartoucheSigningTrouble.ofFile(data), .notCertificate, "\(Array(data.prefix(8)))")
        }
    }

    func testWhatIOSAnswersThePasswordAndTheKey() {
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: 0, identities: 1, password: "cartouche"))
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: 0, identities: 1, password: ""), "a .p12 without a password")
        XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: 0, identities: 0, password: "cartouche"), .noPrivateKey)
        // errSecAuthFailed, errSecPkcs12VerifyFailure, errSecPassphraseRequired.
        for status: Int32 in [-25293, -25264, -25260] {
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: status, identities: 0, password: "Cartouche"), .wrongPassword)
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: status, identities: 0, password: ""), .passwordNeeded)
        }
        // errSecDecode, errSecUnknownFormat: damaged, or cut short.
        for status: Int32 in [-26275, -25257, -50] {
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: status, identities: 0, password: "cartouche"), .unreadableKey)
        }
    }

    func testWhatTheSignerOpensGoesInWhereIOSDoesNot() {
        // The tour of 4 December: iOS answered errSecDecode to 44 imports of
        // 9 new copies, once the file's MAC had taken the password, and the
        // signing app that signed Cartouche with that .p12 had read it, as
        // the signer the games are signed with does.
        for status: Int32 in [-26275, -25257, -50] {
            XCTAssertNil(CartoucheSigningTrouble.ofKey(status: status, identities: 0, password: "cartouche", signer: .opened))
        }
        // A MAC iOS does not compute looks to it like a wrong password.
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: -25293, identities: 0, password: "cartouche", signer: .opened))
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: -25293, identities: 0, password: "", signer: .opened))
        // iOS opens it, without the certificate and its key the signer finds.
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: 0, identities: 0, password: "cartouche", signer: .opened))
    }

    func testTheSignerTellsAWrongPasswordIOSCouldNot() {
        // errSecDecode said "damaged" to a password that was not the .p12's.
        XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -26275, identities: 0, password: "Cartouche", signer: .password),
                       .wrongPassword)
        XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -26275, identities: 0, password: "", signer: .password),
                       .passwordNeeded)
        XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -26275, identities: 0, password: "cartouche", signer: .noKey),
                       .noPrivateKey)
    }

    func testWithoutTheSignerWhatIOSAnsweredStands() {
        for signer: CartoucheSignerAnswer? in [nil, .unreadable, .unavailable] {
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -26275, identities: 0, password: "cartouche", signer: signer),
                           .unreadableKey)
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -25293, identities: 0, password: "Cartouche", signer: signer),
                           .wrongPassword)
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: -25293, identities: 0, password: "", signer: signer),
                           .passwordNeeded)
            XCTAssertEqual(CartoucheSigningTrouble.ofKey(status: 0, identities: 0, password: "cartouche", signer: signer),
                           .noPrivateKey)
        }
        // What iOS opens goes in, whatever else answered.
        XCTAssertNil(CartoucheSigningTrouble.ofKey(status: 0, identities: 1, password: "", signer: .password))
    }

    func testTheSignersAnswerIsItsStatus() {
        // app/patches/livecontainer/0020: 0 opened, 1 unreadable, 2 the MAC
        // refuses the password, 3 no certificate with its key; -1, what
        // Cartouche's call starts from, when LiveContainer did not answer.
        let answers: [Int32: CartoucheSignerAnswer] = [0: .opened, 1: .unreadable, 2: .password, 3: .noKey,
                                                        -1: .unavailable, 4: .unavailable]
        for (status, answer) in answers {
            XCTAssertEqual(CartoucheSignerAnswer(status: status), answer, "\(status)")
        }
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let patch = here.appendingPathComponent("../../../app/patches/livecontainer").standardizedFileURL
        let names = (try? FileManager.default.contentsOfDirectory(atPath: patch.path)) ?? []
        let file = names.first { $0.hasPrefix("0020-") }
        XCTAssertNotNil(file, "the signer's reader is LiveContainer's patch 0020")
        if let file, let text = try? String(contentsOf: patch.appendingPathComponent(file), encoding: .utf8) {
            // Up to December 2026 zsign's OpenSSL answered, in C (status = N,
            // *status = -1 when zsign did not load); since January 2027
            // LiveContainer's own parser answers, in Swift.
            for status in ["status.pointee = 0", "status.pointee = 1", "status.pointee = 2", "status.pointee = 3"] {
                XCTAssertTrue(text.contains(status), status)
            }
        }
        let call = here.appendingPathComponent("../../Sources/CartoucheImportedSigning.swift").standardizedFileURL
        let source = (try? String(contentsOf: call, encoding: .utf8)) ?? ""
        XCTAssertTrue(source.contains("var status: Int32 = -1\n        let certificate: Data? = LCUtils.getCertificate(withKeyData:"),
                      "Cartouche's call starts from -1, unavailable, which a LiveContainer that did not answer leaves")
    }

    func testTheOutcomesAreTheTelemetrysNames() throws {
        // signing.imported's outcome (telemetry/README.md): a name a
        // programmer gave, as the server takes one, which the README tells.
        let all = CartoucheSigningTrouble.allCases
        XCTAssertEqual(all.count, 15)
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../telemetry/README.md").standardizedFileURL
        let readme = try String(contentsOf: url, encoding: .utf8)
        let row = try XCTUnwrap(readme.components(separatedBy: "\n").first { $0.hasPrefix("| `\(CartoucheSigningMeasure.event)` |") })
        for trouble in all {
            XCTAssertNotNil(trouble.rawValue.range(of: "^[a-zA-Z][a-zA-Z0-9]{0,31}$", options: .regularExpression), trouble.rawValue)
            XCTAssertTrue(row.contains("`\(trouble.rawValue)`"), "signing.imported's row should tell \(trouble.rawValue)")
        }
        XCTAssertEqual(Set(all.map(\.rawValue)).count, all.count)
        // Up to 0.23.0, the import threw these two by their names alone.
        XCTAssertEqual(CartoucheSigningTrouble.reinstall.rawValue, "reinstall")
        XCTAssertEqual(CartoucheSigningTrouble.refused.rawValue, "refused")
    }

    /// Under each refusal, where the right file is, or how to get it
    /// (decision 236): from 11 November to 20 December 2026, 9 of the 28
    /// copies refused for want of the password never got through, nor 5 of
    /// the 7 that chose the profile in the .p12's place, each told what was
    /// wrong and not where the right file was.
    func testEachRefusalSaysWhereTheRightFileIs() {
        let expected: [CartoucheSigningTrouble: (onIPhone: CartoucheSigningHint, fromComputer: CartoucheSigningHint)] = [
            .profileFile: (.besideTheProfile, .besideTheProfile),
            .zipFile: (.passwordInTheZip, .passwordInTheZip),
            .notCertificate: (.whereTheP12Is, .whereTheP12Is),
            .passwordNeeded: (.whereThePassword, .whereThePassword),
            .wrongPassword: (.whereThePassword, .whereThePassword),
            .noPrivateKey: (.exportAgain, .exportAgain),
            .unreadableKey: (.downloadAgain, .downloadAgain),
            .signerRefused: (.exportAgain, .exportAgain),
            // Signed on the iPhone, the profile is the signing app's to put
            // in Cartouche; installed from a computer, the player chooses it.
            .noOwnProfile: (.signAgainWithProfile, .profileBesideTheP12),
            .ownProfileUnreadable: (.signAgainWithProfile, .profileBesideTheP12),
            .expired: (.validProfile, .validProfile),
            .invalidProfile: (.profileBesideTheP12, .profileBesideTheP12),
            .mismatch: (.profileBesideTheP12, .profileBesideTheP12),
            .reinstall: (.certificateSignedWith, .certificateInstalledWith),
            .refused: (.newCertificate, .newCertificate),
        ]
        XCTAssertEqual(Set(expected.keys), Set(CartoucheSigningTrouble.allCases))
        for (trouble, hints) in expected {
            XCTAssertEqual(trouble.hint(onIPhone: true), hints.onIPhone, "\(trouble) signed on the iPhone")
            XCTAssertEqual(trouble.hint(onIPhone: false), hints.fromComputer, "\(trouble) installed from a computer")
        }
        // Each hint says something one refusal or another needs.
        let said = Set(CartoucheSigningTrouble.allCases.flatMap { [$0.hint(onIPhone: true), $0.hint(onIPhone: false)] })
        XCTAssertEqual(said, Set(CartoucheSigningHint.allCases))
    }

    func testSigningImportedSaysTheNumberIOSAnswered() throws {
        // The tour of 27 November: 8 imports refused as unreadableKey on 3
        // new copies in iOS 27.0, without what iOS answered. Up to 0.16.2,
        // signing.imported sent only `via` and `outcome`.
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "setup", outcome: "unreadableKey", status: -26275),
                       ["via": .text("setup"), "outcome": .text("unreadableKey"), "status": .number(-26275)])
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "setup", outcome: "wrongPassword", status: -25293)["status"], .number(-25293))
        // iOS opened it (0), or the import never asked it: no number.
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "setup", outcome: "noPrivateKey", status: 0),
                       ["via": .text("setup"), "outcome": .text("noPrivateKey")])
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "installer", outcome: "imported", status: nil),
                       ["via": .text("installer"), "outcome": .text("imported")])
        // The server takes it, and telemetry/README.md tells it.
        let context = CartoucheTelemetryContext(install: "8c1f6c2e-7a2f-4e19-8c3d-2f6a9b0e1d7c", cartouche: "0.16.2",
                                                device: "iPhone18,2", ios: "27.0", language: "en")
        let fields = CartoucheSigningMeasure.fields(via: "setup", outcome: "unreadableKey", status: -26275)
        let report = CartoucheEventReport(id: "3d9b2f5e-0000-4000-8000-000000000001", seq: 1, context: context,
                                          name: CartoucheSigningMeasure.event, fields: fields)
        XCTAssertEqual(report?.fields, fields)
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../telemetry/README.md").standardizedFileURL
        let readme = try String(contentsOf: url, encoding: .utf8)
        let row = try XCTUnwrap(readme.components(separatedBy: "\n").first { $0.hasPrefix("| `\(CartoucheSigningMeasure.event)` |") })
        XCTAssertTrue(row.contains("`status`"), "signing.imported's row should tell status")
    }

    func testSigningImportedSaysHowTheP12WasRead() throws {
        // A .p12 iOS refused that the signer opened: it went in, and what iOS
        // answered still leaves, with the signer's answer.
        let opened = CartoucheP12Reading(shape: nil, status: -26275, signer: .opened)
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "setup", outcome: "imported", status: nil, reading: opened),
                       ["via": .text("setup"), "outcome": .text("imported"), "status": .number(-26275),
                        "signer": .text("opened")])
        // iOS opened it: neither its 0 nor a signer.
        let ios = CartoucheP12Reading(shape: nil, status: 0, signer: nil)
        XCTAssertEqual(CartoucheSigningMeasure.fields(via: "installer", outcome: "imported", status: nil, reading: ios),
                       ["via": .text("installer"), "outcome": .text("imported")])
        // The file's shape goes with them, and never over via or outcome.
        var shape = CartoucheP12Shape(Data())
        shape.key = "pbes2-sha256-aes256cbc"
        let fields = CartoucheSigningMeasure.fields(via: "setup", outcome: "unreadableKey", status: -26275,
                                                    reading: CartoucheP12Reading(shape: shape, status: -26275, signer: .unreadable))
        XCTAssertEqual(fields["p12Key"], .text("pbes2-sha256-aes256cbc"))
        XCTAssertEqual(fields["signer"], .text("unreadable"))
        XCTAssertEqual(fields["outcome"], .text("unreadableKey"))
        XCTAssertLessThanOrEqual(fields.count, CartoucheEventReport.maximumFields)
        // telemetry/README.md tells them.
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../telemetry/README.md").standardizedFileURL
        let readme = try String(contentsOf: url, encoding: .utf8)
        let row = try XCTUnwrap(readme.components(separatedBy: "\n").first { $0.hasPrefix("| `\(CartoucheSigningMeasure.event)` |") })
        for name in fields.keys {
            XCTAssertTrue(row.contains("`\(name)`"), "signing.imported's row should tell \(name)")
        }
    }
}
