//
//  CartoucheAlbumView.swift
//  Cartouche
//
//  A game's album (CartoucheGameAlbum.swift): the pictures the game saved
//  to it, as nxnative writes them. On the game's sheet, once it holds one,
//  the newest in a row, each opening it, and the way to all of them, with
//  how many. Its page: what the album is, Save all to Photos, Share all
//  and, on the Mac, Show in Finder, then every picture, the newest first,
//  each with Save to Photos, Share and Delete when touched and held. A
//  picture opens over the page, large, the others beside it, with Save to
//  Photos across the screen, then Share and Delete. Save to Photos asks
//  iOS to add them to the library only (NSPhotoLibraryAddUsageDescription,
//  app/scripts/package.sh): Cartouche never reads Photos. The same pages in the console on the Mac, its words
//  of a Mac (builder/mac/console/Console.xcstrings), where macOS asks the same
//  (builder/mac/bundle.sh) and the pictures are already in the Mac's
//  Pictures folder.
//

import ImageIO
import SwiftUI
#if canImport(Photos)
import Photos
#endif

// MARK: The album's pictures

/// The pictures of a game's album, read again as its sheet and its pages
/// show and as they change it, off the main thread.
@MainActor
final class CartoucheAlbumWatch: ObservableObject {
    @Published private(set) var pictures: [CartoucheAlbumPicture] = []
    /// The album's folder, where nxnative saves the game's pictures; nil
    /// for a game that has no data folder yet.
    @Published private(set) var folder: URL?

    init(folder: URL? = nil) {
        self.folder = folder
    }

    func look(_ folder: URL?) async {
        self.folder = folder
        guard let folder else {
            pictures = []
            return
        }
        let found = await Task.detached(priority: .utility) { CartoucheGameAlbum.pictures(in: folder) }.value
        guard self.folder == folder, found != pictures else { return }
        pictures = found
    }

    /// Reads the album again: the game behind the console may have saved
    /// one since.
    func lookAgain() async {
        await look(folder)
    }

    fileprivate func removed(_ picture: CartoucheAlbumPicture) {
        pictures.removeAll { $0.id == picture.id }
    }
}

// MARK: On the sheet

@available(iOS 17.0, *)
struct CartoucheAlbumSection: View {
    /// The game's name, for its pages' reports.
    let game: String
    @ObservedObject var album: CartoucheAlbumWatch

    /// The row of the newest pictures, which a list can scroll to.
    static let row = "album"
    /// How many pictures the sheet shows.
    static let newest = 8

    #if CARTOUCHE_GALLERY
    /// Where the row is in the window, once the list has laid it out, for
    /// the gallery's screenshot of the sheet at its album.
    static var galleryRowFrame: CGRect?
    #endif

    var body: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(album.pictures.prefix(Self.newest)) { picture in
                        NavigationLink {
                            CartoucheAlbumPictureView(game: game, album: album, shown: picture.id)
                        } label: {
                            CartoucheAlbumThumbnail(picture: picture, height: 96)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            .id(Self.row)
            #if CARTOUCHE_GALLERY
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Self.galleryRowFrame = $0 }
            #endif
            NavigationLink {
                CartoucheAlbumView(game: game, album: album)
            } label: {
                LabeledContent {
                    Text(CartoucheText.albumCount(album.pictures.count))
                } label: {
                    Label(CartoucheText.albumTitle, systemImage: "photo.on.rectangle.angled")
                }
            }
        }
    }
}

// MARK: The page

@available(iOS 17.0, *)
struct CartoucheAlbumView: View {
    let game: String
    @ObservedObject var album: CartoucheAlbumWatch

    @State private var working = false
    @State private var outcome: CartoucheAlbumOutcome?
    @State private var deleting: CartoucheAlbumPicture?
    /// The picture opened over the page, by its name: a button rather than
    /// a link in the grid, which a list would give a chevron each.
    @State private var opened: String?

    // Written out: the private state above would make the synthesized
    // initializer private.
    init(game: String, album: CartoucheAlbumWatch) {
        self.game = game
        self.album = album
    }

    private static let columns = [GridItem(.adaptive(minimum: 150, maximum: 260), spacing: 8)]

