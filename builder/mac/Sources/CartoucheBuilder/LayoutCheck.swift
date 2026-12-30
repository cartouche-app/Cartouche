//
//  LayoutCheck.swift
//  Cartouche Builder
//
//  `Cartouche Builder --layout-check`, for CI (Builder workflow): the app
//  as the player opens it, on sample games whose nxnative commits are as
//  long as nxnative's own, taken through what the player does: a game
//  chosen and its sheet beside, nxnative checked, a message above the page,
//  of one line and of several, the window from wide to its smallest, then
//  as low as a laptop set to its largest text leaves it, the sidebar hidden
//  and shown, the app's update ready under the page, each page, the pages
//  chosen with the arrow keys, a build asked for while nxnative is checked.
//  After each step every scrolling column must lie in the window, across
//  and down, and the sidebar must list its pages; and the columns must end
//  above the update's line while it is there, under the console too; the
//  setup assistant and a game's info must be whole in the lowest window,
//  their buttons at their end. Any exception AppKit raises ends the app
//  (NSApplicationCrashOnExceptions), as one did on a player's Mac on
//  11 November: the game's sheet, then the system's inspector, made the
//  page wider than the window at each update, until AppKit's constraint
//  passes went round in a loop. The same day a message above the page made
//  the pages three times the window's height, their tops out of reach, which
//  this check did not look at. And SwiftUI must never have said that a
//  change was published while it updated the window, after which its
//  behaviour is undefined: the sidebar did, at each page chosen. Last, the
//  console and back to the builder, the Mac in light mode, then in dark:
//  the builder must look as it did before the console, and the console the
//  same in both and each time it opens (on 17 November, in light mode, the
//  builder came back with words white on white; on 30 November, the game's
//  sheet beside the console came up most times with a blank band at its
//  top, and the other times without), its sheet's list taking no room of
//  its own for the toolbar. Nothing of the Mac's is read or kept: no
//  engine, no bridge, no settings written.
//

import AppKit
import BuilderKit
import OSLog
import ScreenCaptureKit
import SwiftUI

@MainActor
enum LayoutCheck {
    static let requested = CommandLine.arguments.contains("--layout-check")

    /// The widths the window is taken through, from wide to below its
    /// smallest, which AppKit keeps it at.
    static let widths: [CGFloat] = [1600, 1400, 1220, 1100, 1024, 1000, 980, 960, 940, 900]

    /// Before the app starts.
    static func prepare() {
        UserDefaults.standard.setVolatileDomain([
            // An exception ends the app, instead of being logged and leaving
            // a broken window behind.
            "NSApplicationCrashOnExceptions": true,
            // The window at its default size, not at one a run left.
            "ApplePersistenceIgnoreState": true,
            AppSettings.bridgeKey: false,
        ], forName: UserDefaults.argumentDomain)
        NSSetUncaughtExceptionHandler(sayException)
        // The window may be as low as the lowest screen of a Mac makes it.
        Heights.pretendLowest()
        // French, or the language the workflow asks for: German's words
        // are the longest.
        L10n.use(ProcessInfo.processInfo.environment["CARTOUCHE_BUILDER_LANG"].map(L10n.language(of:)) ?? "fr")
    }

    // MARK: The games

    /// The gallery's games and nine more, fourteen of them improved, with
    /// nxnative's commits and the engine's reasons as long as a player's.
    static func model() -> AppModel {
        let samples: Gallery.Samples
        do {
            samples = try Gallery.Samples()
        } catch {
            say("✗ the samples do not decode: \(error)")
            exit(1)
        }
        var library = samples.library
        library.issues = Gallery.issues
        let more = ["Hades II", "Luigi’s Mansion 3", "Donkey Kong Bananza", "Mario Kart World", "Mario Tennis Fever",
                    "Pokémon Pokopia", "Splatoon Raiders", "Star Fox", "Super Mario Party Jamboree"]
        let model = library.games[0]
        for (index, name) in more.enumerated() {
            var game = model
            game.titleID = String(format: "0100F000000%05X", index)
            game.name = name
            game.source = "/Volumes/Jeux/Switch/\(name)"
            library.games.append(game)
        }
        for index in library.games.indices where [GameState.due, .upToDate].contains(library.games[index].state) {
            lengthen(&library.games[index])
        }
        let app = AppModel.sampled(library: library, status: nil, storage: samples.storage, config: samples.config, info: samples.info)
        app.setup.preview([
            .mac: .ready("macOS 27.0"),
            .xcode: .ready("Xcode 27.2"),
            .iosPlatform: .ready("iOS 27.2"),
            .homebrew: .ready("Homebrew 5.0.4"),
            .tools: .ready("Python 3.13, XcodeGen, zstd, glslang"),
            .nxnative: .ready("6c3aeb3"),
        ], xcode: "/Applications/Xcode-27.2.app")
        app.updater.preview(.upToDate)
        return app
    }

