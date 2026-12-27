"""Checks that LiveContainer makes an app's bundle the main bundle of its
process where its own search for Foundation's or CoreFoundation's slot finds
none (app/patches/livecontainer/0023, Cartouche#555).

LiveContainer finds where Foundation and CoreFoundation keep the main bundle
by reading the instructions of +[NSBundle mainBundle] and of
CFBundleGetMainBundle, as each iOS it knows has them, and asserted that it
found the slot. On an Apple Vision Pro, where Cartouche runs as an iPad app,
CoreFoundation's instructions are others: every app, a game or the built-in
SideStore, ended on that assert as it started. 0023 has both functions hand
the swap, when their search found nothing that takes, to
cartouche_swap_main_bundle, which looks through the library's writable data
for the slot.

- With every patch applied, neither function asserts: each one, after
  LiveContainer's own search, calls cartouche_swap_main_bundle, and both
  callers end the app's start with the error it returns. CoreFoundation's
  search writes the slot it finds only where it holds the main bundle.
- Wherever clang builds C with blocks, cartouche_swap_main_bundle, as
  prepare.sh leaves it, runs on a library laid out in memory as dyld lays
  one out: it keeps the slot after which the library answers the app's
  bundle, looks only in __DATA, __DATA_DIRTY and __AUTH, puts back each slot
  that changed nothing, passes over one the process may not write, and looks
  nowhere once the main bundle is the app's.
- On macOS, it runs on Foundation and CoreFoundation themselves, without
  LiveContainer's search: another bundle becomes the main bundle of the
  process, as both answer it. The CI's Macs run it (app.yml, App tests on
  macOS).

Needs the LiveContainer submodule.

Run from the repository root: python3 -m unittest discover -s app/tests -v
"""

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
FIX = "-find-the-main-bundles-slot-where-livecontainers-search-finds-none.patch"
BOOTSTRAP = "LiveContainer/LCBootstrap.m"
APP_WORKFLOW = ROOT / ".github" / "workflows" / "app.yml"

NS_ASSERT = "assert(![NSBundle.mainBundle.executablePath isEqualToString:oldPath]);"
CF_ASSERT = "assert(mainBundleAddr != NULL);"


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


def swap_source() -> str:
    """cartouche_swap_main_bundle, between its markers in LCBootstrap.m."""
    found = re.search(r"// BEGIN cartouche_swap_main_bundle\n(.*?)// END cartouche_swap_main_bundle",
                      livecontainer(BOOTSTRAP), re.S)
    if not found:
        raise AssertionError(f"{BOOTSTRAP} has no cartouche_swap_main_bundle")
    return found.group(1)


# What cartouche_swap_main_bundle uses of Darwin's headers, with the layouts
# of <mach-o/loader.h>, for a machine that has none: dladdr and
# builtin_vm_protect, LiveContainer's system call, are the harness's own.
SHIM = r"""
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
typedef bool BOOL;
#define YES true
#define NO false
typedef uint64_t mach_vm_address_t;
typedef uint64_t mach_vm_size_t;
typedef unsigned int mach_port_name_t;
typedef int kern_return_t;
typedef int vm_prot_t;
typedef int boolean_t;
#define KERN_SUCCESS 0
#define KERN_PROTECTION_FAILURE 2
#define VM_PROT_READ 1
#define VM_PROT_WRITE 2
#define MH_MAGIC_64 0xfeedfacfu
#define LC_SEGMENT_64 0x19u
#define SEG_TEXT "__TEXT"
struct mach_header_64 { uint32_t magic; int32_t cputype; int32_t cpusubtype; uint32_t filetype;
                        uint32_t ncmds; uint32_t sizeofcmds; uint32_t flags; uint32_t reserved; };
struct load_command { uint32_t cmd; uint32_t cmdsize; };
struct segment_command_64 { uint32_t cmd; uint32_t cmdsize; char segname[16]; uint64_t vmaddr; uint64_t vmsize;
                            uint64_t fileoff; uint64_t filesize; int32_t maxprot; int32_t initprot;
                            uint32_t nsects; uint32_t flags; };
typedef struct { const char *dli_fname; void *dli_fbase; const char *dli_sname; void *dli_saddr; } Dl_info;
#define dladdr harness_dladdr
int harness_dladdr(const void *address, Dl_info *info);
#define mach_task_self() ((mach_port_name_t)1)
kern_return_t builtin_vm_protect(mach_port_name_t task, mach_vm_address_t address, mach_vm_size_t size,
                                 boolean_t set_max, vm_prot_t new_prot);
"""

