"""Bake a continuous skin-repair mask into the dancer's glTF vertex colors."""

import argparse
import json
from pathlib import Path
import struct

import numpy as np


MATERIAL_NAME = "Gloria layered skin"


def attribute(document, binary, index):
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    dtype = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[accessor["componentType"]])
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
    offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", width * dtype.itemsize)
    value = np.ndarray((accessor["count"], width), dtype=dtype, buffer=binary, offset=offset,
                       strides=(stride, dtype.itemsize))
    return value.astype(np.float32) / np.iinfo(dtype).max if accessor.get("normalized") else value


def transition_mask(position, joints, weights, index_lists, offsets, repaired):
    # Match the two sides of material and UV splits, keeping separate limbs
    # distinct when the resting scan puts them at the same position.
    identity = np.column_stack((np.rint(position * 1_000_000), joints, np.rint(weights * 10_000))).astype(np.int32)
    _, points, merged = np.unique(identity, axis=0, return_index=True, return_inverse=True)
    coordinates = position[points]
    patch = np.zeros(len(points), dtype=bool)
    patch[merged[repaired]] = True

    triangles = np.concatenate([merged[indices + offset] for indices, offset in zip(index_lists, offsets)])
    edges = np.concatenate((triangles[:, (0, 1)], triangles[:, (1, 2)], triangles[:, (2, 0)]))
    edges.sort(axis=1)
    edges = np.unique(edges, axis=0)
    a, b = edges.T
    height = coordinates[:, 1] - coordinates[:, 1].min()
    width = np.interp(height, (.00, .18, .34, 1.05, 1.33), (.029, .030, .054, .063, .040))
    cost = np.linalg.norm(coordinates[b] - coordinates[a], axis=1) / ((width[a] + width[b]) * .5)
    distance = np.where(patch, 0., 1.)
    for _ in range(160):
        candidate = distance.copy()
        np.minimum.at(candidate, a, distance[b] + cost)
        np.minimum.at(candidate, b, distance[a] + cost)
        if np.array_equal(candidate, distance):
            break
        distance = candidate
    mask = 1 - distance * distance * (3 - 2 * distance)
    return mask[merged], merged


def add_attribute(document, binary, primitive, name, values, component_type, normalized=False):
    offset = len(binary)
    encoded = values.tobytes()
    binary.extend(encoded)
    buffer_views = document["bufferViews"]
    buffer_views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(encoded), "target": 34962})
    accessors = document["accessors"]
    accessors.append({"bufferView": len(buffer_views) - 1, "componentType": component_type,
                      "count": len(values), "type": f"VEC{values.shape[1]}"})
    if normalized:
        accessors[-1]["normalized"] = True
    primitive["attributes"][name] = len(accessors) - 1


def blend_skin_glb(path):
    with path.open("rb") as file:
        magic, version, _ = struct.unpack("<4sII", file.read(12))
        json_length, json_tag = struct.unpack("<I4s", file.read(8))
        document = json.loads(file.read(json_length))
        data_length, data_tag = struct.unpack("<I4s", file.read(8))
        if (magic, version, json_tag, data_tag) != (b"glTF", 2, b"JSON", b"BIN\x00"):
            raise ValueError("Gloria export must be a binary glTF")
        binary = bytearray(file.read(data_length))

    materials = document["materials"]
    original = next(i for i, material in enumerate(materials)
                    if "baseColorTexture" in material.get("pbrMetallicRoughness", {}))
    if materials[original]["name"] == MATERIAL_NAME:
        return
    patch = next(i for i, material in enumerate(materials) if "skin repairs" in material["name"])
    primitives = [primitive for mesh in document["meshes"] for primitive in mesh["primitives"]]
    vertices = {name: np.concatenate([attribute(document, binary, part["attributes"][name]) for part in primitives])
                for name in ("POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0")}
    sizes = [document["accessors"][part["attributes"]["POSITION"]]["count"] for part in primitives]
    offsets = np.cumsum([0, *sizes[:-1]])
    repaired = np.repeat([part["material"] == patch for part in primitives], sizes)
    triangles = [attribute(document, binary, part["indices"]).reshape(-1, 3) for part in primitives]
    position = vertices["POSITION"]
    mask, merged = transition_mask(position, vertices["JOINTS_0"], vertices["WEIGHTS_0"], triangles, offsets, repaired)
    height = position[:, 1] - position[:, 1].min()
    levels = (.00, .21, .64, 1.07, 1.16, 1.34)
    palette = ((.218, .115, .072), (.22, .116, .073), (.19, .104, .068),
               (.181, .101, .064), (.22, .121, .075), (.32, .183, .122))
    tone = np.stack([np.interp(height, levels, channel) for channel in zip(*palette)], axis=1)
    colors = np.rint(np.column_stack((tone, mask)) * 65535).astype("<u2")
    normals = vertices["NORMAL"].copy()
    shared = (mask > 0) & (np.bincount(merged)[merged] > 1)
    if shared.any():
        means = np.stack([np.bincount(merged, component) for component in normals.T], axis=1)[merged[shared]]
        length = np.linalg.norm(means, axis=1, keepdims=True)
        averaged = np.divide(means, length, out=normals[shared].copy(), where=length > 1e-8)
        weight = mask[shared, None]
        mixed = normals[shared] * (1 - weight) + averaged * weight
        normals[shared] = mixed / np.maximum(np.linalg.norm(mixed, axis=1, keepdims=True), 1e-8)
    # Release the index accessors' buffer views before extending the bytearray.
    del triangles
    for part, offset, count in zip(primitives, offsets, sizes):
        segment = slice(offset, offset + count)
        add_attribute(document, binary, part, "COLOR_0", colors[segment], 5123, normalized=True)
        add_attribute(document, binary, part, "NORMAL", normals[segment].astype("<f4"), 5126)
        part["material"] = original
    materials[original]["name"] = MATERIAL_NAME
    materials[original]["doubleSided"] = True
    document["buffers"][0]["byteLength"] = len(binary)
    encoded = json.dumps(document, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    staged = path.with_suffix(".blend-mask.glb")
    with staged.open("wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(binary)))
        file.write(struct.pack("<I4s", len(encoded), b"JSON"))
        file.write(encoded)
        file.write(struct.pack("<I4s", len(binary), b"BIN\x00"))
        file.write(binary)
    staged.replace(path)
    print(f"Continuous skin: {int(repaired.sum())} repaired and {int(((mask > 0) & (mask < 1)).sum())} transition vertices")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("glb", type=Path)
    blend_skin_glb(parser.parse_args().glb)
