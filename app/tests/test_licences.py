"""Checks what gathers the licences the apps' page Licences shows
(app/licences/collect.py, docs/decisions/271.md): the text of the licence of
every work each app carries, from the very sources it is built from.

- of the packages Swift resolved, each work once, with the licence files it
  carries, those of the C code inside it too; not the project's own, nor the
  parts of a package that has the licence for them;
- of the crates Cargo resolved, those the program links, not those its build
  and its tests alone run; of the npm packages, those the window is made of,
  each found where Node finds it;
- a work without a licence file gets its licence's standard text, with its
  authors and without their addresses; one whose licence cannot be told, a
  library linked ready built that works.json does not know, or another build
  of one it knows, stop the build with what to write there;
- the same text is written once, whatever its line ends, and a file kept with
  a part of the app is read back as it was written;
- works.json names files that are there, and the OpenSSL that build.sh links;
- the builds of the iPhone's app, of the Mac's and of the Installer's window
  put the file into the app, a kept SideStore or signer brings its own part,
  and what keeps them tells one gathered otherwise; and the workflows that
  show the page run when what it shows changes.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import contextlib
import io
import json
import plistlib
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "app"
LICENCES = APP / "licences"
sys.path.insert(0, str(LICENCES))

import collect  # noqa: E402
import ready_built  # noqa: E402

MIT = (LICENCES / "texts" / "MIT.txt").read_text(encoding="utf-8")
KNOWN = json.loads(collect.WORKS.read_text(encoding="utf-8"))


def mit(holder: str) -> str:
    return MIT.replace("<copyright>", f"Copyright (c) {holder}")


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text.encode())


class InAFolder(unittest.TestCase):
    """Tests that write packages in a folder of their own."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name).resolve()

    def problems(self, call, *arguments) -> str:
        with self.assertRaises(collect.Problems) as raised:
            call(*arguments)
        return str(raised.exception)


