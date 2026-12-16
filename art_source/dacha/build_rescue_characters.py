"""Fit the clothed rescue NPCs to MakeHuman CC0 geometry and export skinned GLBs."""

import argparse
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter


UPPER_BONES = ("root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "head")
BONES = UPPER_BONES + tuple(
    f"{part}.{side}"
    for side in ("L", "R")
    for part in ("upperarm01", "lowerarm01", "wrist", "upperleg01", "lowerleg01", "foot")
)


class Mesh:
    def __init__(self, path):
        vertices, uv, faces = [], [], []
        group = ""
        for line in path.read_text(encoding="utf-8").splitlines():
            tokens = line.split()
            if not tokens:
                continue
            kind, *args = tokens
            if kind == "v":
                vertices.append(list(map(float, args[:3])))
            elif kind == "vt":
                uv.append([float(args[0]), 1.0 - float(args[1])])
            elif kind == "g":
                group = args[0]
            elif kind == "f":
                face = [tuple(int(i) - 1 for i in item.split("/")[:2]) for item in args]
                faces.extend((group, (face[0], face[i], face[i + 1])) for i in range(1, len(face) - 1))
        self.vertices = np.array(vertices)
        self.uv = np.array(uv)
        self.faces = faces


class Proxy:
    def __init__(self, folder):
        self.mesh = Mesh(next(folder.glob("*.obj")))
        self.hidden = set()
        references, weights, offsets = [], [], []
        scale = np.zeros((3, 3))
        section = ""
        for line in next(folder.glob("*.mhclo")).read_text(encoding="utf-8").splitlines():
            tokens = line.partition("#")[0].split()
            if not tokens:
                continue
            if tokens[0] in ("x_scale", "y_scale", "z_scale"):
                axis = "xyz".index(tokens[0][0])
                scale[axis] = list(map(float, tokens[1:4]))
            elif tokens[0] in ("verts", "delete_verts"):
                section = tokens[0]
            elif section == "verts" and tokens[0].isdigit():
                if len(tokens) == 1:
                    references.append([int(tokens[0])] * 3)
                    weights.append([1.0, 0.0, 0.0])
                    offsets.append([0.0, 0.0, 0.0])
                else:
                    references.append(list(map(int, tokens[:3])))
                    weights.append(list(map(float, tokens[3:6])))
                    offsets.append(list(map(float, tokens[6:9])))
            elif section == "delete_verts" and tokens[0].isdigit():
                i = 0
                while i < len(tokens):
                    if i + 2 < len(tokens) and tokens[i + 1] == "-":
                        self.hidden.update(range(int(tokens[i]), int(tokens[i + 2]) + 1))
                        i += 3
                    else:
                        self.hidden.add(int(tokens[i]))
                        i += 1
        self.references = np.array(references)
        self.weights = np.array(weights)
        self.offsets = np.array(offsets)
        self.scale = scale
        if len(references) != len(self.mesh.vertices):
            raise ValueError(f"{folder.name}: mismatch between proxy and mesh")

    def fit(self, vertices, weights):
        scale = np.ones(3)
        for axis, (a, b, distance) in enumerate(self.scale):
            if distance:
                scale[axis] = abs(vertices[int(a), axis] - vertices[int(b), axis]) / distance
        points = np.sum(vertices[self.references] * self.weights[:, :, None], axis=1) + self.offsets * scale
        skin = np.sum(weights[self.references] * self.weights[:, :, None], axis=1).clip(0, 1)
        return points, skin


class Glb:
    def __init__(self):
        self.doc = {"asset": {"version": "2.0", "generator": "Dacha rescue characters"},
                    "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [],
                    "bufferViews": [], "accessors": [], "buffers": [],
                    "materials": [], "textures": [], "images": [], "skins": [], "meshes": []}
        self.data = bytearray()

    def add(self, section, obj):
        values = self.doc[section]
        values.append(obj)
        return len(values) - 1

    def view(self, data, target=None):
        offset = len(self.data)
        self.data.extend(data)
        self.data.extend(b"\0" * ((-len(self.data)) % 4))
        view = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        return self.add("bufferViews", view)

    def accessor(self, data, kind, component, dtype, target=None, bounds=False):
        data = np.asarray(data, dtype=dtype)
        result = {"bufferView": self.view(data.tobytes(), target),
                  "componentType": component, "count": len(data), "type": kind}
        if bounds:
            result.update(min=data.min(axis=0).tolist(), max=data.max(axis=0).tolist())
        return self.add("accessors", result)

    def texture(self, image):
        encoded = io.BytesIO()
        alpha = image.mode == "RGBA"
        image.save(encoded, format="PNG" if alpha else "JPEG", quality=89, optimize=True)
        index = self.add("images", {"bufferView": self.view(encoded.getvalue()),
                                    "mimeType": "image/png" if alpha else "image/jpeg"})
        return self.add("textures", {"source": index})

    def material(self, name, image, roughness=0.82, normal=None, mask=False):
        material = {"name": name, "pbrMetallicRoughness": {
            "baseColorTexture": {"index": self.texture(image)}, "metallicFactor": 0.0,
            "roughnessFactor": roughness}}
        if normal is not None:
            material["normalTexture"] = {"index": self.texture(normal), "scale": 0.46}
        if mask:
            material.update(alphaMode="MASK", alphaCutoff=0.46, doubleSided=True)
        return self.add("materials", material)

    def primitive(self, mesh, coords, raw_weights, material, faces=None):
        if faces is None:
            faces = [face for _, face in mesh.faces]
        xyz = np.array([[corner[0] for corner in face] for face in faces])
        points = coords[xyz]
        normals = np.zeros_like(coords)
        directions = np.cross(points[:, 1] - points[:, 0], points[:, 2] - points[:, 0])
        for side in range(3):
            np.add.at(normals, xyz[:, side], directions)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-10)
        entries = {}
        indices = []
        for face in faces:
            indices.extend(entries.setdefault(vertex, len(entries)) for vertex in face)
        vs, us = np.array(list(entries)).T
        active = raw_weights[vs]
        joint = np.argsort(-active, axis=1)[:, :4]
        weight = np.take_along_axis(active, joint, axis=1)
        weight[weight.sum(axis=1) < 1e-10, 0] = 1.0
        weight /= weight.sum(axis=1, keepdims=True)
        return {"material": material, "indices": self.accessor(indices, "SCALAR", 5125, "<u4", 34963),
                "attributes": {
                    "POSITION": self.accessor(coords[vs], "VEC3", 5126, "<f4", 34962, True),
                    "NORMAL": self.accessor(normals[vs], "VEC3", 5126, "<f4", 34962),
                    "TEXCOORD_0": self.accessor(mesh.uv[us], "VEC2", 5126, "<f4", 34962),
                    "JOINTS_0": self.accessor(joint, "VEC4", 5123, "<u2", 34962),
                    "WEIGHTS_0": self.accessor(weight, "VEC4", 5126, "<f4", 34962),
                }}

    def save(self, path):
        self.doc["buffers"] = [{"byteLength": len(self.data)}]
        specification = json.dumps(self.doc, separators=(",", ":"), ensure_ascii=True).encode("ascii")
        specification += b" " * ((-len(specification)) % 4)
        length = 28 + len(specification) + len(self.data)
        path.write_bytes(struct.pack("<4sII", b"glTF", 2, length)
                         + struct.pack("<I4s", len(specification), b"JSON") + specification
                         + struct.pack("<I4s", len(self.data), b"BIN\0") + self.data)


