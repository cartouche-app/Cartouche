//
//  GalleryTesting.swift
//  CartoucheGallery
//
//  What the launcher's UI tests (launcher/Gallery/UITests) need of the
//  gallery, which they open on the whole console as Cartouche shows it
//  (-GalleryScreen root) and drive with taps:
//
//  - a clean start (-GalleryTest 1): what an earlier test left in the
//    gallery's defaults and its Application Support goes, such as a wait
//    Apple asked for or a game renamed; the first game's guide opens by
//    itself, as on a new install (CartoucheGamesView);
//  - a watch on the main thread (GalleryWatch), asked ten times a second
//    from another thread how long it takes to answer, read out by an
//    element of the accessibility tree that the tests read
//    (gallery.watch): a test fails when the main thread was held, even if
//    the screen came back afterwards, but for the time it spent answering
//    the tests' own accessibility queries, or waiting for Metal to build
//    the pipelines of iOS's own drawing, which the watch tells by where
//    the main thread is (GalleryMainThread.c, GalleryHeldBy.swift); on a
//    Mac short of memory, from 4 s alone (GalleryShortOfMemory);
//  - the main thread held on purpose, once, a second after the watch
//    starts counting (-GalleryHoldMainThread 1.5, in seconds), which the
//    watch must see: a watch that saw nothing would let every test pass;
//  - for a test that types, the keyboard shown once and put away as the
//    gallery opens, before the watch counts (-GalleryKeyboard 1,
//    GalleryKeyboard below): its first showing in a process holds the
//    main thread for seconds on a simulator of a CI Mac, as iOS loads it,
//    which says nothing of Cartouche's own code;
//  - for a test that turns the iPhone, UIKit's animations off
//    (-GalleryTurns 1, GalleryTest.prepared below): the iPhone turns at
//    once, and leaves no animation that XCTest then waits for;
//  - an IPA to pick, Test Game.ipa in the gallery's Documents, which the
//    Files picker shows under On My iPhone › Gallery, as uitests.sh puts
//    one in On My iPhone: the stand-in install says over the console which
//    file it was given (GalleryStubs.swift); a certificate to pick beside
//    it, Test Certificate.p12, for the import of the player's own
//    certificate; an image of a game's files, romfs.img, for the message
//    of an IPA built without them (GalleryGameFiles.swift); and what
//    stands for the player's copy of a game, Test Copy.nsp, picked for a
//    game or opened from another app (GalleryImportedFile.swift);
//  - a game started, which the stand-in start says over the console, with
//    how many starts so far, as an install says its IPA; and an app
//    uninstalled, which goes from the player's apps;
//  - Siri or a shortcut asking for a game, as iOS hands Cartouche its
//    action Play a Game (GalleryShortcut below): as the gallery opens,
//    before its console is on screen (-GalleryShortcut <title ID>), or each
//    time a test posts GalleryShortcut.posted (-GalleryShortcutOnPost
//    <title ID>);
//  - the pairing file in place without the rest of the setup
//    (-GalleryPairing 1), so that the Apple ID can be signed in;
//  - the built-in SideStore's sign-in, stood in for (GallerySideStore
//    below);
//  - a server of the storage tried again, as Try again does: once it has
//    answered or given up, the gallery posts GalleryTried.posted, which
//    the test waits for rather than for the knock's patience (GalleryTried
//    below).
//

