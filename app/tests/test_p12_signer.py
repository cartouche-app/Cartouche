"""The reader zsign opens a .p12 with when iOS does not
(app/patches/livecontainer/0020): ZSign/zsign.mm's cartouche_certificate_of,
as app/scripts/prepare.sh leaves it, built with this machine's C compiler and
OpenSSL, and run on .p12 files the openssl command makes: OpenSSL 3's own
(AES, PBKDF2), the legacy one (3DES, RC2), one in 3DES alone, one without a
password, and files it must not take. Its status is the one Cartouche reads
(CartoucheSignerAnswer, launcher/Sources/CartoucheSigningCheck.swift), and
the certificate it gives is the .p12's, in DER.

Needs the LiveContainer submodule, a C compiler, the openssl command and
OpenSSL's headers (libssl-dev), which the CI's Ubuntu has.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import patched

ROOT = Path(__file__).resolve().parents[2]
LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
CHECK = ROOT / "launcher" / "Sources" / "CartoucheSigningCheck.swift"
IMPORTED = ROOT / "launcher" / "Sources" / "CartoucheImportedSigning.swift"
# What the gallery and the harness build Cartouche with, in LiveContainer's
# place, and test_imported_signing.py's own.
STUBS = [ROOT / "launcher" / "Gallery" / "Sources" / "GalleryStubs.swift",
         ROOT / "launcher" / "Harness" / "Sources" / "HarnessLiveContainer.swift",
         ROOT / "app" / "tests" / "test_imported_signing.py"]

HEADERS = """#include <openssl/err.h>
#include <openssl/pkcs12.h>
#include <openssl/provider.h>
#include <openssl/x509.h>
#include <stdio.h>
"""

# Reads the file of argv[1] with the password of argv[2], prints the status,
# and writes the certificate it gives to argv[3].
MAIN = r"""
int main(int argc, char **argv) {
    static unsigned char bytes[1 << 20];
    FILE *file = fopen(argv[1], "rb");
    if (file == NULL) return 9;
    long length = (long)fread(bytes, 1, sizeof bytes, file);
    fclose(file);
    unsigned char *certificate = NULL;
    int size = 0;
    int status = cartouche_certificate_of(bytes, length, argv[2], &certificate, &size);
    printf("%d\n", status);
    if (certificate != NULL) {
        FILE *out = fopen(argv[3], "wb");
        fwrite(certificate, 1, (size_t)size, out);
        fclose(out);
        OPENSSL_free(certificate);
    }
    return 0;
}
"""


def reader_source() -> str:
    """cartouche_certificate_of, between its markers in zsign.mm."""
    source = patched("ZSign/zsign.mm", LIVECONTAINER, LIVECONTAINER_PATCHES)
    found = re.search(r"// BEGIN cartouche_certificate_of\n(.*?)// END cartouche_certificate_of", source, re.S)
    if not found:
        raise AssertionError("ZSign/zsign.mm has no cartouche_certificate_of")
    return found.group(1)


def can_build(folder: Path) -> bool:
    """Whether this machine builds a program with OpenSSL's headers."""
    if not (shutil.which("cc") and shutil.which("openssl")):
        return False
    probe = folder / "probe.c"
    probe.write_text("#include <openssl/pkcs12.h>\nint main(void) { return 0; }\n")
    return subprocess.run(["cc", str(probe), "-o", str(folder / "probe"), "-lcrypto"],
                          capture_output=True).returncode == 0


