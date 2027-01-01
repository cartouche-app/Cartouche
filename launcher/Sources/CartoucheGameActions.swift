//
//  CartoucheGameActions.swift
//  Cartouche
//
//  What Cartouche does with a game, on its own screens: install the
//  player's IPA, start the game, open its settings, uninstall it. Each step
//  is the one LiveContainer's Apps tab takes (LCAppListOperations.swift's
//  installIpaFile, LCAppModel.runApp, the container's Preferences page,
//  LCAppActions.uninstall), without its questions:
//
//  - an IPA comes from the Files picker, read in place, or from the player's
//    games folder (CartoucheStoredGames), unpacked as it arrives, so that
//    the iPhone never holds the IPA and the game at once;
//  - on an iPhone whose GPU nxnative refuses, the A16's and older, the
//    console asks first whether to install the game anyway: it would stop
//    there before its first image;
//  - the IPA of a game already installed replaces it in place, with its
//    settings and saves, as LiveContainer's Replace does;
//  - an IPA nxnative built without its game files comes with their image,
//    the romfs.img beside it in the games folder, copied into the game's
//    app after it; a new build of the game keeps the image the installed
//    one holds, when it needs the same (CartoucheRomfs);
//  - an installed game can be copied to the games folder as an IPA, before
//    it is uninstalled for one;
//  - an install or a copy goes on once the player leaves Cartouche, for the
//    half-minute iOS gives any app and, from iOS 26, until it is over, with
//    how far it has gone in a Live Activity whose stop button stops it
//    (CartoucheContinuedWork);
//  - an uninstalled game leaves its data folder, saves inside, unless the
//    player erases them too, and the game's next install takes it back;
//  - Play starts the game at once. nxnative shows its settings screen
//    before a game unless Documents/env.txt holds DM_LAUNCHER=0 (main.m,
//    Launcher.swift), which Play writes there; the game then applies the
//    choices saved in its preferences, which the game's settings page in
//    Cartouche writes (CartoucheGameSettings.swift). Start on nxnative's
//    screen takes the line out, so that the screen shows.
//    Play also writes in the game's data folder whether it lets other
//    apps' sound play on, as the player chose (CartoucheOtherAudio.swift).
//  - The game runs behind the console, in a process of its own, so that
//    the Home button brings the player back to Cartouche without ending it
//    (CartoucheGameHost); one game at a time, and Quit ends it. A game that
//    needs more memory than it gets there starts in Cartouche's place, as
//    LiveContainer's Run does (CartoucheGameKeeping), and so does a game
//    that iOS stopped there within seconds, its process without Increased
//    Memory Limit, at once. A game that asked for its next program, which
//    nxnative records before it ends, starts again at once and runs it
//    (CartoucheGameHandoff).
//
//  Each step goes into Cartouche's journal, and a step that fails tells the
//  player why with a report they can copy (CartoucheReporting.swift).
//
//  The errors of these steps and the types they hand around are in
//  CartoucheGameActionTypes.swift; the install of an IPA of the iPhone and
//  the image of the game files an IPA built without them needs, in
//  CartoucheGameInstallFile.swift; the install of a game Cartouche Cloud
//  built, in CartoucheGameInstallCloud.swift; the copy of a game to the
//  games folder, in CartoucheGameExport.swift; what Cartouche finds of an
//  installed game, its settings page and its uninstall, in
//  CartoucheGameInstalled.swift.
//

import Combine
import SwiftUI
import UIKit

@MainActor
final class CartoucheGameActions: ObservableObject {
    static let shared = CartoucheGameActions()

    /// What Cartouche is doing with a game, shown over the console and
    /// noted in the journal.
    @Published var work: CartoucheGameWork? {
        didSet {
            if oldValue == nil { workFailed = false }
            CartoucheReports.noteWork(from: oldValue, to: work, failed: workFailed)
            CartoucheInstallWatch.shared.follow(work, from: installing?.from)
            if let work { CartoucheContinuedWork.shared.update(work) }
        }
    }
    /// Why the last step failed, or what the player should know of it. As
    /// the questions below, it is said again once it is there (sayChanged).
    @Published var notice: CartoucheGameNotice? { didSet { sayChanged() } }
    /// The game the last import installed: the console shows it.
    @Published var installed: LCAppModel?
    /// The files another app opened Cartouche with, each until the console,
    /// with nothing left over it, installs it (installOpenedFile).
    @Published var openedFiles = CartoucheOpenedFiles()
    /// The game running behind the console.
    @Published private(set) var running: CartoucheRunningGame?
    /// Another game the player asked for while one runs: the console asks
    /// before it quits the one that runs.
    @Published var switching: CartoucheGameSwitch? { didSet { sayChanged() } }
    /// The running game the player asked to quit: the console asks first.
    @Published var quitQuestion: CartoucheRunningGame? { didSet { sayChanged() } }
    /// The installs the console asks about first, on an iPhone whose GPU
    /// nxnative refuses (CartoucheInstallQuestions).
    @Published private var installQuestions = CartoucheInstallQuestions<CartoucheInstallQuestion>() {
        didSet { sayChanged() }
    }
    /// The one on screen: whether to install the game anyway.
    var installQuestion: CartoucheInstallQuestion? { installQuestions.asked }

    /// What a report on the step under way says of it, such as its sizes.
    var facts: [CartoucheReport.Fact] = []
    /// Whether the step under way failed, which its report noted, or was
    /// stopped.
    var workFailed = false

    private var progressObservation: NSKeyValueObservation?
    private var signing: AnyCancellable?
    /// The time iOS gives a step that is on its way when the player leaves
    /// Cartouche.
    private var background: UIBackgroundTaskIdentifier = .invalid
    /// The install or the copy under way, which a stop cancels
    /// (CartoucheGameStop.swift).
    var transfer: Task<Void, Never>?
    /// The checks of a file's install, before anything of it is unpacked,
    /// which a stop leaves to end by themselves.
    var checking: Task<Void, Never>? {
        didSet { UIApplication.shared.isIdleTimerDisabled = isTransferring }
    }
    /// Whether an install or a copy is on its way, which keeps the iPhone
    /// from locking until it is over (beginTransfer).
    var isTransferring: Bool { transfer != nil || checking != nil }
    /// How fast the game of the install under way comes, from its server
    /// (CartoucheTransferMeter), and what reads it each second for the
    /// install's screen.
    private var meter: CartoucheTransferMeter?
    private var measuring: Task<Void, Never>?
    /// Whether the player, or iOS, stopped it, and whether the player did
    /// from its card, where they know (CartoucheGameStop.swift).
    var stopped = false
    var stoppedFromCard = false
    /// The game to start once the running one has ended.
    private var pendingStart: (app: LCAppModel, showingSettings: Bool)?
    /// The running game opened on nxnative's settings screen.
    private var runningShowsSettings = false
    /// The starts the console made for games that asked for their next
    /// program: three a game within a minute (CartoucheGameHandoff).
    var handoffStarts = CartoucheGameHandoff.Starts()
    /// The games Cartouche warned may close for lack of space, since it
    /// opened, by bundle identifier, with whether they were to open on
    /// nxnative's settings screen; and those just warned, whose next start
    /// goes ahead without making room again, from the notice or the
    /// console, a controller's A included (CartoucheGameStart.swift).
    var roomWarned: [String: Bool] = [:]
    var roomAnyway: Set<String> = []

    /// Whether a file another app opened Cartouche with is an app to
    /// install, or one whose install says why it is none: Cartouche installs
    /// it itself instead of the Apps tab (CartouchePairing.openedFile).
    nonisolated static func takes(_ url: URL) -> Bool {
        url.isFileURL && CartoucheImportedFile.isForAGame(url.lastPathComponent)
    }

    // MARK: Install

    /// Whether the install of QUESTION's file or game starts now: nxnative
    /// refuses a GPU that cannot read BC-compressed textures, the A16's and
    /// older, for every game, which stops before its first image
    /// (dm/ios/Sources/main.m), so on such a GPU the console asks first,
    /// unless the player ANSWERED Install anyway, or the game's build
    /// converts those textures for every API it draws with: CONVERTED, the
    /// APIs whose textures it converts as Cartouche read them before the
    /// install, nil when it could not, of the game TITLEID (covers). A
    /// question it takes the place of goes unanswered, as Cancel leaves it
    /// (CartoucheInstallQuestions).
    func startsNow(_ question: CartoucheInstallQuestion, converted: CartoucheBCConversion.APIs?,
                   titleId: String?, answered: Bool) -> Bool {
        let reads = CartoucheDevice.supportsBCTextureCompression
        let converts = !reads && Self.covers(converted, titleId: titleId)
        let (starts, dropped) = installQuestions.install(question, readsBCTextures: reads, convertsBCTextures: converts,
                                                         answered: answered)
        if let dropped { dropInstall(dropped) }
        if !starts {
            CartoucheReports.note(question.name + ": asked before its install, this iPhone's GPU cannot read BC-compressed textures")
        } else if converts && !answered {
            CartoucheReports.note(question.name + ": installs without asking, its build converts BC-compressed textures for this iPhone's GPU")
        }
        return starts
    }