import Combine
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum GalleryTest {
    private static var defaults: UserDefaults { .standard }

    /// Whether the UI tests opened the gallery.
    static var isOn: Bool { defaults.bool(forKey: "GalleryTest") }

    /// The IPA the tests pick in the Files picker.
    static let ipaName = "Test Game.ipa"
    /// The certificate they pick there, for Cartouche signed with the
    /// player's own certificate.
    static let certificateName = "Test Certificate.p12"
    /// The image of a game's files they pick there, from the message of an
    /// IPA built without them: the head of one, which the stand-in install
    /// does not read.
    static let romfsName = "romfs.img"
    static let standInRomfs = Data("DMROMFS1".utf8) + Data(count: 24)
    /// What stands for the player's copy of a game, which its name alone
    /// tells (CartoucheImportedFile): there is no game in it.
    static let copyName = "Test Copy.nsp"
    static let standInCopy = Data("No game in it.\n".utf8)

    /// First thing as the gallery starts, before any part of the launcher
    /// reads its defaults.
    static func start() {
        guard isOn else { return }
        // Before anything logs: what the gallery logs never waits for the
        // tests' runner to read it (GalleryStandardError.swift).
        GalleryStandardError.start()
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: bundleIdentifier)
        }
        // And what the launcher keeps in files: the info the player gave a
        // game, the play times, the reports.
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: support)
        let hold = defaults.double(forKey: "GalleryHoldMainThread")
        GalleryWatch.shared.start(holding: hold > 0 ? hold : nil)
    }

    /// Once the scenario has put its files in place (GalleryScenario.prepare).
    @MainActor
    static func prepared() {
        guard isOn else { return }
        // Before each tap and after it, XCTest waits 60 s at most for the
        // gallery's animations to end. On 1 January 2027, an animation that
        // a turn had left never ended for it, though nothing moved any more
        // on the screen, in 3 of 17 runs of the tests that turn the iPhone:
        // three minutes lost each time, and the button that says for two
        // seconds that the report is copied looked at a minute too late
        // (Launcher screens, run 53152084022). The keyboard had left one
        // too (GalleryKeyboard). What these tests look at is where the
        // buttons are once the iPhone has turned.
        if defaults.bool(forKey: "GalleryTurns") { UIView.setAnimationsEnabled(false) }
        if defaults.bool(forKey: "GalleryPairing") {
            // Where the scenario puts it once the setup is done.
            let folder = CartouchePairing.storeDocuments
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? Data("gallery".utf8).write(to: folder.appendingPathComponent(CartouchePairing.importName))
            CartoucheSetup.shared.refresh()
        }
        // Whether iOS knows the IPA's type, or makes one up from its
        // extension, which the Files picker may then not take.
        NSLog("[Gallery] the type of an IPA: %@", UTType(filenameExtension: "ipa")?.identifier ?? "none")
        // An empty ZIP archive: the stand-in install reads none of it.
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let empty = Data([0x50, 0x4B, 0x05, 0x06] + [UInt8](repeating: 0, count: 18))
        // And a .p12, which iOS reads without its key or its certificate,
        // for the import of the player's own certificate, a romfs.img, and
        // what stands for a copy of a game.
        for (name, data) in [(ipaName, empty), (certificateName, GalleryScenario.standInPKCS12), (romfsName, standInRomfs),
                             (copyName, standInCopy)] {
            do {
                try data.write(to: documents.appendingPathComponent(name), options: .atomic)
            } catch {
                NSLog("[Gallery] cannot write %@: %@", name, String(describing: error))
            }
        }
        // And from now on, says when the storage's servers were tried again.
        GalleryTried.start()
    }

    /// How many installs the gallery was asked for since it started.
    @MainActor private static var installs = 0

    /// What the stand-in install does with an IPA the player picked or
    /// opened Cartouche with: says which, and how many installs so far, over
    /// the console, a second later, once the picker and the sheet it showed
    /// over have gone. The tests read it as an alert. With a copy of a game,
    /// what Cartouche says of it, at once, as Cartouche does.
    @MainActor
    static func install(_ url: URL, with actions: CartoucheGameActions) {
        let name = url.lastPathComponent
        if isOn, let file = CartoucheImportedFile(name: name) {
            actions.notice = GalleryImportedFile.notice(file, named: name)
            return
        }
        say(install: name, with: actions)
    }

    /// And with the romfs.img the player chose in Files, from the message
    /// of an IPA built without its game files: "Install 1: Test Game.ipa
    /// with romfs.img".
    @MainActor
    static func install(_ source: CartoucheInstallQuestion.Source, gameFiles image: URL, with actions: CartoucheGameActions) {
        let ipa: String
        switch source {
        case .file(let url): ipa = url.lastPathComponent
        case .stored(let game): ipa = game.fileName
        case .cloud(let game): ipa = game.name
        }
        say(install: ipa + " with " + image.lastPathComponent, with: actions)
    }

    @MainActor
    private static func say(install what: String, with actions: CartoucheGameActions) {
        guard isOn else { return }
        installs += 1
        let message = "Install \(installs): \(what)"
        NSLog("[Gallery] %@", message)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            actions.notice = CartoucheGameNotice(title: installTitle, message: message)
        }
    }

    /// The title of the alert the stand-in install shows.
    static let installTitle = "Gallery install"

    /// How many games the gallery was asked to start since it opened.
    @MainActor private static var plays = 0

    /// What the stand-in start does with a game the player, Siri or a
    /// shortcut started: says which, and how many starts so far, over the
    /// console, half a second later, once what was over it has gone. The
    /// tests read it as an alert.
    @MainActor
    static func play(_ app: LCAppModel, with actions: CartoucheGameActions) {
        guard isOn else { return }
        plays += 1
        let message = "Play \(plays): \(app.displayName)"
        NSLog("[Gallery] %@", message)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            actions.notice = CartoucheGameNotice(title: playTitle, message: message)
        }
    }

    /// The title of the alert the stand-in start shows.
    static let playTitle = "Gallery play"

    /// How many apps the gallery was asked to uninstall since it opened.
    @MainActor private static var uninstalls = 0

    /// What the stand-in uninstall does with an app: takes it out of the
    /// player's apps, as LiveContainer's list loses it, and says which,
    /// and how many uninstalls so far, over the console, half a second
    /// later, once what was over it has gone. The tests read it as an
    /// alert.
    @MainActor
    static func uninstall(_ app: LCAppModel, with actions: CartoucheGameActions) {
        guard isOn else { return }
        uninstalls += 1
        DataManager.shared.model.apps.removeAll { $0 === app }
        let message = "Uninstall \(uninstalls): \(app.displayName)"
        NSLog("[Gallery] %@", message)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            actions.notice = CartoucheGameNotice(title: uninstallTitle, message: message)
        }
    }

    /// The title of the alert the stand-in uninstall shows.
    static let uninstallTitle = "Gallery uninstall"
}

// MARK: Siri and Shortcuts

/// Siri or a shortcut asking for one of the player's games: what iOS does
/// once the player says "Play Mario Kart World in Cartouche", or runs a
/// shortcut of Play a Game, Cartouche open: it finds the game by the query
/// of Cartouche's own (CartoucheGameQuery), then runs Play a Game for it.
/// A game the gallery does not have runs it all the same, as a shortcut made
/// before the game was uninstalled does; what Siri would say then shows over
/// the console.
enum GalleryShortcut {
    /// The notification a UI test posts for Siri to ask again.
    static let posted = "io.github.clabeuhtegrite.cartouche.gallery.shortcut"
    /// The title of the alert that says what Siri would say.
    static let failedTitle = "Gallery shortcut"

    /// As the gallery opens: Siri asks for the game of -GalleryShortcut,
    /// and for the one of -GalleryShortcutOnPost each time a test posts.
    @MainActor
    static func start() {
        guard GalleryTest.isOn else { return }
        let defaults = UserDefaults.standard
        if let titleId = defaults.string(forKey: "GalleryShortcut") {
            Task { @MainActor in await ask(titleId) }
        }
        if defaults.string(forKey: "GalleryShortcutOnPost") != nil {
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
                DispatchQueue.main.async {
                    guard let titleId = UserDefaults.standard.string(forKey: "GalleryShortcutOnPost") else { return }
                    Task { @MainActor in await GalleryShortcut.ask(titleId) }
                }
            }, posted as CFString, nil, .deliverImmediately)
        }
    }

    /// Runs Play a Game for the game of TITLEID, as iOS does.
    @MainActor
    static func ask(_ titleId: String) async {
        let id = "org.nxnative." + titleId.lowercased()
        NSLog("[Gallery] Siri asks for %@", id)
        let found = (try? await CartoucheGameQuery().entities(for: [id]))?.first
        let game = found ?? CartoucheGameEntity(id: id, name: CartoucheCatalog.shared.game(titleId: titleId)?.name ?? titleId,
                                                synonyms: [])
        do {
            _ = try await CartouchePlayGameIntent(game: game).perform()
        } catch let error as CartoucheShortcutError {
            CartoucheGameActions.shared.notice = CartoucheGameNotice(title: failedTitle, message: error.message)
        } catch {
            CartoucheGameActions.shared.notice = CartoucheGameNotice(title: failedTitle, message: String(describing: error))
        }
    }
}

