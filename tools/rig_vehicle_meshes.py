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


# Half-spaces in the Mint SUV's source coordinates. Leave the pillars, beltline
# and roof in the original opaque PBR surface.
WINDOW_BAND = [(1, 1, .128), (1, -1, -.306)]
SUV_WINDOWS = [
    WINDOW_BAND + [(0, side, .270), (2, 1, low), (2, -1, -high)]
    for side in [-1, 1]
    for low, high in [(-.765, -.481), (-.445, -.181), (-.143, .174)]
]
SUV_WINDOWS += [
    WINDOW_BAND + [(2, 1, .184), (0, 1, -.265), (0, -1, -.265)],
    WINDOW_BAND + [(2, -1, .782), (0, 1, -.297), (0, -1, -.297)],
]


def divide_polygon(polygon, plane, channels):
    axis, sign, limit = plane
    inside, outside = [], []
    previous = polygon[-1]
    previous_distance = channels["POSITION"][previous][axis] * sign - limit
    for vertex in polygon:
        distance = channels["POSITION"][vertex][axis] * sign - limit
        if (distance >= 0.) != (previous_distance >= 0.):
            factor = previous_distance / (previous_distance - distance)
            cut = len(channels["POSITION"])
            for values in channels.values():
                values.append(tuple(a + (b - a) * factor for a, b in zip(values[previous], values[vertex])))
            inside.append(cut)
            outside.append(cut)
        (inside if distance >= 0. else outside).append(vertex)
        previous, previous_distance = vertex, distance
    return inside, outside


def remove_window(polygon, planes, channels):
    positions = channels["POSITION"]
    if any(all(positions[v][axis] * sign < limit for v in polygon) for axis, sign, limit in planes):
        return [polygon], []
    remainder = polygon
    body = []
    for plane in planes:
        remainder, outside = divide_polygon(remainder, plane, channels)
        if len(outside) >= 3:
            body.append(outside)
        if len(remainder) < 3:
            return [polygon], []
    return body, remainder


def triangulate(polygon):
    return [vertex for i in range(1, len(polygon)-1) for vertex in (polygon[0], polygon[i], polygon[i+1])]


def split_glazing(chassis, channels):
    body, glass = [], []
    for start in range(0, len(chassis), 3):
        opaque = [chassis[start:start+3]]
        for planes in SUV_WINDOWS:
            remaining = []
            for polygon in opaque:
                pieces, pane = remove_window(polygon, planes, channels)
                remaining.extend(pieces)
                glass.extend(triangulate(pane))
            opaque = remaining
        for polygon in opaque:
            body.extend(triangulate(polygon))
    return body, glass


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

    glazing = len(parts)
    if wheels is SUV:
        parts[0], windows = split_glazing(parts[0], channels)
        parts.append(windows)
        document["materials"].append({
            "name": "Bastion Safety Glass",
            "pbrMetallicRoughness": {"baseColorFactor": [.32, .52, .60, .23],
                                      "metallicFactor": .25, "roughnessFactor": .24},
            "alphaMode": "BLEND", "doubleSided": False,
        })

    def append_accessor(payload, count, kind, component, target, **bounds):
        view = append_view(payload, target)
        document["accessors"].append(dict(bufferView=view, count=count, type=kind,
                                          componentType=component, **bounds))
        return len(document["accessors"]) - 1

    for index, part in enumerate(parts):
        if index == glazing:
            name, center = "Glazing", (0., 0., 0.)
        else:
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
        material = len(document["materials"])-1 if index == glazing else primitive["material"]
        document["meshes"].append({"primitives": [dict(primitive, attributes=attributes, indices=indexed, material=material)]})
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
