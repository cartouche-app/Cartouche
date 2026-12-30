# Decisions, a file each

Each decision that [decisions.md](../decisions.md) does not have as a row is a file of this folder, named by its number on three digits: `095.md` for decision 95, `109.md` for decision 109. Two pull requests that each add a decision add two files, and no longer conflict over the end of a table ([decision 109](109.md)). Two that take the same number meet on the same file name: the one that reaches main second takes the next free number.

A decision's file has its number and the decision in a line as its title, then its date, what was decided and why, as a row of the table did:

```markdown
# 109. A new decision is a file of its own

2026-11-14

What was decided.

**Why.** Its reasons.
```

A decision that amends, narrows or reverses an earlier one says so, and marks the earlier one where it is: in its file, or in its row of decisions.md ("Reversed by 112").

Link to a decision by its file: `[decision 109](decisions/109.md)` from `docs/`, `[decision 109](../docs/decisions/109.md)` from a folder beside it.

## The list

The decisions that are files of this folder, by number, as [`index.py`](index.py) writes them from each one's title and date: `python3 docs/decisions/index.py --write`. The pull request of each version adds the decisions merged since the last one ([app/releases](../../app/releases/README.md)), and any other pull request may: until then, a decision merged since is a file here and not yet a row, even under a number below the list's last, since threads take their numbers before they merge and merge in any order. Decisions 1 to 108 are the rows of [decisions.md](../decisions.md), but for the few of them that are files. The CI checks that each file has its number, its title, its date and its reasons, and that each row of the list says what its file says.

