"""Checks the pieces of a game's signing, and of why a game did not sign or
did not start, that meet across the launcher, LiveContainer's patches, its
pinned sources and the harness, so that a rename fails here, on Linux,
rather than on an iPhone (launcher/Sources/CartoucheGameSigning.swift,
docs/decisions.md, 89):

- LiveContainer hands its signer, iOS's own since January 2027
  (SecuritySigner), the files Cartouche lists, through the Objective-C
  class the launcher declares, never the signer's own list, which takes
  any Mach-O of the iPhone's processor and any universal file; zsign's,
  before, took every 64-bit Mach-O, a GPU's too
  (app/patches/livecontainer/0013); the harness signs the same files;
- the signer, LiveContainer and LiveProcess still say what Cartouche reads,
  in the formats of launcher/Tests/livecontainer-words.json: the line the
  signer writes for each file it could not sign, the certificate it could
  not open, LiveContainer's sentences and keys, and LiveProcess's error as
  it ends a game's process. What the launcher makes of each message, its
  tests say, as they run it (CartoucheGameSigningTests.swift): nothing
  here reads the launcher's code for them;
- AppSceneViewController keeps that error before it says the game's
  process has ended (app/patches/livecontainer/0014), the game host reads
  it there, and the harness's stand-in keeps it the same way;
- every cause an error of the app gives has its name on the dashboard.

Needs the LiveContainer submodule.
Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "launcher" / "Sources"
SIGNING = SOURCES / "CartoucheGameSigning.swift"
HOST = SOURCES / "CartoucheGameHost.swift"
FAILURE = SOURCES / "CartoucheFailure.swift"
HARNESS = ROOT / "launcher" / "Harness" / "Sources"
PATCHES = ROOT / "app" / "patches" / "livecontainer"
LIVECONTAINER = ROOT / "app" / "LiveContainer"
# The telemetry dashboard, whose page's scripts name what it shows.
DASHBOARD = ROOT / "telemetry" / "dashboard"
# What LiveContainer, its signer and LiveProcess say, which the launcher's tests
# give CartoucheGameSigning too.
WORDS = ROOT / "launcher" / "Tests" / "livecontainer-words.json"


def patch_named(suffix: str) -> str:
    found = sorted(PATCHES.glob(f"*-{suffix}.patch"))
    if len(found) != 1:
        raise AssertionError(f"expected one patch named *-{suffix}.patch in {PATCHES.relative_to(ROOT)}, found {len(found)}")
    return found[0].read_text(encoding="utf-8")


def changed_lines(patch: str, path: str, sign: str) -> list[str]:
    """The lines PATCH adds ("+") or removes ("-") in the file at PATH."""
    for hunk in re.split(r"^diff --git ", patch, flags=re.M):
        if hunk.startswith(f"a/{path} b/{path}"):
            return [line[1:] for line in hunk.splitlines()
                    if line.startswith(sign) and not line.startswith(sign * 3)]
    return []


def format_pattern(format_: str) -> re.Pattern:
    """A message in FORMAT, a string of LiveContainer's as its source has
    it: %@ and %s stand for a text, %d for a number, \\n for a line's end."""
    parts = re.split(r"(%@|%s|%d|\\n)", format_)
    return re.compile("".join({"%@": ".+", "%s": ".+", "%d": r"-?\d+", "\\n": "\n"}.get(part, re.escape(part))
                              for part in parts), re.S)


def hunk_lines(patch: str, path: str) -> list[str]:
    """The lines of PATCH's hunks for the file at PATH, as the file has them
    once patched: its context and what it adds."""
    for hunk in re.split(r"^diff --git ", patch, flags=re.M):
        if hunk.startswith(f"a/{path} b/{path}"):
            body = hunk.split("\n@@", 1)[1] if "\n@@" in hunk else ""
            return [line[1:] for line in body.splitlines()[1:] if line[:1] in (" ", "+")]
    return []


class GameSigningTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not (LIVECONTAINER / "LiveContainerSwiftUI").is_dir():
            raise unittest.SkipTest("the LiveContainer submodule is not checked out")
        cls.signing = SIGNING.read_text(encoding="utf-8")
        cls.host = HOST.read_text(encoding="utf-8")
        cls.sign_patch = patch_named("sign-only-the-files-ios-loads-code-from")
        cls.exit_patch = patch_named("say-why-an-apps-process-ended-on-an-error-as-it-ends")

    # MARK: The files the signer signs

    def test_livecontainer_hands_its_signer_the_files_cartouche_lists(self):
        added = "\n".join(changed_lines(self.sign_patch, "LiveContainerSwiftUI/Utilities/LCUtils.m", "+"))
        removed = "\n".join(changed_lines(self.sign_patch, "LiveContainerSwiftUI/Utilities/LCUtils.m", "-"))
        own_list = "return [SecuritySigner signWithAppURL:url key:self.certificateData pass:LCSharedUtils.certificatePassword completionHandler:completionHandler];"
        self.assertIn(own_list, removed, "the signer's own list goes")
        self.assertIn("for (NSString *file in [CartoucheSignedFiles pathsInBundle:url.path]) {", added)
        self.assertIn("return [SecuritySigner signWithFileURLs:files key:self.certificateData pass:LCSharedUtils.certificatePassword "
                      "completionHandler:completionHandler];", added)
        # The deepest first, as the signer's own list goes, so that a
        # bundle's code is signed before the bundle that holds it.
        codesigner = (LIVECONTAINER / "LiveContainerSwiftUI" / "codesign" / "CodeSigner.m").read_text(encoding="utf-8")
        depth = "NSComparisonResult depthOrder = [@(right.pathComponents.count) compare:@(left.pathComponents.count)];"
        self.assertIn(depth, added)
        self.assertIn(depth, codesigner, "the signer's own order is still the deepest first")
        # Its own list only when Cartouche lists nothing: its error then.
        self.assertIn("if (!files.count) {", added)
        # The class and its call, under the Objective-C names the patch
        # calls them by, public, as LiveContainerSwiftUI is a framework,
        # whose Swift header has only what is public.
        self.assertRegex(self.signing, r"@objc\(CartoucheSignedFiles\)\s+public final class CartoucheSignedFiles: NSObject \{")
        self.assertIn("@objc public static func paths(inBundle bundle: String) -> [String] {", self.signing)
        self.assertIn("CartoucheGameSigning.filesToSign(inBundle:", self.signing)
        # LCUtils.m sees the launcher's Swift through that header.
        lcutils = (LIVECONTAINER / "LiveContainerSwiftUI" / "Utilities" / "LCUtils.m").read_text(encoding="utf-8")
        self.assertIn('#import "LiveContainerSwiftUI-Swift.h"', lcutils)
        self.assertIn(own_list, lcutils, "the line the patch replaces is still LiveContainer's")

    def test_the_signer_still_signs_a_list_as_cartouche_calls_it(self):
        header = (LIVECONTAINER / "LiveContainerSwiftUI" / "codesign" / "CodeSigner.h").read_text(encoding="utf-8")
        self.assertIn("+ (NSProgress *)signWithFileURLs:(NSArray<NSURL *> *)fileURLs key:(nullable NSData *)key "
                      "pass:(nullable NSString *)pass completionHandler:", re.sub(r"\s+", " ", header))

    def test_the_harness_signs_the_files_cartouche_lists(self):
        harness = (HARNESS / "HarnessLiveContainer.swift").read_text(encoding="utf-8")
        sign = re.search(r"static func sign\(bundle: String, completion:.*?\n    \}\n", harness, re.S)
        self.assertIsNotNone(sign, "HarnessLC.sign(bundle:completion:) is gone")
        self.assertIn("let files = CartoucheSignedFiles.paths(inBundle: bundle)", sign.group(0))
        self.assertIn("HarnessMachO.signerFailure", sign.group(0), "the signer fails on a file it cannot sign, as the real one")

    # MARK: The words Cartouche reads

    def test_livecontainer_its_signer_and_liveprocess_still_say_what_cartouche_reads(self):
        words = json.loads(WORDS.read_text(encoding="utf-8"))
        self.assertTrue(words["signing"] and words["ending"] and words["keys"])
        for said in words["signing"] + words["ending"]:
            with self.subTest(said["format"]):
                source = (LIVECONTAINER / said["file"]).read_text(encoding="utf-8")
                # A string of Objective-C's, or of Swift's.
                literal = f'"{said["format"]}"' if said["file"].endswith(".swift") else f'@"{said["format"]}"'
                self.assertTrue(literal in source, f"{said['file']} no longer says {said['format']!r}")
                # The message the launcher's tests read is one in that format,
                # in the one the signer wraps it in, if it does ("in", whose
                # first %@ is the format, and which its file says too).
                wrapper = said.get("in", "%@")
                self.assertTrue(wrapper == "%@" or f'@"{wrapper}"' in source, f"{said['file']} no longer says {wrapper!r}")
                full = format_pattern(wrapper.replace("%@", "\x00", 1))
                pattern = re.compile(full.pattern.replace("\x00", format_pattern(said["format"]).pattern, 1), re.S)
                self.assertIsNotNone(pattern.fullmatch(said["message"]), said["message"])

    def test_the_signer_still_says_a_line_for_each_file(self):
        signer = (LIVECONTAINER / "LiveContainerSwiftUI" / "codesign" / "CodeSigner.m").read_text(encoding="utf-8")
        self.assertIn('[failures addObject:[NSString stringWithFormat:@"%@: %@", url.path, fileError.localizedDescription]];', signer,
                      "its path, then why")
        self.assertIn('[failures componentsJoinedByString:@"\\n"]', signer, "a line for each file")

    def test_livecontainers_keys_are_still_its_own(self):
        keys = [key["key"] for key in json.loads(WORDS.read_text(encoding="utf-8"))["keys"]]
        strings = json.loads((LIVECONTAINER / "Resources" / "Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
        for key in keys:
            self.assertIn(key, strings, f"LiveContainer no longer has {key}")

    def test_liveprocess_still_ends_a_games_process_on_its_error(self):
        bootstrap = (LIVECONTAINER / "LiveContainer" / "LCBootstrap.m").read_text(encoding="utf-8")
        self.assertGreaterEqual(bootstrap.count('cancelRequestWithError:[NSError errorWithDomain:@"LiveProcess" code:1 '), 2,
                                "an app LiveProcess could not run, and one that threw")

    # MARK: Why the game's process ended

    def test_the_scene_keeps_the_error_before_it_says_the_process_ended(self):
        header = "\n".join(changed_lines(self.exit_patch, "LiveContainerSwiftUI/MultitaskSupport/AppSceneViewController.h", "+"))
        self.assertIn("@property(nonatomic) NSError *exitError;", header)
        block = hunk_lines(self.exit_patch, "LiveContainerSwiftUI/MultitaskSupport/AppSceneViewController.m")
        lines = [line.strip() for line in block]
        start = lines.index("[_extension setRequestCancellationBlock:^(NSUUID *uuid, NSError *error) {")
        kept = lines.index("weakSelf.exitError = error;")
        cleaned = lines.index("[weakSelf appTerminationCleanUp];", start)
        passed = lines.index("[weakSelf.delegate appSceneVC:weakSelf didInitializeWithError:error];")
        self.assertLess(start, kept)
        self.assertLess(kept, cleaned, "kept before appTerminationCleanUp tells the delegate the app exited")
        self.assertLess(cleaned, passed, "LiveContainer's own order otherwise")
        # The block the patch changes is still LiveContainer's.
        scene = (LIVECONTAINER / "LiveContainerSwiftUI" / "MultitaskSupport" / "AppSceneViewController.m").read_text(encoding="utf-8")
        self.assertRegex(scene, r"setRequestCancellationBlock:\^\(NSUUID \*uuid, NSError \*error\) \{\s*"
                                r"\[weakSelf appTerminationCleanUp\];\s*"
                                r"\[weakSelf\.delegate appSceneVC:weakSelf didInitializeWithError:error\];")

    def test_the_game_host_reads_the_error_as_the_game_ends(self):
        exit_ = re.search(r"fileprivate func sceneDidExit\(_ vc: AppSceneViewController\) \{.*?\n    \}\n", self.host, re.S)
        self.assertIsNotNone(exit_, "CartoucheGameHost.sceneDidExit is gone")
        body = exit_.group(0)
        self.assertIn("vc.exitError", body)
        self.assertIn('domain == "LiveProcess"', body, "LiveProcess's own errors only")
        self.assertIn("error: error)", body, "passed on to gameDidEnd")
        harness = (HARNESS / "HarnessScenes.swift").read_text(encoding="utf-8")
        self.assertIn("var exitError: Error!", harness)
        ended = re.search(r"private func processEnded\(on error: NSError\) \{.*?\n    \}\n", harness, re.S)
        self.assertIsNotNone(ended, "the harness's LiveProcess no longer ends a game on an error")
        steps = ended.group(0)
        self.assertLess(steps.index("exitError = error"), steps.index("appTerminationCleanUp()"))
        self.assertLess(steps.index("appTerminationCleanUp()"), steps.index("didInitializeWithError: error"))
        self.assertIn('NSError(domain: "LiveProcess", code: 1,', harness)

    # MARK: The measurements

    def test_every_cause_has_its_name_on_the_dashboard(self):
        failure = FAILURE.read_text(encoding="utf-8")
        body = re.search(r"enum Cause: String[^{]*\{(.*?)\n    \}", failure, re.S)
        self.assertIsNotNone(body, "CartoucheFailure.Cause is gone")
        causes = re.findall(r"^\s*case (\w+)", body.group(1), re.M)
        self.assertIn("notSigned", causes)
        self.assertIn("gameEndedOnError", causes)
        scripts = "\n".join(path.read_text(encoding="utf-8") for path in sorted(DASHBOARD.glob("*.page.js")))
        labels = re.search(r"const FAILURE_CAUSES = \{(.*?)\};", scripts, re.S)
        self.assertIsNotNone(labels, "the dashboard no longer names the causes")
        named = set(re.findall(r"(\w+):\s*\"", labels.group(1)))
        self.assertEqual([cause for cause in causes if cause not in named], [],
                         "a cause without its name on the dashboard shows as its key")


if __name__ == "__main__":
    unittest.main()
