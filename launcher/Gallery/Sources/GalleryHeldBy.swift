//
//  GalleryHeldBy.swift
//  CartoucheGallery
//
//  What held the gallery's main thread when its watch looked (GalleryWatch,
//  GalleryTesting.swift), told from the images of the frames of its call
//  stack, how a wait splits between what counts and what does not, and
//  which waits count on a Mac short of memory. It needs Foundation alone:
//  the UI tests' target builds it too, and WatchUITests checks it on stacks
//  the CI's Macs saw.
//

import Foundation

/// What held the main thread at a look of the watch.
enum GalleryHeldBy: Equatable {
    /// The gallery's own work, and iOS's for it: it counts.
    case gallery
    /// The tests' accessibility, which does not count: answering their
    /// questions, in iOS's accessibility or XCTest's, called by the run
    /// loop or a queue, with none of the gallery's own code above them; or
    /// loading code for iOS's accessibility, dyld called by it. iOS's
    /// accessibility also stands in for some of UIKit's methods, as the
    /// tests turn it on: there UIKit calls it, and the wait counts, but for
    /// what it loads. The first menu of a sheet's bar took 4.5 s on a CI
    /// Mac as an accessibility bundle, asked for the label of its action,
    /// loaded SpringBoardHome (Launcher screens, the run of b5abee9): with
    /// VoiceOver off, iOS loads none of it.
    case theTests
    /// Metal building a pipeline for RenderBox, SwiftUI's renderer, as the
    /// run loop has Core Animation commit what changed on the screen, with
    /// none of the gallery's own code on the way: it does not count, and the
    /// watch says how long it took, apart. RenderBox builds the pipelines of
    /// iOS's own drawing, its glass among them, as a screen first needs
    /// each, which a simulator does again in each process: on a CI Mac, up
    /// to 4.8 s after a tap that changed the game in focus, opened a game's
    /// sheet or showed a confirmation, which failed SavesUITests,
    /// ShortcutUITests and HomeFilterUITests on 1 December (RenderBox's
    /// "building pipeline plane_color-ca15jbebaba2 took 1.986565 seconds",
    /// in gallery-console.txt). None of these pipelines is Cartouche's own
    /// (decision 211).
    case metal

    /// Of a call stack whose frames are in IMAGES, the innermost first,
    /// each the path of its image or "" when none is known: what held the
    /// main thread. SYMBOL names the function of frame INDEX, asked of a
    /// frame of RenderBox alone; GALLERY is the path of the gallery's
    /// bundle, with its last slash.
    static func of(images: [String], symbol: (Int) -> String?, gallery: String) -> GalleryHeldBy {
        if answersTheTests(images, gallery: gallery) { return .theTests }
        if buildsAPipeline(images, symbol: symbol, gallery: gallery) { return .metal }
        return .gallery
    }

    /// The outermost frame in iOS's accessibility or XCTest's, if any.
    static func accessibilityEntry(_ images: [String]) -> Int? {
        images.lastIndex(where: isAccessibility)
    }

    private static func answersTheTests(_ images: [String], gallery: String) -> Bool {
        if let entry = accessibilityEntry(images), entry + 1 < images.count {
            let caller = name(images[entry + 1])
            let own = images[..<entry].contains { $0.hasPrefix(gallery) }
            if ["CoreFoundation", "Foundation", "libdispatch.dylib", "libxpc.dylib"].contains(caller) && !own { return true }
        }
        // Loading: the innermost frames of dyld's, whatever they run, asked
        // for by iOS's accessibility, through a bundle of Foundation's or not.
        guard let loading = images.firstIndex(where: isLoader) else { return false }
        let caller = images[loading...].firstIndex { !isLoader($0) && !isGoBetween($0) }
        return caller.map { isAccessibility(images[$0]) } ?? false
    }

    /// The innermost frame of RenderBox's calls Metal as it makes a render
    /// pipeline (RB::Device::render_pipeline_state, or
    /// make_render_pipeline_descriptor, which compiles its functions), with
    /// no frame of the gallery's own code between Metal's innermost frames
    /// and the run loop that had the screen drawn: Metal building one for
    /// what the gallery calls itself, such as SwiftUI's ImageRenderer, counts.
    private static func buildsAPipeline(_ images: [String], symbol: (Int) -> String?, gallery: String) -> Bool {
        guard let renderBox = images.firstIndex(where: { name($0) == "RenderBox" }), renderBox > 0,
              isMetal(images[renderBox - 1]) else { return false }
        let runLoop = images[renderBox...].firstIndex { name($0) == "CoreFoundation" } ?? images.count
        guard !images[..<runLoop].contains(where: { $0.hasPrefix(gallery) }) else { return false }
        return symbol(renderBox)?.contains("render_pipeline") == true
    }

