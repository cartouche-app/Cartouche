# The signatures of the releases

Every file a release of Cartouche, of Cartouche for Mac or of the Cartouche Installer publishes is signed with the project's Ed25519 key, and every copy checks that signature before it takes an update ([decision 191](decisions/191.md)). The key's private half is a secret of a GitHub environment that only main reaches: a file that a release, a token or a change outside main put in its place carries no signature of the key, and a signature of one version cannot pass for another's. Every copy also takes the signature of a backup key, whose private half is kept away from GitHub until it replaces the key, lost or stolen ([decision 230](decisions/230.md)).

## What is signed

A signature signs a file's published name, which holds its version, and its SHA-256, as these bytes:

```
Cartouche signed file 1\n<name>\n<sha256, 64 lowercase hexadecimal digits>\n
```

such as `Cartouche-0.19.0.ipa` or `Cartouche-Builder-0.12.0.dmg` for the name. A name is a letter or a digit, then letters, digits, `.`, `-` and `_`, 200 characters at most. The signature is Ed25519's 64 bytes, in base64. [`app/update-signing-vectors.json`](../app/update-signing-vectors.json) gives a key and a backup key, the message built from a name and a SHA-256, and signatures that must check or must not, the backup key's beside the key, which every checker's tests read: Cartouche's and its console's ([`CartoucheReleaseSignature.swift`](../launcher/Sources/CartoucheReleaseSignature.swift)), the Installer's and Cartouche for Mac's signer's ([`update_signature.rs`](../installer/src-tauri/src/update_signature.rs)), and the workflows' ([`app/scripts/update_signing.py`](../app/scripts/update_signing.py)). Its key is RFC 8032's first test key and its backup key the third, never the project's.

| Release | Files signed | Where the signature is |
| --- | --- | --- |
| Cartouche, `v<version>` | `Cartouche-<version>.ipa`, `Cartouche-<version>-Own-Certificate.ipa`, `Cartouche-<version>-SideStore.ipa` | `<name>.sig` beside each in the release, and in the sources: `signature` and `ownCertificateSignature` in [`app/sidestore-source.json`](../app/sidestore-source.json), `signature` in [`app/sidestore-player-source.json`](../app/sidestore-player-source.json), beside the SHA-256 they sign |
| Cartouche for Mac, `builder-v<version>` | `Cartouche-Builder-<version>.dmg` | `Cartouche-Builder-<version>.dmg.sig` beside it |
| The Installer, `installer-v<version>` | `Cartouche-Installer-<version>-Mac.dmg`, `Cartouche-Installer-<version>-Windows.exe` | `<name>.sig` beside each |

## The key

`CARTOUCHE_UPDATE_KEY` in [`app/update-signing.env`](../app/update-signing.env) is the key's public half, its 32 bytes in base64. Each build takes it from there: Cartouche's Info.plist as `CartoucheUpdateKey` ([`app/scripts/build.sh`](../app/scripts/build.sh), [`package.sh`](../app/scripts/package.sh)), Cartouche for Mac's as well ([`builder/mac/bundle.sh`](../builder/mac/bundle.sh)), and the Installer and Cartouche for Mac's signer at compile time. A build that has no key refuses every signature it is given, as `noKey`.

The private half is the secret `CARTOUCHE_UPDATE_SIGNING_KEY`, the key's 32 bytes in base64, of the GitHub environment `update-signing`, whose only deployment branch is main. It is never in the repository, a pull request, an issue, a log or a conversation. The owner made it once, on a Mac, with CryptoKit, and keeps a copy in the Mac's keychain:

```
cat > /tmp/key.swift <<'EOF'
import CryptoKit
let key = Curve25519.Signing.PrivateKey()
print(key.rawRepresentation.base64EncodedString())
print(key.publicKey.rawRepresentation.base64EncodedString())
EOF
OUT=$(swift /tmp/key.swift); rm -f /tmp/key.swift
PRIVATE=$(echo "$OUT" | sed -n 1p); PUBLIC=$(echo "$OUT" | sed -n 2p); unset OUT
security add-generic-password -a cartouche -s "Cartouche update signing key" -w "$PRIVATE"
printf %s "$PRIVATE" | pbcopy; unset PRIVATE
echo "Public key: $PUBLIC"
```

then, in the repository's **Settings › Environments**, made the environment `update-signing`, limited its deployment branches to the branch `main`, added the secret `CARTOUCHE_UPDATE_SIGNING_KEY` with the clipboard's text, and gave the public key to `CARTOUCHE_UPDATE_KEY`, in a pull request.