    var body: some View {
        List {
            Section {
                Text(CartoucheText.albumIntro)
                LabeledContent(CartoucheText.albumCount(album.pictures.count)) {
                    Text(CartoucheText.fileSize(CartoucheGameAlbum.size(of: album.pictures)))
                }
                Button {
                    Task { await save(album.pictures) }
                } label: {
                    Label(CartoucheText.albumSaveAll, systemImage: "square.and.arrow.down")
                }
                .disabled(working || album.pictures.isEmpty)
                ShareLink(items: album.pictures.map(\.url)) {
                    Label(CartoucheText.albumShareAll, systemImage: "square.and.arrow.up")
                }
                .disabled(album.pictures.isEmpty)
                #if os(macOS)
                if let folder = album.folder {
                    Button {
                        CartoucheAlbumFinder.show(album.pictures.first?.url ?? folder)
                    } label: {
                        Label(CartoucheText.albumShowInFinder, systemImage: "folder")
                    }
                }
                #endif
            }
            if let outcome {
                Section {
                    CartoucheAlbumOutcomeView(outcome: outcome)
                }
            }
            Section {
                LazyVGrid(columns: Self.columns, spacing: 8) {
                    ForEach(album.pictures) { picture in
                        Button {
                            opened = picture.id
                        } label: {
                            CartoucheAlbumThumbnail(picture: picture)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                Task { await save([picture]) }
                            } label: {
                                Label(CartoucheText.albumSave, systemImage: "square.and.arrow.down")
                            }
                            ShareLink(item: picture.url) {
                                Label(CartoucheText.albumShare, systemImage: "square.and.arrow.up")
                            }
                            Button(role: .destructive) {
                                deleting = picture
                            } label: {
                                Label(CartoucheText.albumDelete, systemImage: "trash")
                            }
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
            }
        }
        .cartoucheStageBackground()
        .navigationTitle(CartoucheText.albumTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .cartoucheConsolePage(CartoucheText.albumTitle)
        #endif
        .navigationDestination(item: $opened) { shown in
            CartoucheAlbumPictureView(game: game, album: album, shown: shown)
        }
        .overlay {
            if working {
                CartoucheAlbumWorking()
            }
        }
        .cartoucheAlbumDeleteQuestion($deleting) { picture in
            await delete(picture)
        }
        .task { await album.lookAgain() }
    }

    private func save(_ pictures: [CartoucheAlbumPicture]) async {
        working = true
        outcome = await CartoucheAlbumPhotos.save(pictures, of: game)
        working = false
    }

    private func delete(_ picture: CartoucheAlbumPicture) async {
        outcome = await CartoucheAlbumPhotos.delete(picture, of: game, from: album)
    }
}

/// The album's page by its folder alone, as the console on the Mac opens it
/// over the sheet for its gallery.
@available(iOS 17.0, *)
struct CartoucheAlbumFolderView: View {
    let game: String
    @StateObject private var album: CartoucheAlbumWatch

    init(game: String, folder: URL?) {
        self.game = game
        self._album = StateObject(wrappedValue: CartoucheAlbumWatch(folder: folder))
    }

    var body: some View {
        CartoucheAlbumView(game: game, album: album)
    }
}

// MARK: A picture

/// A picture of the album, large, and the others beside it: swiped to on
/// the iPhone, Previous and Next on the Mac and on the iPhone too.
@available(iOS 17.0, *)
struct CartoucheAlbumPictureView: View {
    let game: String
    @ObservedObject var album: CartoucheAlbumWatch
    /// The picture shown, by its name.
    @State private var shown: String

    @State private var working = false
    @State private var outcome: CartoucheAlbumOutcome?
    @State private var deleting: CartoucheAlbumPicture?
    @Environment(\.dismiss) private var dismiss

    init(game: String, album: CartoucheAlbumWatch, shown: String) {
        self.game = game
        self.album = album
        self._shown = State(initialValue: shown)
    }

    private var index: Int? { album.pictures.firstIndex { $0.id == shown } }
    private var picture: CartoucheAlbumPicture? { index.map { album.pictures[$0] } }

    var body: some View {
        VStack(spacing: 12) {
            pictures
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let outcome {
                CartoucheAlbumOutcomeView(outcome: outcome)
                    .padding(.horizontal, 20)
            }
            if let picture {
                actions(picture)
            }
        }
        .padding(.bottom, 12)
        .background(CartoucheStage(key: nil))
        .navigationTitle(picture.map { CartoucheText.dateAndTime($0.taken) } ?? CartoucheText.albumTitle)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        .cartoucheConsolePage(picture.map { CartoucheText.dateAndTime($0.taken) } ?? CartoucheText.albumTitle,
                              back: CartoucheText.albumTitle)
        #endif
        .overlay {
            if working {
                CartoucheAlbumWorking()
            }
        }
        .cartoucheAlbumDeleteQuestion($deleting) { picture in
            let next = index.flatMap { album.pictures.indices.contains($0 + 1) ? album.pictures[$0 + 1].id : nil }
                ?? index.flatMap { $0 > 0 ? album.pictures[$0 - 1].id : nil }
            outcome = await CartoucheAlbumPhotos.delete(picture, of: game, from: album)
            if album.pictures.isEmpty {
                dismiss()
            } else if let next, !album.pictures.contains(where: { $0.id == shown }) {
                shown = next
            }
        }
        .onChange(of: shown) { _, _ in outcome = nil }
    }

    @ViewBuilder
    private var pictures: some View {
        #if os(iOS)
        TabView(selection: $shown) {
            ForEach(album.pictures) { picture in
                CartoucheAlbumImage(picture: picture)
                    .padding(.horizontal, 12)
                    .tag(picture.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        #else
        if let picture {
            CartoucheAlbumImage(picture: picture)
                .padding(.horizontal, 20)
        }
        #endif
    }

    /// Save to Photos across the screen, then the way to the picture
    /// before, Share, Delete and the way to the next: a row of five with
    /// their names was too wide for an iPhone.
    private func actions(_ picture: CartoucheAlbumPicture) -> some View {
        VStack(spacing: 10) {
            Button {
                Task {
                    working = true
                    outcome = await CartoucheAlbumPhotos.save([picture], of: game)
                    working = false
                }
            } label: {
                Label(CartoucheText.albumSave, systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(working)
            HStack(spacing: 10) {
                Button {
                    step(by: -1)
                } label: {
                    Label(CartoucheText.albumPrevious, systemImage: "chevron.left")
                        .labelStyle(.iconOnly)
                }
                .disabled((index ?? 0) == 0)
                .keyboardShortcut(.leftArrow, modifiers: [])
                Spacer(minLength: 0)
                ShareLink(item: picture.url) {
                    Label(CartoucheText.albumShare, systemImage: "square.and.arrow.up")
                }
                #if os(macOS)
                Button {
                    CartoucheAlbumFinder.show(picture.url)
                } label: {
                    Label(CartoucheText.albumShowInFinder, systemImage: "folder")
                        .labelStyle(.iconOnly)
                }
                #endif
                Button(role: .destructive) {
                    deleting = picture
                } label: {
                    Label(CartoucheText.albumDelete, systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                Spacer(minLength: 0)
                Button {
                    step(by: 1)
                } label: {
                    Label(CartoucheText.albumNext, systemImage: "chevron.right")
                        .labelStyle(.iconOnly)
                }
                .disabled((index ?? 0) >= album.pictures.count - 1)
                .keyboardShortcut(.rightArrow, modifiers: [])
            }
            .lineLimit(1)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(.horizontal, 16)
    }

    private func step(by offset: Int) {
        guard let index, album.pictures.indices.contains(index + offset) else { return }
        withAnimation { shown = album.pictures[index + offset].id }
    }
}

// MARK: Pictures, drawn

/// A picture of the album, small: cut to the width of a TV's picture.
@available(iOS 17.0, *)
struct CartoucheAlbumThumbnail: View {
    let picture: CartoucheAlbumPicture
    /// Its height, in a row; the width of its column, in a grid.
    var height: CGFloat?
    @State private var image: CGImage?

    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(height: height)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(CartoucheText.dateAndTime(picture.taken))
            .task(id: picture) {
                image = await CartoucheAlbumImages.image(of: picture.url, pixels: 480)
            }
    }
}

/// A picture of the album, whole, as large as the room it has.
@available(iOS 17.0, *)
struct CartoucheAlbumImage: View {
    let picture: CartoucheAlbumPicture
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement()
        .accessibilityLabel(CartoucheText.dateAndTime(picture.taken))
        .task(id: picture) {
            image = await CartoucheAlbumImages.image(of: picture.url, pixels: 2_560)
        }
    }
}

/// The album's pictures, read at the size they show at, and kept a while.
enum CartoucheAlbumImages {
    nonisolated(unsafe) private static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.countLimit = 120
        return cache
    }()

    /// The picture at URL, its longer side PIXELS at most.
    static func image(of url: URL, pixels: Int) async -> CGImage? {
        let key = "\(pixels) \(url.path)" as NSString
        if let kept = cache.object(forKey: key) { return kept }
        let read = await Task.detached(priority: .userInitiated) { () -> CGImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: pixels,
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        }.value
        if let read { cache.setObject(read, forKey: key) }
        return read
    }
}

// MARK: Photos

/// What saving to Photos, or deleting a picture, came to.
enum CartoucheAlbumOutcome {
    case saved(Int)
    /// The player did not let Cartouche add to Photos.
    case denied
    case failed(CartoucheReport)
}

@available(iOS 17.0, *)
private struct CartoucheAlbumOutcomeView: View {
    let outcome: CartoucheAlbumOutcome

    var body: some View {
        switch outcome {
        case .saved(let count):
            Label(CartoucheText.albumSaved(count), systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.green)
        case .denied:
            Label(CartoucheText.albumDenied, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
        case .failed(let report):
            VStack(alignment: .leading, spacing: 6) {
                Label(report.title, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                Text(report.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                CartoucheReportButton(report: report)
            }
        }
    }
}

enum CartoucheAlbumPhotos {
    /// Adds PICTURES to Photos, each with the moment the game saved it,
    /// once the player lets Cartouche add to the library, which iOS asks
    /// once; Cartouche never reads it.
    @MainActor
    static func save(_ pictures: [CartoucheAlbumPicture], of game: String) async -> CartoucheAlbumOutcome {
        guard !pictures.isEmpty else { return .saved(0) }
        #if canImport(Photos)
        let allowed = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard allowed == .authorized || allowed == .limited else {
            CartoucheReports.note("Album of " + game + ": Photos not allowed (" + String(allowed.rawValue) + ")")
            return .denied
        }
        do {
            try await add(pictures)
            CartoucheReports.note("Album of " + game + ": " + String(pictures.count) + " saved to Photos")
            return .saved(pictures.count)
        } catch {
            return .failed(CartoucheReports.make(.album, CartoucheText.albumSaveFailed, message: error.localizedDescription,
                                                 error: error, step: "Saving pictures of " + game + " to Photos",
                                                 stage: "albumSave",
                                                 facts: [.init("Pictures", String(pictures.count)),
                                                         .init("Size", CartoucheReport.bytes(Int64(clamping: CartoucheGameAlbum.size(of: pictures))))]))
        }
        #else
        return .denied
        #endif
    }

    #if canImport(Photos)
    /// The change Photos makes on a queue of its own, never the main
    /// actor's.
    nonisolated private static func add(_ pictures: [CartoucheAlbumPicture]) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            for picture in pictures {
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = picture.url.lastPathComponent
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, fileURL: picture.url, options: options)
                request.creationDate = picture.taken
            }
        }
    }
    #endif

    /// Deletes PICTURE from the album of GAME.
    @MainActor
    static func delete(_ picture: CartoucheAlbumPicture, of game: String, from album: CartoucheAlbumWatch) async -> CartoucheAlbumOutcome? {
        guard let folder = album.folder else { return nil }
        do {
            try await Task.detached(priority: .userInitiated) { try CartoucheGameAlbum.delete(picture, in: folder) }.value
            album.removed(picture)
            CartoucheReports.note("Album of " + game + ": a picture deleted")
            return nil
        } catch {
            await album.lookAgain()
            return .failed(CartoucheReports.make(.album, CartoucheText.albumDeleteFailed, message: error.localizedDescription,
                                                 error: error, step: "Deleting a picture of " + game, stage: "albumDelete"))
        }
    }
}

// MARK: Shared parts

@available(iOS 17.0, *)
private struct CartoucheAlbumWorking: View {
    var body: some View {
        ProgressView()
            .controlSize(.large)
            .padding(28)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

@available(iOS 17.0, *)
private extension View {
    /// Asks whether to delete the picture DELETING holds, and does it.
    func cartoucheAlbumDeleteQuestion(_ deleting: Binding<CartoucheAlbumPicture?>,
                                      delete: @escaping (CartoucheAlbumPicture) async -> Void) -> some View {
        confirmationDialog(CartoucheText.albumDeleteQuestion,
                           isPresented: Binding(get: { deleting.wrappedValue != nil },
                                                set: { if !$0 { deleting.wrappedValue = nil } }),
                           titleVisibility: .visible, presenting: deleting.wrappedValue) { picture in
            Button(CartoucheText.albumDelete, role: .destructive) {
                deleting.wrappedValue = nil
                Task { await delete(picture) }
            }
            Button(CartoucheText.cancel, role: .cancel) {}
        } message: { _ in
            Text(CartoucheText.albumDeleteMessage)
        }
    }
}
