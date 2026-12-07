"""Export both finished corridors and the entryway from the Blender scene."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "los_room"))
from export_godot import color_socket, principled, texture_bake


SCENE_NAME = "Прихожая и два коридора"
MIRROR = "EntryMirror"
DOG = "DogKeyHolder"


def batch_name(collection, source):
    if source.name.startswith("Высокое зеркало над комодом"):
        return MIRROR
    if source.name.startswith("Ключница · силуэт собаки"):
        return DOG
    return f"Corridors{collection.name[:2]}"


def bake_procedural_colors(scene, materials):
    bake_scene = bpy.data.scenes.new("Corridor material bake")
    bpy.context.window.scene = bake_scene
    bake_scene.render.engine = "CYCLES"
    bake_scene.cycles.samples = 1
    projections = {}
    for material in sorted(materials, key=lambda mat: mat.name):
        shader = principled(material)
        color_input = shader.inputs["Base Color"]
        if not color_input.is_linked or color_input.links[0].from_node.type != "VALTORGB":
            continue
        vertical = material.name in {"vertical_wood", "entrance_oak", "closet"}
        flat = not vertical
        size = (.80, .35) if flat else (.35, .80)
        resolution = (448, 256) if flat else (256, 448)
        image = texture_bake(bake_scene, material, (*size, "XY" if flat else "XZ"),
                             resolution, f"Hallway {material.name}", color_socket, "sRGB")
        image_node = material.node_tree.nodes.new("ShaderNodeTexImage")
        image_node.image = image
        material.node_tree.links.new(image_node.outputs["Color"], color_input)
        projections[material] = (size, vertical)

    for material in materials:
        shader = principled(material)
        for link in list(shader.inputs["Normal"].links):
            material.node_tree.links.remove(link)

    bpy.context.window.scene = scene
    bpy.data.scenes.remove(bake_scene)
    return projections


def project_grain(mesh, projection):
    (width, height), vertical = projection
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        x, y, z = map(abs, polygon.normal)
        axes = (0, 1) if z >= max(x, y) else (1 if x > y else 0, 2)
        if not vertical and axes[0] == 1:
            axes = axes[::-1]
        for index in polygon.loop_indices:
            point = mesh.vertices[mesh.loops[index].vertex_index].co
            layer.data[index].uv = (point[axes[0]] / width + .5, point[axes[1]] / height + .5)


def export_corridors(path):
    scene = bpy.data.scenes[SCENE_NAME]
    bpy.context.window.scene = scene
    collections = [coll for coll in scene.collection.children if coll.name[:2].isdigit()]
    sources = [(coll, obj) for coll in collections for obj in coll.objects
               if obj.type in {"MESH", "CURVE"}]
    materials = {slot.material for _, obj in sources for slot in obj.material_slots if slot.material}
    projections = bake_procedural_colors(scene, materials)
    graph = bpy.context.evaluated_depsgraph_get()
    output = bpy.data.collections.new("Corridors geometry for Godot")
    scene.collection.children.link(output)
    batches = defaultdict(list)
    for collection, source in sources:
        mesh = bpy.data.meshes.new_from_object(source.evaluated_get(graph), depsgraph=graph,
                                               preserve_all_data_layers=True)
        if mesh.materials and mesh.materials[0] in projections:
            project_grain(mesh, projections[mesh.materials[0]])
        mesh.transform(source.matrix_world)
        part = bpy.data.objects.new("Corridor export part", mesh)
        output.objects.link(part)
        batches[batch_name(collection, source)].append(part)

    if not {MIRROR, DOG}.issubset(batches):
        raise RuntimeError("The entryway is missing the mirror or the dog-shaped key holder.")
    joined = []
    for name, parts in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        main = parts[0]
        bpy.context.view_layer.objects.active = main
        if len(parts) > 1:
            bpy.ops.object.join()
        main.name = name
        if name == MIRROR:
            main.data.materials[0].name = "Entry silvered mirror"
        joined.append(main)

    for part in joined:
        part.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_corridors(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
