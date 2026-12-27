"""The room left on a disk, as macOS counts it.

On a disk of a Mac's own kind (APFS), macOS keeps what it can do without: its
caches, what iCloud has too, the local snapshots of Time Machine, which hold
the files just removed. It frees them by itself as a program writes, so the
Finder, System Settings and nxnative's own checks of the room
(dm/tools/vol_space.py, since 15 November 2026) count them as free. statvfs,
which shutil.disk_usage reads, counts the disk's free blocks alone: 19 GB on
a Mac that had 68, where one build then wrote 92 (nxnative's
docs/reference/packing.md). Counted so, such a Mac has no room for a game to
build, and gets none from the old build folders removed for it, one after the
other, while a snapshot keeps theirs.

usage() is the room a program may write: what a build is planned with.
blocks() is what is free at this very moment: what a full disk's words say
(disks.py), and what counts once a disk filled up all the same
(batch_room.py). The app reads both through Foundation
(launcher/Sources/CartoucheFreeSpace.swift).

On a share, statvfs counts on 32 bits, from zero again at each 4 TiB, in the
Pythons from before the fix of CPython's issue 87804: the greater of its
figure and macOS's is the right one.
"""

from __future__ import annotations

import ctypes
import functools
import os
import shutil
import sys
from pathlib import Path

CORE_FOUNDATION = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"
# What macOS says of a disk (CFURL.h): its free blocks, those with what it
# frees by itself for something the player asked for, and its size.
FREE = "kCFURLVolumeAvailableCapacityKey"
USABLE = "kCFURLVolumeAvailableCapacityForImportantUsageKey"
TOTAL = "kCFURLVolumeTotalCapacityKey"
SINT64 = 4  # kCFNumberSInt64Type


def existing(path: Path) -> Path:
    """PATH, or the nearest of its parents that exists."""
    while not os.path.exists(path) and path != path.parent:
        path = path.parent
    return path


def usage(path: Path) -> tuple[int, int]:
    """The bytes a program may write on the disk of PATH, which exists, and
    the disk's size. OSError when the disk cannot be read."""
    counted, said = shutil.disk_usage(path), _said(path)
    # Never less than its free blocks: macOS says 0 for a share, where it
    # frees nothing by itself.
    return max(counted.free, said.get(FREE, 0), said.get(USABLE, 0)), max(counted.total, said.get(TOTAL, 0))


def blocks(path: Path) -> int:
    """The bytes free at this moment on the disk of PATH, which exists,
    without what macOS would free. OSError when the disk cannot be read."""
    return max(shutil.disk_usage(path).free, _said(path).get(FREE, 0))


@functools.cache
def _core_foundation():
    """CoreFoundation, with the keys above; None elsewhere than on a Mac, or
    when Python cannot load it."""
    if sys.platform != "darwin":
        return None
    try:
        library = ctypes.CDLL(CORE_FOUNDATION)
        for name, result, arguments in (
            ("CFURLCreateFromFileSystemRepresentation", ctypes.c_void_p, (ctypes.c_void_p, ctypes.c_char_p, ctypes.c_long, ctypes.c_bool)),
            ("CFURLCopyResourcePropertyForKey", ctypes.c_bool, (ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p)),
            ("CFNumberGetValue", ctypes.c_bool, (ctypes.c_void_p, ctypes.c_long, ctypes.c_void_p)),
            ("CFRelease", None, (ctypes.c_void_p,)),
        ):
            function = getattr(library, name)
            function.restype, function.argtypes = result, arguments
        return library, {name: ctypes.c_void_p.in_dll(library, name) for name in (FREE, USABLE, TOTAL)}
    except (AttributeError, OSError, ValueError):
        return None


def _said(path: Path) -> dict[str, int]:
    """What macOS says of PATH's disk, by key: nothing of what it does not
    say, and nothing at all elsewhere than on a Mac. Through a URL made for
    this reading: one that was read already gives its first answer again for
    a while."""
    loaded = _core_foundation()
    if loaded is None:
        return {}
    library, keys = loaded
    # A link's own disk is not the one of what it leads to.
    name = os.fsencode(os.path.realpath(path))
    url = library.CFURLCreateFromFileSystemRepresentation(None, name, len(name), os.path.isdir(path))
    if not url:
        return {}
    found = {}
    try:
        for key, constant in keys.items():
            value, number = ctypes.c_void_p(), ctypes.c_int64()
            if not library.CFURLCopyResourcePropertyForKey(url, constant, ctypes.byref(value), None) or not value:
                continue
            try:
                if library.CFNumberGetValue(value, SINT64, ctypes.byref(number)) and number.value >= 0:
                    found[key] = number.value
            finally:
                library.CFRelease(value)
    finally:
        library.CFRelease(url)
    return found