    /// Whether a build that converts the BC-compressed textures of the APIs
    /// CONVERTED, of the game TITLEID, draws on a GPU that reads none: every
    /// API the game draws with, as nxnative's list says it, is among them
    /// (CartoucheBCConversion.covers). Never a build Cartouche did not read.
    private static func covers(_ converted: CartoucheBCConversion.APIs?, titleId: String?) -> Bool {
        guard let converted else { return false }
        let graphics = titleId.flatMap { CartoucheCatalog.shared.game(titleId: $0) }?.graphics
        return CartoucheBCConversion.covers(graphics: graphics, by: converted)
    }

    /// The player's answer: the game installs all the same.
    func installAnyway(_ question: CartoucheInstallQuestion) {
        installQuestions.close(question)
        CartoucheReports.note(question.name + ": installs all the same")
        switch question.source {
        case .file(let url): install(url, asked: true)
        case .stored(let game): install(stored: game, asked: true)
        case .cloud(let game): install(cloud: game, asked: true)
        }
    }

    /// The player's answer: no install. The copy of a file another app
    /// opened Cartouche with goes, as after an install.
    func dropInstall(_ question: CartoucheInstallQuestion) {
        installQuestions.close(question)
        CartoucheReports.note(question.name + ": not installed")
        if case .file(let url) = question.source { Self.removeIfInbox(url) }
    }

    /// The question's alert closed: the question leaves the screen, which
    /// its buttons answer.
    func closeInstallQuestion() {
        if let asked = installQuestions.asked { installQuestions.close(asked) }
    }

    /// Installs a game from the player's games folders, read where it sits:
    /// each file is unpacked as it arrives, so that the iPhone needs room for
    /// the game only, not for its IPA too. A connection that drops on the
    /// way, or stops answering, is made again, and the install reads on
    /// from where it stopped (CartoucheResumingSource). A game in several
    /// folders comes from the next copy when the server of the one offered
    /// does not answer, as a NAS away from home (CartoucheGameCopies).
    /// ASKED, as above; CHOSEN, as for an IPA (CartoucheGameInstallFile.swift).
    func install(stored offered: CartoucheStoredGame, gameFiles chosen: URL? = nil, asked: Bool = false) {
        let storedGames = CartoucheStoredGames.shared
        guard work == nil, let first = storedGames.server(of: offered),
              startsNow(CartoucheInstallQuestion(source: .stored(offered)), converted: offered.convertedBC,
                        titleId: offered.titleId, answered: asked) else { return }
        // The copies to try, the one offered first, each with its server.
        let copies: [(game: CartoucheStoredGame, server: CartoucheStorageServer)] = storedGames.copies(of: offered)
            .compactMap { copy in storedGames.server(of: copy).map { (copy, $0) } }
        installing = (first.kind.rawValue, first.id)
        (cable, cableLate) = ([:], 0)
        let model = DataManager.shared.model
        facts = Self.storedFacts(offered, on: first)
        guard model.multiLCStatus != 2 else {
            fail(.install, CartoucheText.installFailed, message: "lc.appList.manageInPrimaryTip".loc, cause: .notPrimary)
            return
        }
        work = CartoucheGameWork(kind: .installing, name: offered.name, step: CartoucheText.installFromStorageStep(first.name),
                                 fraction: nil, stage: "reading", place: first.name, local: Self.isLocal(first))
        beginTransfer()
        let meter = CartoucheTransferMeter()
        transfer = Task {
            var file: CartoucheResumingSource?
            var image: CartoucheResumingSource?
            // The copy installed, and its server: the next one's when the
            // one offered is offline.
            var game = offered
            var server = first
            var step = CartoucheText.installFromStorageStep(server.name)
            do {
                var opened: CartoucheResumingSource?
                for (index, copy) in copies.enumerated() {
                    do {
                        opened = try await Self.openStored(copy.game.path, on: copy.server)
                    } catch is CartoucheStorageOffline where index < copies.count - 1 && !stopped {
                        // Its server does not answer from here: the next
                        // copy's may.
                        CartoucheReports.note("Install: " + CartoucheReports.place(.games, on: copy.server)
                                              + " is offline, trying the game's next copy")
                        continue
                    }
                    if copy.game != game {
                        game = copy.game
                        server = copy.server
                        step = CartoucheText.installFromStorageStep(server.name)
                        facts = Self.storedFacts(game, on: server)
                            + [.init("Copy", "the copy offered was offline, this one is the next", own: true)]
                        work?.step = step
                        work?.place = server.name
                        work?.local = Self.isLocal(server)
                        installing = (server.kind.rawValue, server.id)
                    }
                    break
                }
                guard let source = opened else { throw CancellationError() }
                file = source
                // How fast it comes, and, from the Mac, how: the install's
                // screen shows them (CartoucheTransferSpeed.swift).
                source.onRead = { meter.add($0) }
                work?.way = Self.way(to: server)
                if work?.way == .relayed {
                    facts.append(.init("Through", "the Mac, by cable: it reads the game on its Ethernet", own: true))
                }
                measure(meter, from: server)
                let serverName = server.name
                let readingStep = step
                source.onRetry = { @Sendable _, _ in
                    // The minutes the connection takes to come back are not
                    // its speed.
                    meter.pause()
                    Task { @MainActor in
                        CartoucheGameActions.shared.work?.step = CartoucheText.installFromStorageRetry(serverName)
                        CartoucheGameActions.shared.work?.stage = "reconnecting"
                    }
                }
                source.onResumed = { @Sendable in
                    Task { @MainActor in
                        CartoucheGameActions.shared.work?.step = readingStep
                        CartoucheGameActions.shared.work?.stage = "reading"
                    }
                }
                let entries = CartouchePipelineArchive.entries(try await CartoucheZip.entries(of: source),
                                                               for: CartoucheDevice.gpuArchitecture)
                // An IPA built without its game files: their image comes from
                // the games folder too, unless the installed copy of the game
                // holds it already.
                let copy = game
                let copyServer = server
                let gameFiles = try await planGameFiles(ofIPA: source, entries: entries, model: model, chosen: chosen, for: .stored(offered)) { needed in
                    // The image the last read of the games folder found for
                    // it, else one put beside it since.
                    var path = copy.gameFilesPath
                    if path == nil { path = await Self.storedImage(beside: copy.path, size: needed.size, on: copyServer) }
                    guard let path else { return nil }
                    let opened = try await Self.openStored(path, on: copyServer)
                    image = opened
                    return opened
                }
                image?.onRetry = source.onRetry
                image?.onRead = source.onRead
                image?.onResumed = { @Sendable in
                    Task { @MainActor in
                        CartoucheGameActions.shared.work?.step = CartoucheText.installGameFiles
                        CartoucheGameActions.shared.work?.stage = "gameFiles"
                    }
                }
                let room = CartoucheInstallRoom(for: entries, gameFiles: gameFiles.copiedSize)
                try await check(room)
                work?.fraction = 0
                work?.stage = "unpacking"
                let builtAt = CartoucheBuildTime(of: CartoucheStoredGames.infoPlistEntry(in: entries))
                let (app, signing) = try await installUnpacked(into: model, builtAt: builtAt, room: room,
                                                               keeping: gameFiles.kept) { folder, whole in
                    // The IPA's part of the progress, and the image's.
                    let (progress, copying) = Self.split(whole, ipa: CartoucheZip.unpackedSize(of: entries),
                                                         gameFiles: gameFiles.copiedSize)
                    try await CartoucheZip.extract(source, entries: entries, into: folder, progress: progress,
                                                   patience: CartoucheInstallRoom.patience)
                    if let copied = gameFiles.copied, let copying {
                        // The IPA is read: its connection goes before the
                        // image's work, and the image is measured anew.
                        meter.pause()
                        await source.close()
                        try await copyGameFiles(copied, into: folder, progress: copying)
                    }
                }
                await fetchSaves(of: app)
                finishInstall(app, signing: signing, from: server.kind.rawValue, link: Self.link(to: server))
            } catch let lost as CartoucheResumingSource.Lost where !stopped {
                facts.append(.init("Connection", "lost after \(lost.attempts) failed attempts, "
                                       + "the file opened again \(file?.reopened ?? 0) times before"))
                fail(.install, CartoucheText.installFailed,
                     message: CartoucheText.installFromStorageLost(server.name, lost.localizedDescription), error: lost.last)
            } catch let offline as CartoucheStorageOffline where !stopped {
                tellOffline(offline)
            } catch {
                if stopped {
                    tellStopped()
                } else {
                    if let reopened = file?.reopened, reopened > 0 {
                        facts.append(.init("Connection", "the file opened again \(reopened) times"))
                    }
                    fail(.install, CartoucheText.installFailed, error: error)
                }
            }
            endTransfer()
            // Last: a server that stopped answering keeps a goodbye waiting
            // a few seconds (CartoucheSMB.disconnect).
            await file?.close()
            await image?.close()
        }
    }

