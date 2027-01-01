import Foundation
import Security

enum CartoucheImportedSigning {
    static let handoffName = "CartoucheSigning.plist"
    private static let account = "Cartouche.importedSigning.material"

    /// How Cartouche was signed: with the player's Apple ID, or with their
    /// own certificate, by the Cartouche Installer or on the iPhone
    /// (CartoucheOwnSignature.swift).
    static var mode: CartoucheSigningMode {
        #if CARTOUCHE_GALLERY
        return GalleryState.signing
        #else
        return CartoucheSigningMode(info: Bundle.main.infoDictionary ?? [:])
        #endif
    }
    static var isImportedInstall: Bool { mode.isImported }
    /// Signed by a signing app on the iPhone, from the IPA for the player's
    /// own certificate: the player gives Cartouche the certificate alone,
    /// and Cartouche reads the profile the signing app put in it.
    static var isSignedOnIPhone: Bool { mode == .iPhone }
    /// Cartouche's IPA for an Apple ID that a signing app signed, without
    /// its app group: the Apple ID's sign-in cannot work, and the setup and
    /// the guide say to sign the IPA for the player's own certificate
    /// instead (CartoucheOwnSignature.swift).
    static var isSignedElsewhere: Bool { mode.isSignedElsewhere(hasAppGroup: LCSharedUtils.appGroupPath() != nil) }
    /// Cartouche's version (app/config.env).
    static var cartoucheVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }
    /// The IPA for the player's own certificate of this version, among
    /// Cartouche's releases on GitHub.
    static var ownCertificateIPA: URL? { CartoucheRelease.ownCertificateIPA(version: cartoucheVersion) }
    /// The profile Cartouche was signed with, which iOS installed it with.
    static var ownProfile: Data? {
        #if CARTOUCHE_GALLERY
        return GalleryState.ownProfile
        #else
        return try? Data(contentsOf: Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision"))
        #endif
    }
    static var isSelected: Bool {
        isImportedInstall
    }
    static var accountSigningDisabled: Bool { isImportedInstall }
    static var material: CartoucheSigningMaterial? {
        #if CARTOUCHE_GALLERY
        // The certificate in place once the gallery's setup is done.
        if GalleryState.setupDone { return CartoucheSigningMaterial(certificate: Data([0x30]), password: "", profile: Data()) }
        #endif
        return CartoucheStoreKeychain.data(account).flatMap {
            try? PropertyListDecoder().decode(CartoucheSigningMaterial.self, from: $0)
        }
    }

    /// Update atomically so a keychain failure preserves the previous import.
    private static func save(_ data: Data) -> Bool {
        guard let service = CartoucheStoreKeychain.service else { return false }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: account]
        let values: [String: Any] = [kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        return SecItemAdd(query.merging(values) { _, new in new } as CFDictionary, nil) == errSecSuccess
    }

    /// Takes the certificate, its password and the profile it goes with
    /// into the keychain, once iOS has run what LiveContainer signs with
    /// them. Signed on the iPhone, the profile is Cartouche's own. Returns
    /// how the .p12 was read, which an ImportError carries too, for
    /// signing.imported.
    @MainActor @discardableResult
    static func importMaterial(_ material: CartoucheSigningMaterial) async throws -> CartoucheP12Reading {
        var reading = CartoucheP12Reading()
        do {
            try await importMaterial(material, reading: &reading)
            return reading
        } catch var error as ImportError {
            error.reading = reading
            throw error
        }
    }

    @MainActor
    private static func importMaterial(_ material: CartoucheSigningMaterial, reading: inout CartoucheP12Reading) async throws {
        let onIPhone = isSignedOnIPhone
        guard isImportedInstall else { throw ImportError(.reinstall, onIPhone: onIPhone) }
        if #available(iOS 17.0, *) {
            guard CartoucheAccount.shared.phase == nil, CartoucheUpdates.shared.phase == nil else {
                throw ImportError(message: CartoucheText.signingWait, kind: "busy")
            }
        }
        // What the file is, then what iOS says of its password and its key,
        // each in words of its own (CartoucheSigningCheck.swift).
        if let trouble = CartoucheSigningTrouble.ofFile(material.certificate) {
            throw ImportError(trouble, onIPhone: onIPhone)
        }
        reading.shape = CartoucheP12Shape(material.certificate)
        let (status, identities) = openPKCS12(material)
        reading.status = status
        // iOS does not open every .p12 that signing apps read: the signer
        // the games are signed with, which reads them as they do, is asked
        // then, and its certificate taken when it opens it.
        let signer = status == 0 && !identities.isEmpty ? nil : openWithSigner(material)
        reading.signer = signer?.answer
        if let trouble = CartoucheSigningTrouble.ofKey(status: status, identities: identities.count,
                                                       password: material.password, signer: signer?.answer) {
            throw ImportError(trouble, onIPhone: onIPhone, status: status)
        }
        let certificateDER: Data
        if status == 0, let identity = identities.first {
            var certificate: SecCertificate?
            guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate else {
                throw ImportError(.noPrivateKey, onIPhone: onIPhone)
            }
            certificateDER = SecCertificateCopyData(certificate) as Data
        } else if let read = signer?.certificate {
            certificateDER = read
        } else {
            throw ImportError(.unreadableKey, onIPhone: onIPhone, status: status)
        }
        guard let team = LCUtils.getCertTeamId(withKeyData: material.certificate, password: material.password) else {
            throw ImportError(.signerRefused, onIPhone: onIPhone)
        }
        guard let hostProfile = ownProfile else { throw ImportError(.noOwnProfile, onIPhone: onIPhone) }
        #if CARTOUCHE_GALLERY
        let hostTeam = team
        #else
        let hostTeam = LCSharedUtils.teamIdentifier() ?? ""
        #endif
        do {
            try material.validate(certificateDER: certificateDER, team: team, hostTeam: hostTeam, hostProfile: hostProfile)
        } catch CartoucheSigningMaterial.Problem.reinstall {
            throw ImportError(.reinstall, onIPhone: onIPhone)
        } catch CartoucheSigningMaterial.Problem.mismatch where onIPhone {
            // Cartouche's own profile does not list this certificate: it is
            // not the one the signing app signed Cartouche with.
            throw ImportError(.reinstall, onIPhone: onIPhone)
        } catch CartoucheSigningMaterial.Problem.mismatch {
            throw ImportError(.mismatch, onIPhone: onIPhone)
        } catch CartoucheSigningMaterial.Problem.expired {
            throw ImportError(.expired, onIPhone: onIPhone)
        } catch {
            throw ImportError(onIPhone ? .ownProfileUnreadable : .invalidProfile, onIPhone: onIPhone)
        }
        guard await CartoucheCertificate.works(candidate: material) else { throw ImportError(.refused, onIPhone: onIPhone) }
        guard save(try PropertyListEncoder().encode(material)) else {
            throw ImportError(message: CartoucheText.signInKeychainFailed, kind: "keychain")
        }
        LCSharedUtils.setCartoucheSigningCandidate(nil)
        // Only a timestamp is persisted in engine preferences. Credentials
        // are read directly from the keychain by the patched accessors.
        LCUtils.appGroupUserDefault.set(Date(), forKey: "LCCertificateUpdateDate")
    }

    /// What iOS answers MATERIAL's .p12 and password: its status, and the
    /// identities it holds, each a certificate with its private key.
    private static func openPKCS12(_ material: CartoucheSigningMaterial) -> (status: OSStatus, identities: [SecIdentity]) {
        #if CARTOUCHE_GALLERY
        // What iOS would answer the gallery's stand-in for a .p12 (work:
        // signing-wrong-password).
        if let status = GalleryState.pkcs12Status { return (status, []) }
        #endif
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: material.password] as CFDictionary
        let status = SecPKCS12Import(material.certificate as CFData, options, &items)
        let identities = (items as? [[String: Any]] ?? []).compactMap { item -> SecIdentity? in
            guard let value = item[kSecImportItemIdentity as String] else { return nil }
            return (value as! SecIdentity)
        }
        return (status, identities)
    }

    /// What the signer LiveContainer signs the games with, its LCPKCS12Parser,
    /// answers MATERIAL's .p12 and password, which iOS did not open
    /// (app/patches/livecontainer/0020): its answer, and the certificate
    /// when it opened it with its private key.
    private static func openWithSigner(_ material: CartoucheSigningMaterial) -> (answer: CartoucheSignerAnswer, certificate: Data?) {
        var status: Int32 = -1
        let certificate: Data? = LCUtils.getCertificate(withKeyData: material.certificate, password: material.password,
                                                        status: &status)
        let answer = CartoucheSignerAnswer(status: status)
        return (answer, answer == .opened ? certificate : nil)
    }

    struct ImportError: LocalizedError {
        let message: String
        /// What went wrong, as a name for the telemetry: never the
        /// certificate, its password, its team or its profile.
        var kind = "other"
        /// What iOS answered the .p12 when it did not open it
        /// (SecPKCS12Import), a number alone, for the telemetry.
        var status: OSStatus?
        /// How the .p12 was read, for the telemetry: names and numbers.
        var reading: CartoucheP12Reading?
        /// Where the right file is, or how to get it, said under the
        /// message (decision 236).
        var hint: String?
        var errorDescription: String? { message }
    }

    /// Says how an import of a certificate went: VIA, `installer` for the
    /// one the Cartouche Installer handed over, `setup` for one the player
    /// chose in Setup; its outcome, `imported` or why not; and how the .p12
    /// was read, READING for one that went in, the error's otherwise.
    @MainActor
    static func measure(via: String, error: Error?, reading: CartoucheP12Reading? = nil) {
        // The telemetry, as the console, needs iOS 17.
        guard #available(iOS 17.0, *) else { return }
        let failure = error as? ImportError
        let outcome = error.map { _ in failure?.kind ?? "other" } ?? "imported"
        CartoucheTelemetry.shared.event(CartoucheSigningMeasure.event,
                                        fields: CartoucheSigningMeasure.fields(via: via, outcome: outcome, status: failure?.status,
                                                                               reading: failure?.reading ?? reading))
    }
}