class SwiftPackages(InAFolder):
    """What Swift resolved: workspace-state.json and the checkouts beside
    it, as swift build and Xcode leave them."""

    def resolved(self, packages: list[dict], artifacts: list[dict] = ()) -> Path:
        state = {"object": {"dependencies": packages, "artifacts": list(artifacts)}, "version": 7}
        write(self.folder / "workspace-state.json", json.dumps(state))
        return self.folder

    def remote(self, name: str, files: dict[str, str], version: str = "1.2.3") -> dict:
        for file, text in files.items():
            write(self.folder / "checkouts" / name / file, text)
        return {"packageRef": {"identity": name.lower(), "kind": "remoteSourceControl", "location": f"https://github.com/someone/{name}.git",
                               "name": name},
                "state": {"checkoutState": {"revision": "0123456789abcdef", "version": version}, "name": "sourceControlCheckout"},
                "subpath": name}

    def local(self, name: str, folder: Path) -> dict:
        folder.mkdir(parents=True, exist_ok=True)
        return {"packageRef": {"identity": name.lower(), "kind": "fileSystem", "location": str(folder), "name": name},
                "state": {"name": "fileSystem", "path": str(folder)}, "subpath": name}

    def library(self, name: str, url: str) -> dict:
        return {"packageRef": {"identity": "carrier", "kind": "remoteSourceControl", "location": "https://github.com/someone/Carrier", "name": "Carrier"},
                "source": {"checksum": "0", "type": "remote", "url": url}, "targetName": name}

    def works(self, *arguments) -> dict[str, collect.Work]:
        return {work.name: work for work in collect.swift_works(self.resolved(*arguments), KNOWN)}

    def test_a_package_brings_every_licence_file_it_carries(self):
        works = self.works([self.remote("Kit", {
            "LICENSE.md": mit("Someone"), "Sources/CThing/COPYING": "The licence of the C code inside.",
            "Tests/KitTests/LICENSE": "The licence of what only its tests read.", "Sources/Kit/License.swift": "struct License {}",
            "README.md": "Kit."})])
        self.assertEqual(list(works), ["Kit"])
        kit = works["Kit"]
        self.assertEqual((kit.licence, kit.versions, kit.url), ("MIT", ["1.2.3"], "https://github.com/someone/Kit"))
        self.assertEqual(kit.texts, [collect.normal(mit("Someone")), "The licence of the C code inside."])

    def test_a_package_at_a_commit_says_which(self):
        works = self.works([self.remote("Kit", {"LICENSE": mit("Someone")}, version="")])
        self.assertEqual(works["Kit"].versions, ["0123456"])

    def test_the_project_s_own_package_and_the_parts_of_another_are_no_work_of_their_own(self):
        kit = self.folder / "Kit"
        write(kit / "LICENSE", mit("Someone"))
        works = self.works([self.local("launcher", self.folder / "launcher"), self.local("Kit", kit),
                            self.local("KitPart", kit / "Dependencies" / "KitPart")])
        self.assertEqual(list(works), ["Kit"])

    def test_a_package_without_a_licence_stops_with_what_to_write(self):
        said = self.problems(self.works, [self.remote("Bare", {"README.md": "Bare."}), self.remote("Odd", {"LICENSE": "Ask me first."})])
        self.assertIn('Bare (https://github.com/someone/Bare.git)', said)
        self.assertIn('works.json, under "packages", as "bare"', said)
        self.assertIn('works.json, under "packages", as "odd"', said, "every problem at once, not the first alone")

    def test_a_ready_built_library_brings_the_works_it_is_made_of(self):
        works = self.works([], [self.library("OpenSSL", "https://github.com/someone/OpenSSL/releases/download/3.6.2000/OpenSSL.xcframework.zip"),
                                self.library("IDevice", "https://github.com/someone/idevice/releases/download/v0.1.68-ss-3e55c84/bundle.zip")])
        self.assertEqual(works["OpenSSL"].versions, ["3.6.2"])
        self.assertEqual(works["idevice"].versions, ["0.1.68"])
        self.assertIn("Rust", works, "what is written in Rust carries its standard library")

    def test_a_ready_built_library_no_one_named_stops_the_build(self):
        said = self.problems(self.works, [], [self.library("Newcomer", "https://github.com/someone/Newcomer/releases/download/1/N.zip")])
        self.assertIn("the library Newcomer of the Swift package Carrier, ready built", said)
        self.assertIn('works.json, under "ready_built"', said)

    def test_another_build_of_a_ready_built_library_stops_the_build(self):
        url = "https://github.com/someone/OpenSSL/releases/download/3.6.6000/OpenSSL.xcframework.zip"
        said = self.problems(self.works, [], [self.library("OpenSSL", url)])
        self.assertIn("another build than works.json's, of /3.6.2000/", said)
        self.assertIn(url, said)

    def test_xcode_s_packages_are_those_of_the_project_asked_for(self):
        derived = self.folder / "Library" / "Developer" / "Xcode" / "DerivedData"
        for name in ("Other", "App"):
            write(derived / f"{name}-abc" / "info.plist", plistlib.dumps({"WorkspacePath": str(self.folder / f"{name}.xcodeproj")}).decode())
        with mock.patch.object(Path, "home", return_value=self.folder):
            self.assertEqual(collect.xcode_packages(self.folder / "App.xcodeproj"), derived / "App-abc" / "SourcePackages")
            self.assertIn("Xcode has built no", self.problems(collect.xcode_packages, self.folder / "Gone.xcodeproj"))


