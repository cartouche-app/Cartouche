"""The reader LiveContainer's signer opens a .p12 with when iOS does not
(app/patches/livecontainer/0020). Since January 2027 LiveContainer signs
with iOS's own signer and reads the .p12 itself, legacy encryptions included:
LiveContainerSwiftUI/codesign's PKCS12Parser.swift and PKCS12Crypto.swift,
as app/scripts/prepare.sh leaves them, whose LCPKCS12Parser
cartoucheCertificateWithData:password:status: Cartouche asks. zsign read it
with OpenSSL before.

On macOS, the reader is built with Apple's Swift compiler, in a package
with swift-asn1 at the version LiveContainer asks for, and run on .p12 files
OpenSSL 3's openssl command makes: OpenSSL 3's own (AES, PBKDF2), the legacy
one (3DES, RC2), one in 3DES alone, one without a password, and files it
must not take. Its status is the one Cartouche reads (CartoucheSignerAnswer,
launcher/Sources/CartoucheSigningCheck.swift), and the certificate it gives
is the .p12's, in DER. It needs Security, CommonCrypto and CryptoKit, which
only macOS has: the App workflow runs it on its Mac (App tests on macOS),
with Homebrew's openssl@3. Everywhere, the rest reads the sources.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import subprocess
import sys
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
CODESIGN = "LiveContainerSwiftUI/codesign"
READER_SOURCES = [f"{CODESIGN}/PKCS12Parser.swift", f"{CODESIGN}/PKCS12Crypto.swift"]

# Reads the file of argv[1] with the password of argv[2], prints the status,
# and writes the certificate it gives to argv[3].
MAIN = """import Foundation

let arguments = CommandLine.arguments
let data = (try? Data(contentsOf: URL(fileURLWithPath: arguments[1]))) ?? Data()
var status: Int32 = -1
let certificate = PKCS12Parser.cartoucheCertificate(with: data, password: arguments[2], status: &status)
print(status)
if let certificate {
    try certificate.write(to: URL(fileURLWithPath: arguments[3]))
}
"""


def asn1_version() -> str:
    """The version of swift-asn1 LiveContainer's project asks for."""
    project = patched("LiveContainer.xcodeproj/project.pbxproj", LIVECONTAINER, LIVECONTAINER_PATCHES)
    found = re.search(r'repositoryURL = "https://github\.com/apple/swift-asn1\.git";\s*requirement = \{\s*'
                      r'kind = exactVersion;\s*version = ([0-9.]+);', project)
    if not found:
        raise AssertionError("LiveContainer's project no longer asks for an exact version of swift-asn1")
    return found.group(1)


def openssl3() -> str | None:
    """OpenSSL 3's openssl command: Homebrew's openssl@3, or the one on the
    PATH if it is OpenSSL 3. macOS's own is LibreSSL's."""
    candidates = []
    if shutil.which("brew"):
        prefix = subprocess.run(["brew", "--prefix", "openssl@3"], capture_output=True, text=True).stdout.strip()
        if prefix:
            candidates.append(str(Path(prefix) / "bin" / "openssl"))
    if shutil.which("openssl"):
        candidates.append(shutil.which("openssl"))
    for candidate in candidates:
        if Path(candidate).exists():
            version = subprocess.run([candidate, "version"], capture_output=True, text=True).stdout
            if version.startswith("OpenSSL 3"):
                return candidate
    return None


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("swift"),
                     "Needs macOS's Security, CommonCrypto and CryptoKit, and Apple's Swift")
