"""A game's cheats made for the build installed on this Mac from the file of
another build (cheats.py, api.py cheats-carry, decision 215): with a
simulated nxnative whose scripts/cheat_anchor.py and nx_extract do what the
real ones do as far as the builder sees it, on code modules of a few bytes
that name their build."""

import contextlib
import io
import json
import os
import sys
from pathlib import Path

from cartouche_builder import api, batch, cheats, config as configs, toolchain
from cartouche_builder.paths import Paths

from support import MKW, ODYSSEY, Home, commit, make_dump, make_engine_remote

NAMES = {MKW: "Mario Kart World", ODYSSEY: "Super Mario Odyssey"}
OLD = "8A41C2F09B3D7E15"
NEW = "F3B1A6E2C49D0857"
FIXTURES = Path(__file__).resolve().parents[1] / "mac" / "Tests" / "BuilderKitTests" / "Fixtures"
PLAYER = "/Users/player/Builder"

# nxnative's scripts/cheat_anchor.py as the builder sees it: import writes a
# source of a file whose build is the code's, compile writes the code's
# build's file and meta file in the folder, and a report; FAKE_ANCHOR_FAIL
# ends it as an unresolved anchor does, its path in its words.
FAKE_ANCHOR = '''#!/usr/bin/env python3
import os, sys
from pathlib import Path
def build(nso):
    head = Path(nso).read_bytes()
    if head[:4] != b"NSO0": print("[RED] not an NSO: " + str(Path(nso).resolve()), file=sys.stderr); sys.exit(1)
    return head[0x40:0x48].hex().upper()
args = sys.argv[1:]
command, nso = args[0], args[args.index("--nso") + 1]
log = os.environ.get("FAKE_ANCHOR_LOG")
if log:
    with open(log, "a") as file: file.write(command + "\\n")
if os.environ.get("FAKE_ANCHOR_FAIL"):
    print("[RED] no unique function holds the anchor of Max coins in " + str(Path(nso).resolve()), file=sys.stderr); sys.exit(1)
if command == "import":
    txt, out = Path(args[1]), Path(args[args.index("-o") + 1])
    if not txt.name.upper().startswith(build(nso)): print("[RED] the file names another build", file=sys.stderr); sys.exit(1)
    out.write_text("# imported from " + txt.name + "\\n" + txt.read_text())
    print("wrote " + str(out.resolve())); sys.exit(0)
source, folder, target = Path(args[1]), Path(args[args.index("-o") + 1]), build(nso)
body = source.read_text().split("\\n", 1)[1]
names = [line[1:-1] for line in body.splitlines() if line.startswith("[")]
(folder / (target + ".txt")).write_text(body)
(folder / (target + ".meta.tsv")).write_text("# cheat_anchor.py: compiled from " + source.name + " for build " + target + " on 2026-12-02\\n"
    + "# txt sha256 0\\nname\\tkind\\n" + "".join(name + "\\tdata\\n" for name in names))
print("build " + target + ": " + str(len(names)) + " entries compiled, 1 cheats skipped"); sys.exit(2)
'''

# nxnative's nx_extract as the builder sees it: --contents lists each
# package's content meta, from its name ([v0] the base game, any other
# version an update); an extraction with --manifest writes ExeFS/main, the
# code of the update when there is one, else the base game's, which a
# package's bytes name.
FAKE_NX_EXTRACT = f'''#!{sys.executable}
import sys
from pathlib import Path
args = sys.argv[1:]
if args[1] == "--contents":
    for index, package in enumerate(args[2:]):
        print(f"package {{index}} {{Path(package).name}}")
        title, version = Path(package).name.split("[")[1][:16].lower(), int(Path(package).name.split("[v")[1].split("]")[0])
        print(f"content {{'Application' if version == 0 else 'Patch'}} {{title}} {{version}}")
    sys.exit(0)
base, update, out = args[1], args[2], Path(args[3])
assert "--manifest" in args, args
code = Path(update if update != "-" else base).read_text().split(":")[1]
(out / "ExeFS").mkdir(parents=True)
(out / "ExeFS" / "main").write_bytes(b"NSO0" + bytes(0x3C) + bytes.fromhex(code) + bytes(0x18))
(out / "romfs_nro").mkdir()
'''


def nso(build: str) -> bytes:
    """A code module's header, as nxnative's nso.py reads its build ID."""
    return b"NSO0" + bytes(0x3C) + bytes.fromhex(build) + bytes.fromhex("1E2A3B4C5D6E7F80") + bytes(0x10)


