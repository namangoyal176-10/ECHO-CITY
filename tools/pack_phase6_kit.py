"""Pack the credited Quaternius Standard glTF props and fictional equipment for Godot."""
import argparse
import json
from pathlib import Path
import struct

from PIL import Image, ImageEnhance, ImageOps

NATURE = ["Pine_1", "Pine_3", "Fern_1"]
MODELS = ["Gun_Rifle", "Gun_Pistol", "Gun_Sniper", "Enemy_EyeDrone", "Enemy_QuadShell",
          "Enemy_Trilobite", "Prop_Crate_Tarp", "Prop_Locker"]


def convert(source, output):
    doc = json.loads(source.with_suffix(".gltf").read_text())
    data = source.with_suffix(".bin").read_bytes()
    payload = bytearray(data)
    for item in doc["images"]:
        name = item["name"]
        with Image.open(source.parent/item["uri"]) as texture:
            alpha = texture.mode == "RGBA" and texture.getextrema()[3][0] < 255
            rgb = texture.convert("RGBA" if alpha else "RGB")
            rgb.thumbnail((1024,1024), Image.Resampling.LANCZOS)
            if source.name.startswith("Gun_") and "BaseColor" in name:
                muted = ImageEnhance.Color(rgb).enhance(.12)
                cool = ImageOps.colorize(ImageOps.grayscale(muted), (24,32,40),(203,215,221))
                rgb = Image.blend(muted,cool,.52)
            file_name = name.split(".")[0].removesuffix("_png")+(".png" if alpha else ".jpg")
            rgb.save(output/file_name, optimize=True, **({} if alpha else {"quality": 90}))
        item.pop("mimeType",None)
        item["uri"] = file_name
    doc["buffers"] = [{"byteLength":len(payload)}]
    payload.extend(b"\0"*((-len(payload))%4))
    meta=json.dumps(doc,separators=(",",":")).encode()
    meta+=b" "*((-len(meta))%4)
    (output/(source.name+".glb")).write_bytes(
        struct.pack("<4sIII4s",b"glTF",2,len(meta)+len(payload)+28,len(meta),b"JSON")
        +meta+struct.pack("<I4s",len(payload),b"BIN\0")+payload)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source",type=Path,help="Directory containing the original Standard glTF and BIN files")
    parser.add_argument("--nature",action="store_true",help="Pack the selected Standard pine and fern glTFs")
    args=parser.parse_args()
    output=Path(__file__).resolve().parents[1]/"assets/art6"/("nature" if args.nature else "essentials")
    output.mkdir(parents=True,exist_ok=True)
    for model in (NATURE if args.nature else MODELS): convert(args.source/model,output)