<!-- index.py writes the list below, from each decision's file: python3 docs/decisions/index.py --write -->
| Decision | Date | What was decided |
| --- | --- | --- |
| [89](089.md) | 2026-11-13 | An IPA for the player's own certificate, signed on the iPhone |
| [93](093.md) | 2026-11-13 | A save exported on the player's Switch continues the game in Cartouche, and goes back as a ZIP for JKSV |
| [95](095.md) | 2026-11-13 | Cartouche comes to the Mac in Cartouche Builder |
| [96](096.md) | 2026-11-13 | The Mac's builds in Cartouche: a game's own on its sheet, all of them in System |
| [97](097.md) | 2026-11-13 | What's new after an update, once, in the player's language |
| [98](098.md) | 2026-11-13 | Cartouche has LocalDevVPN connect by itself |
| [99](099.md) | 2026-11-13 | Reset Cartouche erases what the player put in, and starts Cartouche again as new |
| [100](100.md) | 2026-11-14 | What to do when a sign-in stops at its device check, by why minimuxer could not reach the iPhone |
| [101](101.md) | 2026-11-13 | A game's log, shared from its sheet: as the game wrote it, or cleaned to Cartouche |
| [102](102.md) | 2026-11-13 | A game's sheet shows its testers' results in Cartouche's language |
| [103](103.md) | 2026-11-13 | On an iPhone, a game that lays itself out upright turns upright too |
| [107](107.md) | 2026-11-14 | What to do when the built-in SideStore closes, and a launch's wait that always ends |
| [108](108.md) | 2026-11-14 | Cartouche Builder says what stops a build before it starts |
| [109](109.md) | 2026-11-14 | A new decision is a file of its own |
| [110](110.md) | 2026-11-14 | The Home button over a game fades away, and a touch on its place brings it back |
| [111](111.md) | 2026-11-14 | Cartouche moves to an organization for GitHub's Macs, and keeps its addresses |
| [112](112.md) | 2026-11-14 | On the Mac, Cartouche's console and the builder share one window, a switch apart |
| [113](113.md) | 2026-11-15 | The IPA for an Apple ID, signed by a signing app, points to the IPA for the player's own certificate |
| [114](114.md) | 2026-11-15 | On the Mac, a game started from Cartouche fills the screen, and the Mac's saves meet the iPhone's by themselves |
| [115](115.md) | 2026-11-15 | A sign-in that stops for want of the app group, or on a certificate made elsewhere, says what to do in Cartouche's words |
| [116](116.md) | 2026-11-15 | On a certificate Apple revoked, Cartouche says to install it again over itself, and stops renewing itself on it |
| [117](117.md) | 2026-11-15 | A copy of Cartouche Builder already installed finds every release |
| [118](118.md) | 2026-11-15 | Cartouche sends a Mac whose app no longer updates itself the link to download it again |
| [119](119.md) | 2026-11-15 | Every Mac job of the CI runs on GitHub's Macs, and Ad's Mac leaves the CI |
| [120](120.md) | 2026-11-15 | On the Mac, the console keeps a game's settings, its language and its play time, and says how it fits, as on the iPhone |
| [121](121.md) | 2026-11-15 | Without LiveProcess in the app, Cartouche says to install it again over itself, and stops renewing itself |
| [122](122.md) | 2026-11-17 | On the Mac, a game's sheet in the console shows its saves, their copies and its saves from the Switch, as on the iPhone |
| [123](123.md) | 2026-11-17 | Behind the console, the game's process asks for the keyboard, without showing one, so that its controllers reach it |
| [124](124.md) | 2026-11-17 | Each copy of a game's saves names the version of the game that wrote it, and an older version of the game never takes it |
| [125](125.md) | 2026-11-17 | A paired iPhone and Mac keep the same connections to the player's storage, passwords included, and the console on the Mac has the iPhone's Storage page |
| [126](126.md) | 2026-11-17 | Cartouche reaches the player's Mac and servers through Tailscale, which the player installs apart, and renews itself alone only in its last two days while Tailscale is on |
| [127](127.md) | 2026-11-17 | Each build says what it is for: the iPhone, the Mac, or both |
| [128](128.md) | 2026-11-17 | cartouche.cloud is Cartouche's domain, and its DNS records are kept in the repository |
| [129](129.md) | 2026-11-17 | Cartouche has a Discord server, set up by its bot from a private repository, and the site and the README link to it |
| [130](130.md) | 2026-11-17 | contact@cartouche.cloud is forwarded by Cloudflare's Email Routing, whose records stay its own |
| [131](131.md) | 2026-11-17 | The Mac keeps its games' saves in the iPhone's saves folder, and sends its games to the iPhone's games folder, on the player's connections |
| [132](132.md) | 2026-11-17 | The game measurements make a game's first sheet, with only what is known of what it needs |
| [133](133.md) | 2026-11-17 | A game whose shaders nxnative's newest commit splits otherwise than its profile says builds from the commit before nxnative's splitter changed |
| [134](134.md) | 2026-11-18 | A sign-in asks Apple once for a new anisette machine, and Cartouche tells Apple's refusals in English in its own words |
| [135](135.md) | 2026-11-18 | nxnative's page also sums up the games played on players' Macs, and the Mac apps built there |
| [136](136.md) | 2026-11-18 | Cartouche links to a Cartouche Cloud account, follows its games and installs those built |
| [137](137.md) | 2026-11-18 | A game whose build converts its BC textures for a GPU that reads none is no longer *Not supported* there |
| [138](138.md) | 2026-11-19 | The site says what Cartouche Cloud does for a player with no Mac, and links to its site, never giving its price |
| [139](139.md) | 2026-11-24 | The builder's fallback for a game's shader split goes back through every change of nxnative's splitter, with what the Mac learnt kept |
| [140](140.md) | 2026-11-24 | On an expired Apple session, Cartouche signs in again by itself once, then renews itself, and Sign in again shows only when it is needed |
| [141](141.md) | 2026-11-24 | Cartouche's own limit is the highest it measured on the same iPhone, iOS and signature, measured again after it comes to the front |
| [142](142.md) | 2026-11-24 | Several games folders at once, a game in more than one offered from a folder that answers |
| [143](143.md) | 2026-11-24 | The iPhone reaches the player's Mac through its cable too, no Wi-Fi needed |
| [144](144.md) | 2026-11-24 | A game's saves go to the saves folder a few seconds after it saves, while it plays |
| [145](145.md) | 2026-11-24 | A build that converts a Vulkan game's BC textures lifts its warning too, and the sheet no longer says *to ASTC* |
| [146](146.md) | 2026-11-24 | The games folders and the saves folder chosen on the Mac's console too, the one chosen last winning on every side |
| [147](147.md) | 2026-11-24 | A player who has SideStore installs Cartouche with it, from a source of its own, without a computer |
| [148](148.md) | 2026-11-24 | The Mac's app is Cartouche, as on the iPhone; what its installed copies update by stays |
| [149](149.md) | 2026-11-24 | The setup's last step is the automation that renews Cartouche every night, which Cartouche sees run |
| [150](150.md) | 2026-11-24 | The Builder builds for the paired iPhone, or a model chosen, and from nxnative-nobc for one without BC |
| [151](151.md) | 2026-11-24 | The install's screen says how a game comes and how fast, and what would go faster |
| [152](152.md) | 2026-11-24 | Cartouche speaks Spanish and German everywhere, and its telemetry says the device's own language |
| [153](153.md) | 2026-11-24 | The games Cartouche installs stay out of the iPhone's backups; their saves stay in them |
| [154](154.md) | 2026-11-24 | The apps installed that are not nxnative games are on the System page |
| [155](155.md) | 2026-11-24 | The source for the player's own SideStore is at source.cartouche.cloud |
| [157](157.md) | 2026-11-24 | The players' problems go to the organization's cartouche-reports |
| [158](158.md) | 2026-11-24 | The telemetry is in the account of the zone cartouche.cloud |
| [159](159.md) | 2026-11-25 | Once the first game is installed, the home says the automation of every night is left, and Cartouche asks to warn before it expires |
| [160](160.md) | 2026-11-25 | The site offers the source for the player's own SideStore, names nxnative-nobc for the iPhones without BC, and shows every feature of Cartouche |
| [161](161.md) | 2026-11-25 | A documentation for players at docs.cartouche.cloud, and a shorter site |
| [162](162.md) | 2026-11-25 | The player's Mac reads a game of the NAS on its Ethernet for the iPhone plugged into it |
| [163](163.md) | 2026-11-25 | Build folders chosen on a NAS keep the games' build folders between two builds: the games are built on this Mac |
| [164](164.md) | 2026-11-26 | A game's other profiles and the sizes of its saves go and come with them, and the shaders it prepared beside them |
| [165](165.md) | 2026-11-26 | Cartouche for Mac renews Cartouche on the iPhone with a new profile, keeping the player's Apple session and never their password |
| [166](166.md) | 2026-11-26 | A game that loses its last controller while the player plays pauses, and a controller that connects again brings it back |
| [167](167.md) | 2026-11-26 | A game's mods: its sheet adds them from a folder or a ZIP and turns them on in an order, and nxnative lays them over the game's files |
| [168](168.md) | 2026-11-26 | Keep other apps' sound: a game's sound can play over the player's music or podcast on the iPhone, off until they turn it on |
| [169](169.md) | 2026-11-26 | A game nxnative stops for lack of room on the disk says so, and Cartouche warns before a start that may end that way |
| [170](170.md) | 2026-11-26 | Back to the start of a game: Put back a copy lists the copies nxnative makes on the device as each session starts, and puts one back as it puts back a copy of the saves folder |
| [171](171.md) | 2026-11-26 | A `.nup` without DLC of its own is built with the images of its DLC from an `aoc` folder beside it; an IPA built with its game files apart brings its DLC and its other programs in its app |
| [172](172.md) | 2026-11-26 | What nxnative's main tells the apps that run its games is read each week, into a private issue |
| [173](173.md) | 2026-11-26 | nxnative's newest settings in the player's language, its Polish and Thai, and its Rotation behind the console |
| [174](174.md) | 2026-11-26 | A game's pipeline archive is made for the GPUs of the paired iPhones too |
| [175](175.md) | 2026-11-26 | The showcase page once in each language, each at its own address, for search engines |
| [176](176.md) | 2026-11-27 | The question before an install reads the game's build: one that converts the BC textures installs without it |
| [177](177.md) | 2026-11-27 | The home filters the player's games: all of them, those installed, or those not installed |
| [178](178.md) | 2026-11-27 | Once the first game is over, the home offers a saves folder while the saves are on this device alone |
| [179](179.md) | 2026-11-27 | nxnative's prompt that waits for more players and its gear menu, in the language Cartouche speaks on the iPhone too |
| [180](180.md) | 2026-11-28 | Both sticks of a controller held in for a second bring back the console over a game behind it |
| [181](181.md) | 2026-11-28 | nxnative's HDR and its Switch 2 controllers on the iPhone in the player's language, the Bluetooth question in Cartouche's words, and no fallback for a profile without split tables |
| [182](182.md) | 2026-11-28 | The player's console files, the Mii heads and their Miis, added once and given to every game |
| [183](183.md) | 2026-11-28 | A copy a signing app signed says, at its first step, what to do with what the player has, and the game measurements hear where the player stops |
| [184](184.md) | 2026-11-28 | A game nxnative found no list of languages for offers those its own files list, on the iPhone and on the Mac |
| [185](185.md) | 2026-11-28 | The list of the shaders a game prepared goes to nxnative from the game itself, and the game measurements switch turns it off too |
| [186](186.md) | 2026-11-28 | A game's album on its sheet: its pictures saved to Photos, shared or deleted, on the iPhone and the Mac |
| [187](187.md) | 2026-11-28 | A game's cheats: its sheet adds Atmosphère's cheat file of the game and ticks the cheats nxnative runs |
| [188](188.md) | 2026-11-29 | With a profile made for one other app, the Cartouche Installer signs Cartouche under that app's identifier |
| [189](189.md) | 2026-11-29 | The console asks for the keyboard as a game pauses behind it, which brings it the controllers back |
| [190](190.md) | 2026-11-30 | Every package the project pins is watched and installed without its scripts, and every release's tag is kept |
| [191](191.md) | 2026-11-30 | Every release is signed with the project's key, and every copy checks the signature before it takes an update |
| [192](192.md) | 2026-11-30 | The project's rules are written in the repository, and the roadmap says what was tried |
| [193](193.md) | 2026-11-30 | The Installer refuses an IPA that holds a symbolic link, or a file compressed otherwise than stored or deflated |
| [194](194.md) | 2026-11-30 | What Cartouche builds on moves to its upstream's newest commit each month |
| [195](195.md) | 2026-11-30 | Main requires the verdicts of the Harness, Launcher screens and Builder, and a test job that ran no test fails |
| [196](196.md) | 2026-11-30 | Cartouche's programs and its site keep their words in one format, Apple's String Catalog |
| [197](197.md) | 2026-11-30 | The telemetry export is its run's artifact for a day, and no longer goes on a branch |
| [198](198.md) | 2026-11-30 | A file over 1,400 lines gets no longer |
| [199](199.md) | 2026-11-30 | The site and the covers are GitHub Pages' deployments of main, and no branch holds them |
| [200](200.md) | 2026-12-01 | Before each start, the newest prewarm list of nxnative's goes beside the game's saves, while the game measurements switch is on |
| [201](201.md) | 2026-12-01 | A game's amiibo: its sheet chooses one of the player's for its start, and places one on its reader while it runs |
| [202](202.md) | 2026-12-01 | A damaged NUP is found before its build, and is not built until it changes |
| [203](203.md) | 2026-12-01 | Cartouche's repository is named in one file, and the copies built since take their updates at the project's address as well as at the former one |
| [204](204.md) | 2026-12-01 | A version in doubt may reach a share of the iPhones first, and a broken one is withdrawn from the sources |
| [205](205.md) | 2026-12-01 | nxnative-nobc's developers get a weekly page of their own, as nxnative's do |
| [206](206.md) | 2026-12-01 | One Cloudflare token for each use, and none of the owner's own account |
| [207](207.md) | 2026-12-01 | A game started in Cartouche's place pauses too as it loses its last controller, under a screen of Cartouche's own |
| [208](208.md) | 2026-12-01 | A game starts when the controller connects, by an automation of Shortcuts that its Siri and Home Screen page guides |
| [209](209.md) | 2026-12-01 | A build made with nxnative's own commands is the game's build, copied as it is into the games folder |
| [210](210.md) | 2026-12-01 | A game's mods and cheats follow the player to their other devices through their saves folder, in their order and ticked as they were |
| [211](211.md) | 2026-12-01 | The UI tests' watch names the main thread's wait for Metal to build iOS's own pipelines, and does not count it |
| [212](212.md) | 2026-12-02 | On the Mac, a mod that changes a game's code comes, its code prepared by nxnative for the game's build |
| [213](213.md) | 2026-12-02 | The player's amiibo, and the one each game starts with, follow the player to their other devices through their saves folder |
| [214](214.md) | 2026-12-02 | A game's Cheats page shows what nxnative's cheat_anchor.py says of a cheat: its note, an on and off pair as one switch, a value the player types, a cheat that runs once |
| [215](215.md) | 2026-12-02 | Cartouche for Mac makes a game's cheats of another version for the version installed, with nxnative's cheat_anchor.py and the game's code of both |
| [216](216.md) | 2026-12-03 | Frame generation is nxnative's, offered with 30 fps in the player's language: Cartouche makes no frames of its own |
| [217](217.md) | 2026-12-04 | The settings nxnative added on 4 December read in the player's language, and a share or a count in the player's digits |
| [218](218.md) | 2026-12-04 | A .p12 iOS does not open goes in when the signer of the games opens it |
| [219](219.md) | 2026-12-05 | The player's own SideStore installs Cartouche again when it left LiveProcess out, and a player whose AltStore installed it goes to the Cartouche Installer |
| [220](220.md) | 2026-12-05 | When Apple will not register one more iPhone or iPad on the Apple Account's team, the Cartouche Installer and Cartouche for Mac say so in the player's language, with what to do, and the Installer's reports no longer name the files of its code |
| [221](221.md) | 2026-12-06 | When LiveContainer's bridge could not start LiveProcess, Cartouche asks it again by itself, four more times in 30 seconds, before a sign-in, the registration of the iPhone, an update or a renewal fails |
| [222](222.md) | 2026-12-08 | The settings and the lines of the gear menu nxnative added from 2 to 7 December read in the player's language |
| [223](223.md) | 2026-12-08 | While a batch runs, the library looks at a dump's folders, not at each of its files |
| [224](224.md) | 2026-12-10 | LocalDevVPN left the App Store: a player who does not have it goes through WireGuard, with the built-in SideStore's own tunnel and the relay SideStore starts for it |
| [225](225.md) | 2026-12-10 | An iPhone reads a game's peak from the sheet's iPhones, an iPad from its iPads |
| [226](226.md) | 2026-12-10 | On a Mac short of memory, the UI tests' watch counts a wait of the gallery's own from 4 s, and names the shorter ones apart |
| [227](227.md) | 2026-12-13 | nxnative's Mute sound reads in the player's language |
| [228](228.md) | 2026-12-13 | nxnative's catalog moves before the first of the month when the owner chooses it, as on 13 December 2026 |
| [229](229.md) | 2026-12-13 | Stretch the picture: in landscape, a game's picture can fill an iPhone's or an iPad's screen, stretched, off until the player turns it on |
| [230](230.md) | 2026-12-20 | Every copy takes the signature of a backup key too, so that a key lost or stolen is replaced by an update |
| [231](231.md) | 2026-12-20 | The steps where new players stop are measured: WireGuard's step, the guide's Mac step, the page of Cartouche Cloud and the pairing file asked of the player's own SideStore |
| [232](232.md) | 2026-12-20 | Before a start that may end for lack of room, Cartouche has iOS free what it holds for later, then warns |
| [233](233.md) | 2026-12-20 | A pull request's screenshots are taken once it asks for them, with the label screenshots, of the screens its description names |
| [234](234.md) | 2026-12-20 | A games folder found gone is tried again later and later, reported once, and asked about once |
| [235](235.md) | 2026-12-20 | Cartouche for Mac builds with an Xcode 27.2 kept beside the Mac's own, and offers no walk to download it |
| [236](236.md) | 2026-12-20 | A Cartouche installed without its profile says to sign it again before any import, and each certificate refused says where the right file is |
| [237](237.md) | 2026-12-20 | The link of an account's page opened while Cartouche is linked asks before it links Cartouche to that account |
| [238](238.md) | 2026-12-20 | An IPA built without its game files takes the romfs.img the player chooses in Files, from its message |
| [239](239.md) | 2026-12-20 | Cartouche brings the player back to WireGuard's tunnel until it has worked once, and measures Add Cartouche's tunnel |
| [240](240.md) | 2026-12-20 | When an update fails because the tunnel was down, its card leads to the tunnel, and Cartouche starts the update again by itself, once, as soon as the tunnel is up |
| [241](241.md) | 2026-12-20 | A copy a signing app signed without its app group leads with the Cartouche Installer, and keeps the IPA for the player's own certificate for a player without a computer |
| [242](242.md) | 2026-12-20 | Each way to a first game is measured to its end: Send the steps to my Mac, the guide's games folder, and the game of Cartouche Cloud after the link |
| [243](243.md) | 2026-12-20 | Check my installation, on the iPhone's System page, follows the chain a copy of Cartouche needs to its end, with the button that sets each link right |
| [244](244.md) | 2026-12-21 | A game behind the console that asks for its next program starts again at once |
| [245](245.md) | 2026-12-23 | When Apple refuses the anisette machine a sign-in comes from, the sign-in goes on by itself with another, in Cartouche, the Cartouche Installer and Cartouche for Mac, and none of them takes that refusal for a wrong password |
| [246](246.md) | 2026-12-24 | An iPhone reads a game's peak first from the iPhones with as much memory |
| [247](247.md) | 2026-12-24 | A game started in Cartouche's place has a Home button too, which pauses it, then closes it to go back to Cartouche |
| [248](248.md) | 2026-12-25 | Every request of a sign-in to Apple names the app, and once Apple refuses its machine, the four servers make the next ones at the same time, sixty at most |
| [249](249.md) | 2026-12-26 | While Apple's sign-in server cannot answer, a sign-in asks it the same again, and once Apple refuses its machine, it tries two hundred at most |
| [250](250.md) | 2026-12-26 | Cartouche Builder builds an OpenGL game without a profile a second time, when nxnative left out the shaders it makes as it starts |
| [251](251.md) | 2026-12-27 | A version of nxnative that crashes a game as it starts is found in the players' sessions, and listed for the Mac and the Cloud not to build it from |
| [252](252.md) | 2026-12-27 | The Installer says in its window when a newer version of it is out, and Cartouche for Mac says in its own that its update is ready |
| [253](253.md) | 2026-12-27 | When GitHub does not answer, Cartouche takes its updates from a second address, at the project's domain |
| [254](254.md) | 2026-12-27 | When nxnative refuses the player's keys or a game's files, Cartouche for Mac says why and what to do |
| [255](255.md) | 2026-12-27 | Cartouche for Mac builds again a game that nxnative crashes as it starts, and builds none from a version of nxnative that crashes it |
| [256](256.md) | 2026-12-28 | An Apple ID found in the keychain is no sign-in: a copy whose built-in SideStore is not signed in says so, and signs in by itself once |
| [257](257.md) | 2026-12-28 | Cartouche Builder builds an OpenGL game again with stand-ins for the functions nxnative does not have, when the game stops on one while its shaders are captured |
| [258](258.md) | 2026-12-28 | Back at the front, Cartouche makes sure that it still hears the cable, and says why a game of the Mac did not come through it |
| [259](259.md) | 2026-12-28 | A game's prewarm seed list alone does not build it again |
| [260](260.md) | 2026-12-28 | A file chosen for a game that is no IPA says what it is, and what to do with it |
| [262](262.md) | 2026-12-28 | A game quit from Cartouche has the time to write the progress it kept in memory |
| [263](263.md) | 2026-12-28 | A CI job GitHub never started is run again until it runs, without asking the owner |
| [265](265.md) | 2026-12-29 | The CI asks GitHub again by itself for the jobs it never started |
| [269](269.md) | 2026-12-29 | A game that comes on the network goes over to the cable as soon as the Mac links |
<!-- end of the list -->