class Crates(InAFolder):
    """What `cargo metadata` says of a program."""

    def crate(self, name: str, version: str = "1.0.0", files: dict[str, str] = {}, depends: dict[str, str | None] = {}, **more) -> dict:
        folder = self.folder / f"{name}-{version}"
        folder.mkdir()
        for file, text in files.items():
            write(folder / file, text)
        package = {"id": f"{name}@{version}", "name": name, "version": version, "manifest_path": str(folder / "Cargo.toml"),
                   "license": None, "license_file": None, "repository": None, "authors": [], **more}
        node = {"id": package["id"], "deps": [{"name": on, "pkg": on, "dep_kinds": [{"kind": kind}]} for on, kind in depends.items()]}
        return {"package": package, "node": node}

    def works(self, *crates: dict) -> dict[str, collect.Work]:
        """The works of the first of CRATES, the program."""
        metadata = {"packages": [crate["package"] for crate in crates], "workspace_members": [crates[0]["package"]["id"]],
                    "resolve": {"nodes": [crate["node"] for crate in crates]}}
        return {work.name: work for work in collect.works_of_metadata(metadata)}

    def test_what_the_program_links_and_not_what_only_builds_or_tests_it(self):
        both = {"LICENSE-MIT": mit("Someone"), "LICENSE-APACHE": "Apache License, Version 2.0"}
        works = self.works(
            self.crate("app", depends={"linked@1.0.0": None, "builder@1.0.0": "build", "tester@1.0.0": "dev"}),
            self.crate("linked", files=both, depends={"deeper@2.0.0": None}, license="MIT/Apache-2.0", repository="https://github.com/someone/linked"),
            self.crate("deeper", "2.0.0", {"LICENSE": mit("Someone else")}, license="MIT"),
            self.crate("builder", files={"LICENSE": mit("Nobody")}, license="MIT"),
            self.crate("tester", files={"LICENSE": mit("Nobody")}, license="MIT"))
        self.assertEqual(sorted(works), ["deeper", "linked"])
        self.assertEqual((works["linked"].licence, works["linked"].url), ("MIT OR Apache-2.0", "https://github.com/someone/linked"))
        self.assertEqual(works["linked"].texts, ["Apache License, Version 2.0", collect.normal(mit("Someone"))])
        self.assertEqual(works["deeper"].url, "https://crates.io/crates/deeper", "without a repository, its page at crates.io")

    def test_without_a_licence_file_the_standard_text_with_the_authors_names(self):
        works = self.works(self.crate("app", depends={"bare@1.0.0": None}),
                           self.crate("bare", license="MIT OR Apache-2.0", authors=["Ada <ada@example.org>", "Grace <grace@example.org>"]))
        text, = works["bare"].texts
        self.assertTrue(text.startswith("The crate bare, by Ada, Grace, names this licence and carries no copy of it.\n\n"), text[:200])
        self.assertIn("Copyright (c) Ada, Grace\n", text)
        self.assertNotIn("@", text)
        self.assertIn("Permission is hereby granted", text)

    def test_a_licence_file_the_package_names_whatever_its_name(self):
        works = self.works(self.crate("app", depends={"named@1.0.0": None}),
                           self.crate("named", files={"TERMS": mit("Someone")}, license_file="TERMS"))
        self.assertEqual((works["named"].licence, works["named"].texts), ("MIT", [collect.normal(mit("Someone"))]))

    def test_a_crate_whose_licence_has_no_text_stops_the_build(self):
        said = self.problems(self.works, self.crate("app", depends={"odd@1.0.0": None}), self.crate("odd", license="Odd-1.0"))
        self.assertEqual(said, "the crate odd 1.0.0: no licence file in it, and texts/ has no text of Odd-1.0")

    def test_cargo_is_asked_for_each_machine_and_its_refusal_said(self):
        metadata = {"packages": [], "workspace_members": [], "resolve": {"nodes": []}}
        with mock.patch.object(collect.subprocess, "run", return_value=mock.Mock(returncode=0, stdout=json.dumps(metadata))) as run:
            self.assertEqual(collect.cargo_works(Path("Cargo.toml"), ["one-target", "another-target"]), [])
        command = run.call_args.args[0]
        self.assertEqual([command[at + 1] for at, word in enumerate(command) if word == "--filter-platform"], ["one-target", "another-target"])
        self.assertIn("--locked", command)
        self.assertEqual(run.call_args.kwargs["encoding"], "utf-8", "Cargo writes UTF-8 on Windows too")
        with mock.patch.object(collect.subprocess, "run", return_value=mock.Mock(returncode=101, stderr="error: the lock file needs to be updated")):
            self.assertIn("the lock file needs to be updated", self.problems(collect.cargo_works, Path("Cargo.toml"), ["one-target"]))