    /// What a report says of an IPA of the games folders: its name, its
    /// size, the kind of server it is on, and its build.
    private static func storedFacts(_ game: CartoucheStoredGame, on server: CartoucheStorageServer) -> [CartoucheReport.Fact] {
        [.init("IPA", game.fileName), .init("IPA size", CartoucheReport.bytes(Int64(clamping: game.size))),
         .init("From", CartoucheReports.place(.games, on: server), own: true)] + buildFacts(game.build)
    }

    /// The file at PATH of the games folder on SERVER, for the install under
    /// way (CartoucheMacStorage.openForInstall).
    nonisolated private static func openStored(_ path: String,
                                               on server: CartoucheStorageServer) async throws -> CartoucheResumingSource {
        try await CartoucheMacStorage.openForInstall(path, on: server) { missed, moved in
            CartoucheGameActions.shared.noteCable(of: server.id, missed: missed, moved: moved)
        }
    }

    /// The install's game comes from the Mac of SERVER through the cable, or
    /// not and why, MISSED; or it MOVED there from the network, a NAS's too:
    /// for the journal, a report and the measurements.
    private func noteCable(of server: UUID, missed: CartoucheCableMiss?, moved: Bool) {
        if moved {
            cableLate += 1
            facts.append(.init("Through", "the cable, which came once the install had begun", own: true))
        }
        cable[server] = CartoucheCableListener.noteInstall(missed: missed, moved: moved, late: cableLate)
    }

    /// An image of game files of SIZE in the folder of the IPA at PATH on
    /// SERVER, as the games folder pairs them (CartoucheRomfs.pair).
    nonisolated private static func storedImage(beside path: String, size: UInt64,
                                                on server: CartoucheStorageServer) async -> String? {
        let current = await MainActor.run { CartoucheStorageSettings.shared.server(server.id) } ?? server
        guard let remote = try? await CartoucheStorage.connect(current) else { return nil }
        let folder = CartoucheStoragePath.parent(path)
        let items = (try? await remote.list(folder)) ?? []
        await remote.disconnect()
        let images = items.filter { !$0.isFolder && CartoucheRomfs.isImageName($0.name) }.map { item in
            CartoucheRomfsImage(path: CartoucheStoragePath.join(folder, item.name), folder: folder, size: item.size)
        }
        let need = CartoucheRomfsNeed(path: path, folder: folder, size: size)
        return CartoucheRomfs.pair([need], with: images).taken[path]?.path
    }

    /// Leaves MODEL's games out of the iPhone's backups, as each install
    /// does, as Cartouche starts: those a Cartouche installed before it
    /// marked them, and any folder made again since (CartoucheBackup).
    /// Cartouche's own folder of games whole; in the app group's, which
    /// another LiveContainer of the player's may share, only the games
    /// Cartouche lists. Off the main thread; returns what it could not mark.
    @discardableResult
    static func leaveGamesOutOfBackups(of model: SharedModel) async -> [URL] {
        let bundles = (model.apps + model.hiddenApps).compactMap { $0.appInfo.bundlePath() }
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
        let folder = LCPath.bundlePath
        return await Task.detached(priority: .utility) {
            CartoucheBackup.leaveOut([folder] + bundles)
        }.value
    }

    /// An install or a copy is on its way: iOS goes on with it once the
    /// player leaves Cartouche, for half a minute or, from iOS 26, until it
    /// is over, with how far it has gone on the Lock Screen and in the
    /// Dynamic Island (CartoucheContinuedWork).
    func beginTransfer() {
        stopped = false
        stoppedFromCard = false
        // A large game takes minutes: the iPhone must not lock meanwhile
        // while Cartouche is in front, which would pause it.
        UIApplication.shared.isIdleTimerDisabled = true
        beginBackground()
        guard let work else { return }
        CartoucheContinuedWork.shared.begin(work, outside: { outside in
            CartoucheGameActions.shared.work?.outside = outside
        }, stop: {
            CartoucheGameActions.shared.stopFromOutside()
        })
    }

    /// The install or the copy is over, whether it went through or not.
    func endTransfer() {
        progressObservation = nil
        measuring?.cancel()
        measuring = nil
        meter = nil
        transfer = nil
        UIApplication.shared.isIdleTimerDisabled = false
        CartoucheContinuedWork.shared.end(success: !workFailed)
        endBackground()
        work = nil
    }

    /// The half-minute iOS gives a step on its way when the player leaves
    /// Cartouche, so that a short absence does not pause it.
    private func beginBackground() {
        guard background == .invalid else { return }
        background = UIApplication.shared.beginBackgroundTask(withName: "Cartouche game") {
            // iOS calls this on the main thread, as the time runs out, and
            // stops Cartouche unless the task ends before it returns.
            MainActor.assumeIsolated { CartoucheGameActions.shared.endBackground() }
        }
    }

