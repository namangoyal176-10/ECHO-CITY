"""Check the packaged native entry point, ABI, ELF load alignment and license files."""
import argparse
from pathlib import Path
import struct
import zipfile


def check(package):
    prefix = "base/" if package.suffix == ".aab" else ""
    library = prefix + "lib/arm64-v8a/libEchoCity.so"
    manifest = prefix + ("manifest/" if prefix else "") + "AndroidManifest.xml"
    with zipfile.ZipFile(package) as archive:
        names = archive.namelist()
        packaged_libs = [name for name in names if name.startswith(prefix + "lib/") and name.endswith(".so")]
        if packaged_libs != [library]:
            raise ValueError(f"unexpected native libraries: {packaged_libs}")
        for name in (manifest, prefix + "assets/licenses/LICENSE", prefix + "assets/licenses/THIRD_PARTY.md"):
            if name not in names:
                raise ValueError(f"missing {name}")
        elf = archive.read(library)
    if elf[:6] != b"\x7fELF\x02\x01":
        raise ValueError("expected 64-bit little-endian ELF")
    if struct.unpack_from("<HH", elf, 16) != (3, 183):
        raise ValueError("expected an AArch64 shared object")
    offset = struct.unpack_from("<Q", elf, 32)[0]
    size, count = struct.unpack_from("<HH", elf, 54)
    alignments = []
    for index in range(count):
        header = offset + index * size
        kind = struct.unpack_from("<I", elf, header)[0]
        if kind == 1:
            file_offset, address = struct.unpack_from("<QQ", elf, header + 8)
            alignment = struct.unpack_from("<Q", elf, header + 48)[0]
            if alignment < 16384 or (address - file_offset) % 16384:
                raise ValueError("ELF LOAD segment is not aligned for 16 KiB pages")
            alignments.append(alignment)
    if not alignments:
        raise ValueError("missing ELF LOAD segments")
    print(f"{package.name}: arm64-v8a ELF, LOAD alignments {alignments}, manifest and notices present")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packages", nargs="+", type=Path)
    args = parser.parse_args()
    for package in args.packages:
        check(package)
