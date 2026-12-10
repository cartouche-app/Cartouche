# Getting started

*Français : [getting-started.fr.md](getting-started.fr.md)*

The documentation for players gives the same steps with every screen, in English, French, Spanish and German: <https://docs.cartouche.cloud/start/install/>.

From nothing to your first game on your iPhone or iPad, in four steps. Cartouche provides no game: you build each of yours on your Mac, or Cartouche Cloud builds it for you, from your own copy, dumped from your own console. In Cartouche, the guide **Your first game** takes you through the same steps, and ticks each one by itself once it is done.

## What you need

- **An iPhone or an iPad:** an iPhone 15 Pro or newer, or an iPad with an M1 chip or newer, on iOS or iPadOS 26 or later. The bigger games need a 12 GB iPhone.
- **A Mac or a Windows PC, once,** with a cable for the iPhone or iPad, to install Cartouche.
- **A Mac with Apple silicon** (M1 or later) on macOS 26.6 or later, to build your games and to play them on the Mac too, with Xcode 27.2, free from Apple, and room for the builds. With no Mac, [Cartouche Cloud](https://build.cartouche.cloud/) builds them for you, from the copy you send it from a computer; a build that works is paid for in credits, one that fails costs nothing.
- **An Apple account** (Apple ID): a free one is enough.
- **Your games,** copied from your own console, and for a Switch game your console's keys (`prod.keys`).

## 1. Install Cartouche on your iPhone or iPad

On an iPad, every step is the same, with the iPad in place of the iPhone.

1. On the iPhone, install [WireGuard](https://apps.apple.com/app/wireguard/id1441195209) from the App Store. Cartouche signs in and renews itself through it, with a tunnel of its own that its setup adds to WireGuard; its traffic never leaves the iPhone. LocalDevVPN is no longer on the App Store: if you have it already, keep it, and Cartouche goes on connecting it by itself.
2. On the computer, download the **Cartouche Installer**: [for a Mac](https://cartouche.cloud/download/#installer-mac), or [for a Windows PC](https://cartouche.cloud/download/#installer-windows), which also needs **Apple Devices** from the Microsoft Store. Each link starts the download at once. The installer is not notarized: on a Mac, open **System Settings › Privacy & Security** and click **Open Anyway** next to it, once; on Windows, **More info › Run anyway** ([installer/README.md](../installer/README.md#download-and-first-open)).
3. Plug in the iPhone and unlock it; the first time, tap **Trust** on the iPhone and type its passcode. In the installer, sign in with your Apple account, then install. It puts Cartouche on the iPhone with its certificate, its memory capability and the pairing file.
4. On the iPhone, the first time only: in **Settings › General › VPN & Device Management**, trust your Apple account; if iOS asks for it, turn on **Developer Mode** in **Settings › Privacy & Security**, and restart.
5. Open Cartouche: its guide opens by itself. **Set up WireGuard**: **Add Cartouche's tunnel**, choose WireGuard among the apps and allow its VPN configuration, then turn the Cartouche tunnel on in WireGuard, and, to keep it on, turn on **Wi-Fi** under **On-Demand Activation** in its **Edit** page. With LocalDevVPN, **Connect LocalDevVPN** connects it and brings you back to Cartouche. Then sign in with the Apple account you gave the installer, and type the code Apple sends: Cartouche takes its certificate, and from then on renews itself every week, without the computer.

## 2. Build your game on your Mac

The guide's **Send the steps to my Mac** sends the Mac [the page of Cartouche for Mac](https://cartouche.cloud/#builder) of Cartouche's site, by AirDrop or Messages: its **Download Cartouche for Mac** gives the disk image, and the steps below take it from there. No Mac? **No Mac: Cartouche Cloud** opens the page of Cartouche Cloud, which builds your game for you ([below](#no-mac-cartouche-cloud-builds-it-for-you)). Your games are IPAs already? **I have my own IPAs already** opens Files, and the IPA you choose installs. Your games are built already, on your NAS for instance? **No thanks** skips this step, and the guide goes on to your games folder.

1. On a Mac with Apple silicon and macOS 26.6 or later, [download Cartouche for Mac](https://cartouche.cloud/download/#builder), open the disk image and drag **Cartouche** onto **Applications**.
2. Open Cartouche from Applications. The first time, macOS says it cannot check it, as it is not signed by Apple: in **System Settings › Privacy & Security**, click **Open Anyway** beside Cartouche, once.
3. Its setup assistant sets up the Mac with you, a step at a time. Nothing is chosen for you, and each choice can be changed later in the settings ([builder/README.md](../builder/README.md#install)):
   - **This Mac's tools:** **Get everything ready** installs what nxnative builds with. Xcode 27.2, free from Apple, comes from the App Store, which the app opens for you, or from [Apple's developer downloads](https://developer.apple.com/download/all/) while the App Store offers another version; Homebrew asks for your Mac's password; the rest installs in the background, while you go on to the next steps.
   - **Your dumps** and **Games folder:** the folder of your dumps, with their packages (`.nsp`, `.xci`, `.nsz`, `.xcz`, a Switch 2 game's `.nup`) or their dumps, loose or one folder per game, which the builder only reads; then where your games' IPAs go, on the Mac or on your NAS; and under **Keys**, `prod.keys`, your console's keys, for packages.
   - **iPhone:** turn on **Share with Cartouche on the iPhone**, for Cartouche to install your games from the Mac.
4. Choose **Builder** at the top of the window, which opens on Cartouche's console the first time, then in **Library**, open your game and choose **Build**. A large game's first build takes hours; the next ones reuse its build folder. A game you follow is built again when nxnative improves it: **Rebuild what is due** builds them, and with **Build what is due every night**, in the settings, the Mac does it at night. Cartouche then offers you the update.
5. Each game is built for the iPhone and iPad, and for this Mac too, unless you turn one of the two off under **Built for**. On its sheet, **Play on this Mac** starts it on the Mac, with your newest saves ([builder/README.md](../builder/README.md#playing-on-this-mac)). **Console**, at the top of the window or ⌘1, shows them in Cartouche's console, as on the iPhone, with **Play** too ([builder/README.md](../builder/README.md#cartouches-console)).

### No Mac? Cartouche Cloud builds it for you

[Cartouche Cloud](https://build.cartouche.cloud/) builds your game with nxnative on a Mac in the cloud, for you alone, from the copy you send it, then installs it on your iPhone. It provides no game.

1. On a computer, open [Cartouche Cloud's site](https://build.cartouche.cloud/), make your account and buy credits there: a build that works is paid for, one that fails costs nothing.
2. Send your own copy of the game: a package (`.nsp`, `.xci`, `.nsz`, `.xcz`, a Switch 2 game's `.nup`) with your console's keys (`prod.keys`), or a ZIP. Your browser opens the game on the computer and sends it alone: your keys never leave the computer. Your copy is deleted as soon as the game is built.
3. On your account's page, **Link Cartouche** gives a code valid ten minutes. In Cartouche, the guide's **No Mac: Cartouche Cloud**, or **System › Cartouche Cloud**, takes it under **Link this iPhone**; opened on the iPhone, that page fills it in for you with **Open in Cartouche**.
4. Cartouche follows the build, step by step, and an email tells you when it is done. The game built stays two days on Cartouche Cloud, for your account alone: the guide's last step and your library install it. Linked to Cartouche Cloud, the guide passes over the games folder.

## 3. Choose your games folder in Cartouche

In Cartouche, the guide's **Choose the games folder** opens the storage page. Your iPhone or iPad reads the games folder where it is, on your network:

- **On your Mac:** choose **Add your Mac**, then your Mac under **Macs nearby**; the first time, allow Cartouche to find devices on your local network. Both screens show six digits: when they are the same, click **Allow** on the Mac. Cartouche then installs your games from the Mac and keeps your saves there, encrypted on the way. The iPhone finds the Mac on your Wi-Fi, or through your VPN at the address it last reached it at. Away from home, with [Tailscale](https://tailscale.com/download) on the iPhone and on the Mac, signed in to the same account, it reaches the Mac through Tailscale; a Mac never met on your Wi-Fi pairs by its Tailscale name or address, under **By its address**.
- **On your NAS:** add it with its address, your user name and password, then choose the games folder. An SFTP or FTP server, an S3 bucket of yours or a folder in Files will do too, and so does your Mac's own File Sharing (SMB).
- **On your Google Drive:** choose **Add Google Drive**. Cartouche has no Google key of its own, so you make a client of yours once, for free, in Google Cloud: **Make your client, step by step** opens each page, with the bundle ID to copy. Paste the client ID, tap **Sign in with Google**, then choose the games folder in My Drive. While your Google Cloud project is in testing, Google ends the sign-in after 7 days: **Sign in to Google again** brings the Drive back, and your saves wait meanwhile.

Cartouche lists your games from there and offers their updates. A game nxnative built without its game files, as big games are with `--romfs separate`, comes as an IPA and a `romfs.img`: keep the two side by side in your games folder, whatever the letter case of its name, and Cartouche installs them together. The storage page says when one of them is there alone.

Not sure what to call the files? **How to name your games**, under the games folder on the storage page, shows with made-up examples which names Cartouche finds in your games folder and your saves folder, and which Cartouche for Mac finds in your dumps folder; on the Mac, the builder's settings open the same page, under **Folders**.

No games folder? Put the IPA in Files on the iPhone, by AirDrop for instance, and choose **Import an IPA instead**. With Cartouche Cloud, you need none: it installs the games it built for you.

## 4. Install your game and play

Your game shows in the guide's last step and in your library: **Install** installs it from your games folder, or from Cartouche Cloud, then its sheet opens with **Play**. Your first game is on your iPhone or iPad; the next ones go the same way, built on the Mac or by Cartouche Cloud, then installed.

## Afterwards

- **WireGuard:** Cartouche renews its seven-day signature through it, while it is connected: as you open Cartouche in its last 3 days, from the System page, or every night with the Shortcuts automation that page explains. With **Wi-Fi** on under **On-Demand Activation**, WireGuard connects by itself whenever the iPhone is on Wi-Fi. LocalDevVPN, where it is installed, Cartouche connects by itself when it needs it.
- **Every night:** Cartouche expires if you do not open it in the last 3 days of its signature. The setup's last step, **Renew every night**, shows the Shortcuts automation to make once, which renews it every night even while it stays closed, then says whether it ran and, if not, what to fix. Once your first game is installed, the home reminds you of it until the automation is made, or until you take the reminder off with its ×; Cartouche also asks then to warn you before its signature expires.
- **Tailscale:** iOS keeps one VPN at a time: while Tailscale is on, WireGuard is off, and Cartouche can neither renew nor update itself; leave Tailscale off at night. LocalDevVPN turns Tailscale off: with it and Tailscale on, Cartouche waits for its last 2 days to renew itself, and then says to turn Tailscale on again; add Tailscale's *Connect* action at the end of the nightly automation, and it turns on again by itself. A NAS with Tailscale too is reached by its name or its address there.
- **Your saves:** with a saves folder chosen on the storage page, Cartouche keeps each game's saves in step with it: they come when you install the game and before it starts, as after you install Cartouche again or play on another iPhone or an iPad, and go a few seconds after the game saves, after the game at the latest. Cartouche does the same on the Mac, before each game you play there and as it saves, with the saves folder on the Mac or on a share of your NAS the Mac mounts ([builder/README.md](../builder/README.md#playing-on-this-mac)).
- **Your iPhone's backup:** the games Cartouche installs stay out of it, in iCloud or on a computer, so that they do not fill your iCloud: each takes gigabytes, and installs again from your games folder. Their saves stay in the backup, and in your saves folder when you chose one. On the Mac, this Mac's copy of a game your NAS keeps stays out of Time Machine, the file on the NAS staying in your backups ([decision 153](decisions/153.md)).
- **A game from your Switch:** on your Switch, export the game's save with JKSV or Checkpoint, and put its folder or its ZIP on this iPhone or iPad, in Files. In the game's sheet, **Saves › Switch saves › Choose the exported save**, then **Continue this game here**: Cartouche checks that the save is the game's, keeps the one it replaces, which **Put back the game from before the import** brings back, and, with a saves folder, sends it there as the newest. The other way, **Make the ZIP for JKSV**: put the ZIP on the Switch's microSD card, in JKSV's folder of the game, and restore it in JKSV.
- **Updates:** Cartouche offers its new versions itself, and the update of a game when your games folder holds a newer build of it. Cartouche for Mac updates itself, when it builds nothing. Version 0.5.0 or older no longer finds its updates: [download Cartouche for Mac](https://cartouche.cloud/download/#builder) once more, and the new one updates itself. Cartouche on your iPhone sends your Mac the link too: **Send the link to** your Mac, in **System › Builds on** your Mac.
- **The guide:** the × on its card takes it off the home; **System › Your first game** opens it again whenever you want. Until you have a game, **How to get a game**, beside **Import my copy** on the home and on the sheet of a game, opens it too. On the Mac, the console's **System › Your first game** has this Mac's three steps: the setup assistant, a game built for this Mac, and that game played from the console.
- **Your Mac and your iPhone:** once paired, they keep the same connections to your storage, passwords included: one you add, change or remove on either comes to the other. In the console on the Mac, **System › Storage** shows them.
- **The certificate no longer works:** the home says so; sign in again. **Apple revoked the certificate,** as a renewal or an update found: the System page says so, and Cartouche no longer renews itself on it; the installer installs Cartouche again over this copy, with the same Apple account, which keeps your games and their saves. **A part of the app is missing,** LiveProcess, where the built-in SideStore runs: Cartouche says so as it signs in, renews or updates itself, and on the System page, and no longer renews itself; the installer installs Cartouche again over this copy, with the same Apple account, and puts it back. **The pairing file is missing:** the installer puts it in Cartouche again, or installs Cartouche again over this copy, which keeps your games and their saves.

Cartouche ships no games, no keys and no firmware, and never downloads them; Cartouche for Mac builds yours from your own files, on your Mac, into your own games folder ([LEGAL.md](../LEGAL.md)).