class NpmPackages(InAFolder):
    """What `npm ci` put in node_modules."""

    def test_what_the_window_is_made_of_each_where_node_finds_it(self):
        def package(where: str, files: dict[str, str] = {}, **more) -> dict:
            name = where.rpartition("node_modules/")[2]
            write(self.folder / where / "package.json", json.dumps({"name": name, "version": "1.0.0", "license": "MIT", **more}))
            for file, text in files.items():
                write(self.folder / where / file, text)
            return {"version": more.get("version", "1.0.0"), "dependencies": more.get("dependencies", {})}

        places = ["node_modules/view", "node_modules/@scope/part", "node_modules/view/node_modules/inner", "node_modules/inner",
                  "node_modules/bundler"]
        packages = {"": {"dependencies": {"view": "^1", "@scope/part": "^1"}, "devDependencies": {"bundler": "^1"}}}
        packages[places[0]] = package(places[0], {"LICENSE": mit("Someone")}, dependencies={"inner": "^2", "absent": "^1"})
        packages[places[1]] = package(places[1], author={"name": "Ada", "email": "ada@example.org"}, dependencies={"inner": "^1"})
        packages[places[2]] = package(places[2], {"LICENSE": mit("Inner")}, version="2.0.0")
        packages[places[3]] = package(places[3], {"LICENSE": mit("Inner")}, version="1.0.0")
        packages[places[4]] = package(places[4], {"LICENSE": mit("Nobody")})
        write(self.folder / "package-lock.json", json.dumps({"packages": packages}))

        works = {work.name: work for work in collect.merged(collect.npm_works(self.folder))}
        self.assertEqual(list(works), ["inner", "@scope/part", "view"], "by name, a scope's @ aside, and not what builds the window")
        self.assertEqual(works["inner"].versions, ["1.0.0", "2.0.0"])
        self.assertEqual(works["view"].url, "https://www.npmjs.com/package/view")
        self.assertIn("Copyright (c) Ada\n", works["@scope/part"].texts[0])
        self.assertNotIn("example.org", works["@scope/part"].texts[0])


class TheFile(InAFolder):
    """What collect.py writes, and reads back."""

    def test_every_standard_text_is_the_licence_its_file_says(self):
        # The others are a work's own words, which works.json names.
        own = {"FontAwesome", "Unicorn", "WebView2"}
        texts = {path.stem: path for path in (LICENCES / "texts").glob("*.txt")}
        self.assertLessEqual(own, set(texts))
        for name in sorted(set(texts) - own):
            with self.subTest(name):
                self.assertEqual(collect.identify(collect.read_text(texts[name])), name)

    def test_a_text_is_kept_once_whatever_its_line_ends(self):
        works = [collect.Work(name, "MIT", [collect.normal(mit("Someone").replace("\n", end) + end * 3)])
                 for name, end in (("one", "\n"), ("Two", "\r\n"), ("three", "\r"))]
        file = collect.as_json(None, works)
        self.assertEqual(len(file["texts"]), 1)
        self.assertEqual([(work["name"], work["texts"]) for work in file["works"]], [("one", [0]), ("three", [0]), ("Two", [0])])

    def test_a_work_found_twice_is_shown_once_with_its_versions_in_order(self):
        works = [collect.Work("log", "MIT", ["new"], "", ["0.10.2"]), collect.Work("Log", "MIT", ["old"], "", ["0.9.8"]),
                 collect.Work("log", "ISC", ["other"], "", ["3.0.0"])]
        file = collect.as_json(None, works)
        self.assertEqual([(work["name"], work["licence"], work["version"]) for work in file["works"]],
                         [("log", "ISC", "3.0.0"), ("log", "MIT", "0.9.8, 0.10.2")])

    def test_only_an_address_a_browser_opens_safely_is_kept(self):
        for given, kept in {"git+https://github.com/a/b.git": "https://github.com/a/b", "git://github.com/a/b": "https://github.com/a/b",
                            "http://example.org/x": "https://example.org/x", "git@github.com:a/b.git": "", "file:///etc": "",
                            "javascript:alert(1)": "", None: ""}.items():
            self.assertEqual(collect.https(given), kept, given)

    def test_a_part_built_apart_is_added_as_it_was_written(self):
        part, whole = self.folder / "part.json", self.folder / "whole.json"
        works = [collect.Work("Kit", "MIT", [collect.normal(mit("Someone")), "Another."], "https://example.org/kit", ["1.0", "2.0"])]
        part.write_text(json.dumps(collect.as_json(None, works)), encoding="utf-8")
        self.assertEqual(collect.works_in(part), works)
        with contextlib.redirect_stdout(io.StringIO()) as said:
            self.assertEqual(collect.main(["--app", "mac", "--with", str(part), "--out", str(whole)]), 0)
        file = json.loads(whole.read_text(encoding="utf-8"))
        self.assertEqual([work["name"] for work in file["works"]], ["Kit", "nxnative"])
        self.assertEqual((file["app"]["name"], file["app"]["licence"]), ("Cartouche", "AGPL-3.0"))
        self.assertEqual([file["texts"][number] for number in file["app"]["texts"]], [collect.read_text(ROOT / "LICENSE")])
        self.assertIn("licences: 2 works, 4 texts", said.getvalue())

    def test_a_problem_is_said_and_no_file_is_written(self):
        write(self.folder / "workspace-state.json", json.dumps({"object": {"artifacts": [
            {"packageRef": {"name": "Carrier"}, "source": {"url": "https://example.org/x"}, "targetName": "Newcomer"}], "dependencies": []}}))
        out = self.folder / "out.json"
        with contextlib.redirect_stderr(io.StringIO()) as said:
            self.assertEqual(collect.main(["--app", "mac", "--swift", str(self.folder), "--out", str(out)]), 1)
        self.assertIn("licences: the library Newcomer", said.getvalue())
        self.assertFalse(out.exists())


