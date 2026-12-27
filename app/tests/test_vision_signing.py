"""Checks how zsign signs a game's libraries where Cartouche runs as an iPad
app on an Apple Vision Pro (app/patches/livecontainer/0024, Cartouche#555):
as codesign signs for visionOS, whose AMFI refuses what zsign signs for iOS,
and on an iPhone as it always has.

zsign's sources, as app/scripts/prepare.sh leaves them, are built twice with
this machine's C++ compiler and OpenSSL: with every patch, and with every
patch but 0024. Each signs a library for iOS that clang and lld build here,
with a .p12 the openssl command makes. zsign signs only under the name of
Apple's certificate authority for developers: the .p12's certificate is
issued by an authority of the test's own that bears that name. zsign.mm's
cartouche_signs_for_visionos, which asks iOS whether Cartouche runs on
visionOS, is the test's own here and answers what the test asks.

- On an iPhone, 0024 changes not a byte of the signed library: a SHA-1 code
  directory first, a SHA-256 one beside it, both by pages of 4 KB, under a
  signature whose algorithm OpenSSL names rsaEncryption.
- On visionOS, the library has a single code directory, hashed with SHA-256
  by pages of 16 KB, each page's hash right, and __LINKEDIT in whole pages
  of 16 KB. Its signature verifies over that code directory, names its
  algorithm sha256WithRSAEncryption, and lists that code directory's hash
  alone, cut to 20 bytes in its plist and whole in its
  1.2.840.113635.100.9.2 attribute.
- zsign.mm asks iOS once, with NSProcessInfo's isiOSAppOnVision, outside
  its extern "C" block: with the C++ linkage openssl.h declares it with.

Needs the LiveContainer submodule, clang, a C++ compiler, ld64.lld, the
openssl command and OpenSSL's headers (libssl-dev), which the CI's Ubuntu
has: there, the CI workflow's App sources job fails rather than skip them.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import hashlib
import os
import plistlib
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import ROOT, block, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
FIX = "-sign-for-visionos-as-its-amfi-wants-on-an-apple-vision-pro-only.patch"
ZSIGN = "ZSign"

# The name zsign checks the issuer of the signing certificate against
# (ZSignAsset::GenerateCMS): that of Apple's Worldwide Developer Relations
# authority, G3.
APPLE_G3 = "/CN=Apple Worldwide Developer Relations Certification Authority/OU=G3/O=Apple Inc./C=US"
TEAM = "CARTOUCHE1"
PASSWORD = "cartouche"

# Signs argv[3] in place with the .p12 of argv[1], whose password is
# argv[2], as ZSigner signMachOPathArr: signs each library of a game.
DRIVER = r"""
#include "common.h"
#include "openssl.h"
#include "macho.h"
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fstream>
#include <iterator>

// zsign.mm's, which asks iOS: here, the test's environment answers.
bool cartouche_signs_for_visionos() {
    const char* forWhat = getenv("CARTOUCHE_SIGNS_FOR");
    return forWhat && strcmp(forWhat, "visionos") == 0;
}

extern "C" {
// What LiveContainer's side of zsign gives it (Utils.hpp).
const char* getDocumentsDirectory() { return "/tmp"; }
void writeToNSLog(const char* message) {}
void refreshFile(const char* path) {}
// One time for every signature's signing time, which OpenSSL reads with
// time(): the same library and key sign to the same bytes.
time_t time(time_t* now) {
    if (now) *now = 1798761600;
    return 1798761600;
}
}

