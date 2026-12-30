Cartouche Installer 0.2.11 gives you more time to find Apple's code, says when its download has stopped, and goes on when Apple's server cannot answer for a moment.

- Two-factor code: the installer waits five minutes for it instead of two, its window has a Cancel button, and a code that never came is explained, with where to find one on the iPhone.
- Signing in to Apple: when Apple's server cannot answer for a moment (error 503), the installer now asks it again by itself, instead of stopping the sign-in. When Apple refuses the sign-in before it checks the password (-29004, "possible environment mismatch"), the installer also keeps trying for longer before it gives up.
- A Cartouche 0.24.0 or older that must sign in again before it can update: install Cartouche over it with this installer, with the same Apple ID. Your games and saves stay.
- Download: when the network stops in the middle of it, the installer no longer waits at the same percentage forever: after a minute it says so, and the same button starts the download again.
- Newer version: from this version on, the installer says when a newer one of it is out, with a button to download it.
- Errors: one you copy now starts with the installer's version and your system's, so that whoever helps you does not have to ask.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.11-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.11-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
