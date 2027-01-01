# Third-party components

Cartouche is built from these projects. Each keeps its own licence; their licence files are in their source trees. Each app carries the text of the licence of every work it is built with, these and the smaller ones they bring, and shows it: **System › Licences** in Cartouche, on the iPhone and on the Mac, and **Settings › Licences** in the Cartouche Installer ([app/licences](app/licences/README.md)).

## In the app

| Component | What it does in Cartouche | Licence |
| --- | --- | --- |
| [LiveContainer](https://github.com/LiveContainer/LiveContainer) (`app/LiveContainer`) | The app itself: runs games as guest apps, signs them on the device | AGPL-3.0 |
| [SideStore](https://github.com/SideStore/SideStore), LiveContainer's fork (`app/SideStore`, branch `LiveContainerSupport`) | Signs in to the Apple account, installs and renews the app | AGPL-3.0 |
| [SideSign](https://github.com/SideStore/SideSign) (inside SideStore) | SideStore's signing library | GPL-3.0 |
| [minimuxer](https://github.com/SideStore/minimuxer) (inside SideStore) | SideStore's link to the device's services | AGPL-3.0 |
| [litehook](https://github.com/LiveContainer/litehook) (inside LiveContainer) | Function hooking | MIT |
| [ElleKit](https://github.com/tealbathingsuit/ellekit) (`CydiaSubstrate.framework`, ready-built in LiveContainer's tree with its licence) | Hooks functions for LiveContainer's tweaks | BSD-3-Clause |
| [CodeSignKit](https://github.com/mahee96/CodeSignKit), by Magesh K, as LiveContainer adapts it (`LiveContainerSwiftUI/codesign`, inside its tree) | Reads the `.p12` of a certificate, for iOS's own signer, which signs the games on the device | AGPL-3.0 |
| [zsign](https://github.com/zhlynn/zsign) (inside LiveContainer, the layout of a code signature it takes from it) | Finds a game's code signature | MIT |
| [CFastFind](https://github.com/pinauten/PatchfinderUtils), by Linus Henze (inside LiveContainer) | Follows iOS's machine code to what LiveContainer changes in it | MIT |
| [FrontBoardAppLauncher](https://github.com/khanhduytran0/FrontBoardAppLauncher), by khanhduytran0 (inside LiveContainer) | What runs a game beside the console is based on it | Apache-2.0 |
| [idevice](https://github.com/jkcoxson/idevice) 0.1.68 and [em_proxy](https://github.com/SideStore/em_proxy) 0.9.3, with [boringtun](https://github.com/cloudflare/boringtun) (ready-built, linked by SideStore) | Talk to the iPhone's own services, and carry them over WireGuard | MIT, AGPL-3.0 and BSD-3-Clause |
| [libimobiledevice](https://libimobiledevice.org) 1.4.0, with its glue library, [libplist](https://github.com/libimobiledevice/libplist) and [libusbmuxd](https://github.com/libimobiledevice/libusbmuxd) (ready-built, linked by SideStore) | Talk to the iPhone's own services | LGPL-2.1-or-later |
| [AnisetteKit](https://github.com/mahee96/AnisetteKit), with [Unicorn Engine](https://www.unicorn-engine.org) 2.1.4 (ready-built), in SideStore | Makes what Apple asks of a computer that signs in | AGPL-3.0 and GPL-2.0 |
| [SMBClient](https://github.com/kishikawakatsumi/SMBClient) (`app/SMBClient`, pinned at `66eafaa`) | Reads and writes the player's shared folders (SMB 2 and 3) for their games and saves | MIT |
| [swift-nio-ssh](https://github.com/apple/swift-nio-ssh) 0.15.2, by Apple (linked by `app/patches/livecontainer/0007`) | Speaks SSH to the player's SFTP servers for their games and saves | Apache-2.0 |
| [swift-nio](https://github.com/apple/swift-nio), [swift-crypto](https://github.com/apple/swift-crypto), [swift-asn1](https://github.com/apple/swift-asn1), [swift-atomics](https://github.com/apple/swift-atomics), [swift-collections](https://github.com/apple/swift-collections) and [swift-system](https://github.com/apple/swift-system), by Apple (what swift-nio-ssh needs, pinned in the `Package.resolved` of 0007; LiveContainer's reader of a `.p12` needs swift-asn1 too) | Networking and cryptography under swift-nio-ssh, and the reading of a `.p12` | Apache-2.0 |

The other Swift packages that LiveContainer and SideStore resolve at build time are listed in their `Package.resolved` files.

## Cartouche Builder

The Mac app that builds the player's games with nxnative and shows Cartouche's console ([`builder/`](builder/README.md)) is under the AGPL-3.0, as the app; its console is built from the launcher's own sources.

| Component | What it does in Cartouche Builder | Licence |
| --- | --- | --- |
| [SMBClient](https://github.com/kishikawakatsumi/SMBClient) (`app/SMBClient`, the app's own pin) | The console's connections to the player's shared folders (SMB 2 and 3) | MIT |
| [swift-nio-ssh](https://github.com/apple/swift-nio-ssh) 0.15.2 and [swift-nio](https://github.com/apple/swift-nio) 2.105.2, by Apple, with swift-crypto, swift-asn1, swift-atomics, swift-collections and swift-system (pinned in [`builder/mac/Package.resolved`](builder/mac/Package.resolved)) | The console's connections to the player's SFTP servers | Apache-2.0 |
| [isideload](https://crates.io/crates/isideload) 0.6.0, in its helper `cartouche-signer` ([`builder/mac/signer`](builder/mac/signer/README.md)) | Signs in to the Apple account once, keeps its session, and asks Apple for Cartouche's new provisioning profile | MIT |
| [idevice](https://crates.io/crates/idevice) 0.1.68, in the same helper | Talks to the iPhone: the apps installed, its profiles through `misagent`, Cartouche's Documents for the renewal's date | MIT |
| [apple-codesign-quick](https://crates.io/crates/apple-codesign-quick) 0.1.0, by Dadoum, which isideload brings to the same helper | Signs Cartouche as the Mac installs it over the one of the iPhone | LGPL-2.1-or-later |

The crates the helper brings are listed in [`builder/mac/signer/Cargo.lock`](builder/mac/signer/Cargo.lock).

What it installs on the Mac when the player asks, Xcode, Homebrew, `xcodegen`, `zstd`, `glslang`, Python and nxnative, keeps its own licence and is not part of it.

## Cartouche Installer

The computer app that installs Cartouche the first time ([`installer/`](installer/README.md)) is under the MIT licence, as the project it is forked from; its [LICENSE](installer/LICENSE) keeps that project's notice.

| Component | What it does in the installer | Licence |
| --- | --- | --- |
| [iloader](https://github.com/nab138/iloader) 2.4.1, by nab138 | The installer is a fork of it: the app, its backend and its window. iloader's name and logos are not used | MIT |
| [isideload](https://crates.io/crates/isideload) | Signs in to the Apple account, signs and installs Cartouche, writes its certificate | MIT |
| [idevice](https://crates.io/crates/idevice) | Talks to the iPhone: pairing, the apps installed, house arrest for the pairing file | MIT |
| [apple-codesign-quick](https://crates.io/crates/apple-codesign-quick) 0.1.0, by Dadoum | Signs Cartouche as the installer installs it, for isideload and with a certificate of the player's own | LGPL-2.1-or-later |
| [Tauri](https://tauri.app) 2 and its dialog, opener and store plugins | The app around the window | Apache-2.0 or MIT |
| [React](https://react.dev), [i18next](https://www.i18next.com), [sonner](https://sonner.emilkowal.ski), [react-virtuoso](https://virtuoso.dev) | The window | MIT |
| [Font Awesome Free](https://fontawesome.com) 6 icons, through [react-icons](https://react-icons.github.io/react-icons/) (MIT) | The icons of each step of an install | CC BY 4.0 |

The crates and npm packages they bring are listed in [`installer/src-tauri/Cargo.lock`](installer/src-tauri/Cargo.lock) and [`installer/package-lock.json`](installer/package-lock.json).

## Engine

| Component | What it does | Licence |
| --- | --- | --- |
| [nxnative](https://github.com/seedds/nxnative) | Runs the games natively; its own third-party components are listed in its `dm/third_party/README.md` | MIT |

## Build tools

| Component | What it does | Licence |
| --- | --- | --- |
| [dylibify](https://github.com/LiveContainer/dylibify) (`app/tools/dylibify`) | Turns SideStore's executable into a library the app loads | MIT |
| [ldid](https://github.com/ProcursusTeam/ldid) | Ad hoc signing during packaging | AGPL-3.0 |

`app/scripts/package.sh` is adapted from LiveContainer's `.github/build_github.sh` (AGPL-3.0).