def image_at(path, edge, alpha=False):
    with Image.open(path) as source:
        image = source.convert("RGBA" if alpha else "RGB")
    image.thumbnail((edge, edge), Image.Resampling.LANCZOS)
    return image


def dress_texture(path, girl):
    """Keep MakeHuman's seams and folds, replace the logo and paint wear/repairs."""
    image = image_at(path, 1024)
    width, height = image.size
    ratio = width / 250
    original = np.asarray(image).astype(float)
    luma = original @ np.array([0.2126, 0.7152, 0.0722])
    y = np.arange(height)[:, None] / ratio
    rng = np.random.default_rng(42 if girl else 98)
    weather = Image.fromarray(rng.integers(30, 230, (23, 23), dtype=np.uint8))
    weather = np.asarray(weather.resize(image.size, Image.Resampling.BICUBIC)).astype(float) / 255.0
    tint = np.array([1.20, 1.01, 0.77] if girl else [0.82, 0.97, 0.97])
    shirt = (luma * 0.89 + 24)[:, :, None] * tint
    trousers = luma[:, :, None] * np.array([1.04, 0.94, 0.81])
    cloth = np.where((y < (110 if girl else 105))[:, :, None], shirt, trousers)
    cloth *= (0.78 + weather * 0.39)[:, :, None]
    cloth += rng.normal(0.0, 1.7, luma.shape)[:, :, None]
    image = Image.fromarray(np.uint8(cloth.clip(0, 255)))
    logo = (196, 56, 23, 22) if girl else (140, 42, 18, 19)
    cx, cy, rx, ry = [round(v * ratio) for v in logo]
    clean = image.crop((cx - rx, cy + ry + 2, cx + rx, cy + ry + 10)).resize((2 * rx, 2 * ry))
    mask = Image.new("L", clean.size)
    ImageDraw.Draw(mask).ellipse((1, 1, 2 * rx - 1, 2 * ry - 1), fill=255)
    image.paste(clean, (cx - rx, cy - ry), mask.filter(ImageFilter.GaussianBlur(2.3 * ratio)))
    paint = ImageDraw.Draw(image)
    repairs = [(210, 77, 19, 13), (47, 166, 16, 20), (162, 193, 13, 14)] if girl else [
        (145, 75, 22, 16), (173, 172, 14, 17), (56, 199, 14, 17)]
    for x, py, w, h in repairs:
        x, py, w, h = [round(v * ratio) for v in (x, py, w, h)]
        corners = [(x-w//2, py-h//2+2), (x+w//2-2, py-h//2), (x+w//2, py+h//2),
                   (x-w//2+3, py+h//2-3)]
        paint.polygon(corners, fill=(96, 83, 64) if girl else (96, 93, 79), outline=(55, 48, 37))
        for a, b in zip(corners, corners[1:] + corners[:1]):
            for f in np.linspace(0.14, 0.84, 6):
                sx = round(a[0] * (1-f) + b[0] * f)
                sy = round(a[1] * (1-f) + b[1] * f)
                paint.line((sx-2, sy-2, sx+2, sy+2), fill=(154, 138, 106), width=2)
    return image


def skin_texture(path, mesh, faces):
    image = image_at(path, 1024)
    border = Image.new("L", image.size)
    paint = ImageDraw.Draw(border)
    for face in faces:
        paint.polygon([tuple(mesh.uv[uv] * np.array(image.size)) for _, uv in face], fill=255)
    mask = border.filter(ImageFilter.MaxFilter(13))
    backing = Image.new("RGB", image.size, (157, 111, 85))
    image = ImageChops.multiply(image, Image.new("RGB", image.size, (242, 238, 230)))
    return Image.composite(image, backing, mask)


def underlying_weights(root, skeleton, count):
    def ancestor(bone):
        while bone not in BONES and bone:
            bone = skeleton["bones"][bone]["parent"]
        return bone

    dense = np.zeros((count, len(BONES)))
    for name, entries in json.loads((root / "default_weights.mhw").read_text())["weights"].items():
        host = ancestor(name)
        if host is not None:
            values = np.asarray(entries)
            dense[values[:, 0].astype(int), BONES.index(host)] += values[:, 1]
    return dense, ancestor


def fit_character(root, output, girl):
    gender = "female" if girl else "male"
    base = Mesh(root / "base.obj")
    vertices = base.vertices.copy()
    young_share = 0.13 if girl else 0.22
    for age, influence in [("child", 1.0 - young_share), ("young", young_share)]:
        for line in (root / f"caucasian-{gender}-{age}.target").read_text().splitlines():
            tokens = line.split()
            if len(tokens) == 4 and tokens[0].isdigit():
                vertices[int(tokens[0])] += np.array(list(map(float, tokens[1:]))) * influence

    system = root / "system"
    clothes_id = "female_casualsuit01" if girl else "male_casualsuit02"
    hair_id = "bob01" if girl else "short01"
    outfit = Proxy(system / "clothes" / clothes_id)
    shoes = Proxy(system / "clothes" / "shoes03")
    bone_data = json.loads((root / "default.mhskel").read_text())
    base_weights, ancestor = underlying_weights(root, bone_data, len(vertices))
    boots, boot_weights = shoes.fit(vertices, base_weights)
    body = [face for group, face in base.faces if group == "body"]
    top = max(vertices[index, 1] for face in body for index, _ in face)
    bottom = boots[:, 1].min()
    scale = (1.24 if girl else 1.34) / (top - bottom)
    center = np.array([0, bottom, 0])

    def scene(points):
        return (points - center) * scale

    used = []
    for face in body:
        ids = [i for i, _ in face]
        p = vertices[ids]
        safe_skin = p[:, 1] > 1.59
        safe_skin |= (np.abs(p[:, 0]) > 1.87) & (p[:, 1] > -2.35)
        if np.all(safe_skin) and not all(index in outfit.hidden or index in shoes.hidden for index in ids):
            used.append(face)

    glb = Glb()
    root_node = glb.add("nodes", {"name": "AnyaModel" if girl else "MishaModel", "children": [1, len(BONES)+1]})
    assert root_node == 0
    positions = {}
    for name in BONES:
        data = bone_data["bones"][name]
        positions[name] = scene(vertices[bone_data["joints"][data["head"]]].mean(axis=0))
    for name in BONES:
        data = bone_data["bones"][name]
        parent = ancestor(data["parent"])
        translation = positions[name] - positions.get(parent, np.zeros(3))
        glb.add("nodes", {"name": name.replace(".", "_"), "translation": translation.tolist()})
        if parent:
            glb.doc["nodes"][BONES.index(parent)+1].setdefault("children", []).append(BONES.index(name)+1)
    inv = np.repeat(np.eye(4)[None, :, :], len(BONES), axis=0)
    inv[:, 3, :3] = [-positions[n] for n in BONES]
    glb.add("skins", {"joints": list(range(1, len(BONES)+1)), "skeleton": 1,
                      "inverseBindMatrices": glb.accessor(inv.reshape((-1, 16)), "MAT4", 5126, "<f4")})
    glb.add("nodes", {"name": "ClothedCharacter", "mesh": 0, "skin": 0})

    primitives = []
    skin = skin_texture(system / "skins" / f"young_caucasian_{gender}" /
                        f"young_lightskinned_{gender}_diffuse.png", base, used)
    primitives.append(glb.primitive(base, scene(vertices), base_weights,
                                    glb.material("Skin", skin, 0.72), used))
    dress = system / "clothes" / clothes_id
    material = glb.material("Worn clothes", dress_texture(dress / f"{clothes_id}_diffuse.png", girl),
                            normal=image_at(dress / f"{clothes_id}_normal.png", 512))
    points, weights = outfit.fit(vertices, base_weights)
    primitives.append(glb.primitive(outfit.mesh, scene(points), weights, material))
    primitives.append(glb.primitive(shoes.mesh, scene(boots), boot_weights,
                                    glb.material("Boots", image_at(system / "clothes/shoes03/shoes03_diffuse.png", 256))))
    for folder, texture, mask in [
        (f"hair/{hair_id}", f"hair/{hair_id}/{hair_id}_diffuse.png", True),
        ("eyebrows/eyebrow001", "eyebrows/eyebrow001/eyebrow001.png", True),
        ("eyelashes/eyelashes01", "eyelashes/eyelashes01/eyelashes01.png", True),
        ("eyes/low-poly", f"eyes/materials/{'brownlight' if girl else 'brown'}_eye.png", False),
    ]:
        proxy = Proxy(system / folder)
        points, weights = proxy.fit(vertices, base_weights)
        if girl and folder.startswith("hair/"):
            eye_height = vertices[bone_data["joints"]["eye.L____head"], 1].mean()
            front = ((points[:, 2] - 0.65) / 0.57).clip(0, 1)
            fringe = ((eye_height + 0.35 - points[:, 1]) / 0.70).clip(0, 1)
            fringe *= ((points[:, 1] - eye_height + 0.52) / 0.25).clip(0, 1) * front
            points[:, 1] += fringe * 0.45
            points[:, 0] += np.sign(points[:, 0]) * fringe * 0.18
        weights[:] = 0
        weights[:, BONES.index("head")] = 1
        material = glb.material(folder.split("/")[0].title(), image_at(system / texture, 640 if "hair" in folder else 256, mask),
                                roughness=0.8 if mask else 0.32, mask=mask)
        primitives.append(glb.primitive(proxy.mesh, scene(points), weights, material))
    glb.add("meshes", {"primitives": primitives})
    name = "anya" if girl else "misha"
    glb.save(output / f"{name}.glb")
    tris = sum(glb.doc["accessors"][p["indices"]]["count"] // 3 for p in primitives)
    print(f"{name}: {tris} triangles, {len(BONES)} bones")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for girl in (True, False):
        fit_character(args.sources, args.output, girl)


if __name__ == "__main__":
    main()
