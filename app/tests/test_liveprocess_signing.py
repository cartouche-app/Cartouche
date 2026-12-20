"""Checks that LiveProcess gets the signing certificate from Cartouche on an
Apple Vision Pro, and keeps it to itself (app/patches/livecontainer/0026,
Cartouche#555).

A game Cartouche starts behind its console runs in LiveProcess, which reads
the certificate's password from the app group it shares with Cartouche, and
without it does not start the game. On an Apple Vision Pro, where Cartouche
runs as an iPad app its player signed, the two may share no app group:

- the host, as it starts LiveProcess (AppSceneViewController.m), adds the
  certificate and its password to the request on visionOS alone, as
  NSProcessInfo's isiOSAppOnVision tells from iOS 26.1 on;
- LiveProcess (main.m) takes them out of the request before it logs the
  request, keeps it for later or hands it to Cartouche's part of the
  game's process, and keeps them in memory alone, as the candidate of
  Cartouche's imported signing, only when it has no password of its own:
  never in its preferences.

Without 0026, neither side knows the key. Needs the LiveContainer submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import re
import shutil
import tempfile
import unittest
from pathlib import Path

from test_sidestore_outcome import ROOT, patched

LIVECONTAINER = ROOT / "app" / "LiveContainer"
LIVECONTAINER_PATCHES = ROOT / "app" / "patches" / "livecontainer"
FIX = "-hand-liveprocess-the-signing-certificate-on-an-apple-vision-pro.patch"
HOST = "LiveContainerSwiftUI/MultitaskSupport/AppSceneViewController.m"
PROCESS = "LiveProcess/main.m"
KEY = '@"cartoucheSigning"'


def fix_patch() -> Path:
    found = sorted(LIVECONTAINER_PATCHES.glob(f"*{FIX}"))
    if len(found) != 1:
        raise AssertionError(f"expected one patch *{FIX} in {LIVECONTAINER_PATCHES.relative_to(ROOT)}, found {len(found)}")
    return found[0]


def livecontainer(name: str, without: Path | None = None) -> str:
    """NAME as app/scripts/prepare.sh leaves it, every patch applied, or
    every one but WITHOUT."""
    if without is None:
        return patched(name, LIVECONTAINER, LIVECONTAINER_PATCHES)
    with tempfile.TemporaryDirectory() as temporary:
        for patch in LIVECONTAINER_PATCHES.glob("*.patch"):
            if patch.name != without.name:
                shutil.copy(patch, temporary)
        return patched(name, LIVECONTAINER, Path(temporary))


def between(text: str, name: str) -> str:
    start = text.find(f"// BEGIN {name}\n")
    end = text.find(f"// END {name}\n")
    if start < 0 or end < start:
        raise AssertionError(f"{name} not found")
    return text[start:end]


class LiveProcessSigningTest(unittest.TestCase):
    def test_the_host_hands_the_certificate_on_visionos_alone(self):
        source = livecontainer(HOST)
        hand = between(source, "cartouche_hand_signing")
        self.assertIn("if (@available(iOS 26.1, *)) {", hand)
        self.assertRegex(hand, r"if \(\[NSProcessInfo\.processInfo isiOSAppOnVision\] && certificate && password\) \{\s*"
                               r"userInfo\[@\"cartoucheSigning\"\] = @\{@\"certificate\": certificate, @\"password\": password\};")
        self.assertIn("NSData *certificate = LCUtils.certificateData;", hand)
        self.assertIn("NSString *password = LCSharedUtils.certificatePassword;", hand)
        self.assertEqual(source.count(KEY), 1, "the host adds it there and nowhere else")
        # Before the request takes its items.
        self.assertLess(source.index(KEY), source.index("item.userInfo = userInfo;"))

    def test_liveprocess_takes_it_out_before_anything_logs_or_passes_it_on(self):
        source = livecontainer(PROCESS)
        take = between(source, "cartouche_take_signing")
        self.assertRegex(take, r"NSMutableDictionary \*rest = appInfo\.mutableCopy;\s*"
                               r"\[rest removeObjectForKey:@\"cartoucheSigning\"\];\s*"
                               r"appInfo = rest;\s*retrievedAppInfo = rest;")
        end = source.index("// END cartouche_take_signing")
        for use in ('NSLog(@"Retrieved app info: %@", appInfo);', "CartoucheGuestStart(appInfo);",
                    "return LiveContainerMain(argc, argv);"):
            with self.subTest(use):
                self.assertGreater(source.index(use), end, "the request has lost the certificate by then")
        # The request itself: nothing before the block reads it whole.
        start = source.index("// BEGIN cartouche_take_signing")
        self.assertNotRegex(source[source.index("int LiveProcessMain("):start], r"NSLog\([^;]*appInfo\)")

    def test_liveprocess_keeps_it_in_memory_alone_without_a_password_of_its_own(self):
        take = between(livecontainer(PROCESS), "cartouche_take_signing")
        self.assertRegex(take, r"if \(\[cartoucheSigning isKindOfClass:NSDictionary\.class\] && !LCSharedUtils\.certificatePassword\) \{\s*"
                               r"\[LCSharedUtils setCartoucheSigningCandidate:cartoucheSigning\];")
        # Never written anywhere: no preferences, no file.
        self.assertNotRegex(take, r"setObject:|writeToFile|writeToURL|setValue:")
        self.assertIn('#import "../LiveContainer/LCSharedUtils.h"', livecontainer(PROCESS))

    def test_without_0026_neither_side_knows_it(self):
        for name in (HOST, PROCESS):
            with self.subTest(name):
                self.assertNotIn(KEY, livecontainer(name, fix_patch()))
                self.assertIn(KEY, livecontainer(name))

    def test_the_key_is_the_same_on_both_sides(self):
        handed = re.search(r'userInfo\[(@"\w+")\] = @\{@"certificate"', livecontainer(HOST))
        taken = re.search(r'NSDictionary \*cartoucheSigning = appInfo\[(@"\w+")\];', livecontainer(PROCESS))
        self.assertIsNotNone(handed)
        self.assertIsNotNone(taken)
        self.assertEqual(handed.group(1), taken.group(1))


if __name__ == "__main__":
    unittest.main()
