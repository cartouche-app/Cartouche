"""Cartouche for Mac and its helper cartouche-signer say the same things
(decision 165): the kinds of error the helper gives (mac/signer/src/error.rs)
are those its README lists, those the app's words say in the player's words
(mac/Sources/BuilderKit/SignerWords.swift), those their tests go through and
those the telemetry's dashboard names (telemetry/dashboard/blocks.page.js);
the file the helper writes in Cartouche's Documents is the one Cartouche
reads on the iPhone (launcher/Sources/CartoucheRenewalRules.swift); the
helper's folder is the app's; and the Installer's files the helper is built
from start its checks in the CI (.github/workflows/builder.yml), and change
the key under which the CI keeps the helper it built (mac/signer/build.sh)."""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from support import GIT_ENV

BUILDER = Path(__file__).resolve().parents[1]
ROOT = BUILDER.parent


def text(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def helper_kinds() -> list[str]:
    source = text("builder/mac/signer/src/error.rs")
    block = source[source.index("pub fn as_str"):]
    block = block[: block.index("\n    }\n")]
    return re.findall(r'=> "([a-z-]+)"', block)


# What only the app's own mistakes give, which no player can do anything
# about: the words say so with the kind.
TECHNICAL = {"usage", "internal"}


class SignerTest(unittest.TestCase):
    def test_the_readme_lists_every_kind_of_error(self):
        kinds = helper_kinds()
        self.assertIn("certificate-gone", kinds)
        readme = text("builder/mac/signer/README.md")
        line = next(line for line in readme.splitlines() if line.startswith("The kinds of error are "))
        self.assertEqual(re.findall(r"`([a-z-]+)`", line.split(". The stages")[0]), kinds)

    def test_the_app_says_each_kind_in_the_players_words(self):
        words = text("builder/mac/Sources/BuilderKit/SignerWords.swift")
        said = set(re.findall(r'case "([a-z-]+)":', words))
        self.assertEqual(said, set(helper_kinds()) - TECHNICAL)
        tests = text("builder/mac/Tests/BuilderKitTests/SignerPlanTests.swift")
        listed = tests[tests.index("let kinds = ["):]
        listed = listed[: listed.index("]")]
        self.assertEqual(re.findall(r'"([a-z-]+)"', listed), [kind for kind in helper_kinds() if kind not in TECHNICAL])

    def test_the_dashboard_names_each_kind(self):
        page = text("telemetry/dashboard/blocks.page.js")
        names = page[page.index("const MAC_RENEWAL_KINDS = {"):]
        names = names[: names.index("};")]
        # And a sign-in that went through, which has no kind.
        self.assertEqual(set(re.findall(r'"?([a-z-]+)"?: "', names)), {*helper_kinds(), "signed-in"})

    def test_the_app_reads_the_kinds_that_say_what_to_do(self):
        signer = text("builder/mac/Sources/BuilderKit/Signer.swift")
        for kind in re.findall(r'kind == "([a-z-]+)"', signer):
            self.assertIn(kind, helper_kinds())

    def test_cartouche_reads_the_file_the_helper_writes(self):
        helper = text("builder/mac/signer/src/iphone.rs")
        written = re.search(r'pub const RENEWAL_RECORD: &str = "([^"]+)";', helper).group(1)
        self.assertEqual(written, "/Documents/.cartouche/renewal.json")
        rules = text("launcher/Sources/CartoucheRenewalRules.swift")
        read = re.search(r'static let path = "([^"]+)"', rules).group(1)
        self.assertEqual("/Documents/" + read, written)
        # The fields both sides name (the helper's in snake case, which serde
        # writes in camel case), and who renewed it.
        record = helper[helper.index("pub struct RenewalRecord"):]
        record = record[: record.index("}")]
        self.assertIn('#[serde(rename_all = "camelCase")]\npub struct RenewalRecord', helper)
        written_fields = [re.sub(r"_([a-z])", lambda m: m.group(1).upper(), name)
                          for name in re.findall(r"pub ([a-z_]+):", record)]
        self.assertEqual(written_fields, ["bundleIdentifier", "expirationDate", "refreshedDate", "by"])
        for field in written_fields:
            self.assertIn(field, rules)
        self.assertIn('by: "mac"', text("builder/mac/signer/src/renew.rs"))
        self.assertIn('"mac"', rules)

    def test_the_helper_keeps_its_session_in_the_apps_folder(self):
        main = text("builder/mac/signer/src/main.rs")
        self.assertIn('"Library/Application Support/Cartouche Builder/Signer"', main)
        engine = text("builder/mac/Sources/BuilderKit/Engine.swift")
        self.assertIn('appendingPathComponent("Signer", isDirectory: true)', engine)

    def test_the_installers_files_it_is_built_from_start_its_checks(self):
        shared = re.findall(r'#\[path = "(?:\.\./)+(installer/[^"]+)"\]', text("builder/mac/signer/src/lib.rs"))
        self.assertIn("installer/src-tauri/src/anisette.rs", shared)
        files = re.search(r"\bFILES=\((.*?)\)", text(".github/workflows/builder.yml"), re.S).group(1).split()
        self.assertEqual([name for name in shared if name not in files], [])

    def built_from(self) -> set[str]:
        """The files outside the helper's folder that a release build of it reads, from its sources."""
        found, left = set(), list((BUILDER / "mac/signer/src").glob("*.rs"))
        while left:
            source = left.pop()
            # What the tests alone read, at the end of a file, is in no build.
            code = source.read_text(encoding="utf-8").split("#[cfg(test)]")[0]
            for name in re.findall(r'(?:#\[path = |include_(?:str|bytes)!\()"([^"]+)"', code):
                other = (source.parent / name).resolve()
                if other.relative_to(ROOT).as_posix() not in found:
                    found.add(other.relative_to(ROOT).as_posix())
                    left += [other] if other.suffix == ".rs" else []
        return found

    def test_the_key_it_is_kept_under_changes_with_what_it_is_built_from(self):
        script = "builder/mac/signer/build.sh"
        names = set(re.findall(r"(?m)^    ([\w./-]+) \\$", text(script)))
        needed = self.built_from()
        self.assertIn("app/repository.env", needed)
        self.assertEqual(needed - names, set())
        # What gathers the licences of its crates, kept with it.
        self.assertIn("app/licences/collect.py", text(script).split("cargo build")[1])
        self.assertEqual({"app/licences/collect.py", "app/licences/texts", "app/licences/works.json"} - names, set())
        manifest = text("builder/mac/signer/Cargo.toml").split("[dev-dependencies]")[0]
        self.assertNotIn('path = "..', manifest, "another crate of the repository: its files go in build.sh too")
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder)
            for name in names | {"builder/README.md"}:
                (copy / name).parent.mkdir(parents=True, exist_ok=True)
                if (ROOT / name).is_dir():
                    shutil.copytree(ROOT / name, copy / name, ignore=shutil.ignore_patterns("target"))
                else:
                    shutil.copyfile(ROOT / name, copy / name)
            env = {"PATH": "/usr/bin:/bin:/opt/homebrew/bin:/usr/local/bin", **GIT_ENV}

            def key() -> str:
                subprocess.run(["git", "add", "--all"], cwd=copy, env=env, check=True)
                return subprocess.run([copy / script, "--key"], env=env, check=True, capture_output=True, text=True).stdout.strip()

            subprocess.run(["git", "init", "--quiet"], cwd=copy, env=env, check=True)
            keys = [key()]
            self.assertRegex(keys[0], r"^[0-9a-f]{64}$")
            changed = sorted(name for name in names if (ROOT / name).is_file())
            for name in [*changed, "app/licences/texts/MIT.txt", "builder/mac/signer/src/main.rs", "builder/mac/signer/Cargo.lock", script]:
                with (copy / name).open("a") as file:
                    file.write("\n")
                keys.append(key())
                self.assertEqual(len(set(keys)), len(keys), f"{name} changed, and not the key")
            (copy / "builder/README.md").write_text("Other words\n")
            self.assertEqual(key(), keys[-1])


if __name__ == "__main__":
    unittest.main()
