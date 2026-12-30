//
//  GalleryImportedFile.swift
//  CartoucheGallery
//
//  The messages of a file chosen for a game that is no IPA, as
//  CartoucheGameActions shows them (CartoucheGameInstallFile.swift, decision
//  260), each with the report to copy: the player's copy of a game (work:
//  import-game-copy) and a file that is neither (import-not-an-ipa), with
//  How to get a game, which opens the guide; an archive that holds an IPA
//  (import-packed-ipa), without it. The files' names are made up.
//
//  In the UI tests, the stand-in install says it of the copy they pick in
//  Files, by its name and at once, as Cartouche's does (GalleryTest.install),
//  and another app opens that copy with the gallery each time a test posts
//  GalleryOpenedFile.posted (-GalleryOpensOnPost <its name>).
//

import Foundation

enum GalleryImportedFile {
    /// The message WORK asks for.
    @MainActor
    static func notice(work: String?) -> CartoucheGameNotice? {
        switch work ?? "" {
        case "import-game-copy": return notice(.gameCopy, named: "Mario Kart World [0400C3F00006E000][v0].nsp")
        case "import-not-an-ipa": return notice(.notAnIPA, named: "Mario Kart World.rar")
        case "import-packed-ipa": return notice(.packedIPA, named: "Mario Kart World.zip")
        default: return nil
        }
    }

    /// The message of the file NAME, chosen for a game, which is FILE.
    @MainActor
    static func notice(_ file: CartoucheImportedFile, named name: String) -> CartoucheGameNotice {
        let message = file.message(for: name)
        let failure = CartoucheFailure(.notAnIPA, stage: "checking", details: ["kind": .text(file.rawValue)])
        let report = CartoucheReports.make(.install, CartoucheText.installFailed, message: message, failure: failure,
                                           facts: [.init("IPA", name), .init("From", "a file on this iPhone")])
        return CartoucheGameNotice(title: CartoucheText.installFailed, message: message, report: report,
                                   leadsToGuide: file.leadsToGuide)
    }
}

/// Another app opening a file of the gallery's Documents with Cartouche, as
/// AirDrop and Files do: what LiveContainer does with it (dispatchURL in its
/// LCTabView.swift, app/patches/livecontainer/0006).
enum GalleryOpenedFile {
    /// The notification a UI test posts for it.
    static let posted = "io.github.clabeuhtegrite.cartouche.gallery.opened"

    /// As the gallery opens: the file -GalleryOpensOnPost names opens each
    /// time a test posts.
    @MainActor
    static func start() {
        guard GalleryTest.isOn, UserDefaults.standard.string(forKey: "GalleryOpensOnPost") != nil else { return }
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
            DispatchQueue.main.async {
                guard let name = UserDefaults.standard.string(forKey: "GalleryOpensOnPost") else { return }
                Task { @MainActor in GalleryOpenedFile.open(name) }
            }
        }, posted as CFString, nil, .deliverImmediately)
    }

    @MainActor
    private static func open(_ name: String) {
        NSLog("[Gallery] another app opens %@", name)
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if CartouchePairing.openedFile(documents.appendingPathComponent(name)) {
            DataManager.shared.model.selectedTab = .initial
        }
    }
}
