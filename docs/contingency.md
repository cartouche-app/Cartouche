# If nxnative or Apple stops Cartouche

Cartouche runs games that nxnative builds, on iPhones that let it in because Apple signs it, for free, every seven days. Both broke something in November 2026, and Cartouche was mended within days each time; neither had a plan written for a longer stop. This page is that plan: what Cartouche takes from each, how the project learns that something changed, what keeps working, and what it does first. GitHub and Cloudflare, which the project also depends on, are at the end.

Whatever happens, the [project's rules](../AGENTS.md) hold: a fix is a pull request with its test; a version outside the calendar, a word to the players on Discord, the site or the documentation, and any choice below marked as the owner's, wait for the owner.

## nxnative

### What Cartouche takes from it

- **The games' builds.** Cartouche Builder, on each player's Mac, builds the player's games from the newest commit of nxnative's `main` ([github.com/seedds/nxnative](https://github.com/seedds/nxnative)), in a checkout of its own, and goes back to an older commit that built when the newest does not ([builder/README.md](../builder/README.md#when-nxnatives-newest-commit-does-not-build), [decision 139](decisions/139.md)). For an iPhone without BC, it builds from a fork of nxnative, nxnative-nobc ([decision 150](decisions/150.md)). Cartouche Cloud builds from nxnative too, in its own repository.
- **The list of games.** The catalog reads nxnative's games at one commit, pinned in [`catalog/nxnative.commit`](../catalog/nxnative.commit) ([catalog/README.md](../catalog/README.md)).
- **Nothing to play.** A game already built and installed runs inside Cartouche on its own: it needs neither nxnative's repository nor a Mac.

### How the project learns that something changed

- The weekly read of nxnative's `main`, every Thursday, in an issue of the project's private reports repository ([decision 172](decisions/172.md)).
- The game measurements: the Builder's reports say which step of a build failed, at which commit ([telemetry/README.md](../telemetry/README.md)); and twice a day, the list of the commits that crash a game as it starts, read in the players' sessions ([telemetry/README.md](../telemetry/README.md#versions-that-crash-a-game)).
- The players' reports, Discord and the issues, read at each round of feedback before a version.

### A commit that breaks builds

Already happened: on 11 November 2026, four commits in a row did not link the iOS app; on 16 November, 8d62601f stopped Mario Kart World's shader split on every Mac until nxnative mended it on the 21st.

1. The Builder's fallback goes back to a commit that built, by itself, for the whole batch or for the one game.
2. When the fallback does not cover it, the Builder learns the new case, with its test, in its next version, as [decision 139](decisions/139.md) did.
3. nxnative hears of it from the project only through what the project already shares with them, never a player's report: the weekly page of what players measured of its games ([decision 82](decisions.md)).

### A commit that builds, and crashes games as they start

Already happened, twice in December 2026: Kirby and the Forgotten Land crashed as the player entered a stage, from the 7th to the 19th, and some Unity games on their first frame, from the 24th to the 27th.

1. The Crashing versions workflow finds it in the players' sessions, once at least three copies crashed at the same place, and lists the games, the commit since which they crash and the last they ran from ([decision 251](decisions/251.md)).
2. The project reads nxnative's history between the two, and writes the exact commits, and the one that mended them once there is one, in [`crashing-known.json`](../telemetry/crashing-known.json). It writes there, too, a crash that too few copies met for the workflow to tell.
3. Cartouche for Mac reads the list each time it looks at nxnative: it builds again the games built from those commits, from the newest once nxnative has mended them, else from the last they ran from, and builds none of these games from them ([decision 255](decisions/255.md)). A player who reports one is told so.

### nxnative's repository gone, closed or taken down

What stops: new players, who have no checkout yet. What goes on: every game already installed, Cartouche, its saves and its console; and each Mac that built with nxnative before builds from the commit it has ([builder/README.md](../builder/README.md#when-a-game-is-built-again)).

1. The project says so to the players, once the owner has approved the words: what still works, and that new games wait.
2. The Builder already builds from the commit each Mac has when nxnative's repository does not answer, asks for a password or is gone, and its batch's log says why it did not come. A version of it says so on its pages.
3. Whether the project keeps a copy of nxnative's code, and where, is the owner's choice, made with nxnative's licence and the reason the repository went away. Never after a takedown for a claim: the project does not put back up what was taken down.

### nxnative's licence changes, or a claim targets it

- A licence applies to the commits made under it: the Builder can stay on the last commit under the old one, as the catalog already pins one. The owner chooses.
- Cartouche hosts, lists and links no game, key or firmware, and the Builder builds only what the player dumped from their own console ([decision 1](decisions.md), [LEGAL.md](../LEGAL.md)): a claim against nxnative is not one against those. The owner answers any claim; nothing is taken down or put back without them.

## Apple

### What Cartouche takes from it

- **Signing, every seven days.** A free Apple account signs apps for seven days, three at a time, with ten new App IDs a week ([architecture.md](architecture.md#signing-and-renewal)). Cartouche is one app, and its games run inside it, signed with its certificate. The built-in SideStore renews it through LocalDevVPN, or WireGuard since LocalDevVPN left the App Store on 9 December 2026 ([decision 224](decisions/224.md)), signing in to Apple's servers; the Cartouche Installer installs it, and Cartouche for Mac can renew it ([decision 165](decisions/165.md)).
- **The memory games need.** The increased memory limit capability, and Game Mode, which gives Cartouche 8 GiB on a 12 GB iPhone ([architecture.md](architecture.md#memory)).
- **No JIT.** nxnative runs games natively, and LiveContainer signs them without JIT ([architecture.md](architecture.md#signing-and-renewal)): an iOS that closes JIT does not stop Cartouche.

The clock: an installed copy plays until its signature ends, seven days at most after its last renewal. A stop at Apple that lasts longer than that stops every copy it reaches.

### How the project learns that something changed

- The game measurements give each error of a sign-in, a renewal or an install its cause, such as the Apple account's credentials or the anisette data, and how SideStore ended it, with Apple's HTTP status when it had one ([telemetry/README.md](../telemetry/README.md)).
- Every error Cartouche shows has **Copy the report** under it, which players send.
- The players on a beta of iOS, whose reports come first: on one of iOS 27.3, the picker of a `.p12` did nothing ([#353](https://github.com/cartouche-app/Cartouche/issues/353)).

### Apple changes its servers, or an iOS version breaks a step

Already happened: on 19 or 20 November 2026, Apple's sign-in refused the client name SideStore sent, and sign-ins ended on HTTP 503 until [#280](https://github.com/cartouche-app/Cartouche/pull/280) changed it, in a patch of SideStore and in isideload. From 22 December 2026, it refused some of the machines a sign-in comes from ([decision 245](decisions/245.md)); from the 25th, most of them, and every new sign-in that did not name its app, whatever the account ([decision 248](decisions/248.md)). From 19 to 21 December 2026, its sign-in server often could not answer (HTTP 503), and each such answer ended a sign-in; the programs now ask it again ([decision 249](decisions/249.md)).

1. Find the step and the cause: the measurements' refusals, a report's text.
2. Mend it where it is: a patch of SideStore or LiveContainer in [`app/patches/`](../app/patches/README.md), never their submodules; isideload in the Installer; with its test, as for any fix.
3. A version outside the calendar, if the clock above runs, once the owner says so.
4. The players hear, once the owner has approved the words, what still works and for how long: the games play until their signature ends.

Meanwhile, the player's own certificate does not go through Apple's sign-in: an IPA signed with it, on the iPhone or by the Installer ([decision 89](decisions/089.md)); and Cartouche for Mac renews an iPhone with the Apple session it already has, without signing in again ([decision 165](decisions/165.md)).

### An app of the App Store that Cartouche needs leaves it

Already happened: on 9 or 10 December 2026, LocalDevVPN, the VPN through which the built-in SideStore reaches the iPhone, left the App Store without a word from its developer. The copies already installed kept working; a new player could no longer get it, nor sign in ([decision 224](decisions/224.md)).

1. Check that it is gone: its page of the App Store in a few countries, and Apple's lookup.
2. Keep what still works: a player who has the app goes on with it.
3. Send the others to an app that does the same, free, with what the built-in SideStore already carries, and its test, as for any fix: WireGuard, with SideStore's own tunnel, took LocalDevVPN's place.
4. The players hear, once the owner has approved the words, to keep the app they have, and what to install otherwise.

### Apple closes free accounts' sideloading, or the memory capability

Then Cartouche cannot be what it is for a player with a free account, and no patch mends it. What is left, for the owner to weigh:

- the player's own certificate, from a paid developer account, which the Installer and the IPA for the player's own certificate already take ([decision 89](decisions/089.md));
- whatever iOS still allows for apps that are not from the App Store, where Apple allows them.

The project says so to the players before anything else, once the owner has approved the words.

## GitHub and Cloudflare

- **GitHub** holds the repository, its releases, which Cartouche, Cartouche for Mac and the Installer update from, the site, which GitHub Pages serves, and the CI's Macs. The updates reach the releases through the address of the account the project moved from, which redirects ([decision 111](decisions/111.md), [decision 117](decisions/117.md)); no repository may ever be made there. A suspension of the repository would stop updates and downloads at once, those of the second address of Cartouche's updates too, which passes on what GitHub has ([decision 253](decisions/253.md)). Every night, storage of the owner's, outside GitHub and Cloudflare, takes a copy of each new release with all its files and keeps them all. It serves nobody: where the downloads would go back up is the owner's choice, made with the reason the repository was suspended.
- **The CI's Macs** cost nothing while the repository is public: `xcode-27` is one of GitHub's standard runners, free for a public repository ([decision 111](decisions/111.md)). The CI used about 100 hours of them a day in November 2026, 110 to 130 over the 24 hours to 14 November, and of the same order at the end of the month. The day the repository is private, or GitHub charges public repositories, they cost its price, $0.062 a minute of macOS in November 2026 against $0.006 for Linux: some $11,000 a month at 100 hours a day, less what the project's plan at GitHub includes. Before either, the owner weighs that against fewer Mac jobs, which the CI already keeps to what each change touches, or Macs of the project's own.
- **Cloudflare** holds the domain's records ([domain/README.md](../domain/README.md)), the documentation, the game measurements, the source a player's own SideStore installs Cartouche from, the second address of Cartouche's updates, and Cartouche Cloud, in the account of `cartouche.cloud`. A token that leaks is revoked in Cloudflare's dashboard, then made again by the owner, for one use; an account blocked stops them all together, while the games already installed play on.
