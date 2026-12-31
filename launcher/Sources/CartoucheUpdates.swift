//
//  CartoucheUpdates.swift
//  Cartouche
//
//  Cartouche's own updates, without a computer and without showing
//  SideStore. Cartouche reads its source, the one its built-in SideStore
//  reads (CartoucheSourceURL in its Info.plist, from app/config.env), when
//  it opens and, at most once an hour, when it comes back, and offers a
//  higher version than its own over the console, once a day at most. The
//  System page always shows it. When the source's address does not answer,
//  as GitHub's often does not in China, Cartouche reads it at its second
//  one, at the project's domain (CartoucheSourceAddresses, decision 253).
//
//  Signed with the player's own certificate, Cartouche installs nothing:
//  it says that the version is out, and, signed on the iPhone, offers the
//  IPA for the player's own certificate to download, which the player signs
//  in their signing app as the first time (docs/imported-signing.md).
//
//  The built-in SideStore installs it, in LiveProcess, as it renews the
//  app: its Update Cartouche action (app/patches/sidestore/0010) through
//  the bridge CartoucheUpdate (launcher/SideStoreSupport). iOS replaces an
//  app only once it has left the screen, so when SideStore starts the
//  install it says so with a Darwin notification, and Cartouche goes to the
//  home screen by itself. iOS closes it and installs the new version; the
//  player opens Cartouche again, which says how it went: What's new, with
//  the new version's notes (CartoucheWhatsNewView), or a word that it is
//  installed when the version has none.
//
//  Installed by the player's own SideStore, Cartouche has the built-in
//  SideStore install the version that runs again, once, the same way
//  (reinstallForMemory): signed by the built-in SideStore, it gets
//  Increased Memory Limit, which the player's SideStore leaves out on a
//  free team (CartoucheSideStoreInstall.swift, docs/decisions/147.md). As
//  it opens again, Cartouche says whether iOS gives it now.
//
//  Each IPA a release publishes is signed with the project's key
//  (docs/update-signing.md, decision 191). Cartouche checks the signature
//  the source gives beside the SHA-256 of the IPA it takes, with the key
//  and the rule it was built with (CartoucheReleaseSignature), before it
//  offers a version, and again, from the source read anew, before the
//  built-in SideStore installs one: it then leaves SideStore the version
//  and the SHA-256 it checked, the only IPA SideStore installs
//  (app/patches/sidestore/0027).
//
//  An update, or the reinstall for Increased Memory Limit, that failed as
//  the tunnel the built-in SideStore reaches this iPhone through was down
//  waits for it (CartoucheUpdateWait, decision 240): its card leads to the
//  tunnel's page (CartoucheTunnelView, decision 239), and Cartouche starts
//  it again by itself, once, as soon as the tunnel is up with Cartouche in
//  front.
//
//  One that LiveContainer's bridge never found LiveProcess for, asked five
//  times, starts over by itself, once, before the player reads that it
//  failed (CartoucheBridgeRetry, decision 273).
//

import Foundation
import UIKit

/// Why an update could not start or finish.
struct CartoucheUpdateError: LocalizedError, CartoucheExplainedError {
    let message: String
    var failure: CartoucheFailure?
    var errorDescription: String? { message }
}

@available(iOS 17.0, *)
@MainActor
final class CartoucheUpdates: ObservableObject {
    static let shared = CartoucheUpdates()

    enum Phase: Equatable {
        /// SideStore downloads, checks and signs the new version.
        case preparing
        /// SideStore installs it, which iOS does once Cartouche has left the
        /// screen.
        case installing
    }

    /// What the built-in SideStore installs: a newer version, or, once, the
    /// version that runs, for Increased Memory Limit.
    enum Kind: String, Equatable {
        case update
        case memory
    }

    /// The newest version the source lists for this iOS, when it is higher
    /// than this one.
    @Published private(set) var available: CartoucheRelease?
    /// Whether the console asks the player about it.
    @Published private(set) var isOffered = false
    @Published private(set) var isChecking = false
    /// When the source was last read.
    @Published private(set) var checked: Date?
    /// Why the source could not be read, the last time, and the report on
    /// it.
    @Published private(set) var checkReport: CartoucheReport?
    var checkProblem: String? { checkReport?.message }
    /// The version being installed, and how far it has gone.
    @Published private(set) var target: CartoucheRelease?
    @Published private(set) var phase: Phase?
    @Published private(set) var kind: Kind = .update
    @Published private(set) var progress: Progress?
    /// When the update started.
    private var started: Date?
    /// Whether Cartouche had LocalDevVPN connect for it, and how long it
    /// then waited for it in front (CartoucheLocalDevVPN).
    private var vpn: CartoucheLocalDevVPN.Connection?
    /// Why the last update failed, for the System page, and the report on
    /// it.
    @Published private(set) var problemReport: CartoucheReport?
    var problem: String? { problemReport?.message }
    /// What came of an update, over the console.
    @Published private(set) var notice: CartoucheGameNotice?

    /// What the update that failed waits for, to start again by itself,
    /// and what it installs (decision 240).
    struct Waiting: Equatable {
        let wait: CartoucheUpdateWait
        let kind: Kind
    }

    /// The update that failed and waits, while its card shows.
    @Published private(set) var waiting: Waiting?
    /// Whether the update under way is one Cartouche started again by
    /// itself: it waits no more if it fails.
    private var automatic = false

    private let defaults = UserDefaults.standard
    private var checking: Task<Void, Never>?
    /// The last version whose signature was refused: its report is kept
    /// once, not at every check.
    private var refusedVersion: String?
    private var background: UIBackgroundTaskIdentifier = .invalid
    /// The address that gave the source the last time, since Cartouche
    /// opened: asked first the next one.
    private var place: CartoucheSourceAddresses.Place = .first

