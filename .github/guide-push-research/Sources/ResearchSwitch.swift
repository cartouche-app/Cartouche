//
//  ResearchSwitch.swift
//  CartoucheGallery
//
//  Research only, never merged (.github/guide-push-research): how the
//  guide's sheet opens its pages, which the research's UI tests choose with
//  a launch argument, and the research's log, which goes to the gallery's
//  standard error (gallery-console.txt).
//

import SwiftUI

/// The pages the guide opens.
enum ResearchPage: Hashable {
    case setup, storage, signing, cloud
}

enum ResearchSwitch {
    /// -ResearchGuide item, path or bare; as it is, asis, without it.
    static let guide = UserDefaults.standard.string(forKey: "ResearchGuide") ?? "asis"
}

/// The guide's sheet, but as it is: one destination for the four pages
/// (item), the pages as values of the stack's path (path), or the four
/// destinations of now in a guide that does not read openURL (bare).
struct ResearchGuideSheet: View {
    let entries: CartoucheCatalog.Entries
    let onInstall: (CartoucheStoredGame) -> Void
    let onInstallCloud: (CartoucheCloudBuilt) -> Void
    let onImport: (URL) -> Void
    let onPlay: (LCAppModel) -> Void
    let onDone: () -> Void
    @State private var path: [ResearchPage] = []

    var body: some View {
        switch ResearchSwitch.guide {
        case "item":
            NavigationStack {
                ResearchGuideItem(entries: entries, onInstall: onInstall, onInstallCloud: onInstallCloud,
                                  onImport: onImport, onPlay: onPlay)
                    .toolbar { done }
            }
        case "path":
            NavigationStack(path: $path) {
                ResearchGuidePath(entries: entries, onInstall: onInstall, onInstallCloud: onInstallCloud,
                                  onImport: onImport, onPlay: onPlay, onOpen: { path.append($0) })
                    .navigationDestination(for: ResearchPage.self) { page in
                        switch page {
                        case .setup: CartoucheSetupView()
                        case .storage: CartoucheStorageView()
                        case .signing: CartoucheSigningView()
                        case .cloud: CartoucheCloudPage()
                        }
                    }
                    .toolbar { done }
            }
        default:
            NavigationStack {
                ResearchGuideBare(entries: entries, onInstall: onInstall, onInstallCloud: onInstallCloud,
                                  onImport: onImport, onPlay: onPlay)
                    .toolbar { done }
            }
        }
    }

    private var done: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button(action: onDone) {
                Label(CartoucheText.done, systemImage: "checkmark")
            }
        }
    }
}

enum ResearchLog {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS'Z'"
        return formatter
    }()

    /// What View._printChanges() prints, on standard output, goes to
    /// standard error too, line by line, in order with the notes.
    private static let standardOutput: Void = {
        fflush(stdout)
        dup2(STDERR_FILENO, STDOUT_FILENO)
        setvbuf(stdout, nil, _IOLBF, 0)
    }()

    static func note(_ text: String) {
        _ = standardOutput
        fflush(stdout)
        fputs("RESEARCH \(formatter.string(from: Date())) \(text)\n", stderr)
    }

    /// `let _ = ResearchLog.body("Name")` first in a body.
    static func body(_ name: String) -> Bool {
        note("body \(name)")
        return true
    }
}
