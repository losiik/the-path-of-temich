"""Finish the rebuilt skin surfaces without sampling unrelated texture charts."""

import argparse
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from rebind_gloria import arm_boundary, coordinates, leg_boundary, mesh_uv


COLOR_ATTRIBUTE = "Gloria skin color"
NORMAL_REGION = "Gloria skin finish"
SKIN_MATERIAL = "Gloria · skin repairs"


def unit(vectors):
    return vectors / np.maximum(np.linalg.norm(vectors, axis=-1, keepdims=True), 1e-10)


def xyz(values):
    result = np.empty(3 * len(values), dtype=np.float32)
    values.foreach_get("vector", result)
    return result.reshape(-1, 3)


def surface_faces(mesh, position, loops, owners, tags):
    x, y, z = position.T
    arms = (z > .628) & (z < 1.164)
    left = arms & (abs(x - arm_boundary(y, z, "L")) < .00009)
    right = arms & (abs(-x - arm_boundary(y, z, "R")) < .00009)
    feet = (z < .173) & (abs(leg_boundary(x, y, z)) < .00009)
    sizes = np.bincount(owners)
    for near in (left, right, feet):
        tags |= np.bincount(owners, near[loops], minlength=len(tags)) == sizes

    # Include the imported shading defects around the attachment of the arms.
    normals = xyz(mesh.corner_normals)
    polygon_normals = xyz(mesh.polygon_normals)
    shoulder = (z > 1.10) & (z < 1.335) & (abs(x) > .10) & (y < .089)
    backwards = shoulder[loops] & (np.einsum("ij,ij->i", normals, polygon_normals[owners]) < .12)
    tags |= np.bincount(owners, backwards, minlength=len(tags)) > 0
    return tags


