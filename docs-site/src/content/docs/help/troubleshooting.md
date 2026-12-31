---
title: Troubleshooting
description: What to do when Cartouche cannot renew itself, a game does not install or start, your storage does not answer, or your Mac does not build.
sidebar:
  order: 1
---

Under each error, Cartouche says why and what to do, and **Copy the report** gives whoever helps you what they need. On the iPhone and the iPad, [**System › Check my installation**](/iphone/system/#check-my-installation) goes through everything Cartouche needs, and puts a button under what is wrong. Here are the most common cases.

## Signature and renewal

**Cartouche no longer opens.** Its signature expired: a free Apple account signs apps for seven days, and Cartouche was not opened in its last 3 days, nor renewed at night. Install it again with the [Cartouche Installer](/installer/), over this copy, with the same Apple account: your games and saves stay. Then make the [nightly automation](/iphone/system/#renewing-every-night).

**The home says "The certificate no longer works."** iOS no longer accepts it, perhaps after an install from another computer. Sign in again with your Apple account: Cartouche takes a new one.

**The home says "Set up WireGuard."** Cartouche renews itself through WireGuard's tunnel, which it has not seen working on this iPhone yet. Tap that line: the page it opens says whether the tunnel is up, and how to add Cartouche's tunnel and turn it on in WireGuard. The line goes away once the tunnel has worked.

**Apple says the session expired.** Cartouche can no longer renew or update itself until you sign in again: choose **Sign in again** on the System page, with the same Apple account. Your games and saves stay.

**Cartouche says "No Apple ID is signed in: Cartouche cannot renew itself."** You deleted Cartouche and installed it again, or this is your second iPhone or iPad: the keychain, which iCloud shares between them, still holds your Apple account, but Cartouche is not signed in here. It then signs in by itself, once, when its tunnel is on, and Apple may ask you for a code. If it does not, sign in from **System › Setup**, with the same Apple account: until then, Cartouche cannot renew or update itself. Your games keep playing.

**Apple answers "Your account information was entered incorrectly" (-20970).** Check the Apple account and the password you typed. If Cartouche is older than 0.25.0 (**Version**, on the System page), they are not the problem: Apple has refused every sign-in from these versions since 25 December 2026, and they cannot update themselves without signing in. Install Cartouche again over this copy with the newest [Cartouche Installer](/installer/), with the same Apple account: your games and saves stay.

**Apple asks for an app-specific password.** Do not create one: it does not work in Cartouche. Sign in again with your Apple account's own password, which often goes through at the next try. If Apple asks for one again, try again the next day.

**Apple revoked the certificate.** Most likely another app or computer took a new one with the same Apple account. Cartouche can no longer renew itself with it: install Cartouche again over this copy with the Cartouche Installer, with the same Apple account.

**A part of the app is missing.** Cartouche says so as it signs in, renews or updates itself. Install it again over this copy with the Cartouche Installer, which puts it back. If your own SideStore installed Cartouche, tap **Install again from SideStore** instead, and choose **Keep App Extensions (Use Main Profile)** when SideStore asks.

**Cartouche says its IPA for SideStore was installed without its app group.** Some signing apps leave out the app group Cartouche's sign-in needs. Install Cartouche with the [Cartouche Installer](/installer/) from a computer instead, or, with your signing app, sign the IPA for your own certificate, `Cartouche-<version>-Own-Certificate.ipa`, from Cartouche's releases on GitHub.

**The pairing file is missing.** In the Cartouche Installer, **Put the pairing file in Cartouche again**.

**AltStore installed Cartouche.** AltStore gives Cartouche neither the pairing file nor its certificate. Install Cartouche again over this copy with the [Cartouche Installer](/installer/), with the Apple account AltStore uses: your games and saves stay.

**The renewal did not go through.** Check that WireGuard is connected, with Cartouche's tunnel on, or that LocalDevVPN can connect if you have it, then **Renew now** on the System page, which says why it failed.

![A renewal that failed, on the System page](../../../assets/screens/iphone-system-renewal-failed.webp)

**The nightly automation does not run.** **Renew every night**, on the System page, says what it saw. In Shortcuts, check that the automation is still there, on, set to **Run Immediately**, at a time when the iPhone is charging and online, and that it runs **Refresh All Apps**, Cartouche's and not LiveContainer's. With WireGuard, check that **Wi-Fi** is on under **On-Demand Activation**, in Cartouche's tunnel; with LocalDevVPN, that **Enable LocalDevVPN** comes before **Refresh All Apps**.

## Games

**A game does not install: not enough room.** Cartouche says how much the game takes and how much is free. Free some space, then install it again.

**The install did not finish.** Cartouche closed before the game was installed, and what was copied of it is erased. Start the install again, without closing Cartouche in the app switcher before it is done. To end an install yourself, tap **Stop** under how far it has gone.

**The IPA is damaged.** It ends early, or a file changed since it was made, as when a copy stops before the end. Copy it again from where it was built.

**Cartouche says the file is your copy of the game, or not an IPA.** Cartouche installs a game from its IPA, which nxnative makes from your own copy of the game. Tap **How to get a game** in the message: your Mac builds it with Cartouche, or, with no Mac, Cartouche Cloud does. See [Your first game](/start/first-game/). A ZIP that holds an IPA has to be unpacked first: tap it in Files, then import the IPA.

**The game was built without its game files.** Tap **Choose the romfs.img** in the message and pick, in Files, the `romfs.img` nxnative wrote with this IPA: the install goes on with it. Or put it beside its IPA in your games folder, then install the game from there.

**A game crashed.** It stopped on an error, its own or nxnative's: start it again. If it happens again, build it again with the latest nxnative, in Cartouche for Mac ([When nxnative improves your games](/mac/builder/#when-nxnative-improves-your-games)) or on Cartouche Cloud ([Build a game](/cloud/#build-a-game)): that is often what fixes it. If it still crashes, send whoever helps you the report, with **Copy the report** in the message, and the game's log, with **Share the log** on its sheet.

**The game closes as it starts since its last build.** The nxnative it was built from may crash it. Once the sessions of Cartouche's players show it, Cartouche for Mac says **Crashes as it starts** on the game: rebuild it there, then update it on your iPhone. See [When nxnative improves your games](/mac/builder/#when-nxnative-improves-your-games).

**The game closes as it starts, on an iPhone 15 or earlier.** nxnative needs a graphics chip that reads BC textures. Cartouche for Mac builds your games from nxnative-nobc for such an iPhone once they are paired: see [Build for each of your iPhones](/mac/builder/#build-for-each-of-your-iphones). On Cartouche Cloud, send the game again for an iPhone 11 to 15 ([Build a game](/cloud/#build-a-game)).

**iOS closed the game.** Near its memory limit behind the console, the game then starts in Cartouche's place, with all of Cartouche's memory. The game's sheet says whether it fits your iPhone. Otherwise, your progress is kept up to its last save.

**A game has no Home button.** On the screen, the button hides after a few seconds: touch where it was, at the bottom in the middle. If it does not come back, save your game, then close Cartouche in the App Switcher and open it again. A game that starts in Cartouche's place has the button too, but **Back to Cartouche** then closes the game: see [A game that needs more memory](/iphone/playing/#a-game-that-needs-more-memory).

**The game is not signed.** Sign it again by starting it once more; if it still fails, install it again from its IPA.

## Storage

**A place is offline.** It does not answer from where the iPhone is. At home, check its address and that the iPhone is on your Wi-Fi or your VPN. Away, turn on Tailscale. Your games play as ever, and your saves wait.

![A place that does not answer](../../../assets/screens/iphone-home-offline.webp)

**Tailscale is off.** WireGuard or LocalDevVPN turned it off as it connected, as iOS keeps one VPN at a time: open Tailscale to turn it on again. With LocalDevVPN, add its **Connect** action to the nightly automation.

**Google Drive asks to sign in again.** While your Google Cloud project is in testing, Google ends the sign-in after 7 days: **Sign in to Google again** on the Storage page.

**Cartouche does not find your Mac.** On the Mac, open Cartouche, with **Share with Cartouche on the iPhone** on. On the iPhone, allow Cartouche in **Settings › Privacy & Security › Local Network**. Be on the same Wi-Fi, or plug the iPhone into the Mac.

**The Mac cannot find its games folder.** It is on a drive that is no longer plugged into the Mac, or on a NAS the Mac lost. Plug the drive in again. A NAS comes back by itself as your iPhone asks the Mac for your games; if it does not, check that it is on, then click **Connect the NAS again** in the Builder's **Library**. If you moved the folder, choose it again in Cartouche on the Mac, in **Settings › Folders**. Your library keeps its games meanwhile.

## Cartouche for Mac

**macOS cannot check the app.** The first time only: **System Settings › Privacy & Security**, then **Open Anyway** beside Cartouche.

**A build fails.** The error under the game in **Builds** says what to do: free room on a full disk, copy damaged game files again from your console, choose newer `prod.keys`, add an update your dumps lack, or update Xcode from **This Mac's tools**. A game whose build failed is tried again when nxnative, its files or your `prod.keys` change; **Build again** tries now.

## Still stuck?

See [Getting help](/help/support/).
