//
//  CartoucheTextGuide.swift
//  Cartouche
//
//  The words of the first game's guide (CartoucheGuideView), in
//  Cartouche.xcstrings with the others (CartoucheText.swift); and those of
//  WireGuard, which takes LocalDevVPN's place for a player who does not
//  have it, since it left the App Store (decision 224).
//

import Foundation

extension CartoucheText {
    // MARK: First game guide

    static var guideTitle: String { s("guide.title", "Your first game") }
    static var guideIntro: String { s("guide.intro", "Five steps from here to your first game. Each one ticks itself once it is done.") }
    static var guideFinishedTitle: String { s("guide.finished.title", "You’re all set") }
    static var guideFinishedIntro: String { s("guide.finished.intro", "Your first game is on this iPhone. The next ones go the same way: build, then install.") }
    /// The same, for a player who said No thanks to the Mac's step.
    static var guideFinishedIntroNoMac: String { s("guide.finished.introNoMac", "Your first game is on this iPhone. The next ones go the same way.") }
    static func guideCardDetail(_ step: Int, _ count: Int, _ title: String) -> String { f("guide.card.detail", "Step %1$lld of %2$lld: %3$@", step, count, title) }
    static func guideStepDone(_ title: String) -> String { f("guide.step.done", "%@, done", title) }
    static func guideStepSkipped(_ title: String) -> String { f("guide.step.skipped", "%@, skipped", title) }
    static var guideDone: String { s("guide.done", "Done.") }
    static var guideNoDownloads: String { s("guide.noDownloads", "Cartouche provides no game: yours are built from your own copy, on your Mac or by Cartouche Cloud.") }
    static var guideOpenSetup: String { s("guide.openSetup", "Open the setup") }
    /// The × of the home's card.
    static var guideHide: String { s("guide.hide", "Hide the guide") }
    /// Where the player stands, on the System page.
    static func guideStatusStep(_ step: Int, _ count: Int) -> String { f("guide.status.step", "Step %1$lld of %2$lld", step, count) }
    static var guideStatusDone: String { s("guide.status.done", "Done") }

    static var guideVPNTitle: String { s("guide.vpn.title", "Connect LocalDevVPN") }
    static var guideVPNHow: String { s("guide.vpn.how", "Cartouche signs in and renews itself through LocalDevVPN, a free app from the App Store. Its traffic never leaves this iPhone, so you can leave it on.") }
    static var guideVPNConnect: String { s("guide.vpn.connect", "Connect LocalDevVPN") }
    static var guideVPNDone: String { s("guide.vpn.done", "LocalDevVPN is connected.") }

    // MARK: WireGuard, in LocalDevVPN's place

    /// The app this iPhone reaches itself through, as the texts that name
    /// it say it: LocalDevVPN, or WireGuard since LocalDevVPN left the App
    /// Store. The iPhone's Cartouche sets both as it reads which
    /// (CartoucheWireGuard.refresh); the Mac's console, which goes through
    /// neither, keeps LocalDevVPN's, in texts it does not show.
    static var vpnName = "LocalDevVPN"
    /// Whether that app is WireGuard, which Cartouche cannot connect by
    /// itself: the texts that say Cartouche connects LocalDevVPN have
    /// WireGuard's own.
    static var vpnIsWireGuard = false