    /// The version being installed, kept until Cartouche opens again: iOS
    /// closes it to install the new one.
    private static let pendingKey = "Cartouche.update.pending"
    /// What it installs, beside it: an update, or the reinstall for
    /// Increased Memory Limit.
    private static let pendingKindKey = "Cartouche.update.pending.kind"
    /// The version an update Cartouche started again by itself installs,
    /// which app.updated says as Cartouche opens on it (decision 240).
    private static let automaticKey = "Cartouche.update.automatic"
    /// The version an update installs whose source came from its second
    /// address, which app.updated says as Cartouche opens on it
    /// (decision 253).
    private static let secondAddressKey = "Cartouche.update.secondAddress"
    /// When the measurements were last told that the second address gave
    /// the source (the harness starts without it).
    static let secondAddressNotedKey = "Cartouche.update.secondAddress.noted"
    /// The version the player put off, and when.
    private static let laterVersionKey = "Cartouche.update.later.version"
    private static let laterDateKey = "Cartouche.update.later.date"

    private init() {
        observeInstall()
        // What's new first, while the version this update installed is still
        // in the preferences: it tells an update from a first install.
        _ = CartoucheWhatsNew.shared
        reportPendingUpdate()
    }

    // MARK: This version and the source

    /// Cartouche's version (app/config.env).
    static var runningVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Cartouche's bundle identifier without the team suffix, which its
    /// source names it by (app/scripts/package.sh).
    private static var bundleIdentifier: String? {
        Bundle.main.object(forInfoDictionaryKey: "CartoucheBundleIdentifier") as? String
    }

    /// The IPA of each version this copy takes (CartoucheRelease.Install).
    private static var install: CartoucheRelease.Install { .init(CartoucheImportedSigning.mode) }

    /// The public halves of the project's key and backup key, and what to
    /// do with a version without a signature, as this build has them
    /// (app/update-signing.env, app/scripts/package.sh).
    private static var signing: (keys: [String], rule: CartoucheReleaseSignature.Rule) {
        CartoucheReleaseSignature.settings(Bundle.main.infoDictionary)
    }

    /// The addresses of the source the built-in SideStore reads
    /// (app/scripts/package.sh).
    private static var addresses: CartoucheSourceAddresses? {
        CartoucheSourceAddresses(info: Bundle.main.infoDictionary)
    }

    // MARK: The bridge to the built-in SideStore

    private typealias UpdateCartouche = @convention(c) (
        AnyObject, Selector, Progress, @escaping @convention(block) (NSString?) -> Void) -> Void

    private static let updateSelector = NSSelectorFromString("updateCartoucheWithProgress:completion:")
    private static let reinstallSelector = NSSelectorFromString("reinstallCartoucheWithProgress:completion:")

    private static func selector(for kind: Kind) -> Selector {
        kind == .memory ? reinstallSelector : updateSelector
    }

    private typealias Bridge = (receiver: AnyObject, call: UpdateCartouche)

    /// CartoucheUpdate is in SideStoreSupport, which LiveContainer loads only
    /// when the app carries the built-in SideStore.
    private static func bridge(_ selector: Selector) -> Bridge? {
        guard let update = NSClassFromString("CartoucheUpdate"),
              let method = class_getClassMethod(update, selector) else { return nil }
        return (update as AnyObject, unsafeBitCast(method_getImplementation(method), to: UpdateCartouche.self))
    }

    /// Whether this build can update itself.
    var canUpdate: Bool { !CartoucheImportedSigning.accountSigningDisabled && Self.bridge(Self.updateSelector) != nil && canCheck }

    /// Whether the player can have Cartouche install itself again now, for
    /// Increased Memory Limit: installed by the player's own SideStore,
    /// without it, and set up, as for an update.
    var canReinstallForMemory: Bool {
        #if CARTOUCHE_GALLERY
        if CartoucheSideStoreInstall.isSideStoreInstall, CartoucheSideStoreInstall.memory == .reinstall { return phase == nil }
        #endif
        return CartoucheSideStoreInstall.isSideStoreInstall && CartoucheSideStoreInstall.memory == .reinstall
            && phase == nil && canCheck && Self.bridge(Self.reinstallSelector) != nil
    }

    /// Whether this build reads its source, to install its updates or, signed
    /// with the player's own certificate, to say that one is out.
    var canCheck: Bool {
        #if CARTOUCHE_GALLERY
        // The gallery reads no source: its screenshot of the System page's
        // updates shows them as Cartouche's own build has them.
        if isOnSystemPageForGallery { return true }
        #endif
        return Self.addresses != nil && Self.bundleIdentifier != nil
    }

    /// The IPA of the version on offer that the player downloads, signed on
    /// the iPhone: the one for the player's own certificate, which the
    /// player's signing app signs.
    var download: URL? {
        CartoucheImportedSigning.isSignedOnIPhone ? available?.ownCertificateURL : nil
    }

    /// Whether the player can start the update now: the built-in SideStore
    /// needs the certificate and the pairing file, as for a renewal.
    var canStart: Bool {
        canUpdate && phase == nil && available != nil && CartoucheSetup.shared.isComplete
    }

    /// Whether the console shows the offer, the update or what came of it.
    var isShowing: Bool {
        phase != nil || notice != nil || (isOffered && available != nil)
    }

    // MARK: Checking

    /// Reads the source, unless it was read less than an hour ago.
    func checkIfDue() {
        if let checked, Date().timeIntervalSince(checked) < 3600 { return }
        check(offering: true)
    }

    /// Reads the source now, from the System page: a new version shows
    /// there, without the console's offer.
    func checkNow() {
        check(offering: false)
    }

