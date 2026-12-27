import os
import sys
import unittest
from pathlib import Path
from unittest import mock

from cartouche_builder import toolchain
from cartouche_builder.paths import Paths

from support import Home

# Apple's tools as an Xcode answers them, the one DEVELOPER_DIR names, else
# the one the Mac uses (FAKE_SELECTED, as xcode-select -s leaves it): its
# version, its Metal compiler, its iOS platform, its licence and first
# launch, each a file of its developer folder, none when it does not have it.
FAKE_APPLE = r"""#!{python}
import os, sys
from pathlib import Path
developer = Path(os.environ.get("DEVELOPER_DIR") or os.environ["FAKE_SELECTED"])
def said(name):
    path = developer / name
    return path.read_text().strip() if path.is_file() else None
tool, args = Path(sys.argv[0]).name, sys.argv[1:]
if tool == "xcode-select" and args == ["-p"]:
    print(developer)
elif tool == "xcodebuild" and args == ["-version"] and said("xcode"):
    print("Xcode " + said("xcode") + "\nBuild version 27X1")
elif tool == "xcodebuild" and args == ["-license", "check"] and said("licence"):
    pass
elif tool == "xcodebuild" and args == ["-checkFirstLaunchStatus"] and said("launched"):
    pass
elif tool == "xcrun" and args[-2:] == ["metal", "--version"] and said("metal"):
    print(said("metal") + "\nTarget: air64-apple-darwin25.0.0")
elif tool == "xcrun" and args[-1:] == ["--show-sdk-version"] and said("sdk"):
    print(said("sdk"))
else:
    sys.exit(1)
"""
LOCKED = "Apple metal version 32023.922 (metalfe-32023.922.4)"
NEWER = "Apple metal version 32023.928 (metalfe-32023.928.2)"
OLDER = "Apple metal version 32023.620 (metalfe-32023.620)"


