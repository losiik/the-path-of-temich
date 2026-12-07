"""Export the approved bathroom and toilet meshes without resaving the Blender file."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bpy


MIRROR_NAMES = {
    "Left full-height mirror": "VanityMirrorLeft",
    "Right full-height mirror": "VanityMirrorRight",
}
TRANSPARENT_MATERIALS = {"glass": 0.30, "clear_plastic": 0.60, "water": 0.74}
DOOR_PIVOTS = {
    "Ванная · ось двери": "BathroomDoorLeaf",
    "Туалет · ось двери": "ToiletDoorLeaf",
}
DOOR_FINISH = (
    "Дубовая дверная коробка", "Вертикальный дубовый наличник", "Верх дверной коробки",
    "Верхний дубовый наличник", "Дубовый порог", "Рамка тройного выключателя", "Клавиша выключателя",
)


def export_rooms(path):
    for name, alpha in TRANSPARENT_MATERIALS.items():
        material = bpy.data.materials[name]
        material.surface_render_method = "BLENDED"
        surface = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        surface.inputs["Transmission Weight"].default_value = 0.0
        surface.inputs["Alpha"].default_value = alpha

    scene = bpy.data.scenes["Ванная и туалет"]
    bpy.context.window.scene = scene
    scene.frame_set(1)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    closed_poses = {
        name: scene.objects[pivot].matrix_world.copy() for pivot, name in DOOR_PIVOTS.items()
    }
    hinge_spaces = {name: pose.inverted() for name, pose in closed_poses.items()}
    export = bpy.data.collections.new("Sanitary geometry for Godot")
    scene.collection.children.link(export)
    batches = defaultdict(list)

    for collection in scene.collection.children:
        if not collection.name.startswith(("Ванная · ", "Туалет · ")):
            continue
        for source in collection.objects:
            if source.type != "MESH":
                continue
            mesh = bpy.data.meshes.new_from_object(
                source.evaluated_get(depsgraph), preserve_all_data_layers=True, depsgraph=depsgraph,
            )
            door_name = DOOR_PIVOTS.get(source.parent.name) if source.parent else None
            pose = source.matrix_world
            mesh.transform(hinge_spaces[door_name] @ pose if door_name else pose)
            materials = tuple(material.name for material in mesh.materials)
            name = door_name or MIRROR_NAMES.get(source.name)
            if name is None:
                label = source.name if any(mat in TRANSPARENT_MATERIALS for mat in materials) else " + ".join(materials)
                group = "DoorwayFinish" if source.name.startswith(DOOR_FINISH) else collection.name
                name = f"{group} - {label}"
            part = bpy.data.objects.new(name, mesh)
            export.objects.link(part)
            batches[name].append(part)

    if not (set(MIRROR_NAMES.values()) | set(DOOR_PIVOTS.values())).issubset(batches):
        raise RuntimeError("The approved room collections must contain both doors and both mirrors.")

    joined = []
    for name, objects in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in objects:
            part.select_set(True)
        main = objects[0]
        bpy.context.view_layer.objects.active = main
        if len(objects) > 1:
            bpy.ops.object.join()
        if name in closed_poses:
            main.matrix_world = closed_poses[name]
        joined.append(main)

    for part in joined:
        part.select_set(True)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True,
        export_yup=True, export_animations=False,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_rooms(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
