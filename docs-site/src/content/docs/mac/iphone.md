---
title: Your iPhone and your Mac
description: Pair your iPhone with Cartouche for Mac, on Wi-Fi, by cable or away from home, install your games from the Mac, and drive its builds from the iPhone.
sidebar:
  order: 4
---

Paired once, your Mac becomes a storage place of Cartouche on the iPhone: Cartouche installs your games from it and keeps your saves there, encrypted on the way. And the iPhone drives the Mac's builds.

## Pair them

1. On the Mac, in the Builder's **iPhone** page, turn on **Share with Cartouche on the iPhone**.
2. On the iPhone, in **System › Storage**, choose **Add your Mac**, then your Mac under **Macs nearby**. The first time, allow Cartouche to find devices on your local network.
3. Both screens show six digits: when they are the same, click **Allow** on the Mac.

<div class="screens">

![Macs nearby](../../../assets/screens/iphone-storage-mac-nearby.webp)

![The six digits both screens show](../../../assets/screens/iphone-storage-mac-code.webp)

</div>

The Mac shares two folders, and nothing else of it can be reached: **Games**, your games folder, wherever it is, on the Mac or on your NAS; and **Saves**, the folder you choose for the copies of your saves. The key the two share never crosses the network, and every message is encrypted.

## On Wi-Fi, by cable, or away from home

- **By cable:** plug the iPhone into the Mac, and it reaches the Mac through the cable, with no Wi-Fi. **Add your Mac** lists that Mac first, **By cable**. The iPhone must trust the Mac, as the Finder asks once.
- **A game of your NAS, through the Mac:** while the iPhone is plugged into a Mac that reaches your NAS, FTP or SFTP server on its Ethernet, a game of your games folders there comes through the Mac and the cable, with nothing to set. The install's screen then says **By cable, through the Mac**. On its Wi-Fi, the Mac lets the iPhone read the NAS itself.
- **On your Wi-Fi:** the iPhone finds the Mac by itself, or at the address it last reached it at, through your VPN too. The Mac stays awake while an iPhone is connected.
- **Away from home:** with Tailscale on the Mac and on the iPhone, signed in to the same account, the iPhone reaches the Mac through Tailscale. A Mac never met on your Wi-Fi pairs by its Tailscale name or address, under **Add your Mac › By its address**.

The Mac answers while Cartouche is open on it.

## Cartouche renewed by your Mac

Cartouche opens for seven days at a time on your iPhone, then needs renewing. Cartouche for Mac renews it for you, by the cable or on your Wi-Fi, with or without the sharing above, and without WireGuard or LocalDevVPN:

1. In the Builder's **iPhone** page, under **Renewing Cartouche**, click **Sign In…**, sign in with the Apple Account you installed Cartouche with, then type the code Apple sends.
2. Plug the iPhone into the Mac, and trust the Mac if it asks. To reach it on your Wi-Fi as well, turn on Wi-Fi sync for it in the Finder.

From then on, the Mac looks at the iPhones it reaches every half hour while it is open, its window or its menu bar, and renews Cartouche in its last two days, or once it has expired. **Renew** does it at once. A renewal installs nothing again: Cartouche keeps its games, its saves and its increased memory, and shows its new date at its next start.

Your password goes to Apple alone, once: the Mac keeps only the session Apple gives in return, so it never asks for your password when it opens, builds or plays. Once Apple ends that session (a sign-in elsewhere, a new password, or the days Apple gives it) and a renewal is due, a notification, one a day at most, says to sign in again on the **iPhone** page. The Mac leaves alone a Cartouche installed with another Apple Account, and one that does not say which Apple Account installed it, as another tool may install it under Cartouche's own identifier.

### When its certificate is gone

A Cartouche whose certificate is no longer on your account, revoked by another computer or app with the same Apple Account, opens again only with an install over it. The Mac does it as the Cartouche Installer updates Cartouche: the newest version, from Cartouche's releases on GitHub, signed with your Apple Account and a certificate of this Mac's, *Cartouche for Mac*. Cartouche keeps its games, its saves and its increased memory. The Mac does it by itself once Cartouche has expired, so that no game is playing then; before, a notification says so once, and **Reinstall**, on the **iPhone** page, does it at once. It takes a minute or two, and the page shows how far it is.

The Mac never revokes a certificate. If your account already has as many as Apple allows, it installs nothing and says so: revoke one you no longer use in the Cartouche Installer's **Certificates** page, and the Mac tries again.

## Drive the Mac's builds from the iPhone

![The Mac's builds, on the iPhone](../../../assets/screens/iphone-mac-builds.webp)

- Each game's sheet shows **Builds on** your Mac: building, with how far and the time left, waiting its turn, up to date, improved by nxnative, crashing as it starts, or failed and why. Its button asks the Mac to build it, now or after the batch running, or stops its build.
- **System › Builds on** your Mac shows all its builds, as its own window has them: **Build what is due**, **Stop all**, the queue with **Remove**, the builds that failed, **Follow** for each game, and **Build what is due every night** with its time.

![A game building on the Mac, from its sheet on the iPhone](../../../assets/screens/iphone-sheet-mac-building.webp)

The Mac's folders, its tools and its settings stay on the Mac.

## The same connections

Once paired, the iPhone and the Mac keep the same connections to your storage, passwords included: one you add, change or remove on either comes to the other. See [The same storage as your iPhone](/mac/console/#the-same-storage-as-your-iphone).

## Keep both up to date

Cartouche on the iPhone and Cartouche for Mac speak to each other: when one is much older, the iPhone says to update both. Cartouche for Mac updates itself; an old Cartouche for Mac that no longer finds its updates gets the link from the iPhone, in **System › Builds on** your Mac.
