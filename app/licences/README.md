# Licences

The licences of the free software each app of Cartouche is built with, gathered as the app is built ([decision 271](../../docs/decisions/271.md)). The page **Licences** shows them: **System › Licences** in Cartouche, on the iPhone and on the Mac, **Settings › Licences** in the Cartouche Installer.

[`collect.py`](collect.py) reads them in the very sources the app is built from: the Swift packages Xcode or `swift build` resolved, the crates Cargo resolved for the machine the app runs on, the npm packages of the Installer's window. It writes one JSON file for each app, `CartoucheLicences.json`: the works by name, each with its version, its licence, its project's page, and each licence's text once.

| App | Built by | Its file |
| --- | --- | --- |
| Cartouche | [`build.sh`](../scripts/build.sh), once LiveContainer and SideStore are built | at the app's root |
| Cartouche for Mac | [`bundle.sh`](../../builder/mac/bundle.sh), with the crates of its helper, which the helper's [`build.sh`](../../builder/mac/signer/build.sh) gathers | `Contents/Resources` |
| Cartouche Installer | its window's build, `npm run build` in [`installer/`](../../installer/README.md) | in the window |

## What no package manager names

[`works.json`](works.json) has it:

- **`apps`**: the app itself, and the works inside its sources or that it downloads ready built, such as litehook inside LiveContainer's. `gallery` is the launcher's gallery, whose screenshots the documentation and each pull request show.
- **`rust`**: Rust's own library, in each program written in it.
- **`ready_built`**: the libraries a Swift package brings already built, by the name of each. `of` is a part of the address of the build that was looked at, and `works` what it is made of.
- **`packages`**: a Swift package whose licence `collect.py` cannot find by itself, under its identity: its `licence`, and its `texts` when the package has none. `own` is the project's own package, which is no other work.

A work has its `name`, its `licence` as [SPDX](https://spdx.org/licenses/) writes it, its project's page in `url` and its `texts`, files of this repository or of its submodules. [`texts/`](texts/) has the standard texts, whose line `<copyright>` becomes the work's own `copyright`.

`crates` names [`ready-built/SideStore-crates.json`](ready-built/SideStore-crates.json), what the two libraries SideStore links ready built are made of that are written in Rust. [`ready_built.py`](ready_built.py) writes it, by hand, from the libraries themselves.

## When a build stops

`collect.py` stops a build rather than let an app ship without the licence of a work it carries, and says what to write:

- **no licence found in a package**: look for it in its project's own pages, then add the package to `packages`.
- **a library ready built that no one named**: find what it is made of, and add it to `ready_built`.
- **another build of a library**: see what changed in what it is made of, then change `of`, and the versions in `works`. For `IDevice` and `EMProxy`, run `python3 app/licences/ready_built.py FILE...` on the new libraries first, which rewrites `ready-built/SideStore-crates.json`.
- **a file of `works.json` that is gone**: a submodule has moved; name the file where it is now.

Its tests: `python3 -m unittest discover -s app/tests -p 'test_licences.py' -v`.