    /// A game nxnative improved, with commits of a paragraph each, as
    /// nxnative writes them, and the engine's reasons quoting them (also the
    /// gallery's game-narrow page).
    static func lengthen(_ game: inout Game) {
        let now = Date().timeIntervalSince1970
        let paragraphs = [
            "Graphics: the picture's size follows the console mode the game asks for at run time instead of a size fixed per build, so a game that draws below the display's size in handheld mode gets the larger picture when it switches, and the games that scale their frame buffer by a tier get the tier the handheld mode reports. Checked on three games over twenty minutes each: the GPU time stays within a millisecond of before, at the same frame rate, with the same four warnings in the log and none new; not run on the iPhone, where the larger picture leaves less room, nor on a slower Mac.",
            "Input: a change of console mode at run time is signalled to the game the way the console does it, with the style update events of the controllers it moves, so that a game which waits for them before it draws its menus no longer stops on a black screen after the first switch; the events go between the two queues in the order the console sends them, and a game that never asks for them sees nothing new.",
            "Port \(game.name): its profile, its shaders' cache and the size of its picture in handheld mode",
            "Shader cache: the pipelines are compiled in parallel, eight at a time, and a pipeline that fails is compiled again alone before the build gives up on it, which keeps a build that used to take forty minutes under twenty-five on a Mac with ten cores.",
            "Audio: fewer underruns when the iPhone is busy, the mixer's buffer growing by a quarter when two in a row come late and shrinking back after a minute without one.",
        ]
        game.state = .due
        game.due = true
        game.reasons = ["profile", "named", "shared"]
        let changes: [[String: Any]] = paragraphs.enumerated().map { index, subject in
            let sha = String(format: "%08x", 0x8fb5_ffeb &+ UInt32(index * 7919)) + String(repeating: "c", count: 32)
            return ["sha": sha, "short": String(sha.prefix(12)), "subject": subject, "time": now - Double(index + 1) * 9_000,
                    "kind": index < 2 ? "profile" : index == 2 ? "named" : "shared"]
        }
        if let data = try? JSONSerialization.data(withJSONObject: changes) {
            game.changes = (try? JSONDecoder().decode([Change].self, from: data)) ?? []
        }
        game.changeCounts = ChangeCounts(profile: 3, named: 2, shared: 12)
        game.detail = "nxnative a modifié son profil (3 commits ; dernier : \(paragraphs[0].prefix(107))…) ; "
            + "2 commits de nxnative le nomment (dernier : \(paragraphs[1].prefix(107))…) ; "
            + "Le code commun de nxnative a changé (12 commits) et sa construction date de 9 jours"
    }

    // MARK: The steps

    /// Takes the window through the steps once the app has started, then
    /// ends the app: 0 when every step passed.
    static func start() {
        Task { @MainActor in
            let failures = await run()
            say(failures == 0 ? "every step passed" : "✗ \(failures) step\(failures == 1 ? "" : "s") failed")
            exit(failures == 0 ? 0 : 1)
        }
    }

