//
//  CartoucheTextCheck.swift
//  Cartouche
//
//  The words of Check my installation, on the System page
//  (CartoucheInstallCheckView, decision 243), in Cartouche.xcstrings with
//  the others (CartoucheText.swift). A link whose words Cartouche has
//  elsewhere says them the same way here: the setup's, the signature's,
//  WireGuard's and Increased Memory Limit's.
//

import Foundation

extension CartoucheText {
    // MARK: The page

    static var checkTitle: String { s("check.title", "Check my installation") }
    static var checkAllGood: String { s("check.allGood", "Everything is in place") }
    static var checkAllGoodDetail: String { s("check.allGood.detail", "Each link Cartouche needs works on this iPhone.") }
    static var checkProblems: String { s("check.problems", "Cartouche cannot do all it should") }
    static var checkProblemsDetail: String { s("check.problems.detail", "Set right what is in red, from the top: each link needs those above it.") }
    static var checkWarnings: String { s("check.warnings", "Cartouche works, with things to look at") }
    static var checkWarningsDetail: String { s("check.warnings.detail", "What is in orange may stop working, or works less well than it could.") }
    static var checkChecking: String { s("check.checking", "Checking…") }
    static var checkFooter: String { s("check.footer", "Copy the report to ask for help: it says where each link stands, never your Apple ID, an address or a name.") }

    // MARK: The links

    static var checkSignature: String { s("check.signature", "Signature") }
    static var checkAppGroup: String { s("check.appGroup", "App group") }
    static var checkLiveProcess: String { s("check.liveProcess", "LiveProcess") }
    static var checkAppleID: String { s("check.appleID", "Apple ID") }
    static var checkGamesFolders: String { s("check.gamesFolders", "Games folders") }
    static var checkFreeSpace: String { s("check.freeSpace", "Free space") }
    static var checkUpdates: String { s("check.updates", "Updates") }
    static var checkNightly: String { s("check.nightly", "Renew every night") }

    // MARK: Where each stands

