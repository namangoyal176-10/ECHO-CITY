#!/usr/bin/env python3
"""Package the Godot release export using AAPT2 and bundletool."""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def run(*args):
    subprocess.run([str(arg) for arg in args], check=True)


def module_entry(name):
    if name == "AndroidManifest.xml":
        return "manifest/AndroidManifest.xml"
    if name == "resources.pb" or name.startswith(("assets/", "lib/", "res/")):
        return name
    if name.startswith("classes") and name.endswith(".dex"):
        return "dex/" + name
    if name.endswith("/") or name.startswith("META-INF/"):
        return None
    return "root/" + name


def repair_themed_icon(apk):
    # Godot copies themed data onto icon.xml, but its resource table names both files.
    # The input is the unsigned build intermediate, so existing APK signatures are irrelevant.
    icon = "res/mipmap-anydpi-v26/icon.xml"
    themed = "res/mipmap-anydpi-v26/themed_icon.xml"
    with ZipFile(apk, "a") as archive:
        if themed not in archive.namelist():
            payload = archive.read(icon)
            for tag in ("adaptive-icon", "monochrome"):
                if tag.encode("utf-16le") not in payload and tag.encode("utf-8") not in payload:
                    raise ValueError("Expected a themed adaptive icon in the release APK.")
            archive.writestr(themed, payload, compress_type=ZIP_DEFLATED)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path, help="Godot non-debug release export")
    parser.add_argument("aab", type=Path)
    parser.add_argument("--aapt2", required=True, type=Path)
    parser.add_argument("--bundletool", required=True, type=Path)
    parser.add_argument("--java", default="java")
    args = parser.parse_args()
    repair_themed_icon(args.apk)
    with tempfile.TemporaryDirectory(prefix="echo-city-bundle-") as directory:
        scratch = Path(directory)
        proto = scratch / "proto.apk"
        module = scratch / "base.zip"
        config = scratch / "bundle.json"
        run(args.aapt2, "convert", "--output-format", "proto", "-o", proto, args.apk)
        with ZipFile(proto) as source, ZipFile(module, "w", ZIP_DEFLATED, compresslevel=3) as dest:
            for entry in source.infolist():
                target = module_entry(entry.filename)
                if target is not None:
                    with source.open(entry) as producer, dest.open(target, "w") as consumer:
                        while chunk := producer.read(1024 * 1024):
                            consumer.write(chunk)
        config.write_text(json.dumps({
            "optimizations": {
                "uncompressNativeLibraries": {"enabled": True, "alignment": "PAGE_ALIGNMENT_16K"},
            },
        }))
        tool = [args.java, "-jar", args.bundletool]
        run(*tool, "build-bundle", f"--modules={module}", f"--config={config}",
            f"--output={args.aab}")
        run(*tool, "validate", f"--bundle={args.aab}")


if __name__ == "__main__":
    main()