class ReadyBuilt(unittest.TestCase):
    """What a library written in Rust tells of the crates it is made of
    (app/licences/ready_built.py)."""

    def test_the_crates_a_library_names(self):
        registry = b"/Users/runner/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f"
        data = b"\0".join([registry + b"/tokio-1.48.0/src/runtime/task/core.rs", registry + b"/x25519-dalek-2.0.0-rc.3/src/x25519.rs",
                           registry + b"/tokio-1.48.0/src/lib.rs", b"/rustc/abc/library/core/src/str/mod.rs"])
        self.assertEqual(ready_built.named(data), {"tokio": {"1.48.0"}, "x25519-dalek": {"2.0.0-rc.3"}})

    def test_a_crate_is_held_to_the_version_the_library_names(self):
        manifest = ready_built.manifest({"tokio": {"1.48.0"}, "rand_core": {"0.6.4", "0.9.3"}, "gone": {"0.10.0"}}, {("gone", "0.10.0")})
        self.assertIn('tokio = { version = "=1.48.0", features = ["full"] }', manifest)
        self.assertIn('package = "rand_core", version = "=0.6.4"', manifest)
        self.assertIn('package = "rand_core", version = "=0.9.3"', manifest, "two versions Cargo keeps apart")
        self.assertIn('package = "gone", version = "0.10.0"', manifest, "one its author withdrew, or the nearest to it")

    def test_the_file_kept_is_what_the_two_libraries_are_made_of(self):
        works = {work.name: work for work in collect.works_in(ready_built.OUT)}
        for name in ("idevice", "boringtun", "tokio"):
            self.assertIn(name, works)
        self.assertEqual([name for name, work in works.items() if not work.texts or not work.licence], [])
        self.assertIn(f"/v{works['idevice'].versions[0]}-", KNOWN["ready_built"]["IDevice"]["of"])