// MARK: A server tried again

/// Each time Cartouche has tried the storage's servers again, as Try again
/// does, and none is being tried any more: the gallery posts `posted`, for
/// a test to wait for the end of the knock rather than for its patience,
/// six seconds (CartoucheStorageReach.patience), as the knock may end
/// sooner, or later on a slow Mac.
enum GalleryTried {
    /// The notification the gallery posts.
    static let posted = "io.github.clabeuhtegrite.cartouche.gallery.tried"
    @MainActor private static var watch: AnyCancellable?

    @MainActor
    static func start() {
        guard GalleryTest.isOn, watch == nil else { return }
        var wasTrying = false
        // As trying changes, before the page draws it: the test waits for
        // Try again to come back afterwards.
        watch = CartoucheStorageReach.shared.$trying.sink { trying in
            if wasTrying && trying.isEmpty {
                NSLog("[Gallery] the storage's servers were tried again")
                CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                                     CFNotificationName(posted as CFString), nil, nil, true)
            }
            wasTrying = !trying.isEmpty
        }
    }
}

// MARK: The main thread's watch

/// Cartouche's main thread, which takes every touch, draws every frame and
/// answers the Files picker, asked from another thread ten times a second
/// how long it takes to answer, from a second after the gallery became
/// active, or, for a test that types, from half a second after the keyboard
/// was shown and put away (GalleryKeyboard): waits before, as the gallery
/// opens, do not count, nor waits while it is in the background, where iOS
/// may suspend it.
///
/// From a fifth of a second into a wait, the watch also looks at where the
/// main thread is, ten times a second (GalleryMainStack). The time it finds
/// the main thread busy for the tests' accessibility does not count, each
/// look standing for the time until the next one: answering the tests' own
/// questions, the accessibility queries through which XCUITest reads the
/// screen and waits for the gallery, which no player asks, and one of
/// which can hold the main thread for seconds while the Files picker is
/// open; or loading the code of iOS's accessibility, which the tests turn
/// on, and no player without VoiceOver loads. Nor does the time it finds
/// Metal building a pipeline for RenderBox, SwiftUI's renderer, as Core
/// Animation commits what changed on the screen: the pipelines of iOS's own
/// drawing, which a simulator builds again in each process (GalleryHeldBy).
/// On a Mac short of memory, under 45 % of it free as the main thread
/// answers, a wait of the gallery's own counts only from 4 s
/// (GalleryShortOfMemory, decision 226).
/// The readout says how long each held it, apart, and
/// gallery-main-thread.txt, in the gallery's tmp folder, where the main
/// thread was during each wait of a second or more, which uitests.sh shows.
final class GalleryWatch: @unchecked Sendable {
    static let shared = GalleryWatch()

    /// A wait from which the watch notes a stall, with when it began.
    static let stall: TimeInterval = 0.25
    /// From how long a wait the watch looks at where the main thread is, as
    /// it asks.
    private static let lookFrom: TimeInterval = 0.2
    /// From how long a wait where the main thread was is written down.
    private static let writeFrom: TimeInterval = 1
    private static let interval: DispatchTimeInterval = .milliseconds(100)
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "Gallery main thread watch", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private let started = GalleryWatch.now
    /// When the question still unanswered was asked.
    private var asked: TimeInterval?
    /// Where the main thread was seen meanwhile.
    private var looks: [GalleryLook] = []
    private var countsFrom: TimeInterval?
    /// Whether the gallery has become active, once.
    private var wasActive = false
    private var inBackground = false
    private var longest: TimeInterval = 0
    private var stalls: [(at: TimeInterval, wait: TimeInterval)] = []
    /// The time spent for the tests' accessibility: the most in one wait,
    /// and how many waits it held the main thread a quarter of a second or
    /// more.
    private var testsLongest: TimeInterval = 0
    private var testsStalls = 0
    /// The time spent waiting for Metal to build RenderBox's pipelines, as
    /// for the tests' accessibility.
    private var metalLongest: TimeInterval = 0
    private var metalStalls = 0
    /// The waits of the gallery's own that did not count, the Mac short of
    /// memory as the main thread answered (GalleryShortOfMemory): the
    /// longest, how many took a quarter of a second or more, and the least
    /// memory free at the end of one, in percent.
    private var shortLongest: TimeInterval = 0
    private var shortStalls = 0
    private var shortFree: Int?
    private var observers: [NSObjectProtocol] = []
    /// How long to hold the main thread, once, on purpose.
    private var hold: TimeInterval?