    static var guideWireGuardTitle: String { s("guide.wireGuard.title", "Set up WireGuard") }
    static var guideWireGuardHow: String { s("guide.wireGuard.how", "Cartouche signs in and renews itself through WireGuard, a free app from the App Store, with a tunnel of its own. Its traffic never leaves this iPhone, so you can leave it on.") }
    static var guideWireGuardGet: String { s("guide.wireGuard.get", "Get WireGuard") }
    /// The share sheet, with Cartouche's tunnel for WireGuard.
    static var guideWireGuardAdd: String { s("guide.wireGuard.add", "Add Cartouche’s tunnel") }
    static var guideWireGuardSteps: String { s("guide.wireGuard.steps", "Once WireGuard is installed, add Cartouche’s tunnel: choose WireGuard among the apps, then allow its VPN configuration. In WireGuard, turn the Cartouche tunnel on. To keep it on, tap it, then Edit, and turn on Wi-Fi under On-Demand Activation.") }
    static var guideWireGuardDone: String { s("guide.wireGuard.done", "WireGuard is connected.") }
    /// The home's banner, the guide's first step once signed in and the
    /// tunnel's page, while WireGuard's tunnel has never worked on this
    /// copy (decision 239).
    static var tunnelNeverWorked: String { s("tunnel.never", "Cartouche renews itself through WireGuard’s tunnel, which it has not yet seen working on this iPhone.") }
    /// The tunnel's page, the tunnel down after it has worked.
    static var tunnelOff: String { f("tunnel.off", "%@ is not connected: Cartouche renews and updates itself through it.", vpnName) }
    /// The setup, for a player who has LocalDevVPN: WireGuard, should it
    /// stop working, as it can no longer be installed again.
    static var setupVPNWireGuardInstead: String { s("setup.vpn.wireGuardInstead", "LocalDevVPN is no longer on the App Store. Should it stop working, WireGuard takes its place: get it, then add Cartouche’s tunnel and turn it on in WireGuard.") }
    static var signatureFooterWireGuard: String { s("system.signature.footer.wireGuard", "Cartouche renews itself each time you open it in its last 3 days, with WireGuard connected. Once expired, it no longer opens: install it again with the Cartouche Installer.") }
    static var updatesFooterWireGuard: String { s("system.updates.footer.wireGuard", "New versions install without a computer, through WireGuard, once connected. Cartouche then closes: open it again. Your games and saves stay.") }
    static var storageTailscaleFooterWireGuard: String { s("storage.tailscale.footer.wireGuard", "With Tailscale, installed apart on this iPhone and on your Mac or NAS, Cartouche reaches them wherever you are: your Mac by itself, a NAS by its name or its address in Tailscale. iOS keeps one VPN at a time: while Tailscale is on, WireGuard is off, and Cartouche can neither renew nor update itself.") }
    /// The automation of every night: WireGuard has no action that
    /// connects it, its On-Demand Activation does.
    static var dailyStepWireGuard: String { s("daily.vpn.wireGuard", "Tap New Blank Automation. WireGuard needs no action: with Wi-Fi on under On-Demand Activation, in Cartouche’s tunnel, it is connected whenever this iPhone is on Wi-Fi.") }
    static func dailyFailedWireGuard(_ date: String) -> String { f("daily.state.vpn.wireGuard", "On %@, it ran without WireGuard connected, and could not renew Cartouche. In WireGuard, tap Cartouche’s tunnel, then Edit, and turn on Wi-Fi under On-Demand Activation.", date) }
    static var dailyTailscaleWireGuard: String { s("daily.tailscale.wireGuard", "With Tailscale, iOS keeps one VPN at a time: while Tailscale is on, WireGuard is off, and the automation cannot renew Cartouche. Leave Tailscale off at night.") }

    static var guideAccountTitle: String { s("guide.account.title", "Sign in with your Apple ID") }
    static var guideAccountHow: String { s("guide.account.how", "Use the Apple ID you gave the Cartouche Installer; a free one will do. Cartouche signs your games with it and renews itself every week.") }
    static var guideAccountNoPairing: String { s("guide.account.noPairing", "The pairing file is missing. Install Cartouche again with the Cartouche Installer, from your computer: it puts the file in place. You can also choose it in the setup.") }
    static var guideAccountCertificate: String { s("guide.account.certificate", "Signed in. Cartouche is fetching its certificate…") }
    static func guideAccountDone(_ appleID: String) -> String { f("guide.account.done", "Signed in as %@.", appleID) }

