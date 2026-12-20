//
//  CartoucheGoneFolderQuestion.swift
//  Cartouche
//
//  The question Cartouche asks once about a games folder of Files that iOS
//  no longer finds (CartoucheFolderRetry.swift, decision 234): over the
//  console, once nothing else is over it, it says which folder, and the
//  player chooses it again in the Files picker, stops using it, copies the
//  report, or leaves it for later. It is not asked again until the folder
//  reads again and goes again; the Storage page keeps saying what keeps it
//  from being read meanwhile. A controller answers it as the console's
//  other messages: A or B closes it, Y copies the report. The iPhone's
//  alone: the Mac has no folder of Files.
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

    init(asking: Binding<CartoucheStoragePlace?>, choosing: Binding<CartoucheStoragePlace?>, free: Bool,
         reportCopied: Binding<Bool>) {
        _asking = asking
        _choosing = choosing
        self.free = free
        _reportCopied = reportCopied
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: stored.goneToAsk, initial: true) { _, _ in ask() }
            .onChange(of: free) { _, _ in ask() }
            .alert(CartoucheText.goneFolderTitle, isPresented: shown, presenting: asking) { place in
                Button(CartoucheText.goneFolderChoose) { choosing = place }
                Button(CartoucheText.storageStopUsing, role: .destructive) {
                    CartoucheStorageSettings.shared.stopUsingGone(place)
                    stored.refresh()
                }
                if let report = stored.problems[place] {
                    Button(CartoucheText.reportCopy) { copy(report) }
                }
                Button(CartoucheText.goneFolderLater, role: .cancel) {}
            } message: { place in
                Text(CartoucheText.goneFolderMessage(Self.name(of: place)))
            }
            .sheet(isPresented: picking) {
                CartoucheFolderPicker { url in
                    let place = choosing
                    choosing = nil
                    if let url, let place { Self.chooseAgain(place, url) }
                }
                .ignoresSafeArea()
            }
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
                    guard let report = stored.problems[place] else { return }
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

    private var picking: Binding<Bool> {
        Binding(
            get: { choosing != nil },
            set: { shown in
                if !shown { choosing = nil }
            })
    }

    /// Asks about the folder found gone, once nothing else is over the
    /// console: never again after, until it reads again and goes again.
    private func ask() {
        guard free, asking == nil, choosing == nil, let place = stored.goneToAsk else { return }
        asking = place
        stored.noteAsked(place)
    }

    private func copy(_ report: CartoucheReport) {
        CartoucheReports.copy(report)
        reportCopied = true
    }

    /// The folder as the Storage page names it: the folder picked, then
    /// the folders below it.
    @MainActor
    static func name(of place: CartoucheStoragePlace) -> String {
        guard let server = CartoucheStorageSettings.shared.server(place.server) else { return place.path }
        return CartoucheStorageView.placeName(server: server, path: place.path)
    }

    /// The folder URL the player picked in Files, as the games folder at
    /// PLACE, read at once.
    @MainActor
    static func chooseAgain(_ place: CartoucheStoragePlace, _ url: URL) {
        do {
            let bookmark = try CartoucheFolder.bookmark(of: url)
            let name = FileManager.default.displayName(atPath: url.path)
            CartoucheStorageSettings.shared.chooseAgain(place, bookmark: bookmark, name: name.isEmpty ? url.lastPathComponent : name)
            Task { await CartoucheStoredGames.shared.reload() }
        } catch {
            NSLog("[Cartouche] cannot keep the games folder chosen again: %@", error.localizedDescription)
        }
    }
}
