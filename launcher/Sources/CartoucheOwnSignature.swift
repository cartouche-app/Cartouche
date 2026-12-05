//
//  CartoucheOwnSignature.swift
//  CartoucheCore
//
//  How Cartouche was signed, and, signed with the player's own certificate,
//  what its signature gives it (docs/imported-signing.md). A signing app on
//  the iPhone signs Cartouche with the entitlements of the player's
//  profile, which the player's App ID decides, and can leave some out:
//  Cartouche reads the entitlements it runs with and those its profile
//  allows, and says what is missing and how it comes back. Increased Memory
//  Limit first: without it, iOS gives Cartouche, and the games started in
//  its place, about 3 GB. Then the games' keychain groups, LiveContainer's,
//  one for each game's data folder (LiveContainer/Tweaks/SecItem.m):
//  without them, the games share Cartouche's keychain, which most games do
//  not use. Foundation only, so that swift test checks it
//  (launcher/Package.swift); CartoucheDevice.swift reads the signature.
//

import Foundation

/// How this copy of Cartouche was signed, from its Info.plist: by the
/// built-in SideStore, with the player's Apple ID; by the player's own
/// SideStore, with the same Apple ID, from the IPA for the player's
/// SideStore (app/scripts/sidestore_ipa.py, CartoucheSideStoreInstall),
/// after which the built-in SideStore renews and updates it as the first;
/// or with the player's own certificate (CartoucheImportedSigning), by the
/// Cartouche Installer on a computer, which adds the key of the certificate
/// it hands over (CartoucheSigningHandoffKey), or by a signing app on the
/// iPhone, from the IPA for the player's own certificate
/// (app/scripts/own_certificate_ipa.py), which has no such key. The raw
/// values are those the measurements send (signing, in app.opened).
enum CartoucheSigningMode: String, Equatable, Sendable {
    case account
    case sideStore = "sidestore"
    case installer = "imported"
    case iPhone = "iphone"

    init(info: [String: Any]) {
        guard info["CartoucheImportedSigning"] as? Bool == true else {
            self = info["CartoucheSideStoreInstall"] as? Bool == true ? .sideStore : .account
            return
        }
        self = info["CartoucheSigningHandoffKey"] == nil ? .iPhone : .installer
    }

    /// Whether Cartouche signs with the player's own certificate, without
    /// an Apple ID: by the Cartouche Installer, or on the iPhone.
    var isImported: Bool { self == .installer || self == .iPhone }
}

extension CartoucheSigningMode {
    /// Whether this copy is one of Cartouche's IPAs for an Apple ID without
    /// its app group, which another app installed: only the built-in
    /// SideStore and the Cartouche Installer give the IPA for an Apple ID
    /// the built-in SideStore's app group (LiveContainer's patches 0001 and
    /// 0002), and only the player's own SideStore gives the IPA for it its
    /// own group (0019); without it, the Apple ID's sign-in stops at once
    /// (SideStore's missingAppGroup). On 25 November 2026, both copies of
    /// 0.16.0 installed from the IPA for SideStore had none, one of them
    /// signed for a year, by a signing app. The IPA for the player's own
    /// certificate needs no app group: it is the one to sign there.
    func isSignedElsewhere(hasAppGroup: Bool) -> Bool {
        (self == .account || self == .sideStore) && !hasAppGroup
    }

    /// Whether this copy signs in with an Apple ID, and so needs its app
    /// group: what app.opened measures of it (CartoucheAppGroupFacts).
    var needsAppGroup: Bool { self == .account || self == .sideStore }
}

/// Whether Cartouche has the app group its built-in SideStore keeps its
/// database in, and, without it, where it went; and which store installed
/// Cartouche: what app.opened sends, never a group's name, a team nor a
/// profile.
struct CartoucheAppGroupFacts: Equatable, Sendable {
    /// Where the app group stands.
    enum State: String, Equatable, Sendable, CaseIterable {
        /// iOS opens its container.
        case works
        /// The profile allows it, and the signature does not carry it.
        case leftOut
        /// Neither has it, and one of them has another SideStore's, such
        /// as the group the player's own SideStore keeps its apps in.
        case another
        /// Neither has any SideStore's group.
        case missing
    }

    /// The store whose installed-app type Cartouche's Info.plist declares,
    /// as SideStore and AltStore add one to each app they sign
    /// (InstalledApp.installedAppUTI): the last that signed it, the built-in
    /// SideStore included.
    enum Installer: String, CaseIterable, Equatable, Sendable {
        case sideStore = "sidestore"
        case altStore = "altstore"
        case other

        /// The store that INFO, Cartouche's Info.plist, says signed it last.
        init(info: [String: Any]) {
            let types = (info["UTExportedTypeDeclarations"] as? [[String: Any]] ?? [])
                .compactMap { $0["UTTypeIdentifier"] as? String }
            if types.contains(where: { $0.hasPrefix("io.sidestore.Installed.") }) {
                self = .sideStore
            } else if types.contains(where: { $0.hasPrefix("io.altstore.Installed.") }) {
                self = .altStore
            } else {
                self = .other
            }
        }

        /// Whether this store hands Cartouche, installed from the IPA for
        /// the player's own SideStore, what its setup takes from it: this
        /// iPhone's pairing file, which SideStore answers sidestore://pairing
        /// with, and the certificate it signed Cartouche with, which it
        /// leaves in the app (ALTCertificate.p12). AltStore does neither:
        /// it has no pairing file on the iPhone, its AltServer on a computer
        /// reaching it, and leaves no certificate in the apps it signs. On
        /// 4 December 2026, of the 6 copies AltStore had installed, 3 had
        /// asked it for the pairing file in vain, 53 times, and 3 had
        /// signed in with Apple IDs whose certificate Cartouche could not
        /// take, 12 times. Another app may, as SideStore does.
        var handsOverPairingAndCertificate: Bool { self != .altStore }
    }

