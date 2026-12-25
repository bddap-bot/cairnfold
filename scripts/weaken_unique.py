#!/usr/bin/env python3
"""weaken_unique.py LIB...: rewrites each 64-bit little-endian ELF library's STB_GNU_UNIQUE dynamic symbols as weak ones.

glibc shares a unique symbol across the whole process, even under RTLD_LOCAL. GodotSteam bundles its own libstdc++, so the
system's libstdc++ picks up GodotSteam's locale facet ids, and the next library to read a number from a stream, SteamVR's
OpenXR runtime, calls the wrong facet and crashes."""
import struct
import sys

SHT_DYNSYM = 11
STB_WEAK = 2
STB_GNU_UNIQUE = 10


def weaken_unique(path: str) -> int:
    with open(path, "r+b") as f:
        elf = bytearray(f.read())
        if elf[:6] != b"\x7fELF\x02\x01":
            raise SystemExit(f"weaken_unique: {path} is not a 64-bit little-endian ELF")
        sections, = struct.unpack_from("<Q", elf, 0x28)
        size, count = struct.unpack_from("<HH", elf, 0x3A)
        changed = 0
        for header in range(sections, sections + size * count, size):
            kind, = struct.unpack_from("<I", elf, header + 4)
            if kind != SHT_DYNSYM:
                continue
            offset, length = struct.unpack_from("<QQ", elf, header + 24)
            entry, = struct.unpack_from("<Q", elf, header + 56)
            for info in range(offset + 4, offset + length, entry):
                if elf[info] >> 4 == STB_GNU_UNIQUE:
                    elf[info] = STB_WEAK << 4 | elf[info] & 0xF
                    changed += 1
        f.seek(0)
        f.write(elf)
    return changed


if __name__ == "__main__":
    for lib in sys.argv[1:]:
        print(f"weaken_unique: {weaken_unique(lib)} in {lib}")
