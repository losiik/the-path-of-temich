"""Export the approved Blender kitchen as a compact glTF scene."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bpy
import numpy as np


def bake_window_tint():
    # glTF stores an image and a base color, so bake Blender's mix node into the image.
    material = bpy.data.materials["Dark window with photographs of atmospheric reflections"]
    nodes = material.node_tree.nodes
    texture = next(node for node in nodes if node.type == "TEX_IMAGE")
    tint = next(node for node in nodes if node.type == "MIX_RGB")
    surface = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    pixels = np.empty(len(texture.image.pixels), dtype=np.float32)
    texture.image.pixels.foreach_get(pixels)
    pixels.reshape(-1, 4)[:, :3] *= np.asarray(tint.inputs[2].default_value[:3])
    texture.image.pixels.foreach_set(pixels)
    texture.image.update()
    texture.image.pack()
    for channel in ("Base Color", "Emission Color"):
        material.node_tree.links.new(texture.outputs["Color"], surface.inputs[channel])


def export_kitchen(path):
    bake_window_tint()
    glass = bpy.data.materials["glass_prop"]
    glass.surface_render_method = "BLENDED"
    surface = next(node for node in glass.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    surface.inputs["Transmission Weight"].default_value = 0.0
    surface.inputs["Metallic"].default_value = 0.0
    surface.inputs["Alpha"].default_value = 0.28
    bpy.ops.object.select_all(action="DESELECT")
    depsgraph = bpy.context.evaluated_depsgraph_get()
    batches = defaultdict(list)
    export = bpy.data.collections.new("Kitchen geometry for Godot")
    bpy.context.scene.collection.children.link(export)

    for collection in bpy.context.scene.collection.children:
        # The numbered collections contain the approved kitchen geometry.
        if not (collection.name[:2].isdigit() and " · " in collection.name):
            continue
        for source in collection.objects:
            if source.type != "MESH":
                continue
            evaluated = source.evaluated_get(depsgraph)
            mesh = bpy.data.meshes.new_from_object(
                evaluated, preserve_all_data_layers=True, depsgraph=depsgraph
            )
            mesh.transform(source.matrix_world)
            material = mesh.materials[0]
            part = bpy.data.objects.new(source.name, mesh)
            export.objects.link(part)
            label = source.name if material == glass else material.name
            batches[collection.name[5:], label].append(part)

    if not batches:
        raise RuntimeError("The Blender file does not contain numbered kitchen collections.")
    joined = []
    for (group, material), objects in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in objects:
            part.select_set(True)
        main = objects[0]
        bpy.context.view_layer.objects.active = main
        if len(objects) > 1:
            bpy.ops.object.join()
        main.name = f"{group} - {material}"
        joined.append(main)

    for part in joined:
        part.select_set(True)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True,
        export_yup=True, export_animations=False,
    )
    print(f"Exported {len(joined)} kitchen mesh batches to {path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_kitchen(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
