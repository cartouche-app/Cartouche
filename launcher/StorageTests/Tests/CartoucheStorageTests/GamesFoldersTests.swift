//
//  GamesFoldersTests.swift
//  CartoucheStorageTests
//
//  The player's games folders, several at once (CartoucheStorageSettings,
//  CartoucheGameCopies.swift): another one added is read too, after the
//  games folder, never the same twice; stop using the games folder and the
//  next takes its place; a server removed takes its folders with it, here
//  or on the paired Mac, and one the Mac replaced moves them to the new
//  one; choosing another games folder takes it from the others; a folder
//  of Files iOS no longer finds, chosen again, takes its place; the paired
//  Mac is told them all, the games folder first, those it can reach. The
//  folders the Mac gives back, chosen later on its console or on another
//  iPhone, are taken here as if chosen here then, the games folders and
//  the saves folder, with this iPhone's own on no connection kept after
//  them; one on no server here, or older than this iPhone's, leaves them as
//  they are. The rule for the order and for the copy offered is tested on
//  its own (launcher/Tests, CartoucheGameCopiesTests), the Mac's changes
//  too (CartoucheChosenFoldersTests). It needs no server, so it always
//  runs.
//

import Combine
import Foundation
import XCTest
@testable import CartoucheStorage

final class GamesFoldersTests: XCTestCase {
    private var suites: [String] = []

    override func tearDown() async throws {
        for suite in suites {
            UserDefaults().removePersistentDomain(forName: suite)
        }
    }

