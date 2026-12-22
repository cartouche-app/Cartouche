Cartouche for Mac 0.15.0 builds with an Xcode 27.2 kept beside your Mac's own, says the step a build stopped at before nxnative's first stage, and adds four more games' pages.

- **Xcode 27.2 beside.** When your Mac's Xcode has another Metal compiler than the one nxnative tested its games with, Cartouche for Mac now builds with an Xcode 27.2 kept beside it in Applications, if there is one ready, and leaves your Mac's own Xcode as it is. An Xcode older than 27.0 gets the advice to update it in the App Store again, rather than nxnative's message in English.
- **Where a build stopped.** A build that ended in a second or two, before nxnative's first stage, now names the step it stopped at, reading the game's files, checking the Mac's tools, picking the versions or checking the room, in the last line of the game's log.
- **Game sheets.** Four more games' pages say what they need and what players measured on their iPhones.
- **Reports.** A storage place, a shared folder or a name of yours called Cartouche or nxnative no longer hides those words in the reports and logs you send.
- **Updates.** Cartouche for Mac now also takes an update signed with the project's backup key, which would replace its key if that one were ever lost or stolen.
- **From 0.14.0, 0.13.0, 0.12.0, 0.11.0, 0.10.0, 0.9.0, 0.8.2, 0.8.1, 0.8.0, 0.7.1, 0.7.0 or 0.6.x**, which update themselves to 0.15.0: your settings, your games and their builds stay; from 0.7.1 or older, the app takes its new name, Cartouche, at its first start.
- **From 0.5.0 or older**, which do not find this version by themselves since Cartouche's repository moved to its own organization on GitHub: download it once, and it updates itself again after that. Your settings, your games and their builds stay.

Download `Cartouche-Builder-0.15.0.dmg`, for a Mac with Apple silicon (nxnative builds on macOS 26.6 or later), open it and drag **Cartouche** onto **Applications**. The app is not notarized: the first time, open **System Settings › Privacy & Security** and click **Open Anyway**. Its updates then open without asking.

Your games are yours: the builder builds the dumps of your own Switch, and shares nothing. How it works: [builder/README.md](https://github.com/cartouche-app/Cartouche/blob/main/builder/README.md).