## The backup key

`CARTOUCHE_UPDATE_BACKUP_KEY` in `app/update-signing.env` is the public half of a second key, which every build carries beside the key: as `CartoucheUpdateBackupKey` in Cartouche's and Cartouche for Mac's Info.plists, and in the Installer and the signer at compile time ([decision 230](decisions/230.md)). Every copy takes a signature of either key. A build without a backup key, or whose backup key is the key, stops.

The backup key signs nothing while it is the backup. Its private half is the secret of no GitHub environment: the owner made it on 20 December 2026 on the same Mac, as the key was made, but kept it under the name `Cartouche update backup signing key` of the keychain rather than in the clipboard, and keeps a second copy off that Mac. `update_signing.py sign` refuses it as `CARTOUCHE_UPDATE_SIGNING_KEY` for as long as `app/update-signing.env` gives it as the backup key.

Should the key be lost, or its private half leak:

1. The owner makes a new backup key, as the backup key was made, and keeps its private half the same way.
2. A pull request makes the backup key `CARTOUCHE_UPDATE_KEY`, and the new one `CARTOUCHE_UPDATE_BACKUP_KEY`.
3. Once it is merged, the owner gives the old backup's private half, from the keychain, to the environment `update-signing` as its secret `CARTOUCHE_UPDATE_SIGNING_KEY`, in place of the key's.
4. The next releases of Cartouche, of Cartouche for Mac and of the Installer are signed with it, which every copy installed takes, since it has that key as its backup, and are built with the new pair: a copy that has taken them no longer trusts the old key.

A copy that has not updated since still trusts the old key, and a file the old key signed could still pass on it: should the key have leaked, these releases are made at once. Should the backup key be lost, or its private half leak, a pull request gives a new backup key, and the releases go on with the key.

## Signing a release

The Release, Builder and Installer workflows each have one job that reaches the environment, **Sign the IPAs**, **Sign Cartouche Builder** and **Sign the installer**, and only when they are run on main from the Actions tab: a pushed tag starts no release since this decision. The job holds no write permission and installs nothing: it downloads the files the build's jobs uploaded, signs each under the name it is published as with `update_signing.py sign`, which runs openssl and Python's standard library, and checks each signature with the repository's public key, so that a secret that is not that key's other half, be it the backup key's, stops the release before anything is published. The publishing job, which can write but never sees the secret, attaches the files with their `.sig`.

For Cartouche, [`add_release.py --signatures`](../app/scripts/add_release.py) also puts each IPA's signature in its entry of the sources, once it has checked it, and refuses an IPA whose address does not end with the name its signature signs. [`check_release_downloads.py --signed`](../app/scripts/check_release_downloads.py) then downloads the IPAs again from the sources' addresses, as the copies will, and checks their signatures against what came down: the run's summary says so, in the words of the pull request *Source: Cartouche X*.

Anyone can check a download with the repository's keys, as the copies do:

```
python3 app/scripts/update_signing.py verify Cartouche-Builder-0.12.0.dmg
```

which reads the signature from `Cartouche-Builder-0.12.0.dmg.sig` beside the file, or from `--signature`; `--name` gives the published name of a file saved under another.

## What each copy checks

- **Cartouche on the iPhone** checks the signature of the IPA it would install, as its install takes it: the built-in SideStore's IPA from the source's `signature`, the IPA for the player's own SideStore from the player's source, the IPA for the player's own certificate from `ownCertificateSignature`, whose address must also end with the name its signature signs. A version refused is not offered: the System page says that Cartouche set it aside, with **Copy the report** ([`CartoucheUpdates.swift`](../launcher/Sources/CartoucheUpdates.swift)). **Update** reads the source again and checks the version again before it hands over, then leaves the built-in SideStore the version and the SHA-256 it checked, in the keychain item `cartouche.expectedUpdate` they share, for an hour. Its *Update Cartouche* and *Reinstall Cartouche* take that item once and install only that version, with that SHA-256, and check the IPA they downloaded against it, whatever SideStore's settings say ([patch 0027](../app/patches/README.md)): a source changed between the two readings, or a file changed on the way, installs nothing. The checks are the same whichever address gave the source and the IPA, GitHub's or the second one at the project's domain, `source.cartouche.cloud`, which both ask when GitHub does not answer ([decision 253](decisions/253.md)): a version refused stays refused, and the other address is not asked.
- **Cartouche for Mac** checks the signature of the disk image of a new version, from the `.sig` of its release, after the SHA-256 published beside it and before it downloads the disk image ([`Updater.swift`](../builder/mac/Sources/BuilderKit/Updater.swift)); its signer, which installs Cartouche again on an iPhone whose certificate is gone, checks the IPA's from the source before it downloads it ([`release.rs`](../builder/mac/signer/src/release.rs)).
- **The Installer** checks the IPA's signature from the source before it downloads Cartouche, and that the address ends with `Cartouche-<version>.ipa` ([`cartouche.rs`](../installer/src-tauri/src/cartouche.rs)). It does not update itself: when a newer version of it is out, it checks the signature of that version's file, from the `.sig` of its release, against the SHA-256 GitHub lists for it, before its window names the version and gives the file's address to the player's browser ([`newer.rs`](../installer/src-tauri/src/newer.rs), [decision 252](decisions/252.md)).

