"""A mod's code, prepared for the game's app on this Mac (modcode.py, decision
212): `api prepare-mod` runs nxnative's scripts/prepare_mod.py with the
rewriter of the commit that built the game's app, taken out of the builder's
checkout, and says why it could not in words that name no path of the Mac's.
nxnative here is a fake one, whose script and rewriter do what the real ones
do to a mod's folder."""

from __future__ import annotations

import contextlib
import io
import json
import os
import subprocess
import sys
from pathlib import Path

from cartouche_builder import api, batch, config as configs, modcode, toolchain
from cartouche_builder.i18n import t
from cartouche_builder.paths import Paths

from support import Home, commit, make_engine_remote

# What nxnative's scripts/prepare_mod.py does to a mod's folder.
FAKE_PREPARE = r'''import os, re, shutil, subprocess, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]


def main() -> int:
    mod = Path(sys.argv[1])
    exefs = mod / "exefs"
    try:
        if not exefs.is_dir():
            raise FileNotFoundError(f"{mod} has no exefs folder")
        if (exefs / "main").is_file():
            print(f"[RED] {exefs / 'main'} replaces the game binary, which is not supported: skipping main", file=sys.stderr)
        plugins = sorted(p for p in exefs.iterdir() if re.match(r"^subsdk[0-9]+$", p.name) and p.is_file())
        if not plugins:
            raise FileNotFoundError(f"{exefs} has no subsdk<N> plugin")
        for plugin in plugins:
            if plugin.read_bytes()[:4] != b"NSO0":
                raise ValueError(f"{plugin} is not an NSO binary")
        tmp, out = exefs / "nxnative.tmp", exefs / "nxnative"
        shutil.rmtree(tmp, ignore_errors=True)
        tmp.mkdir()
        env = {k: v for k, v in os.environ.items() if k != "DM_GAME"}
        for plugin in plugins:
            subprocess.run([sys.executable, str(REPO / "dm/tools/patch_nso.py"), str(plugin), str(tmp), plugin.name], env=env, check=True)
        shutil.rmtree(out, ignore_errors=True)
        tmp.rename(out)
    except (FileNotFoundError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"[RED] {exc}", file=sys.stderr)
        return 1
    print(f"prepared {len(plugins)} plugin(s) in {out}")
    return 0


sys.exit(main())
'''

# What nxnative's dm/tools/patch_nso.py writes of a plugin: its image and its
# fixups, which say here which rewriter made them, the patches of the builds
# it read and the game's profile it was given.
FAKE_PATCH_NSO = r'''import glob, os, sys
REWRITER = "{version}"
plugin, outdir, name = sys.argv[1:4]
data = open(plugin, "rb").read()
assert b"CLAIMED" not in data, "CUTS of build 0123456789abcdef in both dm/games/0100A/patches.py and dm/games/0100B/patches.py"
here = os.path.dirname(os.path.abspath(__file__))
patches = sorted(os.path.relpath(p, os.path.join(here, "..")) for p in glob.glob(os.path.join(here, "../games/*/patches.py")))
open(os.path.join(outdir, name + ".patched.bin"), "wb").write(data)
open(os.path.join(outdir, name + ".fixups.tsv"), "w").write(f"rewriter\t{{REWRITER}}\npatches\t{{','.join(patches)}}\ngame\t{{os.environ.get('DM_GAME', '')}}\n")
print(f"{{name}}: rewritten")
'''

GAME = "0100000000010000"


