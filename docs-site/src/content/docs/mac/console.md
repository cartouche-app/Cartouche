---
title: The console on the Mac
description: Cartouche's console on the Mac, playing your games there with your newest saves, and the same storage as your iPhone.
sidebar:
  order: 3
---

**Console**, at the top of the window or <kbd>⌘</kbd><kbd>1</kbd>, shows Cartouche's console, as on the iPhone: your games built for this Mac, with their covers, the game in focus with **Play**, and its sheet beside it.

![Cartouche's console on the Mac](../../../assets/screens/mac-console.webp)

## Playing on the Mac

**Play** starts the game at once, full screen, Cartouche's window behind it, with your newest saves. <kbd>⌃</kbd><kbd>⌘</kbd><kbd>F</kbd> puts it in a window. When the game ends, Cartouche comes back in front.

- **Game settings** opens the game's settings on its sheet, as on the iPhone, with the Mac's own: display mode, Fullscreen or a window, and controllers.
- **Motion**, in those settings, says what the game follows when you [aim or tilt by motion](/iphone/game-settings/#motion): **Automatic**, your controller if it has a gyroscope, **The right stick**, for one that has none, or **Off**. As you play, <kbd>⇧</kbd><kbd>⌘</kbd><kbd>G</kbd> in the game's window passes the right stick from the camera to the motion, and back.
- The game speaks your Mac's language when it has it, until you choose one.
- A game your NAS keeps that is not on this Mac yet shows too: **Install from the NAS** installs it, then **Play** starts it. **Stop**, on its card, ends an install: what was copied is erased, and the version you already had on this Mac stays playable. The menu beside **My library** shows them all, only those **Installed** on this Mac, or only those **Not installed**, as on the iPhone.
- **Remove from this Mac** puts its app in the Trash; the game stays in your games folder.
- When the last controller disconnects during a game, the game pauses 3 seconds later and Cartouche comes back in front, saying so. A controller connected again brings the game back; so do **Resume**, and the game brought to the front from the Dock. **System › While a game runs** turns it off.

The sheet also says how long you played the game on this Mac and whether it runs here.

## Your saves on the Mac

The Mac keeps the saves of the games played there in step with your saves folder, as the iPhone does: the newest copy comes before a game starts, and the Mac's saves go a few seconds after the game saves. When both sides changed, the saves written last win and the others are kept as a copy. Every profile of the game goes with them, with the room the game made for each, and the shaders it prepared come back, as on the iPhone. The sheet shows them, with **Sync with … now** and **Put back a copy**, and brings in a save from your console as on the iPhone. **Put back a copy** also lists, under **On this Mac**, the copies each game makes of its saves as it starts, to go back to the start of a game ([Your saves](/iphone/saves/)).

When your saves folder has been away for three days, such as a NAS that is off, the console's home says so, and opens the Storage page, which says why. The saves go as soon as it is there again.

This Mac's copy of a game your NAS keeps stays out of Time Machine: it comes again from the NAS. The game's saves still go in.

Without a saves folder of your choice, Cartouche for Mac keeps the saves in its own folder, on this Mac alone: once your first game is over, the console's home offers to choose one, on iCloud Drive or your NAS, and its × takes the offer away for good.

## Mods

A game's sheet has **Mods** on the Mac too, as on the iPhone ([A game's sheet](/iphone/game-sheet/#mods)): add a mod from a folder or a ZIP on this Mac, turn it on or off and set the order. A mod that changes the game's code too, with an `exefs` folder of plugins, works on the Mac: Cartouche prepares its code for this Mac's build of the game as you add it, with nxnative, and again before the game starts once it was built anew. Under the mod, the sheet says whether its code is prepared; if nxnative could not prepare it, the mod stays out of the game, and the sheet says why, with **Prepare again** and **Copy the report**. This takes nxnative set up by the Builder. A mod that replaces the game's own code, its `main`, does not work. With a saves folder on one of your connections, they follow you to your iPhones and iPads, in the same order and each on or off as here, and theirs come here.

## Cheats

A game's sheet has **Cheats** on the Mac too, as on the iPhone ([A game's sheet](/iphone/game-sheet/#cheats)): add the game's cheat file from this Mac, as its `.txt`, its folder or its ZIP, and tick the cheats you want. On the Mac, a cheat that changes the game's code works too. With a saves folder on one of your connections, they follow you to your iPhones and iPads, ticked as here: a cheat that changes the game's code stays off there, and ticked here. A cheat that runs once, from a file nxnative's `cheat_anchor.py` made, applies while the game plays: in the game's menu bar, choose **Cheats › Show Cheats Window** (⇧⌘C), then **Apply**.

A cheat file is made for one version of the game: built anew from another version, the game keeps its cheats under **Other versions of the game**, which nxnative does not run. On the page of a version that has none, **Make them from the file of version …** has nxnative's `cheat_anchor.py` make that file for the version installed, with the game's code of both versions, which Cartouche finds among the game's files in your dumps folder: its dump, its ZIP, or its NSP or XCI with your `prod.keys`. It can take a few minutes. Your ticks and the values you typed go with them, and a cheat whose place is not found in this version is listed under **Not in this version**. With a saves folder, the new file follows you to your iPhones and iPads, which cannot make it.

## Amiibo

A game's sheet has **Amiibo** on the Mac too, as on the iPhone ([A game's sheet](/iphone/game-sheet/#amiibo)): add the `.bin` files of your own figures from this Mac, and choose the one the game finds on its reader as it starts, or, while it runs, place one on its reader from the console, as the game window's Amiibo menu does. With a saves folder, your amiibo and the one each game starts with follow you between this Mac and your iPhones and iPads; without one, they stay on this Mac.

## Album

A game's sheet shows its **Album** on the Mac too, as on the iPhone ([A game's sheet](/iphone/game-sheet/#album)): the pictures the game saved from its photo mode, which nxnative keeps in the Pictures folder of this Mac, under `nxnative`, in a folder for each game. **Save to Photos**, **Share** and **Show in Finder** for each picture or all of them; **Delete** puts a picture in the Trash.

## System

**System**, on the console's dock, opens the iPhone's System page with this Mac's own sections:

- **Your first game:** the guide, in this Mac's three steps: the setup assistant, a game built for this Mac, and that game played.
- **Storage:** your connections, the same as your paired iPhones', and the Mac's games and saves folders ([below](#the-same-storage-as-your-iphone)).
- **Open the Builder**, with its settings.
- **While a game runs:** **Pause when the controller disconnects** ([above](#playing-on-the-mac)).
- **Your console's files:** the Mii heads and your Miis, added once from your console as on the iPhone ([The System page](/iphone/system/#your-consoles-files)), in nxnative's own folder on this Mac, which every game reads.
- **This Mac:** its model, chip and macOS, and whether its graphics chip has what nxnative needs.
- **Updates:** Cartouche for Mac's, with **Check for an update** and **Install updates by itself**.
- **Game measurements**, **Licences** and **Report a problem**, as on the iPhone.

## The same storage as your iPhone

Your paired iPhones and the Mac keep the same connections to your storage, passwords included: a shared folder, an S3 bucket, an FTP or SFTP server or your Google Drive added on one comes to the other. The games folder and saves folder you choose on either are kept by both.

![The Storage page of the console on the Mac](../../../assets/screens/mac-console-storage.webp)

When the games folder chosen on the iPhone is on one of your connections, the Builder sends it each game it builds, one at a time, so that your iPhone finds them even while the Mac sleeps.