# A library laid out as dyld lays one out, its header at the start of its
# __TEXT, and its segments slid as far as the header is from where its load
# commands put __TEXT. argv[1] says what its slots hold; the harness prints
# what the swap answered, which slots hold what after it, how many times it
# looked the library up and asked to write a slot.
HARNESS = r"""
#include <stdio.h>
#ifndef __APPLE__
// What a block literal points at; the harness copies no block.
void *_NSConcreteStackBlock[32];
void *_NSConcreteGlobalBlock[32];
#endif

static struct {
    struct mach_header_64 header;
    struct segment_command_64 segments[6];
} image __attribute__((aligned(16)));
static void *dataConst[8], *data[8], *dirty[8], *authenticated[8], *linkEdit[8];
static int lookups, writes;
static void **refused;

int harness_dladdr(const void *address, Dl_info *info) {
    lookups++;
    info->dli_fbase = &image;
    return 1;
}

kern_return_t builtin_vm_protect(mach_port_name_t task, mach_vm_address_t address, mach_vm_size_t size,
                                 boolean_t set_max, vm_prot_t new_prot) {
    writes++;
    void **slot = (void **)(uintptr_t)address;
    return refused && slot >= refused && slot < refused + 8 ? KERN_PROTECTION_FAILURE : KERN_SUCCESS;
}

static void segment(int index, const char *name, void *at, uint64_t size, intptr_t slide) {
    struct segment_command_64 *command = &image.segments[index];
    command->cmd = LC_SEGMENT_64;
    command->cmdsize = sizeof(*command);
    strncpy(command->segname, name, sizeof(command->segname));
    command->vmaddr = (uint64_t)((intptr_t)at - slide);
    command->vmsize = size;
}

int main(int argc, char **argv) {
    if (argc != 2) return 10;
    const char *scenario = argv[1];
    const uint64_t text = 0x180000000ull;
    intptr_t slide = (intptr_t)&image - (intptr_t)text;
    image.header.magic = MH_MAGIC_64;
    image.header.ncmds = 6;
    image.header.sizeofcmds = sizeof(image.segments);
    segment(0, "__TEXT", &image, 0x4000, slide);
    segment(1, "__DATA_CONST", dataConst, sizeof(dataConst), slide);
    segment(2, "__DATA", data, sizeof(data), slide);
    segment(3, "__DATA_DIRTY", dirty, sizeof(dirty), slide);
    segment(4, "__AUTH", authenticated, sizeof(authenticated), slide);
    segment(5, "__LINKEDIT", linkEdit, sizeof(linkEdit), slide);

    static int own, app;
    void *current = &own, *replacement = &app;
    // The slot the library reads the main bundle from.
    void **kept = &authenticated[1];
    if (strcmp(scenario, "none") != 0) {
        dataConst[2] = data[5] = dirty[3] = authenticated[1] = linkEdit[0] = current;
    }
    if (strcmp(scenario, "refused") == 0) {
        refused = authenticated;
    } else if (strcmp(scenario, "taken") == 0) {
        *kept = replacement;
    }
    BOOL took = cartouche_swap_main_bundle(&image, current, replacement, ^BOOL{ return *kept == replacement; });
    printf("took=%d kept=%s dataConst=%s data=%s dirty=%s linkEdit=%s lookups=%d writes=%d\n", took,
           *kept == replacement ? "app" : "own", dataConst[2] == replacement ? "app" : "own",
           data[5] == replacement ? "app" : "own", dirty[3] == replacement ? "app" : "own",
           linkEdit[0] == replacement ? "app" : "own", lookups, writes);
    return 0;
}
"""