    /// Settings of their own, in preferences the test removes.
    private func settings() -> CartoucheStorageSettings {
        let suite = "GamesFoldersTests." + UUID().uuidString
        suites.append(suite)
        return CartoucheStorageSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    private let nas = CartoucheStorageServer(kind: .smb, name: "NAS", host: "192.168.1.2", username: "joueur", share: "Jeux")
    private let drive = CartoucheStorageServer(kind: .drive, name: "Google Drive", username: "joueur")
    private let s3 = CartoucheStorageServer(kind: .s3, name: "S3", host: "s3.example", username: "cle", share: "cartouche")

    private func servers(in settings: CartoucheStorageSettings) {
        for server in [nas, drive, s3] { settings.save(server, secret: "secret") }
    }

    private func place(_ server: CartoucheStorageServer, _ path: String = "Jeux") -> CartoucheStoragePlace {
        CartoucheStoragePlace(server: server.id, path: path)
    }

    func testAnotherFolderIsReadAfterTheGamesFolderNeverTwice() {
        let settings = settings()
        servers(in: settings)
        settings.addGamesFolder(place(nas))
        XCTAssertEqual(settings.places[.games], place(nas), "the first one added is the games folder")
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(s3, "jeux"))
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(nas))
        XCTAssertEqual(settings.places[.games], place(nas))
        XCTAssertEqual(settings.otherGames, [place(drive), place(s3, "jeux")])
        XCTAssertEqual(settings.gamesLocations.map(\.server.id), [nas.id, drive.id, s3.id])
        XCTAssertEqual(settings.gamesLocations.map(\.path), ["Jeux", "Jeux", "jeux"])
    }

    func testStoppingTheGamesFolderGivesItsPlaceToTheNext() {
        let settings = settings()
        servers(in: settings)
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(s3))
        let before = settings.chosen[.games]
        settings.removeGamesFolder(place(s3))
        XCTAssertEqual(settings.gamesFolders.all, [place(nas), place(drive)])
        settings.removeGamesFolder(place(nas))
        XCTAssertEqual(settings.places[.games], place(drive), "the next is the folder games are copied to")
        XCTAssertEqual(settings.otherGames, [])
        XCTAssertNotNil(settings.chosen[.games])
        XCTAssertNotEqual(settings.chosen[.games], before, "chosen anew, for the paired Mac")
        settings.removeGamesFolder(place(drive))
        XCTAssertNil(settings.places[.games])
        XCTAssertTrue(settings.gamesLocations.isEmpty)
    }

    func testChoosingAnotherGamesFolderTakesItFromTheOthers() {
        let settings = settings()
        servers(in: settings)
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(s3))
        settings.setPlace(place(s3), for: .games)
        XCTAssertEqual(settings.gamesFolders.all, [place(s3), place(drive)], "the NAS's folder changed for the S3's")
        settings.setPlace(nil, for: .games)
        XCTAssertTrue(settings.gamesFolders.all.isEmpty, "none: no games folder at all")
    }

    func testARemovedServerTakesItsFoldersWithIt() {
        let settings = settings()
        servers(in: settings)
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(nas, "Autres"))
        settings.addGamesFolder(place(s3))
        settings.setPlace(place(nas, "Sauvegardes"), for: .saves)
        settings.remove(nas)
        XCTAssertEqual(settings.gamesFolders.all, [place(drive), place(s3)])
        XCTAssertNil(settings.places[.saves])
    }

    /// A folder of Files iOS no longer found, chosen again in the Files
    /// picker (CartoucheGoneFolderQuestion): the folder picked takes its
    /// place among the games folders, as the games folder when it was, and
    /// the gone one goes; once the player stopped using it, nothing.
    func testAGoneFolderChosenAgainTakesItsPlaceAndTheGoneOneGoes() throws {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Jeux", bookmark: Data("gone".utf8))
        settings.save(gone, secret: nil)
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(gone, "Switch"))
        settings.addGamesFolder(place(drive))

        let chosen = try XCTUnwrap(settings.chooseAgain(place(gone, "Switch"), bookmark: Data("picked".utf8), name: "Jeux Switch"))
        XCTAssertEqual(settings.gamesFolders.all, [place(nas), chosen, place(drive)], "in the gone one's place")
        XCTAssertEqual(chosen.path, "", "the folder picked holds the games")
        let picked = try XCTUnwrap(settings.server(chosen.server))
        XCTAssertEqual(picked.kind, .folder)
        XCTAssertEqual(picked.name, "Jeux Switch")
        XCTAssertEqual(picked.bookmark, Data("picked".utf8))
        XCTAssertNil(settings.server(gone.id), "the gone folder goes")

        // The games folder itself: the one picked is the games folder now.
        settings.removeGamesFolder(place(nas))
        XCTAssertEqual(try XCTUnwrap(settings.chooseAgain(chosen, bookmark: Data("again".utf8), name: "Jeux")),
                       settings.places[.games])
        XCTAssertNil(settings.server(chosen.server))

        // A folder no longer read: nothing is added.
        let before = settings.servers
        XCTAssertNil(settings.chooseAgain(place(gone, "Switch"), bookmark: Data("late".utf8), name: "Jeux"))
        XCTAssertEqual(settings.servers, before)
    }

    /// The gone folder of Files holds the saves folder, or another games
    /// folder, too: it stays for them.
    func testAGoneFolderChosenAgainStaysForTheOtherPlacesThere() throws {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Cartouche", bookmark: Data("gone".utf8))
        settings.save(gone, secret: nil)
        settings.addGamesFolder(place(gone, "Jeux"))
        settings.addGamesFolder(place(gone, "Autres"))
        settings.setPlace(place(gone, "Sauvegardes"), for: .saves)

        let chosen = try XCTUnwrap(settings.chooseAgain(place(gone, "Jeux"), bookmark: Data("picked".utf8), name: "Jeux"))
        XCTAssertEqual(settings.gamesFolders.all, [chosen, place(gone, "Autres")])
        XCTAssertNotNil(settings.server(gone.id), "still read for its other games folder")
        settings.removeGamesFolder(place(gone, "Autres"))
        _ = try XCTUnwrap(settings.chooseAgain(chosen, bookmark: Data("again".utf8), name: "Jeux"))
        XCTAssertNotNil(settings.server(gone.id), "still the saves folder's")
        XCTAssertEqual(settings.place(.saves), place(gone, "Sauvegardes"))
    }

    /// The gone folder holds the games and the saves, each in a folder of
    /// its own, as after Cartouche was installed again: the player picks it
    /// again, and both come back at once, as well as the games folder at
    /// its root. What the folder picked does not hold stays behind.
    func testEveryPlaceOfAGoneFolderFollowsTheOnePicked() throws {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Cartouche", bookmark: Data("gone".utf8))
        settings.save(gone, secret: nil)
        settings.addGamesFolder(place(gone, "Jeux"))
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(gone, ""))
        settings.addGamesFolder(place(gone, "Partis"))
        settings.setPlace(place(gone, "Jeux/Sauvegardes"), for: .saves)
        XCTAssertEqual(settings.paths(on: gone.id), ["Jeux", "Partis", "Jeux/Sauvegardes"])
        XCTAssertEqual(settings.paths(on: drive.id), [])

        let chosen = try XCTUnwrap(settings.chooseAgain(place(gone, "Jeux"), bookmark: Data("picked".utf8), name: "Cartouche",
                                                        holding: ["Jeux", "Jeux/Sauvegardes"]))
        XCTAssertNotEqual(chosen.server, gone.id, "a folder of its own: the saves are compared anew")
        XCTAssertEqual(chosen.path, "Jeux")
        XCTAssertEqual(settings.gamesFolders.all, [chosen, place(nas), CartoucheStoragePlace(server: chosen.server, path: ""),
                                                   place(gone, "Partis")])
        XCTAssertEqual(settings.place(.saves), CartoucheStoragePlace(server: chosen.server, path: "Jeux/Sauvegardes"))
        XCTAssertNotNil(settings.server(gone.id), "the folder left behind is still there to choose")
        settings.removeGamesFolder(place(gone, "Partis"))
        XCTAssertEqual(settings.server(chosen.server)?.bookmark, Data("picked".utf8))
    }

    /// The player picks the games' own folder, not the one above it that
    /// holds the saves too: the games come back, and the saves folder
    /// stays to be chosen again, alone.
    func testTheFolderOfTheGamesAlonePickedLeavesTheSaves() throws {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Cartouche", bookmark: Data("gone".utf8))
        settings.save(gone, secret: nil)
        settings.addGamesFolder(place(gone, "Jeux"))
        settings.addGamesFolder(place(gone, ""))
        settings.setPlace(place(gone, "Sauvegardes"), for: .saves)

        let games = try XCTUnwrap(settings.chooseAgain(place(gone, "Jeux"), bookmark: Data("games".utf8), name: "Jeux"))
        XCTAssertEqual(games.path, "")
        XCTAssertEqual(settings.gamesFolders.all, [games, place(gone, "")], "the root of the other is not the folder picked")
        XCTAssertEqual(settings.place(.saves), place(gone, "Sauvegardes"))

        // Then the saves folder: the games there go with it once it is the
        // folder above again.
        let saves = try XCTUnwrap(settings.chooseAgain(place(gone, "Sauvegardes"), bookmark: Data("above".utf8), name: "Cartouche",
                                                       holding: ["Sauvegardes"]))
        XCTAssertEqual(settings.place(.saves), saves)
        XCTAssertEqual(saves.path, "Sauvegardes")
        XCTAssertEqual(settings.gamesFolders.all, [games, CartoucheStoragePlace(server: saves.server, path: "")])
        XCTAssertNil(settings.server(gone.id), "nothing is left there")
        XCTAssertNil(settings.chooseAgain(place(gone, "Sauvegardes"), bookmark: Data("late".utf8), name: "Cartouche"))
    }

    /// The games and the saves in the folder picked itself: both follow it,
    /// whatever its name is now; a saves folder alone too.
    func testAFolderThatHoldsBothAtItsRootTakesBoth() throws {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Switch", bookmark: Data("gone".utf8))
        settings.save(gone, secret: nil)
        settings.addGamesFolder(place(gone, ""))
        settings.setPlace(place(gone, ""), for: .saves)
        XCTAssertEqual(settings.paths(on: gone.id), [], "its root is no folder to look for")

        let chosen = try XCTUnwrap(settings.chooseAgain(place(gone, ""), bookmark: Data("picked".utf8), name: "Switch 2"))
        XCTAssertEqual(settings.gamesFolders.all, [chosen])
        XCTAssertEqual(settings.place(.saves), chosen)
        XCTAssertNil(settings.server(gone.id))

        settings.setPlace(nil, for: .games)
        let alone = try XCTUnwrap(settings.chooseAgain(chosen, bookmark: Data("again".utf8), name: "Switch"))
        XCTAssertEqual(settings.place(.saves), alone)
        XCTAssertTrue(settings.gamesFolders.all.isEmpty, "no games folder comes of it")
        XCTAssertNil(settings.server(chosen.server))
    }

    /// The player stops using the gone folder instead: the next one is
    /// the games folder, and the folder gone goes, unless the saves folder
    /// is there too; a server of another kind always stays.
    func testAGoneFolderNoLongerUsedGoesUnlessAnotherPlaceIsThere() {
        let settings = settings()
        servers(in: settings)
        let gone = CartoucheStorageServer(kind: .folder, name: "Jeux", bookmark: Data("gone".utf8))
        let savesThere = CartoucheStorageServer(kind: .folder, name: "Cartouche", bookmark: Data("saves".utf8))
        settings.save(gone, secret: nil)
        settings.save(savesThere, secret: nil)
        settings.addGamesFolder(place(gone, ""))
        settings.addGamesFolder(place(savesThere, "Jeux"))
        settings.addGamesFolder(place(nas))
        settings.setPlace(place(savesThere, "Sauvegardes"), for: .saves)

        settings.stopUsingGone(place(gone, ""))
        XCTAssertEqual(settings.gamesFolders.all, [place(savesThere, "Jeux"), place(nas)])
        XCTAssertNil(settings.server(gone.id))
        settings.stopUsingGone(place(savesThere, "Jeux"))
        XCTAssertEqual(settings.gamesFolders.all, [place(nas)])
        XCTAssertNotNil(settings.server(savesThere.id), "the saves folder is there")
        settings.stopUsingGone(place(nas))
        XCTAssertTrue(settings.gamesFolders.all.isEmpty)
        XCTAssertNotNil(settings.server(nas.id), "not a folder of Files: it stays")
    }

    /// The paired Mac replaced the NAS by another of the same place, and
    /// removed the S3 bucket.
    func testWhatThePairedMacReplacedOrRemovedMovesTheFolders() {
        let settings = settings()
        servers(in: settings)
        settings.addGamesFolder(place(drive))
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(s3))
        let later = Date().addingTimeInterval(60)
        let newNAS = CartoucheConnection(id: UUID(), kind: "smb", name: "NAS", host: "192.168.1.3", username: "joueur",
                                         share: "Jeux", secret: "secret", changed: later)
        var oldNAS = nas.connection(secret: "secret")
        oldNAS.removed = true
        oldNAS.changed = later
        oldNAS.replacedBy = newNAS.id
        var goneS3 = s3.connection(secret: "secret")
        goneS3.removed = true
        goneS3.changed = later
        XCTAssertTrue(settings.take([newNAS, oldNAS, goneS3]))
        XCTAssertEqual(settings.gamesFolders.all, [place(drive), CartoucheStoragePlace(server: newNAS.id, path: "Jeux")])
    }

    func testThePairedMacIsToldThemAllWithTheGamesFolder() {
        let settings = settings()
        servers(in: settings)
        let picked = CartoucheStorageServer(kind: .folder, name: "Jeux")
        settings.save(picked, secret: nil)
        settings.addGamesFolder(place(nas))
        settings.addGamesFolder(place(picked, ""))
        settings.addGamesFolder(place(drive))
        let told = settings.chosenFolders()
        XCTAssertEqual(told.games?.connection, nas.id)
        XCTAssertEqual(told.otherGames?.map(\.connection), [drive.id], "a folder picked here goes to no Mac")
        XCTAssertEqual(told.otherGames?.map(\.path), ["Jeux"])
        XCTAssertEqual(told.otherGames?.first?.chosen, told.games?.chosen, "chosen with the games folder")
        // Another one added: chosen again, for the Mac to take.
        let before = told.games?.chosen ?? .distantPast
        settings.addGamesFolder(place(s3))
        XCTAssertGreaterThan(settings.chosenFolders().games?.chosen ?? .distantPast, before)
        XCTAssertEqual(settings.chosenFolders().otherGames?.map(\.connection), [drive.id, s3.id])
    }

    // MARK: The folders the paired Mac gives back

    private func told(_ server: CartoucheStorageServer?, _ path: String = "Jeux", at chosen: Date) -> CartoucheChosenFolders.Folder {
        CartoucheChosenFolders.Folder(connection: server?.id, path: path, chosen: chosen)
    }

    /// Chosen later on the Mac's console: the games folders, the Drive's
    /// first, and the saves folder, as if chosen here then; the Mac's own
    /// folder, through the bridge, stays after them. Told again, or older
    /// than those, nothing changes.
    func testTheFoldersChosenLaterOnTheMacAreTakenHere() throws {
        let settings = settings()
        servers(in: settings)
        let mac = CartoucheStorageServer(kind: .mac, name: "Mac")
        settings.save(mac, secret: "key")
        settings.setPlace(place(mac, "Games"), for: .games)
        settings.addGamesFolder(place(nas))
        settings.setPlace(place(nas, "Sauvegardes"), for: .saves)
        let chosenHere = try XCTUnwrap(settings.chosen[.games])
        var taken = 0
        let watch = settings.gamesFoldersTaken.sink { taken += 1 }
        defer { watch.cancel() }

        let later = chosenHere.addingTimeInterval(60)
        let fromMac = CartoucheChosenFolders(games: told(drive, at: later), saves: told(s3, "Saves", at: later),
                                             otherGames: [told(nas, at: later)])
        XCTAssertTrue(settings.take(folders: fromMac))
        XCTAssertEqual(settings.gamesFolders.all, [place(drive), place(nas), place(mac, "Games")])
        XCTAssertEqual(settings.place(.saves), place(s3, "Saves"))
        XCTAssertEqual(settings.chosen[.games], later, "as chosen on the Mac, not now")
        XCTAssertEqual(settings.chosen[.saves], later)
        XCTAssertEqual(taken, 1, "the games folders are read again")
        // Told again: nothing changes, here nor on the Mac told back.
        XCTAssertFalse(settings.take(folders: fromMac))
        XCTAssertEqual(fromMac.taking(settings.chosenFolders()), fromMac)

        // Folders chosen before those: they leave them.
        let before = later.addingTimeInterval(-30)
        XCTAssertFalse(settings.take(folders: CartoucheChosenFolders(games: told(s3, at: before), saves: told(nas, "Sauvegardes", at: before))))
        XCTAssertEqual(settings.place(.saves), place(s3, "Saves"))
        XCTAssertEqual(settings.gamesFolders.all, [place(drive), place(nas), place(mac, "Games")])
        XCTAssertEqual(taken, 1)
    }

    /// A folder on no server here, or on none at all (the Mac's own, a
    /// folder picked on another iPhone), leaves this iPhone's as they are,
    /// however late it was chosen; one on a server the Mac replaced goes to
    /// the one kept.
    func testAFolderOnNoServerHereLeavesThemAsTheyAre() throws {
        let settings = settings()
        servers(in: settings)
        settings.setPlace(place(nas), for: .games)
        settings.addGamesFolder(place(s3))
        settings.setPlace(place(nas, "Sauvegardes"), for: .saves)
        let later = Date().addingTimeInterval(60)
        let unknown = CartoucheStorageServer(kind: .ftp, name: "FTP", host: "ftp.example", username: "joueur")
        XCTAssertFalse(settings.take(folders: CartoucheChosenFolders(games: told(unknown, at: later), saves: told(nil, "", at: later),
                                                                     otherGames: [told(drive, at: later)])))
        XCTAssertFalse(settings.take(folders: CartoucheChosenFolders(games: told(nil, "", at: later))))
        XCTAssertEqual(settings.gamesFolders.all, [place(nas), place(s3)])
        XCTAssertEqual(settings.place(.saves), place(nas, "Sauvegardes"))

        // The Mac replaced an NAS of the same place by this iPhone's.
        var old = CartoucheConnection(id: UUID(), kind: "smb", name: "NAS", host: "192.168.1.2", username: "joueur", share: "Jeux",
                                      changed: later)
        old.removed = true
        old.replacedBy = nas.id
        settings.take([old])
        XCTAssertTrue(settings.take(folders: CartoucheChosenFolders(saves: CartoucheChosenFolders.Folder(connection: old.id, path: "Saves",
                                                                                                         chosen: later))))
        XCTAssertEqual(settings.place(.saves), place(nas, "Saves"))
    }
}
