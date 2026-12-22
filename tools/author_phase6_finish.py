"""Grade Raven's CC0 atlas while keeping the imported rig and UV layout."""
from pathlib import Path
import json
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parents[1]
blob = (root / "assets/marine.glb").read_bytes()
length = struct.unpack_from("<I", blob, 12)[0]
gltf = json.loads(blob[20:20+length])
binary = blob[28+length:]


def accessor(index, columns, dtype):
    item = gltf["accessors"][index]
    view = gltf["bufferViews"][item["bufferView"]]
    return np.frombuffer(binary, dtype=dtype, count=item["count"]*columns,
                         offset=view.get("byteOffset", 0)+item.get("byteOffset", 0)).reshape(-1, columns)


atlas = Image.open(root / "assets/marine_rig_basecolor.jpg").convert("RGB").resize((1024,1024), Image.Resampling.LANCZOS)
rgb = np.asarray(atlas, dtype=np.float32)
luma = rgb @ np.array([.22, .69, .09])
tone = (luma / 255) ** 1.32
wear = (luma - np.asarray(atlas.convert("L").filter(ImageFilter.GaussianBlur(1.7)), dtype=float)) * .20
trim = (rgb[:,:,0]>120) & (rgb[:,:,0]-rgb[:,:,1]>28) & (rgb[:,:,1]-rgb[:,:,2]>24)
verts, norms, uv = accessor(0,3,"<f4"), accessor(1,3,"<f4"), accessor(2,2,"<f4")
faces = accessor(5,1,"<u2").reshape(-1,3)
center = verts[faces].mean(axis=1)
normal = norms[faces].mean(axis=1)
forward = (abs(center[:,0])<.105) & (center[:,2]>.092) & (normal[:,2]>.34)
out = root / "assets/art6"
out.mkdir(exist_ok=True)
for key, lower, upper in [("visor_band", 1.783,1.829), ("visor_wide",1.765,1.846)]:
    mask = Image.new("L", atlas.size)
    draw = ImageDraw.Draw(mask)
    for face in faces[forward & (center[:,1]>lower) & (center[:,1]<upper)]:
        draw.polygon([tuple(point*1023) for point in uv[face]], fill=235)
    mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(.51))
    mask.resize((512,512),Image.Resampling.LANCZOS).convert("RGB").save(out / f"{key}.png", optimize=True)
for name, base, stripe in [
        ("obsidian", (21,27,34), (35,95,106)),
        ("freight", (37,31,27), (143,98,55)),
        ("glacier", (44,57,65), (110,148,163)),
        ("guardian", (29,29,35), (178,137,61)),
]:
    coated = np.array(base) + tone[:,:,None]*np.array([92,92,93]) + wear[:,:,None]
    coated[trim] = np.array(stripe) + tone[trim,None]*34
    Image.fromarray(coated.clip(0,255).astype("uint8")).save(out / f"raven_{name}.jpg", quality=88,optimize=True)

# Retain fine-grained source wear and give leather contacts a wider highlight.
rough = Image.open(root / "assets/marine_rig_metallic-rig_roughness.jpg").convert("RGB").resize(atlas.size, Image.Resampling.LANCZOS)
rough = np.asarray(rough, dtype=float)[:, :, 1]
fabric = Image.new("L", atlas.size)
paint = ImageDraw.Draw(fabric)
for face in faces[(center[:, 1] < .21) | ((abs(center[:, 0]) > .46) & (center[:, 1] < 1.37))]:
    paint.polygon([tuple(point * 1023) for point in uv[face]], fill=245)
covered = np.asarray(fabric.filter(ImageFilter.GaussianBlur(.55)), dtype=float) / 255.
rough = rough * .61 + 31. + covered * 49. - wear
Image.fromarray(rough.clip(28, 238).astype("uint8")).convert("RGB").save(out / "raven_surface.jpg", quality=90, optimize=True)
