# Security

Cartouche signs in to an Apple account (through its built-in SideStore), signs code on the device, reaches the player's own storage with their passwords, and updates itself from its GitHub releases; on the Mac, Cartouche Builder builds and serves the player's games and updates itself the same way. A flaw in any of these can hurt its users, so please report it privately.

## Reporting a vulnerability

Use GitHub's private vulnerability reporting: the **Security** tab of this repository, then **Report a vulnerability**. Do not open a public issue for a vulnerability.

Include what an attacker can do, the steps to reproduce it and the version or commit you tested.

## Scope

- how Cartouche and its SideStore store and use Apple account credentials and certificates;
- how Cartouche, Cartouche Builder and its console store and use the passwords and keys of the player's storage, and the bridge between Cartouche and Cartouche Builder: its pairing by six digits, its encryption, and what it carries, the games, the saves and the storage connections with their passwords ([decision 125](docs/decisions/125.md));
- the publish guard in `guard/` letting game content through;
- the releases and the source the built-in SideStore installs them from (`app/sidestore-source.json`), with the server at `source.cartouche.cloud` that gives both when GitHub does not answer (`source/`), the releases of Cartouche Builder, which it updates itself from, and of the Cartouche Installer, and the workflows that make them;
- the telemetry server and the project's dashboard in `telemetry/`, and the problem reports the server files;
- the DNS records of cartouche.cloud in `domain/`, and the site they serve;
- the covers Cartouche reads every day from the site, and the workflows that find and publish them.

Vulnerabilities in LiveContainer or SideStore themselves are best reported to those projects too.

## How this repository is protected

- main takes changes only through pull requests, squashed, once CI has passed ([`.github/rulesets`](.github/rulesets)). Nobody pushes to it, the release workflow included: a release proposes its source entry in a pull request of its own ([app/releases/README.md](app/releases/README.md)).
- The release tags, Cartouche's (`v*`), Cartouche for Mac's (`builder-v*`) and the Installer's (`installer-v*`), can't be moved or deleted, and a version the source lists never gets another IPA.
- Every file a release publishes is signed with the project's Ed25519 key, and Cartouche, Cartouche for Mac and the Installer check the signature before they take an update. The key's private half is a secret of the environment `update-signing`, which only main reaches, given to one job of each release workflow that can write nothing; the public half is in [`app/update-signing.env`](app/update-signing.env) ([docs/update-signing.md](docs/update-signing.md)). Every copy also takes the signature of a backup key, whose private half is in no GitHub secret, so that the key, lost or stolen, is replaced by an update ([the backup key](docs/update-signing.md#the-backup-key)).
- Workflows get a read-only token. Only the jobs that publish a release, of Cartouche, Cartouche Builder or the Installer, the jobs that push the branches workflows keep (`release/v<version>`, the covers found for a branch, the screenshots and captures, the game sheets' measurements, nxnative's weekly page), the Branches workflow, which deletes the branches no longer in use, and the Jobs never started workflow, which has GitHub run again the jobs it had no machine for, can write. The site, with Cartouche's sources and the covers, is Pages' deployment of a run of main alone, which no branch holds ([decision 199](docs/decisions/199.md)); `gh-pages` and `live-covers`, which held them before, can't be changed. None of them holds a secret or runs anything installed from a package index; the jobs that hold one, the release workflows' signing jobs, the deploys to Cloudflare, the readers of the telemetry database, the Domain workflow and the covers' search on IGDB, can write nothing to the repository.
- A secret belongs to an environment that only main's runs get, never to the repository: a run on another branch or for a pull request holds none. The Workflow audit fails a pull request with a job that reads a secret outside an environment. Each workflow that reaches Cloudflare takes the token of its use alone, the zone's records, the Workers or a reading of the telemetry's database ([decision 206](docs/decisions/206.md)).
- CodeQL reads the workflows, the Python, the JavaScript and the Rust on every pull request, on main and each week, and files what it finds in the Security tab, which only the maintainers see; its job can write those findings and nothing else ([`codeql.yml`](.github/workflows/codeql.yml)). Swift and C are left out, since reading them would take the CI's Macs.
- Workflows pin each action to a commit, which Dependabot updates, and keep no credentials in their checkouts. The Workflow audit, [zizmor](https://docs.zizmor.sh), fails a pull request that breaks one of these rules.
- Every package the project builds with is pinned by a lock file, which Dependabot watches: once a month for new versions seven days old, at once for a vulnerable one. Workflows install npm packages without their install scripts ([`.github/dependencies`](.github/dependencies/README.md)).
- The repository never holds games, keys, firmware, pairing files, certificates or provisioning profiles ([LEGAL.md](LEGAL.md), [.gitignore](.gitignore)).