# The swap on macOS's own Foundation and CoreFoundation, in the order
# LiveContainer runs it, with nothing of LiveContainer's search: argv[1] is
# another bundle, which it makes the process's main bundle.
PROBE = r"""
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <mach-o/loader.h>
#include <objc/runtime.h>
#include <stdio.h>
#include <string.h>

// LiveContainer's own system call (dyld_bypass_validation.m), here the
// kernel's through libSystem.
kern_return_t builtin_vm_protect(mach_port_name_t task, mach_vm_address_t address, mach_vm_size_t size,
                                 boolean_t set_max, vm_prot_t new_prot) {
    return mach_vm_protect(task, address, size, set_max, new_prot);
}

@interface NSBundle (CartoucheProbe)
- (id)_cfBundle;
@end

#include "swap.m"

int main(int argc, char **argv) { @autoreleasepool {
    if (argc != 2) return 10;
    NSBundle *app = [NSBundle bundleWithPath:@(argv[1])];
    if (app.executablePath == nil) return 11;
    NSBundle *own = NSBundle.mainBundle;
    NSString *ownPath = own.executablePath;
    IMP mainBundle = method_getImplementation(class_getClassMethod(NSBundle.class, @selector(mainBundle)));

    // An object Foundation keeps nowhere: no slot holds it.
    NSObject *stranger = [NSObject new];
    BOOL none = cartouche_swap_main_bundle((const void *)mainBundle, (__bridge void *)stranger, (__bridge void *)app, ^BOOL{
        return NSBundle.mainBundle == app;
    });
    printf("stranger %d %s\n", none, NSBundle.mainBundle == own ? "own" : "other");

    BOOL foundation = cartouche_swap_main_bundle((const void *)mainBundle, (__bridge void *)own, (__bridge void *)app, ^BOOL{
        return ![NSBundle.mainBundle.executablePath isEqualToString:ownPath];
    });
    printf("foundation %d %s\n", foundation, NSBundle.mainBundle == app ? "app" : "other");

    CFBundleRef appBundle = (__bridge CFBundleRef)app._cfBundle;
    BOOL coreFoundation = cartouche_swap_main_bundle((const void *)CFBundleGetMainBundle, (void *)CFBundleGetMainBundle(),
                                                     (void *)appBundle, ^BOOL{
        return CFBundleGetMainBundle() == appBundle;
    });
    printf("corefoundation %d %s\n", coreFoundation, CFBundleGetMainBundle() == appBundle ? "app" : "other");
    printf("identifier %s\n", NSBundle.mainBundle.bundleIdentifier.UTF8String ?: "none");
    return 0;
}}
"""


