# Dependencies

What the project builds with comes from other people's packages: Rust crates for the Installer and for the signer Cartouche for Mac ships, npm packages for the Installer's window and for the documentation, SwiftNIO for Cartouche for Mac and the storage tests, and Python packages pinned with their hashes for the disk image and the storage tests' FTP server. Each kind is pinned by a lock file: `Cargo.lock`, `package-lock.json`, `Package.resolved` or `requirements*.txt`.

- [Dependabot](../dependabot.yml) proposes their new versions once a month, one pull request for each lock file, minor and patch versions together, once a version is seven days old; a new major version comes in a pull request of its own. Its security updates, which the repository's settings turn on, propose a fixed version as soon as a vulnerable one is known, without the wait.
- zip and rootcause move with isideload, which the Installer and the signer sign and install with, so Dependabot proposes no version of theirs that isideload does not take: not zip's next major, as the Installer checks an IPA with the zip isideload unpacks it with ([decision 193](../../docs/decisions/193.md)), nor rootcause's next 0.x version, as isideload returns its errors in rootcause's `Report`.
- Workflows install npm packages with `npm ci --ignore-scripts`: an install script would run with the job's token and secrets before any test, and none of the packages the project uses needs one ([decision 190](../../docs/decisions/190.md)).

[`check_dependencies.py`](check_dependencies.py), in the CI's Workflow audit, fails when a lock file is in a folder Dependabot does not watch for its ecosystem, as a new package of the repository would be, and when a workflow runs `npm ci` or `npm install` without `--ignore-scripts`.

Tests: `python3 -m unittest discover -s .github/dependencies -v` (they need PyYAML).