    /// LiveContainer+SideStore's app group, which every other SideStore's
    /// begins with.
    static let sideStoreGroup = "group.com.SideStore.SideStore"
    static let groupsEntitlement = "com.apple.security.application-groups"

    let state: State
    let installer: Installer

    /// REACHABLE: iOS opens the group's container (LCSharedUtils
    /// appGroupPath). OWN: the built-in SideStore's group, without the
    /// team (LCSharedUtils builtInSideStoreAppGroup). SIGNED and ALLOWED:
    /// the groups of the signature and of the profile. INFO: Cartouche's
    /// Info.plist.
    init(reachable: Bool, own: String, signed: [String], allowed: [String], info: [String: Any]) {
        let isOwn = { (group: String) in group == own || group.hasPrefix(own + ".") }
        let isSideStores = { (group: String) in
            group == Self.sideStoreGroup || group.hasPrefix(Self.sideStoreGroup + ".")
        }
        if reachable {
            state = .works
        } else if allowed.contains(where: isOwn) {
            state = .leftOut
        } else if (signed + allowed).contains(where: { isSideStores($0) && !isOwn($0) }) {
            state = .another
        } else {
            state = .missing
        }
        installer = Installer(info: info)
    }

    /// What app.opened sends for MODE: the group's state for a copy that
    /// signs in with an Apple ID, and the installer for the IPA for the
    /// player's own SideStore, which another store or app installed.
    func fields(for mode: CartoucheSigningMode) -> [String: String] {
        guard mode.needsAppGroup else { return [:] }
        var fields = ["appGroup": state.rawValue]
        if mode == .sideStore { fields["installedBy"] = installer.rawValue }
        return fields
    }
}

/// What Cartouche's signature carries, against what its profile allows.
struct CartoucheOwnSignature: Equatable, Sendable {
    /// Where an entitlement stands.
    enum Grant: String, Equatable, Sendable {
        /// The signature carries it: iOS gives it.
        case granted
        /// The profile allows it, and the signature does not carry it: the
        /// signing app left it out, and signing Cartouche again with all
        /// that the profile allows brings it.
        case leftOut
        /// The profile does not allow it: the player's App ID does not have
        /// the capability, and only another profile brings it.
        case notInProfile
    }

    let increasedMemoryLimit: Grant
    let gameKeychains: Grant

    static let memoryEntitlement = "com.apple.developer.kernel.increased-memory-limit"
    static let keychainEntitlement = "keychain-access-groups"
    static let teamEntitlement = "com.apple.developer.team-identifier"

    /// LiveContainer's keychain groups for the games, under TEAM: a shared
    /// one, then one for each of 127 more data folders
    /// (SharedModel.keychainAccessGroupCount), as the Cartouche Installer
    /// signs them in (installer/src-tauri/src/imported_signing.rs).
    static func gameKeychainGroups(team: String) -> [String] {
        let shared = team + ".com.kdt.livecontainer.shared"
        return [shared] + (1..<128).map { shared + ".\($0)" }
    }

    /// SIGNED: the entitlements Cartouche runs with. PROFILE: the
    /// Entitlements of the profile it was signed with. TEAM: the
    /// signature's team.
    init(signed: [String: Any], profile: [String: Any], team: String) {
        if signed[Self.memoryEntitlement] as? Bool == true {
            increasedMemoryLimit = .granted
        } else if profile[Self.memoryEntitlement] as? Bool == true {
            increasedMemoryLimit = .leftOut
        } else {
            increasedMemoryLimit = .notInProfile
        }
        let groups = Self.gameKeychainGroups(team: team)
        // iOS gives a keychain group that the signature names as it is, or
        // every group to a signature that names "*": a pattern such as
        // TEAM.* is a profile's, which gives nothing once in a signature.
        let carried = Set(signed[Self.keychainEntitlement] as? [String] ?? [])
        let allowed = profile[Self.keychainEntitlement] as? [String] ?? []
        if carried.contains("*") || groups.allSatisfy(carried.contains) {
            gameKeychains = .granted
        } else if groups.allSatisfy({ group in allowed.contains { Self.identifierMatches($0, group) } }) {
            gameKeychains = .leftOut
        } else {
            gameKeychains = .notInProfile
        }
    }

    /// Whether the pattern ALLOWED of a profile covers the identifier
    /// ACTUAL, as the Cartouche Installer matches them: the same, or after
    /// the part of ALLOWED before its final star, which ends with a dot.
    static func identifierMatches(_ allowed: String, _ actual: String) -> Bool {
        guard allowed.hasSuffix("*") else { return allowed == actual }
        let prefix = allowed.dropLast()
        return !prefix.contains("*") && prefix.hasSuffix(".") && actual.hasPrefix(prefix) && actual.count > prefix.count
    }

    /// Whether the signature gives Cartouche all it uses.
    var isComplete: Bool { increasedMemoryLimit == .granted && gameKeychains == .granted }

    /// What app.opened sends of it: where each grant stands, never the
    /// team nor the profile.
    var fields: [String: String] {
        ["iml": increasedMemoryLimit.rawValue, "gameKeychains": gameKeychains.rawValue]
    }
}