    private static func run() async -> Int {
        let model = AppModel.shared
        let began = Date()
        guard let window = await mainWindow() else {
            say("✗ the window never opened; windows: " + NSApp.windows.map { "\($0.title) [\($0.identifier?.rawValue ?? "")]" }.joined(separator: ", "))
            return 1
        }
        let chosen = model.library?.games.first { $0.name == "Hades II" }?.titleID
        let other = model.library?.games.first { $0.state == .failed }?.titleID
        var failures = measure(model, chosen: chosen)

        func step(_ name: String, _ action: () -> Void) async {
            action()
            try? await Task.sleep(for: .milliseconds(900))
            let found = inspect(window)
            say("\(found.isEmpty ? "✓" : "✗") \(name): window \(Int(window.frame.width))×\(Int(window.frame.height)), \(columns(window))")
            for problem in found { say("    \(problem)") }
            if !found.isEmpty { failures += 1 }
        }

        func resize(_ width: CGFloat, _ height: CGFloat = 780) {
            let height = min(height, (window.screen?.visibleFrame.height ?? 740) - 20)
            window.setFrame(NSRect(x: 0, y: 20, width: width, height: height), display: true)
        }

        await step("opened") {}
        say("    views: " + scrollViews(window))
        await step("a game chosen, its sheet beside") { model.selection = chosen }
        say("    views: " + scrollViews(window))
        await step("nxnative checked") { model.preview(checking: true) }
        await step("nxnative checked, done") { model.preview(checking: false) }
        await step("a message above the page") {
            model.banner = trouble("La vérification de nxnative a échoué : fatal: unable to access 'https://github.com/seedds/nxnative/': Could not resolve host: github.com. Cartouche réessaiera dans six heures.")
        }
        await step("the message closed") { model.banner = nil }
        // A build that did not start, as the app says it: the last lines of
        // its log, one under the other.
        await step("a message of several lines above the page") {
            model.banner = trouble("La construction n’a pas démarré : Un lot tourne déjà sur ce Mac (la fenêtre ou le lancement de la nuit).\n"
                                 + "Un lot tourne déjà sur ce Mac (la fenêtre ou le lancement de la nuit).\nUn lot tourne déjà sur ce Mac (la fenêtre ou le lancement de la nuit).")
        }
        await step("that message closed") { model.banner = nil }
        for width in widths {
            await step("the window at \(Int(width)) points, with the game's sheet") { resize(width) }
        }
        say("    views: " + scrollViews(window))
        // As a laptop set to its largest text leaves it (Heights.swift): the
        // window no taller than its room, each page in it, the update's line
        // under one, and the setup assistant whole.
        await step("the window at its lowest, with the game's sheet") { resize(Heights.lowestWindow.width, Heights.lowest) }
        failures += noTaller(window, showing: "the builder")
        for section in AppSection.allCases {
            await step("the page \(section.rawValue) at the lowest") { model.section = section }
        }
        failures += await theUpdate("0.2.9", under: "the lowest page", window, model)
        await step("the setup assistant over it") { model.showSetup = true }
        failures += sheetInside(window, "the setup assistant")
        await step("the setup assistant closed") { model.showSetup = false }
        await step("the window as tall as before") {
            model.section = .library
            resize(Heights.lowestWindow.width)
        }
        await step("the sidebar hidden") { splitController(window)?.toggleSidebar(nil) }
        await step("the sidebar shown") { splitController(window)?.toggleSidebar(nil) }
        await step("another game chosen") { model.selection = other }
        await step("a message above the narrow page") {
            model.banner = Banner(kind: .info, text: "Déplacez d’abord Cartouche dans le dossier Applications : il pourra alors se mettre à jour tout seul.")
        }
        // The app's update ready, on its line under the page, the window at
        // its smallest (UpdateLine.swift): with the message above, then
        // without.
        failures += await theUpdate("0.3.0", under: "the narrow page and its message", window, model)
        await step("the message closed again") { model.banner = nil }
        failures += await theUpdate("0.3.1", under: "the narrow page", window, model)
        for section in AppSection.allCases where section != .library {
            await step("the page \(section.rawValue)") { model.section = section }
        }
        await step("the library again") { model.section = .library }
        for (down, name) in [(true, "down"), (false, "up")] {
            for _ in 1..<AppSection.allCases.count {
                await step("the next page with the \(name) arrow key") { arrowKey(window, down: down) }
                if let problem = followed(window, model) {
                    say("    ✗ \(problem)")
                    failures += 1
                }
            }
        }
        await step("the sheet closed") { model.selection = nil }
        await step("the sheet opened at the smallest width") { model.selection = chosen }
        // The game asked for waits its turn while nxnative is checked, on its
        // sheet and on the builds' page, until the batch runs.
        await step("a build asked for while nxnative is checked") { model.preview(starting: [chosen].compactMap { $0 }, checking: true) }
        await step("the builds' page meanwhile") { model.section = .activity }
        await step("the library again meanwhile") { model.section = .library }
        await step("nxnative checked, the batch gone") { model.preview(starting: [], checking: false) }
        for width in widths.reversed() {
            await step("the window at \(Int(width)) points again") { resize(width) }
        }
        failures += await theBuilderAfterTheConsole(window, model, chosen: chosen)
        let published = publishedInUpdates(since: began)
        if let published, published > 0 {
            say("✗ SwiftUI said \(published) time\(published == 1 ? "" : "s") that a change was published while it updated the window")
            failures += 1
        } else {
            say(published == nil ? "· SwiftUI's warnings could not be read from the log" : "✓ no change published while SwiftUI updated the window")
        }
        failures += await theInfoInside(model)
        return failures
    }

    // MARK: The lowest screen

    /// 0 when WINDOW, showing NAME, came down to what the lowest screen of a
    /// Mac leaves it, said, else 1.
    private static func noTaller(_ window: NSWindow, showing name: String) -> Int {
        let fits = window.frame.height <= Heights.lowest
        say("\(fits ? "✓" : "✗") the window at its lowest, showing \(name): \(Int(window.frame.height)) points, for a room of \(Int(Heights.lowest))")
        return fits ? 0 : 1
    }

    /// 0 when the sheet over WINDOW, NAME, is whole in it, the buttons at its
    /// end too, said, else 1.
    private static func sheetInside(_ window: NSWindow, _ name: String) -> Int {
        guard let sheet = window.attachedSheet else {
            say("✗ \(name) did not open over the window")
            return 1
        }
        let under = Int(window.frame.maxY - sheet.frame.maxY)
        let over = Int(sheet.frame.minY - window.frame.minY)
        let whole = under >= 0 && over >= 0
        say("\(whole ? "✓" : "✗") \(name), \(Int(sheet.frame.height)) points tall, \(under) under the window's top and \(over) over its end")
        return whole ? 0 : 1
    }

