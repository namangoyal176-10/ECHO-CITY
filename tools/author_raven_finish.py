"""Regrade the licensed Raven atlas and rasterize an emissive mask from the visor UVs."""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parents[1]
blob = (root / "assets/marine.glb").read_bytes()
length = struct.unpack_from("<I", blob, 12)[0]
gltf = json.loads(blob[20:20 + length])
binary = blob[28 + length:]

def read(index, columns, dtype):
    entry = gltf["accessors"][index]
    view = gltf["bufferViews"][entry["bufferView"]]
    return np.frombuffer(binary, dtype=dtype, count=entry["count"] * columns,
                         offset=view.get("byteOffset", 0) + entry.get("byteOffset", 0)).reshape(-1, columns)

original = Image.open(root / "assets/marine_rig_basecolor.jpg").convert("RGB")
rgb = np.asarray(original).astype(float)
light = rgb @ np.array([.22, .69, .09])
trim = (rgb[:, :, 0] > 120) & (rgb[:, :, 0] - rgb[:, :, 1] > 28) & (rgb[:, :, 1] - rgb[:, :, 2] > 24)
# Preserve weave, abrasion and seam values in the original atlas.
grade = (light / 255) ** 1.4
surface = np.stack((12 + 68 * grade, 16 + 76 * grade, 23 + 90 * grade), axis=-1)
surface[trim] = np.stack((16 + 13 * grade[trim], 97 + 105 * grade[trim], 122 + 121 * grade[trim]), axis=-1)
vertices = read(0, 3, "<f4")
normals = read(1, 3, "<f4")
uv = read(2, 2, "<f4")
faces = read(5, 1, "<u2").reshape(-1, 3)
centers = vertices[faces].mean(axis=1)
facing = normals[faces].mean(axis=1)
visor = (centers[:, 1] > 1.763) & (centers[:, 1] < 1.847) & (abs(centers[:, 0]) < .095) & (centers[:, 2] > .092) & (facing[:, 2] > .40)
mask = Image.new("L", original.size)
draw = ImageDraw.Draw(mask)
for face in faces[visor]:
    draw.polygon([tuple(p * (original.width - 1, original.height - 1)) for p in uv[face]], fill=255)
mask = mask.filter(ImageFilter.MaxFilter(5))
emission = np.zeros_like(rgb)
emission[trim] = (5, 44, 60)
mask_pixels = np.asarray(mask) > 0
emission[mask_pixels] = (30, 201, 232)
surface[mask_pixels] = (20, 138, 175)
out = root / "assets/raven"
out.mkdir(exist_ok=True)
Image.fromarray(surface.astype("uint8")).save(out / "obsidian_albedo.jpg", quality=92, optimize=True)
Image.fromarray(emission.astype("uint8")).resize((1024, 1024), Image.Resampling.LANCZOS).save(out / "visor_emission.png", optimize=True)
print(f"{int(visor.sum())} visor triangles, {int(trim.sum())} painted trim pixels")