class ModCode(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", {GAME: "Fake Game"})
        self.first = commit(self.remote, "The rewriter, first", {
            "scripts/prepare_mod.py": FAKE_PREPARE,
            "dm/tools/patch_nso.py": FAKE_PATCH_NSO.format(version="first"),
            f"dm/games/{GAME}/patches.py": "CUTS = {}\n",
        })
        self.second = commit(self.remote, "The rewriter, second", {"dm/tools/patch_nso.py": FAKE_PATCH_NSO.format(version="second")})
        configs.save(Paths.default(), configs.Config(engine_url=str(self.remote), min_free_gb=0))
        self.mods = self.tmp / "user" / "Library" / "Containers" / "Cartouche" / "Mods"

    def set_up(self, python: bool = True) -> None:
        """The builder's checkout of nxnative, at its newest commit, and its
        Python environment as the builder makes it, without packages."""
        ctx = batch.context()
        ctx.engine.update()
        if python:
            venv = ctx.paths.python
            subprocess.run([sys.executable, "-m", "venv", "--without-pip", str(venv)], check=True, capture_output=True)
            stamp = toolchain.requirements_stamp(ctx.engine.requirements, toolchain.venv_python(ctx.paths))
            (venv / toolchain.STAMP).write_text(stamp + "\n")

    def mod(self, name: str, plugins: dict[str, bytes]) -> Path:
        folder = self.mods / name
        (folder / "romfs").mkdir(parents=True)
        (folder / "romfs" / "data.bin").write_bytes(b"data")
        (folder / "exefs").mkdir()
        (folder / "exefs" / "main.npdm").write_bytes(b"META")
        for plugin, data in plugins.items():
            (folder / "exefs" / plugin).write_bytes(data)
        return folder

    def call(self, *args: str) -> tuple[int, dict, str]:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = api.main(list(args))
        return code, json.loads(out.getvalue()), err.getvalue()

    def fixups(self, mod: Path, plugin: str = "subsdk9") -> dict[str, str]:
        text = (mod / "exefs" / "nxnative" / f"{plugin}.fixups.tsv").read_text()
        return dict(line.split("\t", 1) for line in text.splitlines())

    def test_a_mods_code_is_prepared_with_the_rewriter_of_the_commit_that_built_the_game(self):
        """The game's app built by the first commit takes plugins rewritten
        by the first commit's rewriter, though the checkout is at the second;
        the patches of the builds it knows come with it, the game's profile
        never: DM_GAME, which a build sets, reaches no plugin."""
        self.set_up()
        mod = self.mod("Sixty", {"subsdk9": b"NSO0 sixty", "subsdk10": b"NSO0 ten"})
        os.environ["DM_GAME"] = f"dm/games/{GAME}"
        try:
            code, answer, said = self.call("prepare-mod", str(mod), "--build", self.first[:12])
        finally:
            del os.environ["DM_GAME"]
        self.assertEqual(code, 0, answer)
        self.assertEqual(answer["plugins"], 2)
        self.assertEqual(answer["nxnative"], self.first[:12])
        self.assertTrue(answer["matched"])
        self.assertEqual(self.fixups(mod), {"rewriter": "first", "patches": f"games/{GAME}/patches.py", "game": ""})
        self.assertEqual((mod / "exefs" / "nxnative" / "subsdk10.patched.bin").read_bytes(), b"NSO0 ten")
        self.assertIn("subsdk9: rewritten", said)
        self.assertEqual(batch.context().engine.head(), self.second, "the checkout stays where it was")
        self.assertEqual(sorted(p.name for p in Paths.default().root.glob("mod-code-*")), [], "the rewriter taken out goes")

        # The game built anew by the second commit: its own rewriter, in
        # place of what the first wrote. A handmade build's "+dirty" names
        # its commit too.
        code, answer, _ = self.call("prepare-mod", str(mod), "--build", self.second[:12] + "+dirty")
        self.assertEqual(code, 0, answer)
        self.assertEqual((answer["nxnative"], answer["matched"]), (self.second[:12], True))
        self.assertEqual(self.fixups(mod)["rewriter"], "second")

    def test_a_commit_the_checkout_does_not_know_takes_its_own_rewriter(self):
        """A game built by a fork's commit, or by a newer one another Mac
        knew, or whose app names none: the checkout's own rewriter, which the
        answer says is not the game's."""
        self.set_up()
        mod = self.mod("Fork", {"subsdk9": b"NSO0 fork"})
        for build in (["--build", "0123456789ab"], []):
            code, answer, _ = self.call("prepare-mod", str(mod), *build)
            self.assertEqual(code, 0, answer)
            self.assertEqual((answer["nxnative"], answer["matched"]), (self.second[:12], False))
            self.assertEqual(self.fixups(mod)["rewriter"], "second")

    def test_why_the_script_failed_names_the_mod_by_its_name_alone(self):
        """A plugin that is not one: nxnative's own words, in which the mod's
        folder is its name and nothing else of the Mac's shows."""
        self.set_up()
        mod = self.mod("Broken Mod", {"subsdk9": b"MZ not an NSO"})
        code, answer, said = self.call("prepare-mod", str(mod), "--build", self.first[:12])
        self.assertEqual(code, 3)
        self.assertEqual(answer["error"]["kind"], "mod_code")
        self.assertEqual(answer["error"]["message"], t("modcode.failed", error="Broken Mod/exefs/subsdk9 is not an NSO binary"))
        for text in (answer["error"]["message"], said):
            self.assertNotIn(str(self.tmp), text)
            self.assertNotIn(str(Paths.default().root), text)
        self.assertFalse((mod / "exefs" / "nxnative").exists())

    def test_a_rewriter_that_fails_says_its_own_error_not_the_command(self):
        """The rewriter stops: its error is why, not the command the script
        ran, which names every path."""
        self.set_up()
        mod = self.mod("Claimed", {"subsdk9": b"NSO0 CLAIMED"})
        code, answer, _ = self.call("prepare-mod", str(mod), "--build", self.first[:12])
        self.assertEqual(code, 3)
        message = answer["error"]["message"]
        self.assertIn("AssertionError: CUTS of build 0123456789abcdef in both", message)
        self.assertNotIn("returned non-zero exit status", message)
        self.assertNotIn(str(self.tmp), message)

    def test_without_nxnative_set_up_it_says_so(self):
        """No checkout yet, or no Python environment: the Builder sets them
        up, and the mod is prepared then."""
        mod = self.mod("Early", {"subsdk9": b"NSO0 early"})
        code, answer, _ = self.call("prepare-mod", str(mod), "--build", self.first[:12])
        self.assertEqual((code, answer["error"]["kind"], answer["error"]["message"]), (3, "blocked", t("modcode.not_ready")))
        self.set_up(python=False)
        code, answer, _ = self.call("prepare-mod", str(mod), "--build", self.first[:12])
        self.assertEqual((code, answer["error"]["kind"]), (3, "blocked"))
        self.assertFalse((mod / "exefs" / "nxnative").exists())

    def test_a_folder_that_is_not_a_mod_with_code(self):
        self.set_up()
        code, answer, _ = self.call("prepare-mod", str(self.tmp / "nowhere"))
        self.assertEqual((code, answer["error"]["kind"]), (2, "bad_request"))
        folder = self.mods / "Textures"
        (folder / "romfs").mkdir(parents=True)
        code, answer, _ = self.call("prepare-mod", str(folder))
        self.assertEqual((code, answer["error"]["kind"], answer["error"]["message"]), (3, "mod_code", t("modcode.no_code")))

    def test_why_reads_the_last_error_the_script_gave(self):
        self.assertEqual(modcode.why("[RED] Mod/exefs/main replaces the game binary\n[RED] Mod/exefs has no subsdk<N> plugin\n"),
                         "Mod/exefs has no subsdk<N> plugin")
        self.assertEqual(modcode.why("Traceback (most recent call last):\n  File x\nValueError: bad magic\n"
                                     "[RED] Command '['python', 'x']' returned non-zero exit status 1.\n"), "ValueError: bad magic")
        self.assertEqual(modcode.why("Killed\n"), "Killed")
        self.assertEqual(modcode.why(""), "")