int main(int argc, char** argv) {
    if (argc != 4) return 10;
    std::ifstream file(argv[1], std::ios::binary);
    std::string p12((std::istreambuf_iterator<char>(file)), std::istreambuf_iterator<char>());
    ZSignAsset asset;
    if (!asset.InitSimple(p12.data(), (int)p12.size(), NULL, 0, argv[2])) return 11;
    ZMachO macho;
    if (!macho.Init(argv[3])) return 12;
    if (!macho.Sign(&asset, true, "cloud.cartouche.test.game", "", "", "")) return 13;
    return 0;
}
"""

# A game's library: code and constants over several pages of 16 KB, so that
# the signature hashes whole pages and a part of one.
LIBRARY = r"""
const unsigned char cartouche_table[70000] = { 1, 2, 3 };
int cartouche_answer(int index) { return cartouche_table[index % 70000] + 42; }
"""

LC_SEGMENT_64 = 0x19
LC_CODE_SIGNATURE = 0x1D
CSMAGIC_EMBEDDED_SIGNATURE = 0xFADE0CC0
CSSLOT_CODEDIRECTORY = 0
CSSLOT_ALTERNATE_CODEDIRECTORIES = range(0x1000, 0x1005)
CSSLOT_SIGNATURESLOT = 0x10000
# DER: the OID of SHA-256, then an OCTET STRING of 32 bytes, the one hash of
# the 1.2.840.113635.100.9.2 attribute.
SHA256_HASH = bytes.fromhex("0609608648016503040201") + b"\x04\x20"


def fix_patch() -> Path:
    found = sorted(LIVECONTAINER_PATCHES.glob(f"*{FIX}"))
    if len(found) != 1:
        raise AssertionError(f"expected one patch *{FIX} in {LIVECONTAINER_PATCHES.relative_to(ROOT)}, found {len(found)}")
    return found[0]


def zsign_sources(folder: Path, without: Path | None = None) -> Path:
    """zsign's sources as app/scripts/prepare.sh leaves them, every patch
    applied, or every one but WITHOUT, written to FOLDER."""
    patches = LIVECONTAINER_PATCHES
    with tempfile.TemporaryDirectory() as temporary:
        if without is not None:
            for patch in LIVECONTAINER_PATCHES.glob("*.patch"):
                if patch.name != without.name:
                    shutil.copy(patch, temporary)
            patches = Path(temporary)
        for source in sorted((LIVECONTAINER / ZSIGN).rglob("*")):
            if source.suffix in {".cpp", ".h", ".hpp", ".mm"}:
                name = source.relative_to(LIVECONTAINER).as_posix()
                target = folder / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(patched(name, LIVECONTAINER, patches), encoding="utf-8")
    return folder / ZSIGN


def linker() -> str | None:
    """ld64.lld, lld's linker for Mach-O, under any of the names Ubuntu
    gives it."""
    for name in ("ld64.lld", "ld64.lld-20", "ld64.lld-19", "ld64.lld-18", "ld64.lld-17", "ld64.lld-16"):
        if shutil.which(name):
            return shutil.which(name)
    found = sorted(Path("/usr/lib").glob("llvm-*/bin/ld64.lld"))
    return str(found[-1]) if found else None


def compiler() -> str | None:
    return shutil.which("clang++") or shutil.which("c++")


def can_build(folder: Path) -> str | None:
    """Why this machine cannot build and sign the library, or None."""
    if not (shutil.which("clang") and compiler() and shutil.which("openssl")):
        return "needs clang, a C++ compiler and openssl"
    if linker() is None:
        return "needs ld64.lld (lld)"
    probe = folder / "probe.cpp"
    probe.write_text("#include <openssl/cms.h>\nint main() { return 0; }\n")
    if subprocess.run([compiler(), str(probe), "-o", str(folder / "probe"), "-lcrypto"], capture_output=True).returncode:
        return "needs OpenSSL's headers (libssl-dev)"
    return None


def signature(path: Path) -> dict:
    """What the signature of the Mach-O at PATH holds: the file's bytes,
    __LINKEDIT's vmsize, where the signature starts, and its blobs by slot."""
    data = path.read_bytes()
    magic, _, _, _, commands, _, _, _ = struct.unpack_from("<IiiIIIII", data, 0)
    if magic != 0xFEEDFACF:
        raise AssertionError(f"{path.name} is no 64-bit Mach-O")
    offset, linkedit, place = 32, None, None
    for _ in range(commands):
        command, size = struct.unpack_from("<II", data, offset)
        if command == LC_SEGMENT_64 and data[offset + 8:offset + 24].rstrip(b"\0") == b"__LINKEDIT":
            linkedit = struct.unpack_from("<Q", data, offset + 32)[0]
        elif command == LC_CODE_SIGNATURE:
            place = struct.unpack_from("<II", data, offset + 8)
        offset += size
    if place is None:
        raise AssertionError(f"{path.name} has no signature")
    start, length = place
    superblob = data[start:start + length]
    magic, _, count = struct.unpack_from(">III", superblob, 0)
    if magic != CSMAGIC_EMBEDDED_SIGNATURE:
        raise AssertionError(f"{path.name}'s signature is no embedded signature")
    slots = {}
    for index in range(count):
        kind, at = struct.unpack_from(">II", superblob, 12 + 8 * index)
        _, size = struct.unpack_from(">II", superblob, at)
        slots[kind] = superblob[at:at + size]
    return {"data": data, "linkedit": linkedit, "start": start, "slots": slots}