class MainBundleSourcesTest(unittest.TestCase):
    def test_neither_swap_asserts_any_longer(self):
        source = livecontainer(BOOTSTRAP)
        for statement in (NS_ASSERT, CF_ASSERT):
            with self.subTest(statement):
                self.assertNotIn(statement, source, "an app no longer ends on this assert as it starts (Cartouche#555)")
        # What LiveContainer's own LCBootstrap.m asserts, without 0023.
        before = livecontainer(BOOTSTRAP, fix_patch())
        self.assertIn(NS_ASSERT, before)
        self.assertIn(CF_ASSERT, before)

    def test_each_swap_looks_for_the_slot_after_livecontainers_search(self):
        source = livecontainer(BOOTSTRAP)
        for name, search, function in (("overwriteMainNSBundle", "_MergedGlobals[mgIdx] = (__bridge void *)newBundle;",
                                        "(const void *)mainBundleImpl"),
                                       ("overwriteMainCFBundle", "*mainBundleAddr = (__bridge void *)NSBundle.mainBundle._cfBundle;",
                                        "(const void *)CFBundleGetMainBundle")):
            with self.subTest(name):
                self.assertRegex(source, rf"\nNSString \*{name}\(", f"{name} returns the error that ends the app's start")
                body = block(source, f"NSString *{name}(", name)
                self.assertIn(search, body, "LiveContainer's own search still comes first")
                swap = body.find(f"cartouche_swap_main_bundle({function}")
                self.assertGreater(swap, body.index(search), "the slot is looked for once LiveContainer's search is done")
                self.assertRegex(body[swap:], r"\)\) \{\n\s+return @\"LiveContainer could not make the app's bundle the main bundle: ")
                self.assertTrue(body.rstrip().endswith("return nil;"))

    def test_corefoundations_search_writes_only_a_slot_that_holds_the_main_bundle(self):
        # On other instructions, as on visionOS, the search may go astray and
        # find a slot that is not CoreFoundation's main bundle: written, it
        # would spoil whatever that slot holds.
        body = block(livecontainer(BOOTSTRAP), "NSString *overwriteMainCFBundle(", "overwriteMainCFBundle")
        self.assertRegex(body, r"void \*current = \(void \*\)CFBundleGetMainBundle\(\);\s*"
                               r"if \(mainBundleAddr != NULL && \*mainBundleAddr == current\) \{\s*"
                               r"\*mainBundleAddr = \(__bridge void \*\)NSBundle\.mainBundle\._cfBundle;\s*\}")
        self.assertIn("cartouche_swap_main_bundle((const void *)CFBundleGetMainBundle, current, ", body,
                      "the slot looked for holds the main bundle CoreFoundation answered before anything was written")

    def test_both_callers_end_the_apps_start_with_its_error(self):
        source = livecontainer(BOOTSTRAP)
        calls = [found.start() for found in re.finditer(r"overwriteMain(?:NS|CF)Bundle\(", source)
                 if not source[:found.start()].endswith("NSString *")]
        self.assertEqual(len(calls), 4, "the extension's start and invokeAppMain each swap both")
        for call in calls:
            with self.subTest(line=source.count("\n", 0, call) + 1):
                statement = source[source.rfind("\n", 0, call):source.index(";", call)]
                self.assertRegex(statement, r"bundleError = ")
                after = source[source.index(";", call) + 1:]
                self.assertRegex(after, r"^\s*if \(bundleError\) \{\s*return bundleError;\s*\}")

    def test_the_cis_macs_run_these_tests(self):
        workflow = APP_WORKFLOW.read_text(encoding="utf-8")
        start = workflow.index("- name: App tests on macOS")
        step = workflow[start:workflow.index("- name:", start + 1)]
        self.assertIn(Path(__file__).name, step,
                      "the test that swaps Foundation's own main bundle needs macOS: app.yml's App tests on macOS runs it")