    /// Starts asking, on the main thread; with HOLDING, holds the main
    /// thread once for that many seconds, a second after the watch starts
    /// counting.
    func start(holding: TimeInterval? = nil) {
        GalleryMainStack.noteMainThread()
        GalleryMainStack.writeDown("== The gallery started, with " + ProcessInfo.processInfo.arguments.dropFirst().joined(separator: " "))
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + Self.interval, repeating: Self.interval, leeway: .milliseconds(10))
        timer.setEventHandler { [weak self] in self?.ask() }
        let center = NotificationCenter.default
        let observers = [
            center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
                self?.becameActive()
            },
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil) { [weak self] _ in
                self?.wentToBackground(true)
            },
            center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: nil) { [weak self] _ in
                self?.wentToBackground(false)
            },
        ]
        lock.withLock {
            self.timer = timer
            self.observers = observers
            hold = holding
        }
        timer.resume()
    }

    /// What the tests read: the longest wait in milliseconds, and the
    /// stalls, each with when it began, in seconds from the start; then the
    /// time spent for the tests' accessibility, waiting for Metal's
    /// pipelines, and in the waits a Mac short of memory did not count,
    /// apart; last, the share of the Mac's memory free.
    var readout: String {
        let free = GalleryShortOfMemory.free()
        return lock.withLock {
            var longest = self.longest
            var shortLongest = self.shortLongest
            // A wait still going on, as the tests read this.
            if let asked, let countsFrom, asked >= countsFrom {
                let own = Self.parts(of: Self.now - asked, looks).own
                if GalleryShortOfMemory.counts(own, free: free) {
                    longest = max(longest, own)
                } else {
                    shortLongest = max(shortLongest, own)
                }
            }
            var text = "longest \(Self.milliseconds(longest)) ms, \(stalls.count) stalls"
            if !stalls.isEmpty {
                text += ": " + stalls.map { "\(Self.milliseconds($0.wait)) ms at \(String(format: "%.1f", $0.at)) s" }
                    .joined(separator: ", ")
            }
            if testsStalls > 0 {
                text += "; for the tests' accessibility: longest \(Self.milliseconds(testsLongest)) ms, \(testsStalls) times"
            }
            if metalStalls > 0 {
                text += "; for Metal's pipelines, not counted: longest \(Self.milliseconds(metalLongest)) ms, \(metalStalls) times"
            }
            if shortLongest > 0 {
                text += "; on a Mac short of memory, not counted under \(Int(GalleryShortOfMemory.countsFrom)) s: "
                    + "longest \(Self.milliseconds(shortLongest)) ms, \(shortStalls) times"
                if let shortFree { text += ", \(shortFree) % free at the least" }
            }
            if countsFrom == nil { text += ", not counting yet" }
            // Where a line logged would wait for the tests' runner.
            if !GalleryStandardError.isTheFile { text += "; standard error not in gallery-console.txt" }
            text += "; memory free " + Self.percent(free)
            return text
        }
    }

    fileprivate static func milliseconds(_ seconds: TimeInterval) -> Int { Int((seconds * 1000).rounded()) }

    /// "30 %", or "unknown", for the share of the Mac's memory free.
    private static func percent(_ free: Int?) -> String { free.map { "\($0) %" } ?? "unknown" }

    /// Of a wait of WAIT seconds during which the watch saw the main thread
    /// where LOOKS say: the part that counts, the part spent for the tests'
    /// accessibility, and the part waiting for Metal's pipelines.
    private static func parts(of wait: TimeInterval, _ looks: [GalleryLook]) -> GalleryWaitParts {
        GalleryWaitParts(of: wait, looks: looks.map { (at: $0.at, heldBy: $0.stack.heldBy) })
    }

    /// On the main thread, as the gallery becomes active: counts from a
    /// second later, or, for a test that types, once the keyboard has been
    /// shown and put away.
    private func becameActive() {
        let first: Bool = lock.withLock {
            defer { wasActive = true }
            return !wasActive
        }
        guard first else { return }
        guard GalleryKeyboard.isAsked else {
            startCounting(in: 1)
            return
        }
        Task { @MainActor in
            await GalleryKeyboard.showOnce()
            self.startCounting(in: 0.5)
        }
    }

    /// On the main thread: counts the waits from DELAY seconds from now, and
    /// holds the main thread a second later, if asked.
    private func startCounting(in delay: TimeInterval) {
        let hold: TimeInterval? = lock.withLock {
            countsFrom = Self.now + delay
            defer { self.hold = nil }
            return self.hold
        }
        guard let hold else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + 1) {
            NSLog("[Gallery] holding the main thread for %.1f s, as asked", hold)
            Thread.sleep(forTimeInterval: hold)
        }
    }

    private func wentToBackground(_ background: Bool) {
        lock.withLock {
            inBackground = background
            asked = nil
            looks = []
        }
    }

    /// On the watch's queue: asks the main thread, unless it has yet to
    /// answer the last question; then looks at where it is, from a fifth of
    /// a second into the wait.
    private func ask() {
        let now = Self.now
        let looking: TimeInterval? = lock.withLock {
            guard !inBackground else { return nil }
            guard let pending = asked else {
                asked = now
                looks = []
                DispatchQueue.main.async { [weak self] in self?.answer() }
                return nil
            }
            return now - pending >= Self.lookFrom ? pending : nil
        }
        guard let looking else { return }
        // Without the lock, which the main thread may be waiting for, or
        // hold: stopped, it cannot let go of it.
        guard let stack = GalleryMainStack.take() else { return }
        lock.withLock {
            if asked == looking { looks.append(GalleryLook(at: now - looking, stack: stack)) }
        }
    }

    /// On the main thread: the answer to the last question; the part of the
    /// wait that was the gallery's own counts, but on a Mac short of memory,
    /// as the Mac has it now, under 4 s (GalleryShortOfMemory).
    private func answer() {
        let now = Self.now
        let free = GalleryShortOfMemory.free()
        let record: (wait: TimeInterval, at: TimeInterval, looks: [GalleryLook], counted: Bool)? = lock.withLock {
            guard let asked else { return nil }
            self.asked = nil
            let looks = self.looks
            self.looks = []
            guard let countsFrom, asked >= countsFrom else { return nil }
            let wait = now - asked
            let part = Self.parts(of: wait, looks)
            let counted = GalleryShortOfMemory.counts(part.own, free: free)
            if counted {
                longest = max(longest, part.own)
                if part.own >= Self.stall {
                    stalls.append((at: asked - started, wait: part.own))
                    if stalls.count > 12 { stalls.removeFirst() }
                }
            } else {
                shortLongest = max(shortLongest, part.own)
                if part.own >= Self.stall { shortStalls += 1 }
                if let free { shortFree = min(shortFree ?? free, free) }
            }
            testsLongest = max(testsLongest, part.tests)
            if part.tests >= Self.stall { testsStalls += 1 }
            metalLongest = max(metalLongest, part.metal)
            if part.metal >= Self.stall { metalStalls += 1 }
            return wait >= Self.stall ? (wait: wait, at: asked - started, looks: looks, counted: counted) : nil
        }
        guard let record else { return }
        let part = Self.parts(of: record.wait, record.looks)
        let memory = Self.percent(free)
        NSLog("[Gallery] the main thread took %ld ms to answer, %ld ms of them for the tests' accessibility, %ld ms for Metal's pipelines%@; "
              + "memory free %@",
              Self.milliseconds(record.wait), Self.milliseconds(part.tests), Self.milliseconds(part.metal),
              record.counted ? "" : ", the rest not counted on a Mac short of memory", memory)
        guard record.wait >= Self.writeFrom, !record.looks.isEmpty else { return }
        // Written down from the watch's queue, not to hold the main thread.
        queue.async {
            let own = record.counted ? "\(Self.milliseconds(part.own)) ms counted"
                : "0 ms counted, \(Self.milliseconds(part.own)) ms not counted on a Mac short of memory"
            var text = String(format: "%@ the main thread took %ld ms to answer, from %.1f s: %@, %ld ms for the tests' accessibility, "
                                  + "%ld ms for Metal's pipelines; memory free %@; where it was:",
                              GalleryMainStack.clock(), Self.milliseconds(record.wait), record.at, own,
                              Self.milliseconds(part.tests), Self.milliseconds(part.metal), memory)
            text += GalleryLook.describe(record.looks, upTo: record.wait, counting: record.counted)
            GalleryMainStack.writeDown(text)
        }
    }
}

