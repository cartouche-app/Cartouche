"""The DMROMFS1 identity used by nxnative's host/romfs_identity.h.

This checks the image's size, header and index, not the game data's
authenticity. Read in bounded blocks even for images larger than 4 GiB.
"""

import os
import struct
from bisect import bisect_left

from .i18n import t


def identity(reader) -> tuple[int, str]:
    size = os.fstat(reader.fileno()).st_size
    reader.seek(0)
    header = reader.read(32)
    if len(header) != 32:
        raise ValueError(t("bundle.bad_image"))
    magic, offset, length, count = struct.unpack("<8sQQQ", header)
    if (magic != b"DMROMFS1" or not 0 < count <= 0xFFFFFFFF
            or not 32 <= offset <= size or length != size - offset or count > length // 24):
        raise ValueError(t("bundle.bad_image"))
    value = _mix(0xCBF29CE484222325, header)
    reader.seek(offset)
    left = length
    while left:
        block = reader.read(min(left, 1 << 20))
        if not block:
            raise ValueError(t("bundle.bad_image"))
        left -= len(block)
        if not left:
            block += b"\0" * (-len(block) % 8)
        value = _mix(value, block)
    return size, f"{value:016x}"


def is_image(path) -> bool:
    """Whether the file at PATH begins as a whole DMROMFS1 image does: its
    header, and an index that ends the file. 32 bytes read, so that a folder
    of images on a NAS is looked through in a moment; nxnative checks the
    rest when it builds."""
    try:
        with open(path, "rb") as reader:
            size = os.fstat(reader.fileno()).st_size
            header = reader.read(32)
    except OSError:
        return False
    if len(header) != 32:
        return False
    magic, offset, length, count = struct.unpack("<8sQQQ", header)
    return (magic == b"DMROMFS1" and 0 < count <= 0xFFFFFFFF
            and 32 <= offset <= size and length == size - offset and count <= length // 24)


def holds(path, name: str) -> bool:
    """Whether the DMROMFS1 image at PATH, a whole one (is_image), has a file
    or a folder at NAME, its path in the game ("Data/data.unity3d"). Its
    index lists the entries of a folder in a row, sorted by their names, 24
    bytes each, then the names (nxnative's dm/tools/romfs_image.py)."""
    with open(path, "rb") as reader:
        _, offset, _, count = struct.unpack("<8sQQQ", reader.read(32))

        def read(at: int, size: int) -> bytes:
            reader.seek(offset + at)
            return reader.read(size)

        def entry(number: int) -> tuple[int, int, int, int, int, int]:
            return struct.unpack("<QQIHBB", read(24 * number, 24))

        def called(number: int) -> bytes:
            _, _, start, size, _, _ = entry(number)
            return read(24 * count + start, size)

        here = 0  # the root
        for part in name.encode().split(b"/"):
            first, inside, _, _, is_file, _ = entry(here)
            if is_file or first + inside > count:
                return False
            entries = range(first, first + inside)
            at = bisect_left(entries, part, key=called)
            if at == inside or called(entries[at]) != part:
                return False
            here = entries[at]
    return True


def _mix(value: int, data: bytes) -> int:
    for (word,) in struct.iter_unpack("<Q", data):
        value = ((value ^ word) * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return value
