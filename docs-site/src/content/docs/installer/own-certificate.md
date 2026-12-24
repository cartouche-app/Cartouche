---
title: Your own certificate
description: Sign Cartouche with your own signing certificate (.p12) and its provisioning profile, with no Apple account and no weekly renewal.
sidebar:
  order: 2
---

Signing with your Apple account stays the default. If you already have a signing certificate (.p12) and its provisioning profile, the Cartouche Installer can sign Cartouche with them instead: no Apple account, no WireGuard or LocalDevVPN, and no weekly renewal.

Cartouche does not recommend certificate sellers, signing apps or signing services.

## Install with your certificate

1. In the Cartouche Installer, select your iPhone.
2. At the top of the Apple Account step, choose **Certificate (.p12)**.
3. Choose your certificate (.p12), type its password (leave it empty if it has none), and choose its profile (`.mobileprovision`).
4. Install Cartouche. Signing happens on the computer; the Installer signs in to no Apple account.
5. Open Cartouche: it takes your certificate by itself. If iOS asks you to trust the developer or to turn on Developer Mode, do it in Settings.

![Cartouche's setup with your own certificate](../../../assets/screens/iphone-setup-own-certificate.webp)

## What the profile must allow

- **Increased Memory Limit.** Without it, Cartouche and your games have far too little memory for most games. The Installer warns you when the profile lacks it: signing cannot add it.
- **The games' keychain groups.** A wildcard profile with your team's `*` keychain permission covers them.
- **Cartouche's App ID**, a wildcard one that covers it, or one made for a single other app. With the last, Cartouche is installed under that app's identifier, as signing apps do, and its updates need the same profile. The Installer stops if your iPhone already has that app: Cartouche would replace it.

## What changes

- Games start in Cartouche's place: keeping the console behind a game needs the app extensions a single profile cannot sign. A game then has no **Home** button: here is [how to come back to Cartouche](/iphone/playing/#a-game-that-needs-more-memory).
- Cartouche says when a new version is out. Install it from the Installer with your certificate, as the first time: your games, their saves and your certificate stay.
- A certificate that expires or is revoked is replaced the same way: install Cartouche again with the new one.

To go back to your Apple account, install Cartouche again with the Installer's **Apple Account** option.
