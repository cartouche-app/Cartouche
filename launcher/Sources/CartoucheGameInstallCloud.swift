//
//  CartoucheGameInstallCloud.swift
//  Cartouche
//
//  The install of the game Cartouche Cloud built for the account this
//  iPhone is linked to (CartoucheCloudLink), read where the service keeps
//  it: a step of the game actions (CartoucheGameActions.swift), in a file
//  of its own, as a file over 1,400 lines grows no longer (decision 198).
//

import Foundation

extension CartoucheGameActions {
    // MARK: Install from Cartouche Cloud

    /// Installs the game Cartouche Cloud built for the account this iPhone
    /// is linked to (CartoucheCloudLink), read where the service keeps it,
    /// as a game of the games folder is: each file unpacked as it arrives,
    /// the IPA opened again after the network dropped, and read on from
    /// where it stopped, as the one download the platform counted. Its
    /// address lasts a quarter of an hour, and is asked again as it expires
    /// (CartoucheCloudIPA). Neither the token nor an address goes in the
    /// report. An IPA built without its game files takes the image the
    /// installed copy of the game holds: Cartouche Cloud builds none apart.
    /// ASKED: the player said to install it on an iPhone whose GPU nxnative
    /// refuses, as for an IPA (CartoucheGameInstallFile.swift).
    func install(cloud game: CartoucheCloudBuilt, asked: Bool = false) {
        guard work == nil,
              startsNow(CartoucheInstallQuestion(source: .cloud(game)),
                        converted: CartoucheBCConversion.conversion(ofCloudEngine: game.engine), titleId: game.titleId,
                        answered: asked) else { return }
        installing = ("cloud", nil)
        facts = [.init("IPA", game.file), .init("IPA size", CartoucheReport.bytes(Int64(clamping: game.bytes))),
                 .init("From", "Cartouche Cloud")]
        if let builtAt = game.builtAt { facts.append(.init("Built", CartoucheReport.timestamp(builtAt))) }
        let model = DataManager.shared.model
        guard model.multiLCStatus != 2 else {
            fail(.install, CartoucheText.installFailed, message: "lc.appList.manageInPrimaryTip".loc, cause: .notPrimary)
            return
        }
        let link = CartoucheCloudLink.shared
        guard let token = link.token else {
            notice = CartoucheGameNotice(title: CartoucheText.installFailed, message: CartoucheText.cloudRefused(.unlinked))
            return
        }
        let place = CartoucheText.cloudName
        let step = CartoucheText.installFromStorageStep(place)
        work = CartoucheGameWork(kind: .installing, name: game.name, step: step, fraction: nil, stage: "reading",
                                 place: place)
        beginTransfer()
        let meter = CartoucheTransferMeter()
        transfer = Task {
            var file: CartoucheResumingSource?
            do {
                let source = try await link.client.ipa(game.id, token: token)
                file = source
                // How fast it comes: the install's screen shows it.
                source.onRead = { meter.add($0) }
                measure(meter, from: nil)
                source.onRetry = { @Sendable _, _ in
                    meter.pause()
                    Task { @MainActor in
                        CartoucheGameActions.shared.work?.step = CartoucheText.installFromStorageRetry(place)
                        CartoucheGameActions.shared.work?.stage = "reconnecting"
                    }
                }
                source.onResumed = { @Sendable in
                    Task { @MainActor in
                        CartoucheGameActions.shared.work?.step = step
                        CartoucheGameActions.shared.work?.stage = "reading"
                    }
                }
                let entries = try await CartoucheZip.entries(of: source)
                let gameFiles = try await planGameFiles(ofIPA: source, entries: entries, model: model) { _ in nil }
                let needed = Int64(clamping: entries.reduce(UInt64(0)) { $0 + $1.size }) + 512 * 1_048_576
                if let free = await Self.freeSpace(), free < needed {
                    throw CartoucheStorageError(.noSpaceHere, CartoucheText.installFromStorageNoSpace(
                        needed: CartoucheText.storageAmount(bytes: needed), free: CartoucheText.storageAmount(bytes: free)))
                }
                work?.fraction = 0
                work?.stage = "unpacking"
                let builtAt = CartoucheGameBuild.built(cloud: game.builtAt, ipa: CartoucheBuildTime(of: CartoucheStoredGames.infoPlistEntry(in: entries)))
                let (app, signing) = try await installUnpacked(into: model, builtAt: builtAt,
                                                               keeping: gameFiles.kept) { folder, progress in
                    try await CartoucheZip.extract(source, entries: entries, into: folder, progress: progress)
                }
                await fetchSaves(of: app)
                finishInstall(app, signing: signing, from: "cloud")
            } catch let lost as CartoucheResumingSource.Lost where !stopped {
                facts.append(.init("Connection", "lost after \(lost.attempts) failed attempts, "
                                       + "the IPA opened again \(file?.reopened ?? 0) times before"))
                fail(.install, CartoucheText.installFailed,
                     message: CartoucheText.installFromStorageLost(place, lost.localizedDescription), error: lost.last)
            } catch let refused as CartoucheCloudError where !stopped {
                // Unlinked from the site meanwhile: the token goes.
                if refused.kind == .unlinked { link.forgetToken() }
                fail(.install, CartoucheText.installFailed, message: CartoucheText.cloudRefused(refused.kind), error: refused)
            } catch {
                if stopped {
                    tellStopped()
                } else {
                    if let reopened = file?.reopened, reopened > 0 {
                        facts.append(.init("Connection", "the IPA opened again \(reopened) times"))
                    }
                    fail(.install, CartoucheText.installFailed, error: error)
                }
            }
            endTransfer()
            await file?.close()
        }
    }
}
