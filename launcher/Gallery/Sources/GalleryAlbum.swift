//
//  GalleryAlbum.swift
//  CartoucheGallery
//
//  The album of the scenario's game (work: album), as nxnative writes it in
//  the game's Documents (CartoucheGameAlbum): pictures named after the
//  moment they were saved and the game's title ID, the newest an hour ago,
//  the oldest four days ago. Never a picture of a game: landscapes drawn
//  here, each in colours of its own.
//

import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

enum GalleryAlbum {
    /// The game whose album this is, once the scenario has it.
    @MainActor private static var titleId: String?

    /// How many pictures the album holds.
    static let count = 11

    /// The game's album, in a data folder of the gallery's.
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GalleryAlbum/Game/Documents/album", isDirectory: true)
    }

    @MainActor
    static func prepare(titleId: String) {
        let manager = FileManager.default
        try? manager.removeItem(at: folder)
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            let names = DateFormatter()
            names.locale = Locale(identifier: "en_US_POSIX")
            names.dateFormat = "yyyyMMdd_HHmmss"
            let now = Date()
            for index in 0..<count {
                // Spread over four days, two in the same second once, as
                // nxnative names a second one _01.
                let taken = now.addingTimeInterval(-3_600 - Double(index) * 31_000 - Double(index * index) * 900)
                let stamp = names.string(from: index == 1 ? now.addingTimeInterval(-3_600) : taken)
                let name = stamp + "_" + titleId + (index == 1 ? "_01" : "") + ".png"
                guard let data = landscape(index, width: 1920, height: 1080) else { continue }
                try data.write(to: folder.appendingPathComponent(name))
            }
            self.titleId = titleId
        } catch {
            NSLog("[Gallery] cannot write the album: %@", String(describing: error))
        }
    }

    /// The album of APP, if it is the scenario's game.
    @MainActor
    static func folder(of app: LCAppModel) -> URL? {
        guard let titleId, app.appInfo.relativeBundlePath == titleId + ".app" else { return nil }
        return folder
    }

    /// A landscape of hills under a sky, in colours of INDEX, as a PNG.
    static func landscape(_ index: Int, width: Int, height: Int) -> Data? {
        let palettes: [(sky: (UInt32, UInt32), sun: UInt32, hills: [UInt32])] = [
            ((0x2B3A67, 0xF6A15F), 0xFFE29A, [0x4E3D6B, 0x2D2447, 0x18142B]),
            ((0x6EC6F0, 0xD9F2FB), 0xFFFFFF, [0x7CC47F, 0x3F8F5A, 0x1F5C3D]),
            ((0x0F1A3A, 0x3E2C68), 0xF2F0FF, [0x29315C, 0x1B2244, 0x0D1128]),
            ((0xF7C873, 0xFBE9C4), 0xFFF6DA, [0xD88B4A, 0xA65A33, 0x6B3523]),
            ((0x8FD3E8, 0xF4D3E8), 0xFFFFFF, [0xB5D99C, 0x6FAE7B, 0x3E7A5E]),
            ((0x1B4F72, 0x5DADE2), 0xFDFEFE, [0x1F618D, 0x154360, 0x0B2638]),
        ]
        let palette = palettes[index % palettes.count]
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let w = CGFloat(width), h = CGFloat(height)
        if let sky = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                colors: [color(palette.sky.0), color(palette.sky.1)] as CFArray, locations: [0, 1]) {
            context.drawLinearGradient(sky, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.3), options: [.drawsAfterEndLocation])
        }
        // The sun, or the moon, somewhere in the sky.
        let sunX = w * (0.2 + 0.6 * CGFloat((index * 37) % 11) / 10), sunY = h * (0.6 + 0.08 * CGFloat(index % 3))
        context.setFillColor(color(palette.sun, alpha: 0.9))
        context.fillEllipse(in: CGRect(x: sunX - h * 0.08, y: sunY - h * 0.08, width: h * 0.16, height: h * 0.16))
        // Three rows of hills, the farthest first.
        for (row, hill) in palette.hills.enumerated() {
            let base = h * (0.52 - 0.14 * CGFloat(row))
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 0))
            for step in 0...48 {
                let x = w * CGFloat(step) / 48
                let phase = CGFloat(index * 3 + row * 5)
                let y = base + h * 0.06 * sin(x / w * .pi * CGFloat(2 + row) + phase)
                    + h * 0.025 * sin(x / w * .pi * CGFloat(7 + row * 2) + phase * 1.7)
                path.addLine(to: CGPoint(x: x, y: y))
            }
            path.addLine(to: CGPoint(x: w, y: 0))
            path.closeSubpath()
            context.addPath(path)
            context.setFillColor(color(hill))
            context.fillPath()
        }
        guard let image = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, "public.png" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    private static func color(_ rgb: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255, alpha: alpha)
    }
}

/// The album's page, or its newest picture open, once the album is read.
@available(iOS 17.0, *)
struct GalleryAlbumScreen: View {
    let game: String
    let opensPicture: Bool
    @StateObject private var album = CartoucheAlbumWatch(folder: GalleryAlbum.folder)
    @State private var read = false

    var body: some View {
        NavigationStack {
            if read {
                if opensPicture, let newest = album.pictures.first {
                    CartoucheAlbumPictureView(game: game, album: album, shown: newest.id)
                } else {
                    CartoucheAlbumView(game: game, album: album)
                }
            }
        }
        .task {
            await album.lookAgain()
            read = true
        }
    }
}