/// The keyboard shown once and put away as the gallery opens, for a test
/// that types (-GalleryKeyboard 1), before the watch counts. Its first
/// showing in a process holds the main thread while iOS loads it: on a
/// simulator of a CI Mac, 3.2 s when the search of every game took the
/// keyboard, 1.8 s of them waiting for the keyboard's task queue
/// (-[UIKeyboardTaskQueue _lockWhenReadyForMainThread]), the rest finding
/// SwiftUI's focus, AutoFill and the predictions (Launcher screens, run
/// 170). A player pays it once, and none of it is Cartouche's own code:
/// what is left of it as a field of Cartouche takes the keyboard, and all
/// that Cartouche does then, still counts.
@MainActor
enum GalleryKeyboard {
    /// Read from the watch, on whichever thread.
    nonisolated static var isAsked: Bool { UserDefaults.standard.bool(forKey: "GalleryKeyboard") }

    /// From a text field out of sight, over the console: the keyboard shown,
    /// then put away. Each step gives up after a while, as no keyboard shows
    /// when the simulator has a hardware one.
    ///
    /// Without UIKit's animations, back once the keyboard is put away, so
    /// that it comes and goes at once and leaves no animation on its way:
    /// on 13 November, in a test that types, XCTest waited three times its
    /// 60 s for the gallery's animations to end on the home ("App animations
    /// complete notification not received"), until a game's sheet covered
    /// it, and the test ran out of time (Launcher screens, run 225). Only
    /// these tests show this keyboard, and none of the tests that do not
    /// type ever waited so. No player sees it.
    static func showOnce() async {
        guard let window = await keyWindow() else {
            NSLog("[Gallery] no window to show the keyboard from")
            return
        }
        let started = ProcessInfo.processInfo.systemUptime
        let field = UITextField(frame: CGRect(x: -400, y: -400, width: 200, height: 44))
        field.isAccessibilityElement = false
        window.addSubview(field)
        let animated = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(false)
        defer { UIView.setAnimationsEnabled(animated) }
        let shown = await wait(for: UIResponder.keyboardDidShowNotification, atMost: 15) { _ = field.becomeFirstResponder() }
        let hidden = await wait(for: UIResponder.keyboardDidHideNotification, atMost: 5) { _ = field.resignFirstResponder() }
        field.removeFromSuperview()
        NSLog("[Gallery] the keyboard %@ and %@, in %.1f s, before the watch counts", shown ? "shown" : "not shown",
              hidden ? "put away" : "not seen to go", ProcessInfo.processInfo.systemUptime - started)
    }

    /// The gallery's window, once its scene has one.
    private static func keyWindow() async -> UIWindow? {
        for _ in 0..<50 {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            if let window = windows.first(where: \.isKeyWindow) { return window }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    /// Does ACTION, then waits for NAME, SECONDS at most: whether it came.
    private static func wait(for name: Notification.Name, atMost seconds: TimeInterval,
                             after action: () -> Void) async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let once = GalleryOnce(continuation)
            once.observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                once.resume(true)
            }
            action()
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { once.resume(false) }
        }
    }
}

/// A continuation of GalleryKeyboard resumed once, on the main queue: by
/// the notification it waits for, or by its time out.
private final class GalleryOnce: @unchecked Sendable {
    private var continuation: CheckedContinuation<Bool, Never>?
    var observer: NSObjectProtocol?

    init(_ continuation: CheckedContinuation<Bool, Never>) { self.continuation = continuation }

    func resume(_ came: Bool) {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        continuation?.resume(returning: came)
        continuation = nil
    }
}

/// Where the watch saw the main thread, AT seconds into a wait.
struct GalleryLook {
    let at: TimeInterval
    let stack: GalleryMainStack