class P12SignerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        cls.folder = Path(cls.temporary.name)
        if not can_build(cls.folder):
            cls.temporary.cleanup()
            raise unittest.SkipTest("needs cc, openssl and OpenSSL's headers (libssl-dev)")
        source = cls.folder / "reader.c"
        source.write_text(HEADERS + reader_source() + MAIN)
        cls.reader = cls.folder / "reader"
        subprocess.run(["cc", "-Wall", "-Werror", str(source), "-o", str(cls.reader), "-lcrypto"],
                       check=True, capture_output=True)
        cls.make_files()

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    @classmethod
    def openssl(cls, *arguments: str):
        subprocess.run(["openssl", *arguments], cwd=cls.folder, check=True, capture_output=True)

    @classmethod
    def make_files(cls):
        cls.openssl("req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes",
                    "-keyout", "key.pem", "-out", "certificate.pem", "-days", "30", "-subj", "/CN=Cartouche test")
        cls.openssl("x509", "-in", "certificate.pem", "-outform", "DER", "-out", "certificate.der")
        export = ["pkcs12", "-export", "-inkey", "key.pem", "-in", "certificate.pem"]
        # OpenSSL 3's own: AES-256 and PBKDF2 with HMAC-SHA256.
        cls.openssl(*export, "-passout", "pass:cartouche", "-out", "modern.p12")
        # What OpenSSL 1 wrote, and iOS has always read: RC2-40 needs
        # OpenSSL's legacy provider, which the reader loads as zsign does.
        cls.openssl(*export, "-legacy", "-passout", "pass:cartouche", "-out", "legacy.p12")
        cls.openssl(*export, "-keypbe", "PBE-SHA1-3DES", "-certpbe", "PBE-SHA1-3DES", "-macalg", "sha1",
                    "-passout", "pass:cartouche", "-out", "3des.p12")
        cls.openssl(*export, "-passout", "pass:", "-out", "nopassword.p12")
        cls.openssl(*export, "-nokeys", "-passout", "pass:cartouche", "-out", "nokey.p12")
        cls.openssl("pkcs12", "-export", "-inkey", "key.pem", "-nocerts", "-passout", "pass:cartouche",
                    "-out", "nocertificate.p12")
        modern = (cls.folder / "modern.p12").read_bytes()
        (cls.folder / "cut.p12").write_bytes(modern[:len(modern) // 2])
        (cls.folder / "empty.p12").write_bytes(b"")

    def read(self, name: str, password: str):
        """The reader's status for NAME and PASSWORD, and the certificate it
        gave, if any."""
        out = self.folder / "out.der"
        out.unlink(missing_ok=True)
        result = subprocess.run([str(self.reader), str(self.folder / name), password, str(out)],
                                capture_output=True, text=True, check=True)
        return int(result.stdout.strip()), out.read_bytes() if out.exists() else None

    def test_it_gives_the_certificate_of_every_kind_of_p12(self):
        certificate = (self.folder / "certificate.der").read_bytes()
        for name in ["modern.p12", "legacy.p12", "3des.p12"]:
            with self.subTest(name):
                self.assertEqual(self.read(name, "cartouche"), (0, certificate))
        with self.subTest("nopassword.p12"):
            self.assertEqual(self.read("nopassword.p12", ""), (0, certificate))

    def test_a_password_the_mac_refuses_is_two(self):
        for name in ["modern.p12", "legacy.p12", "3des.p12"]:
            for password in ["Cartouche", ""]:
                with self.subTest(name, password=password):
                    self.assertEqual(self.read(name, password), (2, None))
        with self.subTest("nopassword.p12"):
            self.assertEqual(self.read("nopassword.p12", "cartouche"), (2, None))

    def test_without_a_certificate_and_its_key_it_is_three(self):
        for name in ["nokey.p12", "nocertificate.p12"]:
            with self.subTest(name):
                self.assertEqual(self.read(name, "cartouche"), (3, None))

    def test_a_file_it_does_not_read_is_one(self):
        for name in ["cut.p12", "empty.p12", "certificate.der", "key.pem"]:
            with self.subTest(name):
                self.assertEqual(self.read(name, "cartouche"), (1, None))

    def test_cartouche_reads_each_status_as_the_reader_means_it(self):
        # CartoucheSignerAnswer(status:): 0 opened, 1 unreadable, 2 the
        # password, 3 no key; anything else, -1 included, unavailable.
        answer = re.search(r"enum CartoucheSignerAnswer\b.*?init\(status: Int32\) \{(.*?)\n    \}", CHECK.read_text(), re.S)
        self.assertIsNotNone(answer, "CartoucheSignerAnswer(status:) not found")
        cases = dict(re.findall(r"case (\d+): self = \.(\w+)", answer.group(1)))
        self.assertEqual(cases, {"0": "opened", "1": "unreadable", "2": "password", "3": "noKey"})
        self.assertIn("default: self = .unavailable", answer.group(1))

    def test_livecontainer_answers_minus_one_when_zsign_does_not_load(self):
        utilities = patched("LiveContainerSwiftUI/Utilities/LCUtils.m", LIVECONTAINER, LIVECONTAINER_PATCHES)
        found = re.search(r"\+ \(NSData\*\)getCertificateWithKeyData:.*?\n\}\n", utilities, re.S)
        self.assertIsNotNone(found, "LCUtils getCertificateWithKeyData:password:status: not found")
        body = found.group(0)
        self.assertLess(body.index("*status = -1;"), body.index("loadStoreFrameworksWithError2"))
        self.assertIn("respondsToSelector:@selector(certificateWithCert:pass:status:)", body)
        header = patched("ZSign/zsigner.h", LIVECONTAINER, LIVECONTAINER_PATCHES)
        self.assertIn("+ (NSData*)certificateWithCert:(NSData *)cert pass:(NSString *)pass status:(int *)status;", header)

    def test_cartouche_calls_livecontainer_by_the_name_its_header_gives(self):
        # Left to itself, Swift calls getCertificateWithKeyData:password:status:
        # getCertificateWithKeyData(_:password:status:), not as the gallery and
        # the harness had it: Build Cartouche.ipa failed on Cartouche's call
        # while they built (run 47447227249, 4 December 2026).
        header = patched("LiveContainerSwiftUI/Utilities/LCUtils.h", LIVECONTAINER, LIVECONTAINER_PATCHES)
        found = re.search(r"^\+ \(NSData\*\)getCertificateWithKeyData:\(NSData\*\)keyData password:\(NSString\*\)password"
                          r" status:\(int \*\)status NS_SWIFT_NAME\((\w+)\((\w+):password:status:\)\);$", header, re.M)
        self.assertIsNotNone(found, "LCUtils.h does not name getCertificateWithKeyData:password:status: for Swift")
        name, label = found.groups()
        self.assertIn(f"LCUtils.{name}({label}:", IMPORTED.read_text())
        for stub in STUBS:
            with self.subTest(stub.name):
                self.assertRegex(stub.read_text(), rf"static func {name}\({label}\b")


if __name__ == "__main__":
    unittest.main()