class WorksFile(unittest.TestCase):
    """app/licences/works.json, what collect.py cannot find by itself."""

    def entries(self) -> list[dict]:
        listed = KNOWN["rust"] + [work for library in KNOWN["ready_built"].values() for work in library.get("works", [])]
        for app in KNOWN["apps"].values():
            listed += [app["app"], *app["works"]]
        return listed

    def test_each_work_has_its_name_licence_page_and_text(self):
        for entry in self.entries():
            with self.subTest(entry["name"]):
                self.assertLessEqual(set(entry), {"name", "version", "licence", "url", "copyright", "texts"})
                self.assertTrue(entry["licence"] and entry["texts"])
                self.assertEqual(collect.https(entry["url"]), entry["url"])

    def test_every_file_it_names_is_there(self):
        named = {text for entry in self.entries() + list(KNOWN["packages"].values()) for text in entry.get("texts", [])}
        named |= {part["crates"] for part in [*KNOWN["apps"].values(), *KNOWN["ready_built"].values()] if "crates" in part}
        for path in sorted(named):
            # A submodule that is not checked out has nothing in it: the
            # build that needs it stops at a file that is gone.
            submodule = next((folder for folder in ("app/LiveContainer/litehook", "app/LiveContainer", "app/SideStore") if path.startswith(f"{folder}/")), None)
            if submodule and not any((ROOT / submodule).iterdir() if (ROOT / submodule).is_dir() else ()):
                continue
            self.assertTrue((ROOT / path).is_file(), f"works.json names {path}, which is gone")

    def test_a_standard_text_says_whose_work_it_is(self):
        for entry in self.entries():
            problems: list[str] = []
            texts = collect.texts_of(entry, problems)
            if not problems:
                with self.subTest(entry["name"]):
                    self.assertNotIn("<copyright>", "\n".join(texts))

    def test_the_iphone_names_no_openssl_the_build_does_not_download(self):
        # LiveContainer signs with iOS's own signer since January 2027, and
        # links no OpenSSL; should build.sh download one again, it is named
        # with its version (app/tests/test_openssl.py).
        named = [work for work in KNOWN["apps"]["iphone"]["works"] if work["name"] == "OpenSSL"]
        self.assertNotIn("OPENSSL_URL", (APP / "scripts" / "build.sh").read_text(encoding="utf-8"))
        self.assertEqual(named, [])

    def test_the_works_livecontainer_says_it_adapted_are_named(self):
        # Its signer's reader of a .p12 says "Adapted from CodeSignKit by
        # Magesh K (AGPL-3.0)": each work a file of LiveContainer says it
        # adapted is in the iPhone's works.
        livecontainer = ROOT / "app" / "LiveContainer"
        if not (livecontainer / "LiveContainerSwiftUI").is_dir():
            self.skipTest("app/LiveContainer is not checked out: git submodule update --init app/LiveContainer")
        adapted = {}
        for path in sorted((livecontainer / "LiveContainerSwiftUI").rglob("*")):
            if path.suffix in {".swift", ".m", ".h", ".c"} and path.is_file():
                for name, licence in re.findall(r"Adapted from (\w+) by [^(\n]+\(([\w.-]+)\)", path.read_text(encoding="utf-8", errors="replace")):
                    adapted[name] = licence
        self.assertIn("CodeSignKit", adapted)
        named = {work["name"]: work for work in KNOWN["apps"]["iphone"]["works"]}
        for name, licence in adapted.items():
            with self.subTest(name):
                self.assertIn(name, named, f"LiveContainer carries {name}: name it in works.json")
                self.assertEqual(named[name]["licence"], licence)