class Carry(Home):
    def setUp(self):
        super().setUp()
        self.remote = make_engine_remote(self.tmp / "remote", NAMES)
        commit(self.remote, "scripts: cheat_anchor.py", {cheats.SCRIPT: FAKE_ANCHOR, toolchain.NATIVE_NX_EXTRACT: FAKE_NX_EXTRACT})
        self.sources = self.tmp / "sources"
        # Mario Kart World's dump: its base game, then its update.
        dump = make_dump(self.sources / "Mario Kart World", MKW)
        (dump / "base" / "exefs" / "main").write_bytes(nso(OLD))
        update = dump / "updates" / "65536"
        (update / "exefs").mkdir(parents=True)
        (update / "exefs" / "main.npdm").write_bytes((dump / "base" / "exefs" / "main.npdm").read_bytes())
        (update / "exefs" / "main").write_bytes(nso(NEW))
        (update / "romfs").mkdir()
        self.games = self.tmp / "games"
        self.games.mkdir()
        self.keys = self.tmp / "prod.keys"
        self.keys.write_text("header_key = " + "00" * 32 + "\n")
        self.paths = Paths.default()
        configs.save(self.paths, configs.Config(sources=str(self.sources), games=str(self.games), keys=str(self.keys),
                                                engine_url=str(self.remote), min_free_gb=0))
        # nxnative's Python environment, as the setup makes it.
        venv = self.paths.python / "bin"
        venv.mkdir(parents=True)
        (venv / "python3").write_text(f'#!/bin/sh\nexec "{sys.executable}" "$@"\n')
        (venv / "python3").chmod(0o755)
        self.call("library", "--update")
        (self.paths.engine / toolchain.NATIVE_NX_EXTRACT).chmod(0o755)
        # The game's cheats folder on this Mac, with the file of its old
        # build, two of its cheats ticked, one ticked on the player's Mac
        # that their iPhone keeps off, and a value typed.
        self.folder = self.tmp / "nxnative" / MKW / "cheats"
        self.folder.mkdir(parents=True)
        (self.folder / f"{OLD}.txt").write_text("[Max coins]\n04100000 0012A4F0 000003E7\n\n[Every character]\n04100000 0012B000 FFFFFFFF\n")
        (self.folder / f"{OLD}.enabled").write_text("Max coins\nEvery character\n")
        (self.folder / f"{OLD}.values").write_text("Max coins\t500\n")
        (self.folder / f"{OLD}.kept").write_text("Faster karts\nMax coins\n")
        self.log = self.tmp / "anchor.log"
        os.environ["FAKE_ANCHOR_LOG"] = str(self.log)
        self.addCleanup(os.environ.pop, "FAKE_ANCHOR_LOG", None)
        self.addCleanup(os.environ.pop, "FAKE_ANCHOR_FAIL", None)

    def call(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = api.main(list(args))
        return code, json.loads(out.getvalue())

    def carry(self, title_id: str = MKW, build: str = NEW, old: str = OLD):
        return self.call("cheats-carry", title_id, "--folder", str(self.folder), "--build", build, "--from", old)

    def test_the_old_builds_file_is_anchored_with_its_code_then_made_for_the_new_one(self):
        code, data = self.carry()
        self.assertEqual(code, 0, data)
        self.assertEqual({k: data[k] for k in ("build", "old", "source", "imported", "compiled", "skipped", "ticks")},
                         {"build": NEW, "old": OLD, "source": f"{OLD}.cheats.toml", "imported": True, "compiled": 2, "skipped": 1, "ticks": 3})
        self.assertEqual(self.log.read_text().split(), ["import", "compile"])
        self.assertEqual((self.folder / f"{NEW}.txt").read_text(), (self.folder / f"{OLD}.txt").read_text())
        self.assertTrue((self.folder / f"{NEW}.meta.tsv").read_text().startswith(f"# cheat_anchor.py: compiled from {OLD}.cheats.toml for build {NEW}"))
        # The ticks and the value typed go with them, by the cheats' names.
        self.assertEqual((self.folder / f"{NEW}.enabled").read_text(), "Max coins\nEvery character\n")
        self.assertEqual((self.folder / f"{NEW}.values").read_text(), "Max coins\t500\n")
        self.assertEqual((self.folder / f"{NEW}.kept").read_text(), "Faster karts\nMax coins\n")
        # The game's code read stays nowhere.
        self.assertEqual([p.name for p in self.paths.root.iterdir() if p.name.startswith("cheats-")], [])
        # The fixture the app's tests decode (EngineAnswerTests).
        answer = json.loads(json.dumps(data).replace(str(self.tmp), PLAYER))
        if os.environ.get("CARTOUCHE_BUILDER_FIXTURES") == "write":
            (FIXTURES / "cheats-carry.json").write_text(json.dumps(answer, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        fixture = json.loads((FIXTURES / "cheats-carry.json").read_text(encoding="utf-8"))
        self.assertEqual(set(fixture), set(answer))

    def test_a_file_compiled_from_a_source_there_is_compiled_again_with_the_new_code_alone(self):
        (self.folder / "Kart.cheats.toml").write_text("# a source\n[Max coins]\n")
        (self.folder / f"{OLD}.meta.tsv").write_text(f"# cheat_anchor.py: compiled from Kart.cheats.toml for build {OLD} on 2026-11-30\n")
        # The old build's code is nowhere: the source does without it.
        (self.sources / "Mario Kart World" / "base" / "exefs" / "main").write_bytes(nso("0123456789ABCDEF"))
        code, data = self.carry()
        self.assertEqual(code, 0, data)
        self.assertEqual((data["source"], data["imported"]), ("Kart.cheats.toml", False))
        self.assertEqual(self.log.read_text().split(), ["compile"])
        self.assertFalse((self.folder / f"{OLD}.cheats.toml").exists())

    def test_the_code_a_build_kept_extracted_is_read_first(self):
        kept = batch.context().workspace.build_folder(MKW) / "extract" / "v65536" / "ExeFS"
        kept.mkdir(parents=True)
        (kept / "main").write_bytes(nso(NEW))
        (self.sources / "Mario Kart World" / "updates" / "65536" / "exefs" / "main").write_bytes(nso("0123456789ABCDEF"))
        code, data = self.carry()
        self.assertEqual(code, 0, data)
        self.assertTrue((self.folder / f"{NEW}.txt").exists())

    def test_packages_are_read_with_nx_extract_and_the_players_keys(self):
        packages = self.sources / "Super Mario Odyssey"
        packages.mkdir()
        (packages / f"Super Mario Odyssey [{ODYSSEY}][v0].nsp").write_text("code:" + OLD)
        (packages / f"Super Mario Odyssey [0100000000010800][v65536].nsp").write_text("code:" + NEW)
        code, data = self.carry(ODYSSEY)
        self.assertEqual(code, 0, data)
        self.assertEqual(data["imported"], True)
        self.assertTrue((self.folder / f"{NEW}.txt").exists())
        # Without the keys, nothing can be read.
        (self.folder / f"{NEW}.txt").unlink()
        self.keys.unlink()
        code, data = self.carry(ODYSSEY)
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"), data)
        self.assertIn("prod.keys", data["error"]["message"])

    def test_without_the_code_of_a_version_it_says_which(self):
        code, data = self.carry(build="0123456789ABCDEF")
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"), data)
        self.assertIn("version of the game installed", data["error"]["message"])
        code, data = self.carry(old="0123456789ABCDEF")
        self.assertEqual((code, data["error"]["kind"]), (2, "bad_request"), data)

    def test_what_the_script_says_when_it_fails_names_no_path(self):
        os.environ["FAKE_ANCHOR_FAIL"] = "1"
        code, data = self.carry()
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"), data)
        message = data["error"]["message"]
        self.assertIn("no unique function holds the anchor of Max coins in main", message)
        self.assertNotIn(str(self.tmp), message)
        self.assertFalse((self.folder / f"{NEW}.txt").exists())

    def test_a_version_with_cheats_already_keeps_them(self):
        (self.folder / f"{NEW}.txt").write_text("[Mine]\n04100000 0012A4F0 00000001\n")
        code, data = self.carry()
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"), data)
        self.assertEqual((self.folder / f"{NEW}.txt").read_text(), "[Mine]\n04100000 0012A4F0 00000001\n")
        self.assertFalse(self.log.exists())

    def test_an_nxnative_without_the_script_says_it_comes_with_its_update(self):
        (self.paths.engine / cheats.SCRIPT).unlink()
        code, data = self.carry()
        self.assertEqual((code, data["error"]["kind"]), (3, "blocked"), data)
        self.assertIn("cheat_anchor.py", data["error"]["message"])

    def test_a_build_is_read_in_its_code_modules_header(self):
        module = self.tmp / "main"
        module.write_bytes(nso(NEW))
        self.assertEqual(cheats.build_of(module), NEW)
        module.write_bytes(b"code")
        self.assertIsNone(cheats.build_of(module))

    def test_a_path_the_script_resolved_through_a_link_leaves_only_its_files_name(self):
        # On a Mac, the temporary folder /var/folders/… is /private/var/folders/…
        # once resolved, as the script names it: a root taken out of it left
        # "/private" glued to the file's name.
        # The test's own folder resolved first: on a Mac, it is under /var too.
        link = self.tmp.resolve() / "link"
        real = Path(f"{self.tmp.resolve()}/private{link}")
        real.mkdir(parents=True)
        link.symlink_to(real)
        said = f"no unique function holds the anchor of Max coins in {real}/scratch/main"
        self.assertEqual(cheats._without_paths(said, [link]), "no unique function holds the anchor of Max coins in main")