    static var guideBuildTitle: String { s("guide.build.title", "Build your game") }
    static var guideBuildHow: String { s("guide.build.how", "nxnative turns your own copy of a game into an app for the iPhone, on a Mac. Cartouche for Mac does it on yours, and builds your games again when nxnative improves them. With no Mac, Cartouche Cloud builds it for you, from the copy you send it.") }
    static var guideBuildMac: String { s("guide.build.mac", "A Mac with Apple silicon (M1 or later), on macOS 26.6 or later") }
    static var guideBuildXcode: String { s("guide.build.xcode", "Xcode 27.2, free from Apple") }
    static var guideBuildGame: String { s("guide.build.game", "Your game, copied from your own console, with your console’s keys (prod.keys) for a Switch game") }
    /// An iPhone whose GPU reads no BC-compressed texture: who builds its
    /// games, and what to do first (CartoucheGameFit.needsBuild). In the
    /// guide, before the Mac builds a game, and on each game's sheet.
    static var gpuBuild: String { s("gpu.build", "This iPhone’s GPU needs games built for it, from nxnative-nobc, a separate fork of nxnative. Cartouche on your Mac does it by itself once the two are paired (System › Storage): pair them before you build a game. With no Mac, Cartouche Cloud does it, for a game you send for an iPhone 11 to 15.") }
    static var guideBuildSend: String { s("guide.build.send", "Send the steps to my Mac") }
    static var guideBuildSendNote: String { s("guide.build.sendNote", "By AirDrop or Messages. On the Mac, the page gives Cartouche for Mac: drag it into Applications, and it installs its tools itself.") }
    /// Cartouche Cloud's page, for a player with no Mac.
    static var guideBuildCloud: String { s("guide.build.cloud", "No Mac: Cartouche Cloud") }
    /// The Mac's step, this iPhone linked to Cartouche Cloud.
    static var guideBuildCloudLinked: String { s("guide.build.cloudLinked", "This iPhone is linked to Cartouche Cloud. From a computer, send your own copy of a game on its site: your game shows here once it is built.") }
    static var guideBuildCloudOpen: String { s("guide.build.cloudOpen", "Open Cartouche Cloud") }
    /// The Files picker, for a player whose games are built already, as IPAs.
    static var guideBuildHaveIPA: String { s("guide.build.haveIPA", "I have my own IPAs already") }
    static var guideBuildSkip: String { s("guide.build.skip", "No thanks") }
    static var guideBuildSkipped: String { s("guide.build.skipped", "Skipped: your games will come from your games folder, or from an IPA you import.") }
    static var guideBuildShareSubject: String { s("guide.build.share.subject", "Cartouche on your Mac") }
    static var guideBuildShareMessage: String { s("guide.build.share.message", "Install Cartouche on your Mac, then build your game with it.") }
    static var guideBuildDone: String { s("guide.build.done", "A game of yours is ready.") }

    static var guideFolderTitle: String { s("guide.folder.title", "Choose your games folder") }
    static var guideFolderHow: String { s("guide.folder.how", "Cartouche on the Mac puts your games in a folder, on the Mac or on your NAS. Add your Mac here once, with the code both screens show, or choose the folder on your NAS: Cartouche lists your games and offers their updates.") }
    /// The same, for a player who said No thanks to the Mac's step.
    static var guideFolderHowNoMac: String { s("guide.folder.howNoMac", "Choose the folder that holds your games, on your NAS, another server of yours or in Files: Cartouche lists them and offers their updates.") }
    /// The games folder's step, passed over: Cartouche Cloud brings the games.
    static var guideFolderSkippedCloud: String { s("guide.folder.skippedCloud", "Skipped: your games come from Cartouche Cloud.") }
    static var guideFolderChoose: String { s("guide.folder.choose", "Choose the games folder") }
    static var guideFolderImport: String { s("guide.folder.import", "Import an IPA instead") }
    static func guideFolderDone(_ server: String) -> String { f("guide.folder.done", "Your games folder is on %@.", server) }

    static var guidePlayTitle: String { s("guide.play.title", "Install your game and play") }
    static var guidePlayReady: String { s("guide.play.ready", "Your game is in your games folder. Cartouche installs it on this iPhone, then shows Play.") }
    static var guidePlayWaiting: String { s("guide.play.waiting", "No game in your games folder yet. Yours shows here as soon as Cartouche on your Mac has built it. You can also import an IPA.") }
    /// The same, for a player who said No thanks to the Mac's step.
    static var guidePlayWaitingNoMac: String { s("guide.play.waitingNoMac", "No game in your games folder yet. Yours shows here as soon as it is there. You can also import an IPA.") }
    /// The same, for a game Cartouche Cloud built, or one it builds.
    static var guidePlayReadyCloud: String { s("guide.play.readyCloud", "Cartouche Cloud built your game. Cartouche installs it on this iPhone, then shows Play.") }
    static var guidePlayWaitingCloud: String { s("guide.play.waitingCloud", "No game built yet. Yours shows here as soon as Cartouche Cloud has built it. You can also import an IPA.") }
    static func guidePlayInstall(_ game: String) -> String { f("guide.play.install", "Install %@", game) }
    static func guidePlayDone(_ game: String) -> String { f("guide.play.done", "%@ is on this iPhone.", game) }
}