class Builds(unittest.TestCase):
    """Each app gets its file as it is built."""

    @staticmethod
    def said(path: str) -> str:
        """The file at PATH, its lines continued with a \\ joined."""
        return re.sub(r"\\\n\s*", "", (ROOT / path).read_text(encoding="utf-8"))

    def test_the_iphone_s_app_carries_them_those_of_a_kept_sidestore_too(self):
        build, package = self.said("app/scripts/build.sh"), self.said("app/scripts/package.sh")
        self.assertIn('collect.py" --xcode "$WORK/src/SideStore/AltStore.xcodeproj" --out "$WORK/SideStore-licences.json"', build)
        self.assertIn('cp "$WORK/SideStore-licences.json" "$SIDESTORE_CACHE/SideStore-licences.json"', build)
        self.assertIn('cp "$SIDESTORE_CACHE/SideStore-licences.json" "$WORK/SideStore-licences.json"', build)
        self.assertIn('collect.py" --app iphone --xcode "$WORK/src/LiveContainer/LiveContainer.xcodeproj" '
                      '--with "$WORK/SideStore-licences.json" --out "$WORK/CartoucheLicences.json"', build)
        self.assertIn('--licences "$WORK/CartoucheLicences.json"', build)
        self.assertIn('cp "$LICENCES" "$APP/CartoucheLicences.json"', package)
        self.assertIn("${LICENCES:?}", package, "an app without them is not packaged")
        key = build[build.index("sidestore_key() {"):build.index('if [ "$PRINT_KEY" = true ]')]
        for part in ('"$LICENCES"/*.py', '"$LICENCES/works.json"', '"$LICENCES"/texts/*', '"$LICENCES"/ready-built/*'):
            self.assertIn(part, key, "a SideStore kept before a change of what gathers them is not taken again")

    def test_the_mac_s_app_carries_them_those_of_its_signer_too(self):
        self.assertIn('collect.py" --app mac --swift "$here/.build" --with "$(dirname "$signer")/cartouche-signer-licences.json" '
                      '--out "$app/Contents/Resources/CartoucheLicences.json"', self.said("builder/mac/bundle.sh"))
        self.assertIn('collect.py" --cargo "$here/Cargo.toml" --target "$target" --out "$(dirname "$signer")/cartouche-signer-licences.json"',
                      self.said("builder/mac/signer/build.sh"))
        workflow = self.said(".github/workflows/builder.yml")
        self.assertGreaterEqual(workflow.count("build/signer/cartouche-signer-licences.json"), 2, "kept with the signer, and handed on with it")

    def test_the_installer_s_window_carries_them_for_every_computer(self):
        gathers = self.said("installer/licences.js")
        for argument in ('"--app", "installer"', '"--npm", here', '"--cargo", join(here, "src-tauri", "Cargo.toml")'):
            self.assertIn(argument, gathers)
        self.assertIn("plugins: [catalogs, licences, react()]", self.said("installer/vite.config.ts"))
        self.assertIn('from "virtual:licences"', self.said("installer/src/pages/Licences.tsx"))
        # What installer.yml builds: one app for both Macs, and Windows'.
        workflow = self.said(".github/workflows/installer.yml")
        self.assertIn("--target universal-apple-darwin", workflow)
        self.assertEqual(re.findall(r'"(\w+-\w+-[\w-]+)"', gathers), ["aarch64-apple-darwin", "x86_64-apple-darwin", "x86_64-pc-windows-msvc"])
        for path in ("app/licences/collect.py", "app/licences/works.json", "app/licences/texts/**"):
            self.assertIn(f'"{path}"', workflow[:workflow.index("workflow_dispatch:")])

    def test_the_apps_read_the_file_the_builds_write(self):
        self.assertIn('static let resource = "CartoucheLicences"', self.said("launcher/Sources/CartoucheLicences.swift"))
        self.assertIn('--app gallery --out "$BUILD/CartoucheLicences.json"', self.said("launcher/Gallery/project.sh"))
        self.assertIn("- path: Build/CartoucheLicences.json", self.said("launcher/Gallery/project.yml"))

    def test_new_licences_have_their_screenshots_taken(self):
        workflow = self.said(".github/workflows/screens.yml")
        files = workflow[workflow.index("FILES=("):]
        files = files[:files.index(")")].split()
        shown = {"app/licences/collect.py", "app/licences/works.json", KNOWN["apps"]["gallery"]["crates"]}
        for entry in [KNOWN["apps"]["gallery"]["app"], *KNOWN["apps"]["gallery"]["works"], *KNOWN["rust"]]:
            shown |= set(entry["texts"])
        for path in sorted(shown):
            self.assertTrue(any(path == file or path.startswith(f"{file}/") for file in files), f"screens.yml looks at no {path}")


if __name__ == "__main__":
    unittest.main()