extension CartoucheImportedSigning.ImportError {
    /// TROUBLE, in the setup's words (CartoucheSigningCheck.swift): signed
    /// on the iPhone (ON IPHONE), the player chose no profile, and signs
    /// Cartouche again in their signing app; installed from a computer, they
    /// chose the profile with the certificate. STATUS, what iOS answered
    /// the .p12, for the key's. Under it, where the right file is.
    init(_ trouble: CartoucheSigningTrouble, onIPhone: Bool, status: OSStatus? = nil) {
        self.init(message: Self.words(for: trouble, onIPhone: onIPhone), kind: trouble.rawValue, status: status,
                  hint: Self.words(for: trouble.hint(onIPhone: onIPhone)))
    }

    static func words(for trouble: CartoucheSigningTrouble, onIPhone: Bool) -> String {
        switch trouble {
        case .profileFile: return CartoucheText.signingProfileFile
        case .zipFile: return CartoucheText.signingZipFile
        case .notCertificate: return CartoucheText.signingNotCertificate
        case .passwordNeeded: return CartoucheText.signingPasswordNeeded
        case .wrongPassword: return onIPhone ? CartoucheText.signingWrongPasswordOnIPhone : CartoucheText.signingWrongPassword
        case .noPrivateKey: return CartoucheText.signingNoPrivateKey
        case .unreadableKey: return CartoucheText.signingUnreadableKey
        case .signerRefused: return CartoucheText.signingSignerRefused
        case .noOwnProfile, .ownProfileUnreadable:
            return onIPhone ? CartoucheText.signingOwnProfileUnreadable : CartoucheText.signingInvalidProfile
        case .expired: return onIPhone ? CartoucheText.signingOwnProfileExpired : CartoucheText.signingInvalidProfile
        case .invalidProfile, .mismatch: return CartoucheText.signingInvalidProfile
        case .reinstall: return onIPhone ? CartoucheText.signingOtherCertificate : CartoucheText.signingReinstall
        case .refused: return onIPhone ? CartoucheText.signingRefusedOnIPhone : CartoucheText.signingRefused
        }
    }

    /// HINT, in the setup's words: where the right file is, or how to get
    /// it.
    static func words(for hint: CartoucheSigningHint) -> String {
        switch hint {
        case .besideTheProfile: return CartoucheText.signingHintBesideTheProfile
        case .passwordInTheZip: return CartoucheText.signingHintPasswordInTheZip
        case .whereTheP12Is: return CartoucheText.signingHintWhereTheP12Is
        case .whereThePassword: return CartoucheText.signingHintWhereThePassword
        case .exportAgain: return CartoucheText.signingHintExportAgain
        case .downloadAgain: return CartoucheText.signingHintDownloadAgain
        case .signAgainWithProfile: return CartoucheText.signingHintSignAgainWithProfile
        case .validProfile: return CartoucheText.signingHintValidProfile
        case .profileBesideTheP12: return CartoucheText.signingHintProfileBesideTheP12
        case .certificateInstalledWith: return CartoucheText.signingHintCertificateInstalledWith
        case .certificateSignedWith: return CartoucheText.signingHintCertificateSignedWith
        case .newCertificate: return CartoucheText.signingHintNewCertificate
        }
    }
}
