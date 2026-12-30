---
title: The console
description: Cartouche's home, All games and its filters, and how to move around by touch or with a controller.
sidebar:
  order: 1
---

Cartouche opens on its console: your games, large, on one shelf, with their official covers. The game in focus shows everything you need to play it, and the rest of Cartouche is one step away.

![Cartouche's home on an iPhone](../../../assets/screens/iphone-home.webp)

## The home

- **My library:** your games, installed or in your games folder, then **Import** and **All games**. When some are installed and others are not, the menu beside its title shows them all, only those **Installed**, or only those **Not installed**, still on your Mac, in your games folder or in Cartouche Cloud. Cartouche keeps your choice; <kbd>L</kbd> and <kbd>R</kbd> change it with a controller.
- **The game in focus:** its name, platform, genre and status on this iPhone, the time you played it and the space it takes. **Play** starts it, **Details** opens its [sheet](/iphone/game-sheet/). When your games folder holds a newer build, **Update** installs it, saves kept.
- **The dock:** **All games**, **Import** and **System**. It sits at the bottom when the iPhone is upright, and in the top bar when it is sideways.
- **The top bar:** a controller when one is connected, and, in the last three days of Cartouche's signature, the days left.

A line under the game's status says what is left to do, such as a setup to finish, and goes away once the game is ready to play.

![The home with the iPhone sideways](../../../assets/screens/iphone-home-landscape.webp)

## All games

**All games** lists every game that has a profile in nxnative, yours first, each with its status under its cover. Search by name or title ID, and filter by **All**, **My library**, **On iPhone**, **On Mac**, **In bring-up** or platform.

![All games, with its filters](../../../assets/screens/iphone-library.webp)

A game you do not have shows only **Import my copy**: Cartouche never offers a download. A game in your games folder that is not installed yet shows **Install from** that place.

| Under its cover | What it means |
| --- | --- |
| **Ready** | Your game, installed, with nothing in the way. |
| **Paused** | It waits behind Cartouche, where you left it. |
| **Update** | A newer IPA of it is in your games folder: updating keeps your saves. |
| **In storage** | Its IPA is in your games folder: install it to play. |
| **In Cartouche Cloud** | Cartouche Cloud built it for you: install it to play. |
| **On iPhone** | nxnative plays it on the iPhone and the Mac. |
| **On Mac** | nxnative plays it on the Mac, and nobody has reported it on an iPhone yet. |
| **In bring-up** | nxnative is still bringing it up: it may not start yet. |
| **Not tried** | nxnative's profile does not say where it plays yet. |

A game's sheet says how it should run on your model:

| On its sheet | What it means |
| --- | --- |
| **Runs on this iPhone** | Other players' results on your model say it is playable. |
| **Not tried on this iPhone yet** | No result on your model yet. |
| **Not recommended on this iPhone** | It needs more memory than Cartouche has here, or players found it does not run. |
| **Not supported on this iPhone** | Its iOS version or graphics chip is missing. |

## Touch and controller

Touch and a game controller both drive every screen, and each button shows the controller's button for it.

| | Touch | Controller |
| --- | --- | --- |
| Move the focus | Tap a cover | D-pad or stick |
| Play, or the main action | **Play** | <kbd>A</kbd> |
| A game's sheet | Tap the game in focus, or **Details** | <kbd>X</kbd> |
| All games | **All games** | <kbd>Y</kbd> |
| Change the filter | Tap a filter | <kbd>L</kbd> <kbd>R</kbd> |
| System | **System** | <kbd>Menu</kbd> |
| Back, or close a page | **Done** | <kbd>B</kbd> |

A long press on one of your games offers **Play**, **Details**, **Uninstall**, and **Update from** your games folder when it holds a newer build.

## Import my copy

**Import** opens Files: choose the IPA of a game you built from your own copy, on your iPhone, iCloud Drive, a USB-C drive or a network share. Cartouche reads it where it is, installs it with a progress bar, then opens its sheet. An IPA nxnative built without its game files installs with the `romfs.img` beside it; when Cartouche cannot read it there, the message offers **Choose the romfs.img**: pick it in Files, and the install goes on with it.

Files lets you choose any file. When the one you choose is not an IPA, Cartouche says what it is: your copy of the game as it comes from your console (`.nsp`, `.xci`…), which your Mac makes into an IPA with Cartouche, or, with no Mac, Cartouche Cloud, and the message offers **How to get a game**; or a ZIP that holds an IPA, to unpack in Files first. A file you open with Cartouche from another app, such as Files, or by AirDrop, installs the same way.

An IPA that is not an nxnative game goes to **System › Other installed apps**: the console shows games only.

:::note
Cartouche lists what it can run, never where to get a game. The only games it downloads are those [Cartouche Cloud](/cloud/) built for you, from the copy you sent it.
:::
