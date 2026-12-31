//
//  CartoucheGoneFolderQuestion.swift
//  Cartouche
//
//  The question Cartouche asks once about a folder of Files, the player's
//  games folder or saves folder, that iOS no longer opens
//  (CartoucheFolderRetry.swift, decisions 234 and 266): over the console,
//  once nothing else is over it, it says which folder, what may be the
//  matter, and the player chooses it again in the Files picker, stops using
//  it when it holds games alone, copies the report, or leaves it for later.
//  Every place of Cartouche's in the folder follows the one picked: the
//  games and the saves come back at once, as after Cartouche was installed
//  again, when iOS no longer lets it open any folder the player picked
//  before. The Storage page keeps saying what keeps the folder from being
//  read meanwhile, with the same way to choose it again. A controller
//  answers the question as the console's other messages: A or B closes it,
//  Y copies the report. The iPhone's alone: the Mac has no folder of Files.
//

import SwiftUI

@available(iOS 17.0, *)
struct CartoucheGoneFolderQuestion: ViewModifier {
    /// The folder asked about, and the one the Files picker chooses again.
    @Binding var asking: CartoucheStoragePlace?
    @Binding var choosing: CartoucheStoragePlace?
    /// Nothing else over the console: the question waits for it.
    let free: Bool
    @Binding var reportCopied: Bool
    @ObservedObject private var stored = CartoucheStoredGames.shared
    @ObservedObject private var backups = CartoucheSaveBackups.shared
    /// The question's title, which stays as the question goes.
    @State private var title = CartoucheText.goneFolderTitle
    /// The folders of Files asked about since Cartouche opened, by server:
    /// the saves may find one gone before the games in it do.
    @State private var asked: Set<UUID> = []

    init(asking: Binding<CartoucheStoragePlace?>, choosing: Binding<CartoucheStoragePlace?>, free: Bool,
         reportCopied: Binding<Bool>) {
        _asking = asking
        _choosing = choosing
        self.free = free
        _reportCopied = reportCopied
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: toAsk, initial: true) { _, _ in ask() }
            .onChange(of: free) { _, _ in ask() }
            .alert(title, isPresented: shown, presenting: asking) { place in
                Button(CartoucheText.goneFolderChoose) { choosing = place }
                if !Self.holdsSaves(place) {
                    Button(CartoucheText.storageStopUsing, role: .destructive) {
                        CartoucheStorageSettings.shared.stopUsingGone(place)
                        stored.refresh()
                    }
                }
                if let report = problem(at: place) {
                    Button(CartoucheText.reportCopy) { copy(report) }
                }
                Button(CartoucheText.goneFolderLater, role: .cancel) {}
            } message: { place in
                Text(Self.message(on: place))
            }
            .modifier(CartoucheFolderChosenAgain(choosing: $choosing))
            // It closes once every view has had the input, so that the
            // console, which waits for it to close, does not take it too.
            .onReceive(CartoucheGamepad.shared.inputs) { input in
                if choosing != nil {
                    if input == .b { choosing = nil }
                    return
                }
                guard let place = asking else { return }
                switch input {
                case .a, .b:
                    break
                case .y:
                    guard let report = problem(at: place) else { return }
                    copy(report)
                default:
                    return
                }
                DispatchQueue.main.async { asking = nil }
            }
    }

    private var shown: Binding<Bool> {
        Binding(
            get: { asking != nil },
            set: { shown in
                if !shown { asking = nil }
            })
    }

    /// The folder found gone to ask about: a games folder, whose question
    /// speaks of the saves in the same folder too, then the saves folder,
    /// once no games folder there is gone.
    private var toAsk: CartoucheStoragePlace? {
        if let games = stored.goneToAsk { return games }
        return backups.goneToAsk.flatMap { stored.hasGone(on: $0.server) ? nil : $0 }
    }

    /// Asks about the folder found gone, once nothing else is over the
    /// console: never again after, nor about another of Cartouche's places
    /// in it.
    private func ask() {
        guard free, asking == nil, choosing == nil, let place = toAsk else { return }
        if asked.insert(place.server).inserted {
            title = Self.holdsGames(place) ? CartoucheText.goneFolderTitle : CartoucheText.goneSavesFolderTitle
            asking = place
        }
        if place == stored.goneToAsk { stored.noteAsked(place) } else { backups.noteAsked(place) }
    }

    /// The report of what Cartouche found, a games folder's or the saves
    /// folder's.
    private func problem(at place: CartoucheStoragePlace) -> CartoucheReport? {
        stored.problems[place] ?? (place == CartoucheStorageSettings.shared.place(.saves) ? backups.problemReport : nil)
    }

    private func copy(_ report: CartoucheReport) {
        CartoucheReports.copy(report)
        reportCopied = true
    }

    /// Whether the folder of Files PLACE is in holds a games folder, or the
    /// saves folder.
    @MainActor
    private static func holdsGames(_ place: CartoucheStoragePlace) -> Bool {
        CartoucheStorageSettings.shared.gamesFolders.all.contains { $0.server == place.server }
    }

    @MainActor
    private static func holdsSaves(_ place: CartoucheStoragePlace) -> Bool {
        CartoucheStorageSettings.shared.place(.saves)?.server == place.server
    }

    /// What the question says of the folder at PLACE: a games folder as the
    /// Storage page names it, or the folder picked, which holds the saves
    /// too, or alone.
    @MainActor
    static func message(on place: CartoucheStoragePlace) -> String {
        guard let server = CartoucheStorageSettings.shared.server(place.server) else {
            return CartoucheText.goneFolderMessage(place.path)
        }
        guard holdsSaves(place) else {
            return CartoucheText.goneFolderMessage(CartoucheStorageView.placeName(server: server, path: place.path))
        }
        return holdsGames(place) ? CartoucheText.goneGamesAndSavesMessage(server.name) : CartoucheText.goneSavesFolderMessage(server.name)
    }
}

