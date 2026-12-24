# nxnative-nobc's games on players' iPhones and Macs

What the players of [Cartouche](https://github.com/cartouche-app/Cartouche) measured of the games built from [nxnative-nobc](https://github.com/mianmuhammadse/nxnative-nobc), a separate fork of nxnative by mianmuhammadse, from 2026-11-26 to 2026-12-23: on their iPhones and iPads whose GPU reads no BC texture, the sessions of the builds that convert those textures for it, and on the Macs that build from nxnative-nobc, summed up for its developers each Thursday. How, and what is left out: [telemetry/README.md](https://github.com/cartouche-app/Cartouche/blob/main/telemetry/README.md#nxnative-nobcs-page).

631 game sessions of such builds from 19 installs, 134.7 hours of play. 203 of the 454 sessions that count name their commit.
Every line, and every figure, sums up at least 3 installs, or 3 Macs: a smaller group is left out, and a figure fewer of them gave shows –. Each column means what it means on [nxnative's page](https://github.com/cartouche-app/Cartouche/blob/nxnative-measurements/README.md#how-it-is-summed-up), and is summed up the same way.

Set apart: sessions whose game process ran without Increased Memory Limit, which is Cartouche's doing, from fewer than 3 installs; 174 sessions of builds with changes of their own, from 5 installs.

## By game

| Game | nxnative-nobc | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | 3 commits | 3 | 61 | 6.3 | 30 | 29.9 | 27.4 | 56.8 | 97 | 3% | 297 | – | 2,336 | 33 of 61 | 5 | 0 | 0 | 37 | 5 |
| Blasphemous 2 `010040801A4C8000` | 2 commits | 3 | 36 | 1.5 | 60 | 59.9 | 56.2 | 19.0 | 33 | 0% | 0 | 0.1 | 881 | 6 of 36 | 0 | 0 | 0 | 0 | 2 |

## By game and model

| Game | Model | nxnative-nobc | Installs | Sessions | Hours | Target fps | FPS median | FPS slowest 5% | Frame p99 ms | Stutters a minute | Waiting for shaders | Shader stall ms a minute | Prepare s | Peak MiB | Reached serious heat | Crashed | GPU lost | Failed to boot | Out of memory | Drew no frame |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| DRAGON BALL: Sparking! ZERO `010035F022078000` | `iPhone14,5` | 3 commits | 3 | 61 | 6.3 | 30 | 29.9 | 27.4 | 56.8 | 97 | 3% | 297 | – | 2,336 | 33 of 61 | 5 | 0 | 0 | 37 | 5 |

## By game and nxnative-nobc commit

No game was played from one nxnative-nobc commit on 3 installs or more.

## Crashes

No game crashed with one signal or exit code and cause on 3 installs or more.

## Devices

The installs on iPhones whose GPU reads no BC texture (A16 and older) that started Cartouche, as each last did: 120 installs.

- Models: `iPhone14,5` 21, `iPhone14,3` 15, `iPhone12,1` 13, `iPhone13,4` 12, `iPhone15,3` 12, `iPhone14,7` 11, `iPhone15,4` 10, `iPhone15,2` 9, `iPhone13,2` 6, `iPhone14,2` 4.
- iOS: 26.7 4, 27.0 31, 27.2 71, 27.3 7.
- The models that played a build that converts: `iPhone14,5` 6, `iPad15,7` 3.

## Macs that build from nxnative-nobc

The Macs whose Cartouche Builder builds the games from nxnative-nobc, as **Build for** chooses it for an iPhone without BC, as each last started: 8 Macs.

## Played on players' Macs

Cartouche Builder builds each game's app for the Mac too, from the same commit, and follows each game played on the Mac, started from its Play button or from the Finder: how each play ended, as nxnative's launcher says it in its log. A Mac counts as an install does.

14 plays of 3 games on 3 Macs, 1.3 hours.

No game was played on 3 Macs or more.

## Measured on players' Macs

What Cartouche's console on the Mac read of each game played there, in the log the game's app for the Mac writes, as Cartouche reads an iPhone's: each Mac counts once, as an install does.

No game was measured on 3 Macs or more.

## IPAs built on players' Macs, by nxnative-nobc commit

Cartouche Builder builds players' games with nxnative-nobc's build script, on the Macs that build from it. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 11 nxnative-nobc commits: 28 IPAs of 23 games built on 7 Macs, in a median of 12 minutes; none failed.

| nxnative-nobc | Macs | Built | Failed | Regressions | Where they failed |
| --- | --- | --- | --- | --- | --- |
| `f46dd8aab324` | 3 | 7 | 0 | 0 | – |

## Mac apps built on players' Macs, by nxnative-nobc commit

Cartouche Builder also builds each game's app for the Mac it builds on, from the same commit and files, after its IPA or alone. A game of a Mac counts once for a commit, as its last try with it ended, however often its player tried it again. Regressions are the games that fail with the commit and had built on their Mac before, and on how many Macs: a commit that broke a build makes them on several.

In all, from 7 nxnative-nobc commits: 9 Mac apps of 7 games built on 5 Macs, in a median of 13 minutes; some failed, on fewer than 3 Macs.

No nxnative-nobc commit was built for the Mac on 3 Macs or more.

## How it is summed up

- A session counts here when Cartouche read, in the executable of the game's build, that it converts the BC textures for a GPU that reads none, as builds of nxnative-nobc do: `DM_NO_BC_ASTC` for a game drawn with NVN, `[vk] no BC:` for one drawn with Vulkan. Cartouche reads it only on such a GPU, an A16's or older: on another, a build of nxnative-nobc takes nxnative's own path, and Cartouche does not tell it from nxnative's, so its sessions are not here.
- A Mac counts here when its Cartouche Builder builds from nxnative-nobc, as **Build for** chooses it for an iPhone without BC, the model chosen or a paired iPhone, as it last started; one that names a repository under **Advanced** is another fork, and is not here. Its plays, its sessions and its builds count, as on nxnative's page, but the builds the player stopped and the errors of Cartouche Builder's own code.
- A session's commit is the first 12 digits of `DMCommit` in the game's `Info.plist`, nxnative-nobc's own commit; its shader chain, those of `DMChain` beside it.
- An install is one copy of Cartouche on one iPhone or iPad, under a random number it changes every 13 months or when its player erases what it sent; a Mac is one copy of Cartouche Builder. Neither number is ever written here, and a commit, a shader chain, a model or a step fewer than 3 share is not named.
