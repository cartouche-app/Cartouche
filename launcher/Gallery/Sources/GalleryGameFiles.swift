//
//  GalleryGameFiles.swift
//  CartoucheGallery
//
//  The messages of the install of an IPA nxnative built without its game
//  files, as CartoucheGameActions shows them (CartoucheGameInstallFile.swift,
//  decision 238), each with Choose the romfs.img and the report to copy:
//  the IPA picked in Files with no romfs.img beside it that Cartouche can
//  read (work: game-files-apart); the game of the games folder whose
//  romfs.img is not beside its IPA (game-files-missing); the file the
//  player chose in Files, which is not the romfs.img the IPA was built with
//  (game-files-wrong). The IPA picked is the one the UI tests pick, in the
//  gallery's Documents (GalleryTest.ipaName), named after the sheet's game
//  when the scenario has one; the sizes are made up.
//

import Foundation

enum GalleryGameFiles {
    /// The message WORK asks for, of the game of SHEET, if any.
    @MainActor
    static func notice(work: String?, sheet: String?) -> CartoucheGameNotice? {
        let game = sheet.flatMap { CartoucheCatalog.shared.game(titleId: $0) }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let ipa = documents.appendingPathComponent(GalleryTest.ipaName)
        let name = game?.name ?? ipa.deletingPathExtension().lastPathComponent
        let image = CartoucheReport.bytes(17_179_869_184)
        var facts: [CartoucheReport.Fact] = [.init("Game files", "apart from the IPA, " + image)]
        let message: String
        let install: CartoucheInstallQuestion.Source
        let kind: String
        switch work ?? "" {
        case "game-files-apart":
            message = CartoucheText.installGameFilesApart(name)
            install = .file(ipa)
            kind = "gameFilesMissing"
            facts.insert(.init("IPA", ipa.lastPathComponent), at: 0)
        case "game-files-wrong":
            message = CartoucheText.installGameFilesChosenWrong(name)
            install = .file(ipa)
            kind = "chosenGameFilesMismatch"
            facts.insert(.init("IPA", ipa.lastPathComponent), at: 0)
            facts.append(.init("Game files found", CartoucheReport.bytes(2_147_483_648)))
        case "game-files-missing":
            let titleId = sheet ?? "0400C3F00006E000"
            let stored = CartoucheStoredGame(
                path: "/Switch/\(name) [\(titleId)].ipa", size: 734_003_200, modified: Date().addingTimeInterval(-9 * 3_600),
                bundleId: "org.nxnative." + titleId.lowercased(), displayName: name, version: "1.0.0", build: nil,
                titleId: titleId, isGame: true)
            message = CartoucheText.installGameFilesMissing(name)
            install = .stored(stored)
            kind = "gameFilesMissing"
            facts.insert(.init("IPA", stored.fileName), at: 0)
        default:
            return nil
        }
        let failure = CartoucheFailure(.fileMissing, stage: "checking", details: ["kind": .text(kind)])
        let report = CartoucheReports.make(.install, CartoucheText.installFailed, message: message, failure: failure, facts: facts)
        return CartoucheGameNotice(title: CartoucheText.installFailed, message: message, report: report, gameFiles: install)
    }
}