/// The Files picker that chooses again the folder of Files at CHOOSING,
/// which iOS no longer opens, over the console (CartoucheGoneFolderQuestion)
/// or the Storage page.
@available(iOS 17.0, *)
struct CartoucheFolderChosenAgain: ViewModifier {
    @Binding var choosing: CartoucheStoragePlace?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: picking) {
                CartoucheFolderPicker { url in
                    let place = choosing
                    choosing = nil
                    if let url, let place { Self.chooseAgain(place, url) }
                }
                .ignoresSafeArea()
            }
    }

    private var picking: Binding<Bool> {
        Binding(
            get: { choosing != nil },
            set: { shown in
                if !shown { choosing = nil }
            })
    }

    /// The folder URL the player picked in Files, in the place of the one
    /// PLACE is in: the games there are read at once, and the saves that
    /// changed meanwhile go; those the folder has come at each game's next
    /// start.
    @MainActor
    static func chooseAgain(_ place: CartoucheStoragePlace, _ url: URL) {
        let settings = CartoucheStorageSettings.shared
        let paths = settings.paths(on: place.server)
        Task {
            do {
                // Never on the main thread: the Files app may reach the
                // folder over the network.
                let (bookmark, name, held) = try await Task.detached(priority: .userInitiated) {
                    (try CartoucheFolder.bookmark(of: url), FileManager.default.displayName(atPath: url.path),
                     CartoucheFolder.folders(paths, in: url))
                }.value
                settings.chooseAgain(place, bookmark: bookmark, name: name.isEmpty ? url.lastPathComponent : name, holding: held)
                CartoucheGameActions.shared.copySaves(of: DataManager.shared.model.apps)
                await CartoucheStoredGames.shared.reload()
            } catch {
                NSLog("[Cartouche] cannot keep the folder chosen again: %@", error.localizedDescription)
            }
        }
    }
}
