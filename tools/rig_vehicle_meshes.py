"""Build runtime wheel pivots from the original Mint CC0 vehicle meshes."""

import copy
import json
from pathlib import Path
from os.path import relpath
import struct

ROOT = Path(__file__).resolve().parents[1]
# Source axes: +Z forward, Y up. Values are wheel centers, widths and
# Y/Z extents of the tread and hub, before game-space scaling.
BIKE = [
    ("Front", (0., -.182, .681), .205, .279, .275),
    ("Rear", (0., -.177, -.680), .205, .268, .282),
]
SUV = [
    (name, (x, -.342, z), .136, .202, .201)
    for name, x, z in [
        ("FrontLeft", .394, .570), ("FrontRight", -.394, .570),
        ("RearLeft", .394, -.565), ("RearRight", -.394, -.565),
    ]
]


def build(source, output, wheels):
    data = source.read_bytes()
    json_size = struct.unpack_from("<I", data, 12)[0]
    original = json.loads(data[20:20 + json_size])
    binary = memoryview(data)[28 + json_size:]
    document = copy.deepcopy(original)
    document.update(accessors=[], bufferViews=[], meshes=[], nodes=[], scenes=[{"nodes": []}])
    packed = bytearray()

    def append_view(payload, target=None):
        packed.extend(b"\0" * (-len(packed) % 4))
        view = {"buffer": 0, "byteOffset": len(packed), "byteLength": len(payload)}
        if target:
            view["target"] = target
        packed.extend(payload)
        document["bufferViews"].append(view)
        return len(document["bufferViews"]) - 1

    def read_accessor(index, fmt):
        a = original["accessors"][index]
        v = original["bufferViews"][a["bufferView"]]
        start = v["byteOffset"] + a.get("byteOffset", 0)
        return list(struct.iter_unpack(fmt, binary[start:start + a["count"] * struct.calcsize(fmt)]))

    primitive = original["meshes"][0]["primitives"][0]
    formats = {"POSITION": "<3f", "NORMAL": "<3f", "TEXCOORD_0": "<2f"}
    channels = {name: read_accessor(primitive["attributes"][name], fmt) for name, fmt in formats.items()}
    vertices = channels["POSITION"]
    indices = [value for (value,) in read_accessor(primitive["indices"], "<I")]
    parts = [[] for _ in range(len(wheels) + 1)]
    for start in range(0, len(indices), 3):
        face = indices[start:start + 3]
        x, y, z = (sum(axis) / 3. for axis in zip(*(vertices[i] for i in face)))
        part = 0
        for index, (_, (cx, cy, cz), width, ry, rz) in enumerate(wheels, 1):
            if abs(x - cx) <= width and ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 <= 1.07:
                part = index
                break
        parts[part].extend(face)

    def append_accessor(payload, count, kind, component, target, **bounds):
        view = append_view(payload, target)
        document["accessors"].append(dict(bufferView=view, count=count, type=kind,
                                          componentType=component, **bounds))
        return len(document["accessors"]) - 1

    for index, part in enumerate(parts):
        name, center = ("Chassis", (0., 0., 0.)) if index == 0 else wheels[index - 1][:2]
        assert len(part) >= 150, name
        selected = sorted(set(part))
        mapping = {old: new for new, old in enumerate(selected)}
        attributes = {}
        for channel, fmt in formats.items():
            values = [channels[channel][vertex] for vertex in selected]
            extrema = {}
            if channel == "POSITION":
                values = [tuple(value - offset for value, offset in zip(point, center)) for point in values]
                extrema = {"min": [min(axis) for axis in zip(*values)],
                           "max": [max(axis) for axis in zip(*values)]}
            attributes[channel] = append_accessor(
                b"".join(struct.pack(fmt, *value) for value in values), len(values),
                "VEC2" if channel == "TEXCOORD_0" else "VEC3", 5126, 34962, **extrema)
        indexed = append_accessor(struct.pack(f"<{len(part)}H", *(mapping[i] for i in part)),
                                  len(part), "SCALAR", 5123, 34963)
        document["meshes"].append({"primitives": [dict(primitive, attributes=attributes, indices=indexed)]})
        document["scenes"][0]["nodes"].append(index)
        document["nodes"].append({"name": name, "translation": center, "mesh": index})
        print(output.name, name, len(part) // 3, "triangles")

    # Reuse the original imported material textures, including normal and ORM.
    for image in document["images"]:
        image.pop("bufferView")
        image.pop("mimeType")
        texture = source.with_name(f"{source.stem}_{image['name']}.jpg")
        assert texture.is_file(), texture
        image["uri"] = relpath(texture, output.parent)
    packed.extend(b"\0" * (-len(packed) % 4))
    document["buffers"] = [{"byteLength": len(packed)}]
    meta = json.dumps(document, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    output.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(meta) + len(packed), len(meta), b"JSON")
                       + meta + struct.pack("<I4s", len(packed), b"BIN\0") + packed)


if __name__ == "__main__":
    build(ROOT / "assets/districts/cyberpunk-motorcycle.glb", ROOT / "assets/vehicles/kestrel_rig.glb", BIKE)
    build(ROOT / "assets/vehicles/armored_suv.glb", ROOT / "assets/vehicles/bastion_rig.glb", SUV)
