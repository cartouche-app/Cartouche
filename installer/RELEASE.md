Cartouche Installer 0.2.6 installs Cartouche with a profile made for one app, refuses an IPA that is not made like Cartouche's, and checks the project's signature on the Cartouche it downloads.

- A profile made for one app: a provisioning profile made for a single App ID, as some certificates are sold, no longer stops the installer. It installs Cartouche under that App ID, as signing apps do, and says so as soon as you choose the profile. Install Cartouche's updates with the same profile. If your iPhone already has the app that App ID belongs to, the installer stops rather than replace it. Not tried on a real iPhone yet.
- IPAs checked first: before it opens an IPA, the installer now refuses one that holds a symbolic link, or a file compressed otherwise than Cartouche's are, and says why. Cartouche's own IPAs have neither.
- Signed downloads: the installer checks that the Cartouche it downloads carries the signature of Cartouche's project before it installs it. Not tried on a real iPhone yet.
- The project's own address: the installer now downloads Cartouche from the project's repository at its own address, no longer through GitHub's redirect from its former one.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.6-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.6-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