def code_directory(blob: bytes) -> dict:
    (_, _, _, _, hash_offset, _, _, code_slots, code_limit,
     hash_size, hash_type, _, page_size, _) = struct.unpack_from(">IIIIIIIIIBBBBI", blob, 0)
    return {"hashOffset": hash_offset, "codeSlots": code_slots, "codeLimit": code_limit,
            "hashSize": hash_size, "hashType": hash_type, "pageShift": page_size}


def pages_hashed_right(data: bytes, blob: bytes) -> bool:
    """Whether each code slot of the code directory BLOB is the hash of its
    page of DATA."""
    directory = code_directory(blob)
    digest = {1: hashlib.sha1, 2: hashlib.sha256}[directory["hashType"]]
    page = 1 << directory["pageShift"]
    size = directory["hashSize"]
    for index in range(directory["codeSlots"]):
        stored = blob[directory["hashOffset"] + index * size:directory["hashOffset"] + (index + 1) * size]
        if stored != digest(data[index * page:min((index + 1) * page, directory["codeLimit"])]).digest():
            return False
    return True


def extern_c(text: str) -> list[tuple[int, int]]:
    """Where TEXT's extern "C" { } blocks start and end, comments and
    literals left aside."""
    blank = re.compile(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', re.S)
    code = blank.sub(lambda found: re.sub(r"[^\n]", " ", found.group(0)), text)
    spans = []
    for found in re.finditer(r'extern\s+"C"\s*\{', text):
        if code[found.start()] == " ":
            continue
        depth = 0
        for index in range(found.end() - 1, len(code)):
            depth += {"{": 1, "}": -1}.get(code[index], 0)
            if depth == 0:
                spans.append((found.start(), index))
                break
        else:
            raise AssertionError('an extern "C" block does not close')
    return spans


class VisionSigningSourcesTest(unittest.TestCase):
    def test_zsign_asks_ios_once_whether_cartouche_runs_on_visionos(self):
        source = patched(f"{ZSIGN}/zsign.mm", LIVECONTAINER, LIVECONTAINER_PATCHES)
        body = block(source, "bool cartouche_signs_for_visionos()", "cartouche_signs_for_visionos")
        self.assertIn("dispatch_once(", body)
        self.assertRegex(body, r"if \(@available\(iOS 26\.1, \*\)\) \{\s*forVisionOS = \[NSProcessInfo\.processInfo isiOSAppOnVision\];")
        self.assertIn("bool cartouche_signs_for_visionos();", patched(f"{ZSIGN}/openssl.h", LIVECONTAINER, LIVECONTAINER_PATCHES))

    def test_zsign_answers_with_the_linkage_its_callers_declare(self):
        # The test's own answer stands in for zsign.mm's, which only Xcode
        # builds: zsign.mm's must be the one openssl.h declares to zsign's
        # C++, outside any extern "C", or the build refuses it.
        for name, declaration in (("zsign.mm", "bool cartouche_signs_for_visionos() {"),
                                  ("openssl.h", "bool cartouche_signs_for_visionos();")):
            with self.subTest(name):
                source = patched(f"{ZSIGN}/{name}", LIVECONTAINER, LIVECONTAINER_PATCHES)
                at = source.index(declaration)
                inside = [span for span in extern_c(source) if span[0] < at < span[1]]
                self.assertEqual(inside, [], f'{name} has it in an extern "C" block')
        # zsign.mm has one, which its other functions are in.
        self.assertTrue(extern_c(patched(f"{ZSIGN}/zsign.mm", LIVECONTAINER, LIVECONTAINER_PATCHES)))


class VisionSigningTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        cls.folder = Path(cls.temporary.name)
        cls.missing = can_build(cls.folder)
        if cls.missing:
            cls.temporary.cleanup()
            return
        cls.make_identity()
        cls.make_library()
        signers = {"every patch": cls.build_signer("every-patch", None),
                   "without 0024": cls.build_signer("without-0024", fix_patch())}
        cls.signed = {}
        for name, signer, signs_for in (("iphone", signers["every patch"], "ios"),
                                        ("iphone without 0024", signers["without 0024"], "ios"),
                                        ("visionos", signers["every patch"], "visionos")):
            library = cls.folder / f"{name.replace(' ', '-')}.dylib"
            shutil.copy(cls.folder / "Game.dylib", library)
            result = subprocess.run([str(signer), str(cls.folder / "identity.p12"), PASSWORD, str(library)],
                                    capture_output=True, text=True, env={**os.environ, "CARTOUCHE_SIGNS_FOR": signs_for})
            if result.returncode != 0:
                cls.temporary.cleanup()
                raise AssertionError(f"zsign did not sign the library ({name}), exit {result.returncode}: {result.stdout}{result.stderr}")
            cls.signed[name] = library

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def setUp(self):
        if self.missing:
            if os.environ.get("GITHUB_ACTIONS") == "true" and sys.platform.startswith("linux"):
                self.fail(f"{self.missing}: GitHub's Ubuntu runners have them, so this job must run these tests")
            self.skipTest(self.missing)

    @classmethod
    def openssl(cls, *arguments: str):
        subprocess.run(["openssl", *arguments], cwd=cls.folder, check=True, capture_output=True)

    @classmethod
    def make_identity(cls):
        """A developer's certificate and its key in a .p12, under an
        authority of the test's own that bears the name of Apple's."""
        cls.openssl("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", "authority.key",
                    "-out", "authority.pem", "-days", "30", "-subj", APPLE_G3)
        cls.openssl("req", "-newkey", "rsa:2048", "-nodes", "-keyout", "identity.key", "-out", "identity.csr",
                    "-subj", f"/UID={TEAM}/CN=Apple Development: Cartouche Test ({TEAM})/OU={TEAM}/O=Cartouche Test/C=US")
        cls.openssl("x509", "-req", "-in", "identity.csr", "-CA", "authority.pem", "-CAkey", "authority.key",
                    "-CAcreateserial", "-out", "identity.pem", "-days", "30")
        cls.openssl("pkcs12", "-export", "-inkey", "identity.key", "-in", "identity.pem",
                    "-passout", f"pass:{PASSWORD}", "-out", "identity.p12")

    @classmethod
    def make_library(cls):
        """A library for iOS on arm64, built here as a game's are, unsigned."""
        (cls.folder / "game.c").write_text(LIBRARY, encoding="utf-8")
        subprocess.run(["clang", "-target", "arm64-apple-ios17.0", "-c", "game.c", "-o", "game.o"],
                       cwd=cls.folder, check=True, capture_output=True)
        subprocess.run([linker(), "-arch", "arm64", "-dylib", "-platform_version", "ios", "17.0", "17.0",
                        "-install_name", "@rpath/Game.dylib", "game.o", "-o", "Game.dylib"],
                       cwd=cls.folder, check=True, capture_output=True)

    @classmethod
    def build_signer(cls, name: str, without: Path | None) -> Path:
        zsign = zsign_sources(cls.folder / name, without)
        (cls.folder / name / "driver.cpp").write_text(DRIVER, encoding="utf-8")
        signer = cls.folder / name / "sign"
        sources = [str(zsign / f"{unit}.cpp") for unit in ("archo", "macho", "openssl", "signing")]
        sources += [str(unit) for unit in sorted((zsign / "common").glob("*.cpp"))]
        result = subprocess.run([compiler(), "-std=c++17", "-w", "-I", str(zsign), "-I", str(zsign / "common"),
                                 str(cls.folder / name / "driver.cpp"), *sources, "-o", str(signer), "-lcrypto"],
                                capture_output=True, text=True)
        if result.returncode != 0:
            cls.temporary.cleanup()
            raise AssertionError(f"zsign ({name}) does not build:\n{result.stderr}")
        return signer

    def cms(self, name: str) -> bytes:
        """The CMS signature of the library signed as NAME, in DER."""
        return signature(self.signed[name])["slots"][CSSLOT_SIGNATURESLOT][8:]

    def signature_algorithm(self, name: str) -> str:
        path = self.folder / f"{name.replace(' ', '-')}.cms"
        path.write_bytes(self.cms(name))
        printed = subprocess.run(["openssl", "cms", "-cmsout", "-print", "-inform", "DER", "-in", str(path)],
                                 capture_output=True, text=True, check=True).stdout
        found = re.findall(r"signatureAlgorithm:\s*\n\s*algorithm: (\S+)", printed)
        self.assertEqual(len(found), 1, "one signer")
        return found[0]

    def test_on_an_iphone_not_a_byte_changes(self):
        self.assertEqual(self.signed["iphone"].read_bytes(), self.signed["iphone without 0024"].read_bytes())
        signed = signature(self.signed["iphone"])
        directories = [code_directory(signed["slots"][slot]) for slot in (CSSLOT_CODEDIRECTORY, 0x1000)]
        self.assertEqual([(each["hashType"], each["pageShift"]) for each in directories], [(1, 12), (2, 12)],
                         "a SHA-1 code directory and a SHA-256 one, by pages of 4 KB, as iOS has always loaded")
        self.assertEqual(self.signature_algorithm("iphone"), "rsaEncryption")

    def test_on_visionos_a_single_code_directory_hashed_with_sha256(self):
        slots = signature(self.signed["visionos"])["slots"]
        self.assertIn(CSSLOT_CODEDIRECTORY, slots)
        self.assertFalse(set(slots) & set(CSSLOT_ALTERNATE_CODEDIRECTORIES), "visionOS refuses a SHA-1 one among them")
        directory = code_directory(slots[CSSLOT_CODEDIRECTORY])
        self.assertEqual((directory["hashType"], directory["hashSize"]), (2, 32))

    def test_on_visionos_code_is_hashed_by_pages_of_16_kb(self):
        signed = signature(self.signed["visionos"])
        blob = signed["slots"][CSSLOT_CODEDIRECTORY]
        directory = code_directory(blob)
        self.assertEqual(directory["pageShift"], 14)
        self.assertEqual(directory["codeLimit"], signed["start"], "the code is everything before the signature")
        self.assertEqual(directory["codeSlots"], -(-directory["codeLimit"] // 16384))
        self.assertGreater(directory["codeSlots"], 2, "the library spans several pages")
        self.assertTrue(pages_hashed_right(signed["data"], blob))
        self.assertEqual(signed["linkedit"] % 16384, 0, "__LINKEDIT in whole pages of 16 KB")

    def test_on_visionos_the_signature_names_its_algorithm_as_codesign_does(self):
        self.assertEqual(self.signature_algorithm("visionos"), "sha256WithRSAEncryption")

    def test_on_visionos_the_signature_verifies_over_its_code_directory(self):
        content = self.folder / "visionos.cd"
        content.write_bytes(signature(self.signed["visionos"])["slots"][CSSLOT_CODEDIRECTORY])
        cms = self.folder / "visionos-verified.cms"
        cms.write_bytes(self.cms("visionos"))
        result = subprocess.run(["openssl", "cms", "-verify", "-binary", "-inform", "DER", "-in", str(cms),
                                 "-content", str(content), "-noverify", "-out", os.devnull],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_on_visionos_the_signature_lists_that_code_directory_alone(self):
        directory = signature(self.signed["visionos"])["slots"][CSSLOT_CODEDIRECTORY]
        cms = self.cms("visionos")
        plist = plistlib.loads(cms[cms.index(b"<?xml"):cms.index(b"</plist>") + len(b"</plist>")])
        self.assertEqual(plist["cdhashes"], [hashlib.sha256(directory).digest()[:20]])
        self.assertEqual(cms.count(SHA256_HASH), 1)
        at = cms.index(SHA256_HASH) + len(SHA256_HASH)
        self.assertEqual(cms[at:at + 32], hashlib.sha256(directory).digest())

    def test_on_an_iphone_the_signature_lists_both_code_directories(self):
        slots = signature(self.signed["iphone"])["slots"]
        cms = self.cms("iphone")
        plist = plistlib.loads(cms[cms.index(b"<?xml"):cms.index(b"</plist>") + len(b"</plist>")])
        self.assertEqual(plist["cdhashes"], [hashlib.sha1(slots[CSSLOT_CODEDIRECTORY]).digest(),
                                             hashlib.sha256(slots[0x1000]).digest()[:20]])
        for slot in (CSSLOT_CODEDIRECTORY, 0x1000):
            with self.subTest(slot=hex(slot)):
                self.assertTrue(pages_hashed_right(signature(self.signed["iphone"])["data"], slots[slot]))


if __name__ == "__main__":
    unittest.main()
