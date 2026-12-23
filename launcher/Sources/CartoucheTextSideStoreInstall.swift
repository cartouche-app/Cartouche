//
//  CartoucheTextSideStoreInstall.swift
//  Cartouche
//
//  The words of Cartouche installed by the player's own SideStore, from its
//  source for SideStore (CartoucheSideStoreInstall.swift,
//  docs/decisions/147.md), in Cartouche.xcstrings with the other words
//  (CartoucheText.swift): the pairing file asked of that SideStore, the
//  sign-in with its Apple ID, LiveProcess, which that SideStore may leave
//  out, and Increased Memory Limit, which Cartouche gets by installing
//  itself again, once, through the built-in SideStore
//  (CartoucheUpdates.reinstallForMemory); and of the same IPA installed by
//  AltStore, which has neither the pairing file nor the certificate. The
//  iPhone's alone.
//

import Foundation

extension CartoucheText {
    // MARK: The setup

    static var sideStoreIntro: String { s("sideStore.intro", "Four steps, once on this iPhone, then an automation that renews Cartouche every night.") }
    static var sideStorePairingHow: String { s("sideStore.pairing.how", "Your SideStore holds this iPhone’s pairing file: Cartouche asks it for it. SideStore opens for a moment, then brings you back here.") }
    static var sideStorePairingAsk: String { s("sideStore.pairing.ask", "Ask SideStore") }
    static var sideStoreNoAnswer: String { s("sideStore.pairing.noAnswer", "Cartouche could not open your SideStore. Open SideStore once, then try again, or choose the pairing file here.") }
    static var sideStoreAppleIDHow: String { s("sideStore.appleID.how", "Sign in once, with the Apple ID your SideStore uses: Cartouche takes the certificate SideStore signed it with, then renews itself every week.") }
    static var signInOtherCertificateSideStore: String { s("sideStore.signIn.otherCertificate", "This Apple ID has a certificate that Cartouche does not hold, and Cartouche never revokes it. Sign in with the Apple ID your SideStore uses: Cartouche takes the certificate SideStore signed it with. If it is this one, install Cartouche again from your SideStore, then sign in again.") }

    // MARK: LiveProcess, left out by the player's SideStore

    /// What a sign-in, a renewal or an update that stopped as LiveProcess
    /// is missing says, and the setup and the System page before them:
    /// the player's SideStore removes the app's extensions when its player
    /// chooses to, as it offers on a free team, or its settings say to.
    /// SideStore's own words stay in English, which it alone speaks.
    static var sideStoreNoLiveProcess: String { s("sideStore.noLiveProcess", "Your SideStore installed Cartouche without LiveProcess, the part of the app the built-in SideStore runs in: without it, Cartouche can neither sign in to your Apple ID, nor renew or update itself. Install Cartouche again from your SideStore, over this copy, and choose Keep App Extensions (Use Main Profile) when it asks. Your games and saves stay.") }
    static var sideStoreReinstallButton: String { s("sideStore.reinstall.button", "Install again from SideStore") }
    static var sideStoreReinstallNoQuestion: String { s("sideStore.reinstall.noQuestion", "If SideStore does not ask, set Customize Extensions to Prompt User in its Settings, under User Customizations, then try again.") }
    static var sideStoreReinstallNoAnswer: String { s("sideStore.reinstall.noAnswer", "Cartouche could not open your SideStore. Open SideStore once, then try again.") }

    // MARK: Installed by AltStore

    /// The IPA for the player's own SideStore, installed by AltStore, which
    /// has no pairing file on the iPhone and leaves no certificate in the
    /// apps it signs: the Cartouche Installer puts both in Cartouche, under
    /// the same Apple ID, over this copy.
    static var altStoreHow: String { s("altStore.how", "AltStore installed Cartouche, and gives it neither this iPhone’s pairing file nor the certificate it signed it with. Install Cartouche again over this copy with the Cartouche Installer, on your computer, with the Apple ID AltStore uses: it puts both in Cartouche. Your games and saves stay.") }

    // MARK: Increased Memory Limit

    static var sideStoreMemoryTitle: String { s("sideStore.memory.title", "Increased Memory Limit") }
    static var sideStoreMemoryGranted: String { s("sideStore.memory.granted", "Active: iOS gives Cartouche and its games more memory.") }
    static var sideStoreMemoryAfterSetup: String { s("sideStore.memory.afterSetup", "Your SideStore leaves it out with a free Apple ID: without it, iOS gives Cartouche and its games about 3 GB. Once the steps above are done, Cartouche installs itself again, once, to get it.") }
    static var sideStoreMemoryReinstall: String { s("sideStore.memory.reinstall", "Your SideStore left it out with a free Apple ID: without it, iOS gives Cartouche and its games about 3 GB. Cartouche installs itself again, once, signed by itself, which gets it. It then goes to the home screen: open it again.") }
    static var sideStoreMemoryButton: String { s("sideStore.memory.button", "Reinstall Cartouche") }
    static var sideStoreMemoryLeftTitle: String { s("sideStore.memory.left.title", "One last step") }
    static var sideStoreMemoryLeft: String { s("sideStore.memory.left", "Increased Memory Limit, which your games need: Cartouche installs itself again, once, to get it.") }
    static var sideStoreMemoryBannerTitle: String { s("sideStore.memory.banner.title", "Get Increased Memory Limit") }
    static var sideStoreMemoryBannerDetail: String { s("sideStore.memory.banner.detail", "Cartouche installs itself again, once") }

    // MARK: The reinstall

    static var memoryReinstallPreparingTitle: String { s("memoryReinstall.preparing.title", "Reinstalling Cartouche") }
    static var memoryReinstallPreparingMessage: String { s("memoryReinstall.preparing.message", "Cartouche downloads itself again and the built-in SideStore signs it, with Increased Memory Limit. Keep Cartouche open.") }
    static var memoryReinstallInstallingTitle: String { s("memoryReinstall.installing.title", "Installing Cartouche again") }
    static var memoryReinstallInstallingMessage: String { s("memoryReinstall.installing.message", "Cartouche goes to the home screen for iOS to install it again. Open it again in a few seconds.") }
    static var memoryReinstallFailedTitle: String { s("memoryReinstall.failed.title", "The reinstall did not go through") }
    static var memoryReinstallWaitsForTunnel: String { f("memoryReinstall.waits.tunnel", "Cartouche installs itself again through %@, which was not connected. Connect it: Cartouche then starts the reinstall again by itself.", vpnName) }
    static var memoryReinstallDoneTitle: String { s("memoryReinstall.done.title", "Increased Memory Limit is active") }
    static var memoryReinstallDone: String { s("memoryReinstall.done", "Cartouche installed itself again with it: iOS now gives Cartouche and its games more memory.") }
    static var memoryReinstallWithoutTitle: String { s("memoryReinstall.without.title", "Still without Increased Memory Limit") }
    static var memoryReinstallWithout: String { f("memoryReinstall.without", "Cartouche opened again without it. Try again from Setup, with %@ on. If it stays this way, copy the report.", vpnName) }
}