    private func endBackground() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }

    /// Where the game installed last came from, for its measurement
    /// (game.installed's `from`): "file", a file on this iPhone; the kind of
    /// storage its games folder is on, such as "smb"; or "cloud", Cartouche
    /// Cloud. Never more of it.
    private(set) var installedFrom: String?
    /// How the iPhone reached the Mac the game installed last came from
    /// (game.installed's `link`): through the cable, the tailnet or the
    /// network (CartoucheMacLink); "relay" for a game of a NAS the Mac read
    /// and passed on through the cable; nil for another place.
    private(set) var installedLink: String?
    /// How fast the game installed last came, in megabytes a second
    /// (game.installed's `speed`); nil from a file on this iPhone.
    private(set) var installedSpeed: Double?
    /// The band of the Mac's Wi-Fi the game installed last came over
    /// (game.installed's `macBand`): "2.4", "5" or "6"; nil otherwise.
    private(set) var installedMacBand: String?
    /// What the measurements say of the cable for the game installed last;
    /// empty for one that came neither from the player's Mac nor, a NAS's,
    /// went over to its cable.
    private(set) var installedCable: [String: CartoucheTelemetryValue] = [:]
    /// Where the install under way comes from, as installedFrom says it,
    /// and its server, for the measurements of an install that fails.
    var installing: (from: String, server: UUID?)?
    /// What they say of the cable for that install, by the server its game
    /// comes from (CartoucheCableListener.noteInstall).
    private var cable: [UUID: [String: CartoucheTelemetryValue]] = [:]
    /// How many times that install moved to the cable, from the network.
    private var cableLate = 0

    func finishInstall(_ app: LCAppModel, signing: CartoucheSigningError?, from: String, link: String? = nil) {
        installedFrom = from
        installedLink = link
        installedCable = installing?.server.flatMap { cable[$0] } ?? [:]
        installedSpeed = measuredSpeed
        installedMacBand = Self.macBand(of: work?.way)
        installed = app
        if let signing {
            // Installed, but not signed whole: the game may not start. The
            // player reads why, the report has LiveContainer's words, and
            // the measurements the reason (CartoucheGameSigning).
            failSigning(.install, signing, app: app)
        } else if CartoucheCatalog.shared.entries(for: [app]).owned.isEmpty {
            // The console shows games only: the System page lists the
            // others (docs/decisions/154.md).
            notice = CartoucheGameNotice(title: CartoucheText.installDone, message: CartoucheText.installNotAGame(app.displayName))
        }
    }

    /// Tells the player that LiveContainer did not sign APP whole, as it was
    /// installed or as it starts (ORIGIN): why, and what to do, with the
    /// report, and the button to sign it again and start it when that may
    /// help. The game is marked, for Play to sign it again whole. A
    /// certificate iOS refuses has Cartouche take the new one.
    private func failSigning(_ origin: CartoucheReport.Origin, _ signing: CartoucheSigningError, app: LCAppModel) {
        let reason = signing.failure.reason
        app.appInfo.cartoucheSigningFailure = reason.rawValue
        var title = origin == .install ? CartoucheText.installSignWarning : CartoucheText.notSignedTitle(app.displayName)
        var message: String
        switch reason {
        case .certificateRefused:
            // iOS refused the certificate LiveContainer signed the game
            // with: Cartouche has SideStore fetch the one that works.
            CartoucheSetup.shared.certificateRefusedAtStart()
            if origin == .start { title = CartoucheText.startFailed }
            message = CartoucheImportedSigning.isSelected ? CartoucheText.signingRefused
                : origin == .start ? CartoucheText.startCertificateRefused : CartoucheText.notSignedCertificateRefused
        case .noCertificate, .certificateUnreadable:
            message = CartoucheText.notSignedNoCertificate
        case .encrypted:
            message = CartoucheText.notSignedEncrypted
        case .executableUnreadable, .infoPlistMissing:
            message = CartoucheText.notSignedDamaged
        case .filesNotSigned, .notMachO, .signerMissing, .interrupted, .other:
            message = CartoucheText.notSignedFiles
        }
        if reason.signingAgainHelps {
            message += " " + (origin == .install ? CartoucheText.notSignedAtInstall : CartoucheText.notSignedAtStart)
        } else if reason == .certificateRefused, origin == .install, !CartoucheImportedSigning.isSelected {
            message += " " + CartoucheText.notSignedAtInstall
        }
        facts.append(.init("LiveContainer said", signing.message))
        fail(origin, title, message: message, cause: reason.cause, details: signing.failure.details,
             signAgain: reason.signingAgainHelps ? app.appInfo.bundleIdentifier() : nil)
    }

    /// LiveContainer's signing failed as it said in ERROR, its words or one
    /// of its keys in the player's language: nil for another error.
    private static func signingError(_ error: Error, of app: LCAppModel) -> CartoucheSigningError? {
        if let signing = error as? CartoucheSigningError { return signing }
        let said = error.localizedDescription
        let executable = app.appInfo.bundlePath().flatMap {
            NSDictionary(contentsOfFile: ($0 as NSString).appendingPathComponent("Info.plist"))?["CFBundleExecutable"] as? String
        }
        let failure = CartoucheGameSigning.failure(said, executable: executable, localized: { $0.loc })
        return failure.reason == .other ? nil : CartoucheSigningError(said, failure: failure)
    }

    /// The folder an install unpacks into, its own, apart from the one the
    /// Apps tab unpacks into.
    nonisolated static var unpackingFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("CartoucheInstall", isDirectory: true)
    }

    /// What an install left there as Cartouche was closed in its midst, up
    /// to a whole game, goes once as Cartouche opens. It stayed until the
    /// next install, which found that much less room.
    nonisolated static let leftoverGone = removeLeftover()

    /// Removes it off the main thread.
    nonisolated static func removeLeftover() -> Task<Void, Never> {
        Task.detached(priority: .utility) {
            try? FileManager.default.removeItem(at: unpackingFolder)
        }
    }

    /// Goes on only if this iPhone has ROOM for an install.
    func check(_ room: CartoucheInstallRoom) async throws {
        await Self.leftoverGone.value
        guard let free = await Self.freeSpace(), free < room.needed else { return }
        try Task.checkCancellation()
        facts.append(.init("Needed", CartoucheReport.bytes(room.needed)))
        throw room.shortage(free: free)
    }

    /// Unpacks an IPA with UNPACK, which takes ROOM, into a folder of
    /// Cartouche's, then installs the app it holds, and notes which build of
    /// the game it is, BUILTAT being when the IPA was built
    /// (CartoucheInstalledBuilds). KEEPING: the image of the game's files in
    /// the installed copy's app, which goes over to the new one.
    func installUnpacked(into model: SharedModel, builtAt: CartoucheBuildTime, room: CartoucheInstallRoom, keeping kept: URL? = nil,
                         unpack: (URL, Progress) async throws -> Void) async throws -> (LCAppModel, CartoucheSigningError?) {
        let fileManager = FileManager.default
        let progress = Progress.discreteProgress(totalUnitCount: 100)
        let relay = CartoucheProgressRelay()
        // Called on the thread that unpacks or signs.
        progressObservation = progress.observe(\.fractionCompleted) { @Sendable progress, _ in
            let fraction = progress.fractionCompleted
            guard relay.changed(fraction) else { return }
            Task { @MainActor in
                CartoucheGameActions.shared.work?.fraction = fraction
            }
        }

        let folder = Self.unpackingFolder
        try? fileManager.removeItem(at: folder)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: folder) }

        let unpacking = Progress.discreteProgress(totalUnitCount: 100)
        progress.addChild(unpacking, withPendingUnitCount: 80)
        do {
            try await unpack(folder, unpacking)
        } catch where CartouchePatientFile.isDiskFull(error) {
            // iOS counted as free what it could purge, and did not purge it.
            facts.append(.init("Needed", CartoucheReport.bytes(room.needed)))
            throw room.shortage(written: unpacking.fractionCompleted, underlying: error)
        }
        // Stopped as its last block was written: nothing goes in place.
        try Task.checkCancellation()
        let payload = folder.appendingPathComponent("Payload", isDirectory: true)
        // An IPA holds its app in Payload: a zip without that folder holds
        // no app either, rather than a folder iOS says it cannot find.
        guard let bundleName = (try? fileManager.contentsOfDirectory(atPath: payload.path))?.first(where: { $0.hasSuffix(".app") }) else {
            throw CartoucheInstallError(.noAppBundle)
        }
        let unpacked = payload.appendingPathComponent(bundleName)
        // LCAppInfo reads an Info.plist it cannot read as an empty one, and
        // calls its app "Unknown": the app's own must give its identifier.
        guard let plist = NSDictionary(contentsOf: unpacked.appendingPathComponent("Info.plist")),
              (plist["CFBundleIdentifier"] as? String)?.isEmpty == false,
              let newInfo = LCAppInfo(bundlePath: unpacked.path), let bundleId = newInfo.bundleIdentifier() else {
            throw CartoucheInstallError(.infoPlistUnreadable)
        }
        work?.name = newInfo.displayName() ?? work?.name ?? ""

        // The same game installed already: this copy takes its place.
        let previous = model.apps.first { $0.appInfo.bundleIdentifier() == bundleId }
        if let previous, previous === running?.app {
            throw CartoucheInstallError(.gameRunning, message: CartoucheText.quitFirst(previous.displayName))
        }
        // Its settings, and the folder its saves are in, stand in the app
        // itself (LCAppInfo.plist): written before it takes its place, or a
        // Cartouche that ended while it signs the game would open again on
        // a game without its saves. Marked as not signed whole, until it is.
        if let previous {
            Self.carry(previous.appInfo, to: newInfo)
        } else {
            newInfo.spoofSDKVersion = true
            // The saves an uninstalled copy of this game left.
            if let left = Self.leftData(of: bundleId, model: model) {
                newInfo.containers = [left]
                newInfo.dataUUID = left.folderName
            }
        }
        newInfo.installationDate = Date.now
        newInfo.cartoucheSigningFailure = CartoucheGameSigning.Reason.interrupted.rawValue
        // Moved, not copied: the image is as large as the game, and the
        // installed copy goes next.
        if let kept {
            try CartoucheRomfs.keep(kept, in: unpacked)
        }
        var relativePath = "\(bundleId.sanitizeNonACSII()).app"
        var destination = LCPath.bundlePath.appendingPathComponent(relativePath)
        var takesPlace = false
        if let previous, let previousPath = previous.appInfo.relativeBundlePath {
            relativePath = previousPath
            destination = (previous.uiIsShared ? LCPath.lcGroupBundlePath : LCPath.bundlePath).appendingPathComponent(relativePath)
            takesPlace = fileManager.fileExists(atPath: destination.path)
        } else if fileManager.fileExists(atPath: destination.path)
                    || model.hiddenApps.contains(where: { $0.appInfo.bundleIdentifier() == bundleId }) {
            // A folder of that name that no app of the list uses, or a
            // hidden copy: a folder of its own, as the Apps tab makes.
            relativePath = "\(bundleId)_\(Int(CFAbsoluteTimeGetCurrent())).app"
            destination = LCPath.bundlePath.appendingPathComponent(relativePath)
        }
        if takesPlace, renamex_np(unpacked.path, destination.path, UInt32(RENAME_SWAP)) == 0 {
            // In one go, and the former copy goes: the signer needs its room.
            try? fileManager.removeItem(at: unpacked)
        } else {
            if takesPlace { try fileManager.removeItem(at: destination) }
            try fileManager.moveItem(at: unpacked, to: destination)
        }
        // Out of the iPhone's backups, iCloud's among them: it installs
        // again from the player's storage (CartoucheBackup). Its saves, in
        // its data folder, stay in them.
        CartoucheBackup.leaveOut([LCPath.bundlePath, destination])
        guard let info = LCAppInfo(bundlePath: destination.path) else {
            throw CartoucheInstallError(.appUnreadable)
        }
        info.relativeBundlePath = relativePath
        info.isShared = previous?.appInfo.isShared ?? false

        work?.step = CartoucheText.installSigning
        work?.stage = "signing"
        if previous?.uiDontSign ?? false || LCUtils.appGroupUserDefault.bool(forKey: "LCDontSignApp") {
            info.dontSign = true
        }
        var signError: String?
        var signSuccess = false
        await withUnsafeContinuation { (continuation: UnsafeContinuation<Void, Never>) in
            info.patchExecAndSignIfNeed(completionHandler: { success, error in
                signError = error
                signSuccess = success
                continuation.resume()
            }, progressHandler: { signProgress in
                if let signProgress {
                    progress.addChild(signProgress, withPendingUnitCount: 20)
                }
            }, forceSign: false)
        }
        // Installed even if signing failed, as the Apps tab leaves it, but
        // marked: Play signs it again, whole, before it starts it.
        var signing: CartoucheSigningError?
        if let signError {
            let said = signSuccess ? "\("lc.appList.signSuccessWithError".loc)\n\n\(signError.loc)" : signError.loc
            signing = CartoucheSigningError(said, failure: CartoucheGameSigning.failure(
                signError, signed: signSuccess, executable: plist["CFBundleExecutable"] as? String, localized: { $0.loc }))
        }
        info.cartoucheSigningFailure = signing?.failure.reason.rawValue

        // No delegate: Play gives runApp Cartouche's own while the game starts.
        let app = LCAppModel(appInfo: info)
        var build = CartoucheInstalledBuilds.installedBuild(of: app)
        build.built = builtAt
        CartoucheInstalledBuilds.shared.record(build, bundleId: bundleId)
        if let previous {
            model.apps.removeAll { $0 == previous }
        } else if let schemes = info.urlSchemes(), schemes.count > 0 {
            UserDefaults.lcShared().mutableArrayValue(forKey: "LCGuestURLSchemes").addObjects(from: schemes as! [Any])
        }
        model.apps.append(app)
        return (app, signing)
    }

    /// The settings of the copy an IPA replaces, as the Apps tab carries
    /// them over.
    private static func carry(_ old: LCAppInfo, to info: LCAppInfo) {
        info.autoSaveDisabled = true
        info.isLocked = old.isLocked
        info.isHidden = old.isHidden
        info.isJITNeeded = old.isJITNeeded
        info.spoofSDKVersion = old.spoofSDKVersion
        info.doSymlinkInbox = old.doSymlinkInbox
        info.containerInfo = old.containerInfo
        info.tweakFolder = old.tweakFolder
        info.selectedLanguage = old.selectedLanguage
        info.dataUUID = old.dataUUID
        info.orientationLock = old.orientationLock
        info.dontInjectTweakLoader = old.dontInjectTweakLoader
        info.hideLiveContainer = old.hideLiveContainer
        info.dontLoadTweakLoader = old.dontLoadTweakLoader
        info.doUseLCBundleId = old.doUseLCBundleId
        info.fixFilePickerNew = old.fixFilePickerNew
        info.fixLocalNotification = old.fixLocalNotification
        info.lastLaunched = old.lastLaunched
        info.jitLaunchScriptJs = old.jitLaunchScriptJs
        info.multitaskSpecified = old.multitaskSpecified
        info.classicMode = old.classicMode
        info.autoSaveDisabled = false
        info.save()
    }

    /// The data folder an uninstalled copy of the game left: the newest one
    /// made for this bundle ID that no installed app uses.
    static func leftData(of bundleId: String, model: SharedModel) -> LCContainer? {
        let used = Set((model.apps + model.hiddenApps).flatMap { $0.uiContainers.map(\.folderName) })
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isDirectoryKey]
        guard let folders = try? FileManager.default.contentsOfDirectory(at: LCPath.dataPath, includingPropertiesForKeys: keys,
                                                                       options: .skipsHiddenFiles) else { return nil }
        var found: (folder: String, name: String, date: Date)?
        for folder in folders where !used.contains(folder.lastPathComponent) {
            guard let plist = NSDictionary(contentsOf: folder.appendingPathComponent("LCContainerInfo.plist")) as? [String: Any],
                  plist["appIdentifier"] as? String == bundleId else { continue }
            let date = (try? folder.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
            if found == nil || date > found!.date {
                found = (folder.lastPathComponent, plist["name"] as? String ?? folder.lastPathComponent, date)
            }
        }
        guard let found else { return nil }
        return LCContainer(folderName: found.folder, name: found.name, isShared: false)
    }

    /// The room this iPhone has for a game, off the main thread: iOS counts
    /// what it could free for it, which takes it a moment. Read again for
    /// each install: LCPath.docPath itself keeps what it read, and said the
    /// room of the install before, when the player had freed some since
    /// (CartoucheFreeSpace).
    nonisolated static func freeSpace() async -> Int64? {
        CartoucheFreeSpace.forImportantUsage(at: LCPath.docPath)
    }

    // MARK: Play

    /// Starts the game, signed for this iPhone first if it needs to be,
    /// behind the console or in Cartouche's place. With showingSettings,
    /// nxnative shows its settings screen before the game. The game that
    /// runs behind the console comes back to the screen instead; another
    /// game takes its place once the player has said so. An app that is
    /// not an nxnative game, which the System page opens, starts here too,
    /// always in Cartouche's place (startsBehindConsole).
    func play(_ app: LCAppModel, showingSettings: Bool = false) {
        if let running {
            if running.app === app && !showingSettings {
                resumeRunningGame()
            } else {
                switching = CartoucheGameSwitch(running: running, next: app, showingSettings: showingSettings)
            }
            return
        }
        guard work == nil, !app.isAppRunning else { return }
        facts = Self.buildFacts(CartoucheInstalledBuilds.shared.build(of: app))
            + [.init("nxnative's settings screen", showingSettings ? "shown" : "skipped")]
        let isGame = CartoucheCatalog.shared.gameTitle(of: app) != nil
        guard isStillThere(app, orElse: isGame ? CartoucheText.startFailed : CartoucheText.openFailed) else { return }
        let soon = showingSettings ? CartoucheText.startSettings : isGame ? CartoucheText.startSoon : CartoucheText.openSoon
        work = CartoucheGameWork(kind: .starting, name: app.displayName, step: soon, fraction: nil, stage: "preparing")
        signing = app.$signProgress
            .combineLatest(app.$isSigningInProgress)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                let (fraction, inProgress) = value
                guard inProgress else { return }
                self?.work?.step = CartoucheText.installSigning
                self?.work?.stage = "signing"
                self?.work?.fraction = fraction
            }
        Task {
            if isGame, await checkRoom(of: app, showingSettings: showingSettings) {
                signing = nil
                work = nil
                return
            }
            let delegate = app.delegate
            do {
                // Starting the game closes Cartouche: the syncs of saves
                // under way finish first, then the newest saves come, as
                // when another iPhone played the game since.
                let backups = CartoucheSaveBackups.shared
                if backups.isSyncing {
                    work?.step = CartoucheText.savesFinishing
                    work?.stage = "savesFinishing"
                }
                await backups.finish()
                await fetchSaves(of: app)
                // A game LiveContainer did not sign whole, as it was
                // installed or as it started, is signed again, whole, first.
                if app.appInfo.cartoucheSigningFailure != nil {
                    await signWhole(app)
                }
                work?.step = soon
                work?.stage = "starting"
                try await Self.prepareStart(of: app, showingSettings: showingSettings)
                if #available(iOS 18.0, *), try await startBehindConsole(app, showingSettings: showingSettings) {
                    signing = nil
                    work = nil
                    return
                }
                // The questions runApp may ask come to Cartouche.
                app.delegate = self
                if let container = Self.dataFolder(of: app) {
                    if isGame { CartoucheInPlaceStart(dataFolder: container.folderName).write() }
                    NotificationCenter.default.post(name: .cartoucheGameStarts, object: app, userInfo: [
                        "dataFolder": container.folderName, "started": Date(), "behind": false,
                    ])
                }
                // Its Home button there says, as it fades away for the first
                // time, how to bring it back (CartoucheHomeInPlace).
                if isGame { UserDefaults.standard.set(true, forKey: CartoucheHomeInPlace.fadesToldKey) }
                try await app.runApp(multitask: false, forceJIT: false)
            } catch {
                _ = CartoucheInPlaceStart.take()
                // LiveContainer's signing, which the start runs first, says
                // why it failed in its own words.
                if let signing = Self.signingError(error, of: app) {
                    failSigning(.start, signing, app: app)
                } else {
                    fail(.start, isGame ? CartoucheText.startFailed : CartoucheText.openFailed, error: error)
                }
            }
            // Still here: the game did not start.
            app.delegate = delegate
            signing = nil
            work = nil
        }
    }

    /// Signs APP again, whole, once, as LiveContainer's own Force Re-sign
    /// does: a game it did not sign whole, as it was installed or as it
    /// started, or that the player asked to sign again. Its mark goes
    /// either way, so that a game that does not sign whole is not signed
    /// again at each start for nothing. The start goes on as before:
    /// LiveContainer starts a game whose executable iOS accepts, signs it
    /// otherwise, and says why if it cannot; the journal has the reason.
    private func signWhole(_ app: LCAppModel) async {
        work?.step = CartoucheText.installSigning
        work?.stage = "signing"
        let mark = app.appInfo.cartoucheSigningFailure ?? ""
        app.appInfo.cartoucheSigningFailure = nil
        do {
            try await app.signApp(force: true)
            CartoucheReports.note(app.displayName + ": signed again whole (" + mark + ")")
        } catch {
            let failure = Self.signingError(error, of: app)?.failure ?? CartoucheGameSigning.Failure(reason: .other)
            let why = CartoucheFailure(failure.reason.cause, details: failure.details).summary
            CartoucheReports.note(app.displayName + ": not signed again whole (" + mark + "): " + why)
        }
    }

    /// The player asked, from a notice, to sign a game again and start it:
    /// signed again whole, even without a mark, since they asked.
    func signAgain(_ bundleId: String) {
        notice = nil
        guard let app = DataManager.shared.model.apps.first(where: { $0.appInfo.bundleIdentifier() == bundleId }) else { return }
        if app.appInfo.cartoucheSigningFailure == nil {
            app.appInfo.cartoucheSigningFailure = "asked"
        }
        play(app)
    }

    /// Starts the game behind the console, if it plays there: true once it
    /// runs. False when it starts in Cartouche's place instead, as before:
    /// the player turned it off, the game needs more memory than it gets
    /// there, or it did not start there.
    @available(iOS 18.0, *)
    private func startBehindConsole(_ app: LCAppModel, showingSettings: Bool) async throws -> Bool {
        guard startsBehindConsole(app), let bundle = app.appInfo.relativeBundlePath,
              let container = Self.dataFolder(of: app) else { return false }
        // What runApp does first: it signs the game and its tweaks.
        try await app.signApp(force: false)
        let started = Date()
        running = CartoucheRunningGame(app: app, dataFolder: container.folderName, started: started, isInFront: true)
        runningShowsSettings = showingSettings
        NotificationCenter.default.post(name: .cartoucheGameStarts, object: app, userInfo: [
            "dataFolder": container.folderName, "started": started, "behind": true,
        ])
        do {
            try await CartoucheGameHost.shared.start(app, bundle: bundle, dataFolder: container.folderName,
                                                     rotation: Self.rotation(of: app, container: container))
        } catch {
            running = nil
            NSLog("[Cartouche] %@ did not start behind the console, it starts in Cartouche's place: %@",
                  app.displayName, String(describing: error))
            return false
        }
        app.appInfo.lastLaunched = Date()
        // Cartouche runs beside the game: the saves it makes go as it makes
        // them.
        if let target = saves(of: app) {
            CartoucheSaveBackups.shared.watch(target)
        }
        return true
    }

    /// An app that is not an nxnative game starts in Cartouche's place, as
    /// LiveContainer's Apps tab started it: the console, which shows games
    /// only, would have no card of it to resume or quit it from.
    @available(iOS 18.0, *)
    private func startsBehindConsole(_ app: LCAppModel) -> Bool {
        let keeping = CartoucheGameKeeping.shared
        let info = app.appInfo
        guard CartoucheCatalog.shared.gameTitle(of: app) != nil,
              keeping.keepsConsoleOpen, CartoucheGameKeeping.isAvailable,
              // LiveContainer runs these only in its own place.
              info.defaultClassicMode == 0, !info.isJITNeeded, !info.is32bit else { return false }
        // Unless it needs more memory than it has there, and Cartouche's
        // place has more, or hears the player, which its sheet says.
        let needs = sheetNeeds(of: app)
        return keeping.whyInPlace(bundleId: info.bundleIdentifier(), needsIML: needs.iml, peakMiB: needs.peakMiB,
                                  ownLimitMiB: keeping.measuredOwn(CartoucheMemoryReading.now()),
                                  hearsPlayer: hearsPlayer(app)) == nil
    }

    /// What the game's sheet says it needs: Increased Memory Limit, and its
    /// peak; nothing for a game without a sheet.
    private func sheetNeeds(of app: LCAppModel) -> (iml: Bool, peakMiB: Int?) {
        let sheet = CartoucheCatalog.shared.entries(for: [app]).owned.first?.sheet
        return (sheet?.requirements.increasedMemoryLimit ?? false, sheet?.peakMemoryMiB)
    }

    // MARK: The game behind the console

    /// The game behind the console, on screen again, where it was.
    func resumeRunningGame() {
        if #available(iOS 18.0, *) {
            CartoucheGameHost.shared.showGame()
        }
    }

    /// The console over the running game, which pauses, as the Home button
    /// brings it: Siri or a shortcut asked for another game, and the
    /// console asks whether to quit this one.
    func showConsole() {
        if #available(iOS 18.0, *) {
            CartoucheGameHost.shared.showConsole()
        }
    }

    /// The console asks whether to quit the running game.
    func askToQuit() {
        quitQuestion = running
    }

    /// Quits the running game, which saves first if it is one of those that
    /// keep progress in memory until then (CartoucheGameHost.quit), unless
    /// it has just started (JUSTSTARTED).
    func quitRunningGame(justStarted: Bool = false) {
        quitQuestion = nil
        if #available(iOS 18.0, *) {
            CartoucheGameHost.shared.quit(asking: !justStarted)
        }
    }

    /// The player said so: the running game quits, and the other starts
    /// once it has.
    func confirmSwitch(_ change: CartoucheGameSwitch) {
        switching = nil
        pendingStart = (change.next, change.showingSettings)
        quitRunningGame()
    }

    /// The running game went behind the console, paused, or came back;
    /// FORCONTROLLER, it paused as it lost its last controller, which the
    /// console says (CartoucheControllerPause).
    func gameDidMove(inFront: Bool, forController: Bool = false) {
        guard let current = running else { return }
        running?.isInFront = inFront
        running?.pausedForController = !inFront && forController
        if !inFront {
            NotificationCenter.default.post(name: .cartoucheGameDidPause, object: current.app)
        }
    }

    /// The first reading of the running game's memory: the limit iOS set
    /// behind the console, and whether the game's process has Increased
    /// Memory Limit. A game that needs more starts again in Cartouche's
    /// place at once, before the player is into it, when that place has
    /// more: from then on, for its own needs; for the capability missing
    /// there, with every game whose peak does not fit there
    /// (CartoucheGamePlace.afterMeasure).
    func gameMeasured(_ app: LCAppModel, reading: CartoucheGameMemoryReading) {
        let keeping = CartoucheGameKeeping.shared
        keeping.measured(reading)
        guard running?.app === app, pendingStart == nil, let bundleId = app.appInfo.bundleIdentifier() else { return }
        let needs = sheetNeeds(of: app)
        let after = CartoucheGamePlace.afterMeasure(limitMiB: reading.limitMiB, needsIML: needs.iml, peakMiB: needs.peakMiB,
                                                    behindLacksIML: keeping.behindLacksIML,
                                                    ownMiB: keeping.measuredOwn(CartoucheMemoryReading.now()))
        guard case .startsAgainInPlace(let fromNowOn) = after else { return }
        NSLog("[Cartouche] %@ needs more memory than the %lld MiB it has behind the console%@: it starts in Cartouche's place",
              app.displayName, reading.limitMiB, keeping.behindLacksIML ? ", without Increased Memory Limit" : "")
        if fromNowOn {
            keeping.startInPlace(bundleId: bundleId)
        }
        pendingStart = (app, runningShowsSettings)
        quitRunningGame(justStarted: true)
    }

    /// The running game has ended: the player quit it, or iOS stopped it,
    /// and then the console says so. A game iOS stopped close to its memory
    /// limit starts in Cartouche's place from then on, when that place has
    /// more; otherwise it stays behind the console, where it has as much.
    /// One that iOS stopped before its first measurement, on screen, its
    /// process without Increased Memory Limit, starts again in Cartouche's
    /// place at once, as gameMeasured would have started it: Donkey Kong
    /// Bananza lasted two seconds there (CartoucheGamePlace.afterStop).
    /// One that nxnative stopped for lack of room on the disk for its
    /// memory in files stays where it was, and the notice says so
    /// (stoppedForRoom). One that asked for its next program, as a
    /// collection's menu starts the game the player picked, starts again
    /// at once, without a word, and runs that program (handoff). One the
    /// player quit by its own button, such as nxnative's Quit Game, has
    /// quit as with the console's, and one that ended its own process close
    /// to its limit was not stopped by iOS either (CartoucheGameExit). One
    /// that crashed says so, with its report (crashNotice).
    func gameDidEnd(_ app: LCAppModel, quit byTheConsole: Bool, wasInFront: Bool, reading: CartoucheGameMemoryReading?,
                    error: Error? = nil) {
        guard let ended = running, ended.app === app else { return }
        running = nil
        quitQuestion = nil
        switching = nil
        let exit = byTheConsole ? nil : Self.exit(of: app, ended: ended)
        if exit == .player { CartoucheReports.note(app.displayName + ": the player quit it by its own button") }
        let quit = byTheConsole || exit == .player
        let keeping = CartoucheGameKeeping.shared
        // The last reading of a game that ended early is its only one.
        if let reading { keeping.measured(reading) }
        var info: [String: Any] = ["quit": quit, "dataFolder": ended.dataFolder, "started": ended.started]
        if let reading { info["reading"] = reading }
        NotificationCenter.default.post(name: .cartoucheGameDidEnd, object: app, userInfo: info)
        if !quit, let error {
            stoppedOnError(app, error: error, after: Date().timeIntervalSince(ended.started))
        } else if !quit, let stop = Self.roomStop(of: app, dataFolder: ended.dataFolder) {
            // nxnative stopped it for lack of room on the disk for its
            // memory in files: memory is not what it lacked, nothing to
            // start again elsewhere, and the player reads why.
            stoppedForRoom(app, stop)
        } else if !quit, work == nil, pendingStart == nil, let record = Self.handoff(of: app, ended: ended),
                  handoffStarts.allow(ended.dataFolder) {
            // An iPhone starts another program of the game only in a
            // process of its own: nxnative recorded it, and the game's next
            // start reads the record (CartoucheGameHandoff).
            CartoucheReports.note(app.displayName + ": asked for its next program (" + record.rawValue + "), starts again")
            pendingStart = (app, false)
        } else if !quit {
            let title = CartoucheText.gameStoppedTitle(app.displayName)
            let needs = sheetNeeds(of: app)
            let after = CartoucheGamePlace.afterStop(limitMiB: reading?.limitMiB,
                                                     nearLimit: exit == nil && (reading?.wasNearLimit ?? false),
                                                     wasInFront: wasInFront, startPending: pendingStart != nil,
                                                     needsIML: needs.iml, peakMiB: needs.peakMiB,
                                                     behindLacksIML: keeping.behindLacksIML,
                                                     ownMiB: keeping.measuredOwn(CartoucheMemoryReading.now()))
            let limit = CartoucheText.memoryAmount(mebibytes: reading?.limitMiB ?? 0)
            let stopped = CartoucheGameNotice(title: title, message: wasInFront || exit != nil
                ? CartoucheText.gameStopped : CartoucheText.gameStoppedPaused)
            switch after {
            case .startsAgainInPlace:
                NSLog("[Cartouche] %@ ended behind the console, with %lld MiB and without Increased Memory Limit: it starts again in Cartouche's place",
                      app.displayName, reading?.limitMiB ?? 0)
                pendingStart = (app, runningShowsSettings)
            case .staysBehind:
                notice = CartoucheGameNotice(title: title, message: CartoucheText.gameStoppedMemoryBehind(limit))
            case .startsInPlaceFromNowOn:
                if let bundleId = app.appInfo.bundleIdentifier() {
                    keeping.startInPlace(bundleId: bundleId)
                    notice = CartoucheGameNotice(title: title, message: CartoucheText.gameStoppedMemory(limit))
                } else {
                    notice = stopped
                }
            case .stopped:
                notice = crashNotice(of: app, dataFolder: ended.dataFolder, started: ended.started,
                                     after: Date().timeIntervalSince(ended.started), reading: reading) ?? stopped
            }
        }
        // The saves it made since they last went go now, in place of the
        // copy they went to while it played.
        if let target = saves(of: app) {
            CartoucheSaveBackups.shared.gameEnded(target)
        }
        if let next = pendingStart {
            pendingStart = nil
            // Once LiveContainer has let go of the game's data folder.
            Task { play(next.app, showingSettings: next.showingSettings) }
        }
    }

    /// nxnative's stop for lack of room that the log of the game's session
    /// in DATAFOLDER ends on, if it does (CartoucheGameRoom).
    private static func roomStop(of app: LCAppModel, dataFolder: String) -> CartoucheGameRoom.Stop? {
        guard let container = app.uiContainers.first(where: { $0.folderName == dataFolder }) else { return nil }
        return CartoucheGameRoom.stop(ofLog: container.containerURL.appendingPathComponent("Documents/log.txt"))
    }

    /// How the game's session that ENDED quit by itself, if it did
    /// (CartoucheGameExit).
    private static func exit(of app: LCAppModel, ended: CartoucheRunningGame) -> CartoucheGameExit? {
        guard let container = app.uiContainers.first(where: { $0.folderName == ended.dataFolder }) else { return nil }
        return CartoucheGameExit.of(home: container.containerURL, since: ended.started)
    }

    /// What the game's session that ENDED left in its data folder for the
    /// game's next start, if it asked for its next program
    /// (CartoucheGameHandoff).
    private static func handoff(of app: LCAppModel, ended: CartoucheRunningGame) -> CartoucheGameHandoff.Record? {
        guard let container = app.uiContainers.first(where: { $0.folderName == ended.dataFolder }) else { return nil }
        return CartoucheGameHandoff.record(inDocuments: container.containerURL.appendingPathComponent("Documents"),
                                           since: ended.started)
    }

    /// nxnative stopped the game: the room left on the iPhone for its
    /// memory in files ran out. The notice says what was free, and why what
    /// iOS counts as available did not help when it counts much more.
    func stoppedForRoom(_ app: LCAppModel, _ stop: CartoucheGameRoom.Stop) {
        let free = CartoucheText.storageAmount(bytes: stop.freeBytes)
        let available = CartoucheGameRoom.countsPurgeable(free: stop.freeBytes, available: stop.availableBytes)
            ? stop.availableBytes.map(CartoucheText.storageAmount(bytes:)) : nil
        CartoucheReports.note(app.displayName + ": stopped by nxnative for lack of space, " + free + " free")
        notice = CartoucheGameNotice(title: CartoucheText.gameStoppedTitle(app.displayName),
                                     message: CartoucheText.gameStoppedSpace(free: free, available: available))
    }

    /// The game's process ended on an error of LiveContainer's LiveProcess
    /// (CartoucheGameHost): dyld refused the game or one of its libraries,
    /// or the game ended itself, or threw, as it started or later. Nothing
    /// to start again in Cartouche's place, which would end the same way:
    /// the player reads why, with the report, which has LiveProcess's words,
    /// and may sign the game again when iOS refused its signature, which
    /// marks it to be signed again whole, or updates iOS when it is iOS that
    /// lacks what the game needs; the measurements get the kind
    /// (CartoucheGameSigning.startFailure). The same for a game that took
    /// Cartouche's place (tellEnd): LiveContainer kept its error, and not
    /// how long after its start it came.
    func stoppedOnError(_ app: LCAppModel, error: Error, after seconds: TimeInterval?, by who: String = "LiveProcess") {
        let said = error.localizedDescription
        let stopped = CartoucheGameSigning.startFailure(said)
        if stopped.signingAgainHelps {
            app.appInfo.cartoucheSigningFailure = stopped.kind.rawValue
        }
        let title = CartoucheText.gameStoppedTitle(app.displayName)
        let message = stopped.signingAgainHelps ? CartoucheText.gameSignatureRefused
            : stopped.needsNewerSystem ? CartoucheText.gameNeedsNewerIOS(CartoucheDevice.iOSVersion) : CartoucheText.gameStoppedOnError
        let failure = CartoucheFailure(stopped.cause, stage: "gameProcess", seconds: seconds, details: stopped.details)
        let facts = Self.buildFacts(CartoucheInstalledBuilds.shared.build(of: app))
            + [.init(who + " said", said.count > 4_000 ? String(said.prefix(4_000)) + "…" : said)]
        let report = CartoucheReports.make(.start, title, message: message, error: error, failure: failure, facts: facts)
        notice = CartoucheGameNotice(title: title, message: message, report: report,
                                     signAgain: stopped.signingAgainHelps ? app.appInfo.bundleIdentifier() : nil)
    }

    // MARK: Reports

    /// Tells the player that the step could not start, since the server it
    /// needs is offline from here: without a report, since nothing went
    /// wrong in Cartouche (CartoucheStorageReach).
    func tellOffline(_ offline: CartoucheStorageOffline) {
        CartoucheReports.note((work.map { $0.title + ": " } ?? "") + "not started, the server is offline from this network")
        workFailed = true
        notice = CartoucheGameNotice(title: offline.title, message: offline.localizedDescription)
    }

    /// Tells the player that the install or the copy stopped from outside
    /// Cartouche: without a report, since nothing went wrong in Cartouche.
    /// One stopped from its card has nothing to tell.
    func tellStopped() {
        guard let work else { return }
        workFailed = true
        guard !stoppedFromCard else { return }
        notice = CartoucheGameNotice(title: work.kind == .exporting ? CartoucheText.exportStopped : CartoucheText.installStopped,
                                     message: CartoucheText.workStoppedOutside)
    }

    /// Tells the player that the step failed, with the report they can copy:
    /// TITLE, and MESSAGE, or else ERROR's, as they read it. CAUSE says why
    /// when ERROR does not, with DETAILS; LiveContainer's own signing errors
    /// go through failSigning, which tells them apart. SIGNAGAIN: the game
    /// the notice offers to sign again and start.
    func fail(_ origin: CartoucheReport.Origin, _ title: String, message: String? = nil, error: Error? = nil,
              cause: CartoucheFailure.Cause? = nil, details: [String: CartoucheTelemetryValue] = [:],
              signAgain: String? = nil) {
        let message = message ?? error?.localizedDescription ?? ""
        let stage = work.map(\.stage).flatMap { $0.isEmpty ? nil : $0 }
        let seconds = work.map { Date().timeIntervalSince($0.started) }
        let failure = cause.map {
            CartoucheFailure($0, stage: stage, fraction: work?.fraction, seconds: seconds, details: details)
        }
        let report = CartoucheReports.make(origin, title, message: message, error: error,
                                           step: work.map { $0.title + ": " + $0.step }, fraction: work?.fraction,
                                           stage: stage, seconds: seconds, failure: failure, facts: facts,
                                           measures: installMeasures(origin))
        workFailed = true
        notice = CartoucheGameNotice(title: title, message: message, report: report, signAgain: signAgain,
                                     gameFiles: Self.gameFiles(of: error),
                                     leadsToGuide: (error as? CartoucheInstallError)?.leadsToGuide == true)
    }

    /// How the install's connection to SERVER, a Mac, reaches it, for the
    /// screen and the measurements (CartoucheMacStorage.links); for a NAS
    /// whose game the Mac passes on now, relayLink; nil for another server.
    private static func link(to server: CartoucheStorageServer) -> String? {
        guard server.kind == .mac else { return CartoucheMacStorage.relays[server.id] != nil ? relayLink : nil }
        return CartoucheMacStorage.links[server.id]?.rawValue
    }

    /// game.installed's link for a game of a NAS the Mac passed on through
    /// the cable (decision 162).
    static let relayLink = "relay"

    /// How a game comes from SERVER, its Mac: by cable, through Tailscale
    /// or on the local network, with what the Mac told of its side; from a
    /// NAS, through the Mac and its cable while it passes the game on; nil
    /// from another server.
    private static func way(to server: CartoucheStorageServer) -> CartoucheTransferWay? {
        guard server.kind == .mac else { return CartoucheMacStorage.relays[server.id] != nil ? .relayed : nil }
        return CartoucheTransferWay.toMac(link: link(to: server), network: CartoucheMacStorage.networks[server.id])
    }

    /// Whether SERVER is one of the local network, a NAS whose Wi-Fi may be
    /// the slow one: not a bucket, a Google Drive nor a folder of Files.
    private static func isLocal(_ server: CartoucheStorageServer) -> Bool {
        [.smb, .ftp, .sftp].contains(server.kind)
    }

    /// Reads, each second while the game comes, how fast it comes with
    /// METER and, from SERVER's Mac, how: the install's screen shows them.
    func measure(_ meter: CartoucheTransferMeter, from server: CartoucheStorageServer?) {
        self.meter = meter
        measuring?.cancel()
        measuring = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, var shown = self.work else { return }
                // Connected again meanwhile, perhaps another way.
                if let server { shown.way = Self.way(to: server) }
                shown.speed = meter.speed()
                shown.slow = CartoucheTransferMeter.isSlow(shown.speed, wasSlow: shown.slow)
                if shown != self.work { self.work = shown }
            }
        }
    }

    /// The speed of the install under way, in megabytes a second with one
    /// decimal, for its measurements; nil before a few seconds of it.
    private var measuredSpeed: Double? {
        meter?.average().map { ($0 / 100_000).rounded() / 10 }
    }

    /// The band of the Mac's Wi-Fi a game comes over WAY; nil another way.
    private static func macBand(of way: CartoucheTransferWay?) -> String? {
        guard case .network(let mac)? = way, mac?.medium == CartoucheMacNetwork.wifi else { return nil }
        return mac?.band
    }

    /// What an install's error says of where the game came from: as
    /// game.installed says it, with the way to the Mac. Nil for any other
    /// step.
    private func installMeasures(_ origin: CartoucheReport.Origin) -> [String: CartoucheTelemetryValue] {
        guard origin == .install, let installing else { return [:] }
        var measures: [String: CartoucheTelemetryValue] = ["from": .text(installing.from)]
        if let id = installing.server, let server = CartoucheStorageSettings.shared.server(id), let link = Self.link(to: server) {
            measures["link"] = .text(link)
            measures.merge(cable[id] ?? [:]) { said, _ in said }
        }
        // How fast it came until then, and over which band of the Mac's
        // Wi-Fi: a slow Wi-Fi is the first suspect of a connection lost.
        if let speed = measuredSpeed { measures["speed"] = .number(speed) }
        if let band = Self.macBand(of: work?.way) { measures["macBand"] = .text(band) }
        return measures
    }

    /// "Game build: 1.0.0, nxnative 844bf1a5ea8f, built 2026-11-06 19:12:40 +0100" (reportBuilt).
    static func buildFacts(_ build: CartoucheGameBuild?) -> [CartoucheReport.Fact] {
        guard let build else { return [] }
        var parts: [String] = []
        if let version = build.version { parts.append(version) }
        if let commit = build.shortCommit { parts.append("nxnative " + commit + (build.isDirty ? "+dirty" : "")) }
        if let built = build.reportBuilt { parts.append("built " + built) }
        return parts.isEmpty ? [] : [.init("Game build", parts.joined(separator: ", "))]
    }
}

// MARK: Questions from runApp

extension CartoucheGameActions: LCAppModelDelegate {
    // Cartouche follows the game's start itself, as runApp returns.
    nonisolated func appDidLaunch() {}

    nonisolated func closeNavigationView() {}

    // Play never asks for JIT (forceJIT: false): nxnative games run without.
    nonisolated func jitLaunch(appName: String, classicMode: UInt) async {}

    nonisolated func jitLaunch(withScript script: String, appName: String, classicMode: UInt) async {}

    nonisolated func jitLaunch(withPID pid: Int, withScript script: String?, appName: String) async {}

    /// An app runs in a window of its own: the player pressed Play, so it
    /// closes, as the Apps tab's Continue does.
    nonisolated func showRunWhenMultitaskAlert() async -> Bool { true }
}