    private func check(offering: Bool) {
        guard checking == nil, phase == nil, let addresses = Self.addresses, let bundleIdentifier = Self.bundleIdentifier else { return }
        isChecking = true
        checking = Task {
            defer {
                isChecking = false
                checking = nil
            }
            do {
                let newest = try await self.newest(at: addresses, bundleIdentifier: bundleIdentifier, inBackground: offering)
                checked = Date()
                checkReport = nil
                if let newest, CartoucheVersion.isHigher(newest.version, than: Self.runningVersion) {
                    let signing = Self.signing
                    if case .refused(let refusal) = newest.signatureCheck(for: Self.install, keys: signing.keys, rule: signing.rule) {
                        // Neither offered nor installed.
                        available = nil
                        isOffered = false
                        checkReport = refusalReport(newest.version, refusal: refusal)
                        return
                    }
                    available = newest
                    if offering && shouldOffer(newest) { isOffered = true }
                } else {
                    available = nil
                    isOffered = false
                }
            } catch {
                // A check Cartouche makes by itself fails whenever the
                // iPhone is offline: its report is not kept.
                let told = CartoucheSourceAddresses.told(error)
                checkReport = CartoucheReports.make(.update, CartoucheText.updateCheckFailedTitle,
                                                    message: CartoucheText.updateCheckFailed(told.localizedDescription),
                                                    error: told, step: "Reading Cartouche's source",
                                                    failure: CartoucheSourceAddresses.failure(error), inBackground: offering)
            }
        }
    }

    /// The report on VERSION, whose signature was refused for REFUSAL: kept
    /// the first time.
    private func refusalReport(_ version: String, refusal: CartoucheReleaseSignature.Refusal) -> CartoucheReport {
        let again = refusedVersion == version
        refusedVersion = version
        return CartoucheReports.make(.update, CartoucheText.updateSignatureTitle,
                                     message: CartoucheText.updateSignatureRefused(version), step: "Reading Cartouche's source",
                                     failure: CartoucheRelease.signatureFailure(refusal, install: Self.install, stage: "source"),
                                     facts: [.init("New version", version)], inBackground: again)
    }

    /// The newest version the source lists for this iOS, read at the first
    /// of its ADDRESSES that gives it, the one that did the last time first
    /// (CartoucheSourceAddresses). From the second, the IPA for the player's
    /// own certificate, which their browser downloads, is the second's too.
    /// IN BACKGROUND: Cartouche reads it by itself.
    private func newest(at addresses: CartoucheSourceAddresses, bundleIdentifier: String, inBackground: Bool) async throws -> CartoucheRelease? {
        let reading = try await addresses.read(startingAt: place) { url, patience in
            try await Self.newest(at: url, bundleIdentifier: bundleIdentifier, patience: patience)
        }
        place = reading.place
        guard place == .second else { return reading.value }
        if let refusal = reading.refusal { noteSecondAddress(after: refusal, inBackground: inBackground) }
        guard var newest = reading.value else { return nil }
        newest.ownCertificateURL = newest.ownCertificateURL.flatMap(addresses.atSecond)
        return newest
    }

    /// The second address gave the source, which the first did not, as
    /// REFUSAL says: the journal has it each time, the measurements once a
    /// day at most.
    private func noteSecondAddress(after refusal: Error, inBackground: Bool) {
        CartoucheReports.note("Cartouche's source came from its second address, the first giving none [" + CartoucheReports.describe(refusal) + "]")
        if let noted = defaults.object(forKey: Self.secondAddressNotedKey) as? Date,
           (0 ..< 24 * 3600).contains(Date().timeIntervalSince(noted)) { return }
        defaults.set(Date(), forKey: Self.secondAddressNotedKey)
        CartoucheTelemetry.shared.event("update.secondAddress", fields: CartoucheErrorEvent.fields(
            origin: nil, failure: CartoucheSourceAddresses.failure(refusal), error: refusal, background: inBackground))
    }

