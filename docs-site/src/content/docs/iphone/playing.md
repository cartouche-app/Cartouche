---
title: Playing
description: How a game runs behind Cartouche's console, the Home button, playing on a TV or with others, your music or podcast, upright or sideways, Siri, and installing and updating your games.
sidebar:
  order: 4
---

## The game waits behind the console

**Play** starts the game full screen, with Game Mode on: the most of the iPhone's processor and graphics chip, and your controllers with the lowest latency.

The **Home** button, at the bottom of the game's screen or on the controller, brings back the console without ending the game. The game stays paused where you left it:

- **Resume**, or the controller's Home button again, goes back to it;
- **Quit** ends it, once you have said so: progress since the game last saved is lost;
- **Play** on another game asks first, since one game runs at a time.

![A game paused behind the console](../../../assets/screens/iphone-home-paused.webp)

A few games write your save only as they close. When you quit one of them, Cartouche gives it the time: its screen comes back and says **The game is saving before it closes**, for 15 seconds at most. After 5 seconds, **Quit now** ends it without waiting. This takes a game built since 22 December 2026.

The on-screen Home button hides after a few seconds: touch where it was, at the bottom in the middle, to bring it back.

From iOS 27, iOS may keep the controller's Home button for Apple's Games, which then opens over the game: press both sticks of the controller in together and hold them for a second instead. A line says so as the game starts.

## If the controller disconnects

When the last controller disconnects during a game, because its battery ran out or its Bluetooth link dropped, the game pauses 3 seconds later and the console comes back, saying that the controller disconnected. Connect it again and the game comes back by itself. **Resume** goes back to the game without one, on the touch controls.

- A game you play on the screen alone, without a controller, never pauses for one.
- A controller that comes back within the 3 seconds pauses nothing.
- **System › While a game runs › Pause when the controller disconnects** turns it off.
- A game that starts in Cartouche's place pauses the same way, with a screen of Cartouche's over the game rather than the console, which says why and has **Resume**. If the controller went while the iPhone was locked or another app was open, the game pauses 3 seconds after you come back to it.

## A game that needs more memory

A game that needs more memory than it has behind the console starts in Cartouche's place instead, with all of Cartouche's memory: its sheet says so, under **Play**. The console closes while it runs. A game whose [**Microphone**](/iphone/game-settings/#microphone) is on starts there too: behind the console, iOS lets no game hear you.

Its **Home** button works there too, as do the controller's and both sticks held in for a second. The game pauses under a screen of Cartouche's, which gives you the choice:

- **Resume**, or the controller's Home button again, goes back to the game;
- **Back to Cartouche** closes the game, then opens Cartouche. Save your game first: progress since it last saved is lost. A game that saves as it closes has the same 15 seconds here.

A game that crashes there, or runs out of room on your iPhone, closes Cartouche with it. Cartouche says why as you open it again.

If iOS closes a game near its memory limit behind the console, Cartouche says so, and the game starts in Cartouche's place from then on. Its sheet then has **Try behind Cartouche again**, when it may fit there. **System › While a game runs › Keep Cartouche open behind the game** turns the console behind the game off for every game.

## On a TV

Connect the iPhone to a TV with a cable, or mirror its screen with AirPlay to an Apple TV or a TV that has AirPlay. The TV shows the game alone, as a console on its dock, and the controls stay on the iPhone. With the TV, the game stays sideways.

There is no Apple TV version: the iPhone runs the game and sends it to the TV.

## With others on the same Wi-Fi

In a game with a local multiplayer mode, several iPhones, iPads and Macs can play together, each player on their own device:

1. On each device, install the same game with the same update, and join the same Wi-Fi network. A guest network often keeps its devices apart.
2. On each, turn on **LAN play** in the [game settings](/iphone/game-settings/), in the **Controls** section. iOS asks whether Cartouche may find devices on your local network, unless you answered already: allow it.
3. Start the game on each and open its own multiplayer mode, which it may call local wireless or LAN play: one player creates the room, and the others join it.

If the others do not show, allow Cartouche in **Settings › Privacy & Security › Local Network** on each iPhone and iPad. On a Mac, macOS asks for the game itself the first time: allow it there too. nxnative has had **LAN play** since 2 December 2026, and has improved it since: a game that lacks it, or does not find the others, may do better once built again.

LAN play works within one Wi-Fi network, not over the internet, and not every game can play this way.

## Your music or podcast

A game stops the music or podcast you play in another app as it starts. To keep it playing under the game's sound, turn on **System › While a game runs › Keep other apps' sound**: it takes effect from the game's next start. The game still plays on silent, as before; a call or Siri interrupts both, as it interrupts any app's sound.

## Upright or sideways

Hold the iPhone or the iPad upright, and a game built since 4 November 2026 turns with it, its picture above its controls. A game built before is played sideways: it stays so on an iPhone, and Cartouche asks you to turn an iPad you hold upright. **Rotation**, in the [game settings](/iphone/game-settings/), keeps a game sideways or upright.

## Siri and the Home Screen

Say *"Play Stardew Valley in Cartouche"* to Siri, or use **Play a Game**, Cartouche's action in Shortcuts: the game starts as **Play** starts it. A shortcut of it added to the Home Screen gives the game an icon of its own. Each game's sheet shows how, under **Siri and Home Screen**.

The same page shows how to have the game start when your controller connects: an automation of Shortcuts, set off by the controller as a Bluetooth device, that runs **Play a Game**. Each time the controller connects, the iPhone unlocked, Cartouche opens and starts the game, even from another app. Joy-Con 2 and Pro Controller 2, which pair during the game, do not set it off.

## Installing and updating a game

A game in your games folder installs from its sheet or from the home, with **Install from** that place. The screen says how it comes, by cable, through Tailscale or over Wi-Fi, and how fast, with a tip when it could go faster.

![A game installing from the games folder](../../../assets/screens/iphone-installing.webp)

- You can leave Cartouche meanwhile: the Lock Screen and the Dynamic Island show how far it has gone, in a Live Activity.
- **Stop**, under how far it has gone, ends it: what was copied is erased, and a game you already had stays as it was.
- A dropped connection picks up where it stopped once the network is back.
- A newer build of a game in your games folder shows as **Update**: updating keeps your saves.
- A game built without its game files installs with the `romfs.img` beside its IPA in the games folder.

When something stops an install or a start, Cartouche says why and what to do, and **Copy the report** under the error gives whoever helps you what they need. See [Troubleshooting](/help/troubleshooting/).