A refusal says which it is: `missing`, no signature where the rule requires one; `wrong`, a signature that is neither the key's nor the backup key's for this file, or the address of another file; `malformed`, a signature, a name or a SHA-256 not in the shape a release gives; `noKey`, a build without the key. Cartouche measures it as an `error` of cause `signature`, with `refusal` and `install` (`builtIn`, `playerSideStore`, `ownCertificate`), and the built-in SideStore's own refusals as the kinds `noExpectedUpdate`, `unexpectedVersion` and `unexpectedFile` ([telemetry/README.md](../telemetry/README.md)); Cartouche for Mac as an error of the domain `BuilderKit.UpdateSignature`, whose code is the refusal's place in that list.

## Two steps

`CARTOUCHE_UPDATE_SIGNATURES` in `app/update-signing.env` says what a copy does with a release that carries no signature, and every build takes it with the key, as `CartoucheUpdateSignatures` in the Info.plists:

1. `accept`, from this decision: a signature that is there must be the key's for the file, and a release without one is still taken, as the releases published before it are.
2. `require`, once the newest release of Cartouche in the source, of Cartouche for Mac and of the Installer are signed: a release without a signature is refused too. A copy built with `require` could not take an unsigned release, so the rule changes only once there is none left for it to take, in a pull request of its own. That is the rule since 6 December 2026: Cartouche 0.20.0, Cartouche for Mac 0.12.0 and the Installer 0.2.7 are signed, and the copies of Cartouche 0.19.0 and of Cartouche for Mac 0.11.0 that took them, the first to check a signature, refused none. The builds that follow carry it.

Any other value than `accept` is `require`.

## The tests' key

The tests of the Installer and of Cartouche for Mac's signer install Cartouche from a fake GitHub ([`github.rs`](../installer/src-tauri/fakes/src/github.rs)) that signs each release it publishes as the Release workflow does, with the vectors' key, RFC 8032's first test key, whose private half anyone has. They give that key to the Installer and to the signer they build (`Environment::new`, the signer's `Environment`), with the rule `app/update-signing.env` gives the build: the same tests pass under `accept` and under `require`, and the tests of a release without a signature under each rule, and of one that another key signed, set the rule themselves. The signer's command line takes the tests' key from `CARTOUCHE_SIGNER_TEST_UPDATE_KEY`, in a debug build alone.

No build for a player takes that key. The Installer and the signer check with the key `app/update-signing.env` gave them when they were compiled (`Environment::system`), and nothing else gives them one; the release build of the signer reads none of the tests' variables, which the Builder workflow checks in the binary it carries; [`test_update_signing.py`](../app/tests/test_update_signing.py) checks that `app/update-signing.env` never holds the vectors' keys, and that its backup key is another key than its key, and the Installer's tests that a release the tests' key signed is refused with the build's own.

## Limits

- A copy trusts only the keys it was built with, the key and the backup key, and changes them by an update signed with the backup key ([The backup key](#the-backup-key)). Should both private halves be lost, the copies built with `require` take no update, and are installed again with the Installer, or Cartouche for Mac downloaded again: the backup's copy off the Mac is kept against that. A copy built before the backup key trusts the key alone until it updates.
- Whoever can run the release workflows on main can sign. The signatures keep out what does not come from main: a release whose files were replaced or added by a token that can write releases, a source changed elsewhere, a file changed on its way to the iPhone or the Mac, an older version offered as a newer one.
- The player's own SideStore is the player's, not the built-in one patch 0027 changes: Cartouche checks the signature before it offers the version, and that SideStore installs what its source lists, checking only the SHA-256 the source gives.
- An IPA for the player's own certificate is downloaded in the browser and signed by the player's signing app: Cartouche checks its signature and its address before it offers the link, and nothing checks the file that comes down.