    /// The newest version the source at URL lists for this iOS; URL says
    /// nothing for PATIENCE seconds at most.
    nonisolated private static func newest(at url: URL, bundleIdentifier: String, patience: TimeInterval) async throws -> CartoucheRelease? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: patience)
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200 ..< 300).contains(http.statusCode) {
            throw CartoucheUpdateError(message: CartoucheText.updateSourceStatus(http.statusCode),
                                       failure: CartoucheFailure(.serverStatus, stage: "source",
                                                                 details: ["http": .number(Double(http.statusCode))]))
        }
        let system = ProcessInfo.processInfo.operatingSystemVersion
        let systemVersion = "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"
        // A version given to a share of the iPhones only when this one's
        // number is below it: neither offered nor installed above
        // (docs/decisions/204.md).
        return try CartoucheRelease.newest(in: data, bundleIdentifier: bundleIdentifier, systemVersion: systemVersion,
                                           draw: CartoucheRelease.rolloutDraw())
    }

    /// Offered once a day at most, and only once Cartouche is set up: with
    /// the player's own certificate, to say that it is out.
    private func shouldOffer(_ release: CartoucheRelease) -> Bool {
        guard canUpdate || CartoucheImportedSigning.isImportedInstall, phase == nil, notice == nil,
              CartoucheSetup.shared.isComplete else { return false }
        if defaults.string(forKey: Self.laterVersionKey) == release.version,
           let asked = defaults.object(forKey: Self.laterDateKey) as? Date,
           Date().timeIntervalSince(asked) < 24 * 3600 {
            return false
        }
        return true
    }

    /// The player puts the update off: the console asks again tomorrow.
    func later() {
        isOffered = false
        guard let available else { return }
        defaults.set(available.version, forKey: Self.laterVersionKey)
        defaults.set(Date(), forKey: Self.laterDateKey)
    }

    func dismissNotice() {
        notice = nil
        waiting = nil
    }

    /// The player puts off the update that waited: it no longer starts
    /// again by itself, and the console asks again tomorrow, as after Later.
    func stopWaiting() {
        guard waiting != nil else { return }
        CartoucheReports.note("The update waits for the tunnel no more: put off")
        waiting = nil
        notice = nil
        later()
    }

    /// Opens the IPA for the player's own certificate in Safari, which
    /// downloads it: the player signs it in their signing app. The console
    /// asks again tomorrow, as after Later.
    func openDownload() {
        guard let download else { return }
        CartoucheReports.note("Download of Cartouche " + (available?.version ?? "") + " opened")
        UIApplication.shared.open(download)
        later()
    }

    #if CARTOUCHE_GALLERY
    /// A version on offer, for the launcher's gallery (launcher/Gallery).
    func offerForGallery(_ release: CartoucheRelease) {
        available = release
        isOffered = true
    }

    /// What an update started from Cartouche leaves as it opens again, when
    /// What's new has no notes to show.
    func showInstalledForGallery() {
        noteInstalled(Self.runningVersion)
    }

    /// What an update started from Cartouche leaves before iOS closes it:
    /// the version it installs, which Cartouche reads as it opens again.
    static func leavePendingForGallery(_ version: String) {
        UserDefaults.standard.set(version, forKey: pendingKey)
    }

    /// Whether the gallery shows a version on the System page, which opens
    /// on its updates (CartoucheSystemView).
    private(set) var isOnSystemPageForGallery = false

    /// A version on the System page, for the launcher's gallery.
    func showOnSystemPageForGallery(_ release: CartoucheRelease) {
        available = release
        isOnSystemPageForGallery = true
    }

    /// The update to VERSION, failed as Apple had revoked the certificate of
    /// Cartouche's signature, as SideStore tells it, for the launcher's
    /// gallery: without noting the signature, which the gallery's next
    /// screens keep.
    func showRevokedForGallery(_ version: String) {
        let failure = CartoucheFailure(.certificate, stage: "VerifyCertificate", fraction: 0.1, seconds: 4,
                                       codes: "SideStore.OperationError 2",
                                       details: ["kind": .text("certificateRevoked"), "vpn": .flag(true)])
        failed(CartoucheRenewal.playerMessage("The certificate has been revoked.", failure: failure), version: version,
               step: CartoucheText.updatePreparingTitle(version), fraction: 0.1, failure: failure)
    }

    /// The update to VERSION, failed as Apple said that the session the
    /// built-in SideStore asks it with had expired, for the launcher's
    /// gallery.
    func showSessionExpiredForGallery(_ version: String) {
        let failure = CartoucheRenewals.sessionExpiredForGallery
        CartoucheRenewals.shared.noteIfSessionExpired(failure)
        failed(CartoucheRenewal.playerMessage("Your session has expired. Please log in. (-1)", failure: failure),
               version: version, step: CartoucheText.updatePreparingTitle(version), fraction: 0.35, failure: failure)
    }

    /// The update to VERSION, stopped before the built-in SideStore started
    /// as the version the source lists does not carry the signature of the
    /// project's key (docs/update-signing.md), for the launcher's gallery.
    func showSignatureRefusedForGallery(_ version: String) {
        kind = .update
        let failure = CartoucheRelease.signatureFailure(.wrong, install: .builtIn, stage: "source")
        stoppedBeforeSideStore(CartoucheUpdateError(message: CartoucheText.updateSignatureRefused(version), failure: failure),
                               version: version)
    }

    /// The update to VERSION, failed as LiveProcess, which the built-in
    /// SideStore runs in, is missing from the app, as LiveContainer's bridge
    /// tells it, for the launcher's gallery.
    func showNoLiveProcessForGallery(_ version: String) {
        let message = CartoucheLiveProcess.bridgeSentenceForGallery
        let failure = CartoucheFailure.sideStore(outcome: nil, message: message, fraction: 0, seconds: 1,
                                                 vpn: true, pairing: true)
        failed(CartoucheRenewal.playerMessage(message, failure: failure), version: version,
               step: CartoucheText.updatePreparingTitle(version), fraction: 0, failure: failure)
    }

    /// The update to VERSION, failed as the tunnel the built-in SideStore
    /// reaches this iPhone through was down, which Cartouche then waits for
    /// to start it again by itself (decision 240), for the launcher's
    /// gallery: as the updates of 14 copies failed from December 10 to 19.
    func showTunnelDownForGallery(_ version: String) {
        kind = .update
        // The version that starts again, once the tunnel is up.
        available = CartoucheRelease(version: version, notes: "", size: 36_802_806)
        let failure = CartoucheFailure(.vpn, stage: "FetchSource", fraction: 0.05, seconds: 2,
                                       codes: "SideStore.OperationError 19",
                                       details: ["kind": .text("noVPN"), "reason": .text("noTunnel"), "trail": .text("FetchSource"),
                                                 "vpn": .flag(false), "pairing": .flag(true)])
        failed(CartoucheRenewal.playerMessage("No utun interface detected", failure: failure), version: version,
               step: CartoucheText.updatePreparingTitle(version), fraction: 0.05, failure: failure)
    }
    #endif

    // MARK: Updating

    /// Has the built-in SideStore install the available version.
    func start() {
        guard !CartoucheImportedSigning.accountSigningDisabled else { return }
        guard phase == nil, let release = available else { return }
        run(release, kind: .update)
    }

    /// Has the built-in SideStore install the version that runs again, or a
    /// newer one, signed by itself: once, installed by the player's own
    /// SideStore, for Increased Memory Limit.
    func reinstallForMemory() {
        guard CartoucheSideStoreInstall.isSideStoreInstall, phase == nil else { return }
        run(available ?? CartoucheRelease(version: Self.runningVersion, notes: "", size: nil), kind: .memory)
    }

    /// The update that waited for the tunnel starts again by itself, once,
    /// now that the tunnel is up, Cartouche in front and nothing else under
    /// way (decision 240): the update's card asks every two seconds while
    /// it shows on the console with nothing over it, and as Cartouche comes
    /// back to the front, and the tunnel's page as it sees the tunnel come
    /// up. Whether it started.
    @discardableResult
    func startAgainIfBack() -> Bool {
        guard let waiting, phase == nil,
              waiting.wait.startsAgain(tunnelUp: CartoucheVPN.isConnected,
                                       inFront: UIApplication.shared.applicationState == .active) else { return false }
        self.waiting = nil
        switch waiting.kind {
        case .update:
            // The version may no longer be on offer, or Cartouche signed so
            // that it no longer updates itself: nothing waits then.
            guard !CartoucheImportedSigning.accountSigningDisabled, let release = available else {
                notice = nil
                return false
            }
            CartoucheReports.note("The tunnel is up: the update to Cartouche " + release.version + " starts again by itself")
            run(release, kind: .update, automatic: true)
        case .memory:
            CartoucheReports.note("The tunnel is up: the reinstall for Increased Memory Limit starts again by itself")
            run(available ?? CartoucheRelease(version: Self.runningVersion, notes: "", size: nil), kind: .memory, automatic: true)
        }
        return true
    }

    /// AUTOMATIC: Cartouche starts it again by itself, the tunnel up
    /// (startAgainIfBack).
    private func run(_ release: CartoucheRelease, kind: Kind, automatic: Bool = false) {
        isOffered = false
        notice = nil
        problemReport = nil
        waiting = nil
        self.automatic = automatic
        self.kind = kind
        CartoucheReports.note(kind == .memory ? "Reinstall of Cartouche " + release.version + " for Increased Memory Limit started"
                              : "Update to Cartouche " + release.version + " started")
        guard let bridge = Self.bridge(Self.selector(for: kind)) else {
            failed(CartoucheText.updateUnavailable, version: release.version, step: nil, fraction: nil,
                   failure: CartoucheFailure(.bridgeMissing, stage: "start"))
            return
        }
        target = release
        phase = .preparing
        started = Date()
        attempt(release, kind: kind, automatic: automatic, bridge: bridge)
    }

    /// The update to RELEASE, from the reading of its source to the end of
    /// the built-in SideStore's action, through BRIDGE. CALLS: how many
    /// times the bridge was called before, for one that starts over
    /// (startOver).
    private func attempt(_ release: CartoucheRelease, kind: Kind, automatic: Bool, bridge: Bridge, calls: Int = 0) {
        let selector = Self.selector(for: kind)
        let progress = Progress(totalUnitCount: 100)
        self.progress = progress
        vpn = nil
        Task { [weak self] in
            guard let self else { return }
            // The version SideStore installs: the source read again, and the
            // signature of its IPA checked, now.
            let checked: CartoucheRelease
            do {
                checked = try await self.checkedRelease(for: kind)
            } catch {
                self.stoppedBeforeSideStore(error, version: release.version, liveProcessRetries: max(calls - 1, 0))
                return
            }
            target = checked
            defaults.set(checked.version, forKey: Self.pendingKey)
            defaults.set(kind.rawValue, forKey: Self.pendingKindKey)
            if automatic {
                defaults.set(checked.version, forKey: Self.automaticKey)
            } else {
                defaults.removeObject(forKey: Self.automaticKey)
            }
            if place == .second {
                defaults.set(checked.version, forKey: Self.secondAddressKey)
            } else {
                defaults.removeObject(forKey: Self.secondAddressKey)
            }
            // SideStore reaches this iPhone through LocalDevVPN, which
            // Cartouche has connect first, when it is off.
            let vpn = await CartoucheLocalDevVPN.shared.connect(for: kind == .memory ? "Reinstall" : "Update", playerAsked: true)
            self.vpn = vpn
            // SideStore takes one action at a time: a renewal under way, as
            // when Cartouche renews itself as it opens, ends first. When
            // LiveContainer's bridge could not start LiveProcess, Cartouche
            // asks it again by itself (CartoucheBridgeRetry), then starts the
            // update over, once.
            CartoucheRenewals.shared.callBridge("Update") { [weak self] again, answered in
                let retries = calls + again
                CartoucheStoreKeychain.remove(CartoucheSideStoreOutcome.account)
                // What SideStore installs, and nothing else
                // (app/patches/sidestore/0027).
                guard let expectation = checked.expectation(for: Self.install),
                      CartoucheStoreKeychain.set(expectation, for: CartoucheRelease.expectationAccount) else {
                    self?.finished(CartoucheText.updateKeychainFailed, failure: CartoucheFailure(.keychain, stage: "expectedUpdate"),
                                   liveProcessRetries: retries)
                    return
                }
                Self.keepLiveProcessRetries(retries, installing: checked.version)
                bridge.call(bridge.receiver, selector, progress) { message in answered(message.map { $0 as String }) }
            } finished: { [weak self] text, again in
                let retries = calls + again
                if CartoucheBridgeRetry.startsOver(after: text, startedOver: calls > 0) {
                    self?.startOver(release, kind: kind, automatic: automatic, bridge: bridge, calls: retries + 1)
                } else {
                    self?.finished(text, liveProcessRetries: retries)
                }
            }
        }
    }

    /// The update to RELEASE starts over by itself, once, LiveProcess not
    /// started after CALLS of BRIDGE (decision 273): the source read again,
    /// the tunnel looked for again, then the bridge, as when the player
    /// starts it again, which most often goes through. With Cartouche in
    /// front, as an update starts: iOS installs the new version once
    /// Cartouche has left the screen. The player sees the same step under way
    /// meanwhile.
    private func startOver(_ release: CartoucheRelease, kind: Kind, automatic: Bool, bridge: Bridge, calls: Int) {
        CartoucheReports.note(CartoucheBridgeRetry.journal("Update", startsOverAfter: calls))
        Task {
            while !CartoucheLocalDevVPN.shared.isInFront {
                try? await Task.sleep(for: .milliseconds(250))
            }
            attempt(release, kind: kind, automatic: automatic, bridge: bridge, calls: calls)
        }
    }

    /// How many times Cartouche asked LiveContainer's bridge again for the
    /// update under way (CartoucheBridgeRetry), with the version it
    /// installs: iOS installs it once it has closed Cartouche, and
    /// app.updated sends it as Cartouche opens on that version
    /// (takeLiveProcessRetries(updatedTo:)).
    private static let retriesKey = "Cartouche.update.liveProcessRetries"

    /// Keeps RETRIES for the update to VERSION, or forgets them when none.
    private static func keepLiveProcessRetries(_ retries: Int, installing version: String) {
        if retries > 0 {
            UserDefaults.standard.set(["version": version, "retries": retries], forKey: retriesKey)
        } else {
            UserDefaults.standard.removeObject(forKey: retriesKey)
        }
    }

    /// How many times Cartouche asked LiveContainer's bridge again for the
    /// update that installed VERSION, once: nil when it did not, or for
    /// another version.
    static func takeLiveProcessRetries(updatedTo version: String) -> Int? {
        let defaults = UserDefaults.standard
        guard let kept = defaults.dictionary(forKey: retriesKey) else { return nil }
        defaults.removeObject(forKey: retriesKey)
        guard kept["version"] as? String == version, let retries = kept["retries"] as? Int, retries > 0 else { return nil }
        return retries
    }

    /// Whether the update that installed VERSION is one Cartouche started
    /// again by itself, the tunnel up (decision 240), once: app.updated
    /// sends it as Cartouche opens on that version.
    static func takeAutomatic(updatedTo version: String) -> Bool {
        take(automaticKey, updatedTo: version)
    }

    /// Whether the source of the update that installed VERSION came from its
    /// second address (decision 253), once: app.updated sends it as
    /// Cartouche opens on that version.
    static func takeSecondAddress(updatedTo version: String) -> Bool {
        take(secondAddressKey, updatedTo: version)
    }

    /// Whether KEY keeps VERSION, which goes as it is read.
    private static func take(_ key: String, updatedTo version: String) -> Bool {
        let defaults = UserDefaults.standard
        guard let kept = defaults.string(forKey: key) else { return false }
        defaults.removeObject(forKey: key)
        return kept == version
    }

    /// The version the built-in SideStore is to install for KIND: the
    /// newest the source lists now, higher than this one for an update, or
    /// this one or higher to install it again, its signature checked.
    private func checkedRelease(for kind: Kind) async throws -> CartoucheRelease {
        guard let addresses = Self.addresses, let bundleIdentifier = Self.bundleIdentifier else {
            throw CartoucheUpdateError(message: CartoucheText.updateUnavailable, failure: CartoucheFailure(.bridgeMissing, stage: "source"))
        }
        let running = Self.runningVersion
        guard let newest = try await self.newest(at: addresses, bundleIdentifier: bundleIdentifier, inBackground: false),
              kind == .memory ? !CartoucheVersion.isHigher(running, than: newest.version)
                              : CartoucheVersion.isHigher(newest.version, than: running) else {
            throw CartoucheUpdateError(message: CartoucheText.updateNoLongerListed, failure: CartoucheFailure(.noUpdate, stage: "source"))
        }
        let install = Self.install
        let signing = Self.signing
        var outcome = newest.signatureCheck(for: install, keys: signing.keys, rule: signing.rule)
        // SideStore checks the IPA it downloads against its SHA-256: a
        // version without one is not installed.
        if outcome.isAccepted, newest.expectation(for: install) == nil { outcome = .refused(.malformed) }
        if case .refused(let refusal) = outcome {
            throw CartoucheUpdateError(message: CartoucheText.updateSignatureRefused(newest.version),
                                       failure: CartoucheRelease.signatureFailure(refusal, install: install, stage: "source"))
        }
        return newest
    }

    /// The update to VERSION stopped before the built-in SideStore started,
    /// on ERROR: the source could not be read, no longer lists the version,
    /// or its signature was refused. LIVE PROCESS RETRIES: how many times
    /// Cartouche had asked LiveContainer's bridge again, for an update that
    /// started over.
    private func stoppedBeforeSideStore(_ error: Error, version: String, liveProcessRetries: Int = 0) {
        let step = stepTitle(.preparing, version: version)
        let seconds = started.map { Date().timeIntervalSince($0) }
        phase = nil
        progress = nil
        target = nil
        started = nil
        // What an update that started over had kept for Cartouche's next
        // start, and left SideStore, before its first calls.
        for key in [Self.pendingKey, Self.pendingKindKey, Self.retriesKey, Self.automaticKey, Self.secondAddressKey] {
            defaults.removeObject(forKey: key)
        }
        CartoucheStoreKeychain.remove(CartoucheRelease.expectationAccount)
        var failure = CartoucheSourceAddresses.failure(error, fraction: 0, seconds: seconds)
        if liveProcessRetries > 0 { failure.details[CartoucheBridgeRetry.field] = .number(Double(liveProcessRetries)) }
        let error = CartoucheSourceAddresses.told(error)
        if failure.cause == .signature || failure.cause == .noUpdate {
            available = nil
            isOffered = false
        }
        let message = error is CartoucheUpdateError ? error.localizedDescription : CartoucheText.updateCheckFailed(error.localizedDescription)
        failed(message, version: version, step: step, fraction: 0, failure: failure, saysWhatToDo: true)
    }

    /// SideStore is done: iOS has not closed Cartouche, so the install
    /// either failed or finished while Cartouche was still running.
    /// FAILURE: why Cartouche did not run it. LIVE PROCESS RETRIES: how many
    /// times Cartouche asked LiveContainer's bridge again.
    private func finished(_ message: String?, failure stopped: CartoucheFailure? = nil, liveProcessRetries: Int = 0) {
        let version = target?.version ?? ""
        let step = stepTitle(phase ?? .preparing, version: version)
        let fraction = phase == .preparing ? progress?.fractionCompleted : nil
        let seconds = started.map { Date().timeIntervalSince($0) }
        phase = nil
        progress = nil
        target = nil
        started = nil
        endBackground()
        defaults.removeObject(forKey: Self.pendingKey)
        defaults.removeObject(forKey: Self.pendingKindKey)
        CartoucheStoreKeychain.remove(CartoucheRelease.expectationAccount)
        let vpn = self.vpn
        self.vpn = nil
        // Nothing is installed: the calls Cartouche made again, and that it
        // started the update again by itself, go with the error alone.
        if message != nil {
            defaults.removeObject(forKey: Self.retriesKey)
            defaults.removeObject(forKey: Self.automaticKey)
            defaults.removeObject(forKey: Self.secondAddressKey)
        }
        if let message, var stopped {
            if liveProcessRetries > 0 { stopped.details[CartoucheBridgeRetry.field] = .number(Double(liveProcessRetries)) }
            failed(message, version: version, step: step, fraction: fraction, failure: stopped, saysWhatToDo: true)
            return
        }
        // How SideStore's action ended, which it left for Cartouche.
        let outcome = Self.takeOutcome()
        if let message {
            var failure = CartoucheFailure.sideStore(outcome: outcome, message: message, fraction: fraction, seconds: seconds,
                                                     vpn: CartoucheVPN.isConnected, pairing: CartouchePairing.exists)
            if let vpn { CartoucheRenewal.note(vpn, in: &failure.details) }
            if liveProcessRetries > 0 { failure.details[CartoucheBridgeRetry.field] = .number(Double(liveProcessRetries)) }
            // Apple revoked the certificate, or said that its session has
            // expired, or SideStore is not signed in: Cartouche no longer
            // renews itself on it either.
            CartoucheRenewals.shared.noteIfRevoked(failure)
            CartoucheRenewals.shared.noteIfSessionExpired(failure)
            CartoucheRenewals.shared.noteIfNotSignedIn(failure)
            failed(CartoucheRenewal.playerMessage(message, failure: failure), version: version, step: step, fraction: fraction,
                   failure: failure)
        } else {
            CartoucheReports.note((kind == .memory ? "Reinstall of Cartouche " : "Update to Cartouche ") + version + " installed")
            notice = CartoucheGameNotice(title: CartoucheText.updateInstalledTitle(version), message: CartoucheText.updateInstalledMessage)
        }
    }

    /// The title of PHASE of what the built-in SideStore installs: an
    /// update to VERSION, or the reinstall for Increased Memory Limit.
    func stepTitle(_ phase: Phase, version: String) -> String {
        switch (kind, phase) {
        case (.memory, .preparing): return CartoucheText.memoryReinstallPreparingTitle
        case (.memory, .installing): return CartoucheText.memoryReinstallInstallingTitle
        case (.update, .preparing): return CartoucheText.updatePreparingTitle(version)
        case (.update, .installing): return CartoucheText.updateInstallingTitle(version)
        }
    }

    /// What the player reads under it.
    func stepMessage(_ phase: Phase) -> String {
        switch (kind, phase) {
        case (.memory, .preparing): return CartoucheText.memoryReinstallPreparingMessage
        case (.memory, .installing): return CartoucheText.memoryReinstallInstallingMessage
        case (.update, .preparing): return CartoucheText.updatePreparingMessage
        case (.update, .installing): return CartoucheText.updateInstallingMessage
        }
    }

    /// What the built-in SideStore left of how its last update ended, once:
    /// AGE at most ago.
    private static func takeOutcome(maximumAge: TimeInterval = 3_600) -> CartoucheSideStoreOutcome? {
        let outcome = CartoucheStoreKeychain.data(CartoucheSideStoreOutcome.account)
            .flatMap { CartoucheSideStoreOutcome(data: $0, expecting: .update, maximumAge: maximumAge) }
        if outcome != nil {
            CartoucheStoreKeychain.remove(CartoucheSideStoreOutcome.account)
        }
        return outcome
    }

    /// The update to VERSION failed at STEP, as MESSAGE says, for the reason
    /// FAILURE gives. When Cartouche can tell what to do
    /// (CartoucheRenewalTrouble), MESSAGE says it in its own words
    /// (CartoucheRenewal.playerMessage), alone on the notice: up to 0.13.0,
    /// the notice always said to check LocalDevVPN and try again, before
    /// SideStore's words.
    /// SAYS WHAT TO DO: MESSAGE is Cartouche's own, alone on the notice.
    /// When the tunnel was down, the notice says instead that Cartouche
    /// starts it again by itself as soon as the tunnel is up, which it does
    /// once (CartoucheUpdateWait, decision 240); the report keeps MESSAGE.
    private func failed(_ message: String, version: String, step: String?, fraction: Double?, failure: CartoucheFailure,
                        saysWhatToDo ownWords: Bool = false) {
        var failure = failure
        let wait = CartoucheUpdateWait.of(failure, automatic: automatic)
        if automatic { failure.details[CartoucheUpdateWait.automaticField] = .flag(true) }
        if let wait { failure.details[CartoucheUpdateWait.field] = .text(wait.rawValue) }
        automatic = false
        let title = kind == .memory ? CartoucheText.memoryReinstallFailedTitle : CartoucheText.updateFailedTitle
        let report = CartoucheReports.make(.update, title, message: message, step: step,
                                           fraction: fraction, failure: failure, facts: [.init("New version", version)])
        problemReport = report
        waiting = wait.map { Waiting(wait: $0, kind: kind) }
        let saysWhatToDo = ownWords || CartoucheRenewalTrouble.of(failure) != nil
        let shown = wait != nil ? Self.waitingMessage(kind) : saysWhatToDo ? message : CartoucheText.updateFailed(message)
        notice = CartoucheGameNotice(title: title, message: shown, report: report)
    }

    /// What the card says of what waits for the tunnel, which it names: the
    /// update, or the reinstall for Increased Memory Limit.
    private static func waitingMessage(_ kind: Kind) -> String {
        kind == .memory ? CartoucheText.memoryReinstallWaitsForTunnel : CartoucheText.updateWaitsForTunnel
    }

    /// What came of the update that was under way when Cartouche closed.
    private func reportPendingUpdate() {
        guard let pending = defaults.string(forKey: Self.pendingKey) else { return }
        defaults.removeObject(forKey: Self.pendingKey)
        let pendingKind = defaults.string(forKey: Self.pendingKindKey).flatMap(Kind.init(rawValue:)) ?? .update
        defaults.removeObject(forKey: Self.pendingKindKey)
        let running = Self.runningVersion
        if pendingKind == .memory, !CartoucheVersion.isHigher(pending, than: running) {
            reportReinstall(running)
            return
        }
        if CartoucheVersion.isHigher(pending, than: running) {
            let message = CartoucheText.updateUnfinished(pending)
            // SideStore may have ended after Cartouche left the screen: what
            // it left says how, a day at most after.
            var failure = CartoucheFailure.sideStore(outcome: Self.takeOutcome(maximumAge: 86_400), message: nil, fraction: nil,
                                                     seconds: nil, vpn: nil, pairing: nil)
            failure.details["unfinished"] = .flag(true)
            if let retries = Self.takeLiveProcessRetries(updatedTo: pending) {
                failure.details[CartoucheBridgeRetry.field] = .number(Double(retries))
            }
            let report = CartoucheReports.make(.update, CartoucheText.updateUnfinishedTitle, message: message,
                                               failure: failure, facts: [.init("New version", pending)])
            notice = CartoucheGameNotice(title: CartoucheText.updateUnfinishedTitle, message: message, report: report)
        } else {
            CartoucheReports.note("Update to Cartouche " + pending + " installed")
            // The built-in SideStore installed it: through the tunnel, which
            // works then (decision 239), and signed in on this copy.
            CartoucheGuide.shared.noteTunnelWorked()
            CartoucheSetup.shared.noteSignIn(here: true)
            // What's new says so, with what the version brings.
            guard !CartoucheWhatsNew.shared.shows(running) else { return }
            noteInstalled(running)
        }
    }

    /// Cartouche opens on version RUNNING, which the built-in SideStore
    /// installed again for Increased Memory Limit: whether iOS gives it now.
    private func reportReinstall(_ running: String) {
        kind = .memory
        let retries = Self.takeLiveProcessRetries(updatedTo: running)
        if CartoucheDevice.hasIncreasedMemoryLimit {
            CartoucheReports.note("Reinstall of Cartouche " + running + " installed, with Increased Memory Limit")
            notice = CartoucheGameNotice(title: CartoucheText.memoryReinstallDoneTitle, message: CartoucheText.memoryReinstallDone)
        } else {
            // SideStore's action failed, or ended without Apple giving the
            // capability to the profile.
            let outcome = Self.takeOutcome(maximumAge: 86_400)
            var failure = outcome.map { !$0.ok } == true
                ? CartoucheFailure.sideStore(outcome: outcome, message: nil, fraction: nil, seconds: nil, vpn: nil, pairing: nil)
                : CartoucheFailure(.profile, stage: "memoryReinstall")
            if let retries { failure.details[CartoucheBridgeRetry.field] = .number(Double(retries)) }
            let report = CartoucheReports.make(.update, CartoucheText.memoryReinstallWithoutTitle,
                                               message: CartoucheText.memoryReinstallWithout, failure: failure,
                                               facts: [.init("New version", running)])
            problemReport = report
            notice = CartoucheGameNotice(title: CartoucheText.memoryReinstallWithoutTitle,
                                         message: CartoucheText.memoryReinstallWithout, report: report)
        }
    }

    /// Cartouche opens on version RUNNING, which the update installed.
    private func noteInstalled(_ running: String) {
        notice = CartoucheGameNotice(title: CartoucheText.updateInstalledTitle(running), message: CartoucheText.updatedMessage)
    }

    // MARK: Leaving the screen for the install

    /// SideStore posts "<bundle identifier>.SelfReinstall" as it starts
    /// installing over Cartouche (app/patches/sidestore/0010).
    private func observeInstall() {
        guard let bundleIdentifier = Self.bundleIdentifier else { return }
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            { _, _, _, _, _ in
                Task { @MainActor in CartoucheUpdates.shared.installStarted() }
            },
            "\(bundleIdentifier).SelfReinstall" as CFString,
            nil,
            .deliverImmediately)
    }

    fileprivate func installStarted() {
        guard phase == .preparing else { return }
        phase = .installing
        beginBackground()
        Task {
            // A moment to read why Cartouche leaves.
            try? await Task.sleep(for: .seconds(3))
            if phase == .installing { leaveToHomeScreen() }
        }
    }

    /// The home screen, as the Home button would: iOS can then close
    /// Cartouche and install the new version.
    func leaveToHomeScreen() {
        _ = UIApplication.shared.perform(NSSelectorFromString("suspend"))
    }

    /// Time for SideStore, which runs in Cartouche's LiveProcess, to hand
    /// the app to iOS once Cartouche has left the screen.
    private func beginBackground() {
        guard background == .invalid else { return }
        background = UIApplication.shared.beginBackgroundTask(withName: "Cartouche update") { [weak self] in
            // iOS calls this on the main thread, as the time runs out.
            Task { @MainActor in self?.endBackground() }
        }
    }

    private func endBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }
}