    /// LOOKS of a wait of WAIT seconds, those in a row that saw the same
    /// told once, from when, with how long they stand for: of the places
    /// that count, eight at most, spread over the wait, with their frames;
    /// of those for the tests' accessibility, and of those waiting for
    /// Metal's pipelines, the longest, more briefly. Unless COUNTING, the
    /// wait did not count, on a Mac short of memory, and the gallery's own
    /// places say so.
    static func describe(_ looks: [GalleryLook], upTo wait: TimeInterval, counting: Bool = true) -> String {
        var places: [(stack: GalleryMainStack, from: TimeInterval, looks: Int, seconds: TimeInterval)] = []
        let at = looks.map(\.at)
        for (index, look) in looks.enumerated() {
            let seconds = GalleryWaitParts.span(of: index, in: at, upTo: wait)
            if let last = places.last, last.stack == look.stack {
                places[places.count - 1].looks += 1
                places[places.count - 1].seconds += seconds
            } else {
                places.append((stack: look.stack, from: look.at, looks: 1, seconds: seconds))
            }
        }
        let counted = places.filter { $0.stack.heldBy == .gallery }
        let most = 8
        let shown = counted.count <= most ? Array(counted.indices)
            : (0..<most).map { $0 * (counted.count - 1) / (most - 1) }
        var text = ""
        for index in shown {
            let place = counted[index]
            let times = place.looks == 1 ? "1 look" : "\(place.looks) looks"
            let what = counting ? "counted" : "not counted on a Mac short of memory"
            text += "\n  \(what), from \(seconds(place.from)) s, \(GalleryWatch.milliseconds(place.seconds)) ms, \(times):"
            for line in place.stack.summary(most: 64) { text += "\n    " + line }
        }
        if counted.count > shown.count {
            text += "\n  and \(counted.count - shown.count) places more \(counting ? "that count" : "of the gallery's"), among those above"
        }
        // RenderBox's frames, which tell what Metal built a pipeline for,
        // lie under Metal's.
        for (heldBy, what, lines) in [(GalleryHeldBy.theTests, "for the tests' accessibility", 16),
                                      (GalleryHeldBy.metal, "for Metal's pipelines, not counted", 64)] {
            let apart = places.filter { $0.stack.heldBy == heldBy }
            guard let longest = apart.max(by: { $0.seconds < $1.seconds }) else { continue }
            let all = apart.reduce(TimeInterval(0)) { $0 + $1.seconds }
            let count = apart.count == 1 ? "1 place" : "\(apart.count) places"
            text += "\n  \(what), \(GalleryWatch.milliseconds(all)) ms in \(count); the longest, "
                + "from \(seconds(longest.from)) s, \(GalleryWatch.milliseconds(longest.seconds)) ms:"
            for line in longest.stack.summary(most: lines) { text += "\n    " + line }
        }
        return text
    }

    /// "1.2", for seconds.
    private static func seconds(_ value: TimeInterval) -> String { String(format: "%.1f", value) }
}

/// Where the main thread was when the watch looked: an address in the code
/// of each frame of its call stack, the innermost first.
struct GalleryMainStack: Equatable {
    let addresses: [UInt]
    /// The outermost frame in iOS's accessibility or XCTest's, if any.
    let entry: Int?
    /// What held the main thread: the gallery, which counts, the tests'
    /// accessibility or Metal building RenderBox's pipelines, which do not
    /// (GalleryHeldBy.swift).
    let heldBy: GalleryHeldBy

    private static let capacity = 256
    /// Read into from the watch's queue alone.
    private static let buffer = UnsafeMutablePointer<UInt>.allocate(capacity: capacity)
    private static let galleryPath = Bundle.main.bundlePath + "/"

    /// On the main thread, before any look.
    static func noteMainThread() {
        if Thread.isMainThread {
            GalleryMainThreadNote()
        } else {
            DispatchQueue.main.async { GalleryMainThreadNote() }
        }
    }

    /// From the watch's queue: where the main thread is now, and what held
    /// it, from the images its frames are in.
    static func take() -> GalleryMainStack? {
        let count = Int(GalleryMainThreadStack(buffer, Int32(capacity)))
        guard count > 0 else { return nil }
        let addresses = Array(UnsafeBufferPointer(start: buffer, count: count))
        let images = addresses.indices.map { (index: Int) -> String in
            let address = inCall(addresses, index)
            if let path = GalleryImagePath(address) { return String(cString: path) }
            // Code outside every image's __TEXT, should there be any: dyld
            // knows, more slowly.
            var info = Dl_info()
            guard dladdr(UnsafeRawPointer(bitPattern: address), &info) != 0, let file = info.dli_fname else { return "" }
            return String(cString: file)
        }
        // The name of a function, from dyld's symbols, more slowly: asked
        // of a frame of RenderBox's alone.
        let symbol = { (index: Int) -> String? in
            var info = Dl_info()
            guard dladdr(UnsafeRawPointer(bitPattern: inCall(addresses, index)), &info) != 0,
                  let name = info.dli_sname else { return nil }
            return String(cString: name)
        }
        let heldBy = GalleryHeldBy.of(images: images, symbol: symbol, gallery: galleryPath)
        return GalleryMainStack(addresses: addresses, entry: GalleryHeldBy.accessibilityEntry(images), heldBy: heldBy)
    }

    /// The address of the call frame INDEX is in: where a caller goes on
    /// is just after its call, which may be the last instruction of its
    /// function.
    private static func inCall(_ addresses: [UInt], _ index: Int) -> UInt {
        index == 0 ? addresses[index] : addresses[index] &- 1
    }

    /// Each frame as "image symbol + offset", from dyld's symbols, and
    /// whether it is in the gallery's own code: slower, for what is written
    /// down.
    private var frames: [(text: String, gallery: Bool)] {
        addresses.indices.map { (index: Int) -> (text: String, gallery: Bool) in
            let address = Self.inCall(addresses, index)
            var info = Dl_info()
            guard dladdr(UnsafeRawPointer(bitPattern: address), &info) != 0, let file = info.dli_fname else {
                return (text: String(format: "0x%lx", addresses[index]), gallery: false)
            }
            let path = String(cString: file)
            let name = (path as NSString).lastPathComponent
            var text = "\(name) + \(address &- UInt(bitPattern: info.dli_fbase))"
            if let symbol = info.dli_sname, let start = info.dli_saddr {
                text = "\(name) \(String(cString: symbol)) + \(address &- UInt(bitPattern: start))"
            }
            return (text: text, gallery: path.hasPrefix(Self.galleryPath))
        }
    }