class Toolchain(Home):
    def test_dotnet_only_for_a_checkout_that_builds_with_it(self):
        self.assertFalse(toolchain.needs_dotnet(None))
        engine = self.tmp / "nxnative"
        engine.mkdir()
        self.assertFalse(toolchain.needs_dotnet(engine))  # not cloned yet: the newest nxnative needs none
        (engine / "dm/tools/nx_extract").mkdir(parents=True)
        self.assertTrue(toolchain.needs_dotnet(engine))  # before nxnative 641636e2
        native = engine / toolchain.NATIVE_NX_EXTRACT
        native.parent.mkdir(parents=True)
        native.write_bytes(b"\xcf\xfa\xed\xfe")
        self.assertFalse(toolchain.needs_dotnet(engine))

    def test_doctor_says_where_the_homebrew_tools_are_and_skips_dotnet(self):
        tools = self.tmp / "bin"
        tools.mkdir()
        for name in ("xcodegen", "zstd", "glslangValidator"):
            path = tools / name
            path.write_text("#!/bin/sh\nexit 0\n")
            path.chmod(0o755)
        engine = self.tmp / "nxnative"
        native = engine / toolchain.NATIVE_NX_EXTRACT
        native.parent.mkdir(parents=True)
        native.write_bytes(b"\xcf\xfa\xed\xfe")
        saved = os.environ.get("PATH", "")
        os.environ["PATH"] = str(tools) + os.pathsep + saved
        try:
            checks = {c.key: c for c in toolchain.doctor(Paths.default(), engine)}
        finally:
            os.environ["PATH"] = saved
        self.assertTrue(checks["homebrew_tools"].ok)
        self.assertEqual(checks["homebrew_tools"].found, str(tools))
        self.assertTrue(checks["dotnet"].ok)
        self.assertFalse(checks["dotnet"].blocking)
        self.assertNotIn("dotnet", [c.key for c in toolchain.blocking(list(checks.values()))])

    def test_the_xcode_nxnative_builds_with(self):
        self.assertEqual(toolchain.wanted_xcode(None), toolchain.XCODE)
        engine = self.tmp / "nxnative"
        engine.mkdir()
        self.assertEqual(toolchain.wanted_xcode(engine), toolchain.XCODE)  # a checkout without the file
        tools = engine / toolchain.OWN_COMPILERS
        tools.parent.mkdir(parents=True)
        tools.write_text("import os\nXCODE_VERSION = '27.3'   # the Xcode whose Metal compiler dmsh_chain.lock records\nXCODE = f'Xcode {XCODE_VERSION}'\n")
        self.assertEqual(toolchain.wanted_xcode(engine), "27.3")

    def test_an_older_xcode_than_nxnatives_stops_the_builds(self):
        """Xcode 27.1's Metal compiler, which nxnative refuses for every NVN
        game: the doctor says to update Xcode before any build is tried."""
        engine = self.tmp / "nxnative"
        tools = engine / toolchain.OWN_COMPILERS
        tools.parent.mkdir(parents=True)
        tools.write_text("XCODE_VERSION = '27.2'\n")
        for found, ok in (("27.1 (27B44)", False), ("27.2 (27C55)", True), ("27.3 (27D20)", True)):
            with self.subTest(xcode=found), mock.patch.object(toolchain, "xcode_version", return_value=found):
                xcode = {c.key: c for c in toolchain.doctor(Paths.default(), engine)}["xcode"]
                self.assertEqual((xcode.ok, xcode.blocking, xcode.found), (ok, True, found))
        with mock.patch.object(toolchain, "xcode_version", return_value="27.1 (27B44)"):
            xcode = {c.key: c for c in toolchain.doctor(Paths.default(), engine)}["xcode"]
        self.assertEqual(xcode.fix, "Xcode 27.1 is older than Xcode 27.2, whose Metal compiler nxnative builds the shaders with: "
                                    "update Xcode in the App Store (the page “This Mac's tools” does it with you).")
        self.assertEqual(xcode.command, "")
        with mock.patch.object(toolchain, "xcode_version", return_value=None):
            xcode = {c.key: c for c in toolchain.doctor(Paths.default(), engine)}["xcode"]
        self.assertEqual((xcode.ok, xcode.command), (False, "sudo xcode-select -s /Applications/Xcode-27.2.app"))

    def xcodes(self, mac: dict, *beside: tuple[str, dict]) -> Path:
        """A Mac whose own Xcode, /Applications/Xcode.app, has MAC's files
        (xcode, metal, sdk, licence, launched), with each Xcode of BESIDE
        beside it, by name; nxnative's checkout (its lock and minimum) at
        the engine's folder. Its Apple tools come first on the PATH."""
        applications = self.tmp / "Applications"
        for name, files in (("Xcode.app", mac), *beside):
            developer = applications / name / "Contents/Developer"
            developer.mkdir(parents=True)
            for key, value in files.items():
                (developer / key).write_text(value + "\n")
        tools = self.tmp / "apple"
        tools.mkdir()
        for name in ("xcrun", "xcodebuild", "xcode-select"):
            (tools / name).write_text(FAKE_APPLE.replace("{python}", sys.executable))
            (tools / name).chmod(0o755)
        engine = Paths.default().engine
        (engine / "dm/gfx/tools").mkdir(parents=True)
        (engine / "dm/gfx/tools/dmsh_chain.lock").write_text(f"metal_macosx\t{LOCKED}\nmetal_iphoneos\t{LOCKED}\n")
        (engine / toolchain.OWN_COMPILERS).write_text("MIN_METAL_VERSION = '32023.920'\nXCODE_VERSION = '27.2'\n")
        for key, value in (("PATH", str(tools) + os.pathsep + os.environ.get("PATH", "")), ("FAKE_SELECTED", str(applications / "Xcode.app/Contents/Developer"))):
            self.addCleanup(os.environ.__setitem__, key, os.environ[key]) if key in os.environ else self.addCleanup(os.environ.pop, key, None)
            os.environ[key] = value
        for patch in (mock.patch.object(toolchain, "APPLICATIONS", applications), mock.patch.object(toolchain, "ON_MAC", True)):
            patch.start()
            self.addCleanup(patch.stop)
        toolchain._beside.cache_clear()
        self.addCleanup(toolchain._beside.cache_clear)
        return applications

    READY = {"xcode": "27.2", "metal": LOCKED, "sdk": "27.2", "licence": "agreed", "launched": "yes"}

    def test_an_xcode_kept_beside_builds_with_the_tested_metal_compiler(self):
        """Xcode 27.3 from the App Store, whose Metal compiler nxnative did
        not test its shaders with, and Xcode 27.2 kept beside it, as
        nxnative says: the builds take 27.2, xcode-select stays as it was
        (the audit of 19 December 2026, A5)."""
        applications = self.xcodes(dict(self.READY, xcode="27.3", metal=NEWER, sdk="27.3"), ("Xcode-27.2.app", self.READY))
        env = toolchain.environment(Paths.default())
        self.assertEqual(env["DEVELOPER_DIR"], str(applications / "Xcode-27.2.app/Contents/Developer"))
        self.assertEqual(toolchain.metal_version(env), LOCKED)
        self.assertEqual(toolchain.identity(env), "Xcode 27.2 (27X1), iOS SDK 27.2")
        checks = {c.key: c for c in toolchain.doctor(Paths.default(), Paths.default().engine)}
        self.assertEqual((checks["xcode"].ok, checks["xcode"].found), (True, "27.2 (27X1)"))
        self.assertEqual((checks["metal"].ok, checks["metal"].found), (True, LOCKED))
        # A DEVELOPER_DIR of the player's own stays.
        os.environ["DEVELOPER_DIR"] = str(applications / "Xcode.app/Contents/Developer")
        try:
            self.assertEqual(toolchain.environment(Paths.default())["DEVELOPER_DIR"], str(applications / "Xcode.app/Contents/Developer"))
        finally:
            del os.environ["DEVELOPER_DIR"]

    def test_only_an_xcode_ready_to_build_is_taken(self):
        for missing in ("metal", "sdk", "licence", "launched"):
            with self.subTest(missing=missing):
                self.tearDown()
                self.setUp()
                beside = {key: value for key, value in self.READY.items() if key != missing}
                self.xcodes(dict(self.READY, xcode="27.3", metal=NEWER), ("Xcode-27.2.app", beside))
                self.assertNotIn("DEVELOPER_DIR", toolchain.environment(Paths.default()))
        # Another Xcode than the tested one's beside it, the one nxnative
        # names first: of two, the one with the tested compiler.
        self.tearDown()
        self.setUp()
        applications = self.xcodes(dict(self.READY, xcode="27.3", metal=NEWER), ("Xcode-27.1.app", dict(self.READY, xcode="27.1", metal=OLDER)),
                                   ("Xcode-beta.app", self.READY))
        self.assertEqual(toolchain.environment(Paths.default())["DEVELOPER_DIR"], str(applications / "Xcode-beta.app/Contents/Developer"))

    def test_the_macs_own_xcode_when_it_has_the_tested_compiler(self):
        self.xcodes(self.READY, ("Xcode-27.2.app", self.READY))
        self.assertNotIn("DEVELOPER_DIR", toolchain.environment(Paths.default()))
        # Nor anywhere but a Mac.
        self.tearDown()
        self.setUp()
        self.xcodes(dict(self.READY, xcode="27.3", metal=NEWER), ("Xcode-27.2.app", self.READY))
        with mock.patch.object(toolchain, "ON_MAC", False):
            self.assertNotIn("DEVELOPER_DIR", toolchain.environment(Paths.default()))

    def test_a_metal_compiler_nxnative_builds_with_untested_says_the_xcode_beside(self):
        """From nxnative's 15 December 2026, a compiler from its minimum on
        builds, untested: the doctor says how to build with the tested one,
        and nothing stops the builds."""
        self.xcodes(dict(self.READY, xcode="27.3", metal=NEWER))
        metal = {c.key: c for c in toolchain.doctor(Paths.default(), Paths.default().engine)}["metal"]
        self.assertEqual((metal.ok, metal.blocking, metal.found, metal.command), (False, False, NEWER, ""))
        self.assertEqual(metal.fix, f"nxnative builds the shaders with this Metal compiler, but tested them with {LOCKED}, Xcode 27.2's. "
                                    "To build with that one, keep Xcode 27.2 beside yours, as /Applications/Xcode-27.2.app, with its iOS platform "
                                    "and Metal toolchain: Cartouche builds with it by itself, and the Xcode your Mac uses stays as it is.")
        # Older than its minimum: refused for an NVN game's shaders.
        self.tearDown()
        self.setUp()
        self.xcodes(dict(self.READY, xcode="27.3", metal=OLDER))
        metal = {c.key: c for c in toolchain.doctor(Paths.default(), Paths.default().engine)}["metal"]
        self.assertEqual((metal.ok, metal.blocking, metal.command), (False, False, "xcodebuild -downloadComponent MetalToolchain"))

    def test_metal_versions_as_nxnative_compares_them(self):
        self.assertTrue(toolchain.metal_at_least(LOCKED, "32023.920"))
        self.assertTrue(toolchain.metal_at_least("Apple metal version 32023.920", "32023.920"))
        self.assertTrue(toolchain.metal_at_least("Apple metal version 32023.900 (metalfe-32023.920.1)", "32023.920"))
        self.assertFalse(toolchain.metal_at_least(OLDER, "32023.920"))
        self.assertFalse(toolchain.metal_at_least("metal: no version", "32023.920"))
        self.assertIsNone(toolchain.minimum_metal(self.tmp / "nowhere"))

    def test_doctor_names_missing_tools(self):
        saved = os.environ.get("PATH", "")
        os.environ["PATH"] = str(self.tmp / "empty")
        try:
            checks = {c.key: c for c in toolchain.doctor(Paths.default(), None)}
        finally:
            os.environ["PATH"] = saved
        brew = checks["homebrew_tools"]
        if brew.ok:  # a machine with them in /opt/homebrew or /usr/local
            self.skipTest("Homebrew's tools are installed here")
        self.assertIn("brew install", brew.command)


if __name__ == "__main__":
    unittest.main()