@unittest.skipUnless(shutil.which("clang"), "needs clang, which builds C with blocks")
class MainBundleSwapTest(unittest.TestCase):
    """cartouche_swap_main_bundle on a library laid out in memory."""

    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        folder = Path(cls.temporary.name)
        (folder / "shim.h").write_text(SHIM, encoding="utf-8")
        (folder / "harness.c").write_text(swap_source() + HARNESS, encoding="utf-8")
        cls.harness = folder / "harness"
        result = subprocess.run(["clang", "-fblocks", "-Wall", "-Werror", "-include", str(folder / "shim.h"),
                                 str(folder / "harness.c"), "-o", str(cls.harness)], capture_output=True, text=True)
        if result.returncode != 0:
            cls.temporary.cleanup()
            raise AssertionError(f"cartouche_swap_main_bundle does not build:\n{result.stderr}")

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def swap(self, scenario: str) -> dict:
        result = subprocess.run([str(self.harness), scenario], capture_output=True, text=True, check=True)
        return dict(pair.split("=") for pair in result.stdout.split())

    def test_it_keeps_the_slot_that_takes_and_puts_back_the_others(self):
        after = self.swap("decoys")
        self.assertEqual(after["took"], "1")
        self.assertEqual(after["kept"], "app")
        self.assertEqual((after["data"], after["dirty"]), ("own", "own"),
                         "a slot after which the library still answers the old bundle is put back")
        self.assertEqual(after["writes"], "3", "the two before the one that takes, and that one")

    def test_it_looks_only_where_a_library_keeps_its_variables(self):
        after = self.swap("decoys")
        self.assertEqual((after["dataConst"], after["linkEdit"]), ("own", "own"))

    def test_it_passes_over_a_slot_the_process_may_not_write(self):
        after = self.swap("refused")
        self.assertEqual(after["took"], "0")
        self.assertEqual(after["kept"], "own")
        self.assertEqual((after["data"], after["dirty"]), ("own", "own"))

    def test_it_looks_nowhere_once_the_main_bundle_is_the_apps(self):
        after = self.swap("taken")
        self.assertEqual(after["took"], "1")
        self.assertEqual((after["lookups"], after["writes"]), ("0", "0"),
                         "where LiveContainer's search found the slot, as on every iOS it knows, nothing more happens")
        self.assertEqual((after["data"], after["dirty"]), ("own", "own"))

    def test_without_a_slot_that_holds_the_main_bundle_it_says_so(self):
        after = self.swap("none")
        self.assertEqual(after["took"], "0")
        self.assertEqual(after["writes"], "0")


@unittest.skipUnless(sys.platform == "darwin" and shutil.which("xcrun"), "needs macOS's Foundation and CoreFoundation")
class MainBundleOnMacTest(unittest.TestCase):
    """cartouche_swap_main_bundle on the Foundation and CoreFoundation of
    the Mac it runs on."""

    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory()
        folder = Path(cls.temporary.name)
        (folder / "swap.m").write_text(swap_source(), encoding="utf-8")
        (folder / "probe.m").write_text(PROBE, encoding="utf-8")
        cls.probe = folder / "probe"
        result = subprocess.run(["xcrun", "clang", "-fobjc-arc", "-fblocks", "-framework", "Foundation",
                                 str(folder / "probe.m"), "-o", str(cls.probe)], capture_output=True, text=True)
        if result.returncode != 0:
            cls.temporary.cleanup()
            raise AssertionError(f"cartouche_swap_main_bundle does not build on macOS:\n{result.stderr}")
        # An app's bundle, as a game's is to LiveContainer.
        contents = folder / "Game.app" / "Contents"
        (contents / "MacOS").mkdir(parents=True)
        shutil.copy("/usr/bin/true", contents / "MacOS" / "Game")
        (contents / "Info.plist").write_text(
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
            '<plist version="1.0"><dict>'
            '<key>CFBundleExecutable</key><string>Game</string>'
            '<key>CFBundleIdentifier</key><string>cloud.cartouche.test.game</string>'
            '<key>CFBundlePackageType</key><string>APPL</string>'
            '</dict></plist>\n', encoding="utf-8")
        cls.bundle = folder / "Game.app"

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    def test_foundation_and_corefoundation_answer_the_apps_bundle(self):
        result = subprocess.run([str(self.probe), str(self.bundle)], capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stderr)
        answers = dict(line.split(" ", 1) for line in result.stdout.splitlines())
        self.assertEqual(answers["stranger"], "0 own", "an object no slot holds changes nothing")
        self.assertEqual(answers["foundation"], "1 app")
        self.assertEqual(answers["corefoundation"], "1 app")
        self.assertEqual(answers["identifier"], "cloud.cartouche.test.game")


if __name__ == "__main__":
    unittest.main()