    static var checkCertificateWorks: String { s("check.certificate.works", "iOS accepts the certificate Cartouche is signed with.") }
    static func checkCertificateDays(_ days: Int) -> String {
        f("check.certificate.days", "iOS accepts the certificate Cartouche is signed with. Days left: %d.", days)
    }
    static var checkCertificateChecking: String { s("check.certificate.checking", "Cartouche is checking its certificate.") }
    static var checkNoCertificate: String { s("check.certificate.none", "Cartouche has no certificate yet: the setup gives it one.") }
    static var checkCertificateRefused: String { s("check.certificate.refused", "iOS refuses the certificate Cartouche has: games do not start until the setup gives it another.") }
    static var checkExpired: String { s("check.certificate.expired", "The signature has expired: Cartouche is to be signed again.") }
    static func checkExpiresSoon(_ days: Int) -> String {
        f("check.certificate.soon", "Days left: %d. Once they are over, iOS no longer opens Cartouche until it is signed again.", days)
    }
    static var checkAppGroupWorks: String { s("check.appGroup.works", "The built-in SideStore keeps its data in Cartouche’s app group.") }
    static var checkAppGroupMissing: String { s("check.appGroup.missing", "A signing app signed this copy without the app group its Apple ID sign-in needs: it cannot sign in. The Cartouche Installer, on a computer, installs Cartouche with all it needs.") }
    static var checkLiveProcessThere: String { s("check.liveProcess.there", "LiveProcess, which the built-in SideStore runs in, is in Cartouche.") }
    static var checkPairingThere: String { s("check.pairing.there", "This iPhone’s pairing file is in place.") }
    static var checkPairingMissing: String { s("check.pairing.missing", "This iPhone’s pairing file is missing: the built-in SideStore cannot reach the iPhone without it.") }
    static var checkSignedIn: String { s("check.appleID.signedIn", "The built-in SideStore is signed in with your Apple ID.") }
    static var checkNotSignedIn: String { s("check.appleID.notSignedIn", "No Apple ID is signed in: Cartouche cannot renew itself.") }
    static var checkSignInUnfinished: String { s("check.appleID.unfinished", "The last sign-in stopped before the certificate: sign in again in the setup.") }
    static var checkDeviceLeft: String { s("check.appleID.deviceLeft", "This iPhone is left to register with your Apple ID: the setup does it.") }
    static var checkSessionExpired: String { s("check.appleID.sessionExpired", "Apple says your Apple ID’s session has expired: sign in again, with the same Apple ID, for Cartouche to renew itself.") }
    static func checkTunnelUp(_ app: String) -> String { f("check.tunnel.up", "%@ is connected.", app) }
    static var checkTunnelWorked: String { s("check.tunnel.worked", "WireGuard’s tunnel has worked on this iPhone: keep it on, for Cartouche to renew and update itself.") }
    static var checkLocalDevVPN: String { s("check.tunnel.localDevVPN", "Cartouche connects LocalDevVPN by itself when it needs it.") }
    static var checkMemoryGranted: String { s("check.memory.granted", "iOS gives Cartouche and its games Increased Memory Limit.") }
    static var checkMemoryAfterSetup: String { s("check.memory.afterSetup", "Cartouche gets Increased Memory Limit once the setup is done.") }
    static var checkMemoryMissing: String { s("check.memory.missing", "iOS does not give Cartouche Increased Memory Limit, which most games need. Copy the report to ask for help.") }
    static var checkFoldersReached: String { s("check.folders.reached", "Your games folders answer from here.") }
    static var checkFoldersChecking: String { s("check.folders.checking", "Cartouche is trying your games folders.") }
    static func checkFoldersOffline(_ offline: Int, of count: Int) -> String {
        f("check.folders.offline", "Games folders that do not answer from here: %1$d of %2$d. Away from home, a folder at home answers only through Tailscale or your own VPN.", offline, count)
    }
    static func checkFoldersUnread(_ unread: Int, of count: Int) -> String {
        f("check.folders.unread", "Games folders Cartouche could not read: %1$d of %2$d. Storage says why.", unread, count)
    }
    static var checkNoFolder: String { s("check.folders.none", "No games folder: choose one for Cartouche to list your games and keep their IPAs.") }
    static func checkRoomEnough(_ free: String) -> String { f("check.room.enough", "Free on this iPhone: %@.", free) }
    static func checkRoomShort(_ free: String) -> String {
        f("check.room.short", "Free on this iPhone: %@. Under 2 GB, a game that keeps its memory in files stops, and an install may not fit: free some space in Settings › General › iPhone Storage.", free)
    }
    static var checkRoomUnknown: String { s("check.room.unknown", "iOS does not say how much room is free.") }
    static func checkUpToDate(_ version: String) -> String { f("check.updates.upToDate", "Cartouche is up to date: %@.", version) }
    static var checkUpdatesChecking: String { s("check.updates.checking", "Cartouche is reading its source of updates.") }
    static func checkUpdateAvailable(_ version: String) -> String { f("check.updates.available", "Cartouche %@ is out.", version) }
    static var checkSourceUnread: String { s("check.updates.unread", "Cartouche could not read its source of updates: check the network, then check again.") }
    static var checkNightlyWorks: String { s("check.nightly.works", "The automation of Shortcuts renews Cartouche every night.") }
    static var checkNightlyToMake: String { s("check.nightly.toMake", "The automation of Shortcuts that renews Cartouche every night is not made yet.") }
    static var checkNightlyTrouble: String { s("check.nightly.trouble", "The automation of Shortcuts that renews Cartouche every night did not run as it should: its page says why.") }

    // MARK: The buttons

    static var checkOpenSetup: String { s("check.fix.setup", "Open Setup") }
    static var checkOpenStorage: String { s("check.fix.storage", "Open Storage") }
    static var checkAgain: String { s("check.fix.again", "Check again") }
    static var checkOpenNightly: String { s("check.fix.nightly", "Open Renew every night") }
}
