"""Checks that drawing a game's icon no longer ends Cartouche where
IconServices throws, as on visionOS (app/patches/livecontainer/0025,
Cartouche#555).

LiveContainer draws an app's icon with IconServices, with a record of the
app's bundle of its own making. On visionOS, IconServices asks that record
for its -platform, which it does not answer: the NSInvalidArgumentException
ended the app as it drew an icon. 0025 catches it and gives the icon the
app carries itself, by the names its Info.plist gives (cartouche_icon_names),
or none.

- With every patch applied, IconServices' drawing is the one call
  generateIconForBundleURL:style:hasBorder: makes in a @try, whose @catch
  takes the icon back off the ones it draws as they are and gives the app's
  own; Cartouche takes an app without an icon wherever it draws one.
- On macOS, cartouche_icon_names, as prepare.sh leaves it, runs on the
  Info.plist of an iPhone's game, of an iPad's, of an app older than iOS 5
  and on values of a kind Apple's keys never have: it gives the names the
  home screen would take, in its order, and passes over the rest. The CI's
  Macs run it (app.yml, App tests on macOS).

Needs the LiveContainer submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import ROOT, block, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
FIX = "-draw-an-apps-own-icon-where-iconservices-throws-as-on-visionos.patch"
ICON_SERVICES = "LiveContainerSwiftUI/Utilities/IconServices.m"
LAUNCHER = ROOT / "launcher" / "Sources"
APP_WORKFLOW = ROOT / ".github" / "workflows" / "app.yml"
DRAWING = "[request generateImageReturningRecordIdentifiers:nil]"

# Prints, for each Info.plist it is given, the names cartouche_icon_names
# gives, as JSON.
PROBE = r"""
#import <Foundation/Foundation.h>
#include <stdio.h>

#include "names.m"

