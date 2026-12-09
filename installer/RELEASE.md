Cartouche Installer 0.2.8 says when Apple will not register one more iPhone or iPad, ends an operation's dialog on a Mac where it could stay stuck, and installs only a Cartouche that Cartouche's project signed.

- Apple's device limit: when Apple will not register one more iPhone or iPad on your Apple Account's team, the installer now says so in your language, with two ways out: another Apple Account for this device, a free one being enough, or, with a paid developer account, the list of its devices. Apple's sentence stays under More details, and a report no longer names the files of the installer's code. Not tried on a real iPhone yet.
- A dialog that ends: on a Mac, the dialog of an install or of the pairing file could stay on Keep the iPhone plugged in and unlocked, with no button to close it, once the installer was done. It now ends with what the operation answered, a success or the step that failed.
- Only a signed Cartouche: the installer now downloads no Cartouche without the signature of Cartouche's project, where 0.2.7 still took one without it.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.8-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.8-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
