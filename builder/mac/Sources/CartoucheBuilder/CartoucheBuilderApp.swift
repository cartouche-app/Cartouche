//
//  CartoucheBuilderApp.swift
//  Cartouche on the Mac
//
//  The Mac app: one window, with Cartouche's console or the builder (the
//  library, the builds, the storage, the iPhone bridge and the Mac's
//  tools), the player switching between them (ConsoleWindow.swift), its
//  settings, and an item in the menu bar that keeps it at hand when the
//  window is closed. Started with
//  --gallery FOLDER, it saves pictures of its screens with sample games
//  instead (Gallery.swift), for CI, the light or the dark ones alone with
//  --only light or --only dark; with --layout-check, it takes its window
//  through what a player does on sample games and checks that everything
//  fits (LayoutCheck.swift), for CI; with --background, as after an update
//  it installed by itself, it opens in the menu bar only. A copy still in
//  Cartouche Builder.app, the app's folder before it was Cartouche, first
//  moves to Cartouche.app beside it and opens from there (AppName.swift).
//

import AppKit
import BuilderKit
import ServiceManagement
import SwiftUI
import UserNotifications

@main
enum Main {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--gallery"), index + 1 < arguments.count {
            guard let share = Gallery.Share(arguments) else {
                FileHandle.standardError.write(Data("gallery: --only takes light or dark\n".utf8))
                exit(2)
            }
            Gallery.run(into: URL(fileURLWithPath: arguments[index + 1]), share: share)
            return
        }
        if LayoutCheck.requested { LayoutCheck.prepare() } else if moveToItsName(arguments) { return }
        CartoucheBuilderApp.main()
    }

    /// Moves a copy still called Cartouche Builder to Cartouche.app and
    /// opens it from there, with what it was opened with; whether it moved.
    /// Opening at login follows it: macOS knows the login item by the app's
    /// place.
    @MainActor
    private static func moveToItsName(_ arguments: [String]) -> Bool {
        let here = Bundle.main.bundleURL
        guard AppName.destination(for: here) != nil else { return false }
        let opensAtLogin = SMAppService.mainApp.status == .enabled
        if opensAtLogin { try? SMAppService.mainApp.unregister() }
        guard let moved = AppName.move(here) else {
            if opensAtLogin { try? SMAppService.mainApp.register() }
            return false
        }
        AppName.openAgain(moved, arguments: AppName.arguments(from: arguments, opensAtLogin: opensAtLogin))
        return true
    }
}

struct CartoucheBuilderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared
    @AppStorage(AppSettings.menuBarKey) private var menuBar = true

    var body: some Scene {
        Window(AppName.name, id: AppModel.mainWindow) {
            MainView()
                .environmentObject(model)
                .environmentObject(model.setup)
                .environmentObject(model.bridge)
                .environmentObject(model.covers)
                .environmentObject(model.updater)
                .environmentObject(model.telemetry)
                .frame(minWidth: Columns.window.width, minHeight: Columns.window.height)
        }
        .defaultSize(width: 1220, height: 780)
        .defaultLaunchBehavior(AppModel.launchedQuietly ? .suppressed : .automatic)
        .commands { AppCommands(model: model) }

        Settings {
            SettingsView()
                .environmentObject(model)
                .environmentObject(model.setup)
                .environmentObject(model.bridge)
                .environmentObject(model.updater)
                .environmentObject(model.telemetry)
        }

        MenuBarExtra(isInserted: $menuBar) {
            MenuBarView()
                .environmentObject(model)
                .environmentObject(model.covers)
                .environmentObject(model.updater)
        } label: {
            MenuBarLabel()
                .environmentObject(model)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if LayoutCheck.requested {
            LayoutCheck.start()
            return
        }
        UNUserNotificationCenter.current().delegate = self
        // Opened at login before it moved to Cartouche.app: again from here.
        if CommandLine.arguments.contains(AppName.openedAtLogin), SMAppService.mainApp.status != .enabled {
            try? SMAppService.mainApp.register()
        }
        Task { @MainActor in
            // The NUPs' checks, as the library says them (NupChecks.swift).
            NupChecks.shared.start(AppModel.shared)
            await AppModel.shared.start()
        }
    }

    /// With the item in the menu bar, the app stays when its window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !AppSettings.menuBar
    }

    /// An update downloaded goes in place as the app quits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let updater = AppModel.shared.updater
        guard updater.installsAtQuit else { return .terminateNow }
        Task { @MainActor in
            await updater.install(relaunch: false)
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let model = AppModel.shared
        // What the builder did: on the builder's page that says so.
        if let section = info["section"] as? String, let found = AppSection(rawValue: section) { model.showBuilder(found) }
        if let game = info["game"] as? String {
            model.selection = game
            model.showBuilder(nil)
        }
        model.showMainWindow()
    }
}

struct AppCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        // The window's two interfaces, at the top of the View menu.
        CommandGroup(before: .toolbar) {
            ForEach(AppInterface.allCases) { interface in
                Toggle(interface.title, isOn: Binding(get: { model.interface == interface },
                                                      set: { if $0 { model.show(interface) } }))
                    .keyboardShortcut(interface.shortcut)
            }
            Divider()
        }
        CommandGroup(after: .newItem) {
            Button(tr("cartoucheBuilderApp.checkNxnative", "Check nxnative")) {
                Task { await model.refreshLibrary(update: true) }
            }
            .keyboardShortcut("r")
            .disabled(model.engine == nil || model.checking)
            Button(tr("cartoucheBuilderApp.buildWhatIsDue", "Build what is due")) {
                model.build()
            }
            .keyboardShortcut("b")
            .disabled(!model.canBuild || model.dueOutsideBatch.isEmpty)
            Button(tr("cartoucheBuilderApp.stopTheBuilds", "Stop the builds")) {
                model.stop()
            }
            .keyboardShortcut(".")
            .disabled(!model.isBuilding)
        }
        CommandGroup(replacing: .help) {
            Link(tr("cartoucheBuilderApp.buildersGuide", "The Builder’s guide"), destination: AppModel.guide)
            Link(tr("cartoucheBuilderApp.nxnativeOnGithub", "nxnative on GitHub"), destination: URL(string: "https://github.com/seedds/nxnative")!)
        }
    }
}