int main(int argc, char **argv) { @autoreleasepool {
    for (int index = 1; index < argc; index++) {
        NSData *data = [NSData dataWithContentsOfFile:@(argv[index])];
        id info = data ? [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL] : nil;
        NSData *names = [NSJSONSerialization dataWithJSONObject:cartouche_icon_names(info) options:0 error:NULL];
        printf("%s\n", [[NSString alloc] initWithData:names encoding:NSUTF8StringEncoding].UTF8String);
    }
    return 0;
}}
"""

# Info.plists as apps have them, and the names the home screen takes first.
INFOS = {
    # What Xcode writes for an app with an asset catalog's icon, as
    # nxnative's games are built.
    "iphone": ({"CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon20x20", "AppIcon60x60"],
                                                          "CFBundleIconName": "AppIcon"}},
                "CFBundleIcons~ipad": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon20x20", "AppIcon76x76"],
                                                               "CFBundleIconName": "AppIcon"}}},
               ["AppIcon60x60", "AppIcon20x20", "AppIcon", "AppIcon76x76"]),
    # CFBundlePrimaryIcon may be a name alone.
    "name alone": ({"CFBundleIcons": {"CFBundlePrimaryIcon": "Icon"}}, ["Icon"]),
    # Before iOS 5.
    "older": ({"CFBundleIconFiles": ["Icon.png", "Icon@2x.png"], "CFBundleIconFile": "Icon.png"},
              ["Icon@2x.png", "Icon.png"]),
    # Values of another kind than Apple's keys have: passed over, never sent
    # a message they do not answer.
    "other kinds": ({"CFBundleIcons": "AppIcon", "CFBundleIcons~ipad": {"CFBundlePrimaryIcon": ["AppIcon"]},
                     "CFBundleIconFiles": {"AppIcon": 1}, "CFBundleIconFile": 5}, []),
    "none": ({"CFBundleName": "Game"}, []),
}


def fix_patch() -> Path:
    found = sorted(LIVECONTAINER_PATCHES.glob(f"*{FIX}"))
    if len(found) != 1:
        raise AssertionError(f"expected one patch *{FIX} in {LIVECONTAINER_PATCHES.relative_to(ROOT)}, found {len(found)}")
    return found[0]


def livecontainer(path: str, without: Path | None = None) -> str:
    """PATH of LiveContainer's sources as app/scripts/prepare.sh leaves it,
    every patch applied, or every one but WITHOUT."""
    if without is None:
        return patched(path, LIVECONTAINER, LIVECONTAINER_PATCHES)
    with tempfile.TemporaryDirectory() as temporary:
        for patch in LIVECONTAINER_PATCHES.glob("*.patch"):
            if patch.name != without.name:
                shutil.copy(patch, temporary)
        return patched(path, LIVECONTAINER, Path(temporary))


def generate(source: str) -> str:
    return block(source, "+ (instancetype)generateIconForBundleURL:(NSURL*)url style:(GeneratedIconStyle)style hasBorder:(BOOL)hasBorder",
                 "generateIconForBundleURL:style:hasBorder:")


class GameIconSourcesTest(unittest.TestCase):
    def test_iconservices_drawing_is_caught_and_gives_the_apps_own_icon(self):
        body = generate(livecontainer(ICON_SERVICES))
        self.assertEqual(body.count(DRAWING), 1)
        attempt = re.search(r"@try \{\s*ifImage = " + re.escape(DRAWING) + r";\s*\} @catch \(NSException \*exception\) \{", body)
        self.assertIsNotNone(attempt, "IconServices' drawing is in a @try (Cartouche#555)")
        caught = block(body[attempt.start():], "@catch (NSException *exception)", "the @catch")
        self.assertIn("[iconsNeedToGenerateOriginalIcon removeObject:icon];", caught,
                      "an icon drawn as it is no longer is, once IconServices threw")
        self.assertTrue(caught.strip().endswith("return [self cartoucheIconOfBundleAtURL:url];"))
        # LiveContainer's own, without 0025: the exception went up.
        self.assertNotIn("@try", generate(livecontainer(ICON_SERVICES, fix_patch())))

    def test_the_apps_own_icon_is_looked_for_by_the_names_its_info_plist_gives(self):
        source = livecontainer(ICON_SERVICES)
        own = block(source, "+ (instancetype)cartoucheIconOfBundleAtURL:(NSURL *)url", "cartoucheIconOfBundleAtURL:")
        self.assertIn("for (NSString *name in cartouche_icon_names(info))", own)
        self.assertIn("imageNamed:name inBundle:bundle compatibleWithTraitCollection:nil", own)
        self.assertIn("imageWithContentsOfFile:", own)
        self.assertTrue(own.strip().endswith("return nil;"), "without an icon of its own, none")

    def test_cartouche_takes_an_app_without_an_icon(self):
        for path in sorted(LAUNCHER.glob("*.swift")):
            text = path.read_text(encoding="utf-8")
            for found in re.finditer(r"\.iconIsDarkIcon\(", text):
                line = text[text.rfind("\n", 0, found.start()) + 1:text.find("\n", found.end())]
                with self.subTest(f"{path.name}:{text.count(chr(10), 0, found.start()) + 1}"):
                    self.assertRegex(line, r"\b(if|guard) let \w+ = |\?\?",
                                     "LiveContainer gives no icon where neither IconServices nor the app has one")

    def test_the_cis_macs_run_these_tests(self):
        workflow = APP_WORKFLOW.read_text(encoding="utf-8")
        start = workflow.index("- name: App tests on macOS")
        step = workflow[start:workflow.index("- name:", start + 1)]
        self.assertIn(Path(__file__).name, step,
                      "the test that reads Info.plists with Foundation needs macOS: app.yml's App tests on macOS runs it")


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("xcrun"), "needs macOS's Foundation")
class GameIconNamesOnMacTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        folder = Path(cls.temporary.name)
        found = re.search(r"// BEGIN cartouche_icon_names\n(.*?)// END cartouche_icon_names",
                          livecontainer(ICON_SERVICES), re.S)
        if not found:
            cls.temporary.cleanup()
            raise AssertionError(f"{ICON_SERVICES} has no cartouche_icon_names")
        (folder / "names.m").write_text(found.group(1), encoding="utf-8")
        (folder / "probe.m").write_text(PROBE, encoding="utf-8")
        cls.probe = folder / "probe"
        result = subprocess.run(["xcrun", "clang", "-fobjc-arc", "-framework", "Foundation",
                                 str(folder / "probe.m"), "-o", str(cls.probe)], capture_output=True, text=True)
        if result.returncode != 0:
            cls.temporary.cleanup()
            raise AssertionError(f"cartouche_icon_names does not build on macOS:\n{result.stderr}")
        cls.infos = {}
        for name, (info, _) in INFOS.items():
            path = folder / f"{name.replace(' ', '-')}.plist"
            path.write_bytes(plistlib.dumps(info))
            cls.infos[name] = path
        cls.folder = folder

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def test_it_gives_the_names_the_home_screen_takes_first(self):
        names = list(INFOS)
        result = subprocess.run([str(self.probe), *(str(self.infos[name]) for name in names),
                                 str(self.folder / "missing.plist")],
                                capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stderr)
        given = [json.loads(line) for line in result.stdout.splitlines()]
        for name, answer in zip(names, given):
            with self.subTest(name):
                self.assertEqual(answer, INFOS[name][1])
        self.assertEqual(given[-1], [], "a bundle without an Info.plist has no name")


if __name__ == "__main__":
    unittest.main()