class P12SignerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.openssl_command = openssl3()
        if cls.openssl_command is None:
            raise AssertionError("needs OpenSSL 3's openssl command: brew install openssl@3")
        cls.temporary = tempfile.TemporaryDirectory()
        cls.folder = Path(cls.temporary.name)
        package = cls.folder / "reader"
        sources = package / "Sources" / "reader"
        sources.mkdir(parents=True)
        (package / "Package.swift").write_text(f"""// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "reader",
    platforms: [.macOS(.v13)],
    dependencies: [.package(url: "https://github.com/apple/swift-asn1.git", exact: "{asn1_version()}")],
    targets: [.executableTarget(name: "reader", dependencies: [.product(name: "SwiftASN1", package: "swift-asn1")])]
)
""")
        for source in READER_SOURCES:
            (sources / Path(source).name).write_text(patched(source, LIVECONTAINER, LIVECONTAINER_PATCHES))
        (sources / "main.swift").write_text(MAIN)
        built = subprocess.run(["swift", "build", "--package-path", str(package), "-c", "release"],
                               capture_output=True, text=True)
        if built.returncode != 0:
            raise AssertionError("the reader does not build:\n" + built.stdout[-4000:] + built.stderr[-4000:])
        binary = subprocess.run(["swift", "build", "--package-path", str(package), "-c", "release", "--show-bin-path"],
                                capture_output=True, text=True, check=True).stdout.strip()
        cls.reader = Path(binary) / "reader"
        cls.make_files()

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    @classmethod
    def openssl(cls, *arguments: str):
        subprocess.run([cls.openssl_command, *arguments], cwd=cls.folder, check=True, capture_output=True)

    @classmethod
    def make_files(cls):
        cls.openssl("req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes",
                    "-keyout", "key.pem", "-out", "certificate.pem", "-days", "30", "-subj", "/CN=Cartouche test")
        cls.openssl("x509", "-in", "certificate.pem", "-outform", "DER", "-out", "certificate.der")
        export = ["pkcs12", "-export", "-inkey", "key.pem", "-in", "certificate.pem"]
        # OpenSSL 3's own: AES-256 and PBKDF2 with HMAC-SHA256.
        cls.openssl(*export, "-passout", "pass:cartouche", "-out", "modern.p12")
        # What OpenSSL 1 wrote, and iOS has always read: RC2-40 and 3DES.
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
        # A password typed for a .p12 that has none: the signer tries none
        # after it, and signs with it (copyPKCS12Identity).
        with self.subTest("nopassword.p12, a password typed"):
            self.assertEqual(self.read("nopassword.p12", "cartouche"), (0, certificate))

    def test_a_password_the_file_refuses_is_two(self):
        for name in ["modern.p12", "legacy.p12", "3des.p12"]:
            for password in ["Cartouche", ""]:
                with self.subTest(name, password=password):
                    self.assertEqual(self.read(name, password), (2, None))

    def test_without_a_certificate_and_its_key_it_is_three(self):
        for name in ["nokey.p12", "nocertificate.p12"]:
            with self.subTest(name):
                self.assertEqual(self.read(name, "cartouche"), (3, None))

    def test_a_file_it_does_not_read_is_one(self):
        for name in ["cut.p12", "empty.p12", "certificate.der", "key.pem"]:
            with self.subTest(name):
                self.assertEqual(self.read(name, "cartouche"), (1, None))


class P12SignerSourcesTest(unittest.TestCase):
    """What meets between Cartouche, the patch and LiveContainer's signer,
    read in the sources, on any machine."""

    def test_cartouche_reads_each_status_as_the_reader_means_it(self):
        # CartoucheSignerAnswer(status:): 0 opened, 1 unreadable, 2 the
        # password, 3 no key; anything else, -1 included, unavailable.
        answer = re.search(r"enum CartoucheSignerAnswer\b.*?init\(status: Int32\) \{(.*?)\n    \}", CHECK.read_text(), re.S)
        self.assertIsNotNone(answer, "CartoucheSignerAnswer(status:) not found")
        cases = dict(re.findall(r"case (\d+): self = \.(\w+)", answer.group(1)))
        self.assertEqual(cases, {"0": "opened", "1": "unreadable", "2": "password", "3": "noKey"})
        self.assertIn("default: self = .unavailable", answer.group(1))
        parser = patched(f"{CODESIGN}/PKCS12Parser.swift", LIVECONTAINER, LIVECONTAINER_PATCHES)
        found = re.search(r"static func cartoucheCertificate\(with data: Data, password: String, "
                          r"status: UnsafeMutablePointer<Int32>\) -> Data\? \{(.*?)\n    \}\n", parser, re.S)
        self.assertIsNotNone(found, "PKCS12Parser.cartoucheCertificate(with:password:status:) not found")
        body = found.group(1)
        self.assertIn("case PKCS12Error.authenticationFailed: status.pointee = 2", body)
        self.assertIn("case PKCS12Error.noMatchingIdentity: status.pointee = 3", body)
        self.assertIn("default: status.pointee = 1", body)
        self.assertIn("status.pointee = 0", body)

    def test_it_reads_the_password_as_the_signer_does(self):
        # The password typed, then none, as the signer signs with it.
        signer = patched(f"{CODESIGN}/CodeSigner.m", LIVECONTAINER, LIVECONTAINER_PATCHES)
        self.assertRegex(signer, r"if \(!identity && password\.length\) \{[^}]*identityWithData:data password:@\"\" error:nil\];")
        parser = patched(f"{CODESIGN}/PKCS12Parser.swift", LIVECONTAINER, LIVECONTAINER_PATCHES)
        self.assertIn('guard !password.isEmpty, let withNone = try? self.identity(with: data, password: "") else { return nil }', parser)
        self.assertIn('@objc(cartoucheCertificateWithData:password:status:)', parser)

    def test_livecontainer_asks_its_parser(self):
        utilities = patched("LiveContainerSwiftUI/Utilities/LCUtils.m", LIVECONTAINER, LIVECONTAINER_PATCHES)
        found = re.search(r"\+ \(NSData\*\)getCertificateWithKeyData:.*?\n\}\n", utilities, re.S)
        self.assertIsNotNone(found, "LCUtils getCertificateWithKeyData:password:status: not found")
        body = found.group(0)
        self.assertLess(body.index("*status = 1;"), body.index("if (!keyData.length) return nil;"))
        self.assertIn("return [LCPKCS12Parser cartoucheCertificateWithData:keyData password:password ?: @\"\" status:status];", body)
        self.assertIn('#import "LiveContainerSwiftUI-Swift.h"', utilities)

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
