Cartouche Installer 0.2.7 signs in to Apple with isideload 0.6, keeps the machine it showed Apple with the version before, and reads IPAs with a newer zip.

- The same machine for Apple: isideload 0.6 keeps the machine the installer shows Apple under a new name. The installer takes over the one that 0.2.6 or an older version made, once, so that Apple asks no code again at your next sign-in, and Reset anisette state forgets both. Not tried on a real iPhone yet.
- IPAs read with zip 9: the installer and isideload now read IPAs with zip 9, which mends the advisories of zip 8. An IPA whose names do not read is refused, as one with a symbolic link still is.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.7-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.7-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