    /// What is written down of it, in MOST lines or about: every frame, or
    /// its innermost ones, those of the gallery's own code with their
    /// neighbours, those around the outermost in iOS's accessibility or
    /// XCTest's, and the outermost.
    func summary(most: Int) -> [String] {
        let frames = self.frames
        guard frames.count > most else { return frames.map { $0.text } }
        let last = frames.count - 1
        var kept = Set(0..<(most / 3))
        for (index, frame) in frames.enumerated() where frame.gallery {
            kept.formUnion(max(0, index - 1)...min(last, index + 1))
        }
        if let entry { kept.formUnion(max(0, entry - 2)...min(last, entry + 3)) }
        kept.formUnion(max(0, last - 2)...last)
        var lines: [String] = []
        var previous = -1
        for index in kept.sorted() {
            if lines.count >= most {
                lines.append("… and \(last - previous) frames more")
                break
            }
            if index > previous + 1 { lines.append("… \(index - previous - 1) frames …") }
            lines.append(frames[index].text)
            previous = index
        }
        return lines
    }

    /// "2026-11-12 10:46:09.461Z", in UTC, as xcodebuild's log on the CI
    /// has it.
    static func clock() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter.string(from: Date())
    }

    /// Where the gallery writes down where its main thread was: its tmp
    /// folder, which the Files picker does not show.
    static let file = FileManager.default.temporaryDirectory.appendingPathComponent("gallery-main-thread.txt")

    /// Adds TEXT to the file, as a paragraph of its own.
    static func writeDown(_ text: String) {
        let data = Data((text + "\n\n").utf8)
        guard let handle = try? FileHandle(forWritingTo: file) else {
            try? data.write(to: file)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }
}

/// The watch's readout in the accessibility tree, as an element of two
/// points by two that draws nothing and takes no touch: its label is read
/// as the tests ask for it.
struct GalleryWatchReadout: UIViewRepresentable {
    final class Element: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isAccessibilityElement = true
            accessibilityIdentifier = "gallery.watch"
            accessibilityTraits = .staticText
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not used")
        }

        override var accessibilityLabel: String? {
            get { "Main thread: " + GalleryWatch.shared.readout }
            set {}
        }
    }

    func makeUIView(context: Context) -> Element { Element(frame: .zero) }
    func updateUIView(_ view: Element, context: Context) {}
}

// MARK: The built-in SideStore's sign-in

/// Apple's answers that end a sign-in before any code, which the built-in
/// SideStore passes on in English: the outcome it leaves Cartouche
/// (app/patches/sidestore/0014, 0024, 0031) and its words, by the gallery's
/// work that shows each one, which the stand-in's Apple ID holds too.
enum GalleryAppleAnswer: String, CaseIterable {
    /// Apple refused, for now, a new machine for the sign-in
    /// (app/patches/sidestore/0024).
    case provisioningRefused = "provisioning-refused"
    /// Apple says the sign-in's session has expired.
    case sessionExpired = "session-expired"
    /// Apple refused the sign-in without saying why.
    case cannotComplete = "cannot-complete"
    /// Apple refused every anisette machine the sign-in came from, before
    /// the password (app/patches/sidestore/0031).
    case machineRefused = "machine-refused"
    /// Apple asked for an app-specific password.
    case appPassword = "app-password"

    /// What SideStore leaves Cartouche of the sign-in, LocalDevVPN
    /// connected and the pairing file in place.
    var outcome: [String: Any] {
        var left: [String: Any] = [
            "version": 1, "action": CartoucheSideStoreOutcome.Action.signIn.rawValue, "ok": false,
            "date": Int(Date().timeIntervalSince1970), "percent": 0, "stage": "account", "trail": "SignIn",
            "bundledCertificate": true, "activeCertificate": false,
        ]
        switch self {
        case .provisioningRefused:
            left.merge(["seconds": 7, "family": "provisioning", "kind": "httpError", "codes": "AnisetteKit.AnisetteError 5",
                        "http": 401, "service": "provisioning", "reason": "finish"]) { _, new in new }
        case .sessionExpired:
            left.merge(["seconds": 6, "family": "server", "kind": "underlyingError", "codes": "SideSign.ServerError 3",
                        "apple": 1100]) { _, new in new }
        case .cannotComplete:
            left.merge(["seconds": 4, "family": "server", "kind": "underlyingError", "codes": "SideSign.ServerError 3",
                        "apple": -22405]) { _, new in new }
        case .machineRefused:
            left.merge(["seconds": 21, "family": "server", "kind": "underlyingError", "codes": "SideSign.ServerError 3",
                        "apple": -29004, "refusedMachines": 8]) { _, new in new }
        case .appPassword:
            left.merge(["seconds": 2, "family": "portal", "kind": "appSpecificPasswordRequired",
                        "codes": "SideSign.DeveloperPortalError 3"]) { _, new in new }
        }
        return left
    }

    /// SideStore's words for it: AnisetteKit's for the new machine,
    /// SideSign's for the app-specific password, Apple's own and its code
    /// for the others.
    var message: String {
        switch self {
        case .provisioningRefused: return "HTTP error (401): Apple PTM/TK endpoint returned HTTP 401"
        case .sessionExpired: return "Your session has expired. Please log in. (1100)"
        case .cannotComplete: return "This Action Cannot Be Completed (-22405)"
        case .machineRefused: return "This action could not be completed due to possible environment mismatch. (-29004)"
        case .appPassword: return "An app-specific password is required. You can create one at appleid.apple.com."
        }
    }
}