    private static func name(_ image: String) -> String { (image as NSString).lastPathComponent }

    /// Metal, and the images it builds a pipeline with, such as the
    /// simulator's MTLSimDriver.
    private static func isMetal(_ image: String) -> Bool {
        let name = name(image)
        return name == "Metal" || name.hasPrefix("MTL") || name.hasPrefix("libMTL")
    }

    /// dyld, and what loads an image through it: dlopen, and the soft
    /// links by which a framework loads another the first time it needs it.
    private static func isLoader(_ image: String) -> Bool {
        ["dyld", "dyld_sim", "libdyld.dylib", "SoftLinking"].contains(name(image))
    }

    /// What can stand between dyld and the code that has an image loaded:
    /// a bundle loaded, and the messages that ask for it.
    private static func isGoBetween(_ image: String) -> Bool {
        ["Foundation", "CoreFoundation", "libobjc.A.dylib"].contains(name(image))
    }

    /// iOS's accessibility, which answers the tests' queries, and XCTest's
    /// part in the gallery, which waits for it to settle.
    private static func isAccessibility(_ image: String) -> Bool {
        let name = name(image)
        return image.contains("Accessibility") || image.contains(".axbundle/")
            || ["AX", "libAX", "XCT", "libXCT", "XCUI"].contains { name.hasPrefix($0) }
    }
}

/// How a wait of the main thread splits, from the looks the watch took
/// during it: each look stands for the time from it to the next one, or to
/// the answer; the first, from the question.
struct GalleryWaitParts: Equatable {
    /// What counts.
    var own: TimeInterval = 0
    /// For the tests' accessibility.
    var tests: TimeInterval = 0
    /// Metal building RenderBox's pipelines.
    var metal: TimeInterval = 0

    /// Of a wait of WAIT seconds, the main thread held by what LOOKS say,
    /// each AT seconds into it, in order.
    init(of wait: TimeInterval, looks: [(at: TimeInterval, heldBy: GalleryHeldBy)]) {
        for (index, look) in looks.enumerated() {
            let span = Self.span(of: index, in: looks.map(\.at), upTo: wait)
            switch look.heldBy {
            case .gallery: break
            case .theTests: tests += span
            case .metal: metal += span
            }
        }
        // Each look stands for no more than the wait.
        tests = min(tests, wait)
        metal = min(metal, wait - tests)
        own = wait - tests - metal
    }

    /// How long the look at INDEX of those at AT stands for, in a wait of
    /// WAIT seconds.
    static func span(of index: Int, in at: [TimeInterval], upTo wait: TimeInterval) -> TimeInterval {
        let from = index == 0 ? 0 : min(at[index], wait)
        let to = index + 1 < at.count ? min(at[index + 1], wait) : wait
        return max(0, to - from)
    }
}

/// A Mac short of memory, as GitHub's Macs of macOS 27.2.1 are once an
/// iPhone simulator is booted: each of the simulator's processes keeps its
/// own copy of what its libraries share elsewhere, and the Mac has 30 to
/// 34 % of its memory free rather than 62 to 64 %, for the same Xcode and
/// the same simulator. The gallery's main thread takes longer there for the
/// same work, whatever the change under test: under 45 % free, a wait of
/// the gallery's own counts only from 4 s, and the watch names the shorter
/// ones apart, as it does Metal's pipelines; from 45 %, and where the
/// memory free is not known, every wait counts, as before (decision 226).
enum GalleryShortOfMemory {
    /// The share of the Mac's memory free, in percent, under which it is
    /// short of memory.
    static let freeUnder = 45
    /// From how long a wait of the gallery's own counts on such a Mac.
    static let countsFrom: TimeInterval = 4

    /// Whether a wait of the gallery's own of OWN seconds counts, on a Mac
    /// with FREE percent of its memory free, nil where it is not known.
    static func counts(_ own: TimeInterval, free: Int?) -> Bool {
        guard let free, free < freeUnder else { return true }
        return own >= countsFrom
    }

    /// The share of the Mac's memory free, in percent, as macOS gives it to
    /// memory_pressure, its "System-wide memory free percentage", which
    /// heartbeat.py prints as the gallery builds: a simulator's processes
    /// ask the Mac's own kernel. Nil where it cannot be read.
    static func free() -> Int? {
        var level: UInt32 = 0
        var size = MemoryLayout<UInt32>.size
        guard sysctlbyname("kern.memorystatus_level", &level, &size, nil, 0) == 0,
              size == MemoryLayout<UInt32>.size, level <= 100 else { return nil }
        return Int(level)
    }
}
