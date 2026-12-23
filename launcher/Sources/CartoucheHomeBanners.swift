//
//  CartoucheHomeBanners.swift
//  Cartouche
//
//  Two of the banners over the home's shelf, which shows one at most
//  (CartoucheHomeView): the setup's while Cartouche is not set up, and
//  once the first game is installed while the automation of every night is
//  still to make (decision 159); and, once the first game is over, back on
//  the console, the offer of a saves folder while the saves are on this
//  device alone (CartoucheSavesOffer, decision 178). The last two have a ×
//  that takes them off the home for good. On the iPhone and in the console
//  of the Mac, as the home.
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
        HStack(spacing: 10) {
            Button {
                offer.open()
                action()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "externaldrive.badge.icloud")
                        .font(.title3.weight(.semibold))
                        .frame(width: 42, height: 42)
                        .background(Color.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CartoucheText.savesOfferTitle)
                            .font(.headline)
                        Text(CartoucheText.savesOfferDetail)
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
                withAnimation(.easeInOut(duration: 0.25)) { offer.hide() }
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
            .accessibilityLabel(CartoucheText.savesOfferHide)
        }
        .foregroundStyle(Color.white)
        .padding(14)
        .background(
            LinearGradient(colors: [CartoucheTheme.indigo, CartoucheTheme.pink.opacity(0.85)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onAppear { offer.noteShown() }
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