    /// The tallest of the console's sheets, a game's info, in a window of its
    /// own as low as the lowest screen of a Mac makes it, with the gallery's
    /// games: 0 when it is whole in it, said, else 1.
    private static func theInfoInside(_ model: AppModel) async -> Int {
        await ConsoleGallery.prepareInTask(language: L10n.code)
        defer { ConsoleGallery.cleanUp() }
        model.show(.console)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: Heights.lowestWindow),
                              styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = Gallery.hosted(MainView(showingInfo: true), model)
        window.setContentSize(Heights.lowestWindow)
        window.makeKeyAndOrderFront(nil)
        try? await Task.sleep(for: .seconds(3))
        let failed = sheetInside(window, "a game's info over the console")
        if let sheet = window.attachedSheet { window.endSheet(sheet) }
        window.close()
        model.show(.builder)
        return failed
    }

    // MARK: The console and back

    /// An error above the page, which says SAID, its report under it.
    private static func trouble(_ said: String) -> Banner {
        Banner(kind: .error, text: said, problem: BuilderProblem(said, step: "library"))
    }

    /// The builder after the console, the Mac in light mode, then in dark:
    /// what the window server shows of the builder once the player went to
    /// the console and came back must be what it showed before, each word
    /// where it was, in the colours of the Mac's appearance; and the
    /// console, dark whatever the Mac's, must look the same in both, and
    /// each time it opens. On a player's Mac in light mode, on 17 November,
    /// the builder came back from the console with its pages light again
    /// but words still in the console's colours, white on white, until
    /// something else had the window drawn again: a right click on the
    /// app's icon in the Dock. On 30 November, the sheet beside the console
    /// took the toolbar's room twice most times, a blank band above the
    /// game's cover, and once the other times: the console differed from
    /// one opening to the next, which two openings alone mostly missed, and
    /// its list took that room as it was given, which the sheet now leaves
    /// itself (sheetLeavesTheToolbarOnce).
    /// The number of checks that failed.
    private static func theBuilderAfterTheConsole(_ window: NSWindow, _ model: AppModel, chosen: String?) async -> Int {
        // The gallery's games in the console, their covers loaded before
        // (ConsoleGallery.swift): no question to Cartouche's server, nothing
        // of the Mac's read.
        await ConsoleGallery.prepareInTask(language: L10n.code)
        defer { ConsoleGallery.cleanUp() }
        var failures = 0
        var consoles: [(mode: String, picture: CGImage, sheet: String)] = []
        let modes: [(name: String, appearance: NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]
        for (mode, appearance) in modes {
            NSApp.appearance = NSAppearance(named: appearance)
            model.section = .library
            model.selection = chosen
            // No list holding the keyboard, which the builder's new list
            // would not either.
            window.makeFirstResponder(nil)
            try? await Task.sleep(for: .seconds(2))
            let before = await settled(window)
            let chosenBefore = chosenPage(window)
            model.show(.console)
            try? await Task.sleep(for: .seconds(2.5))
            if let console = await settled(window) {
                consoles.append((mode, console, sheetList(window)))
                // Its first opening, with the screenshots, whatever the
                // checks say: the console at the window's widest, which a
                // pull request changing it shows before and after.
                if consoles.count == 1 {
                    keep(console, "console")
                    failures += sheetLeavesTheToolbarOnce(window)
                }
            }
            model.show(.builder)
            try? await Task.sleep(for: .seconds(2))
            let after = await settled(window)
            guard let before, let after else {
                say("✗ the builder after the console, in \(mode) mode: the window could not be taken")
                failures += 1
                continue
            }
            // The sidebar's chosen page, which its list draws brighter while
            // it holds the keyboard, as a list made anew may not: the rest
            // of the window is compared.
            let scale = CGFloat(before.width) / max(window.frame.width, 1)
            let rows = [chosenBefore, chosenPage(window)].compactMap { $0 }.map { row in
                CGRect(x: row.minX * scale, y: (window.frame.height - row.maxY) * scale,
                       width: row.width * scale, height: row.height * scale).insetBy(dx: -2, dy: -2)
            }
            let change = WindowPicture.change(from: before, to: after, apart: rows)
            let same = change.share <= WindowPicture.alike
            say("\(same ? "✓" : "✗") the builder after the console, in \(mode) mode, against the builder before it: \(change)")
            if !same {
                failures += 1
                keep(before, "builder-before-console-\(mode)")
                keep(after, "builder-after-console-\(mode)")
            }
        }
        guard consoles.count == 2 else {
            NSApp.appearance = nil
            say("✗ the console could not be taken in both modes")
            return failures + 1
        }
        failures += compare(consoles[1], with: consoles[0], "the console in dark mode, against the console in light mode")
        // Four openings more, light and dark in turn, each against the
        // first: on 30 November, about one in ten came up without the
        // band, the others with it.
        for index in 0..<4 {
            let mode = modes[index % 2]
            NSApp.appearance = NSAppearance(named: mode.appearance)
            model.show(.console)
            try? await Task.sleep(for: .seconds(2.5))
            if let console = await settled(window) {
                failures += compare((mode.name, console, sheetList(window)), with: consoles[0],
                                   "the console opened \(index + 3) times, in \(mode.name) mode, against its first opening")
            } else {
                say("✗ the console opened \(index + 3) times: the window could not be taken")
                failures += 1
            }
            model.show(.builder)
            try? await Task.sleep(for: .seconds(1))
        }
        NSApp.appearance = nil
        // The app's update ready under the console, as under the builder.
        model.show(.console)
        try? await Task.sleep(for: .seconds(1))
        failures += await theUpdate("0.3.2", under: "the console", window, model)
        // Then the console on the lowest screen of a Mac.
        window.setFrame(NSRect(origin: window.frame.origin, size: Heights.lowestWindow), display: true)
        try? await Task.sleep(for: .milliseconds(900))
        failures += noTaller(window, showing: "the console")
        failures += await theUpdate("0.3.3", under: "the lowest console", window, model)
        model.show(.builder)
        return failures
    }

    // MARK: The app's update

    /// The app's own update to VERSION ready, then going in place, then its
    /// line closed, under what the window shows, NAME: the columns end above
    /// the line, whose text takes two lines at most, and go down to the
    /// window's edge again once it is closed, those of the builder in the
    /// window all along. The number of these that failed. Each time another
    /// version, as a line closed stays so for its own.
    private static func theUpdate(_ version: String, under name: String, _ window: NSWindow, _ model: AppModel) async -> Int {
        var release = Gallery.update
        release.version = version
        var failures = 0
        func look(_ what: String, line: ClosedRange<CGFloat>, _ action: () -> Void) async {
            action()
            try? await Task.sleep(for: .milliseconds(900))
            var found = model.interface == .builder ? inspect(window) : []
            let room = roomUnder(window)
            if !line.contains(room) {
                found.append("the columns end \(Int(room)) points above the window's edge, not \(Int(line.lowerBound)) to \(Int(line.upperBound))")
            }
            say("\(found.isEmpty ? "✓" : "✗") \(what), under \(name): window \(Int(window.frame.width))×\(Int(window.frame.height)), its line \(Int(room))")
            for problem in found { say("    \(problem)") }
            if !found.isEmpty { failures += 1 }
        }
        await look("an update ready", line: 30...70) { model.updater.preview(.ready(release)) }
        await look("the update going in place", line: 24...70) { model.updater.preview(.installing) }
        await look("its line closed", line: 0...1) {
            model.updater.preview(.ready(release))
            model.updater.closeLine()
        }
        model.updater.preview(.upToDate)
        return failures
    }

    /// The room under the columns at the window's right edge, the builder's
    /// page or the game's sheet, the builder's or the console's: none but
    /// for the update's line.
    private static func roomUnder(_ window: NSWindow) -> CGFloat {
        guard let root = window.contentView else { return 0 }
        return descendants(of: root).compactMap { $0 as? NSScrollView }
            .filter { !$0.isHiddenOrHasHiddenAncestor && $0.bounds.width > 0 }
            .map { $0.convert($0.bounds, to: nil) }
            .filter { $0.maxX >= window.frame.width - 1 }
            .map(\.minY).min() ?? 0
    }

    /// 0 when the console SHOWN looks as FIRST did, said, else 1, said with
    /// both pictures kept and where the sheet's list was in each.
    private static func compare(_ shown: (mode: String, picture: CGImage, sheet: String),
                                with first: (mode: String, picture: CGImage, sheet: String), _ name: String) -> Int {
        let change = WindowPicture.change(from: first.picture, to: shown.picture)
        let same = change.share <= WindowPicture.alike
        say("\(same ? "✓" : "✗") \(name): \(change)")
        if same { return 0 }
        say("    the sheet's list first: \(first.sheet); then: \(shown.sheet)")
        keep(first.picture, "console-first-\(first.mode)")
        keep(shown.picture, "console-then-\(shown.mode)")
        return 1
    }

    /// 0 when the list of the game's sheet beside the console takes no room
    /// of its own for the window's toolbar, which the sheet goes under, said,
    /// else 1. Given the toolbar as the top of its safe area, the list took
    /// it as its scroll view's inset and, most times but not all, again as
    /// a blank band above the game's cover (30 November): the sheet leaves
    /// that room itself, once, above its first row (ConsoleView.gameSheet).
    private static func sheetLeavesTheToolbarOnce(_ window: NSWindow) -> Int {
        let lists = sheetLists(window)
        guard !lists.isEmpty else {
            say("✗ the game's sheet beside the console: its list is not in the window")
            return 1
        }
        let once = lists.allSatisfy { $0.contentInsets.top == 0 }
        say("\(once ? "✓" : "✗") the game's sheet leaves the toolbar's room once, its list none of it: \(sheetList(window))")
        return once ? 0 : 1
    }

    /// The scroll views in the window's right half: the list of the game's
    /// sheet beside the console, and any it holds.
    private static func sheetLists(_ window: NSWindow) -> [NSScrollView] {
        guard let root = window.contentView else { return [] }
        return descendants(of: root).compactMap { $0 as? NSScrollView }.filter { scroll in
            scroll.convert(scroll.bounds, to: nil).minX >= window.frame.width / 2 - 10
        }
    }

    /// The list of the sheet beside the console: the room it leaves above
    /// its rows, where it is scrolled, and the height of what it scrolls.
    private static func sheetList(_ window: NSWindow) -> String {
        let lists = sheetLists(window)
        guard !lists.isEmpty else { return "none" }
        return lists.map { scroll in
            "inset \(Int(scroll.contentInsets.top)), scrolled to \(Int(scroll.contentView.bounds.origin.y)), height \(Int(scroll.documentView?.frame.height ?? 0))"
        }.joined(separator: "; ")
    }

    /// PICTURE, as layout-check-<language>-NAME.png in the folder
    /// CARTOUCHE_LAYOUT_PICTURES names, when it names one: the Builder
    /// workflow's, its screenshots' folder, which a branch keeps.
    private static func keep(_ picture: CGImage, _ name: String) {
        guard let path = ProcessInfo.processInfo.environment["CARTOUCHE_LAYOUT_PICTURES"], !path.isEmpty else { return }
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let data = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:]) else { return }
            try data.write(to: folder.appendingPathComponent("layout-check-\(L10n.code)-\(name).png"))
            say("    kept as layout-check-\(L10n.code)-\(name).png")
        } catch {
            say("    the picture \(name) could not be kept: \(error.localizedDescription)")
        }
    }

    /// The window once nothing in it moves any more: pictures half a second
    /// apart until one is as the one before it, ten more at most. The time a
    /// check leaves the page counts from what it asked, and a busy Mac may
    /// still be moving what it shows: on 28 December, on one of the CI's,
    /// the toolbar's buttons were still fading in more than two seconds
    /// after the builder came back. Words left in the wrong place or in the
    /// wrong colours stay so, and are seen all the same.
    private static func settled(_ window: NSWindow) async -> CGImage? {
        guard var last = await picture(of: window) else { return nil }
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(500))
            guard let next = await picture(of: window) else { break }
            let still = WindowPicture.change(from: last, to: next, by: 8).share == 0
            last = next
            if still { break }
        }
        return last
    }

    /// The window as the window server shows it, as the player sees it:
    /// what SwiftUI drew last, not drawn again for the picture; nil, said,
    /// when ScreenCaptureKit cannot take it within twenty seconds.
    private static func picture(of window: NSWindow) async -> CGImage? {
        let number = CGWindowID(window.windowNumber)
        return await withCheckedContinuation { (answer: CheckedContinuation<CGImage?, Never>) in
            let once = Once(answer)
            Task { @MainActor in
                do {
                    // The app's own windows, which need no permission to
                    // record the screen.
                    let content = try await SCShareableContent.currentProcess
                    guard let shown = content.windows.first(where: { $0.windowID == number }) else {
                        say("    ScreenCaptureKit does not list the window")
                        once.give(nil)
                        return
                    }
                    let filter = SCContentFilter(desktopIndependentWindow: shown)
                    let configuration = SCStreamConfiguration()
                    let scale = CGFloat(filter.pointPixelScale)
                    configuration.width = Int((filter.contentRect.width * scale).rounded())
                    configuration.height = Int((filter.contentRect.height * scale).rounded())
                    configuration.showsCursor = false
                    configuration.ignoreShadowsSingleWindow = true
                    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                    once.give(image)
                } catch {
                    say("    ScreenCaptureKit: \(error.localizedDescription)")
                    once.give(nil)
                }
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(20))
                if once.give(nil) { say("    ScreenCaptureKit did not answer within twenty seconds") }
            }
        }
    }

    /// Where the sidebar's chosen page is, in the window's points from its
    /// bottom left.
    private static func chosenPage(_ window: NSWindow) -> CGRect? {
        guard let root = window.contentView,
              let list = descendants(of: root).compactMap({ $0 as? NSOutlineView }).first(where: { !$0.isHiddenOrHasHiddenAncestor }),
              list.selectedRow >= 0 else { return nil }
        return list.convert(list.rect(ofRow: list.selectedRow), to: nil)
    }

    /// An answer given once, the first that comes.
    @MainActor
    private final class Once {
        private var answer: CheckedContinuation<CGImage?, Never>?

        init(_ answer: CheckedContinuation<CGImage?, Never>) {
            self.answer = answer
        }

        /// Whether it was the first.
        @discardableResult
        func give(_ picture: CGImage?) -> Bool {
            guard let answer else { return false }
            self.answer = nil
            answer.resume(returning: picture)
            return true
        }
    }

    /// An arrow key in the sidebar, as the player presses it: the window
    /// sends it to the list, which SwiftUI follows.
    private static func arrowKey(_ window: NSWindow, down: Bool) {
        guard let root = window.contentView, let list = descendants(of: root).compactMap({ $0 as? NSOutlineView }).first else { return }
        window.makeFirstResponder(list)
        let character = down ? String(UnicodeScalar(NSDownArrowFunctionKey)!) : String(UnicodeScalar(NSUpArrowFunctionKey)!)
        guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.numericPad, .function],
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                                           characters: character, charactersIgnoringModifiers: character, isARepeat: false,
                                           keyCode: down ? 125 : 126) else { return }
        window.sendEvent(event)
    }

    /// What is wrong when the page shown is not the one the sidebar chose.
    private static func followed(_ window: NSWindow, _ model: AppModel) -> String? {
        guard let root = window.contentView, let list = descendants(of: root).compactMap({ $0 as? NSOutlineView }).first else {
            return "the sidebar has no list"
        }
        let row = list.selectedRow
        guard AppSection.allCases.indices.contains(row) else { return "the sidebar chose no page (row \(row))" }
        let chosen = AppSection.allCases[row]
        return chosen == model.section ? nil : "the sidebar chose \(chosen.rawValue), the page shown is \(model.section.rawValue)"
    }

    /// How many times SwiftUI wrote in this process's log, since BEGAN, that
    /// a change was published while it updated the views; nil when the log
    /// cannot be read.
    private static func publishedInUpdates(since began: Date) -> Int? {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier),
              let entries = try? store.getEntries(at: store.position(date: began),
                                                  matching: NSPredicate(format: "subsystem == %@", "com.apple.runtime-issues")) else { return nil }
        return entries.compactMap { $0 as? OSLogEntryLog }.filter { $0.composedMessage.contains("from within view updates") }.count
    }

    /// The window the app opens, once it is on the screen.
    private static func mainWindow() async -> NSWindow? {
        for _ in 0..<150 {
            if let window = NSApp.windows.first(where: { $0.isVisible && ($0.identifier?.rawValue.hasPrefix(AppModel.mainWindow) == true || $0.title == AppName.name) }) {
                try? await Task.sleep(for: .seconds(2))
                return window
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }

    // MARK: What is checked

    /// What does not fit: a scrolling column (the sidebar's list, a page,
    /// the game's sheet) out of the window, or a sidebar with no pages.
    private static func inspect(_ window: NSWindow) -> [String] {
        guard let root = window.contentView else { return ["the window has no content"] }
        var found: [String] = []
        let width = root.bounds.width
        let height = root.bounds.height
        for scroll in descendants(of: root).compactMap({ $0 as? NSScrollView }) where !scroll.isHiddenOrHasHiddenAncestor && scroll.bounds.width > 0 {
            let frame = scroll.convert(scroll.bounds, to: root)
            if frame.minX < -1 || frame.maxX > width + 1 {
                found.append("\(name(scroll)) spans \(Int(frame.minX))…\(Int(frame.maxX)), out of the window's 0…\(Int(width))")
            }
            if frame.minY < -1 || frame.maxY > height + 1 {
                found.append("\(name(scroll)) spans \(Int(frame.minY))…\(Int(frame.maxY)) in height, out of the window's 0…\(Int(height))")
            }
        }
        if let sidebar = splitController(window)?.splitViewItems.first, sidebar.behavior == .sidebar, !sidebar.isCollapsed {
            let lists = descendants(of: sidebar.viewController.view).compactMap { $0 as? NSTableView }
            let rows = lists.map(\.numberOfRows).max() ?? 0
            let shown = sidebar.viewController.view.bounds.width
            if rows < AppSection.allCases.count || shown < 1 {
                found.append("the sidebar shows \(rows) page\(rows == 1 ? "" : "s") in \(Int(shown)) points")
            }
        }
        return found
    }

    /// Each column of the split view: its kind, its width, its least and
    /// most, and whether it is folded.
    private static func columns(_ window: NSWindow) -> String {
        guard let controller = splitController(window) else { return "no split view" }
        return controller.splitViewItems.map { item in
            let kind: String
            switch item.behavior {
            case .sidebar: kind = "sidebar"
            case .inspector: kind = "inspector"
            default: kind = "content"
            }
            if item.isCollapsed { return "\(kind) folded" }
            let most = item.maximumThickness == NSSplitViewItem.unspecifiedDimension ? "-" : "\(Int(item.maximumThickness))"
            return "\(kind) \(Int(item.viewController.view.frame.width)) [\(Int(item.minimumThickness))…\(most)]"
        }.joined(separator: " | ")
    }

    /// The scrolling views of the window and where they are, to read in the
    /// log.
    private static func scrollViews(_ window: NSWindow) -> String {
        guard let root = window.contentView else { return "" }
        return descendants(of: root).compactMap { $0 as? NSScrollView }.filter { !$0.isHiddenOrHasHiddenAncestor }.map { scroll in
            let frame = scroll.convert(scroll.bounds, to: root)
            return "\(name(scroll)) \(Int(frame.minX))…\(Int(frame.maxX))"
        }.joined(separator: ", ")
    }

    /// The least width of the sidebar, each page, the game's sheet and the
    /// button it begins with, as SwiftUI lays them out, against what their
    /// columns leave them (Columns): the number of them that need more. A
    /// page that scrolls needs only what its scroll view does: what does not
    /// fit in it, the gallery's game-narrow page shows.
    private static func measure(_ model: AppModel, chosen: String?) -> Int {
        func least<Content: View>(_ content: Content) -> CGFloat {
            let controller = NSHostingController(rootView: content
                .environmentObject(model)
                .environmentObject(model.setup)
                .environmentObject(model.bridge)
                .environmentObject(model.covers)
                .environmentObject(model.updater)
                .environmentObject(model.telemetry))
            return controller.sizeThatFits(in: CGSize(width: 0, height: 700)).width.rounded(.up)
        }
        // Beside the sidebar at its widest, a page has the rest of the
        // window; the library, with the game's sheet, less.
        let page = Columns.window.width - Columns.sidebar.most
        var parts: [(String, CGFloat, CGFloat)] = [
            ("sidebar", least(Sidebar()), Columns.sidebar.least),
            ("library", least(LibraryView()), Columns.page),
            ("builds", least(ActivityView()), page),
            ("storage", least(StorageView()), page),
            ("iPhone", least(BridgeView()), page),
            ("tools", least(SetupView()), page),
        ]
        // The app's update ready, on its line under a page.
        model.updater.preview(.ready(Gallery.update))
        parts.append(("update's line", least(UpdateLine()), page))
        model.updater.preview(.upToDate)
        // The button a game's sheet begins with, on a line of its own beside
        // the sheet's scroll bar (GameActions.swift): its words whole, in
        // each place the game can have in a batch.
        let line = Columns.sheet - 2 * GameDetailView.margin - NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let games = [GameState.due, .upToDate].compactMap { state in
            model.library?.games.first { $0.state == state && $0.canBuild }
        }
        func buttons(_ when: String) {
            for game in games {
                parts.append(("\(game.name)'s button \(when)", least(GameBuildButton(game: game).fixedSize()), line))
            }
        }
        buttons("with no batch")
        model.preview(starting: games.prefix(1).map(\.titleID), checking: false)
        buttons("as a batch starts")
        model.preview(starting: [], checking: false)
        if let game = model.game(chosen) {
            parts.append(("game's sheet", least(GameDetailView(game: game)), Columns.sheet))
            model.selection = chosen
            parts.append(("library with the game's sheet", least(LibraryView()), page))
            model.selection = nil
        }
        var failures = 0
        for (name, width, room) in parts {
            let fits = width <= room
            if !fits { failures += 1 }
            say("\(fits ? "✓" : "✗") \(name) needs \(Int(width)) points, its column leaves it \(Int(room))")
        }
        return failures
    }

    // MARK: Helpers

    private static func splitController(_ window: NSWindow) -> NSSplitViewController? {
        func search(_ controller: NSViewController?) -> NSSplitViewController? {
            guard let controller else { return nil }
            if let split = controller as? NSSplitViewController { return split }
            for child in controller.children {
                if let found = search(child) { return found }
            }
            return nil
        }
        if let found = search(window.contentViewController) { return found }
        guard let root = window.contentView else { return nil }
        for view in descendants(of: root) {
            if let split = view as? NSSplitView, let controller = split.delegate as? NSSplitViewController { return controller }
        }
        return nil
    }

    private static func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    private static func name(_ view: NSView) -> String {
        let kind = String(describing: Swift.type(of: view))
        if let document = (view as? NSScrollView)?.documentView {
            return "\(kind)(\(String(describing: Swift.type(of: document))))"
        }
        return kind
    }

    static func say(_ text: String) {
        FileHandle.standardError.write(Data("layout-check: \(text)\n".utf8))
    }
}

/// An exception that ends the app, said before it does.
private func sayException(_ exception: NSException) {
    FileHandle.standardError.write(Data("layout-check: ✗ \(exception.name.rawValue): \(exception.reason ?? "")\n".utf8))
}

/// How far one picture of the window is from another of the same window.
enum WindowPicture {
    /// The share of the pixels that may change between two pictures of the
    /// same page, once it has settled: none should, but a word that says
    /// how long ago something happened may tick over between them. A word
    /// of a dozen letters in the system's font is about 0.03 % of a window
    /// of 1024 × 700 points.
    static let alike = 0.001

    /// The pixels whose lightness changed between two pictures, by more than
    /// a quarter unless said otherwise, and where they are.
    struct Change: CustomStringConvertible {
        /// Their share of the picture's pixels.
        let share: Double
        /// Their bounds, in the picture's pixels from its top left.
        let area: (minX: Int, minY: Int, maxX: Int, maxY: Int)?
        let width: Int
        let height: Int

        var description: String {
            let percent = String(format: "%.3f %%", share * 100)
            guard let area else { return "\(percent) of its pixels changed" }
            return "\(percent) of its pixels changed, within x \(area.minX)…\(area.maxX) and y \(area.minY)…\(area.maxY) of \(width) × \(height)"
        }
    }

    /// The change from FIRST to SECOND, but in the rectangles APART, in the
    /// pictures' pixels from their top left: of the pixels whose lightness
    /// changed by more than LEVELS, of 255.
    static func change(from first: CGImage, to second: CGImage, apart: [CGRect] = [], by levels: Int = 64) -> Change {
        let width = first.width
        let height = first.height
        guard second.width == width, second.height == height, width > 0, height > 0 else {
            return Change(share: 1, area: nil, width: second.width, height: second.height)
        }
        let a = lightness(first)
        let b = lightness(second)
        var changed = 0
        var area: (minX: Int, minY: Int, maxX: Int, maxY: Int)?
        for y in 0..<height {
            for x in 0..<width where abs(Int(a[y * width + x]) - Int(b[y * width + x])) > levels {
                let point = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                if apart.contains(where: { $0.contains(point) }) { continue }
                changed += 1
                if let found = area {
                    area = (min(found.minX, x), min(found.minY, y), max(found.maxX, x), max(found.maxY, y))
                } else {
                    area = (x, y, x, y)
                }
            }
        }
        return Change(share: Double(changed) / Double(width * height), area: area, width: width, height: height)
    }

    /// Each pixel's lightness, 0 to 255, from the top left, row by row.
    private static func lightness(_ image: CGImage) -> [UInt8] {
        let width = image.width
        let height = image.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        rgba.withUnsafeMutableBytes { bytes in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return (0..<(width * height)).map { index in
            let pixel = index * 4
            return UInt8((Int(rgba[pixel]) * 54 + Int(rgba[pixel + 1]) * 183 + Int(rgba[pixel + 2]) * 19) >> 8)
        }
    }
}

