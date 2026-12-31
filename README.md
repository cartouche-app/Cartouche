# nxnative-nobc's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of the games built from [nxnative-nobc](https://github.com/mianmuhammadse/nxnative-nobc), a separate fork of nxnative by mianmuhammadse, from 2026-12-03 to 2026-12-30: on their iPhones and iPads whose GPU reads no BC texture, the sessions of the builds that convert those textures for it, and on the Macs that build from nxnative-nobc, summed up for its developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnative-nobcs-page).

679 game sessions of such builds from 27 installs, 168.7 hours of play. 233 of the 520 sessions that count name their commit.
Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. Each column means what it means on [nxnative's page](https://github.com/cartouche-app/Cartouche/blob/nxnative-measurements/README.md#how-it-is-summed-up), and is summed up the same way.

Set apart: sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from fewer than 3 installs; 158 sessions of builds with changes of their own, from 4 installs.

## By game

| Game | nxnative-nobc | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Hollow Knight: Silksong `010013C00E930000` | 1 commit | 3 | 133 | 51.1 | 60 | 59.6 | 45.8 | 19.9 | 26 | 0% | 0 | 0.0 | 748 | 117 of 133 | 1 | 0 | 0 | 0 | 3 |
| Blasphemous 2 `010040801A4C8000` | 2 commits | 3 | 37 | 1.5 | 60 | 59.9 | 56.2 | 19.0 | 33 | 1% | 0 | 0.1 | 881 | 6 of 37 | 0 | 0 | 0 | 0 | 2 |
| Pokémon Legends: Z-A `0100F43008C44000` | 3 commits | 3 | 8 | 2.6 | 60 | 51.2 | 44.6 | 32.8 | 14 | 13% | 408 | 0.1 | 1,656 | 7 of 8 | 0 | 0 | 0 | 0 | 2 |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `1035702992e3` | 3 | 6 | 0.9 | 60 | – | – | – | – | – | – | 69.5 | – | 5 of 6 | 0 | 0 | 0 | 0 | 1 |
| Absolum `0100A83022A22000` | 1 commit | 3 | 6 | 0.8 | 60 | 60.0 | 51.4 | 18.7 | 22 | 1% | 0 | 0.1 | 513 | 3 of 6 | 0 | 0 | 0 | 0 | 2 |

## By game and model

No game was played from a build that converts on 3 installs or more of one model.

## By game and nxnative-nobc commit

| Game | nxnative-nobc | Shader chain | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| The Legend of Zelda: Link's Awakening `01006BB00C6F0000` | `1035702992e3` | `67e9d44ed5a0` | 3 | 6 | 0.9 | 60 | – | – | – | – | – | – | 69.5 | – | 5 of 6 | 0 | 0 | 0 | 0 | 1 |

## Crashes

No game crashed with one signal or exit code and cause on 3 installs or more.

## Devices

The installs on iPhones whose GPU reads no BC texture (A16 and older) that started Cartouche, as each last did: 128 installs.

- Models: `iPhone14,5` 31, `iPhone14,3` 17, `iPhone12,1` 14, `iPhone14,7` 12, `iPhone15,3` 11, `iPhone13,4` 10, `iPhone15,2` 8, `iPhone15,4` 8, `iPhone14,2` 6, `iPhone13,2` 5.
- iOS: 26.6 3, 27.0 28, 27.2 70, 27.3 19.
- The models that played a build that converts: `iPad15,7` 8, `iPhone14,5` 6, `iPhone14,7` 3.

## Macs that build from nxnative-nobc

The Macs whose Cartouche Builder builds the games from nxnative-nobc, as **Build for** chooses it for an iPhone without BC, as each last started: 12 Macs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

25 plays of 9 games on 5 Macs, 3.8 hours.

No game was played on 3 Macs or more.

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log the game's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

No game was measured on 3 Macs or more.

## IPAs built on players' Macs, by nxnative-nobc commit

Cartouche Builder builds players' games with nxnative-nobc's build script, on the Macs that build from it. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 18 nxnative-nobc commits: 47 IPAs of 30 games built on 10 Macs, in a median of 9 minutes; none failed.

| nxnative-nobc | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `1035702992e3` | 3 | 5 | 0 | 0 | – |
| `f46dd8aab324` | 3 | 7 | 0 | 0 | – |

## Mac apps built on players' Macs, by nxnative-nobc commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 11 nxnative-nobc commits: 18 Mac apps of 13 games built on 7 Macs, in a median of 13 minutes; some failed, on fewer than 3 Macs.

No nxnative-nobc commit was built for the Mac on 3 Macs or more.

## How it is summed up

- A session counts here when Cartouche read, in the executable of the game's build, that it converts the BC textures for a GPU that reads none, as builds of nxnative-nobc do: `DM_NO_BC_ASTC` for a game drawn with NVN, `[vk] no BC:` for one drawn with Vulkan. Cartouche reads it only on such a GPU, an A16's or older: on another, a build of nxnative-nobc takes nxnative's own path, and Cartouche does not tell it from nxnative's, so its sessions are not here.
- A Mac counts here when its Cartouche Builder builds from nxnative-nobc, as **Build for** chooses it for an iPhone without BC, the model chosen or a paired iPhone, as it last started; one that names a repository under **Advanced** is another fork, and is not here. Its plays, its sessions and its builds count, as on nxnative's page, but the builds the player stopped and the errors of Cartouche Builder's own code.
- A session's commit is the first 12 digits of `DMCommit` in the game's `Info.plist`, nxnative-nobc's own commit; its shader chain, those of `DMChain` beside it.
- An install is one copy of Cartouche on one iPhone or iPad, under a random number it changes every 13 months or when its player erases what it sent; a Mac is one copy of Cartouche Builder. Neither number is ever written here, and a commit, a shader chain, a model or a step fewer than 3 share is not named.
