#!/usr/bin/env python3
"""
Fail if a packaged APK or AAB holds a 64-bit native library that a phone with
16 KB memory pages could not load.

Google Play refuses updates that target Android 15 or later when an arm64-v8a
library is only aligned for 4 KB pages. Nothing in a Gradle build says so: the
build is green and the first sign is a refused upload. This reads the libraries
that were actually packaged, not the flags they were meant to be built with.

    python3 tools/check_page_size.py app.apk [more.apk | bundle.aab ...]
"""

import struct
import sys
import zipfile

PT_LOAD = 1
PAGE = 16 * 1024
ABIS = ("arm64-v8a", "x86_64")


def load_alignments(elf: bytes) -> list[int]:
    """p_align of every PT_LOAD segment in a 64-bit little-endian ELF file."""
    if elf[:4] != b"\x7fELF" or elf[4] != 2 or elf[5] != 1:
        raise ValueError("not a 64-bit little-endian ELF file")
    (phoff,) = struct.unpack_from("<Q", elf, 32)
    phentsize, phnum = struct.unpack_from("<HH", elf, 54)
    out = []
    for i in range(phnum):
        at = phoff + i * phentsize
        (kind,) = struct.unpack_from("<I", elf, at)
        if kind == PT_LOAD:
            out.append(struct.unpack_from("<Q", elf, at + 48)[0])
    return out


def main(paths: list[str]) -> int:
    if not paths:
        print(__doc__)
        return 2
    bad = checked = 0
    for path in paths:
        with zipfile.ZipFile(path) as z:
            for name in z.namelist():
                if not name.endswith(".so") or not any(f"lib/{abi}/" in name for abi in ABIS):
                    continue
                checked += 1
                smallest = min(load_alignments(z.read(name)), default=0)
                ok = smallest >= PAGE
                bad += not ok
                print(f"{'ok ' if ok else 'BAD'} {smallest // 1024:>3} KB  {path.rsplit('/', 1)[-1]}  {name}")
    if not checked:
        print("No 64-bit native libraries found: nothing was checked.")
        return 1
    print(f"{checked} libraries checked, {bad} not usable with 16 KB pages.")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
