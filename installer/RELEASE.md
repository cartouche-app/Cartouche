Cartouche Installer 0.2.10 gives Apple what it has asked of every sign-in since 25 December.

- Signing in to Apple: since 25 December, Apple has refused every new sign-in, whatever the account and its password (-20970, "Your account information was entered incorrectly."). The installer now gives Apple the app's name, which Apple has come to ask for. When Apple refuses the sign-in before it checks the password (-29004, "possible environment mismatch"), as it often has since 22 December, the installer tries again by itself, for up to half a minute. No need to use Reset anisette state in Settings any more. Not tried with a real account yet.
- A Cartouche that must sign in again before it can update: install Cartouche over it with this installer, with the same Apple ID. Your games and saves stay.

## Downloads

- **Mac**, Apple silicon and Intel, macOS 11 or later. `Cartouche-Installer-0.2.10-Mac.dmg`. The first time you open the app, use **System Settings › Privacy & Security › Open Anyway** if macOS asks.
- **Windows** 10 or 11. `Cartouche-Installer-0.2.10-Windows.exe`. If SmartScreen stops it, choose **More info › Run anyway**. Windows needs **Apple Devices** from the Microsoft Store, or iTunes, to reach the iPhone.

Made from [iloader](https://github.com/nab138/iloader) by nab138 (MIT), with isideload and idevice. Not affiliated with iloader or Apple. How it works: [installer/README.md](https://github.com/cartouche-app/Cartouche/blob/main/installer/README.md).