/// The built-in SideStore's sign-in, as CartoucheAccount finds it by its
/// Objective-C name and calls it (launcher/SideStoreSupport/CartoucheSignIn.swift),
/// stood in for: it reads the Apple ID and password Cartouche left in their
/// shared keychain, as SideStore's Sign In to Cartouche action does, and
/// answers by the Apple ID:
///
/// - with "code" in it, Apple asks for a verification code sent by text
///   message (CartoucheSignInMessage): 123456 signs the player in, another
///   code gets a new request that says it was wrong, and Cancel ends the
///   sign-in;
/// - with "limit" in it, Apple refuses more sign-ins for now, with its page
///   of HTTP 429, Too Many Requests, as SideStore passed it on before
///   app/patches/sidestore/0016;
/// - with "nogroup" in it, SideStore finds no app group for its database,
///   as when a signing app signed the IPA for an Apple ID, and leaves
///   Cartouche how its sign-in ended, as app/patches/sidestore/0014 does;
/// - with "othercert" in it, Apple accepts the Apple ID, which already has
///   a certificate SideStore does not hold, and SideStore stops at the
///   certificate, as app/patches/sidestore/0012 does;
/// - with "noliveprocess" in it, LiveContainer's bridge cannot start
///   SideStore, LiveProcess missing from the app, and says so in its own
///   words, SideStore never started, the Apple ID and password unread;
/// - with the name of one of GalleryAppleAnswer's cases in it, Apple ends
///   the sign-in with that answer, which SideStore passes on in English,
///   and SideStore leaves Cartouche how its sign-in ended, as
///   app/patches/sidestore/0014, 0024 and 0031 do;
/// - any other signs the player in.
///
/// Once signed in, the gallery has the Apple ID and the certificate, as the
/// built-in SideStore leaves them for Cartouche.
@objc(CartoucheSignIn)
final class GallerySideStore: NSObject {
    static let code = "123456"

    /// `completion` runs on the main queue, with nil or the error's text, as
    /// SideStore's does.
    @objc(signInWithProgress:completion:)
    static func signIn(progress: Progress, completion: @escaping (String?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let message = GallerySideStore.signIn(progress)
            DispatchQueue.main.async { completion(message) }
        }
    }

    private static func signIn(_ progress: Progress) -> String? {
        guard let data = CartoucheStoreKeychain.data(CartoucheSignInMessage.credentialsAccount),
              let fields = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let appleID = fields["appleID"], !(fields["password"] ?? "").isEmpty else {
            return "Cartouche left no Apple ID and password in the keychain."
        }
        if appleID.contains("noliveprocess") {
            return CartoucheLiveProcess.bridgeSentenceForGallery
        }
        // SideStore reads them once.
        CartoucheStoreKeychain.remove(CartoucheSignInMessage.credentialsAccount)
        progress.completedUnitCount = 20
        Thread.sleep(forTimeInterval: 0.6)
        if appleID.contains("limit") {
            return "<html><head><title>429 Too Many Requests</title></head>"
                + "<body><h1>429 Too Many Requests</h1></body></html>"
        }
        if appleID.contains("nogroup") {
            let left: [String: Any] = [
                "version": 1, "action": CartoucheSideStoreOutcome.Action.signIn.rawValue, "ok": false,
                "date": Int(Date().timeIntervalSince1970), "seconds": 0, "stage": "database", "family": "database",
                "kind": "missingAppGroup", "codes": "io.sidestore.DatabaseError -1003",
            ]
            if let written = try? JSONSerialization.data(withJSONObject: left) {
                CartoucheStoreKeychain.set(written, for: CartoucheSideStoreOutcome.account)
            }
            return "App Group Container Inaccessible"
        }
        if appleID.contains("othercert") {
            let left: [String: Any] = [
                "version": 1, "action": CartoucheSideStoreOutcome.Action.signIn.rawValue, "ok": false,
                "date": Int(Date().timeIntervalSince1970), "seconds": 4, "percent": 50, "stage": "certificate",
                "family": "operation", "kind": "forbidden", "codes": "SideStore.OperationError 5", "certificates": 1,
                "bundledCertificate": true, "activeCertificate": false,
            ]
            if let written = try? JSONSerialization.data(withJSONObject: left) {
                CartoucheStoreKeychain.set(written, for: CartoucheSideStoreOutcome.account)
            }
            return "This Apple account already has a certificate, which signs the apps installed with it. "
                + "This SideStore never revokes it and does not create another one.\n\n"
                + "Install Cartouche again with the Cartouche Installer, over this copy: "
                + "it gives Cartouche the certificate it signs with. Then sign in again.\n\n"
                + "Certificate named by the app: …0A1B2C; key files: SideStore.framework; on the account: …3D4E5F."
        }
        if let answer = GalleryAppleAnswer.allCases.first(where: { appleID.contains($0.rawValue) }) {
            if let written = try? JSONSerialization.data(withJSONObject: answer.outcome) {
                CartoucheStoreKeychain.set(written, for: CartoucheSideStoreOutcome.account)
            }
            return answer.message
        }
        if appleID.contains("code") {
            var error: String?
            while true {
                let id = UUID().uuidString
                let request: [String: Any] = ["id": id, "mode": "sms", "phone": "+33 •• •• •• •• 78",
                                              "canTextMessage": false, "error": error ?? ""]
                guard let written = try? JSONSerialization.data(withJSONObject: request),
                      CartoucheStoreKeychain.set(written, for: CartoucheSignInMessage.requestAccount) else {
                    return "The verification code could not be asked for."
                }
                let answer = waitForAnswer(to: id)
                CartoucheStoreKeychain.remove(CartoucheSignInMessage.requestAccount)
                CartoucheStoreKeychain.remove(CartoucheSignInMessage.responseAccount)
                guard let answer else { return "No verification code came in time." }
                if answer["action"] == "cancel" { return "The sign-in was cancelled." }
                if answer["code"] == code { break }
                error = "Incorrect verification code."
            }
        }
        progress.completedUnitCount = 80
        Thread.sleep(forTimeInterval: 0.6)
        DispatchQueue.main.sync {
            GalleryState.setupDone = true
            GalleryState.signInNotHere = false
        }
        progress.completedUnitCount = 100
        return nil
    }

    /// The player's answer to the request ID, as Cartouche leaves it.
    private static func waitForAnswer(to id: String) -> [String: String]? {
        let deadline = Date().addingTimeInterval(120)
        while Date() < deadline {
            if let data = CartoucheStoreKeychain.data(CartoucheSignInMessage.responseAccount),
               let answer = try? JSONSerialization.jsonObject(with: data) as? [String: String], answer["id"] == id {
                return answer
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return nil
    }
}
