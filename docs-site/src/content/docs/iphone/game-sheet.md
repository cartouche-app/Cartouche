---
title: A game's sheet
description: What a game's sheet tells you, how it checks your iPhone, and everything it lets you do with your game.
sidebar:
  order: 2
---

Every game has a sheet: **Details** on the home, or <kbd>X</kbd> on a controller. It says whether the game runs on your iPhone or iPad, and gathers everything you can do with it.

![A game's sheet](../../../assets/screens/iphone-sheet-mine.webp)

## At the top

- **Play** and **Game settings** for your own game; **Resume**, **Game settings** and **Quit** while it is [paused behind the console](/iphone/playing/).
- **Install from** your games folder, for a game there that is not installed yet, or **Import my copy** for a game you do not have.
- **Update from** your games folder when it holds a newer build, with the build installed and the newer one.
- Under **Play**, for a game that [needs more memory than it has behind the console](/iphone/playing/#a-game-that-needs-more-memory), or whose [**Microphone**](/iphone/game-settings/#microphone) is on, a line says that it starts in Cartouche's place, and that going back to Cartouche closes it.

## What it tells you

- **The description**, yours or IGDB's. The iPhone translates it into Cartouche's language, with **Show the original** beside it.
- **Play time and size:** how long you played, how many times and when last; the space the game and its data take on this iPhone, and its IPA's size in your games folder.
- **What the game needs** against what this iPhone has: the memory, the iOS version and the graphics chip. When everything is there, it folds into one line, *This iPhone has what it needs*.
- **Testers' results**, those of your model first: how the game runs there, from what other players measured. Their notes are translated too.
- **Technical details:** the recommended settings, what nxnative says of the game, and the build installed.

On an iPhone whose graphics chip reads no BC textures (iPhone 15 and earlier), a game plays once it is built for it, from nxnative-nobc ([iPhone 11 to 15](/start/requirements/#iphone-11-to-15)). The sheet of a game you have no copy of says how that build would run, and who makes it. A copy built so says *Textures converted for this GPU by this game's build*; any other stops before its first image, and its sheet says so.

## What you can do

- **[Game settings](/iphone/game-settings/):** frame rate, render scale, handheld or docked, game language, and more.
- **[Saves](/iphone/saves/):** where they are kept, put back an older copy, or bring in a save from your console.
- **[Mods](#mods):** files that change the game's textures, texts, music or levels, turned on in the order you choose.
- **[Cheats](#cheats):** Atmosphère's cheat file for the game, with the cheats you want ticked.
- **[Amiibo](#amiibo):** one of your amiibo, from the `.bin` files of your own figures, on the game's reader as it starts, or while it runs.
- **[Album](#album):** the pictures the game saved from its photo mode, to keep in Photos or share.
- **Edit the game's info:** give your game a name, platform, genre, description and cover of your own, from Photos or Files. They stay on this iPhone. **Back to Cartouche's info** undoes them. A game outside nxnative's list, built with a fork for instance, finds its cover and genre on IGDB by its name.
- **Siri and Home Screen:** what to say to Siri, *"Play Stardew Valley in Cartouche"*, how to give the game its own icon on the Home Screen with the Shortcuts action **Play a Game**, and how to have it start when your controller connects.
- **Share the log:** the game's log, for whoever helps you, by Messages, Mail or AirDrop, or **Send to Cartouche**, which removes your paths, addresses and names first. To send it to Cartouche, tap what went wrong: **Crash**, **Freeze or endless loading**, **Picture**, **Sound**, **Slowness** or **All is well**. If none of them fits, write it. You see what goes before it goes.
- **Builds on** your Mac: with a Mac paired, where the game's build stands there, and a button to build it or stop it. See [Your iPhone and your Mac](/mac/iphone/).
- **Copy to** your games folder, and **Uninstall**, which asks whether its saves stay.

<div class="screens">

![Edit the game's info](../../../assets/screens/iphone-game-info.webp)

![Siri and Home Screen](../../../assets/screens/iphone-game-shortcuts.webp)

![A game's log, ready to share](../../../assets/screens/iphone-gamelog.webp)

</div>

## Mods

A mod changes a game's textures, texts, music or levels: the game reads its files in place of its own. **Mods**, on the sheet, says how many are on. **Add a mod** takes one from Files, as its folder or its ZIP, as mods are passed around: Cartouche keeps its `romfs` folder, wherever it is inside. A pick that holds several mods gives each of them, turned off.

- Turn each mod on or off. Where two change the same file, the one higher up wins: **Move up** and **Move down** set the order. Up to 16 can be on at once.
- Changes take effect at the game's next start. Quit the game first if it is paused behind the console.
- A mod added with another version of the game says so: a mod made for one version may not work with another.
- A mod that changes the game's code too, with an `exefs` folder, cannot work on an iPhone or an iPad: iOS runs only the code signed with the game. Cartouche says so and leaves it out. Cartouche on the Mac takes it ([The console on the Mac](/mac/console/)); one that comes from your Mac through your saves folder stays off here.
- With a saves folder, chosen in **System › Storage**, your mods follow you to your other iPhones, iPads and Macs, in the same order, each on or off as here: they go with the game's saves, and come when you install the game and before you play. A mod deleted here goes from your other devices too. Without one, they stay on this iPhone. **Delete** removes a mod and its files.

Cartouche downloads no mod: you bring your own.

## Cheats

A cheat changes values in the game's memory as it plays: lives, money, items. Cartouche reads Atmosphère's cheat files, the text files shared for a Switch, each named after the build of the game it is made for, such as `0123456789ABCDEF.txt`. **Cheats**, on the sheet, says how many are ticked. **Add cheats** takes the game's file from Files, as its `.txt`, or a folder or a ZIP that holds it, at its root or under `atmosphere/contents/<title ID>/cheats/`, as on a Switch's microSD card.

- Tick the cheats you want. A file's master code is always on: the other cheats may need it. A file with sections shows each section's cheats under its name.
- A file nxnative's `scripts/cheat_anchor.py` made for the version installed says more, in the `<build>.meta.tsv` it writes beside it, which **Add cheats** brings with the `.txt`: a cheat's note, under its name; an on and off pair, as one cheat to tick; a value you type under its cheat, within its bounds, from the game's next start, or the file's when you leave it empty; and a cheat that runs once, while the game plays, from nxnative's Cheats window on a Mac, which an iPhone cannot apply. The cheats it left out of this version are listed under **Not in this version**.
- Ticked cheats run from the game's next start. Quit the game first if it is paused behind the console. A cheat can make a game behave strangely: if it does, untick it, or **Untick them all**.
- A cheat file is made for one version of the game: the sheet lists the cheats of the version installed, and keeps the files of other versions apart, which work only with theirs. A `.txt` whose name does not say its version is taken for the version installed. When the version installed has none, Cartouche on your Mac makes it from another version's file, with nxnative's `cheat_anchor.py`, which cannot run on an iPhone, and it comes here through your saves folder ([The console on the Mac](/mac/console/#cheats)).
- On an iPhone or an iPad, only cheats that change the game's data work: one that changes its code stays off, as iOS runs only the code signed with the game. A cheat with an instruction nxnative does not run, or a line that is not code, stays off too, and says why.
- With a saves folder, your cheats follow you to your other devices, ticked as here. A cheat that changes the game's code, ticked on your Mac, stays off on this iPhone, and ticked for your Mac. Without a saves folder, they stay on this iPhone. **Delete these cheats** removes the file, here and on your other devices.

Cartouche downloads no cheat: you bring your own.

## Amiibo

An amiibo is a figure a game reads to unlock something: a costume, an item, a character. Cartouche reads the `.bin` files dumped from your own figures, the copy of the figure's tag, 520 to 572 bytes. **Amiibo**, on the sheet, says the one the game starts with. **Add amiibo** takes one or several files from Files, or a folder of them: you add them once, and every game can choose one.

- Choose the amiibo the game starts with, or **No amiibo**. The game finds it the first time it looks for one after it starts, once a session, as a figure placed on the controller then lifted.
- The choice takes effect at the game's next start. While the game is paused behind the console, **Place** puts an amiibo on its reader now, for when the game asks for one; place it again each time the game asks. **Take it off the reader** empties it. A game started before you added your first amiibo needs to be started again for that.
- What the figure keeps of its own does not come: its nickname, its Mii and its progress. The game sees it new, and keeps what it saves for it on this iPhone.
- A file that is not an amiibo's, or not of its size, stays out, and Cartouche says why.
- A game built before 30 November 2026 does not read amiibo: build it again.
- With a saves folder, chosen in **System › Storage**, your amiibo follow you to your other iPhones, iPads and Macs, and so does the one each game starts with: they come when you install a game and before you play. An amiibo removed here goes from your other devices too, and two of the same name added on two devices are both kept, one with a number after its name. Without a saves folder, they stay on this iPhone. **Remove** deletes one, for all your games.

Cartouche gives no amiibo file: you bring your own.

## Album

A game with a photo mode, or a camera of its own, saves its pictures to its album, as on a console. From its first picture, the sheet shows the newest in a row; **Album** opens them all, the newest first, and a picture in full, the next one a swipe away.

- **Save to Photos** keeps a picture in your library, dated when the game saved it; **Save all to Photos** keeps them all. The first time, iOS asks whether Cartouche may add to Photos: it only adds pictures, and never reads your library.
- **Share** sends a picture by Messages, Mail or AirDrop, or to another app; **Share all** sends them all.
- **Delete** erases a picture from this iPhone, after asking. A copy saved to Photos stays there.
- The pictures are kept with the game's saves on this iPhone, and erased with them: save them to Photos to keep them.

A game built with nxnative from before 23 November 2026 saves no picture: its photo mode's **Save** fails. Build it again with a newer nxnative to save them.

## Games outside nxnative's list

A game Cartouche has no sheet for still shows, as *No sheet yet*, and starts: Cartouche just cannot check what it needs. Its cover comes from IGDB by its title ID or its name.
