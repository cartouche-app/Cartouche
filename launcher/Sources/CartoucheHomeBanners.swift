//
//  CartoucheHomeBanners.swift
//  Cartouche
//
//  Three of the banners over the home's shelf, which shows one at most
//  (CartoucheHomeView): the setup's while Cartouche is not set up, and
//  once the first game is installed while the automation of every night is
//  still to make (decision 159); once the first game is over, back on the
//  console, the offer of a saves folder while the saves are on this device
//  alone (CartoucheSavesOffer, decision 178); and saves that have waited
//  for days for the folder the player chose (CartoucheSavesWaiting,
//  decision 267). A × takes the automation's and the offer off the home for
//  good, and the last one until those saves went. On the iPhone and in the
//  console of the Mac, as the home.
//

import Combine
import SwiftUI

/// The banner over the home while Cartouche is not set up, or, once the
/// first game is installed, while the automation of every night is still
/// to make: that one has a ×, as the guide's card has, which takes it off
/// the home for good (CartoucheSetup.bannerHides).
@available(iOS 17.0, *)
struct CartoucheHomeSetupBanner: View {
    let action: () -> Void
    @ObservedObject private var setup = CartoucheSetup.shared
    @ObservedObject private var account = CartoucheAccount.shared

    var body: some View {
        HStack(spacing: 10) {
            Button {
                if setup.bannerHides { CartoucheOffer.nightlyBanner.tapped(at: .home) }
                action()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: setup.bannerIcon)
                        .font(.title3.weight(.semibold))
                        .frame(width: 42, height: 42)
                        .background(Color.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(setup.bannerTitle)
                            .font(.headline)
                        Text(setup.bannerDetail(signingInAgain: account.isAutomatic,
                                                registeringDevice: account.phase == .registeringDevice))
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    Spacer(minLength: 0)
                    if !setup.bannerHides {
                        Image(systemName: "chevron.right")
                            .font(.headline)
                            .opacity(0.7)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if setup.bannerHides {
                Button {
                    CartoucheOffer.nightlyHidden.tapped(at: .home)
                    withAnimation(.easeInOut(duration: 0.25)) { setup.hideBanner() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.2), in: Circle())
                        // As tall as the icon, so that the banner keeps its height.
                        .frame(width: 42, height: 42)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CartoucheText.setupBannerNightlyHide)
            }
        }
        .foregroundStyle(Color.white)
        .padding(14)
        .background(
            LinearGradient(colors: [CartoucheTheme.indigo, CartoucheTheme.pink.opacity(0.85)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// The offer of a saves folder over the home, once the first game is over
/// with the saves on this device alone (CartoucheSavesOffer): a tap opens
/// the Storage page, where the player chooses one, and its × takes it off
/// the home for good, as the automation's banner has.
@available(iOS 17.0, *)
struct CartoucheHomeSavesBanner: View {
    let action: () -> Void
    @ObservedObject private var offer = CartoucheSavesOffer.shared

    var body: some View {
        CartoucheHomeSavesBannerLook(symbol: "externaldrive.badge.icloud", title: CartoucheText.savesOfferTitle,
                                     detail: CartoucheText.savesOfferDetail, hideLabel: CartoucheText.savesOfferHide) {
            offer.open()
            action()
        } hide: {
            offer.hide()
        }
        .onAppear { offer.noteShown() }
    }
}

/// Saves that have waited for days for the player's saves folder, over the
/// home (CartoucheSavesWaiting): a tap opens the Storage page, which says
/// why, and its × takes it off the home until they went.
@available(iOS 17.0, *)
struct CartoucheHomeSavesWaitBanner: View {
    let notice: CartoucheSavesWaiting.Notice
    let action: () -> Void
    private let waits = CartoucheSaveBackups.shared.waits

    var body: some View {
        CartoucheHomeSavesBannerLook(symbol: "externaldrive.badge.xmark", title: CartoucheText.savesWaitTitle,
                                     detail: CartoucheText.savesWaitDetail(notice.folder, days: notice.days),
                                     hideLabel: CartoucheText.setupBannerNightlyHide) {
            waits.open()
            action()
        } hide: {
            waits.hide()
        }
    }
}

/// The look of the banners on the saves: what they say, which a tap opens,
/// and a × beside it.
@available(iOS 17.0, *)
private struct CartoucheHomeSavesBannerLook: View {
    let symbol: String
    let title: String
    let detail: String
    let hideLabel: String
    let open: () -> Void
    let hide: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: open) {
                HStack(spacing: 14) {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .frame(width: 42, height: 42)
                        .background(Color.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.headline)
                        Text(detail)
                            .font(.subheadline)
                            .opacity(0.85)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { hide() }
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 30, height: 30)
                    .background(Color.white.opacity(0.2), in: Circle())
                    // As tall as the icon, so that the banner keeps its height.
                    .frame(width: 42, height: 42)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hideLabel)
        }
        .foregroundStyle(Color.white)
        .padding(14)
        .background(
            LinearGradient(colors: [CartoucheTheme.indigo, CartoucheTheme.pink.opacity(0.85)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// The offer of a saves folder over the home (decision 178), on the iPhone
/// and on the Mac's console: once the player's first game is over, back on
/// the console, while the games' saves are on this device alone and the
/// player never chose where they go (CartoucheSavesOfferRule). The banner
/// goes once a saves folder is chosen, and for good once its × is tapped.
/// The game measurements hear when it first showed, each tap, and the kind
/// of storage the player chose after it showed (CartoucheOffer).
@MainActor
final class CartoucheSavesOffer: ObservableObject {
    static let shared = CartoucheSavesOffer()

    /// Whether the home shows it now.
    @Published private(set) var shows = false

    /// The player took it off the home.
    private static let hiddenKey = "Cartouche.savesOffer.hidden"
    /// When it first showed, which the measurements heard.
    private static let shownKey = "Cartouche.savesOffer.shown"
    /// A saves folder was chosen once it had shown, which they heard too.
    private static let takenKey = "Cartouche.savesOffer.taken"

    private var isHidden: Bool
    private var wasShown: Bool
    private var wasTaken: Bool
    private var sources: [AnyCancellable] = []
    #if CARTOUCHE_GALLERY || os(macOS)
    /// For a gallery, whether it shows, kept in memory, never told: nil
    /// otherwise.
    private var galleryShows: Bool?
    #endif

    private init() {
        let defaults = UserDefaults.standard
        isHidden = defaults.bool(forKey: Self.hiddenKey)
        wasShown = defaults.object(forKey: Self.shownKey) != nil
        wasTaken = defaults.bool(forKey: Self.takenKey)
        // What it follows, read once each change is made: a published
        // value tells before it changes.
        let changes: [AnyPublisher<Void, Never>] = [
            CartoucheGameStats.shared.$record.map { _ in () }.eraseToAnyPublisher(),
            CartoucheGameActions.shared.$running.map { _ in () }.eraseToAnyPublisher(),
            CartoucheStorageSettings.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
            CartoucheSaveBackups.shared.objectWillChange.map { _ in () }.eraseToAnyPublisher(),
        ]
        sources = changes.map { change in
            change.receive(on: DispatchQueue.main).sink { [weak self] in self?.read() }
        }
        read()
    }

    /// Whether the saves are on this device alone, the player never having
    /// chosen where they go: on the iPhone, no saves folder, none ever
    /// chosen nor stopped; on the Mac, the Builder keeping them in the
    /// folder it took by itself, in its own on this Mac's disk.
    private var needsFolder: Bool {
        #if os(macOS)
        return CartoucheSaveBackups.shared.keepsOnThisMacAlone
        #else
        let settings = CartoucheStorageSettings.shared
        #if CARTOUCHE_GALLERY
        // The gallery's settings are in memory, its earlier choices not.
        if galleryShows != nil { return settings.location(.saves) == nil }
        #endif
        return CartoucheSavesOfferRule.needsFolder(hasFolder: settings.location(.saves) != nil,
                                                   choseOnce: settings.chosen[.saves] != nil)
        #endif
    }

    /// Reads again whether it shows, and tells the measurements when it
    /// first does, and what the player chose after it.
    func read() {
        let needsFolder = self.needsFolder
        var shows = CartoucheSavesOfferRule.shows(played: CartoucheGameStats.shared.record.seconds,
                                                  playing: CartoucheGameActions.shared.running != nil,
                                                  needsFolder: needsFolder, hidden: isHidden)
        #if CARTOUCHE_GALLERY || os(macOS)
        if let galleryShows {
            shows = shows && galleryShows
            if shows != self.shows { self.shows = shows }
            return
        }
        #endif
        if shows != self.shows { self.shows = shows }
        if wasShown, !wasTaken, !needsFolder, let place = CartoucheStorageSettings.shared.location(.saves) {
            wasTaken = true
            UserDefaults.standard.set(true, forKey: Self.takenKey)
            tell(CartoucheOffer.takenEvent, CartoucheOffer.savesBanner.takenFields(kind: place.server.kind.rawValue))
        }
    }

    /// Its banner came on screen: the measurements hear it the first time.
    func noteShown() {
        #if CARTOUCHE_GALLERY || os(macOS)
        if galleryShows != nil { return }
        #endif
        guard !wasShown else { return }
        wasShown = true
        UserDefaults.standard.set(Date(), forKey: Self.shownKey)
        CartoucheReports.note("Saves folder offered on the home, the saves on this device alone")
        tell(CartoucheOffer.shownEvent, CartoucheOffer.savesBanner.fields(at: .home))
    }

    /// The player tapped it: the Storage page opens.
    func open() {
        CartoucheReports.note("Saves folder offered on the home: the player opens Storage")
        CartoucheOffer.savesBanner.tapped(at: .home)
    }

    /// The player tapped its ×: it goes, for good.
    func hide() {
        CartoucheReports.note("Saves folder offered on the home: the player took it off")
        CartoucheOffer.savesHidden.tapped(at: .home)
        isHidden = true
        #if CARTOUCHE_GALLERY || os(macOS)
        if galleryShows != nil {
            read()
            return
        }
        #endif
        UserDefaults.standard.set(true, forKey: Self.hiddenKey)
        read()
    }

    private func tell(_ event: String, _ fields: [String: CartoucheTelemetryValue]) {
        if #available(iOS 17.0, *) {
            CartoucheTelemetry.shared.event(event, fields: fields)
        }
    }

    #if CARTOUCHE_GALLERY || os(macOS)
    /// The offer as a gallery shows it (launcher/Gallery, the Builder's):
    /// when SHOWS, as Cartouche shows it; never otherwise; from then on in
    /// memory, the player's choices neither read nor kept, nothing told.
    func showForGallery(shows: Bool) {
        galleryShows = shows
        isHidden = false
        read()
    }
    #endif
}

/// Saves of the player's games that have waited for days for their saves
/// folder, for the home to say so (CartoucheSavesWait, decision 267), on
/// the iPhone and on the Mac's console: what keeps the saves in step with
/// the folder (CartoucheSaveBackups, each has its own) tells it what each
/// of its rounds left here.
@MainActor
final class CartoucheSavesWaiting: ObservableObject {
    /// What the home says.
    struct Notice: Equatable {
        /// The name of the saves folder, or of the server it is on, as the
        /// Storage page has it.
        var folder: String
        /// For how many days saves have waited for it.
        var days: Int
    }

    /// Nil while the home says nothing.
    @Published private(set) var notice: Notice?

    private static let key = "Cartouche.saves.wait"
    private let defaults: UserDefaults
    private var wait: CartoucheSavesWait
    /// The saves folder a round made since Cartouche opened left saves
    /// waiting for, by its name. Until one did, the home says nothing of
    /// the days before: when the server answers, they go within seconds.
    private var folder: String?
    #if CARTOUCHE_GALLERY || os(macOS)
    /// For a gallery, which says what it shows: the rounds are not heard.
    private var isInGallery = false
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        wait = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(CartoucheSavesWait.self, from: $0) }
            ?? CartoucheSavesWait()
    }

    /// What a round with the saves folder at PLACE, named FOLDER, did: the
    /// saves of the games LEFT, changed since they were last there, did not
    /// go; those of the games WENT did, or had nothing new.
    func note(left: Set<String>, went: Set<String>, at place: String, named folder: String, now: Date = Date()) {
        if !left.isEmpty { self.folder = folder }
        change(at: now) { $0.note(left: left, went: went, at: place, now: now) }
    }

    /// The games installed are GAMES.
    func keep(_ games: Set<String>) {
        change { $0.keep(games) }
    }

    /// The player changed the saves folder, or no longer has one.
    func forget() {
        change { $0 = CartoucheSavesWait() }
    }

    /// The player tapped it: the Storage page opens, which says why.
    func open() {
        CartoucheReports.note("Saves that wait, told on the home: the player opens Storage")
    }

    /// The player tapped its ×.
    func hide() {
        CartoucheReports.note("Saves that wait, told on the home: the player took it off")
        #if CARTOUCHE_GALLERY || os(macOS)
        if isInGallery { notice = nil }
        #endif
        change { $0.hide() }
    }

    private func change(at now: Date = Date(), _ change: (inout CartoucheSavesWait) -> Void) {
        #if CARTOUCHE_GALLERY || os(macOS)
        if isInGallery { return }
        #endif
        var next = wait
        change(&next)
        if next != wait {
            wait = next
            defaults.set(try? JSONEncoder().encode(wait), forKey: Self.key)
        }
        if wait.since.isEmpty { folder = nil }
        let notice = folder.flatMap { folder in wait.days(at: now).map { Notice(folder: folder, days: $0) } }
        guard notice != self.notice else { return }
        if let notice, self.notice == nil {
            CartoucheReports.note("Saves have waited for the saves folder for \(notice.days) days: the home says so")
        }
        withAnimation(.easeInOut(duration: 0.25)) { self.notice = notice }
    }

    #if CARTOUCHE_GALLERY || os(macOS)
    /// What the home says, as a gallery shows it (launcher/Gallery, the
    /// Builder's): NOTICE from then on, whatever the rounds do.
    func showForGallery(_ notice: Notice?) {
        isInGallery = true
        self.notice = notice
    }
    #endif
}

extension CartoucheOffer {
    /// Tells the game measurements the player tapped it at PLACE
    /// (CartoucheOffers.swift): here, as the home, the game sheet and the
    /// guide each have it, on the iPhone and on the Mac's console.
    @MainActor
    func tapped(at place: Place) {
        if #available(iOS 17.0, *) {
            CartoucheTelemetry.shared.event(Self.event, fields: fields(at: place))
        }
    }
}
