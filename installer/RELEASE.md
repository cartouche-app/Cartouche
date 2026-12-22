Cartouche Installer 0.2.9 also takes a Cartouche signed with the project's backup key, so that a key lost or stolen would not stop it installing Cartouche.

- The backup key: the installer now takes a Cartouche signed with the project's key or with its backup key, which would replace the key if that one were ever lost or stolen. It still downloads no Cartouche without one of these signatures. Nothing else changes.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.9-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.9-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