def fair_surface(mesh, position, marked, core):
    edges = np.empty(2 * len(mesh.edges), dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    edges = edges[marked[edges].any(axis=1)]
    used = np.unique(edges)
    a, b = np.searchsorted(used, edges).T
    rest = position[used]
    moved = rest.copy()
    length = np.linalg.norm(rest[a] - rest[b], axis=1)
    conductance = 1 / np.maximum(length, .001)
    degree = (np.bincount(a, conductance, minlength=len(used))
              + np.bincount(b, conductance, minlength=len(used)))
    strength = np.where(core[used], .52, .23) * marked[used]
    limit = np.where(core[used], .008, .003)
    for _ in range(18):
        average = np.stack([
            np.bincount(a, moved[b, axis] * conductance, minlength=len(used))
            + np.bincount(b, moved[a, axis] * conductance, minlength=len(used))
            for axis in range(3)
        ], axis=1) / degree[:, None]
        offset = moved + (average - moved) * strength[:, None] - rest
        radius = np.linalg.norm(offset, axis=1)
        moved = rest + offset * np.minimum(1, limit / np.maximum(radius, 1e-8))[:, None]
    position[used] = moved
    mesh.vertices.foreach_set("co", position.reshape(-1))
    mesh.update()


def bare_skin_material():
    material = bpy.data.materials.new(SKIN_MATERIAL)
    material.use_nodes = True
    material.use_backface_culling = False
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .58
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = COLOR_ATTRIBUTE
    material.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    return material


def skin_tone(position, sampled):
    # Keep diffuse skin tones consistent across a repair. Large highlights and
    # dark atlas edges are baked into the scan and must not extend onto it.
    height = position[:, 2]
    levels = (.00, .21, .64, 1.07, 1.16, 1.34)
    palette = np.array(((.218, .115, .072), (.22, .116, .073), (.19, .104, .068),
                        (.181, .101, .064), (.22, .121, .075), (.32, .183, .122)))
    tone = np.stack([np.interp(height, levels, channel) for channel in palette.T], axis=1)
    detail = np.clip(sampled - tone, (-.075, -.045, -.032), (.075, .045, .032))
    return tone + .26 * detail


def bare_skin_colors(mesh, position, loops, owners, bare):
    original = mesh.materials[0]
    shader = next(node for node in original.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    image = shader.inputs["Base Color"].links[0].from_node.image
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    to_finish = np.zeros(len(position), dtype=bool)
    to_finish[loops[bare[owners]]] = True
    anchor_loops = np.flatnonzero(to_finish[loops] & ~bare[owners])
    uv = mesh_uv(mesh)[anchor_loops]
    ix = np.clip(np.floor(uv[:, 0] * width).astype(int), 0, width - 1)
    iy = np.clip(np.floor(uv[:, 1] * height).astype(int), 0, height - 1)
    colors = pixels[iy, ix, :3]
    # Use the surrounding live skin tones, skipping dark gaps in the scan atlas.
    valid = (colors[:, 0] > .20) & (colors[:, 0] > colors[:, 2] * 1.12)
    anchor_ids = loops[anchor_loops[valid]]
    colors = colors[valid]
    anchors, inverse = np.unique(anchor_ids, return_inverse=True)
    if not len(anchors):
        raise RuntimeError("No nearby skin colors found for Gloria's seams")
    hits = np.bincount(inverse)
    anchor_colors = np.stack([np.bincount(inverse, component) / hits for component in colors.T], axis=1)
    tree = KDTree(len(anchors))
    for index, vertex in enumerate(anchors):
        tree.insert(Vector(position[vertex]), index)
    tree.balance()
    rgba = np.ones((len(position), 4), dtype=np.float32)
    boundary = np.zeros(len(position), dtype=bool)
    boundary[anchors] = True
    rgba[anchors, :3] = anchor_colors
    for vertex in np.flatnonzero(to_finish & ~boundary):
        hits = tree.find_n(Vector(position[vertex]), 12)
        indexes = [index for _, index, _ in hits]
        colors = anchor_colors[indexes]
        rgba[vertex, :3] = np.median(colors, axis=0)
    rgb = rgba[:, :3]
    rgb[:] = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)
    rgb[to_finish] = skin_tone(position[to_finish], rgb[to_finish])
    layer = mesh.color_attributes.new(name=COLOR_ATTRIBUTE, type="FLOAT_COLOR", domain="POINT")
    layer.data.foreach_set("color", rgba.reshape(-1))
    mesh.materials.append(bare_skin_material())
    indices = np.zeros(len(mesh.polygons), dtype=np.int32)
    mesh.polygons.foreach_get("material_index", indices)
    indices[bare] = len(mesh.materials) - 1
    mesh.polygons.foreach_set("material_index", indices)


def finish_skin_normals(mesh):
    region = mesh.attributes.get(NORMAL_REGION)
    if region is None:
        return
    marked = np.empty(len(mesh.vertices), dtype=bool)
    region.data.foreach_get("value", marked)
    loops = np.empty(len(mesh.loops), dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", loops)
    sizes = np.empty(len(mesh.polygons), dtype=np.int32)
    mesh.polygons.foreach_get("loop_total", sizes)
    owners = np.repeat(np.arange(len(sizes)), sizes)
    corner = xyz(mesh.corner_normals)
    vertex_normals = xyz(mesh.vertex_normals)
    polygon_normals = xyz(mesh.polygon_normals)
    changing = np.flatnonzero(marked[loops])
    smooth = vertex_normals[loops[changing]]
    geometric = polygon_normals[owners[changing]]
    facing = np.einsum("ij,ij->i", smooth, geometric)
    corner[changing] = unit(smooth + np.maximum(0, .23 - facing)[:, None] * geometric)
    mesh.normals_split_custom_set(corner)
    mesh.update()


def finish_gloria_skin(model):
    mesh = model.data
    if mesh.materials.get(SKIN_MATERIAL):
        return
    position = coordinates(mesh.vertices)
    loops = np.empty(len(mesh.loops), dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", loops)
    sizes = np.empty(len(mesh.polygons), dtype=np.int32)
    mesh.polygons.foreach_get("loop_total", sizes)
    owners = np.repeat(np.arange(len(sizes)), sizes)
    tags = np.empty(len(sizes), dtype=np.int32)
    mesh.attributes["Gloria reconstructed surface"].data.foreach_get("value", tags)
    bare = surface_faces(mesh, position, loops, owners, tags > 0)
    core = np.zeros(len(position), dtype=bool)
    core[loops[bare[owners]]] = True
    marked = core.copy()
    for _ in range(2):
        bare |= np.bincount(owners, marked[loops], minlength=len(sizes)) > 0
        marked[loops[bare[owners]]] = True
    fair_surface(mesh, position, marked, core)
    bare_skin_colors(mesh, position, loops, owners, bare)
    normals = mesh.attributes.new(NORMAL_REGION, "BOOLEAN", "POINT")
    normals.data.foreach_set("value", marked)
    finish_skin_normals(mesh)
    print(f"Plain skin material on {int(bare.sum())} repaired and neighboring faces", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    scene = bpy.context.scene
    group = next(group for group in scene.collection.children if group.name.startswith("12"))
    model = next(obj for obj in group.objects if obj.type == "MESH")
    finish_gloria_skin(model)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output), compress=True)
