"""Export the main club only, preserving the casino portraits and the stage mirror."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "los_room"))
from export_godot import color_socket, principled, texture_bake


def export_club(path):
    scene = bpy.data.scenes["Шпилька · зал"]
    bpy.context.window.scene = scene
    batches = defaultdict(list)
    sources = []
    for collection in scene.collection.children:
        if not collection.name[:2].isdigit():
            continue
        for obj in collection.objects:
            if obj.type in {"MESH", "FONT", "CURVE"}:
                name = "StageMirror" if obj.name.startswith("Серебряное зеркало сцены") else "Club" + collection.name[:2]
                sources.append((name, obj))

    bake_scene = bpy.data.scenes.new("Club material bake")
    bpy.context.window.scene = bake_scene
    bake_scene.render.engine = "CYCLES"
    bake_scene.cycles.samples = 1
    baked = {}
    mats = {slot.material for _, obj in sources for slot in obj.material_slots if slot.material}
    for mat in sorted(mats, key=lambda material: material.name):
        surface = principled(mat)
        color_input = surface.inputs["Base Color"]
        if color_input.is_linked and color_input.links[0].from_node.type == "VALTORGB":
            extent = 1.65 if mat.name == "stone" else .72
            width = 512 if mat.name == "stone" else 256
            image = texture_bake(bake_scene, mat, (extent, extent, "XY"), (width, width),
                                 "Shpilka " + mat.name, color_socket, "sRGB")
            node = mat.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = image
            mat.node_tree.links.new(node.outputs["Color"], color_input)
            baked[mat] = extent
        for link in list(surface.inputs["Normal"].links):
            mat.node_tree.links.remove(link)

    bpy.context.window.scene = scene
    bpy.data.scenes.remove(bake_scene)
    graph = bpy.context.evaluated_depsgraph_get()
    dest = bpy.data.collections.new("Shpilka for Godot")
    scene.collection.children.link(dest)
    for batch, obj in sources:
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph,
                                               preserve_all_data_layers=True)
        mesh.transform(obj.matrix_world)
        mesh.update()
        for polygon in mesh.polygons:
            material = mesh.materials[polygon.material_index] if mesh.materials else None
            if material not in baked:
                continue
            uv = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
            x,y,z = map(abs, polygon.normal)
            a,b = (0,1) if z >= max(x,y) else (1 if x > y else 0,2)
            for corner in polygon.loop_indices:
                vertex = mesh.vertices[mesh.loops[corner].vertex_index].co
                uv.data[corner].uv = (vertex[a]/baked[material],vertex[b]/baked[material])
        part = bpy.data.objects.new("Club export part",mesh)
        dest.objects.link(part)
        batches[batch].append(part)

    if not batches["StageMirror"]:
        raise RuntimeError("The stage mirror is missing.")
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
        if name == "StageMirror":
            main.data.materials[0].name = "Shpilka stage silver"
        joined.append(main)

    for part in joined:
        part.select_set(True)
    for marker in ("PlayerSpawn", "CasinoInteract", "StageCenter"):
        scene.objects[marker].select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output",type=Path)
    export_club(parser.parse_args(sys.argv[sys.argv.index("--")+1:]).output)
